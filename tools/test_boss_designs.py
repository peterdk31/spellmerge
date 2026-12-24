# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The boss designs (tools/boss_designs/): every pose draws, whole, in the palette's colours."""
import importlib
import inspect
import sys
import unittest
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import render  # noqa: E402
import sprite_rules as sr  # noqa: E402
import wizard  # noqa: E402

POSES = {
    "bound.braid": ("still", "slam", "open"), "bound.sheaf": ("still", "slam", "open"), "bound.apart": ("still",),
    "rod.lure": ("still", "pull", "open"), "rod.bend": ("still", "pull", "open"), "rod.hook": ("still",),
    "spade.gravedigger": ("still", "throw", "open"), "spade.stoop": ("still", "throw", "open"),
    "rake.scorpion": ("still", "smack", "lying", "open"), "shears.heron": ("still", "snip", "open"), "shears.half": ("left", "right"),
    "snuffer.night": ("still", "slam", "open"), "favourite.mirror": ("still", "cast", "admire", "cards", "cracked"),
    "favourite.king": ("still", "cast", "admire", "undone"), "pair.crutch": ("still",), "pair.cane": ("still",),
    **{f"wizard.{design.replace('.', '_')}": ("still",) for design in wizard.HELD},
}


def look(name: str) -> tuple[str, bool, bool, list[str]]:
    """What one pose's picture holds: anything at all, anything on its edge, colours outside the palette."""
    rows = render.picture(name).pixels
    known = {c for shades in sr.PALETTE.values() for c in shades} | {sr.OUTLINE}
    edge = any(rows[0]) or any(rows[-1]) or any(row[0] or row[-1] for row in rows)
    return name, any(any(row) for row in rows), edge, sorted({c for row in rows for c in row if c} - known)


class BossDesigns(unittest.TestCase):
    def test_every_design_is_listed(self) -> None:
        folder = Path(render.__file__).parent
        found = set()
        for module in (p.stem for p in folder.glob("*.py") if p.stem not in ("render", "shapes")):
            for name, made in inspect.getmembers(importlib.import_module(module), inspect.isfunction):
                if made.__module__ == module and "pose" in inspect.signature(made).parameters:
                    found.add(f"{module}.{name}")
        self.assertEqual(found, set(POSES), "POSES lists every design")

    def test_every_pose_is_whole_and_in_the_palette(self) -> None:
        with ProcessPoolExecutor() as pool:
            for name, drawn, cut, strange in pool.map(look, [f"{design}.{pose}" for design, poses in POSES.items() for pose in poses]):
                with self.subTest(name):
                    self.assertTrue(drawn, "nothing drawn")
                    self.assertFalse(cut, "it runs off its picture: give it a larger SIZE")
                    self.assertEqual(strange, [], "colours outside docs/STYLE.md's palette")


if __name__ == "__main__":
    unittest.main()
