# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/gardens_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gardens_art as ga  # noqa: E402
import pixel_grid  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402


class GardensArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(ga.main(["--check"]), 0, "run tools/gardens_art.py and commit its files")

    def test_palette_only_no_player_colour_nor_blight(self) -> None:
        palette, player = set(pixel_grid.palette()), {c for ramp in RAMPS for c in ramp}
        for path, draw in ga.looks().items():
            colours = {c for row in draw().pixels for c in row} - {None}
            self.assertTrue(colours and colours <= palette, f"{path}: palette colours only: {colours - palette}")
            self.assertFalse(colours & player, f"{path}: no player colour")
            self.assertFalse(colours & set(sr.PALETTE["Blight"]), f"{path}: no Blight (the enemies' spells)")

    def test_a_hedges_top_is_dead_straight_and_it_fills_its_ground(self) -> None:
        for name, (wide, deep) in ga.HEDGES.items():
            for high in (ga.TALL, ga.LOW):
                rows = ga.hedge_rows(wide, deep, high, 1)
                top = len(rows) - deep * 2 - high * 2
                self.assertEqual(set(rows[top]), {OUTLINE}, f"{name}: its top edge is one straight line")
                self.assertTrue(all(c is not None for row in rows[top:] for c in row), f"{name}: solid from its top to its foot")
                self.assertTrue(all(c is None for row in rows[:top] for c in row), f"{name}: nothing over it")

    def test_a_cut_hedge_is_told_from_a_tall_one_by_its_top(self) -> None:
        for name, (wide, deep) in ga.HEDGES.items():
            tall, low = (self._top_colours(name, high, cut) for high, cut in ((ga.TALL, False), (ga.LOW, True)))
            self.assertEqual(max(tall, key=tall.get), ga.LEAF[1], f"{name}: a tall top is sunlit leaves")
            self.assertEqual(max(low, key=low.get), ga.LEAF[0], f"{name}: a cut top is dark")
            wood = sum(low.get(c, 0) for c in sr.PALETTE["Wood"])
            self.assertGreater(wood * 20, wide * deep * 4, f"{name}: bare twigs show in it")

    def _top_colours(self, name: str, high: int, cut: bool) -> dict[str, int]:
        wide, deep = ga.HEDGES[name]
        rows = ga.hedge_rows(wide, deep, high, 1, cut)
        lip = len(rows) - high * 2
        found: dict[str, int] = {}
        for row in rows[lip - deep * 2 + 2:lip - 2]:
            for c in row:
                found[c] = found.get(c, 0) + 1
        return found


if __name__ == "__main__":
    unittest.main()
