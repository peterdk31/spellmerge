"""Tests of tools/void_art.py, the pictures of the hub's deep void (docs/milestones/hub-awakening.md,
"The void"; hub awakening HA6).

The committed files are what the rules draw; each is far under 1 MB; every pixel a palette colour,
fully clear or opaque; the far stars opaque and seamless, its colours the void's cool ones; the
ring's quarter a circle about its corner (so the scene's four flipped copies join), only its lines
drawn; the glyphs' strip one glyph a square; the slabs each inside its rect, lit from the top-left
with a rim of its coast colour; the motes' mask lit nowhere near the island.

    python3 -m unittest discover -s tools
"""

from __future__ import annotations

import math
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import void_art as va  # noqa: E402
from sprite_rules import OUTLINE, PALETTE  # noqa: E402

PALETTE_COLOURS = {OUTLINE} | {shade for shades in PALETTE.values() for shade in shades}
PLAYERS = {shade for name, shades in PALETTE.items() if name.startswith("Player") for shade in shades}


class VoidArtTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.files = va.files()
        cls.stars = va.stars()
        cls.ring = va.ring()
        cls.debris = va.debris()
        cls.mask = va.motes_mask()

    def test_the_files_are_what_the_rules_draw(self) -> None:
        for path, data in self.files.items():
            self.assertTrue(path.exists(), f"{path.name} is committed")
            self.assertEqual(path.read_bytes(), data, f"{path.name} is stale: run tools/void_art.py")

    def test_each_picture_is_far_under_a_megabyte(self) -> None:
        for path, data in self.files.items():
            self.assertLess(len(data), 1024 * 1024, path.name)

    def test_only_palette_colours_and_no_players(self) -> None:
        for canvas in (self.stars, self.ring, va.glyphs(), self.debris, self.mask):
            colours = {c for row in canvas.pixels for c in row if c is not None}
            self.assertLessEqual(colours, PALETTE_COLOURS)
            self.assertFalse(colours & PLAYERS)

    def test_the_far_stars_are_opaque_and_the_voids_cool_colours(self) -> None:
        colours = {c for row in self.stars.pixels for c in row}
        self.assertNotIn(None, colours, "opaque: the void's own dark")
        allowed = {OUTLINE, *PALETTE["Stone"], PALETTE["Mana"][0], PALETTE["Void"][0], PALETTE["Bone"][0]}
        self.assertLessEqual(colours, allowed)
        lit = sum(1 for row in self.stars.pixels for c in row if c != OUTLINE)
        self.assertGreater(lit, 1000, "stars all over it")
        self.assertLess(lit, va.STARS * va.STARS // 100, "sparse: the dark is the most of it")

    def test_the_ring_is_a_circle_about_its_corner_its_lines_only(self) -> None:
        colours = {c for row in self.ring.pixels for c in row if c is not None}
        self.assertEqual(colours, {PALETTE["Stone"][0]}, "barely lighter than the void")
        for y in range(0, va.RING, 37):
            for x in range(0, va.RING, 41):
                r = math.hypot(x + 0.5, y + 0.5)
                on = any(inner <= r < outer for inner, outer in va.RING_LINES)
                self.assertEqual(self.ring.pixels[y][x] is not None, on, (x, y))
        # Its quarter mirrors about its diagonal, so its four flipped copies make one round ring.
        for y in range(0, va.RING, 13):
            for x in range(0, va.RING, 17):
                self.assertEqual(self.ring.pixels[y][x], self.ring.pixels[x][y])

    def test_the_glyphs_are_a_strip_of_squares(self) -> None:
        glyphs = va.glyphs()
        self.assertEqual((glyphs.width, glyphs.height), (va.GLYPH * va.GLYPHS, va.GLYPH))
        for k in range(va.GLYPHS):
            drawn = sum(1 for y in range(va.GLYPH) for x in range(va.GLYPH) if glyphs.pixels[y][k * va.GLYPH + x] is not None)
            self.assertGreater(drawn, 20, f"glyph {k} is drawn")
            edge = [glyphs.pixels[y][k * va.GLYPH + x] for y in range(va.GLYPH) for x in range(va.GLYPH) if x in (0, va.GLYPH - 1) or y in (0, va.GLYPH - 1)]
            self.assertTrue(all(c is None for c in edge), f"glyph {k} keeps clear of its square's edge")

    def test_each_slab_is_lit_from_the_top_left_with_its_coast_rim(self) -> None:
        for (x0, y0, w, h), (_, _, _, coast) in zip(va.slab_rects(), va.SLABS):
            colours = {self.debris.pixels[y][x] for y in range(y0, y0 + h) for x in range(x0, x0 + w)}
            self.assertIn(PALETTE[coast][1], colours, f"a rim of {coast}")
            self.assertIn(PALETTE["Stone"][2], colours, "a lit edge")
            self.assertIn(PALETTE["Stone"][1], colours, "its top face")
            # Nothing of it outside its rect but the gap.
            if x0 > 0:
                self.assertTrue(all(self.debris.pixels[y][x0 - 1] is None for y in range(self.debris.height)))
        sizes = [w for w, _, _, _ in va.SLABS]
        self.assertEqual(sizes, sorted(sizes, reverse=True), "several sizes, largest first")

    def test_the_motes_mask_keeps_off_the_island(self) -> None:
        floor, width, height = va._opaque(va.FLOOR)
        under, _, _ = va._opaque(va.UNDER)
        self.assertEqual((self.mask.width, self.mask.height), (width // va.MASK_CELL, height // va.MASK_CELL))
        lit = 0
        for my in range(self.mask.height):
            for mx in range(self.mask.width):
                if self.mask.pixels[my][mx] is None:
                    continue
                lit += 1
                cx, cy = (mx + 0.5) * va.MASK_CELL, (my + 0.5) * va.MASK_CELL
                for k in range(8):
                    a = k / 8 * math.tau
                    x = int(cx + math.cos(a) * (va.MASK_MARGIN - va.MASK_CELL))
                    y = int(cy + math.sin(a) * (va.MASK_MARGIN - va.MASK_CELL))
                    if 0 <= x < width and 0 <= y < height:
                        self.assertFalse(floor(x, y) or under(x * 2, y * 2), (mx, my))
        self.assertGreater(lit, self.mask.width * self.mask.height // 3, "the void all round")


if __name__ == "__main__":
    unittest.main()
