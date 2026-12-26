# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/shore_wreck_art.py:  python3 -m unittest discover -s tools"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shore_wreck_art as swa  # noqa: E402
from shore_paint import ROOT  # noqa: E402


class ShoreWreckArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(swa.main(["--check"]), 0, "run tools/shore_wreck_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        for folder in {path.parent for path in swa.looks()}:
            listed = {asset["path"] for asset in json.loads((folder / "assets.json").read_text())["assets"]}
            self.assertLessEqual({str(path.relative_to(ROOT)) for path in swa.looks() if path.parent == folder}, listed)

    def test_the_folder_lists_nothing_that_is_gone(self) -> None:
        listed = {ROOT / asset["path"] for asset in json.loads((swa.HERE / "assets.json").read_text())["assets"]}
        self.assertEqual([str(path) for path in listed if not path.exists()], [])


if __name__ == "__main__":
    unittest.main()
