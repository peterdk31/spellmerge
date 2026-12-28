# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/sheep_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_grid  # noqa: E402
import sheep_art  # noqa: E402


class SheepArtTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.drawn = {path.name: (path, draw()) for path, draw in sheep_art.files().items()}

    def test_the_files_are_what_the_rules_draw(self) -> None:
        for name, (path, picture) in self.drawn.items():
            self.assertEqual(path.read_bytes(), picture.png(), f"run tools/sheep_art.py and commit {name}")

    def test_palette_colours_but_for_what_the_game_tints(self) -> None:
        palette = set(pixel_grid.palette())
        for name, (_path, picture) in self.drawn.items():
            colours = {c for row in picture.pixels for c in row} - {None}
            if name in ("bow@2x.png", "hooves@2x.png"):
                greys = set(sheep_art.sr.PALETTE["Undyed"])
                self.assertTrue(colours - palette <= greys, colours - palette - greys)
            else:
                self.assertTrue(colours <= palette, f"{name}: {colours - palette}")

    def test_every_frame_is_drawn_and_none_is_cut_by_its_frame(self) -> None:
        frames = {"body@2x.png": (sheep_art.FRAME, sheep_art.FRAME), "head@2x.png": sheep_art.HEAD,
                  "bow@2x.png": sheep_art.BOW, "hooves@2x.png": (sheep_art.FRAME, sheep_art.FRAME), "tufts@2x.png": (sheep_art.TUFT, sheep_art.TUFT)}
        for name, (wide, tall) in frames.items():
            rows = self.drawn[name][1].pixels
            wide, tall = wide * 2, tall * 2
            for top in range(0, len(rows), tall):
                for left in range(0, len(rows[0]), wide):
                    frame = [row[left:left + wide] for row in rows[top:top + tall]]
                    self.assertTrue(any(c for row in frame for c in row), f"{name}: empty frame at {left}, {top}")
                    edge = frame[0] + frame[-1] + [row[0] for row in frame] + [row[-1] for row in frame]
                    self.assertFalse(any(edge), f"{name}: the frame at {left}, {top} is cut")


if __name__ == "__main__":
    unittest.main()
