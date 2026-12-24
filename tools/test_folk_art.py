# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub folk's and their cage's art (tools/folk_art.py, meta progression MP8): the files are what
the rules draw, each look its frames at twice its world size, palette colours only."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import folk_art  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402

load_tests = side_by_side.load_tests


class FolkArtTest(unittest.TestCase):
    SLOW = 10

    def test_the_files_are_what_the_rules_draw(self) -> None:
        for path, draw in folk_art.files().items():
            with self.subTest(path=path.name):
                self.assertTrue(path.exists(), f"{path} is missing: run tools/folk_art.py")
                self.assertEqual(path.read_bytes(), draw().png(), f"{path} differs: run tools/folk_art.py")

    def test_each_look_is_its_frames_at_twice_its_size(self) -> None:
        for name, look in folk_art.LOOKS.items():
            with self.subTest(folk=name):
                canvas = folk_art._strip(look, folk_art.FRAMES, folk_art.W, folk_art.H)()
                self.assertEqual((canvas.width, canvas.height), (folk_art.W * sr.DETAIL * folk_art.FRAMES, folk_art.H * sr.DETAIL))

    def test_palette_colours_only(self) -> None:
        allowed = {c for ramp in sr.PALETTE.values() for c in ramp} | {sr.OUTLINE}
        for path, draw in folk_art.files().items():
            with self.subTest(path=path.name):
                used = {c for row in draw().pixels for c in row if c is not None}
                self.assertLessEqual(used, allowed)

    def test_each_folk_differs_from_the_others(self) -> None:
        drawn = {name: folk_art._strip(look, 1, folk_art.W, folk_art.H)().png() for name, look in folk_art.LOOKS.items()}
        self.assertEqual(len(set(drawn.values())), len(drawn))


if __name__ == "__main__":
    unittest.main()
