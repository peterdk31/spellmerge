# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/wizards_room_art.py:  python3 -m unittest discover -s tools"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_grid  # noqa: E402
import side_by_side  # noqa: E402
import wizards_room_art as art  # noqa: E402

load_tests = side_by_side.load_tests


class WizardsRoomArtTest(unittest.TestCase):
    SLOW = 10

    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/wizards_room_art.py and commit its files")

    def test_palette_only(self) -> None:
        palette = set(pixel_grid.palette())
        for path, draw in art.files().items():
            colours = {c for row in draw().pixels for c in row} - {None}
            # The wizard alone wears colours of his own (the owner's pick, docs/milestones/wizard-boss.md, "The look").
            if path.name == "wizard@2x.png":
                colours -= set(art.ROBE.values())
            self.assertTrue(colours <= palette, f"{path.name}: palette colours only ({colours - palette})")


if __name__ == "__main__":
    unittest.main()
