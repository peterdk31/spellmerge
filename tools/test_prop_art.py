# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/prop_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_grid  # noqa: E402
import prop_art  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

PLAYER = {c for ramp in RAMPS for c in ramp}
BLIGHT = set(sr.PALETTE["Blight"])

# Each look's frame in world units (its 1x art's size) and its frames: they never change.
SIZES = {
    "arc_lodestone": (24, 32, 1), "burial_jar": (24, 24, 1), "crate": (24, 24, 1), "exploding_barrel": (24, 32, 1),
    "fountain": (32, 32, 1), "fire_pit": (48, 56, 1), "rune_circle": (136, 136, 1), "runekeeper": (32, 56, 1),
    "cracked_pillar": (24, 48, 1), "run_switch": (44, 48, 1), "armory_stand/idle": (44, 48, 1), "training_dummy": (52, 66, 1),
}
FRAMES = {"cracking": 6, "splitting": 7, "collapsing": 9, "flames": 8, "spark": 6, "spout": 8, "ripples": 8,
          "crate/broken": 6, "exploding_barrel/broken": 7, "burial_jar/shattered": 6,
          "cracked_pillar/cracked": 5, "emblem": 8, "dummy": 9, "washing": 4, "mouse": 6, "lost": 4, "wardrobe": 5, "cracked_pillar/rubble": 7, "puff": 7, "crackle": 6,
          "smoulder": 8, "pulse_1": 5, "stirred": 8, "pulse_2": 5, "roused": 8, "pulse_3": 7, "awake": 12, "talk": 8,
          "runes": 12, "disc": 12, "wake_glyphs": 16, "wake_runes": 16, "wake_disc": 16, "flare": 6,
          "flare_dim": 6}


class PropArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(prop_art.main(["--check"]), 0, "run tools/prop_art.py and commit its files")

    def test_palette_only_no_player_colour_nor_blight_and_closed(self) -> None:
        palette = set(pixel_grid.palette())
        for path, draw in prop_art.files().items():
            picture = draw()
            p = picture.pixels
            colours = {c for row in p for c in row} - {None}
            self.assertTrue(colours <= palette, f"{path.name}: palette colours only")
            self.assertFalse(colours & PLAYER, f"{path.name}: no player colour")
            self.assertFalse(colours & BLIGHT, f"{path.name}: no Blight (the enemies' spells)")
            if path.name.endswith("_motes.svg") or path in prop_art.LIGHTS:
                continue
            for y in range(picture.height):
                for x in range(picture.width):
                    if p[y][x] is None or p[y][x] == OUTLINE:
                        continue
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            ny, nx = y + dy, x + dx
                            inside = 0 <= ny < picture.height and 0 <= nx < picture.width
                            if not inside or p[ny][nx] is None:
                                self.fail(f"{path.name}: ({x}, {y}) not closed in")

    def test_each_look_is_its_1x_size_at_twice_the_pixels(self) -> None:
        for path, draw in prop_art.files().items():
            picture = draw()
            stem = path.name.split("@")[0].split(".")[0]
            if path.name.endswith("_motes.svg"):
                w, h, _ = SIZES[path.parent.name]
                self.assertEqual((picture.width, picture.height), (w, h), f"{path.name}: a mask stays 1x")
                continue
            self.assertIn("@2x", path.name, f"{path.name}: named @2x")
            frames = FRAMES.get(f"{path.parent.name}/{stem}", FRAMES.get(stem, 1))
            self.assertEqual(picture.width % (frames * sr.DETAIL), 0, f"{path.name}: {frames} frames of whole world units")
            self.assertEqual(picture.height % sr.DETAIL, 0, path.name)
            size = SIZES.get(f"{path.parent.name}/{stem}", SIZES.get(path.parent.name))
            if size is not None:
                w, h = size[:2]
                self.assertEqual((picture.width // frames, picture.height), (w * sr.DETAIL, h * sr.DETAIL), path.name)

    def test_each_crumble_starts_where_the_stage_before_rests(self) -> None:
        """docs/STYLE.md, "Smooth": stages hand over, so the crypt pillar falls as one movement."""
        stages = [[prop_art.crypt_intact()], [prop_art.crypt_cracking(i) for i in range(6)],
                  [prop_art.crypt_splitting(i) for i in range(7)], [prop_art.crypt_collapsing(i) for i in range(9)]]
        for before, after in zip(stages, stages[1:]):
            self.assertEqual(sr.draw(after[0], 48, 64).pixels, sr.draw(before[-1], 48, 64).pixels)

    def test_a_crumble_changes_a_little_each_frame(self) -> None:
        """No frame of a crumble is the one before it, and none jumps to a new picture."""
        for name, count in (("cracking", 6), ("splitting", 7), ("collapsing", 9)):
            frames = [sr.draw(getattr(prop_art, f"crypt_{name}")(i), 48, 64).pixels for i in range(count)]
            for i in range(1, count - 1):
                kept = sum(a == b for ra, rb in zip(frames[i - 1], frames[i]) for a, b in zip(ra, rb))
                self.assertGreater(kept, 0.75 * 96 * 128, f"{name} {i}: most pixels kept")

    def test_the_cracked_pillar_cracks_and_falls_from_where_it_rests(self) -> None:
        """docs/STYLE.md, "Smooth": its crack starts from the whole pillar and ends cracked; its fall
        starts cracked and ends as its rubble, a little changed each frame."""
        cracking = [sr.draw(prop_art.pillar_cracking(i), 24, 48).pixels for i in range(prop_art.CRACK_FRAMES)]
        falling = [sr.draw(prop_art.pillar_collapsing(i), 24, 48).pixels for i in range(prop_art.COLLAPSE_FRAMES)]
        self.assertEqual(cracking[0], sr.draw(prop_art.pillar_intact(), 24, 48).pixels)
        self.assertEqual(cracking[-1], sr.draw(prop_art.pillar_cracked(), 24, 48).pixels)
        self.assertEqual(falling[0], cracking[-1])
        self.assertEqual(falling[-1], sr.draw(prop_art.pillar_rubble(), 24, 48).pixels)
        for strip in (cracking, falling):
            for a, b in zip(strip, strip[1:]):
                self.assertNotEqual(a, b, "each frame moves on")

    def test_the_dust_heaps_puff_starts_on_the_heap_and_ends_clear(self) -> None:
        first = sr.draw(prop_art.heap_puff(0), prop_art.PUFF_W, prop_art.PUFF_H).pixels
        heap = sr.draw(prop_art.heap_heap(), prop_art.HEAP_W, prop_art.HEAP_H).pixels
        across, down = (prop_art.PUFF_W - prop_art.HEAP_W) // 2, prop_art.PUFF_H - prop_art.HEAP_H - 1
        # The heap's shape in the puff's frame (its look a unit higher than the scattered
        # one's feet); its grit's speckle is drawn where it lies, so only the shape is the same.
        for y, row in enumerate(heap):
            for x, c in enumerate(row):
                self.assertEqual(first[y + down * sr.DETAIL][x + across * sr.DETAIL] is None, c is None, f"({x}, {y})")
        last = sr.draw(prop_art.heap_puff(prop_art.PUFF_FRAMES - 1), prop_art.PUFF_W, prop_art.PUFF_H).pixels
        self.assertTrue(all(c is None for row in last for c in row), "its last frame clear")

    def test_the_runekeepers_looks_hand_over_frame_to_frame(self) -> None:
        """docs/STYLE.md, "Smooth": each pulse starts where the state before it rests and ends where
        the state after it starts, so its states play as one movement (hub awakening HA2)."""
        looks = {state: [prop_art.keeper_frame(state, i) for i in range(count)] for state, _frame, count in prop_art.KEEPER_LOOKS}
        order = [state for state, _frame, _count in prop_art.KEEPER_LOOKS]
        for before, after in zip(order, order[1:]):
            if after.startswith("pulse"):
                self.assertEqual(looks[after][0], looks[before][0], f"{after} starts where {before} rests")
            else:
                self.assertEqual(looks[after][0], looks[before][-1], f"{after} starts where {before} ends")

    def test_the_runekeeper_changes_a_little_each_frame(self) -> None:
        """No frame of its looks jumps to a new picture: its eyes, brows and runes move by steps."""
        for state, _frame, count in prop_art.KEEPER_LOOKS:
            frames = [prop_art.keeper_frame(state, i) for i in range(count)]
            for i in range(1, count):
                kept = sum(a == b for ra, rb in zip(frames[i - 1], frames[i]) for a, b in zip(ra, rb))
                self.assertGreater(kept, 0.9 * 64 * 112, f"{state} {i}: most pixels kept")

    def test_the_runekeeper_talks_from_where_it_rests_awake_and_loops(self) -> None:
        """Its talking frames (hub awakening HA-N) start on its first awake frame, change a little each
        frame and their last leads back to their first (docs/STYLE.md, "Smooth")."""
        state, _frame, count = prop_art.KEEPER_TALK_LOOK
        frames = [prop_art.keeper_frame(state, i) for i in range(count)]
        self.assertEqual(frames[0], prop_art.keeper_frame("awake", 0), "it starts where it rests awake")
        for i in range(count):
            a, b = frames[i - 1], frames[i]
            self.assertNotEqual(a, b, f"talk {i}: it moves")
            kept = sum(x == y for ra, rb in zip(a, b) for x, y in zip(ra, rb))
            self.assertGreater(kept, 0.9 * 64 * 112, f"talk {i}: most pixels kept")

    def test_its_eyes_open_and_its_runes_light_a_step_a_level(self) -> None:
        self.assertEqual(list(prop_art.KEEPER_OPEN), sorted(set(prop_art.KEEPER_OPEN)))
        self.assertEqual(list(prop_art.KEEPER_LIT_RUNES), sorted(set(prop_art.KEEPER_LIT_RUNES)))
        self.assertEqual(prop_art.KEEPER_LIT_RUNES[-1], len(prop_art.KEEPER_RUNES), "awake, every rune down its shaft lit")

    def test_every_mask_point_lies_on_its_look(self) -> None:
        bodies = {
            "arc_lodestone/idle_motes.svg": prop_art.lodestone_idle(),
            "arc_lodestone/charged_motes.svg": prop_art.lodestone_charged(),
            "exploding_barrel/idle_motes.svg": prop_art.barrel_idle(),
            "fountain/still_motes.svg": prop_art.fountain_still(),
            "fountain/welling_motes.svg": prop_art.fountain_welling() + prop_art.fountain_spout(0),
        }
        for name, parts in bodies.items():
            mask = prop_art.files()[prop_art.PROPS / name]()
            body = sr.draw(parts, mask.width, mask.height)
            lit = [(x, y) for y in range(mask.height) for x in range(mask.width) if mask.pixels[y][x] is not None]
            self.assertTrue(lit, name)
            for x, y in lit:
                block = [body.pixels[y * 2 + j][x * 2 + i] for j in (0, 1) for i in (0, 1)]
                self.assertTrue(any(c not in (None, OUTLINE) for c in block), f"{name}: ({x}, {y}) on the art")

    def test_an_unknown_name_is_refused(self) -> None:
        with self.assertRaises(SystemExit):
            prop_art.main(["--check", "nosuch"])


if __name__ == "__main__":
    unittest.main()
