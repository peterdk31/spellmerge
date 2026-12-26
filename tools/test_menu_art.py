# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/menu_art, the main menu picture's parts: python3 -m unittest discover -s tools

Where the parts lie in the atlases is checked with the standard library alone. Drawing everything
again and comparing it with art/menu/ is skipped where numpy is not installed (CI).
"""

from __future__ import annotations

import importlib.util
import itertools
import json
import struct
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import side_by_side  # noqa: E402

load_tests = side_by_side.load_tests

HAS_NUMPY = importlib.util.find_spec("numpy") is not None
FOLDER = Path(__file__).resolve().parents[1] / "art/menu"


def size_of(name: str) -> tuple[int, int]:
    """A PNG's width and height, from its header."""
    return struct.unpack(">II", (FOLDER / name).read_bytes()[16:24])


class AtlasTest(unittest.TestCase):
    def setUp(self) -> None:
        self.parts = json.loads((FOLDER / "parts.json").read_text(encoding="utf-8"))["parts"]

    def test_the_two_atlases_have_the_same_size(self) -> None:
        self.assertEqual(size_of("parts@2x.png"), size_of("parts_normals@2x.png"))

    def test_every_part_lies_inside_the_atlas(self) -> None:
        width, height = size_of("parts@2x.png")
        for name, (x, y, w, h, _origin_x, _origin_y) in self.parts.items():
            with self.subTest(name):
                self.assertTrue(x >= 0 and y >= 0 and w > 0 and h > 0 and x + w <= width and y + h <= height)

    def test_no_two_parts_overlap(self) -> None:
        for (first, a), (second, b) in itertools.combinations(self.parts.items(), 2):
            apart = a[0] + a[2] <= b[0] or b[0] + b[2] <= a[0] or a[1] + a[3] <= b[1] or b[1] + b[3] <= a[1]
            self.assertTrue(apart, f"{first} and {second} overlap")


@unittest.skipUnless(HAS_NUMPY, "drawing needs numpy")
class DrawTest(unittest.TestCase):
    SLOW = 14

    def test_the_files_are_what_the_rules_draw(self) -> None:
        from menu_art import bake

        differing = [name for name, content in bake.draw_all().items() if not bake.same(FOLDER / name, content)]
        self.assertEqual(differing, [], "run python3 tools/menu_art")


@unittest.skipUnless(HAS_NUMPY, "needs numpy")
class ClothTest(unittest.TestCase):
    def test_the_wizards_cloth_is_violet_in_the_holes_light(self) -> None:
        """As menu_part.gdshader shows it: squared, then in the hole's warm light."""
        import numpy as np
        from menu_art import wizard

        warm = np.array([1.12, 0.93, 0.66])
        warm = warm / warm.dot([0.35, 0.45, 0.2]) * 0.75 + 0.25
        red, green, blue = wizard.CLOTH[1] ** 2 * warm
        self.assertGreater(blue, red * 1.2)
        self.assertGreater(red, green * 1.2)
        self.assertGreater(blue, 0.2, "plain Night is a black grey here")


@unittest.skipUnless(HAS_NUMPY, "the PNG reader and writer need numpy")
class PngTest(unittest.TestCase):
    def test_a_picture_reads_back_as_written(self) -> None:
        import numpy as np
        from menu_art import png

        for per in (3, 4):
            # Smooth and rough rows, so that several of the filters are met.
            pixels = (np.arange(16 * 9 * per).reshape(16, 9, per) ** 2 % 251).astype(np.uint8)
            pixels[::3] = np.arange(9 * per, dtype=np.uint8).reshape(9, per)
            np.testing.assert_array_equal(png.decode(png.encode(pixels)), pixels)


if __name__ == "__main__":
    unittest.main()
