"""Memory-only host regression. No USB device or board is opened."""
from pathlib import Path
import struct
import sys
import unittest
from unittest.mock import Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "flash"))
import nes_flash as f


def game(mapper=1, banks=8, chr_rom=0, options=0):
    header = b"NES\x1a" + bytes([banks, chr_rom, (mapper << 4) | options]) + bytes(9)
    return header + b"".join(bytes([n])*16384 for n in range(banks)) + bytes(8192*chr_rom)


class Memory(f.Board):
    def __init__(self):
        self.index = 0
        self.prg = [bytearray(65536) for _ in range(4)]
        self.meta = {}
        self.held = False

    def hold(self, enabled):
        self.held = enabled

    def wait(self):
        return 0, False

    def write(self, addr, words):
        assert self.held
        if addr == f.PAGE:
            self.index = words[0]
        elif addr == 0:
            self.prg[self.index][:] = struct.pack(f"<{len(words)}I", *words)
        else:
            self.meta[addr] = words

    def read(self, addr, count=1):
        assert self.held
        if addr == f.PAGE:
            return [f.PAGE_ID | self.index]
        if addr == 0:
            return list(struct.unpack(f"<{count}I", self.prg[self.index]))
        return self.meta[addr]


class TestBanked(unittest.TestCase):
    def test_sizes_and_pages(self):
        for mapper in (1, 2):
            for n in (2, 4, 8, 16):
                board = Memory()
                raw = game(mapper, n, options=1)
                board.stage(raw)
                self.assertFalse(board.held)
                self.assertEqual(board.index, 0)
                self.assertEqual(b"".join(board.prg)[:len(raw)-16], raw[16:])
                self.assertEqual(board.meta[f.CHR], [0]*2048)
                expected = 0xc000 | ((n.bit_length()-1)<<8) | mapper
                self.assertEqual(board.meta[f.FLAGS], [expected, f.MAGIC])
                board.meta[f.FLAGS][0] |= 56 << 16
                board.hold(True)
                board.stage(raw, 56)
                board.prg[0][99] ^= 1
                board.hold(True)
                with self.assertRaisesRegex(RuntimeError, "mismatch"):
                    board.stage(raw, 56)
                self.assertTrue(board.held)
                self.assertEqual(board.index, 0)

    def test_rejections(self):
        for raw in (game(3), game(1, 3), game(2, 32), game(1, 4, 1), game(2, 2, 1),
                    game(options=4), game(options=8), game()[:-1], game()+b"extra"):
            with self.assertRaises(ValueError):
                f.cartridge(raw)
        for idx, value in ((7, 8), (8, 2)):
            rom = bytearray(game())
            rom[idx] = value
            with self.assertRaises(ValueError):
                f.cartridge(rom)
        with self.assertRaises(ValueError):
            f.slot_images(game(2, 16), "test.nes", 57)
        self.assertEqual(f.parse_args(["load", "test.nes"]).action, "load")

    def test_allocation(self):
        board = Mock()
        records = [b"\xff"*136]*64
        records[3] = bytes(136)
        board.catalog.return_value = records
        board.is_blank.side_effect = lambda slot: slot != 5
        self.assertEqual(f.Board.first_free(board, 4), 6)

    def test_publication_order(self):
        images = f.slot_images(game(2, 16), "test.nes", 56)
        board = Mock()
        f.Board.transfer(board, 56, images)
        calls = [c.args for c in board.job.call_args_list]
        self.assertEqual([a[0] for a in calls[:24]], [f.BLANK]*24)
        self.assertEqual(calls[-1], (f.PROGRAM, 56, 0, 1, images[0][:256]))
        for i in range(8):
            payload = b"".join(a[4] for a in calls if a[0] == f.PROGRAM and a[1] == 56+i)
            self.assertEqual(payload, images[i][256:]+images[i][:256])
        for bad in (images[:-1], images[::-1], images[:2]+images[1:2]+images[3:]):
            with self.assertRaises(ValueError):
                f.Board.transfer(Mock(), 56, bad)
        board = Mock()
        board.job.side_effect = [0]*23+[f.FlashMismatch()]
        with self.assertRaises(f.FlashMismatch):
            f.Board.transfer(board, 56, images)
        self.assertTrue(all(c.args[0] == f.BLANK for c in board.job.call_args_list))

    def test_erase_and_replace_guards(self):
        board = Mock()
        records = [b"\xff"*136]*64
        parts = f.slot_images(game(), "test.nes", 3)
        records[3:7] = [p[:136] for p in parts]
        board.catalog.return_value = records
        self.assertEqual(f.chain_size(records, 3), 4)
        for index in range(3, 7):
            with self.assertRaises(ValueError):
                f.Board.transfer(board, index, f.slot_image(game(2, 2), "new"), replace=True)
        with self.assertRaises(ValueError):
            f.Board.transfer(board, 3, parts, replace=True)
        with self.assertRaises(RuntimeError):
            f.Board.delete(board, 4, yes=True)
        records[6] = records[3]
        with self.assertRaises(RuntimeError):
            f.Board.delete(board, 3, yes=True)
        board.job.assert_not_called()
        records[6] = parts[3][:136]
        f.Board.delete(board, 3, yes=True)
        self.assertEqual([c.args for c in board.job.call_args_list],
                         [(f.ERASE, slot, page, 16) for slot in range(3, 7)
                          for page in range(0, 176, 16)])
