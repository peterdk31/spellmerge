# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/intro_wizard_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import intro_wizard_art as art  # noqa: E402
import pixel_grid  # noqa: E402


class IntroWizardArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/intro_wizard_art.py and commit its files")

    def test_palette_only_and_inside_the_frame(self) -> None:
        palette = set(pixel_grid.palette())
        for path, draw in art.files().items():
            rows = draw().pixels
            self.assertTrue({c for row in rows for c in row} - {None} <= palette, f"{path.name}: palette colours only")
            self.assertFalse(any(rows[0]) or any(rows[-1]), f"{path.name}: nothing cut at the top or the bottom")
            wide = art.SIZE[0] * art.sr.DETAIL
            for frame in range(len(art.FRAMES)):
                for x in (frame * wide, frame * wide + wide - 1):
                    self.assertFalse(any(row[x] for row in rows), f"{path.name}: frame {frame} is cut at its side")


if __name__ == "__main__":
    unittest.main()
