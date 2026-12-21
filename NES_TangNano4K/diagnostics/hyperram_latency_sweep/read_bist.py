"""Read autonomous LiteX BIST status over USER2. No FPGA or RAM writes."""
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "dist" / "V3.0.0"))
import load_rom_user1 as loader
from tangnano4k_d2xx_user1_scan import configure, tap_reset


def main():
    dev = loader.FTDI(loader.DEFAULT_DLL, 0)
    try:
        configure(dev, tck_hz=100_000)
        tap_reset(dev)
        deadline = time.monotonic() + 10
        last = None
        while time.monotonic() < deadline:
            raw = loader.read_status(dev)
            status = raw ^ 0x5a
            if raw != last:
                print(f"USER2=0x{raw:02X} BIST=0x{status:02X}", flush=True)
                last = raw
            if status == 0xa5:
                print("PASS: word and byte write/read verified")
                return 0
            if status & 0xf0 in (0xc0, 0xd0, 0xe0, 0xf0):
                kind = {0xc0: "complement word mismatch", 0xd0: "byte read mismatch", 0xe0: "word read mismatch",
                        0xf0: "transaction timeout"}[status & 0xf0]
                print(f"FAIL: {kind}, index={status & 15}")
                return 1
        print("INCONCLUSIVE: no valid completed status")
        return 2
    finally:
        tap_reset(dev)
        dev.close()


if __name__ == "__main__":
    raise SystemExit(main())
