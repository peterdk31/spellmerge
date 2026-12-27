# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/gardens_things_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gardens_things_art as gt  # noqa: E402
import pixel_grid  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402


class GardensThingsArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(gt.main(["--check"]), 0, "run tools/gardens_things_art.py and commit its files")

    def test_palette_only_no_player_colour_nor_blight(self) -> None:
        palette, player = set(pixel_grid.palette()), {c for ramp in RAMPS for c in ramp}
        for path, draw in gt.looks().items():
            colours = {c for row in draw().pixels for c in row} - {None}
            self.assertTrue(colours and colours <= palette, f"{path}: palette colours only: {colours - palette}")
            self.assertFalse(colours & player, f"{path}: no player colour")
            self.assertFalse(colours & set(sr.PALETTE["Blight"]), f"{path}: no Blight (the enemies' spells)")

    def test_the_pond_is_round_and_as_wide_as_its_ground(self) -> None:
        rows = gt.pond().pixels
        middle = rows[len(rows) // 2]
        self.assertEqual(sum(c is not None for c in middle), (gt.POND * 2 + 1) * 2, "its middle row, an outline round it")
        self.assertEqual([row[len(rows) // 2] is None for row in rows], [c is None for c in middle], "as tall as wide")

    def test_the_spouts_water_is_strips_that_lie_where_the_prop_puts_them(self) -> None:
        spout = (gt.PROPS / "garden_spout/garden_spout.tres").read_text(encoding="utf-8")
        for part, frames, strip in ((gt.FALL, gt.FALL_FRAMES, gt.stream()), (gt.BOWL, gt.BOWL_FRAMES, gt.bowl())):
            left, top, right, bottom = part
            self.assertEqual((strip.width, strip.height), ((right - left) * 2 * frames, (bottom - top) * 2))
            self.assertEqual((bottom - top) % 2, 0, "an even height, so its bottom stands on whole units")
            # The whole picture stands 2 under the feet, its middle on them.
            offset = f"offset = Vector2({(left + right) // 2 - gt.SPOUT_W // 2}, {bottom - gt.SPOUT_H + 2})\nframes = {frames}\n"
            self.assertIn(offset, spout)

    def test_the_stream_is_thin_and_unbroken(self) -> None:
        strip = gt.stream()
        wide = strip.width // gt.FALL_FRAMES
        first, last = round(gt.BRIM[1]) - gt.FALL[1] * 2, round(gt.LANDS[1]) - gt.FALL[1] * 2
        for frame in range(gt.FALL_FRAMES):
            for y in range(first, last):
                drawn = sum(colour is not None for colour in strip.pixels[y][frame * wide:(frame + 1) * wide])
                self.assertTrue(3 <= drawn <= 8, f"frame {frame}, row {y}: {drawn} pixels wide")

    def test_a_wall_runs_on_into_the_next(self) -> None:
        for y, row in enumerate(gt.wall().pixels):
            for end in (row[0], row[-1]):
                self.assertTrue(end != OUTLINE or set(row) == {OUTLINE}, f"row {y}: no dark line where two meet")

    def test_the_half_clipped_hedge_is_neat_in_the_west_and_wild_in_the_east(self) -> None:
        rows = gt.half_clipped().pixels
        tops = [next(y for y, row in enumerate(rows) if row[x] is not None) for x in range(len(rows[0]))]
        west, east = tops[: len(tops) // 2], tops[len(tops) // 2 + 20: -10]
        self.assertEqual(len(set(west)), 2, "the west half: battlements, blocks and gaps")
        self.assertGreater(len(set(east)), 5, "the east half: bumps")
        self.assertLess(sum(east) / len(east), max(west), "grown over the other's gaps")


if __name__ == "__main__":
    unittest.main()
