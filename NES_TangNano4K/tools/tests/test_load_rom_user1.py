import importlib.util
from pathlib import Path
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("load_rom_user1", ROOT / "dist/V2.0.8/load_rom_user1.py")
loader = importlib.util.module_from_spec(spec)
import sys
sys.path.insert(0, str(ROOT / "dist/V2.0.8"))
spec.loader.exec_module(loader)


def make_rom(prg=1, chr=1, flags6=0, flags7=0):
    header = b"NES\x1a" + bytes([prg, chr, flags6, flags7]) + bytes(8)
    program = bytes(range(256)) * (prg * 64)
    graphics = bytes(reversed(range(256))) * (chr * 32)
    return header + program + graphics


class LoaderTests(unittest.TestCase):
    def test_16k_mirror_and_chr_ram(self):
        rom = make_rom(prg=1, chr=0, flags6=1)
        payload = loader.ines_to_payload(rom)
        self.assertEqual(len(payload), 73736)
        self.assertEqual(payload[:65536], rom[16:] * 4)
        self.assertEqual(payload[65536:73728], bytes(8192))
        self.assertEqual(struct.unpack_from("<II", payload, 73728), (0xC000, 0x4C53454E))

    def test_32k_chr_rom(self):
        rom = make_rom(prg=2, chr=1)
        payload = loader.ines_to_payload(rom)
        self.assertEqual(payload[:65536], rom[16:16+32768] * 2)
        self.assertEqual(payload[65536:73728], rom[16+32768:])
        self.assertEqual(struct.unpack_from("<II", payload, 73728), (0x100, 0x4C53454E))

    def test_header_and_size_rejections(self):
        rom = make_rom()
        for invalid in (b"", b"bad" + rom, rom[:-1], rom + b"\0",
                        make_rom(flags6=0x10), make_rom(flags7=0x10),
                        make_rom(flags7=0x08), make_rom(flags6=4),
                        make_rom(flags6=8), make_rom(prg=0), make_rom(prg=3),
                        make_rom(chr=2)):
            with self.subTest(header=invalid[:16], length=len(invalid)):
                with self.assertRaises(ValueError):
                    loader.ines_to_payload(invalid)

    def test_file_loading_and_bin_alignment(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            rom = make_rom()
            (path / "game.NES").write_bytes(rom)
            self.assertEqual(loader.load_image(path / "game.NES"), (loader.ines_to_payload(rom), len(rom)))
            (path / "raw.bin").write_bytes(b"abc")
            self.assertEqual(loader.load_image(path / "raw.bin"), (b"abc\0", 3))
            for data in (b"", bytes(73737)):
                (path / "raw.bin").write_bytes(data)
                with self.assertRaises(ValueError):
                    loader.load_image(path / "raw.bin")

    def test_local_mario_reference(self):
        rom = ROOT / "roms/mario.NES"
        payload = ROOT / "roms/mario.payload.bin"
        if not rom.exists() or not payload.exists():
            self.skipTest("local Mario reference files unavailable")
        self.assertEqual(loader.load_image(rom)[0], payload.read_bytes())


if __name__ == "__main__":
    unittest.main()
