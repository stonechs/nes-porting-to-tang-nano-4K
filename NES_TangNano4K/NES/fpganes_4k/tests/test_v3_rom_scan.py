import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / "dist" / "V3.0.0"))
from load_rom_user1 import decode_scan_word


class ScanTests(unittest.TestCase):
    def test_shifted_words(self):
        for word in (0, 1, 0x80000000, 0xFFFFFFFF, 0x40A9D878, 0xA220008D):
            shifted = word << 1
            response = bytearray()
            for i in range(4):
                byte = (shifted >> (8 * i)) & 255
                response.extend(((byte & 127) << 1, (byte >> 7) << 7))
            response.append(((shifted >> 32) & 1) << 7)
            self.assertEqual(decode_scan_word(response), word)


if __name__ == "__main__":
    unittest.main()
