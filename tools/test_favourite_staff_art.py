# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/favourite_staff_art.py:  python3 -m unittest discover -s tools -p 'test_*.py'"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import favourite_staff_art as art  # noqa: E402


class FavouriteStaffArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/favourite_staff_art.py and commit its PNGs")

    def test_the_still_sheet_is_the_head_with_eyes_on_it_in_every_frame(self) -> None:
        head, still = art._head(), art.still()
        self.assertEqual((still.width, still.height), (head.width, head.height))
        side = head.height // 4
        for row in range(4):
            for column in range(16):
                changed = sum(head.pixels[y][x] != still.pixels[y][x] for y in range(row * side, (row + 1) * side) for x in range(column * side, (column + 1) * side))
                self.assertTrue(10 < changed < 200, f"frame {column}, {row}: {changed} pixels of eyes")


if __name__ == "__main__":
    unittest.main()
