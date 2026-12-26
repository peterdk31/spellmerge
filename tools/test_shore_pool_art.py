#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/shore_pool_art.py:  python3 -m unittest discover -s tools"""

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shore_pool_art as pool  # noqa: E402


class ShorePoolArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(pool.main(["--check"]), 0, "run tools/shore_pool_art.py and commit its files")

    def test_the_game_reads_the_bed_by_the_same_numbers(self) -> None:
        basin = (pool.ROOT / "core/base/room_basin.gd").read_text(encoding="utf-8")
        reach = re.search(r"const REACH: float = ([\d.]+)", basin)
        deep = re.search(r"var deep: float = ([\d.]+)", basin)
        self.assertEqual(float(reach.group(1)), pool.POOL_REACH)  # type: ignore[union-attr]
        self.assertNotIn("deep =", (pool.HERE.parent / "shore_basin.tres").read_text(encoding="utf-8"), "it leaves `deep` as it is")
        self.assertEqual(float(deep.group(1)), pool.DEEPEST)  # type: ignore[union-attr]
        shader = (pool.ROOT / "gameplay/feel/fountain_pool.gdshader").read_text(encoding="utf-8")
        self.assertIn(f"const float REACH = {pool.POOL_REACH};", shader)


if __name__ == "__main__":
    unittest.main()
