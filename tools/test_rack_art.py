# SPDX-FileCopyrightText: 2027 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub's rack (tools/rack_art.py, kept staffs KS4): the file is what the rules draw, in palette colours only, with
a hook for each staff the save keeps, where the game draws them."""

from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rack_art as rack  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402

load_tests = side_by_side.load_tests


def number(path: str, name: str) -> float:
    """A const's number, or the sum it is of other consts of its file and numbers."""
    text = (sr.ROOT / path).read_text(encoding="utf-8")
    terms = re.search(rf"^const {name}: \w+ = ([\w. +]+)$", text, re.M)[1].split(" + ")
    return sum(float(term) if term[0].isdigit() else number(path, term) for term in terms)


class RackArtTest(unittest.TestCase):
    def test_the_file_is_what_the_rules_draw(self) -> None:
        self.assertTrue(rack.FILE.exists(), "run tools/rack_art.py")
        self.assertEqual(rack.FILE.read_bytes(), rack.still().png(), "it differs: run tools/rack_art.py")

    def test_its_size_and_colours(self) -> None:
        still = rack.still()
        self.assertEqual((still.width, still.height), (rack.W * sr.DETAIL, rack.H * sr.DETAIL))
        allowed = {c for ramp in sr.PALETTE.values() for c in ramp} | {sr.OUTLINE}
        self.assertLessEqual({c for row in still.pixels for c in row if c is not None}, allowed)

    def test_its_hooks_are_where_the_game_hangs_the_staffs(self) -> None:
        self.assertEqual(rack.PEGS, number("core/sim/run_meta.gd", "MOST_RACK"))
        self.assertEqual(rack.PEG_GAP, number("gameplay/feel/rack_looks.gd", "PEG_GAP"))
        self.assertEqual(rack.FOOT - rack.LOW_BOARD, number("gameplay/feel/rack_looks.gd", "LOW_BOARD"))
        self.assertGreater(rack.peg_x(0), rack.MIDDLE - rack.POST)


if __name__ == "__main__":
    unittest.main()
