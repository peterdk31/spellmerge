# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/crypt_wall_art.py:  python3 -m unittest discover -s tools"""

import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import crypt_wall_art as cwa  # noqa: E402
import sprite_rules as sr  # noqa: E402


class CryptWallArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(cwa.main(["--check"]), 0, "run tools/crypt_wall_art.py and commit its files")

    def test_every_file_is_listed(self) -> None:
        for folder in (cwa.STANDING, cwa.FLOORS):
            listed = {asset["path"] for asset in json.loads((folder / "assets.json").read_text())["assets"]}
            for path in cwa.looks():
                if path.parent == folder:
                    self.assertIn(str(path.relative_to(cwa.ROOT)), listed)

    def test_a_piece_of_the_bank_is_one_module_wide_and_its_flames_fit_it(self) -> None:
        for name in cwa.BANKS:
            bank = cwa.bank(name)
            self.assertEqual(bank.w, cwa.BANK_WIDE * sr.DETAIL, name)
            if cwa.BANKS[name].burning == 0.0:
                continue
            flames, (top, end) = cwa.bank_flames(name), cwa.flames_span(name)
            self.assertEqual((flames.w, flames.h), (bank.w * cwa.FLAME_FRAMES, (end - top) * sr.DETAIL), f"{name}: a frame of its flames is its width")
            self.assertTrue(0 <= top < end <= cwa.BANKS[name].high, f"{name}: its flames are over it")
            # The game's scene lays them there (content/rooms/crypt/decals).
            scene = (cwa.ROOT / f"content/rooms/crypt/decals/{name}.tscn").read_text()
            self.assertIn(f"position = Vector2(0, {(top + end) / 2 - cwa.BANKS[name].high:g})", scene, f"{name}: laid where they are drawn")


if __name__ == "__main__":
    unittest.main()
