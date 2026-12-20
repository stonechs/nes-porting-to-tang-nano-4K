"""Standalone functional LiteX HyperRAM simulation, x8, 2:1, fixed latency.

The device model samples the generated digital pads. It has ideal timing and
does not model analog IO, refresh, or vendor-specific timing limits.
"""
from pathlib import Path
from types import ModuleType
import argparse
import random
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "3party/litex"))
from migen import Signal, Record
from migen.sim import run_simulation, passive


class Pads:
    def __init__(self):
        self.clk = Signal()
        self.rst_n = Signal()
        self.cs_n = Signal()
        self.dq = Record([("oe", 1), ("o", 8), ("i", 8)])
        self.rwds = Record([("oe", 1), ("o", 1), ("i", 1)])


def core_class(depth):
    from litex.soc.cores.hyperbus import HyperRAM
    if depth == 4:
        return HyperRAM
    # Change only the synchronous FIFOs in a private, in-memory copy.
    path = ROOT / "3party/litex/litex/soc/cores/hyperbus.py"
    source = path.read_text(encoding="utf-8")
    head, tail = source.split("class HyperRAM(LiteXModule):", 1)
    for direction in ("tx", "rx"):
        old = f"stream.SyncFIFO(hyperram_phy_{direction}_layout(phy.data_width), 4)"
        assert tail.count(old) == 1
        tail = tail.replace(old, old.replace(", 4)", ", 2)"))
    module = ModuleType("litex.soc.cores.hyperbus_trial")
    exec(compile(head + "class HyperRAM(LiteXModule):" + tail, str(path), "exec"), module.__dict__)
    return module.HyperRAM


def run_case(depth, latency, seed, gap):
    dut = core_class(depth)(Pads(), latency=latency, latency_mode="fixed",
                            clk_ratio="2:1", with_bursting=False, with_csr=False)
    memory = {}
    errors = []
    stats = {"reads": 0, "writes": 0, "read_ack": [], "write_ack": []}
    rng = random.Random(seed)

    @passive
    def device():
        p = dut.pads
        previous_clk = 0
        active = False
        edge = 0
        ca = 0
        address = 0
        is_read = False
        while True:
            cs = (yield p.cs_n)
            clk = (yield p.clk)
            if cs:
                active = False
                edge = 0
                ca = 0
                yield p.rwds.i.eq(0)
                yield p.dq.i.eq(0)
            elif clk != previous_clk:
                if not active:
                    active = True
                    edge = 0
                if edge < 6:
                    if not (yield p.dq.oe):
                        errors.append(f"CA byte {edge}: DQ not driven")
                    ca = (ca << 8) | (yield p.dq.o)
                    if edge == 5:
                        is_read = bool(ca & (1 << 47))
                        address = (((ca >> 16) & ((1 << 29) - 1)) << 2) | ((ca >> 1) & 3)
                        if ca & (1 << 46) or not ca & (1 << 45):
                            errors.append(f"unexpected CA {ca:012x}")
                else:
                    index = edge - (4 * latency + 4)
                    if 0 <= index < (8 if is_read else 4):
                        if is_read:
                            value = memory.get(address + index // 4, 0)
                            yield p.dq.i.eq((value >> (24 - 8 * (index % 4))) & 255)
                            yield p.rwds.i.eq(1 - (index & 1))
                            if index == 3:
                                stats["reads"] += 1
                        else:
                            if not (yield p.dq.oe) or not (yield p.rwds.oe):
                                errors.append(f"write byte {index}: bus not driven")
                            if not (yield p.rwds.o):
                                shift = 24 - 8 * index
                                value = memory.get(address, 0)
                                value = (value & ~(255 << shift)) | ((yield p.dq.o) << shift)
                                memory[address] = value
                            if index == 3:
                                stats["writes"] += 1
                edge += 1
            previous_clk = clk
            yield

    def master():
        # Explicit timeout so a missing ACK cannot hang the test.
        def transfer(addr, value=None, mask=15):
            b = dut.bus
            yield b.adr.eq(addr)
            yield b.dat_w.eq(0 if value is None else value)
            yield b.sel.eq(mask)
            yield b.we.eq(int(value is not None))
            yield b.cyc.eq(1)
            yield b.stb.eq(1)
            elapsed = 0
            while elapsed < 300:
                yield
                elapsed += 1
                if (yield b.ack):
                    result = (yield b.dat_r)
                    break
            else:
                raise AssertionError(f"ACK timeout at {addr:#x}")
            yield b.cyc.eq(0)
            yield b.stb.eq(0)
            # Write ACK precedes physical data. A gap of zero tests the
            # earliest next request after dropping cyc/stb.
            for _ in range(gap):
                yield
            return result, elapsed

        expected = {}
        addresses = [0, 1, 3, 4, 0x1234, 0x1235, 0x1ffff]
        addresses += [rng.randrange(0, 0x100000) for _ in range(16)]
        for addr in addresses:
            value = rng.getrandbits(32)
            mask = rng.choice([1, 2, 4, 8, 15, 9, 6])
            _, cycles = yield from transfer(addr, value, mask)
            stats["write_ack"].append(cycles)
            old = expected.get(addr, 0)
            for lane in range(4):
                if mask & (1 << lane):
                    old = (old & ~(255 << (8 * lane))) | (value & (255 << (8 * lane)))
            expected[addr] = old
            result, cycles = yield from transfer(addr)
            stats["read_ack"].append(cycles)
            if result != old:
                errors.append(f"addr {addr:#x}: read {result:08x}, expected {old:08x}")
        # Read all addresses again after other writes to detect aliasing.
        for addr in reversed(addresses):
            result, cycles = yield from transfer(addr)
            stats["read_ack"].append(cycles)
            if result != expected[addr]:
                errors.append(f"alias at {addr:#x}: {result:08x} != {expected[addr]:08x}")

    run_simulation(dut, {"sys": master(), "sys2x": device()},
                   clocks={"sys": 20, "sys2x": 10})
    if errors:
        raise AssertionError("; ".join(errors[:8]) + f" (total {len(errors)})")
    assert stats["reads"] == 46 and stats["writes"] == 23, stats
    print(f"sync_fifo={depth}, latency={latency}, gap={gap}: {stats['reads']} reads, "
          f"{stats['writes']} writes; ACK sys cycles read "
          f"{min(stats['read_ack'])}..{max(stats['read_ack'])}, write "
          f"{min(stats['write_ack'])}..{max(stats['write_ack'])}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--depth", type=int, choices=[2, 4], default=4,
                        help="synchronous FIFO depth; CDC FIFOs remain 4")
    parser.add_argument("--latency", type=int, choices=range(3, 8), default=3)
    parser.add_argument("--gap", type=int, default=40, help="Idle sys cycles after dropping the bus request")
    args = parser.parse_args()
    if args.gap < 0:
        parser.error("--gap must be nonnegative")
    run_case(args.depth, args.latency, 713, args.gap)
