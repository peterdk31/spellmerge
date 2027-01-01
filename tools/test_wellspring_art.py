# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/wellspring_art.py:  python3 -m unittest discover -s tools -p 'test_*.py'"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import wellspring_art as art  # noqa: E402


class WellspringArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/wellspring_art.py and commit its PNGs")

    def test_the_mana_rises_with_each_level_and_fills_the_glass(self) -> None:
        sheet, side = art.store(), art.FRAME
        for ripple in range(art.RIPPLES):
            drawn = [sum(sheet.pixels[ripple * side + y][level * side + x] is not None for y in range(side) for x in range(side)) for level in range(art.LEVELS)]
            self.assertEqual(drawn[0], 0, "none of it")
            self.assertEqual(drawn, sorted(set(drawn)), "more in each")


if __name__ == "__main__":
    unittest.main()
