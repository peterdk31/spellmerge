# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests of tools/ground_dressing.py, what lies on a room's ground and the light of its lamps
(docs/milestones/hub-look.md):  python3 -m unittest discover -s tools"""

from __future__ import annotations

import json
import random
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ground_dressing as gd  # noqa: E402
import hub_art  # noqa: E402

HUB = Path(__file__).resolve().parent.parent / "content/rooms/hub/hub.shape.json"
W, H = 80, 60
GREY = (60, 60, 60)


def _floor(d: int) -> bytearray:
    return bytearray(bytes((*GREY, 255)) * (W * d * H * d))


def _dressed(dressing: dict, free=None) -> tuple[bytearray, bytearray]:
    one, two = _floor(1), _floor(2)
    gd.dress({"dressing": dressing}, W, one, two, free or bytearray(b"\1" * (W * H)), bytearray(b"\1" * (W * H * 4)))
    return one, two


class DressingTest(unittest.TestCase):
    def test_a_thing_lies_where_it_is_put_at_both_details(self) -> None:
        one, two = _dressed({"things": [{"thing": "book_red", "at": [40, 30]}]})
        for image, d in ((one, 1), (two, 2)):
            changed = [(p % (W * d), p // (W * d)) for p in range(W * H * d * d) if tuple(image[p * 4:p * 4 + 3]) != GREY]
            self.assertGreater(len(changed), 100 * d * d)
            self.assertAlmostEqual(sum(x for x, _ in changed) / len(changed) / d, 40, delta=3)
            self.assertAlmostEqual(sum(y for _, y in changed) / len(changed) / d, 30, delta=3)

    def test_nothing_is_painted_off_the_free_floor(self) -> None:
        one, _ = _dressed({"things": [{"thing": "door", "at": [40, 30]}], "lights": [{"at": [40, 30], "reach": 40, "colour": "#ff9a3c", "strength": 1}]}, bytearray(W * H))
        self.assertEqual(one, _floor(1))

    def test_a_light_falls_off_smoothly_and_never_rings(self) -> None:
        _, two = _dressed({"lights": [{"at": [40, 30], "reach": 38, "colour": "#ffb85c", "strength": 0.9}]})
        row = [two[(60 * W * 2 + x) * 4] for x in range(80, 156)]
        self.assertEqual(row, sorted(row, reverse=True), "never brighter further off")
        self.assertGreater(row[0], GREY[0] * 1.7, "bright under the lamp")
        self.assertLessEqual(max(a - b for a, b in zip(row, row[1:])), 3, "no step one could see")

    def test_a_floor_is_brought_to_an_indexed_pictures_colours(self) -> None:
        image = bytearray(b"".join(bytes((x * 3 % 256, y * 4 % 256, (x + y) % 256, 255)) for y in range(H) for x in range(W)))
        first = bytes(image)
        gd.fewer(image, W, [(1, 2, 3)])
        self.assertLessEqual(len({bytes(image[p:p + 3]) for p in range(0, len(image), 4)}), gd.COLOURS)
        worst = max(max(abs(a - b) for a, b in zip(image[p:p + 3], first[p:p + 3])) for p in range(0, len(image), 4))
        self.assertLess(worst, 60, "each pixel near its own colour")

    def test_the_nearest_colour_is_the_nearest_of_all(self) -> None:
        dice = random.Random(4)
        for _ in range(60):
            kept = [bytes(dice.randrange(40) for _ in range(3)) for _ in range(dice.randrange(1, 60))]
            by_green = sorted(kept, key=lambda k: (k[1], k))
            for _ in range(40):
                r, g, b = (dice.randrange(-3, 43) for _ in range(3))
                self.assertEqual(gd._nearest(by_green, [k[1] for k in by_green], r, g, b),
                                 min(kept, key=lambda k: ((r - k[0]) ** 2 * 3 + (g - k[1]) ** 2 * 6 + (b - k[2]) ** 2, k)))

    def test_the_hubs_things_are_known_and_its_paths_are_drawn(self) -> None:
        shape = json.loads(HUB.read_text(encoding="utf-8"))
        for thing in shape["dressing"]["things"]:
            self.assertIn(thing["thing"], hub_art.FLAT)
        paths = next(area for area in shape["areas"] if area["name"] == "paths")
        self.assertEqual(paths["points"], gd.path_points(shape), "run tools/ground_dressing.py on it and commit")


if __name__ == "__main__":
    unittest.main()
