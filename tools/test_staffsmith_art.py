# SPDX-FileCopyrightText: 2027 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Staffsmith (tools/staffsmith_art.py): the files are what the rules draw, in palette colours only, none cut off at a
frame's edge, and his forehead on the anvil where the game hits."""

from __future__ import annotations

import math
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402
import staffsmith_art as smith  # noqa: E402

load_tests = side_by_side.load_tests
FIGURE = sr.ROOT / "gameplay/feel/smith_figure.gd"


class StaffsmithArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        allowed = {c for ramp in sr.GAME_RAMPS for c in ramp} | {sr.OUTLINE}
        for path, draw in smith.files().items():
            canvas = draw()
            with self.subTest(path.name):
                self.assertTrue(path.exists() and path.read_bytes() == canvas.png(), "it differs: run tools/staffsmith_art.py")
                self.assertLessEqual({c for row in canvas.pixels for c in row if c is not None}, allowed)

    def test_no_frame_cuts_him_off(self) -> None:
        for name, reach in (("rest", smith.NARROW), ("scratch", smith.NARROW), ("reach", smith.NARROW), ("ready", smith.NARROW), ("daze", smith.NARROW), ("tap", smith.WIDE), ("blow", smith.WIDE)):
            canvas = smith.files()[smith.FOLDER / f"{name}@2x.png"]()
            wide = sum(reach) * sr.DETAIL
            for frame in range(canvas.width // wide):
                edges = [row[x] for row in canvas.pixels for x in (frame * wide, (frame + 1) * wide - 1)] + canvas.pixels[0][frame * wide:(frame + 1) * wide]
                with self.subTest(name, frame=frame):
                    self.assertFalse([c for c in edges if c is not None and c != sr.OUTLINE])

    def test_the_game_has_his_measures(self) -> None:
        text = FIGURE.read_text(encoding="utf-8")
        for name, (left, right) in (("NARROW", smith.NARROW), ("WIDE", smith.WIDE)):
            self.assertRegex(text, rf"const {name}: Vector2 = Vector2\({left}\.0, {right}\.0\)")
        self.assertRegex(text, rf"const HIGH: float = {smith.HIGH}\.0")
        for clip, poses, hits in (("KNOCK", smith.TAPS, smith.TAP_HITS), ("BLOW", smith.BLOWS, smith.BLOW_HITS)):
            seconds, at = re.search(rf"Clip\.{clip}: Strip\.new\(.*?, \[(.*?)\], WIDE, (\d+)\)", text).groups()
            self.assertEqual((len(seconds.split(",")), int(at)), (len(poses), hits), clip)

    def test_his_forehead_comes_down_on_the_staff(self) -> None:
        x, y = (float(n) for n in re.search(r"const HIT: Vector2 = Vector2\((-?[\d.]+), (-?[\d.]+)\)", FIGURE.read_text(encoding="utf-8")).groups())
        curve = smith.Bend(smith.HIT)
        # The middle of the hammer's broad face: to the left of his neck, seen from him.
        neck, lean = curve.at(smith.NECK + 5.7), curve.lean(smith.NECK)
        face = (neck[0] - 9.4 * math.cos(lean), neck[1] + 9.4 * math.sin(lean))
        self.assertLess(abs(face[0] - x), 5.0)
        self.assertLess(abs(face[1] - y), 4.0)


if __name__ == "__main__":
    unittest.main()
