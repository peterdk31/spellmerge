# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/bell_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bell_art  # noqa: E402
import pixel_grid  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

PLAYER = {c for ramp in RAMPS for c in ramp}


class BellArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw_in_the_palette(self) -> None:
        palette = set(pixel_grid.palette())
        drawn = {}
        for path, draw in bell_art.files().items():
            picture = draw()
            drawn[path.name] = picture.pixels
            self.assertEqual(path.read_bytes(), picture.svg().encode("utf-8"), f"run tools/bell_art.py and commit {path.name}")
            self.assertEqual((picture.width, picture.height), (bell_art.SIZE[0] * 2, bell_art.SIZE[1] * 2), path.name)
            colours = {c for row in picture.pixels for c in row} - {None}
            self.assertTrue(colours <= palette and not colours & PLAYER, f"{path.name}: palette colours, no player's")
        bell = drawn["bell@2x.svg"]
        for y, row in enumerate(bell):
            for x, colour in enumerate(row):
                if colour is None or colour == OUTLINE:
                    continue
                for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    self.assertIsNotNone(bell[y + dy][x + dx], f"({x}, {y}) closed in")
        for name in ("bell_runes@2x.svg", "bell_cracks@2x.svg"):
            for y, row in enumerate(drawn[name]):
                for x, colour in enumerate(row):
                    self.assertTrue(colour is None or bell[y][x] is not None, f"{name}: ({x}, {y}) on the bell")


if __name__ == "__main__":
    unittest.main()
