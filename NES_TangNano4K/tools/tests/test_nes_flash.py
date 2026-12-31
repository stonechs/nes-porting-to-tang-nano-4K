"""Offline tests for the 6502 service transport and compact slot format."""
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock, call, patch
from contextlib import redirect_stderr
from io import StringIO

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "flash"))
import nes_flash as f


def rom(banks=2, chr_banks=1):
    header = b"NES\x1a" + bytes([banks, chr_banks, 1]) + bytes(9)
    return header + bytes(range(256)) * (64*banks) + b"\xa5" * (8192*chr_banks)


class TestGameFlash(unittest.TestCase):
    def test_mirror_and_reserved_tail(self):
        for banks in (1, 2):
            for chr_banks in (0, 1):
                raw = rom(banks, chr_banks)
                image = f.slot_image(raw, "game.nes")
                self.assertEqual(len(image), 0xa100)
                payload = f.j.ines_to_payload(raw)
                self.assertEqual(image[:128], b"game.nes".ljust(128, b"\0"))
                self.assertEqual(image[128:136], b"N4K1" + payload[-8:-4])
                self.assertEqual(image[136:256], b"\xff"*120)
                self.assertEqual(image[0x100:0x8100]*2, payload[:0x10000])
                self.assertEqual(image[0x8100:], payload[0x10000:-8])

    def test_selector_and_tag(self):
        for slot in (0, 1, 63):
            code = f.selector(slot)
            self.assertEqual(code[:7], bytes([0xA9, slot, 0x85, 2, 0x8D, 3, 0x50]))
            self.assertEqual(len(code), 16)
            self.assertEqual(code[-4:-2], b"\xf0\xff")
            original = f.j.ines_to_payload(rom())
            tagged = f.tagged_payload(rom(), slot)
            self.assertEqual(tagged[:f.FLAGS+2], original[:f.FLAGS+2])
            self.assertEqual(tagged[f.FLAGS+2], slot)
            self.assertEqual(tagged[f.FLAGS+3:], original[f.FLAGS+3:])
        for slot in (-1, 64):
            with self.assertRaises(ValueError):
                f.selector(slot)

    def test_metadata_only_poll_and_hand_off(self):
        board = Mock()
        board.status.side_effect = [(f.SERVICE, True), (f.LOADING, False), (2 << 16, True)]
        self.assertEqual(f.Board.wait(board), (2 << 16, True))
        board.read.return_value = [2 << 16, f.MAGIC]
        self.assertEqual(f.Board.status(board), (2 << 16, True))
        board.read.assert_called_once_with(f.FLAGS, 2)

    def test_selector_uses_only_prg_and_meta(self):
        board = Mock()
        board.wait.side_effect = [(0, False), (2 << 16, True)]
        board.status.side_effect = [(f.SERVICE, True), (f.LOADING, False)]
        board._launch.side_effect = lambda code: f.Board._launch(board, code)
        f.Board.select(board, 2, resume=False)
        self.assertEqual([c.args[0] for c in board.checked.call_args_list],
                         [f.VALID, 0x7ff0, f.FLAGS])
        self.assertEqual([c.args[0] for c in board.hold.call_args_list], [True, False, True])
        board.read.assert_not_called()

    def test_reply_read_after_service_halt(self):
        board = Mock()
        code = bytearray(1024)
        code[-3] = 0xfc
        board.firmware.read_bytes.return_value = bytes(code)
        board.wait.side_effect = [(0, False), (0, False)]
        board.read.return_value = [0x85601680]
        self.assertEqual(f.Board.job(board, f.PROBE), 0x856016)
        self.assertEqual([c.args[0] for c in board.checked.call_args_list],
                         [f.VALID, f.CHR, 0x7c00, 0x7b00, f.FLAGS])
        self.assertEqual([c[0] for c in board.method_calls[-3:]], ["wait", "hold", "read"])
        board.hold.assert_called_with(True)
        board.read.assert_called_once_with(f.CHR)
        board.wait.side_effect = [(0, False), (0, False)]
        board.read.return_value = [0x001234e2]
        with self.assertRaisesRegex(RuntimeError, "compare mismatch"):
            f.Board.job(board, f.PROBE)

    def test_filename_boundaries(self):
        for size in (1, 127, 128, 129):
            name = "Z" * size
            field = f.slot_image(rom(), name)[:128]
            self.assertEqual(field.rstrip(b"\0"), name[:128].encode())
        name = "a" * 126 + "文.nes"
        self.assertEqual(f.slot_image(rom(), name)[:128], b"a"*126 + b"\0\0")
        for name in ("", " ", "foo\0bar"):
            with self.assertRaises(ValueError):
                f.slot_image(rom(), name)

    def test_unsafe_image_rejected_before_erase(self):
        for index in (128, 135):
            image = bytearray(f.slot_image(rom(), "Game.NES"))
            image[index] ^= 1
            board = Mock()
            with self.assertRaises(ValueError):
                f.Board.transfer(board, 1, image, replace=True)
            board.identify.assert_not_called()
            board.job.assert_not_called()

    def test_replace_publishes_only_after_payload(self):
        board = Mock()
        board.catalog.return_value = [b"\xff"*136]*64
        board.job.side_effect = [0]*11 + [0, RuntimeError("verify failed")]
        with self.assertRaises(RuntimeError):
            f.Board.transfer(board, 3, f.slot_image(rom(), "demo.nes"), replace=True)
        self.assertEqual([call.args[2] for call in board.job.call_args_list[:11]], list(range(0,176,16)))
        self.assertFalse(any(call.args[:3] == (f.PROGRAM,3,0) for call in board.job.call_args_list))

    def test_menu_stub_and_status(self):
        board = Mock()
        board.wait.return_value = (f.MENU, False)
        f.Board.menu(board)
        self.assertEqual(board._launch.call_args.args[0][1], 64)
        board.status.return_value = (f.MENU, False)
        self.assertEqual(f.Board.wait(board), (f.MENU, False))
        board.wait.return_value = (0, False)
        with self.assertRaises(RuntimeError):
            f.Board.menu(board)

    def test_install_cli(self):
        self.assertIsNone(f.parse_args(["install", "test.nes"]).slot)
        self.assertEqual(f.parse_args(["install", "63", "test.nes", "--replace"]).slot, 63)
        self.assertTrue(f.parse_args(["delete", "1", "--yes"]).yes)
        for argv in (["install", "test.nes", "--replace"], ["delete", "0"], ["delete", "64"]):
            with redirect_stderr(StringIO()), self.assertRaises(SystemExit):
                f.parse_args(argv)

    def test_batched_headers(self):
        board = Mock()
        board.job.return_value = 0x856016
        records = [bytes([i])*136 for i in range(64)]
        board.read.side_effect = [[i*0x01010101 for i in range(start, start+32)
                                   for _ in range(34)] for start in (0, 32)]
        self.assertEqual(f.Board.catalog(board), records)
        self.assertEqual(board.job.call_args_list, [call(f.HEADERS, i, 0, 32) for i in (0, 32)])
        self.assertEqual(board.read.call_args_list, [call(f.CHR+4, 1088)]*2)
        for slot, page, count in ((0, 1, 1), (32, 0, 33), (63, 0, 2)):
            with self.assertRaises(ValueError):
                f.Board.job(None, f.HEADERS, slot, page, count)

    def test_first_free_skips_damaged_and_partial(self):
        board = Mock()
        records = [b"\xff"*136]*64
        records[1] = bytes(136)
        records[2] = f.slot_image(rom(), "test.nes")[:136]
        board.catalog.return_value = records
        board.is_blank.side_effect = [False, True]
        self.assertEqual(f.Board.first_free(board), 4)
        self.assertEqual(board.is_blank.call_args_list, [call(3), call(4)])
        board.is_blank.side_effect = None
        board.is_blank.return_value = False
        with self.assertRaisesRegex(RuntimeError, "no completely blank"):
            f.Board.first_free(board)
        board.job.assert_not_called()

    def test_blank_scan_fail_closed(self):
        board = Mock()
        self.assertTrue(f.Board.is_blank(board, 63))
        self.assertEqual(board.job.call_args_list, [call(f.BLANK, 63, i, n)
                         for i, n in ((0, 64), (64, 64), (128, 48))])
        board.job.side_effect = [f.FlashMismatch(), TimeoutError()]
        self.assertFalse(f.Board.is_blank(board, 1))
        with self.assertRaises(TimeoutError):
            f.Board.is_blank(board, 1)

    def test_delete_guards(self):
        board = Mock()
        records = [b"\xff"*136]*64
        records[2] = f.slot_image(rom(), "test.nes")[:136]
        board.catalog.return_value = records
        with self.assertRaises(ValueError):
            f.Board.delete(board, 0, yes=True)
        with self.assertRaises(RuntimeError):
            f.Board.delete(board, 3, yes=True)
        with patch("builtins.input", return_value="no"):
            f.Board.delete(board, 2)
        board.identify.assert_not_called()
        board.identify.side_effect = RuntimeError("unknown chip")
        with self.assertRaises(RuntimeError):
            f.Board.delete(board, 2, yes=True)
        board.job.assert_not_called()
        board.transfer.assert_not_called()

    def test_delete_exact_range_and_default(self):
        for default, others in ((1, [1]), (63, [7, 3]), (63, [])):
            board = Mock()
            records = [b"\xff"*136]*64
            records[0] = f.default_page(default)[:136]
            for i in [63] + others:
                records[i] = f.slot_image(rom(), "test.nes")[:136]
            board.catalog.return_value = records
            with patch("builtins.input", return_value="DELETE"):
                f.Board.delete(board, 63)
            expected = [call(f.ERASE, 63, i, 16) for i in range(0, 176, 16)]
            if not others:
                expected.append(call(f.ERASE, 0, 240, 16))
            self.assertEqual(board.job.call_args_list, expected)
            if default == 63 and others:
                board.transfer.assert_called_once_with(0, f.default_page(3), replace=True)
            else:
                board.transfer.assert_not_called()

    def test_bad_inputs(self):
        for s in (-1, 0, 64):
            with self.assertRaises(ValueError):
                f.default_page(s)
        with self.assertRaises(ValueError):
            f.slot_image(rom(3), "game.nes")
        self.assertEqual(f.default_page(63)[:4], b'N4K?')

    def test_preflight_all_before_program(self):
        board = Mock()
        board.job.side_effect = [0, 0, RuntimeError("occupied")]
        with self.assertRaises(RuntimeError):
            f.Board.transfer(board, 3, f.slot_image(rom(), "game.nes"))
        self.assertEqual([call.args[0] for call in board.job.call_args_list],
                         [f.BLANK]*3)

    def test_page_boundaries(self):
        board = Mock()
        image = f.slot_image(rom(), "game.nes")
        f.Board.transfer(board, 63, image)
        calls = [c.args for c in board.job.call_args_list if c.args[0] == f.PROGRAM]
        self.assertEqual([a[1:4] for a in calls], [(63,1,64),(63,65,64),(63,129,32),(63,0,1)])
        self.assertEqual(b''.join(a[4] for a in calls), image[256:] + image[:256])
        self.assertNotIn(f.ERASE, [c.args[0] for c in board.job.call_args_list])

    def test_reserved_directory_sector(self):
        board = Mock()
        f.Board.transfer(board, 0, f.default_page(1), replace=True)
        self.assertEqual(board.job.call_args_list[0].args, (f.ERASE,0,240,16))
        self.assertEqual(board.job.call_args_list[1].args[:4], (f.PROGRAM,0,240,1))

    def test_verify_is_read_only(self):
        board = Mock()
        f.Board.transfer(board, 2, f.slot_image(rom(), "game.nes"), verify_only=True)
        self.assertEqual([c.args[0] for c in board.job.call_args_list], [f.VERIFY]*3)

    def test_invalid_job_rejected_before_io(self):
        for args in [(3,1,1,16), (2,3,252,64), (1,64,0,1), (2,1,0,1), (3,0,0,16), (3,2,176,16)]:
            with self.assertRaises(ValueError):
                f.Board.job(None,*args)


if __name__ == "__main__":
    unittest.main()
