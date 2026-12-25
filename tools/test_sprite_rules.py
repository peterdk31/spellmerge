# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/sprite_rules.py's boxes: a part asked only about the points of its box draws what it
would asked about every point.  python3 -m unittest discover -s tools"""

import sys
import unittest
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import prop_shapes  # noqa: E402
import sprite_rules as sr  # noqa: E402

SHAPES: dict[str, sr.Part] = {
    "a rod": sr.rod((6.0, 7.0), (17.0, 13.0), 3.0, 1.0, material="Wood"),
    "a rod thicker at its end": sr.rod((6.0, 7.0), (6.0, 7.0), 1.0, 4.0),
    "a ball": sr.ball((11.0, 9.0), 5.0, 3.0),
    "a box": sr.box(4.0, 5.0, 15.0, 9.0, corner=2.0),
    "a poly": sr.poly([(4.0, 4.0), (17.0, 6.0), (9.0, 16.0)]),
    "a ring": sr.ring((11.0, 11.0), 6.0, 3.0),
    "a mask": sr.mask([[[3, 9]], [[2, 11]], [[2, 5], [7, 12]], [[4, 9]]], 3.0, 4.0),
    "a mask with no outline": sr.mask([[[3, 9]], [[2, 11]]], 3.0, 4.0, inset=False),
    "a spine": prop_shapes.spine([(4.0, 4.0), (12.0, 7.0), (10.0, 16.0)], 2.0, 1.0),
    "strokes": ga.strokes([((4.0, 5.0), (12.0, 9.0)), ((12.0, 9.0), (7.0, 15.0))], sr.OUTLINE, 0.8),
}


class BoxTest(unittest.TestCase):
    def test_no_shape_reaches_out_of_its_box(self) -> None:
        for name, part in SHAPES.items():
            for way, placed in (("", part), (" moved", sr.moved(part, 3.0, 2.0, 0.8, 0.6)), (" flipped", sr.moved(part, 12.0, 24.0, 1.1, -2.5))):
                self.assertIsNotNone(placed.box, name + way)
                left, top, right, bottom = placed.box
                inside = 0
                for y in range(-40, 160):
                    for x in range(-120, 160):
                        px, py = x / 5.0, y / 5.0
                        if placed.test(px, py) is not None:
                            inside += 1
                            self.assertTrue(left <= px <= right and top <= py <= bottom, f"{name}{way}: ({px}, {py}) out of {placed.box}")
                self.assertGreater(inside, 20, f"{name}{way}: it is there")

    def test_a_picture_is_the_same_with_and_without_boxes(self) -> None:
        parts = list(SHAPES.values())
        boxless = [replace(part, box=None) for part in parts]
        self.assertEqual(sr.draw(parts, 24, 20).pixels, sr.draw(boxless, 24, 20).pixels)


if __name__ == "__main__":
    unittest.main()
