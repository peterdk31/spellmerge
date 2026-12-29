# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/thrown_shades_art.py:  python3 -m unittest discover -s tools"""

import json
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import thrown_shades_art as tsa  # noqa: E402
from shore_paint import ROOT  # noqa: E402

NUMBERS = re.compile(r"(?:metadata/)?casts = ([\d.]+)\n(?:casts_shape = true\n)?(?:metadata/)?casts_art = ExtResource\(\"([^\"]+)\"\)\n(?:casts_others = [^\n]+\n)?(?:metadata/)?casts_below = ([\d.]+)")


class ThrownShadesArtTest(unittest.TestCase):
    def test_the_files_are_what_the_rules_draw(self) -> None:
        self.assertEqual(tsa.main(["--check"]), 0, "run tools/thrown_shades_art.py and commit its files")

    def test_a_thing_is_asked_for_by_its_name(self) -> None:
        self.assertEqual({tsa.thing_of(path) for path in tsa.looks()}, set(tsa.THINGS))
        with self.assertRaises(SystemExit):
            tsa.main(["--check", "nosuch"])

    def test_the_lights_fall_as_the_shapes_were_worked_out_for(self) -> None:
        for name in tsa.LIGHTS:
            self.assertEqual(tsa.light_of(name), (tsa.WAY, tsa.LONG), name)
            self.assertIn("\nstays = true\n", (ROOT / name).read_text(), f"{name}: turned over with its room it would fall another way than its shapes")

    def test_every_file_is_listed(self) -> None:
        for path in tsa.looks():
            listed = {asset["path"] for asset in json.loads((path.parent / "assets.json").read_text())["assets"]}
            self.assertIn(str(path.relative_to(ROOT)), listed)

    def test_a_thing_stands_as_high_as_its_thrown_shape(self) -> None:
        hub = (ROOT / "content/rooms/hub/hub.tscn").read_text()
        for thing, of in tsa.THINGS.items():
            high, below, _ = tsa.box(thing)
            text = hub if of.scenery else (tsa.PROPS / thing / f"{thing}.tres").read_text()
            found = [(float(a), float(b)) for a, art, b in NUMBERS.findall(text) if art.startswith(f"{thing}_thrown" if of.scenery else "thrown")]
            self.assertIn((high, below), found, thing)
            for casts, under in found:
                self.assertAlmostEqual(under / casts, below / high, delta=0.02, msg=f"{thing}: a lower look is the same shape, drawn in")


if __name__ == "__main__":
    unittest.main()
