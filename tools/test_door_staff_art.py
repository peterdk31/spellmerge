# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Door Staff's rough art (tools/door_staff_art.py, docs/milestones/boss-duo.md): the files are what
the rules draw, in palette colours only."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import door_staff_art  # noqa: E402
import sprite_rules as sr  # noqa: E402


class DoorStaffArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        for path, draw in door_staff_art.FILES.items():
            with self.subTest(path=path.name):
                self.assertTrue(path.exists(), f"{path} is missing: run tools/door_staff_art.py")
                self.assertEqual(path.read_bytes(), draw().png(), f"{path} differs: run tools/door_staff_art.py")

    def test_palette_colours_only(self) -> None:
        allowed = {c for ramp in sr.PALETTE.values() for c in ramp} | {sr.OUTLINE}
        for path, draw in door_staff_art.FILES.items():
            with self.subTest(path=path.name):
                used = {c for row in draw().pixels for c in row if c is not None}
                self.assertLessEqual(used, allowed)


if __name__ == "__main__":
    unittest.main()
