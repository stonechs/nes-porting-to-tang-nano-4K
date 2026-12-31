"""Use the running NES 6502 to manage the external 4 MiB game flash."""
from __future__ import annotations
import argparse
from pathlib import Path
import struct
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "dist" / "V3.1.40"))
import load_rom_user1 as j

FLAGS, VALID, CONTROL, RESULT = 0x12000, 0x12004, 0x12020, 0x12024
MAGIC, SERVICE = 0x4C53454E, 0x80000100
DEFAULT = ROOT / "build" / (ROOT / "VERSION").read_text(encoding="utf-8-sig").strip() / "service.bin"
PROBE, BLANK, PROGRAM, ERASE, VERIFY = range(5)
PARTS = {0x856016: "PUYA P25Q32H"}


def slot_image(rom: bytes) -> bytes:
    """32 KiB NROM (16 KiB mirrored twice), 8 KiB CHR and one metadata page."""
    payload = j.ines_to_payload(rom)
    # Keep the original slot offsets. Bytes after the flags stay erased.
    return payload[32768:-4].ljust(0xA100, b"\xff")


def default_page(slot: int) -> bytes:
    if not 1 <= slot <= 63:
        raise ValueError("game slots are 1..63")
    return (b"N4K" + bytes([slot])).ljust(256, b"\xff")


