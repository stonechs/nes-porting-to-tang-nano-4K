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

FLAGS, VALID, CHR = 0x12000, 0x12004, 0x10000
MAGIC, SERVICE = 0x4C53454E, 0x80008100
MANAGER, LOADING, TAG = 1 << 31, 1 << 30, 0x003F0000
MENU = 1 << 29
DEFAULT = ROOT / "build" / (ROOT / "VERSION").read_text(encoding="utf-8-sig").strip() / "service.bin"
PROBE, BLANK, PROGRAM, ERASE, VERIFY = range(5)
PARTS = {0x856016: "PUYA P25Q32H"}


SLOT_MAGIC = b"N4K1"
SLOT_BYTES = 0xA100


def slot_image(rom: bytes, filename: str) -> bytes:
    """One page of metadata followed by 32 KiB PRG and 8 KiB CHR."""
    if not filename.strip() or "\0" in filename:
        raise ValueError("expected a nonempty filename without NUL")
    payload = j.ines_to_payload(rom)
    # Preserve the filename, including case and extension. Don't split UTF-8.
    name = filename.encode("utf-8")[:128].decode("utf-8", "ignore").encode("utf-8")
    header = name.ljust(128, b"\0") + SLOT_MAGIC + payload[-8:-4]
    return header.ljust(256, b"\xff") + payload[0x8000:-8]


def default_page(slot: int) -> bytes:
    if not 1 <= slot <= 63:
        raise ValueError("game slots are 1..63")
    return (b"N4K" + bytes([slot])).ljust(256, b"\xff")


def selector(slot: int, *, menu=False) -> bytes:
    """16 bytes at $FFF0. Pass the slot in zero page, then enter resident ROM."""
    if not 0 <= slot <= 63:
        raise ValueError("select 1..63 or 0 for default")
    if menu:
        slot = 64  # software request only, never a physical Flash slot
    # LDA #slot / STA $02 / STA $5003 / JMP $FFF7 / NMI, RESET, IRQ
    return bytes([0xA9, slot, 0x85, 2, 0x8D, 3, 0x50, 0x4C, 0xF7, 0xFF]) + bytes.fromhex("f0ff" * 3)


