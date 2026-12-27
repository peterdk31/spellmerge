# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/gardens_lying_art.py:  python3 -m unittest discover -s tools"""

import json
import math
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gardens_art  # noqa: E402
import gardens_lying_art as gla  # noqa: E402
import gardens_rim_art  # noqa: E402
import gardens_things_art  # noqa: E402
from shore_lying_art import CLEAR  # noqa: E402


class GardensLyingArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(gla.main(["--check"]), 0, "run tools/gardens_lying_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        thrown = [gla.PROPS / prop for prop in gla.THROWN]
        listed = {asset["path"] for folder in (gla.LYING, gla.NIGHT_LYING, gla.TILES, *thrown) for asset in json.loads((folder / "assets.json").read_text())["assets"] if folder not in thrown or asset["path"].endswith("thrown@2x.png")}
        self.assertEqual(listed, {str(path.relative_to(gla.gs.ROOT)) for path in [*gla.looks(), *gardens_things_art.looks(), *gardens_rim_art.looks()] if path.parent in (gla.LYING, gla.NIGHT_LYING, gla.TILES) or path.name == "thrown@2x.png"})

    def test_a_thrown_shape_laid_out_is_the_shade_of_its_things_parts(self) -> None:
        # Laid along the ground as the game does (core/display/room_shade.gdshaderinc), art pixel by art pixel.
        long = math.hypot(*gla.SUN)
        way = (gla.SUN[0] / long, gla.SUN[1] / long)
        for prop, parts in gla.THROWN.items():
            sheet = gla.thrown(parts)
            high, below, half = gla.thrown_box(parts)
            shaded = [[bool(sheet.pixels[y * sheet.w + x][3]) for x in range(sheet.w)] for y in range(sheet.h)]
            self.assertTrue(any(shaded[0]) and any(shaded[-1] + shaded[-2]), f"{prop}: from its first row to its last but one, or the game stretches it")
            wrong = right = 0
            for y in range(-50, 110, 2):
                for x in range(-60, 260, 3):
                    at = ((x + 0.5) / 2, (y + 0.5) / 2)
                    row = (high - (at[0] * way[0] + at[1] * way[1]) / long) * gla.ROWS_A_PX
                    column = (at[0] * way[1] - at[1] * way[0] + half) * 2
                    laid = 0 <= row < sheet.h and 0 <= column < sheet.w and shaded[int(row)][int(column)]
                    due = gla.in_shade(parts, *at)
                    wrong += laid != due
                    right += due
            self.assertLess(wrong, right * 0.12, f"{prop}: but for its edge's own pixels")

    def test_a_thing_stands_as_high_as_its_thrown_shape(self) -> None:
        for prop, parts in gla.THROWN.items():
            looks = (gla.PROPS / prop / f"{prop}.tres").read_text()
            high, below, _ = gla.thrown_box(parts)
            self.assertIn(f"casts = {high}\ncasts_shape = true\ncasts_art = ExtResource(\"thrown\")\ncasts_below = {below}\n", looks, prop)

    def test_a_windows_light_and_a_thicket_fade_out_before_their_pictures_end(self) -> None:
        # Laid on the bare lawn, a picture cut off at its edge would show its box.
        for path, draw in gla.looks().items():
            if not path.name.startswith(("window_", "thicket", "dew")):
                continue
            sheet = draw()
            edge = [sheet.pixels[y * sheet.w + x][3] for y in range(sheet.h) for x in range(sheet.w) if x in (0, sheet.w - 1) or y in (0, sheet.h - 1)]
            self.assertLess(sum(alpha > 40 for alpha in edge), len(edge) * 0.1, f"{path.name}: nearly clear along its edge")
            self.assertGreater(max(pixel[3] for pixel in sheet.pixels), 60, f"{path.name}: seen in its middle")

    def test_the_moon_is_the_one_the_shapes_were_drawn_for(self) -> None:
        moon = (gla.gs.ROOT / "content/rooms/gardens/gardens_moon.tres").read_text()
        self.assertIn(f"way = Vector2({gla.SUN[0]}, {gla.SUN[1]})", moon)
        self.assertIn(f"long = {math.hypot(*gla.SUN):.4f}", moon)
        colour = [round(float(part) * 255) for part in re.search(r"colour = Color\((.+)\)", moon).group(1).split(",")]  # type: ignore[union-attr]
        self.assertEqual(colour, [*gla.SHADE, gla.SHADE_ALPHA])

    def test_a_hedge_casts_as_high_as_it_is_drawn(self) -> None:
        for hedge in ("hedge", "hedge_wide", "hedge_long", "hedge_ladder"):
            looks = (gla.gs.ROOT / f"content/props/{hedge}/{hedge}.tres").read_text()
            self.assertEqual(re.findall(r"^casts = ([\d.]+)$", looks, re.M), [f"{gardens_art.TALL:.1f}", f"{gardens_art.LOW:.1f}"], hedge)


if __name__ == "__main__":
    unittest.main()
