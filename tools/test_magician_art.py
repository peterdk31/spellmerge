# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Magician's art (tools/magician_art.py): the files are what the rules draw, the strips hold their
frames, and only the palette's colours and his own are used."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import magician_art as art  # noqa: E402
import side_by_side  # noqa: E402
import sprite_rules as sr  # noqa: E402

load_tests = side_by_side.load_tests


class MagicianArtTest(unittest.TestCase):
    SLOW = 10

    def test_the_files_are_what_the_rules_draw(self) -> None:
        for path, draw in art.files().items():
            with self.subTest(path=path.name):
                self.assertTrue(path.exists(), f"{path} is missing: run tools/magician_art.py")
                self.assertEqual(path.read_bytes(), draw().png(), f"{path} differs: run tools/magician_art.py")

    def test_the_strips_hold_their_frames(self) -> None:
        gloves = art.gloves()
        self.assertEqual((gloves.width, gloves.height), (art.GLOVE * sr.DETAIL * len(art.GLOVES) * 2, art.GLOVE * sr.DETAIL))
        self.assertEqual(art.curtain().width, art.HALF_W * art.CURTAIN)

    def test_palette_colours_and_his_own_only(self) -> None:
        allowed = {c for ramp in sr.PALETTE.values() for c in ramp} | {sr.OUTLINE} | set(art.LACQUER + art.SILK + art.CLOTH)
        for path, draw in art.files().items():
            with self.subTest(path=path.name):
                used = {c for row in draw().pixels for c in row if c is not None}
                self.assertLessEqual(used, allowed)


if __name__ == "__main__":
    unittest.main()
