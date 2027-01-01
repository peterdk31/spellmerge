# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/boss_staff_art.py:  python3 -m unittest discover -s tools -p 'test_*.py'"""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import boss_staff_art as art  # noqa: E402


class BossStaffArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(art.main(["--check"]), 0, "run tools/boss_staff_art.py and commit its PNGs")


if __name__ == "__main__":
    unittest.main()
