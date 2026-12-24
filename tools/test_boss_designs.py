# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The boss designs (tools/boss_designs/): every pose draws, whole, in the palette's colours."""
import importlib
import inspect
import sys
import tempfile
import unittest
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import render  # noqa: E402
import sprite_rules as sr  # noqa: E402
import wizard  # noqa: E402

POSES = {
    "bound.braid": ("still", "slam", "open"), "bound.apart": ("still",),
    "rod.bend": ("still", "pull", "open"), "rod.hook": ("still",),
    "spade.stoop": ("still", "throw", "open"),
    "rake.crown": ("still", "smack", "lying", "open"), "shears.leaf": ("still", "snip", "open"), "shears.half": ("left", "right"),
    "snuffer.lantern": ("still", "slam", "open"),
    "favourite.king": ("still", "cast", "admire", "undone"), "pair.crutch": ("still",), "pair.cane": ("still",),
    **{f"wizard.{design.replace('.', '_')}": ("still",) for design in wizard.DESIGNS},
}


def look(name: str) -> tuple[str, bool, bool, list[str]]:
    """What one pose's picture holds: anything at all, anything on its edge, colours outside the palette."""
    rows = render.picture(name).pixels
    known = {c for shades in sr.PALETTE.values() for c in shades} | {sr.OUTLINE}
    edge = any(rows[0]) or any(rows[-1]) or any(row[0] or row[-1] for row in rows)
    return name, any(any(row) for row in rows), edge, sorted({c for row in rows for c in row if c} - known)


class BossDesigns(unittest.TestCase):
    def test_every_design_is_listed(self) -> None:
        folder = Path(render.__file__).parent
        found = set()
        for module in (p.stem for p in folder.glob("*.py") if p.stem not in ("render", "shapes")):
            for name, made in inspect.getmembers(importlib.import_module(module), inspect.isfunction):
                if made.__module__ == module and "pose" in inspect.signature(made).parameters:
                    found.add(f"{module}.{name}")
        self.assertEqual(found, set(POSES), "POSES lists every design")

    def test_the_loose_parts_and_points_stay_the_same_ones_in_every_pose(self) -> None:
        for design in ("bound.braid", "spade.stoop", "rod.bend", "favourite.king", "rake.crown", "shears.leaf", "snuffer.lantern"):
            still = render.made(f"{design}.still")[0]
            for pose in POSES[design]:
                with self.subTest(f"{design}.{pose}"):
                    staff = render.made(f"{design}.{pose}")[0]
                    self.assertLessEqual(set(staff.pieces), set(still.pieces))
                    self.assertEqual(set(staff.points), set(still.points))
                    self.assertLessEqual({"foot", "ground", "grip", "neck", "tip"}, set(staff.points))
                    self.assertEqual(set(staff.hits), set(still.hits))
                    for left, top, right, bottom in staff.hits.values():
                        self.assertTrue(left < right and top < bottom, "a hit box with nothing in it")

    def test_the_boxes_cover_their_part_and_no_pose_is_drawn_larger(self) -> None:
        # A design's solid part, and the box it is hit in: in every pose most of it is inside, and it is as large as before.
        for design, piece, box in (("rake.crown", "block", "head"), ("rake.crown", "tines", "tines"), ("shears.leaf", "blade_left", "blade_left"),
                                   ("shears.leaf", "blade_right", "blade_right"), ("spade.stoop", "blade", "blade"), ("rod.bend", "reel", "reel"),
                                   ("snuffer.lantern", "bell", "bell")):
            areas = {}
            for pose in POSES[design]:
                staff, size = render.made(f"{design}.{pose}")
                drawn = [(x / 2, y / 2) for y, row in enumerate(sr.draw(staff.pieces[piece], *size).pixels) for x, c in enumerate(row) if c]
                left, top, right, bottom = staff.hits[box]
                areas[pose] = len(drawn)
                with self.subTest(f"{design}.{pose} {piece}"):
                    self.assertGreater(sum(left <= x <= right and top <= y <= bottom for x, y in drawn) / len(drawn), 0.7)
                    self.assertAlmostEqual(areas[pose] / areas["still"], 1.0, delta=0.12)

    def test_the_snuffers_bare_head_is_all_in_its_box(self) -> None:
        # `dark` grows when the bell is off, and that is when it is hit.
        for pose in POSES["snuffer.lantern"]:
            staff, size = render.made(f"snuffer.lantern.{pose}")
            left, top, right, bottom = staff.hits["head"]
            drawn = [(x / 2, y / 2) for y, row in enumerate(sr.draw(staff.pieces["dark"], *size).pixels) for x, c in enumerate(row) if c]
            with self.subTest(pose):
                self.assertGreater(sum(left <= x <= right and top <= y <= bottom for x, y in drawn) / len(drawn), 0.9)

    def test_each_half_of_the_shears_is_made_of_the_whole_ones_pieces(self) -> None:
        whole = render.made("shears.leaf.still")[0]
        for side in POSES["shears.half"]:
            half = render.made(f"shears.half.{side}")[0]
            self.assertLessEqual(set(half.pieces), set(whole.pieces))
            self.assertTrue(all(name == "pin" or name.endswith(side) for name in half.pieces))
            self.assertEqual(set(half.points), set(whole.points))
            self.assertLessEqual(set(half.hits), set(whole.hits))

    def test_a_design_is_written_piece_by_piece_with_its_points(self) -> None:
        with tempfile.TemporaryDirectory() as out:
            said = render.one((out, "spade.stoop.still", True))
            written = sorted(p.name.split("_", 1)[1][:-4] for p in Path(out).iterdir())
        self.assertEqual(written, sorted(render.made("spade.stoop.still")[0].pieces))
        self.assertIn("point foot: (0, 0)", said)
        self.assertIn("hit blade: (", said)

    def test_every_pose_is_whole_and_in_the_palette(self) -> None:
        with ProcessPoolExecutor() as pool:
            for name, drawn, cut, strange in pool.map(look, [f"{design}.{pose}" for design, poses in POSES.items() for pose in poses]):
                with self.subTest(name):
                    self.assertTrue(drawn, "nothing drawn")
                    self.assertFalse(cut, "it runs off its picture: give it a larger SIZE")
                    self.assertEqual(strange, [], "colours outside docs/STYLE.md's palette")


if __name__ == "__main__":
    unittest.main()