def tagged_payload(raw: bytes, slot: int) -> bytes:
    """Only the six reporting bits differ from a direct USER1 load."""
    payload = bytearray(j.ines_to_payload(raw))
    payload[FLAGS + 2] = slot
    return bytes(payload)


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
        # Ordinary read-only cartridge metadata. This does not touch PRG/CHR.
        flags, valid = self.read(FLAGS, 2)
        if valid not in (0, MAGIC):
            raise RuntimeError(f"invalid cartridge marker: {valid:08X}")
        return flags, valid == MAGIC

    def wait(self, seconds=15):
        deadline = time.monotonic() + seconds
        while True:
            flags, valid = self.status()
            if not flags & (LOADING | MANAGER):
                return flags, valid
            if time.monotonic() >= deadline:
                raise TimeoutError("6502 busy: check bitstream and service firmware versions")
            time.sleep(.02)

    def _launch(self, code):
        self.wait()
        self.hold(True)
        self.checked(VALID, bytes(4))
        self.checked(0x7ff0, code)
        self.checked(FLAGS, struct.pack("<II", SERVICE, MAGIC))
        self.hold(False)

    def menu(self):
        self._launch(selector(0, menu=True))
        flags, valid = self.wait()
        if valid or flags != MENU:
            raise RuntimeError(f"boot menu unavailable (flags {flags:08X})")
        print("Menu ready: Up/Down to select, Start to play")

    def select(self, slot, resume=True):
        self._launch(selector(slot))
        # The stub executes from PRG before the boot ROM takes ownership.
        # Park the game during the copy so a CHR-RAM title cannot modify it
        # before a check. The resident ROM continues to run under HOLD.
        deadline = time.monotonic() + 15
        while True:
            flags, valid = self.status()
            if flags & LOADING or not flags & MANAGER:
                break
            if time.monotonic() >= deadline:
                raise TimeoutError("selector did not enter the resident boot ROM")
            time.sleep(.01)
        self.hold(True)
        flags, valid = self.wait()
        actual = (flags & TAG) >> 16
        if not valid or not actual or (slot and slot != actual):
            raise RuntimeError(f"missing or damaged slot (flags {flags:08X}), CPU held")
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
        self.checked(CHR, bytes(4))  # no stale successful reply after a failed job
        self.checked(0x7c00, code)
        if data:
            self.checked(0, data)
        self.checked(0x7b00, bytes([op, slot, page, pages]))
        self.checked(FLAGS, struct.pack("<II", SERVICE, MAGIC))
        self.hold(False)
        # The program publishes its last CHR byte before invalidating the
        # cartridge. Polling CHR earlier would steal the PPU memory port.
        _, valid = self.wait()
        self.hold(True)
        if valid:
            raise RuntimeError("6502 service did not stop")
        v = self.read(CHR)[0]
        if (v & 255) == 0x80:
            return v >> 8
        cause = {0xE1: "invalid job", 0xE2: "nonblank/compare mismatch",
                 0xE3: "write enable rejected", 0xE4: "flash timeout"}
        raise RuntimeError(f"slot {slot}: {cause.get(v & 255, 'bad result')} ({v:08X})")

    def identify(self, writing=False):
        part = self.job(PROBE)
        print(f"6502 JEDEC: {part:06X} {PARTS.get(part,'unrecognized')}")
        if part not in PARTS and writing:
            raise RuntimeError("unrecognized chip: refusing to write")
        return part

    def transfer(self, slot, image, replace=False, verify_only=False):
        if not 0 <= slot <= 63 or len(image) != (SLOT_BYTES if slot else 256):
            raise ValueError("invalid slot image")
        if slot and (image[128:132] != SLOT_MAGIC or
                     int.from_bytes(image[132:136], "little") & ~0xC100):
            raise ValueError("invalid N4K1 header or mapper flags")
        self.identify(writing=not verify_only)
        # Never touch the 20 KiB tail outside the 11 game sectors, or the
        # remaining directory sectors. Preflight ALL sectors before programming.
        first = 0 if slot else 0xf0  # preserve the first 60 KiB of flash
        sectors = (len(image)+4095)//4096
        if not verify_only:
            if replace:
                # Invalidate the old header before replacing any game data.
                for i in range(sectors):
                    self.job(ERASE, slot, first+i*16, 16)
            else:
                for i in range(0, sectors*16, 64):
                    self.job(BLANK, slot, first+i, min(64, sectors*16-i))
        # Program and verify the body first. The menu must not see a new
        # signature until every PRG and CHR page has passed readback.
        last_header = slot and not verify_only
        start = 256 if last_header else 0
        for offset in range(start, len(image), 16384):
            chunk = image[offset:offset+16384]
            self.job(VERIFY if verify_only else PROGRAM, slot, first+offset//256, len(chunk)//256, chunk)
            print(f"slot {slot}: verified {offset+len(chunk)-start}/{len(image)-start} bytes")
        if last_header:
            self.job(PROGRAM, slot, 0, 1, image[:256])
            print(f"slot {slot}: header programmed and verified")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", type=int, default=0)
    parser.add_argument("--firmware", type=Path, default=DEFAULT)
    sub = parser.add_subparsers(dest="action", required=True)
    for name in ("id", "status", "menu", "install", "verify", "default", "select", "check"):
        p = sub.add_parser(name)
        if name not in ("id", "status", "menu"):
            p.add_argument("slot", type=int, choices=range(0 if name=="select" else 1,64), metavar="SLOT")
        if name in ("install", "verify", "check"):
            p.add_argument("rom", type=Path)
        if name in ("install", "verify"):
            p.add_argument("--title", help="override the stored filename (128 UTF-8 bytes, defaults to ROM name including extension)")
        if name in ("install", "default"):
            p.add_argument("--replace", action="store_true", help="erase the target sectors first")
    args = parser.parse_args()
    action = args.action
    if hasattr(args, "rom"):
        raw = args.rom.read_bytes()
        if action != "check":
            image = slot_image(raw, args.rom.name if args.title is None else args.title)
    dev = j.FTDI(j.DEFAULT_DLL, args.channel)
    try:
        b = Board(dev, args.firmware)
        if action == "status":
            flags, valid = b.status()
            print(f"flags={flags:08X} slot={(flags & TAG)>>16} valid={valid} "
                  f"menu={bool(flags & MENU)} loading={bool(flags & LOADING)} service={bool(flags & MANAGER and not flags & LOADING)}")
        elif action == "id":
            b.identify()
        elif action == "menu":
            b.menu()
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
            if struct.pack("<18434I", *actual) != tagged_payload(raw, args.slot):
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
