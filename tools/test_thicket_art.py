# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/thicket_art.py:  python3 -m unittest discover -s tools"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import thicket_art as ta  # noqa: E402
from shore_paint import CLEAR, ROOT, Sheet  # noqa: E402


class ThicketArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(ta.main(["--check"]), 0, "run tools/thicket_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        for folder in {path.parent for path in ta.looks()}:
            listed = {asset["path"] for asset in json.loads((folder / "assets.json").read_text())["assets"]}
            self.assertLessEqual({str(path.relative_to(ROOT)) for path in ta.looks() if path.parent == folder}, listed)

    def _tall(self, sheet: Sheet) -> int:
        """How high its drawing reaches over its foot, in world units."""
        rows = [i // sheet.w for i, pixel in enumerate(sheet.pixels) if pixel != CLEAR]
        return (sheet.h - min(rows) + 1) // 2

    def test_nobody_is_lost_behind_it(self) -> None:
        for path, draw in ta.looks().items():
            self.assertLessEqual(self._tall(draw()), ta.TALL, path.name)

    def test_what_is_walked_over_lies_low(self) -> None:
        low = {path: draw for path, draw in ta.looks().items() if path.name.startswith(("cut", "shoots", "burnt"))}
        self.assertEqual(len(low), 9)
        for path, draw in low.items():
            self.assertLessEqual(self._tall(draw()), ta.LOW + 3, path.name)

    def test_the_fire_and_the_bush_are_strips_of_one_frame(self) -> None:
        for path, draw in ta.looks().items():
            sheet = draw()
            self.assertEqual((sheet.w % (ta.FRAME[0] * 2), sheet.h), (0, ta.FRAME[1] * 2), path.name)


if __name__ == "__main__":
    unittest.main()
