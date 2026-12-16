import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "tools"))
import virtual_controller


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
