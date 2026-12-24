# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""tools/chest_art.py: the sheet in the repository is what the tool draws, and holds to docs/STYLE.md."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import chest_art as ca  # noqa: E402
import pixel_grid  # noqa: E402


class ChestArt(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.sheet = ca.sheet()

    def test_the_file_is_what_the_tool_draws(self) -> None:
        self.assertEqual(ca.SHEET.read_bytes(), self.sheet.png(), "run tools/chest_art.py")

    def test_palette_colours_only(self) -> None:
        drawn = len(ca.KINDS) + 1
        used = {c for row in self.sheet.pixels[: drawn * ca.CELL_Y] for c in row if c is not None}
        self.assertEqual(used - pixel_grid.palette(), set())

    def test_players_differ_only_in_their_ramp(self) -> None:
        cell = ca._cell(("wood", 0))
        for seat in range(1, 4):
            other = ca.recoloured(cell, seat)
            for a, b in zip(sum(cell.pixels, []), sum(other.pixels, [])):
                if a != b:
                    self.assertEqual(ca.PLAYER_RAMPS[0].index(a), ca.PLAYER_RAMPS[seat].index(b))

    def test_every_kind_has_its_own_silhouette(self) -> None:
        shapes = {name: tuple(c is not None for row in ca._cell((name, 0)).pixels for c in row) for name in ca.KINDS}
        names = list(shapes)
        for at, name in enumerate(names):
            for other in names[:at]:
                apart = sum(a != b for a, b in zip(shapes[name], shapes[other]))
                self.assertGreater(apart, 40, f"{name} and {other} look alike in black")

    def test_a_tiers_fittings_keep_off_the_players_colours(self) -> None:
        # Whose chest it is wins over its tier: very rare's purple is player 4's (2026-12-23).
        players = {shade for ramp in ca.PLAYER_RAMPS for shade in ramp}
        for tier in range(len(ca.TIERS)):
            drawn = {c for row in ca.sr.draw(ca.fittings(tier), ca.WIDE, ca.TALL).pixels for c in row if c is not None}
            self.assertFalse(drawn & players, f"tier {tier}")
            self.assertIn(ca.TIERS[tier], ("Bone", "Spark"), "silver or gold")

    def test_the_lid_only_ever_opens_further(self) -> None:
        edges = [ca.down(*ca.turned(ca.DEPTH, 0.0, ca.math.radians(angle))) for angle in ca.ANGLES[: 7]]
        self.assertEqual(edges, sorted(edges, reverse=True))


if __name__ == "__main__":
    unittest.main()
