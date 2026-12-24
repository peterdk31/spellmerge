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
        for element in gfa.ELEMENTS:
            colours = {c for row in gfa.sheet(element).pixels for c in row} - {None}
            self.assertTrue(colours and colours <= palette, f"{element}: palette colours only")
            self.assertFalse(colours & player, f"{element}: no player colour")

    def test_a_clump_fills_its_cell_and_a_burnt_one_bares_the_soil(self) -> None:
        for element in gfa.ELEMENTS:
            for which in range(2):
                full, resting, bare = (gfa.clump(element, which, frame) for frame in (0, gfa.RESTING, 5))
                filled = [sum(c is not None for row in rows for c in row) for rows in (full, resting, bare)]
                # A cell is 32 pixels: x 8 to 39 of the frame, the last 32 rows.
                cell = sum(c is not None for row in full[-30:] for c in row[10:38])
                self.assertGreater(cell, 30 * 28 * 0.95, f"{element} {which}: hardly any soil shows")
                self.assertLess(filled[1] * 4, filled[0], f"{element} {which}: the border at rest is a few leaves")
                self.assertLess(filled[2] * 8, filled[0], f"{element} {which}: burnt down")

    def test_the_blooms_are_of_several_sizes_and_tilts_and_stand_off_the_line(self) -> None:
        places = [place for clump in gfa.FLOWERS for place in clump]
        self.assertGreaterEqual(len({size for *_rest, size, _tilt in places}), 4)
        self.assertTrue({tilt > 0 for *_rest, tilt in places} == {True, False})
        for element in gfa.ELEMENTS:
            for x, up, stem, size, tilt in places:
                tops = [up + stem - dy for _dx, dy in gfa._bloom(element, size, tilt, 0.25)]
                # A spike's stem is 2 shorter.
                self.assertLess(max(tops) - (2 if element == "lightning" else 0), gfa.H, f"{element} at {x}: whole in its frame")

    def test_an_open_clump_lives_and_each_element_in_its_own_way(self) -> None:
        for element in gfa.ELEMENTS:
            lives = [[gfa.clump(element, which, 0, alive) for alive in range(gfa.ALIVE)] for which in range(2)]
            self.assertTrue(any(frame != life[0] for life in lives for frame in life), f"{element}: it moves")


if __name__ == "__main__":
    unittest.main()
