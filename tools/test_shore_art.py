# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/shore_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_grid  # noqa: E402
import shore_art as sa  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

load_tests = side_by_side.load_tests

PLAYER = {c for ramp in RAMPS for c in ramp}


class ShoreArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(sa.main(["--check"]), 0, "run tools/shore_art.py and commit its files")

    def test_palette_or_the_shores_own_shades_no_player_colour_nor_blight_and_closed(self) -> None:
        palette = set(pixel_grid.palette()) | {c for ramp in sa.SHORE.values() for c in ramp}
        for path in sa.looks():
            rows = sa.picture(path).pixels
            colours = {c for row in rows for c in row} - {None}
            self.assertTrue(colours and colours <= palette, f"{path}: the palette's or the shore's own colours")
            self.assertFalse(colours & PLAYER, f"{path}: no player colour")
            self.assertFalse(colours & set(sr.PALETTE["Blight"]), f"{path}: no Blight (the enemies' spells)")
            high, wide = len(rows), len(rows[0])
            for y in range(high):
                for x in range(wide):
                    if rows[y][x] in (None, OUTLINE):
                        continue
                    closed = 0 < y < high - 1 and 0 < x < wide - 1 and all(rows[y + j][x + i] is not None for j in (-1, 0, 1) for i in (-1, 0, 1))
                    self.assertTrue(closed, f"{path}: ({x}, {y}) closed in by its outline, inside its frame")

    def test_a_props_pictures_are_one_size_and_differ(self) -> None:
        by_prop: dict[str, list[Path]] = {}
        for path in sa.looks():
            by_prop.setdefault(path.parent.name, []).append(path)
        for name, paths in by_prop.items():
            sizes = {(len(sa.picture(p).pixels[0]), len(sa.picture(p).pixels)) for p in paths}
            self.assertEqual(len(sizes), 1, f"{name}: a prop's others are as big as its first (PropLayer.others)")
            self.assertEqual(len({sa.picture(p).png() for p in paths}), len(paths), f"{name}: no picture twice")


if __name__ == "__main__":
    unittest.main()
