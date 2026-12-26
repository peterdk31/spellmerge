# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/gardens_rim_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gardens_rim_art as gra  # noqa: E402
import pixel_grid  # noqa: E402


class GardensRimArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(gra.main(["--check"]), 0, "run tools/gardens_rim_art.py and commit its files")

    def test_every_piece_is_of_the_palette_with_a_window_lit(self) -> None:
        palette, amber = set(pixel_grid.palette()), set(gra.FIRE) | set(gra.SPARK)
        for path, draw in gra.looks().items():
            colours = {c for row in draw().pixels for c in row} - {None}
            self.assertTrue(colours and colours <= palette, f"{path}: palette colours only: {colours - palette}")
            self.assertTrue(colours & amber, f"{path}: somebody is in")


if __name__ == "__main__":
    unittest.main()
