# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The way home's art (tools/last_gate_art.py): the files are what the rules draw, in the palette's colours, no
player's colour but the candles', and the hole only ever grows as it opens."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import last_gate_art as art  # noqa: E402
import pixel_grid  # noqa: E402
import side_by_side  # noqa: E402

load_tests = side_by_side.load_tests


class LastGateArtTest(unittest.TestCase):
    SLOW = 14

    @classmethod
    def setUpClass(cls) -> None:
        cls.drawn = {path.name.partition("@")[0]: (path, draw()) for path, draw in art.files().items()}

    def test_the_files_are_what_the_rules_draw(self) -> None:
        for path, sheet in self.drawn.values():
            with self.subTest(path=path.name):
                self.assertTrue(path.exists() and path.read_bytes() == sheet.png(), "run tools/last_gate_art.py and commit its files")

    def test_palette_only_and_players_colours_on_the_candles_alone(self) -> None:
        palette = set(pixel_grid.palette())
        players = {colour for ramp in art.RAMPS[:4] for colour in ramp}
        for name, (_, sheet) in self.drawn.items():
            with self.subTest(sheet=name):
                used = {colour for row in sheet.pixels for colour in row} - {None}
                self.assertLessEqual(used, palette)
                if name not in ("candle", "flame"):
                    self.assertFalse(used & players)

    def test_the_hole_only_grows(self) -> None:
        sheet = self.drawn["hole"][1]
        wide = art.CELL[0]
        for first, last in ((0, len(art.CRACKS)), (len(art.CRACKS), art.FRAMES)):
            drawn = [sum(colour is not None for row in sheet.pixels for colour in row[k * wide : (k + 1) * wide]) for k in range(first, last)]
            self.assertEqual(drawn, sorted(drawn))


if __name__ == "__main__":
    unittest.main()
