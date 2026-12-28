# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/enemy_art.py and tools/sprite_rules.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import enemy_art  # noqa: E402
import enemy_parts  # noqa: E402
import pixel_grid  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

load_tests = side_by_side.load_tests

PLAYER = {c for ramp in RAMPS for c in ramp}
STONE_SHADOW = sr.PALETTE["Stone"][0]
# The castle's foes are of mixed ramps (`castle_shapes`: old brass, wax, plumes), so of gold, bone and wood they have one shade
# or two; and the Fallen Storm's gold is tarnished, and the Shepherd's collar is of that old brass.
TARNISHED = {(name, material) for name in ("candelabra", "door_knocker", "feather_duster", "latchkey", "snow_globe") for material in ("Spark", "Bone", "Wood")} | {("fallen_storm", "Spark"), ("shepherd", "Spark")}
# The gardens' foes the owner picked as drawn (2026-12-24) whose light is the look itself, by folder, picture and
# material: what shines (the bloom's middle, a rainbow, the light in the Can's glass) and a white beard in white flower.
AS_PICKED = {
    ("dibber", "middle", "Spark"), ("watering_can", "rainbow", "Leaf"), ("watering_can", "rainbow", "Spark"), ("watering_can", "belly", "Bone"),
    ("topiary", "beard", "Bone"),
    # The whites of its eyes, all the bone there is on its head.
    ("rake", "head", "Bone"),
    # Ram's horn: the light and shadow of bone, its own warm shade between them.
    ("shepherd", "hook", "Bone"),
}


class EnemyArtTest(unittest.TestCase):
    SLOW = 9

    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(enemy_art.main(["--check"]), 0, "run tools/enemy_art.py and commit its files")

    def test_palette_only_no_player_colour_no_stone_shadow_and_closed(self) -> None:
        palette = set(pixel_grid.palette())
        for path, draw in enemy_art.files().items():
            picture = draw()
            p = picture.pixels
            colours = {c for row in p for c in row} - {None}
            self.assertTrue(colours <= palette, f"{path.name}: palette colours only")
            self.assertFalse(colours & PLAYER, f"{path.name}: no player colour")
            self.assertNotIn(STONE_SHADOW, colours, f"{path.name}: no Stone shadow (the floor's)")
            loose = enemy_parts.enemies().get(path.parent.name, {}).get(path.name.removesuffix("@2x.png"))
            if loose is not None and not loose.outlined:
                # Light on another part: it lies inside that one's outline.
                continue
            for y in range(picture.height):
                for x in range(picture.width):
                    if p[y][x] is None or p[y][x] == OUTLINE:
                        continue
                    # The portrait's third frame is the eyes' glow alone, drawn with no outline.
                    if path.name.startswith("portrait") and x >= 384:
                        continue
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = y + dy, x + dx
                            # The handle runs on into the head below its frame.
                            if path.name.startswith("handle") and ny == picture.height:
                                continue
                            inside = 0 <= ny < picture.height and 0 <= nx < picture.width
                            self.assertTrue(inside and p[ny][nx] is not None, f"{path.name}: ({x}, {y}) closed in")

    def test_every_body_is_64_art_pixels_with_its_wood_in_three_shades(self) -> None:
        for name, parts in enemy_art.SPRITES.items():
            picture = sr.draw(parts(), 32, 32)
            self.assertEqual((picture.width, picture.height), (64, 64), name)
            colours = {c for row in picture.pixels for c in row}
            self.assertTrue(set(sr.PALETTE["Wood"]) <= colours, f"{name}: its wood in three shades")

    def test_loose_parts_are_cut_to_what_they_draw(self) -> None:
        for name, parts in enemy_parts.enemies().items():
            self.assertNotIn(name, enemy_art.SPRITES, f"{name}: drawn once")
            for part in parts:
                got = enemy_parts.cut(part, parts)
                # Pictures that take each other's place (`LoosePart.like`) share one box, as tight as all of them.
                alike = [enemy_parts.cut(n, parts).picture.pixels for n, one in parts.items() if (one.like or n) == (parts[part].like or part)]
                p = [[any(one[y][x] for one in alike) for x in range(got.picture.width)] for y in range(got.picture.height)]
                self.assertEqual((got.picture.width % 2, got.picture.height % 2), (0, 0), f"{name}, {part}: an even size")
                self.assertTrue(any(p[0]) and any(row[0] for row in p), f"{name}, {part}: no clear row above it nor column left of it")
                self.assertTrue(any(p[-1]) or any(p[-2]), f"{name}, {part}: nor below it")
                self.assertTrue(all(float(2 * v).is_integer() for v in got.position), f"{name}, {part}: turns about a whole art pixel")
                self.assertTrue(all(float(v).is_integer() for v in got.offset), f"{name}, {part}: its art on whole art pixels")

    def test_the_base_shade_covers_the_most(self) -> None:
        """docs/STYLE.md, "Light and shading": a material's base covers most of it, its light and
        shadow the edges (a glowing material, Fire, Arc, Void, and the face's pale sheets aside; the Fallen
        Storm's gold too, tarnished a shade down as its stuck staff's is, or it would read as loot; the castle's old
        brass, a shade down for the same reason, `castle_shapes`; and AS_PICKED)."""
        for path, draw in enemy_art.files().items():
            if path.name.startswith("eyes"):
                continue
            colours = [c for row in draw().pixels for c in row if c is not None]
            for material in ("Wood", "Leaf", "Spark", "Stone", "Bone"):
                if (path.parent.name, material) in TARNISHED or (path.parent.name, path.name.removesuffix("@2x.png"), material) in AS_PICKED:
                    continue
                counts = [colours.count(c) for c in sr.PALETTE[material]]
                if sum(counts) > 60:
                    self.assertGreaterEqual(counts[1], max(counts[0], counts[2]), f"{path.name}, {material}: {counts}")

    def test_an_unknown_name_is_refused(self) -> None:
        with self.assertRaises(SystemExit):
            enemy_art.main(["--check", "nosuch"])


if __name__ == "__main__":
    unittest.main()
