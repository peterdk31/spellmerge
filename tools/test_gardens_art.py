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
from staff_art import RAMPS  # noqa: E402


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

    def test_a_hedge_is_cut_like_battlements_and_fills_its_ground(self) -> None:
        for name, (wide, deep) in ga.HEDGES.items():
            for high in (ga.TALL, ga.LOW):
                rows = ga.hedge_rows(wide, deep, high, 1)
                top, rise = len(rows) - deep * 2 - high * 2, ga.RISE[high]
                self.assertTrue(all(c is not None for row in rows[top:] for c in row), f"{name}: solid from its top to its foot")
                self.assertTrue(all(c is None for row in rows[: top - rise] for c in row), f"{name}: nothing over its blocks")
                if wide >= deep:
                    tops = {next(y for y, row in enumerate(rows) if row[x] is not None) for x in range(wide * 2)}
                    self.assertEqual(tops, {top - rise, top}, f"{name}: its blocks one height, its gaps another")

    def test_a_piece_ends_where_the_next_begins(self) -> None:
        # A row is laid of pieces 32, 64 and 128 long: each must end with its battlements in step.
        for name, (wide, deep) in ga.HEDGES.items():
            self.assertEqual(max(wide, deep) * 2 % (ga.BLOCK + ga.GAP), 0, f"{name}: whole blocks and gaps")

    def test_a_cut_hedge_is_told_from_a_tall_one_by_its_height(self) -> None:
        for name, (wide, deep) in ga.HEDGES.items():
            tall, low = (sum(c is not None for row in ga.hedge_rows(wide, deep, high, 1) for c in row) for high in (ga.TALL, ga.LOW))
            self.assertGreater(tall - low, (ga.TALL - ga.LOW) * 2 * wide * 2 - 1, f"{name}: lower by all that was cut")


if __name__ == "__main__":
    unittest.main()
