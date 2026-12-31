"""Read the V3 USER1 CPU HyperRAM access probe without changing ROM."""
import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "dist" / "V3.0.0"))
import load_rom_user1 as loader
from tangnano4k_d2xx_user1_scan import FTDI, configure, tap_reset


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", type=int, choices=(0, 1), default=0)
    parser.add_argument("--ftd2xx", type=Path, default=loader.DEFAULT_DLL)
    args = parser.parse_args()
    dev = FTDI(args.ftd2xx, args.channel)
    try:
        configure(dev)
        tap_reset(dev)
        loader.select_ir(dev, loader.IR_USER1)
        loader.send_tokens(dev, [
            loader.control_token(loader.OP_SET_ADDR, 0x802008),
            loader.control_token(loader.OP_READ),
        ])
        counts, ticks = loader.read_words(dev, 2)
        status = loader.read_status(dev)
        errors = loader.status_errors(status)
        if errors:
            raise RuntimeError(f"USER1 status errors: {errors}")
        samples = counts & 255
        first = (counts >> 8) & 255
        missed = (counts >> 16) & 255
        print(f"samples={samples} first_ready={first} missed_opportunities={missed}")
        if samples:
            print(f"first_ready_percent={100 * first / samples:.2f}%")
        print(f"ack_age_ppu_ticks min={(ticks >> 16) & 255} max={(ticks >> 24) & 255} sum={ticks & 65535}")
        if samples < 128:
            print("Sampling is incomplete; pending requests may be included in samples.")
        return 0
    finally:
        dev.close()


if __name__ == "__main__":
    raise SystemExit(main())
