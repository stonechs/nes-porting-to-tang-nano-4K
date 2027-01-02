import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import virtual_controller


class ControllerLaunchTests(unittest.TestCase):
    @patch.object(sys, "platform", "win32")
    @patch.object(sys, "executable", "Python 312/python.exe")
    @patch.object(sys, "argv", ["pad.py", "--channel", "1", "--ftd2xx", "USB DLL/ftd2xx.dll"])
    @patch.object(Path, "is_file", return_value=True)
    @patch.object(virtual_controller.subprocess, "CREATE_NO_WINDOW", 0x08000000, create=True)
    @patch.object(virtual_controller.subprocess, "Popen")
    @patch.object(virtual_controller, "FTDI")
    def test_console_launcher_hands_off_before_opening_jtag(self, ftdi, popen, is_file):
        self.assertEqual(virtual_controller.main(), 0)
        popen.assert_called_once_with(
            [str(Path("Python 312/pythonw.exe")), "-B",
             str(Path(virtual_controller.__file__).resolve()), *sys.argv[1:]],
            creationflags=0x08000000,
        )
        ftdi.assert_not_called()

    @patch.object(sys, "platform", "win32")
    @patch.object(sys, "executable", "Python 312/PYTHONW.EXE")
    @patch.object(virtual_controller.subprocess, "Popen")
    def test_windowed_python_does_not_relaunch(self, popen):
        self.assertFalse(virtual_controller.launch_windowed())
        popen.assert_not_called()

    @patch.object(sys, "argv", ["pad.pyw"])
    @patch.object(virtual_controller, "launch_windowed", return_value=False)
    @patch.object(Path, "is_file", return_value=True)
    @patch.object(virtual_controller, "FTDI", side_effect=RuntimeError("FT_Open failed"))
    @patch.object(virtual_controller.messagebox, "showerror")
    def test_connection_failure_is_visible_without_a_terminal(self, showerror, *_):
        self.assertEqual(virtual_controller.main(), 1)
        showerror.assert_called_once()
        self.assertIn("FT_Open failed", showerror.call_args.args[1])


class VirtualControllerMappingTests(unittest.TestCase):
    def test_each_key_matches_nes_serial_bit_order(self):
        expected = {
            "z": 0x01,
            "x": 0x02,
            "space": 0x04,
            "Return": 0x08,
            "Up": 0x10,
            "Down": 0x20,
            "Left": 0x40,
            "Right": 0x80,
        }
        for key, state in expected.items():
            with self.subTest(key=key):
                self.assertEqual(virtual_controller.key_state({key}), state)

    def test_simultaneous_keys_are_combined_in_one_bitmap(self):
        self.assertEqual(
            virtual_controller.key_state({"z", "Up", "Right"}),
            0x91,
        )

    def test_released_keys_produce_zero(self):
        self.assertEqual(virtual_controller.key_state(set()), 0)

    def test_user1_token_contains_opcode_and_full_state(self):
        self.assertEqual(virtual_controller.pad_token(0x91), 0x107000091)

    def test_pad_token_rejects_values_outside_one_byte(self):
        with self.assertRaises(ValueError):
            virtual_controller.pad_token(0x100)


if __name__ == "__main__":
    unittest.main()
