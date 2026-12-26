# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/gardens_lying_art.py:  python3 -m unittest discover -s tools"""

import json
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
        listed = {asset["path"] for folder in (gla.LYING, gla.NIGHT_LYING, gla.TILES) for asset in json.loads((folder / "assets.json").read_text())["assets"]}
        self.assertEqual(listed, {str(path.relative_to(gla.gs.ROOT)) for path in [*gla.looks(), *gardens_things_art.looks(), *gardens_rim_art.looks()] if path.parent in (gla.LYING, gla.NIGHT_LYING, gla.TILES)})

    def test_a_shade_has_its_things_foot_at_its_pictures_middle(self) -> None:
        # A mirrored room moves what lies by its picture's middle and never flips it.
        for path, draw in gla.looks().items():
            if not path.name.startswith("shade_"):
                continue
            sheet = draw()
            middle = (sheet.h // 2 - 2) * sheet.w + sheet.w // 2
            self.assertNotEqual(sheet.pixels[middle], CLEAR, f"{path.name}: dark at its thing's foot")
            shaded = [i for i, pixel in enumerate(sheet.pixels) if pixel != CLEAR]
            self.assertGreater(max(i % sheet.w for i in shaded) - sheet.w // 2, sheet.w // 2 - min(i % sheet.w for i in shaded), f"{path.name}: it falls to the east")

    def test_a_windows_light_and_a_thicket_fade_out_before_their_pictures_end(self) -> None:
        # Laid on the bare lawn, a picture cut off at its edge would show its box.
        for path, draw in gla.looks().items():
            if not path.name.startswith(("window_", "thicket", "dew")):
                continue
            sheet = draw()
            edge = [sheet.pixels[y * sheet.w + x][3] for y in range(sheet.h) for x in range(sheet.w) if x in (0, sheet.w - 1) or y in (0, sheet.h - 1)]
            self.assertLess(sum(alpha > 40 for alpha in edge), len(edge) * 0.1, f"{path.name}: nearly clear along its edge")
            self.assertGreater(max(pixel[3] for pixel in sheet.pixels), 60, f"{path.name}: seen in its middle")

    def test_the_live_shades_have_the_same_sun_and_colour(self) -> None:
        live = (gla.gs.ROOT / "gameplay/feel/cast_shades.gd").read_text()
        self.assertIn(f"const SUN: Vector2 = Vector2({gla.SUN[0]}, {gla.SUN[1]})", live)
        self.assertIn(f"const COLOUR: Color = Color8({', '.join(map(str, (*gla.SHADE, gla.SHADE_ALPHA)))})", live)

    def test_a_hedge_casts_as_high_as_it_is_drawn(self) -> None:
        for hedge in ("hedge", "hedge_wide", "hedge_long", "hedge_ladder"):
            looks = (gla.gs.ROOT / f"content/props/{hedge}/{hedge}.tres").read_text()
            self.assertEqual(re.findall(r"^casts = ([\d.]+)$", looks, re.M), [f"{gardens_art.TALL:.1f}", f"{gardens_art.LOW:.1f}"], hedge)


if __name__ == "__main__":
    unittest.main()
