# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/crypt_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import crypt_art as ca  # noqa: E402
import pixel_grid  # noqa: E402
import sprite_rules as sr  # noqa: E402
from staff_art import OUTLINE, RAMPS  # noqa: E402

PLAYER = {c for ramp in RAMPS for c in ramp}
Frame = list[list[str | None]]

# The props' frames in world units and how many each stage has: they never change (their sizes, their
# feet and what they block are the props' resources').
PROPS = {
    "crypt_pillar/intact": (48, 64, 1), "crypt_pillar/cracking": (48, 64, 6), "crypt_pillar/splitting": (48, 64, 7), "crypt_pillar/collapsing": (48, 64, 9),
    "cracked_pillar/intact": (24, 48, 1), "cracked_pillar/cracked": (24, 48, 5), "cracked_pillar/rubble": (24, 48, 7),
    "crypt_pillar/roots": (ca.ROOTS_W, ca.ROOTS_H, 1), "crypt_pillar/roots_falling": (ca.ROOTS_W, ca.ROOTS_H, 9),
    "burial_jar/idle": (24, 24, 1), "burial_jar/shattered": (24, 24, 6),
    "crate/idle": (24, 24, 1), "crate/cracked": (24, 24, 1), "crate/broken": (24, 24, 6),
}
# How each thing breaks: the stages in order, each starting on the last frame of the one before.
STAGES = {
    "crypt_pillar": ("intact", "cracking", "splitting", "collapsing"),
    "cracked_pillar": ("intact", "cracked", "rubble"),
    "burial_jar": ("idle", "shattered"),
}
# The other drawings of a prop, by the end of their files' names ("": the first).
OTHERS = {"crypt_pillar": ("",), "cracked_pillar": ("", "_statue"), "burial_jar": ("", "_pot")}


def frames_of(path: Path) -> list[Frame]:
    """The frames of the file `path`, each its rows of pixels."""
    _draw, w, _h, count, _outlined = ca.looks()[path]
    rows = ca.picture(path).pixels
    wide = w * sr.DETAIL
    return [[row[i * wide:(i + 1) * wide] for row in rows] for i in range(count)]


def prop(folder: str, stage: str) -> list[Frame]:
    """The frames of a prop's stage, whichever type its file is."""
    return next(frames_of(path) for path in ca.looks() if path.parent.name == folder and path.name.split("@")[0] == stage)


def box_of(frame: Frame) -> tuple[int, int, int, int]:
    rows = [y for y, row in enumerate(frame) if any(row)]
    columns = [x for row in frame for x, c in enumerate(row) if c]
    return min(columns), rows[0], max(columns), rows[-1]


class CryptArtTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        ca.draw_all(list(ca.looks()))

    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(ca.main(["--check"]), 0, "run tools/crypt_art.py and commit its files")

    def test_another_tool_s_ramps_change_no_colour(self) -> None:
        def colours() -> list[str | None]:
            return [part.colour for part in ca.urn_stack() + ca.staffs_leaning()]
        alone = colours()
        ca.PALETTE["Of another tool"] = (ca.PALETTE["Oil"][0], ca.PALETTE["Wood"][0], ca.PALETTE["Bone"][0])
        try:
            self.assertEqual(colours(), alone)
        finally:
            del ca.PALETTE["Of another tool"]

    def test_palette_only_no_player_colour_nor_blight_and_closed(self) -> None:
        palette = set(pixel_grid.palette())
        for path, (_draw, _w, _h, _count, outlined) in ca.looks().items():
            for frame in frames_of(path):
                colours = {c for row in frame for c in row} - {None}
                self.assertTrue(colours and colours <= palette, f"{path}: palette colours only")
                self.assertFalse(colours & PLAYER, f"{path}: no player colour")
                self.assertFalse(colours & set(sr.PALETTE["Blight"]), f"{path}: no Blight (the enemies' spells)")
                if not outlined:
                    continue
                high, wide = len(frame), len(frame[0])
                for y in range(high):
                    for x in range(wide):
                        if frame[y][x] in (None, OUTLINE):
                            continue
                        closed = 0 < y < high - 1 and 0 < x < wide - 1 and all(frame[y + j][x + i] is not None for j in (-1, 0, 1) for i in (-1, 0, 1))
                        self.assertTrue(closed, f"{path}: ({x}, {y}) closed in by its outline, inside its frame")

    def test_a_prop_keeps_its_frame(self) -> None:
        for path, (_draw, w, h, count, _outlined) in ca.looks().items():
            if path.parent.parent != ca.PROPS:
                continue
            stage = path.name.split("@")[0]
            for way in ca.ROOTS:
                stage = stage.replace(f"roots_{way}", "roots")
            for end in OTHERS.get(path.parent.name, ("",)):
                stage = stage.removesuffix(end) if end else stage
            self.assertEqual((w, h, count), PROPS[f"{path.parent.name}/{stage}"], str(path))

    def test_a_props_stages_hand_over_and_move_on(self) -> None:
        """docs/STYLE.md, "Smooth": each stage starts on the last frame of the one before, and a frame
        keeps most of the frame before it."""
        for folder, names in STAGES.items():
            for end in OTHERS[folder]:
                stages = [prop(folder, name + end) for name in names]
                for before, after in zip(stages, stages[1:]):
                    self.assertEqual(after[0], before[-1], f"{folder}{end}: a stage starts where the last one rests")
                    for i, (a, b) in enumerate(zip(after, after[1:])):
                        self.assertNotEqual(a, b, f"{folder}{end} {i}: it moves on")
                        kept = sum(p == q for ra, rb in zip(a, b) for p, q in zip(ra, rb))
                        self.assertGreater(kept, 0.5 * len(a) * len(a[0]), f"{folder}{end} {i}: most pixels kept")

    def test_a_props_drawings_stand_alike(self) -> None:
        """What blocks looks as large as it blocks: another drawing of a prop stands on the same foot
        and is about as big, within 2 units a side."""
        for folder, ends in OTHERS.items():
            whole = box_of(prop(folder, STAGES[folder][0])[0])
            for end in ends[1:]:
                other = box_of(prop(folder, STAGES[folder][0] + end)[0])
                self.assertEqual(other[3], whole[3], f"{folder}{end}: the same foot")
                for a, b in zip(whole, other):
                    self.assertLessEqual(abs(a - b), 2 * sr.DETAIL, f"{folder}{end}: about as big")

    def test_the_roots_go_down_the_pillar_each_their_own_way(self) -> None:
        """Every way down is another shape, lies on the pillar it is drawn over, starts to fall whole
        and ends as a length over the heap."""
        pillar = box_of(prop("crypt_pillar", "intact")[0])
        # The roots' frame on the pillar's: the same feet, the same middle.
        dx, dy = (ca.PILLAR_W - ca.ROOTS_W) * sr.DETAIL // 2, (ca.PILLAR_H - ca.ROOTS_H) * sr.DETAIL
        whole = {way: prop("crypt_pillar", f"roots_{way}")[0] for way in ca.ROOTS}
        self.assertEqual(len({str(frame) for frame in whole.values()}), len(ca.ROOTS), "each its own shape")
        for way, frame in whole.items():
            left, top, right, bottom = box_of(frame)
            self.assertTrue(pillar[0] <= left + dx and right + dx <= pillar[2] and pillar[1] <= top + dy and bottom + dy <= pillar[3], f"roots_{way}: on the pillar")
            falling = prop("crypt_pillar", f"roots_{way}_falling")
            self.assertEqual(falling[0], frame, f"roots_{way}: whole as the pillar starts to fall")
            for i, (a, b) in enumerate(zip(falling, falling[1:])):
                self.assertNotEqual(a, b, f"roots_{way} {i}: they move on")
            self.assertGreater(box_of(falling[-1])[1], box_of(frame)[3] // 2, f"roots_{way}: last, low over the heap")

    def test_what_stands_in_a_sarcophagus_s_place_fills_it(self) -> None:
        """What blocks looks as large as it blocks: the wall under each is the whole 64 by 32 units."""
        for name in ("workbench", "staff_rack"):
            left, top, right, bottom = box_of(frames_of(ca.FLOORS / f"{name}@2x.png")[0])
            self.assertLessEqual(max(left, 127 - right), 2 * sr.DETAIL, f"{name}: as wide as it blocks")
            self.assertLessEqual(max(top, 63 - bottom), 3 * sr.DETAIL, f"{name}: as deep as it blocks")

    def test_the_floors_things_are_quieter_than_what_moves(self) -> None:
        """What lies flat in a fight's floor keeps to the dark and middle shades, but for thin lines."""
        light = {sr.PALETTE["Bone"][2], sr.PALETTE["Spark"][1], sr.PALETTE["Spark"][2]}
        for name in ("runner", "floor_ring", "medallion", "drain", "claw_marks", "tally"):
            for frame in frames_of(next(p for p in ca.looks() if p.name == f"{name}@2x.png")):
                self.assertFalse({c for row in frame for c in row} & light, f"{name}: nothing bright on the floor")

    def test_every_wick_has_a_place_and_the_flame_dances(self) -> None:
        for name, wicks in ca.FLAMES.items():
            _draw, w, h, _count, _outlined = ca.looks()[next(p for p in ca.looks() if p.name.split("@")[0] == name)]
            for x, y in wicks:
                self.assertTrue(0 < x < w and 0 < y < h, f"{name}: a wick at ({x}, {y}) in its frame")
        frames = frames_of(ca.CRYPT / "flame@2x.png")
        self.assertEqual(len(frames), ca.FLAME_FRAMES)
        for i, frame in enumerate(frames):
            self.assertNotEqual(frame, frames[i - 1], f"flame {i} moves")

    def test_an_unknown_name_is_refused(self) -> None:
        with self.assertRaises(SystemExit):
            ca.main(["--check", "nosuch"])


if __name__ == "__main__":
    unittest.main()
