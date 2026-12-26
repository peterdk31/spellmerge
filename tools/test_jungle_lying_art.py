# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/jungle_lying_art.py:  python3 -m unittest discover -s tools"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import jungle_lying_art as jla  # noqa: E402
from shore_paint import CLEAR, ROOT  # noqa: E402


class JungleLyingArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(jla.main(["--check"]), 0, "run tools/jungle_lying_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        for folder in {path.parent for path in jla.looks()}:
            listed = {asset["path"] for asset in json.loads((folder / "assets.json").read_text())["assets"]}
            self.assertLessEqual({str(path.relative_to(ROOT)) for path in jla.looks() if path.parent == folder}, listed)

    def test_the_sun_is_seen_through(self) -> None:
        for path, draw in jla.looks().items():
            if path.name.startswith(("sun_", "shafts")):
                self.assertLess(max(pixel[3] for pixel in draw().pixels), 160, path.name)

    def test_what_stands_on_the_lip_reaches_it(self) -> None:
        for path, draw in jla.looks().items():
            if path.parent == jla.RIM:
                sheet = draw()
                row = sheet.pixels[: sheet.w] if path.name.startswith("vines") else sheet.pixels[-sheet.w :]
                self.assertTrue(any(pixel != CLEAR for pixel in row), path.name)


if __name__ == "__main__":
    unittest.main()
