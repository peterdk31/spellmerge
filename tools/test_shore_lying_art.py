# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/shore_lying_art.py:  python3 -m unittest discover -s tools"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shore_lying_art as sla  # noqa: E402
from shore_paint import CLEAR, ROOT  # noqa: E402


class ShoreLyingArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(sla.main(["--check"]), 0, "run tools/shore_lying_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        for folder in {path.parent for path in sla.looks()}:
            listed = {asset["path"] for asset in json.loads((folder / "assets.json").read_text())["assets"]}
            self.assertLessEqual({str(path.relative_to(ROOT)) for path in sla.looks() if path.parent == folder}, listed)

    def test_the_folder_lists_nothing_that_is_gone(self) -> None:
        listed = {ROOT / asset["path"] for asset in json.loads((sla.HERE / "assets.json").read_text())["assets"]}
        self.assertEqual([str(path) for path in listed if not path.exists()], [])

    def test_a_great_staff_is_half_gone_in_the_sand(self) -> None:
        for path in ("stranded@2x.png", "stranded_b@2x.png"):
            sheet = sla.looks()[sla.HERE / path]()
            solid = [pixel for pixel in sheet.pixels if pixel[3] == 255]
            self.assertGreater(len(solid), 1500, path)
            self.assertGreater(min(sum(pixel[:3]) for pixel in solid), 120, f"{path}: no dark outline, as what stands has")


if __name__ == "__main__":
    unittest.main()
