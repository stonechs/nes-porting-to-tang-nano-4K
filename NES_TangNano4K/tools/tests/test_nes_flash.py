"""Offline tests for the 6502 service transport and compact slot format."""
import binascii
from pathlib import Path
import struct
import sys
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "flash"))
import nes_flash as f


def rom(banks=2, chr_banks=1):
    header = b"NES\x1a" + bytes([banks, chr_banks, 1]) + bytes(9)
    return header + bytes(range(256)) * (64*banks) + b"\xa5" * (8192*chr_banks)


class TestGameFlash(unittest.TestCase):
    def test_mirror_and_crc(self):
        for banks in (1, 2):
            for chr_banks in (0, 1):
                raw = rom(banks, chr_banks)
                image = f.slot_image(raw)
                self.assertEqual(len(image), 0xa100)
                expanded = image[:32768] + image[:0xa004]
                self.assertEqual(expanded + b'NESL', f.j.ines_to_payload(raw))
                crc, inv = struct.unpack(">HH", image[0xa004:0xa008])
                self.assertEqual(crc, binascii.crc_hqx(expanded, 65535))
                self.assertEqual(crc ^ inv, 65535)
                self.assertFalse(image[0xa003] & 128)

    def test_bad_inputs(self):
        for s in (-1, 0, 64):
            with self.assertRaises(ValueError):
                f.default_page(s)
        with self.assertRaises(ValueError):
            f.slot_image(rom(3))
        self.assertEqual(f.default_page(63)[:4], b'N4K?')

    def test_preflight_all_before_program(self):
        board = Mock()
        board.job.side_effect = [0, 0, RuntimeError("occupied")]
        with self.assertRaises(RuntimeError):
            f.Board.transfer(board, 3, f.slot_image(rom()))
        self.assertEqual([call.args[0] for call in board.job.call_args_list],
                         [f.BLANK]*3)

    def test_page_boundaries(self):
        board = Mock()
        image = f.slot_image(rom())
        f.Board.transfer(board, 63, image)
        calls = [c.args for c in board.job.call_args_list if c.args[0] == f.PROGRAM]
        self.assertEqual([a[1:4] for a in calls], [(63,0,64),(63,64,64),(63,128,33)])
        self.assertEqual(b''.join(a[4] for a in calls), image)
        self.assertNotIn(f.ERASE, [c.args[0] for c in board.job.call_args_list])

    def test_reserved_directory_sector(self):
        board = Mock()
        f.Board.transfer(board, 0, f.default_page(1), replace=True)
        self.assertEqual(board.job.call_args_list[0].args, (f.ERASE,0,240,16))
        self.assertEqual(board.job.call_args_list[1].args[:4], (f.PROGRAM,0,240,1))

    def test_verify_is_read_only(self):
        board = Mock()
        f.Board.transfer(board, 2, f.slot_image(rom()), verify_only=True)
        self.assertEqual([c.args[0] for c in board.job.call_args_list], [f.VERIFY]*3)

    def test_invalid_job_rejected_before_io(self):
        for args in [(3,1,1,16), (2,3,252,64), (1,64,0,1), (2,1,0,1), (3,0,0,16), (3,2,176,16)]:
            with self.assertRaises(ValueError):
                f.Board.job(None,*args)


if __name__ == "__main__":
    unittest.main()
