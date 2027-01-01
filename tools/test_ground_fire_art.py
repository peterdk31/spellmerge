# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/ground_fire_art.py:  python3 -m unittest discover -s tools"""

import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ground_fire_art as gfa  # noqa: E402


class GroundFireArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(gfa.main(["--check"]), 0, "run tools/ground_fire_art.py and commit its files")

    def test_the_shader_reads_it_as_it_is_drawn(self) -> None:
        code = (gfa.ROOT / "gameplay/feel/ground_flame.gdshaderinc").read_text()
        for name, value in (("FLAME_TALL", gfa.TALL), ("HEARTH_TILE", gfa.SIZE)):
            found = re.search(rf"const float {name} = ([0-9.]+);", code)
            self.assertTrue(found and float(found.group(1)) == value, name)

    def test_a_wandered_tile_still_goes_on_round_its_sides(self) -> None:
        flat = [[0.5] * gfa.SIZE for _ in range(gfa.SIZE)]
        self.assertEqual(gfa.wandered(flat, flat, flat), flat)
        tile = gfa.wandered(gfa.noise(38, 37, 4), gfa.noise(34, 33, 5), gfa.noise(33, 34, 6))
        across = max(abs(row[0] - row[-1]) for row in tile)
        inside = max(abs(row[x] - row[x - 1]) for row in tile for x in range(1, gfa.SIZE))
        self.assertLessEqual(across, inside, "no seam where the tile repeats")


if __name__ == "__main__":
    unittest.main()
