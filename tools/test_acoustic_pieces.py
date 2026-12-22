# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for what makes a sound stale (tools/acoustic/pieces.py):  python3 -m unittest discover -s tools

On copies of the engine with one thing changed: what is new leaves every sound as it was, and what is
changed reaches all that use it. With numpy, a render is watched: no function runs that was not reached.
"""

import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from acoustic import pieces  # noqa: E402
import acoustic.recipe  # noqa: E402
import acoustic.score  # noqa: E402
from test_acoustic_golden import HAS_NUMPY, SCORE, SOUNDS, one  # noqa: E402

PATCHED = {"version": 2, "layer": {"source": "bell"}, "notes": "a bell"}


class PiecesTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tools = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tools, True)
        shutil.copytree(pieces.TOOLS / "acoustic", self.tools / "acoustic", ignore=shutil.ignore_patterns("__pycache__"))
        for name in ("sound_schema", "sound_meter"):
            shutil.copy(pieces.TOOLS / f"{name}.py", self.tools)

    def stale(self, *changes: tuple[str, str, str]) -> set[str]:
        """The references whose stamp moves when `(file, old, new)` are changed in a copy of the engine."""
        for file, old, new in changes:
            path = self.tools / "acoustic" / f"{file}.py"
            text = path.read_text(encoding="utf-8")
            self.assertEqual(text.count(old), 1, f"{file}: {old}")
            path.write_text(text.replace(old, new), encoding="utf-8")
        before, after = pieces.engine(), pieces.Engine(self.tools)
        everything = {**{name: (pieces.SOUND, recipe) for name, recipe in SOUNDS.items()}, "score": (pieces.MUSIC, SCORE)}
        return {name for name, (roots, said) in everything.items() if before.stamp(roots, said) != after.stamp(roots, said)}

    def test_what_is_new_makes_nothing_stale(self) -> None:
        self.assertEqual(self.stale(
            ("struck", "def debris(", "def gong(layer, n, pitch, time, r):\n    return dsp.white(n, r)\n\n\ndef debris("),
            ("render", 'SOURCES = {', 'SOURCES = {"gong": struck.gong, '),
            ("render", 'MASTER_CHAIN = {', 'MASTER_CHAIN = {"echo": lambda x, echo, circular: x, '),
            ("players", 'PLAYERS = {', 'PLAYERS = {"lute": _struck, '), ("players", 'STRUCK = {', 'STRUCK = {"lute": harp, '),
            ("instruments", 'DEFAULTS: dict[str, dict] = {', 'DEFAULTS: dict[str, dict] = {\n    "lute": {"ring": 1.0},')), set())

    def test_what_says_nothing_makes_nothing_stale(self) -> None:
        self.assertEqual(self.stale(("dsp", "def equalise(", "# a remark\ndef equalise("), ("blows", "\ndef impact(", "\n\n\ndef impact("),
                                    ("recipe", '"limit": number(3.0, 24.0)', '"limit": number(3.0, 25.0)')), set())

    def test_a_change_reaches_what_uses_it_and_no_more(self) -> None:
        self.assertEqual(self.stale(("choir", "BREATH = -35.0", "BREATH = -36.0")), {"choir"})

    def test_a_change_to_a_materials_row_reaches_what_is_made_of_it(self) -> None:
        text = (self.tools / "acoustic" / "materials.py").read_text(encoding="utf-8")
        row = next(line for line in text.split("\n") if line.strip().startswith('"iron":'))
        stale = self.stale(("materials", row, row.replace("Material(", "Material(0.5 * ", 1)))
        self.assertIn("body", stale)
        self.assertNotIn("water", stale)

    def test_a_change_to_a_shared_part_reaches_everything(self) -> None:
        self.assertEqual(self.stale(("render", "SOFT = 0.0001", "SOFT = 0.0002")), set(SOUNDS))
        self.assertEqual(self.stale(("dsp", "RATE = 44100", "RATE = 44101")), {*SOUNDS, "score"})

    def test_a_tables_order_counts(self) -> None:
        path = self.tools / "acoustic" / "render.py"
        text = path.read_text(encoding="utf-8")
        path.write_text(text.replace('LAYER_CHAIN = {"env"', 'LAYER_CHAIN = {"drive": None, "env"').replace(
            '\n               "drive": lambda x, drive, time: dsp.saturate(x, drive)}', "}"), encoding="utf-8")
        both = one({"source": "push", "from": 90, "to": 60, "drive": 3, "env": {"decay": 1}})
        self.assertNotEqual(pieces.engine().stamp(pieces.SOUND, both), pieces.Engine(self.tools).stamp(pieces.SOUND, both))

    def test_a_patch_and_a_default_say_words_too(self) -> None:
        found = pieces.engine().reached(pieces.SOUND, pieces.words([one({"patch": "chime", "line": "D4:0.1"}), {"chime": PATCHED}]))
        self.assertIn("acoustic.players.bell", found)
        self.assertIn("acoustic.materials.MATERIALS[metal]", found)  # a bell's own, when nothing says another

    def test_a_module_used_whole_is_refused(self) -> None:
        path = self.tools / "acoustic" / "blows.py"
        path.write_text(path.read_text(encoding="utf-8") + "\n\ndef odd() -> object:\n    return getattr(dsp, 'white')\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "used whole"):
            pieces.Engine(self.tools).module("acoustic.blows")

    @unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
    def test_nothing_runs_that_was_not_reached(self) -> None:
        from acoustic import choir, dsp, players, render
        engine = pieces.engine()
        whole = {name: (pieces.SOUND, recipe) for name, recipe in SOUNDS.items()}
        whole["score"] = (pieces.MUSIC, SCORE)
        files = {str(pieces.TOOLS / (name.replace(".", "/") + ".py")): name
                 for name in ("sound_schema", "sound_meter", *(f"acoustic.{p.stem}" for p in (pieces.TOOLS / "acoustic").glob("*.py"))) if "__" not in name}
        for name, (roots, said) in whole.items():
            for held in (dsp, players, render, choir):  # what a cache answers would not be seen to run
                for value in vars(held).values():
                    if hasattr(value, "cache_clear"):
                        value.cache_clear()
            checked = acoustic.score.validate(said, {}) if name == "score" else acoustic.recipe.validate(said, {})
            ran: set[tuple[str, int]] = set()

            def watch(frame: object, event: str, _: object) -> None:
                if event == "call" and frame.f_code.co_filename in files:
                    ran.add((files[frame.f_code.co_filename], frame.f_code.co_firstlineno))
            sys.setprofile(watch)
            try:
                render.music(checked, workers=1) if name == "score" else render.sound(checked, 1)
            finally:
                sys.setprofile(None)
            reached = engine.reached(roots, pieces.words(said))
            spans = {(module, top): spans for module in {m for m, _ in ran} for top, spans in engine.module(module).spans.items()}
            for module, line in ran:
                owner = [top for (m, top), parts in spans.items() if m == module and any(a <= line <= b for a, b in parts)]
                with self.subTest(name, ran=f"{module}, line {line}"):
                    self.assertTrue(any(f"{module}.{top}" in reached for top in owner), owner)
            self.assertGreater(len(ran), 5)


if __name__ == "__main__":
    unittest.main()
