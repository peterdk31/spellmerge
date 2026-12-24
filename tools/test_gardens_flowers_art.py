# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/gardens_flowers_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gardens_flowers_art as gfa  # noqa: E402
import pixel_grid  # noqa: E402
from staff_art import RAMPS  # noqa: E402


class GardensFlowersArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(gfa.main(["--check"]), 0, "run tools/gardens_flowers_art.py and commit its files")

    def test_palette_only_and_no_player_colour(self) -> None:
        palette, player = set(pixel_grid.palette()), {c for ramp in RAMPS for c in ramp}
        for element in gfa.HEADS:
            colours = {c for row in gfa.sheet(element).pixels for c in row} - {None}
            self.assertTrue(colours and colours <= palette, f"{element}: palette colours only")
            self.assertFalse(colours & player, f"{element}: no player colour")

    def test_the_leaves_fill_their_cell_and_stay_inside_it_and_a_burnt_clump_bares_the_soil(self) -> None:
        for element in gfa.HEADS:
            for which in range(2):
                full, closed, bare = (gfa.clump(element, which, frame) for frame in (0, 22, 5))
                for name, rows in (("open", full), ("closed", closed)):
                    # Its foot rows: a cell (16 units) wide, no leaf over the kerb.
                    across = [x for x in range(gfa.W) if any(row[x] is not None for row in rows[-6:])]
                    self.assertEqual((8, 39), (across[0], across[-1]), f"{element} {which} {name}: its cell, no more")
                left = sum(c is not None for row in bare for c in row)
                self.assertLess(left * 8, sum(c is not None for row in full for c in row), f"{element} {which}: burnt down")

    def test_an_open_clump_lives_and_each_element_in_its_own_way(self) -> None:
        for element in gfa.HEADS:
            lives = [[gfa.clump(element, which, 0, alive) for alive in range(gfa.ALIVE)] for which in range(2)]
            self.assertTrue(any(frame != life[0] for life in lives for frame in life), f"{element}: it moves")


if __name__ == "__main__":
    unittest.main()
