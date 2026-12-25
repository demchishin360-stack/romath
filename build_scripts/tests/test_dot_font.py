import struct
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import dot_font


class DotFontTests(unittest.TestCase):
    def test_faces_cover_interface_characters(self):
        cyrillic = "".join(map(chr, range(0x410, 0x450))) + "Ёё"
        ascii_printable = "".join(map(chr, range(0x21, 0x7F)))
        for text_face in (False, True):
            missing = set(cyrillic + ascii_printable) - set(
                dot_font.glyph_map(text_face))
            self.assertEqual(missing, set())

    def test_only_the_text_face_keeps_letter_case(self):
        interface, text = dot_font.glyph_map(False), dot_font.glyph_map(True)
        letters = map(chr, [*range(0x61, 0x7B), *range(0x430, 0x450)])
        for letter in letters:
            self.assertEqual(interface[letter], interface[letter.upper()])
            self.assertNotEqual(text[letter], text[letter.upper()], letter)

    def test_committed_fonts_match_the_generator(self):
        fonts = Path(__file__).resolve().parents[2] / "assets/fonts"
        for family, fixed in (("RomathDot", False), ("RomathDotText", True)):
            for style, (weight, radius) in dot_font.WEIGHTS.items():
                data = dot_font.build_text(family, style, weight, radius, fixed)
                self.assertEqual(dot_font.checksum(data), 0xB1B0AFBA)
                self.assertEqual(
                    (fonts / f"{family}-{style}.ttf").read_bytes(), data)
        icons = dot_font.build_icons()
        self.assertEqual(struct.unpack(">I", icons[:4])[0], 0x10000)
        self.assertEqual((fonts / "RomathIcons.ttf").read_bytes(), icons)


if __name__ == "__main__":
    unittest.main()