class Board:
    def __init__(self, dev, firmware: Path):
        self.dev, self.firmware = dev, firmware
        j.configure(dev)
        j.tap_reset(dev)
        self.user1()

    def user1(self):
        j.select_ir(self.dev, j.IR_USER1)

    def read(self, address, count=1):
        j.send_tokens(self.dev, [j.control_token(j.OP_SET_ADDR, address), j.control_token(j.OP_READ)])
        return j.read_words(self.dev, count)

    def write(self, address, words):
        j.send_tokens(self.dev, [j.control_token(j.OP_SET_ADDR, address), j.control_token(j.OP_WRITE)]
                      + [j.data_token(w) for w in words])

    def checked(self, address, data):
        words = [x[0] for x in struct.iter_unpack("<I", data)]
        self.write(address, words)
        if self.read(address, len(words)) != words:
            raise RuntimeError(f"USER1 staging mismatch at {address:#x}, CPU held")

    def hold(self, enabled):
        j.send_tokens(self.dev, [j.control_token(j.OP_HOLD_SERV if enabled else j.OP_RESUME_SERV)])
        j.check_status(self.dev, expected_hold=enabled, where="HOLD" if enabled else "RUN")
        self.user1()

    def status(self):
        v = self.read(CONTROL)[0]
        if v >> 16 != 0x4E34:
            raise RuntimeError(f"not a flash-capable NES image: {v:08X}")
        return v

    def wait(self, seconds=15):
        until = time.monotonic() + seconds
        while True:
            status = self.status()
            if not status & 1:
                return status
            if time.monotonic() >= until:
                raise TimeoutError("automatic load still busy")
            time.sleep(.02)

    def select(self, slot, resume=True):
        if not 0 <= slot <= 63:
            raise ValueError("select 1..63 or 0 for default")
        self.wait()
        self.hold(True)
        self.write(CONTROL, [0x4E344B00 | slot])
        time.sleep(.005)
        status = self.wait()
        actual = (status >> 8) & 63
        if (status & 15) != 2 or not actual or (slot and slot != actual):
            raise RuntimeError(f"missing or damaged slot (status {status:08X}), CPU held")
        if resume:
            self.hold(False)
        print(f"Flash slot {actual}: loaded, " + ("running" if resume else "CPU held"))

    def job(self, op, slot=0, page=0, pages=1, data=b""):
        if op not in range(5) or not 0 <= slot < 64 or not 1 <= pages <= 64 or not 0 <= page <= 256-pages:
            raise ValueError("invalid 6502 job")
        if op == ERASE and (page % 16 or pages != 16):
            raise ValueError("unaligned sector")
        if len(data) != (pages * 256 if op in (PROGRAM, VERIFY) else 0):
            raise ValueError("wrong payload size")
        if op in (PROGRAM, ERASE):
            end = page + pages
            if (not slot and (page != 240 or end > 256)) or (slot and end > 176):
                raise ValueError("outside reserved flash sectors")
        code = self.firmware.read_bytes()
        if len(code) != 1024 or code[-4:-2] != b"\x00\xfc":
            raise ValueError("expected a 1 KiB service image with reset vector $FC00")
        self.wait()
        self.hold(True)
        self.checked(VALID, bytes(4))
        self.checked(0x7c00, code)
        if data:
            self.checked(0, data)
        self.checked(0x7b00, bytes([op, slot, page, pages]))
        self.checked(FLAGS, struct.pack("<II", SERVICE, MAGIC))
        self.hold(False)
        deadline = time.monotonic() + 12
        while time.monotonic() < deadline:
            time.sleep(.04)
            v = self.read(RESULT)[0]
            if v & 255:
                if (v & 255) == 0x80:
                    return v >> 8
                cause = {0xE1: "invalid job", 0xE2: "nonblank/compare mismatch",
                         0xE3: "write enable rejected", 0xE4: "flash timeout"}
                raise RuntimeError(f"slot {slot}: {cause.get(v & 255, 'bad result')} ({v:08X})")
        raise TimeoutError("6502 service did not finish")

    def identify(self, writing=False):
        part = self.job(PROBE)
        print(f"6502 JEDEC: {part:06X} {PARTS.get(part,'unrecognized')}")
        if part not in PARTS and writing:
            raise RuntimeError("unrecognized chip: refusing to write")
        return part

    def transfer(self, slot, image, replace=False, verify_only=False):
        if not 0 <= slot <= 63 or len(image) != (0xa100 if slot else 256):
            raise ValueError("invalid slot image")
        self.identify(writing=not verify_only)
        # Never touch the 20 KiB tail outside the 11 game sectors, or the
        # remaining directory sectors. Preflight ALL sectors before programming.
        first = 0 if slot else 0xf0  # preserve the first 60 KiB of flash
        sectors = (len(image)+4095)//4096
        if not verify_only:
            if replace:
                for i in reversed(range(sectors)):
                    self.job(ERASE, slot, first+i*16, 16)
            else:
                for i in range(0, sectors*16, 64):
                    self.job(BLANK, slot, first+i, min(64, sectors*16-i))
        for offset in range(0, len(image), 16384):
            chunk = image[offset:offset+16384]
            self.job(VERIFY if verify_only else PROGRAM, slot, first+offset//256, len(chunk)//256, chunk)
            if verify_only and slot:
                print(f"slot {slot}: checked through byte {offset+len(chunk)-1:#x} "
                      "(legacy field 0xa004..0xa007 excluded)")
            else:
                print(f"slot {slot}: verified {offset+len(chunk)}/{len(image)} bytes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", type=int, default=0)
    parser.add_argument("--firmware", type=Path, default=DEFAULT)
    sub = parser.add_subparsers(dest="action", required=True)
    for name in ("id", "status", "install", "verify", "default", "select", "check"):
        p = sub.add_parser(name)
        if name not in ("id", "status"):
            p.add_argument("slot", type=int, choices=range(0 if name=="select" else 1,64), metavar="SLOT")
        if name in ("install", "verify", "check"):
            p.add_argument("rom", type=Path)
        if name in ("install", "default"):
            p.add_argument("--replace", action="store_true", help="erase the target sectors first")
    args = parser.parse_args()
    action = args.action
    if hasattr(args, "rom"):
        raw = args.rom.read_bytes()
        image = slot_image(raw)
    dev = j.FTDI(j.DEFAULT_DLL, args.channel)
    try:
        b = Board(dev, args.firmware)
        state = b.wait()
        if action == "status":
            print(f"status={state:08X} slot={(state>>8)&63} valid={bool(state&2)} "
                  f"boot_error={bool(state&4)} service={bool(state&8)}")
        elif action == "id":
            b.identify()
        elif action == "select":
            b.select(args.slot)
        elif action == "default":
            # First verify the target without changing the power-on selection.
            b.select(args.slot, resume=False)
            b.transfer(0, default_page(args.slot), args.replace)
            b.select(0)
        elif action == "check":
            b.select(args.slot, resume=False)
            actual = b.read(0, 18434)
            if struct.pack("<18434I", *actual) != j.ines_to_payload(raw):
                raise RuntimeError("post-boot memory does not match the supplied game")
            b.hold(False)
            print("Flash -> PRG/CHR/META: 18434 words verified, running")
        else:
            b.transfer(args.slot, image, getattr(args, "replace", False), action=="verify")
            b.select(args.slot)
    finally:
        dev.close()


if __name__ == "__main__":
    main()
