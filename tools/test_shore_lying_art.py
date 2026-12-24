# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/shore_lying_art.py:  python3 -m unittest discover -s tools"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shore_lying_art as sla  # noqa: E402


class ShoreLyingArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(sla.main(["--check"]), 0, "run tools/shore_lying_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        listed = {asset["path"] for asset in json.loads((sla.HERE / "assets.json").read_text())["assets"]}
        self.assertEqual(listed, {str(path.relative_to(sla.gs.ROOT)) for path in sla.looks()})

    def test_a_palms_shade_starts_at_its_pictures_middle(self) -> None:
        sheet = sla.palm_shade()
        shaded = [i for i, pixel in enumerate(sheet.pixels) if pixel != sla.CLEAR]
        self.assertTrue(any(abs(i % sheet.w - sheet.w // 2) <= 4 and abs(i // sheet.w - sheet.h // 2) <= 4 for i in shaded))
        for i in shaded:
            self.assertTrue(i % sheet.w > sheet.w // 2 - 8 and i // sheet.w > sheet.h // 2 - 8, "to the lower right alone")


if __name__ == "__main__":
    unittest.main()
