"""Replace the active ROM with a CPU PRG read test, then check CHR over USER1.

The already programmed FPGA runs a 32 KiB NROM. No FPGA configuration or
Flash operation is performed. Reload the desired game after this test.
"""
from pathlib import Path
import random
import struct
import sys
import tempfile
import time

project = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(project / "dist" / "V3.1.20"))
import load_rom_user1 as loader


def make_rom(seed: int) -> tuple[bytes, bytes]:
    # Generate fresh data even if HyperRAM retained an earlier image.
    prg = bytearray(random.Random(seed).randbytes(32768))
    code = bytearray.fromhex("78 D8 A9 00 8D 06 20 8D 06 20")  # PPUADDR = 0
    expected = bytearray()
    # Hit every word position and byte lane with non-sequential absolute
    # reads. Interleaved instruction fetches also exercise the PRG cache.
    for i in range(256):
        address = 0xB000 + ((i * 977) & 0x3FFF)
        assert address < 0xFFFA
        code.extend(struct.pack("<BHBH", 0xAD, address, 0x8D, 0x2007))
        expected.append(prg[address - 0x8000])
    code.extend(struct.pack("<BH", 0x4C, 0x8000 + len(code)))
    prg[:len(code)] = code
    prg[-6:] = struct.pack("<HHH", 0x8000, 0x8000, 0x8000)
    return b"NES\x1a\x02" + bytes(11) + prg, bytes(expected)


def read_chr(count: int) -> bytes:
    dev = loader.FTDI(loader.DEFAULT_DLL, 0)
    try:
        loader.configure(dev)
        loader.tap_reset(dev)
        loader.select_ir(dev, loader.IR_USER1)
        loader.send_tokens(dev, [loader.control_token(loader.OP_HOLD_SERV)])
        loader.check_status(dev, True, "HOLD")
        loader.select_ir(dev, loader.IR_USER1)
        loader.send_tokens(dev, [loader.control_token(loader.OP_SET_ADDR, 0x10000),
                                 loader.control_token(loader.OP_READ)])
        words = loader.read_words(dev, count // 4)
        loader.check_status(dev, True, "CHR_READ")
        loader.select_ir(dev, loader.IR_USER1)
        loader.send_tokens(dev, [loader.control_token(loader.OP_RESUME_SERV)])
        loader.check_status(dev, False, "RESUME")
        return b"".join(w.to_bytes(4, "little") for w in words)
    finally:
        dev.close()


def main() -> None:
    seed = time.time_ns()
    print(f"PRG test seed={seed}")
    rom, expected = make_rom(seed)
    with tempfile.TemporaryDirectory() as work:
        image = Path(work) / "prg_to_chr.nes"
        image.write_bytes(rom)
        if loader.main([str(image), "--log", str(project.parent / "build" / f"prg_test_{seed}.log")]):
            raise RuntimeError("USER1 download failed")
    time.sleep(0.25)
    actual = read_chr(len(expected))
    if actual != expected:
        mismatches = [i for i, v in enumerate(expected) if actual[i:i+1] != bytes([v])]
        i = mismatches[0]
        raise RuntimeError(f"{len(mismatches)} bad bytes, first at CHR {i:#x}: "
                           f"{actual[i:i+4].hex()} expected {expected[i:i+4].hex()}")
    print(f"PASS CPU PRG -> PPU -> CHR: {len(actual)} bytes, prefix={actual[:8].hex()}")


if __name__ == "__main__":
    main()
