# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/castaway_art.py and tools/canopy_art.py:  python3 -m unittest discover -s tools"""

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import canopy_art  # noqa: E402
import castaway_art as art  # noqa: E402
import pixel_grid  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

load_tests = side_by_side.load_tests

PLAYER = {c for ramp in RAMPS for c in ramp}
SHADER = Path(__file__).resolve().parent.parent / "gameplay" / "actor" / "canopy.gdshader"


class CastawayArtTest(unittest.TestCase):
    SLOW = 10

    @classmethod
    def setUpClass(cls) -> None:
        cls.drawn = {path: draw() for path, draw in art.files().items()}

    def named(self, name: str):
        return next(sheet for path, sheet in self.drawn.items() if path.name == f"{name}@2x.png")

    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/castaway_art.py and commit its files")

    def test_palette_only_and_no_player_colour(self) -> None:
        palette = set(pixel_grid.palette())
        for path, sheet in self.drawn.items():
            colours = {c for row in sheet.pixels for c in row} - {None}
            self.assertTrue(colours <= palette, f"{path.name}: palette colours only ({colours - palette})")
            self.assertFalse(colours & PLAYER, f"{path.name}: no player colour")

    def test_the_shader_s_colours_are_the_palette_s(self) -> None:
        palette = set(pixel_grid.palette())
        text = SHADER.read_text(encoding="utf-8")
        for r, g, b in re.findall(r"source_color = vec3\(([0-9.]+), ([0-9.]+), ([0-9.]+)\)", text):
            shade = tuple(round(float(c) * 255) for c in (r, g, b))
            self.assertIn("#%02x%02x%02x" % shade, palette)

    def test_the_still_and_the_shader_have_one_set_of_rules(self) -> None:
        text = SHADER.read_text(encoding="utf-8")
        for name in ("STEPS", "REACH", "PANELS", "LEAF_LANES", "LEAF_ROWS", "GROWS_AT", "LEAF_TIP", "LEAF_SHADED", "LEAF_LINE", "LEAF_LIT_SIDE", "LEAF_POINT", "PATCHED"):
            value = float(re.search(rf"const \w+ {name} = ([0-9.]+);", text).group(1))
            self.assertAlmostEqual(value, float(getattr(canopy_art, name)), msg=name)

    def test_the_scene_s_cloth_is_the_still_s(self) -> None:
        said: dict[str, list[str]] = {name: ["", "", ""] for name in canopy_art.DYES}
        for name, shade, colour in re.findall(r"uniform vec3 ([a-z]+)_(low|mid|high) : source_color = vec3\(([0-9., ]+)\)", SHADER.read_text(encoding="utf-8")):
            if name in said:
                said[name][("low", "mid", "high").index(shade)] = "#%02x%02x%02x" % tuple(round(float(c) * 255) for c in colour.split(", "))
        self.assertEqual(said, {name: list(ramp) for name, ramp in canopy_art.DYES.items()}, "the shader's own colours")
        scene = (art.CASTAWAY / "castaway.tscn").read_text(encoding="utf-8")
        for name, shade, colour in re.findall(r"shader_parameter/([a-z]+)_(low|mid|high) = Color\(([0-9., ]+)\)", scene):
            rgb = tuple(round(float(c) * 255) for c in colour.split(", ")[:3])
            said[name][("low", "mid", "high").index(shade)] = "#%02x%02x%02x" % rgb
        self.assertEqual(said, {name: list(ramp) for name, ramp in art.DYES.items()})

    def test_the_sheets_have_their_frames(self) -> None:
        width, height = (side * sr.DETAIL for side in art.FACE_SIZE)
        eyes, brows, portrait = self.named("eyes"), self.named("brows"), self.named("portrait")
        self.assertEqual((eyes.width, eyes.height), (width * 10, height * 5), "ten looks by five rows")
        self.assertEqual((brows.width, brows.height), (width * 5, height * 5), "five moods by five rows")
        self.assertEqual((portrait.width, portrait.height), (576, 192), "three 192x192 frames")
        self.assertEqual(self.named("crab").width, art.CRAB_SIZE[0] * sr.DETAIL * 6, "six frames of the crab")

    def test_the_portrait_s_lit_eyes_lie_on_its_rest_pose_s_eyes(self) -> None:
        sheet = self.named("portrait")
        bone = set(sr.PALETTE["Bone"]) | {OUTLINE}
        off = sum(
            1
            for y in range(192)
            for x in range(192)
            if sheet.pixels[y][384 + x] is not None and sheet.pixels[y][x] not in bone
        )
        self.assertEqual(off, 0, "each lit pixel is on the rest pose's eye")


if __name__ == "__main__":
    unittest.main()
