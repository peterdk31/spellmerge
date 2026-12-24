# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Crutch and the Cane's art (tools/crutch_art.py, docs/milestones/boss-duo.md): the files are what the
rules draw, in palette colours only, and each part stands in its scene where it was drawn."""

from __future__ import annotations

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import crutch_art  # noqa: E402
import enemy_parts  # noqa: E402
import pixel_grid  # noqa: E402


class CrutchArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(crutch_art.main(["--check"]), 0, "run tools/crutch_art.py and commit its files")

    def test_palette_colours_only(self) -> None:
        allowed = set(pixel_grid.palette())
        for path, draw in crutch_art.files().items():
            with self.subTest(path=path.name):
                self.assertLessEqual({c for row in draw().pixels for c in row if c is not None}, allowed)

    def test_each_part_is_where_it_was_drawn(self) -> None:
        for scene, parts in ((crutch_art.FOLDER / "crutch.tscn", crutch_art.CRUTCH), (crutch_art.FOLDER / "cane/cane.tscn", crutch_art.CANE)):
            nodes = re.split(r"\n(?=\[node )", scene.read_text())
            for name in parts:
                with self.subTest(scene=scene.name, part=name):
                    node = next(n for n in nodes if f'ExtResource("art_{name}")' in n and n.startswith("[node"))
                    one = enemy_parts.cut(name, parts)
                    for key in ("position", "offset"):
                        at = re.search(rf"^{key} = Vector2\((.+), (.+)\)$", node, re.M)
                        assert at is not None
                        self.assertEqual((float(at[1]), float(at[2])), getattr(one, key), key)

    def test_a_part_with_its_eyes_shut_is_as_big_as_the_part(self) -> None:
        for name, asleep in (("pad@2x.png", "pad_asleep@2x.png"), ("cane/crook@2x.png", "cane/crook_asleep@2x.png")):
            drawn = [crutch_art.files()[crutch_art.FOLDER / path]() for path in (name, asleep)]
            self.assertEqual((drawn[0].width, drawn[0].height), (drawn[1].width, drawn[1].height), name)


if __name__ == "__main__":
    unittest.main()
