# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/broom_art.py:  python3 -m unittest discover -s tools"""

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import broom_art  # noqa: E402
import pixel_grid  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

PLAYER = {c for ramp in RAMPS for c in ramp}


class BroomArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(broom_art.main(["--check"]), 0, "run tools/broom_art.py and commit its files")

    def test_palette_only_and_no_player_colour(self) -> None:
        palette = set(pixel_grid.palette())
        for path, draw in broom_art.files().items():
            colours = {c for row in draw().pixels for c in row} - {None}
            self.assertTrue(colours <= palette, f"{path.name}: palette colours only ({colours - palette})")
            self.assertFalse(colours & PLAYER, f"{path.name}: no player colour")

    def test_the_still_is_what_the_shader_draws(self) -> None:
        """The still a body is read by (its shadow, what flies off it) has the shader's own size: at rest its
        strands reach nine tenths of what they do pressed flat."""
        shader = (broom_art.BROOM / "bristles.gdshader").read_text(encoding="utf-8")
        wide = float(re.search(r"uniform float wide_end = ([0-9.]+);", shader).group(1))
        picture = broom_art.bristles()
        columns = [x for x in range(picture.width) if any(row[x] is not None for row in picture.pixels)]
        self.assertAlmostEqual((columns[-1] - columns[0] + 1) / 2.0 / sr.DETAIL, wide * 0.9, delta=2.0)

    def test_the_sheets_have_their_frames(self) -> None:
        width, height = (side * sr.DETAIL for side in broom_art.FACE_SIZE)
        eyes, brows, portrait = broom_art.eyes(), broom_art.brows(), broom_art.portrait()
        self.assertEqual((eyes.width, eyes.height), (width * 10, height * 4), "ten looks by four rows")
        self.assertEqual((brows.width, brows.height), (width * 5, height * 4), "five moods by four rows")
        self.assertEqual((portrait.width, portrait.height), (576, 192), "three 192x192 frames")

    def test_the_portrait_s_lit_eyes_lie_on_its_rest_pose_s_eyes(self) -> None:
        sheet = broom_art.portrait()
        bone = set(sr.PALETTE["Bone"]) | {OUTLINE}
        for y in range(192):
            for x in range(192):
                if sheet.pixels[y][384 + x] is not None:
                    self.assertIn(sheet.pixels[y][x], bone, f"the eye lit at ({x}, {y}) is on the rest pose's eye")


if __name__ == "__main__":
    unittest.main()
