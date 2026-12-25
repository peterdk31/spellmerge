# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/weathercock_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_grid  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402
import weathercock_art as art  # noqa: E402
from staff_art import RAMPS  # noqa: E402

load_tests = side_by_side.load_tests

PLAYER = {c for ramp in RAMPS for c in ramp}


class WeathercockArtTest(unittest.TestCase):
    SLOW = 10

    @classmethod
    def setUpClass(cls) -> None:
        cls.drawn = {path: draw() for path, draw in art.files().items()}

    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/weathercock_art.py and commit its files")

    def test_palette_only_and_no_player_colour(self) -> None:
        palette = set(pixel_grid.palette())
        for path, sheet in self.drawn.items():
            colours = {c for row in sheet.pixels for c in row} - {None}
            self.assertTrue(colours <= palette, f"{path.name}: palette colours only ({colours - palette})")
            self.assertFalse(colours & PLAYER, f"{path.name}: no player colour")

    def test_the_face_has_its_frames(self) -> None:
        width, height = (side * sr.DETAIL for side in art.FACE_SIZE)
        size = {path.name: (sheet.width, sheet.height) for path, sheet in self.drawn.items()}
        self.assertEqual(size["eyes@2x.png"], (width * 10, height * 4), "ten looks by four rows")
        self.assertEqual(size["brows@2x.png"], (width * 5, height), "five moods, one row")


if __name__ == "__main__":
    unittest.main()
