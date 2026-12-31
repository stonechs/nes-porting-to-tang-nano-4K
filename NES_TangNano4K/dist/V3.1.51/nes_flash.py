"""Use the running NES 6502 to manage the external 4 MiB game flash."""
from __future__ import annotations
import argparse
from pathlib import Path
import struct
import sys
import time

HERE = Path(__file__).resolve().parent
# A release is self-contained. The source checkout shares the existing USER1
# library and uses the service image assembled for the active project version.
if (HERE / "load_rom_user1.py").is_file():
    DEFAULT = HERE / "service.bin"
    sys.path.insert(0, str(HERE))
else:
    ROOT = HERE.parent.parent
    sys.path.insert(0, str(ROOT / "dist" / "V3.1.40"))
    DEFAULT = ROOT / "build" / (ROOT / "VERSION").read_text(encoding="utf-8-sig").strip() / "service.bin"
import load_rom_user1 as j

# SET_ADDR takes bytes. Keep the legacy .bin layout independent of hardware.
CHR, FLAGS, VALID = 0x800000, 0x802000, 0x802004
NROM_PRG_BYTES = 65536
HYPER_BYTES = 1 << 22
MAGIC, SERVICE = 0x4C53454E, 0x80008100
MANAGER, LOADING, TAG = 1 << 31, 1 << 30, 0x003F0000
MENU = 1 << 29
PROBE, BLANK, PROGRAM, ERASE, VERIFY, HEADERS = range(6)
PARTS = {0x856016: "PUYA P25Q32H"}


SLOT_MAGIC = b"N4K1"
SLOT_BYTES = 0xA100
HEADER_BYTES = 136
GAME_PAGES = 176  # 11 erasable sectors, excluding the reserved 20 KiB tail


class FlashMismatch(RuntimeError):
    """Service returned E2. Communication errors must never count as free space."""


CONT = b"N4KC"


def cartridge(rom: bytes) -> tuple[bytes, bytes, int]:
    """Physical PRG (at least 64 KiB), local CHR image, mapper flags."""
    if len(rom) < 16 or rom[:4] != b"NES\x1a":
        raise ValueError("invalid iNES header")
    banks, chr_banks, f6, f7, ram = rom[4:9]
    mapper = f6 >> 4 | f7 & 0xf0
    if not mapper:
        payload = j.ines_to_payload(rom)
        return payload[:NROM_PRG_BYTES], payload[NROM_PRG_BYTES:-8], int.from_bytes(payload[-8:-4], "little")
    if mapper not in (1, 2) or chr_banks:
        raise ValueError("expected Mapper 0 or Mapper 1/2 with CHR RAM (no CHR ROM)")
    if f7 & 15 or f6 & 12:
        raise ValueError("expected standard iNES without trainer or four-screen mirroring")
    if banks not in (2, 4, 8, 16) or len(rom) != 16 + banks * 16384:
        raise ValueError("expected exactly 32/64/128/256 KiB PRG")
    if ram > 1 or (mapper == 2 and f6 & 2):
        raise ValueError("only Mapper 1 with up to 8 KiB volatile PRG RAM is supported")
    flags = 0x8000 | ((f6 & 1) << 14) | ((banks.bit_length()-1) << 8) | mapper
    return rom[16:] * (2 if banks == 2 else 1), bytes(8192), flags


