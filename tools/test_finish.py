# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The finish of the bosses' surfaces (tools/boss_designs/finish.py): right on any part, however it is turned."""
import math
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import finish  # noqa: E402
import shapes  # noqa: E402  (sets the path to sprite_rules)
import sprite_rules as sr  # noqa: E402

BACK = [(0, -20), (100, -20)]


def slab(half: float = 40.0) -> sr.Part:
    """A plain part that covers x -20 to 140 and `half` to each side of y 0."""
    return shapes.clip(shapes.ball((60, 0), 400, 400), lambda x, y: -20 <= x <= 140 and abs(y) <= half)


def shade(part: sr.Part, x: float, y: float) -> int:
    hit = part.test(x, y)
    assert hit is not None
    return sr.shade_of(hit.normal)


def planes(back: list[sr.Point], side: int, turn: float, x: float = 50.0) -> list[int]:
    """The shades of a blade's back, middle and hollow at `x`, once it is turned."""
    [blade] = shapes.turned([finish.steel(slab(), back, side)], (0, 0), turn)
    return [shade(finish.dressed(blade), *shapes.spot((x, -side * share * 20), turn, (0, 0))) for share in (0.9, 0.4, 0.1)]


class Finish(unittest.TestCase):
    def test_steel_is_lit_from_the_top_left_however_the_blade_stands(self) -> None:
        for side in (1, -1):
            for quarter in range(4):
                turn = quarter * math.pi / 2
                away = (math.sin(turn) * side, -math.cos(turn) * side)  # Where its back faces.
                lit = away[0] + away[1] < 0
                self.assertEqual(planes([(x, y * side) for x, y in BACK], side, turn), [2, 1, 0] if lit else [0, 1, 1], (side, quarter))

    def test_steel_takes_any_back_line(self) -> None:
        self.assertEqual(planes(BACK[::-1], 1, 0.0), [2, 1, 0], "from the tip to the root")
        self.assertEqual(planes([(5, 0), (5, -20), (100, -20)], 1, 0.0, x=-10.0), [2, 1, 0], "a square root, left of it")
        self.assertEqual(planes([(0, -20), (90, -20), (90, 0)], 1, 0.0, x=130.0), [2, 1, 0], "a blunt tip, past it")
        short = finish.dressed(finish.steel(slab(), [(0, -20), (60, -4)], 1))
        self.assertEqual([shade(short, 130, y) for y in (-3.8, -2.0, -0.4)], [2, 1, 0], "past the line it keeps its last height")

    def test_grain_runs_along_its_line_on_any_shape(self) -> None:
        for a, b in (((0, 0), (100, 0)), ((60, -40), (60, 40))):
            part = finish.grain(slab(), a, b, 20.0)
            for x, y in ((30, 10), (70, -15)):
                here = part.test(x, y)
                size = math.dist(a, b)
                on = part.test(x + (b[0] - a[0]) / size * 5, y + (b[1] - a[1]) / size * 5)
                self.assertAlmostEqual(on.v, here.v)
                self.assertAlmostEqual(on.u, here.u + 5)

    def test_a_finish_never_changes_what_a_part_covers(self) -> None:
        ball = shapes.ball((10, 10), 9, 7)
        made = [finish.knot(ball, (8, 8)), finish.grain(ball, (0, 0), (20, 0), 7), finish.steel(ball, BACK, 1)]
        made += [shapes.ball((10, 10), 9, 7, surface=name) for name in ("wood", "sawn", "calm")]
        for part in made:
            done = finish.dressed(part)
            for x in range(21):
                for y in range(21):
                    self.assertEqual(done.test(x, y) is None, ball.test(x, y) is None, part.surface)

    def test_calm_has_no_highlight_of_its_own(self) -> None:
        part = finish.dressed(shapes.ball((10, 10), 9, 7, surface="calm"))
        self.assertEqual({shade(part, x, y) for x in range(4, 17) for y in range(5, 16)}, {0, 1})


if __name__ == "__main__":
    unittest.main()
