# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/pallbearer_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pallbearer_art as pb  # noqa: E402
import pixel_grid  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import RAMPS, Canvas  # noqa: E402

PLAYER = {c for ramp in RAMPS for c in ramp}


def colours(canvas: Canvas) -> set[str]:
    return {c for row in canvas.pixels for c in row if c is not None}


class PallbearerArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(pb.main(["--check"]), 0, "run tools/pallbearer_art.py and commit its files")

    def test_palette_only_no_player_colour_nor_the_floors_shadow(self) -> None:
        for path, draw in pb.FILES.items():
            seen = colours(draw())
            self.assertTrue(seen and seen <= set(pixel_grid.palette()), f"{path.name}: palette colours only")
            self.assertFalse(seen & PLAYER, f"{path.name}: no player colour")
            self.assertNotIn(sr.PALETTE["Stone"][0], seen, f"{path.name}: no Stone shadow (the floor's)")

    def test_every_frame_of_the_slab_stays_inside_its_frame_and_goes_down(self) -> None:
        for turn in range(0, pb.TURNS, 3):
            before = None
            for stage in range(pb.STAGES):
                frame = pb.slab_frame(stage * pb.TURNS + turn).pixels
                edge = frame[0] + frame[-1] + [row[0] for row in frame] + [row[-1] for row in frame]
                self.assertEqual(set(edge), {None}, f"turn {turn}, stage {stage}: whole in its frame")
                filled = sum(c is not None for row in frame for c in row)
                self.assertGreater(filled, 0)
                self.assertTrue(before is None or filled < before, f"turn {turn}, stage {stage}: less of it than before")
                before = filled

    def test_its_straps_are_on_its_back(self) -> None:
        strap = set(sr.PALETTE["Skin"])
        self.assertFalse(colours(pb.slab_frame(pb.TURNS // 4)) & strap, "facing the viewer")
        self.assertTrue(colours(pb.slab_frame(pb.TURNS * 3 // 4)) & strap, "facing away")


if __name__ == "__main__":
    unittest.main()
