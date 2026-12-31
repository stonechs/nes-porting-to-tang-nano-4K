"""Generate original bank-switch diagnostics and SPI slot images for flash_boot_tb."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools/flash"))
import nes_flash


def fixture(mapper):
    banks = 4 if mapper == 1 else 16
    prg = bytearray().join(bytes([0x40+i])*16384 for i in range(banks))
    code = bytearray()

    def store(address, value):
        code.extend((0xa9, value, 0x8d, address & 255, address >> 8))

    def copy(address, index):
        code.extend((0xad, address & 255, address >> 8, 0x8d, index, 2))

    def switch(address, value):
        for i in range(5 if mapper == 1 else 1):
            store(address, value >> i)

    copy(0x8000, 0)
    switch(0xe000, banks-2)
    copy(0x8000, 1)
    copy(0xc000, 2)
    if mapper == 1:
        store(0x6003, 0xb5)
        copy(0x6003, 3)
        switch(0x8000, 0x1e)  # vertical, fixed last, two 4 KiB CHR banks
        switch(0xa000, 1)
    # Both programs write a CHR byte at PPU $0005.
    store(0x2006, 0)
    store(0x2006, 5)
    store(0x2007, 0x75)
    store(0x0204, 0xa5)
    code.extend((0x4c, 0x00, 0xc1))
    prg[-0x3f00:-0x3f00+len(code)] = code
    prg[-4:-2] = b"\x00\xc1"
    rom = b"NES\x1a" + bytes([banks, 0, mapper << 4]) + bytes(9) + prg
    parts = nes_flash.slot_images(rom, "Switch.nes", 56)
    return b"".join(p.ljust(65536, b"\xff") for p in parts)


if __name__ == "__main__":
    for number in (1, 2):
        (Path(sys.argv[1]) / f"mapper{number}.bin").write_bytes(fixture(number))