def span(flags: int) -> int:
    return max(1, (1 << ((flags >> 8) & 7)) // 2)


def valid_header(record: bytes) -> bool:
    if len(record) != HEADER_BYTES or record[128:132] != SLOT_MAGIC:
        return False
    flags = int.from_bytes(record[132:136], "little")
    return not flags & ~0xC100 or (
        not flags & ~0xC703 and bool(flags & 0x8000) and
        flags & 255 in (1, 2) and 1 <= (flags >> 8) & 7 <= 4)


def continuation(head: int, index: int, flags: int) -> bytes:
    return CONT + bytes([head, index]) + struct.pack("<H", flags)


def chain_size(records, head):
    if not 1 <= head < 64 or not valid_header(records[head]):
        return 0
    flags = int.from_bytes(records[head][132:136], "little")
    n = span(flags)
    if head + n > 64 or any(records[head+i][128:] != continuation(head, i, flags)
                            for i in range(1, n)):
        return 0
    return n


def filename(record: bytes) -> str:
    text = record[:128].split(b"\0", 1)[0].decode("utf-8", "replace")
    return "".join(ch if ch.isprintable() else "?" for ch in text) or "(unnamed)"


def preferred_slot(record: bytes) -> int:
    if record[:3] == b"N4K" and 1 <= record[3] < 64:
        return record[3]
    return 0


def slot_images(rom: bytes, filename: str, head: int) -> list[bytes]:
    """32 KiB per slot. Publish the N4K1 head only after all N4KC parts."""
    if not filename.strip() or "\0" in filename:
        raise ValueError("expected a nonempty filename without NUL")
    prg, chr_data, flags = cartridge(rom)
    if not 1 <= head <= 64 - span(flags):
        raise ValueError("game would cross slot 63")
    name = filename.encode("utf-8")[:128].decode("utf-8", "ignore").encode("utf-8")
    images = []
    for i in range(span(flags)):
        info = continuation(head, i, flags) if i else SLOT_MAGIC + struct.pack("<I", flags)
        header = (b"" if i else name).ljust(128, b"\0") + info
        images.append(header.ljust(256, b"\xff") + prg[i*32768:(i+1)*32768] + chr_data)
    return images


def slot_image(rom: bytes, filename: str) -> bytes:
    images = slot_images(rom, filename, 1)
    if len(images) != 1:
        raise ValueError("multi-slot game requires slot_images")
    return images[0]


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
    prg, chr_data, flags = cartridge(raw)
    payload = bytearray(prg + chr_data + struct.pack("<II", flags, MAGIC))
    payload[-6] = slot
    return bytes(payload)


class Board:
    def __init__(self, dev, firmware: Path):
        self.dev, self.firmware = dev, firmware
        j.configure(dev)
        j.tap_reset(dev)
        self.user1()
        # A pre-3.1.50 bitstream rejects the relocated metadata address.
        # Check USER2 before staging any data or running a Flash operation.
        self.status()
        errors = j.status_errors(j.read_status(dev))
        self.user1()
        if errors:
            raise RuntimeError("Check V3.1.50 bitstream and USER1 connection: " + ", ".join(errors))

    def user1(self):
        j.select_ir(self.dev, j.IR_USER1)

    @staticmethod
    def _check_range(address, count):
        end = address + 4*count
        if address % 4 or count < 1 or not (
                0 <= address < end <= HYPER_BYTES or
                CHR <= address < end <= FLAGS or
                FLAGS <= address < end <= VALID+4):
            raise ValueError(f"unaligned or out-of-range USER1 transfer at {address:#x}")

    def read(self, address, count=1):
        self._check_range(address, count)
        j.send_tokens(self.dev, [j.control_token(j.OP_SET_ADDR, address), j.control_token(j.OP_READ)])
        return j.read_words(self.dev, count)

    def write(self, address, words):
        self._check_range(address, len(words))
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

    def wait(self, seconds=30):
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

    def stage(self, raw, slot=0):
        """Load a volatile game, or compare an already held Flash boot."""
        prg, chr_data, flags = cartridge(raw)
        if not slot:
            self.wait()
            self.hold(True)
            self.checked(VALID, bytes(4))

        def block(address, data):
            if not slot:
                self.checked(address, data)
            elif struct.pack(f"<{len(data)//4}I", *self.read(address, len(data)//4)) != data:
                raise RuntimeError(f"post-boot mismatch at {address:#x}, CPU held")

        block(0, prg)
        block(CHR, chr_data)
        block(FLAGS, struct.pack("<II", flags | (slot << 16), MAGIC))
        self.hold(False)
        print(f"Mapper {flags & 255}: {(len(prg)+len(chr_data)+8)//4} words verified, running")

    def job(self, op, slot=0, page=0, pages=1, data=b""):
        if op not in range(6) or not 0 <= slot < 64 or not 1 <= pages <= 64 or not 0 <= page <= 256-pages:
            raise ValueError("invalid 6502 job")
        if op == HEADERS and (page or pages > 32 or slot + pages > 64):
            raise ValueError("invalid header range")
        if op == ERASE and (page % 16 or pages != 16):
            raise ValueError("unaligned sector")
        if len(data) != (pages * 256 if op in (PROGRAM, VERIFY) else 0):
            raise ValueError("wrong payload size")
        if op in (PROGRAM, ERASE):
            end = page + pages
            if (not slot and (page != 240 or end > 256)) or (slot and end > GAME_PAGES):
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
        error = FlashMismatch if (v & 255) == 0xE2 else RuntimeError
        raise error(f"slot {slot}: {cause.get(v & 255, 'bad result')} ({v:08X})")

    def identify(self, writing=False):
        part = self.job(PROBE)
        print(f"6502 JEDEC: {part:06X} {PARTS.get(part,'unrecognized')}")
        if part not in PARTS and writing:
            raise RuntimeError("unrecognized chip: refusing to write")
        return part

    def catalog(self):
        # The CPU streams 32 headers per batch into CHR after the reply word.
        # Include record zero for the default selection, never as a game slot.
        records = []
        for first in (0, 32):
            if self.job(HEADERS, first, 0, 32) not in PARTS:
                raise RuntimeError("unrecognized Flash during header scan")
            n = 32 * HEADER_BYTES // 4
            data = struct.pack(f"<{n}I", *self.read(CHR + 4, n))
            records.extend(data[i:i+HEADER_BYTES] for i in range(0, len(data), HEADER_BYTES))
        return records

    def is_blank(self, slot):
        if not 1 <= slot <= 63:
            raise ValueError("game slots are 1..63")
        try:
            for first in range(0, GAME_PAGES, 64):
                self.job(BLANK, slot, first, min(64, GAME_PAGES-first))
        except FlashMismatch:
            return False
        return True

    def first_free(self, count=1):
        records = self.catalog()
        run = 0
        for slot in range(1, 64):
            if records[slot] == b"\xff" * HEADER_BYTES and self.is_blank(slot):
                run += 1
                if run == count:
                    return slot + 1 - count
            else:
                run = 0
        raise RuntimeError("no completely blank game slot; no data written")

    def list_slots(self):
        records = self.catalog()
        default = preferred_slot(records[0])
        print("Slot  Header    Filename   (* default)")
        for slot, record in enumerate(records[1:], 1):
            state = "valid" if chain_size(records, slot) else "part" if record[128:132] == CONT else (
                "erased" if record == b"\xff" * HEADER_BYTES else "invalid")
            mark = "*" if slot == default else " "
            name = filename(record) if state == "valid" else ""
            print(f"{mark}{slot:02d}   {state:<9} {name}")
        print("Header only. Auto-install also checks all 11 sectors before writing.")

    def delete(self, slot, *, yes=False):
        if not 1 <= slot <= 63:
            raise ValueError("game slots are 1..63")
        records = self.catalog()
        count = chain_size(records, slot)
        if not count:
            raise RuntimeError(f"slot {slot} is not a valid game; refusing to erase")
        change_default = preferred_slot(records[0]) == slot
        fallback = next((i for i in range(1, 64) if i != slot and chain_size(records, i)), 0)
        print(f"Delete slot {slot}: {filename(records[slot])} ({11*count} sectors)")
        if change_default:
            print(f"New default: {fallback or 'none'}")
        if not yes and input("Type DELETE to erase permanently: ").strip() != "DELETE":
            print("Cancelled")
            return
        self.identify(writing=True)
        for part in range(slot, slot+count):
            for page in range(0, GAME_PAGES, 16):
                self.job(ERASE, part, page, 16)  # each erase includes a full blank check
        if change_default:
            if fallback:
                self.transfer(0, default_page(fallback), replace=True)
            else:
                self.job(ERASE, 0, 240, 16)
        print(f"Slot {slot} erased and verified")

    def transfer(self, slot, image, replace=False, verify_only=False):
        images = image if isinstance(image, list) else [image]
        count = len(images)
        if not count or not 0 <= slot <= 64-count or (not slot and count != 1):
            raise ValueError("invalid slot range")
        if any(len(chunk) != (SLOT_BYTES if slot else 256) for chunk in images):
            raise ValueError("invalid slot image")
        if slot:
            records = [b""] * 64
            records[slot:slot+count] = [chunk[:HEADER_BYTES] for chunk in images]
            if chain_size(records, slot) != count:
                raise ValueError("invalid or incomplete N4K1 game")
            if replace and not verify_only:
                if count != 1:
                    raise ValueError("multi-slot games need blank slots; delete the old game first")
                old = self.catalog()[slot]
                if old[128:132] == CONT or (old[128:132] == SLOT_MAGIC and
                        (not valid_header(old) or span(int.from_bytes(old[132:], "little")) > 1)):
                    raise ValueError("refusing to replace part of a game or damaged header")
        self.identify(writing=not verify_only)
        # Never touch the 20 KiB tail outside the 11 game sectors, or the
        # remaining directory sectors. Preflight ALL sectors before programming.
        first = 0 if slot else 0xf0  # preserve the first 60 KiB of flash
        sectors = (len(images[0])+4095)//4096
        if not verify_only:
            if replace:
                # Invalidate the old header before replacing any game data.
                for i in range(sectors):
                    self.job(ERASE, slot, first+i*16, 16)
            else:
                for part in range(slot, slot+count):
                    for i in range(0, sectors*16, 64):
                        self.job(BLANK, part, first+i, min(64, sectors*16-i))
        for i in reversed(range(count)):
            Board._transfer_part(self, slot+i, first, images[i], verify_only)

    def _transfer_part(self, slot, first, image, verify_only):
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


def parse_args(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--channel", type=int, choices=(0, 1), default=0)
    parser.add_argument("--ftd2xx", type=Path, default=j.DEFAULT_DLL, help="path to ftd2xx.dll")
    parser.add_argument("--firmware", type=Path, default=DEFAULT)
    sub = parser.add_subparsers(dest="action", required=True)
    for name in ("id", "status", "menu", "list", "delete", "install", "verify", "default", "select", "check", "load"):
        p = sub.add_parser(name)
        if name == "install":
            p.add_argument("slot", type=int, nargs="?", choices=range(1, 64), metavar="SLOT",
                           help="default: first fully blank slot")
        elif name not in ("id", "status", "menu", "list", "load"):
            p.add_argument("slot", type=int, choices=range(0 if name=="select" else 1,64), metavar="SLOT")
        if name in ("install", "verify", "check", "load"):
            p.add_argument("rom", type=Path)
        if name in ("install", "verify"):
            p.add_argument("--title", help="override the stored filename (128 UTF-8 bytes, defaults to ROM name including extension)")
        if name in ("install", "default"):
            p.add_argument("--replace", action="store_true", help="erase the target sectors first")
        if name == "delete":
            p.add_argument("--yes", action="store_true", help="skip the permanent erase confirmation")
    args = parser.parse_args(argv)
    if args.action == "install" and args.slot is None and args.replace:
        parser.error("--replace needs an explicit game slot")
    return args


def main():
    args = parse_args()
    action = args.action
    if hasattr(args, "rom"):
        raw = args.rom.read_bytes()
        if len(raw) >= 16 and raw[6] & 0xf2 == 0x12:
            print("Warning: battery flag set. PRG RAM is volatile, saves are NOT persisted.", file=sys.stderr)
        if action in ("install", "verify"):
            title = args.rom.name if args.title is None else args.title
            images = slot_images(raw, title, args.slot or 1)
        else:
            cartridge(raw)  # reject unsupported files before opening the cable
    if action in ("id", "list", "install", "verify", "default", "delete") and not args.firmware.is_file():
        raise FileNotFoundError(f"Missing 6502 service firmware: {args.firmware}. "
                                "Extract the complete release or specify --firmware before the command.")
    dev = j.FTDI(args.ftd2xx, args.channel)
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
        elif action in ("list", "delete"):
            try:
                if action == "list":
                    b.list_slots()
                else:
                    b.delete(args.slot, yes=args.yes)
            finally:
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
            b.stage(raw, args.slot)
        elif action == "load":
            b.stage(raw)
        else:
            if args.slot is None:
                try:
                    args.slot = b.first_free(len(images))
                    images = slot_images(raw, title, args.slot)
                except Exception:
                    b.menu()
                    raise
                print(f"Auto-selected blank slot {args.slot}")
            b.transfer(args.slot, images, getattr(args, "replace", False), action=="verify")
            b.select(args.slot)
    finally:
        dev.close()


if __name__ == "__main__":
    main()
