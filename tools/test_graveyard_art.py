# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/graveyard_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import enemy_parts  # noqa: E402
import graveyard_art as ga  # noqa: E402
import pixel_grid  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

load_tests = side_by_side.load_tests

PLAYER = {c for ramp in RAMPS for c in ramp}


def frames_of(path: Path) -> list[list[list[str | None]]]:
    """The frames of the file `path`, each its rows of pixels."""
    _draw, count, w, _h = ga.looks()[path]
    rows = ga.picture(path).pixels
    wide = w * sr.DETAIL
    return [[row[i * wide:(i + 1) * wide] for row in rows] for i in range(count)]


class GraveyardArtTest(unittest.TestCase):
    SLOW = 15

    @classmethod
    def setUpClass(cls) -> None:
        ga.draw_all(list(ga.looks()))

    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(ga.main(["--check"]), 0, "run tools/graveyard_art.py and commit its files")

    def test_palette_only_no_player_colour_nor_blight_and_closed(self) -> None:
        palette = set(pixel_grid.palette())
        for path in ga.looks():
            for frame in frames_of(path):
                colours = {c for row in frame for c in row} - {None}
                self.assertTrue(colours and colours <= palette, f"{path}: palette colours only")
                self.assertFalse(colours & PLAYER, f"{path}: no player colour")
                self.assertFalse(colours & set(sr.PALETTE["Blight"]), f"{path}: no Blight (the enemies' spells)")
                if path in ga.LIGHTS:
                    continue
                high, wide = len(frame), len(frame[0])
                for y in range(high):
                    for x in range(wide):
                        if frame[y][x] in (None, OUTLINE):
                            continue
                        closed = 0 < y < high - 1 and 0 < x < wide - 1 and all(frame[y + j][x + i] is not None for j in (-1, 0, 1) for i in (-1, 0, 1))
                        self.assertTrue(closed, f"{path}: ({x}, {y}) closed in by its outline, inside its frame")

    def test_a_fallen_staff_is_drawn_as_the_stuck_one(self) -> None:
        """Any stuck staff might be a foe (graveyard.md): its parts at rest are the decor's picture (the game's
        own are held to it by tests/content/enemies/test_fallen_staffs.gd)."""
        for name, head in (("fallen_fire", "crook"), ("fallen_frost", "claw"), ("fallen_storm", "ring")):
            parts = enemy_parts.enemies()[name]
            self.assertEqual(enemy_parts.composed(parts, ["roots", "foot", "head"], ga.STAFF_W, ga.STAFF_H).pixels, ga.picture(ga.PROPS / f"broken_{head}_stuck/still@2x.png").pixels, name)

    def test_the_bodies_take_no_stone_shadow_nor_a_player_colour(self) -> None:
        for name in ("fallen_fire", "fallen_frost", "fallen_storm", "grave_lantern", "pallbearer"):
            parts = enemy_parts.enemies()[name]
            for part in parts:
                colours = {c for row in enemy_parts.cut(part, parts).picture.pixels for c in row} - {None}
                self.assertTrue(colours <= set(pixel_grid.palette()), f"{name}, {part}: palette colours only")
                self.assertFalse(colours & PLAYER, f"{name}, {part}: no player colour")
                self.assertNotIn(sr.PALETTE["Stone"][0], colours, f"{name}, {part}: no Stone shadow (the floor's)")

    def test_each_staff_has_a_head_of_its_own(self) -> None:
        shapes = {head: tuple(tuple(c is not None for c in row) for row in sr.draw(ga._shift(draw(), 16.0, 20.0), 32, 24).pixels) for head, (draw, _keepsake) in ga.HEADS.items()}
        self.assertEqual(len(set(shapes.values())), len(shapes))

    def test_a_tombstones_stages_hand_over_and_move_on(self) -> None:
        """docs/STYLE.md, "Smooth": each stage starts on the last frame of the one before, and a frame
        keeps most of the frame before it."""
        for shape in ga.STONES:
            folder = ga.PROPS / f"tombstone_{shape}"
            stages = [frames_of(folder / f"{stage}@2x.png") for stage in ("intact", "cracking", "splitting", "falling")]
            for before, after in zip(stages, stages[1:]):
                self.assertEqual(after[0], before[-1], f"{shape}: a stage starts where the last one rests")
                for i, (a, b) in enumerate(zip(after, after[1:])):
                    kept = sum(p == q for ra, rb in zip(a, b) for p, q in zip(ra, rb))
                    self.assertGreater(kept, 0.75 * len(a) * len(a[0]), f"{shape} {i}: most pixels kept")

    def test_its_rubble_is_low(self) -> None:
        for shape in ga.STONES:
            rubble = frames_of(ga.PROPS / f"tombstone_{shape}/falling@2x.png")[-1]
            top = next(y for y, row in enumerate(rubble) if any(row)) / sr.DETAIL
            self.assertGreater(top, ga.TOMB_FOOT - 17.0, f"{shape}: half the stone's height at most, as nothing bumps into it")

    def test_the_flame_loops_and_stays_in_its_glass(self) -> None:
        frames = frames_of(ga.PROPS / "iron_lantern/flame@2x.png")
        glass = sr.PALETTE["Ice"][0]
        post = frames_of(ga.PROPS / "iron_lantern/post@2x.png")[0]
        for i, frame in enumerate(frames):
            self.assertNotEqual(frame, frames[i - 1], f"flame {i} moves")
            for y, row in enumerate(frame):
                for x, c in enumerate(row):
                    if c is not None:
                        self.assertEqual(post[y][x], glass, f"flame {i}: ({x}, {y}) in the glass")

    def test_an_unknown_name_is_refused(self) -> None:
        with self.assertRaises(SystemExit):
            ga.main(["--check", "nosuch"])


if __name__ == "__main__":
    unittest.main()
