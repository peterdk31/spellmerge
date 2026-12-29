# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The icons of the kinds of room (tools/kind_icon_art.py): the sheet is what the rules draw, whole pictures in
palette colours, and any two are told apart by their shape alone."""

import itertools
import unittest

import kind_icon_art as art
import sprite_rules as sr


class KindIcons(unittest.TestCase):
    def test_the_sheet_is_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0)

    def test_palette_colours_only(self) -> None:
        allowed = {sr.OUTLINE, None} | {shade for ramp in sr.PALETTE.values() for shade in ramp}
        self.assertLessEqual({pixel for row in art.sheet().pixels for pixel in row}, allowed)

    def test_every_two_differ_in_shape(self) -> None:
        """Whatever the colours: laid over each other a little any way, two silhouettes share at most 85 pixels in 100 (90 at
        the smallest size, whose pixels are coarser)."""
        for side, most in ((32, 0.85), (art.SIDES[-1], 0.9)):
            shapes = {name: {(x, y) for y, row in enumerate(art.drawn(art.parts_of(name, side), side).pixels) for x, p in enumerate(row) if p} for name in art.ICONS}
            for (a, first), (b, second) in itertools.combinations(shapes.items(), 2):
                share = max(len(first & moved) / len(first | moved) for dx in (-2, 0, 2) for dy in (-2, 0, 2) for moved in [{(x + dx, y + dy) for x, y in second}])
                self.assertLessEqual(share, most, f"{a} and {b} at {side}")

    def test_the_mark_is_whole(self) -> None:
        mark = sr.draw(art.fight_mark(), art.MARK // sr.DETAIL, art.MARK // sr.DETAIL).pixels
        edge = [*mark[0], *mark[-1], *(row[0] for row in mark), *(row[-1] for row in mark)]
        self.assertLessEqual(set(edge), {None, sr.OUTLINE}, "its outline is not cut")


if __name__ == "__main__":
    unittest.main()
