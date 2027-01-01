# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Sendoff's slingshot (tools/slingshot_art.py, kept staffs KS2): the files are what the rules draw,
at twice their world size, in palette colours only, and the swing never jumps."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import side_by_side  # noqa: E402
import slingshot_art as sling  # noqa: E402
import sprite_rules as sr  # noqa: E402

load_tests = side_by_side.load_tests


class SlingshotArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        for path, draw in sling.files().items():
            with self.subTest(path=path.name):
                self.assertTrue(path.exists(), f"{path} is missing: run tools/slingshot_art.py")
                self.assertEqual(path.read_bytes(), draw().png(), f"{path} differs: run tools/slingshot_art.py")

    def test_their_sizes(self) -> None:
        still, swing = sling.still(), sling.swing()
        self.assertEqual((still.width, still.height), (sling.W * sr.DETAIL, sling.H * sr.DETAIL))
        self.assertEqual((swing.width, swing.height), (still.width * sling.FRAMES, still.height))

    def test_palette_colours_only(self) -> None:
        allowed = {c for ramp in sr.PALETTE.values() for c in ramp} | {sr.OUTLINE}
        for path, draw in sling.files().items():
            with self.subTest(path=path.name):
                self.assertLessEqual({c for row in draw().pixels for c in row if c is not None}, allowed)

    def test_the_pouch_swings_without_a_jump(self) -> None:
        # The strip begins again after its last frame.
        places = [sling.pouch_at(frame)[0] for frame in [*range(sling.FRAMES), 0]]
        steps = [abs(b - a) for a, b in zip(places, places[1:])]
        self.assertLess(max(steps), 2.5)
        self.assertGreater(sum(steps), 2.0 * sling.SWING)


if __name__ == "__main__":
    unittest.main()
