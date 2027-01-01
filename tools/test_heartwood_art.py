# SPDX-FileCopyrightText: 2027 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Heartwood (tools/heartwood_art.py, kept staffs KS5): the file is what the rules draw, in palette colours."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import heartwood_art  # noqa: E402
import sprite_rules as sr  # noqa: E402


class HeartwoodArtTest(unittest.TestCase):
    def test_the_file_is_what_the_rules_draw(self) -> None:
        self.assertEqual(heartwood_art.main(["--check"]), 0, "run tools/heartwood_art.py")

    def test_palette_colours_only_at_its_size(self) -> None:
        drawn = heartwood_art.picture()
        self.assertEqual((drawn.width, drawn.height), (heartwood_art.SIZE * sr.DETAIL,) * 2)
        allowed = {c for ramp in sr.PALETTE.values() for c in ramp} | {sr.OUTLINE}
        self.assertLessEqual({c for row in drawn.pixels for c in row if c is not None}, allowed)


if __name__ == "__main__":
    unittest.main()
