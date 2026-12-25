# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for what makes a sound stale (tools/acoustic/pieces.py):  python3 -m unittest discover -s tools

On copies of the engine with one thing changed: what is new leaves every sound as it was, and what is
changed reaches all that use it. With numpy, a render is watched: no function runs that was not reached.
"""

import copy
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from acoustic import pieces  # noqa: E402
import acoustic.recipe  # noqa: E402
import acoustic.score  # noqa: E402
import side_by_side  # noqa: E402
from test_acoustic_golden import HAS_NUMPY, SCORE, SOUNDS, one  # noqa: E402

load_tests = side_by_side.load_tests

CHECKED = {**{name: (pieces.SOUND, acoustic.recipe.validate(recipe, {})) for name, recipe in SOUNDS.items()},
           "score": (pieces.MUSIC, acoustic.score.validate(SCORE, {}))}
PATCHED = {"version": 2, "layer": {"source": "bell"}, "notes": "a bell"}


class PiecesTest(unittest.TestCase):
    SLOW = 10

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
        return {name for name, (roots, said) in CHECKED.items() if before.stamp(roots, said) != after.stamp(roots, said)}

    def added(self, code: str) -> pieces.Module:
        """blows.py as read with `code` at its end."""
        path = self.tools / "acoustic" / "blows.py"
        path.write_text((pieces.TOOLS / "acoustic" / "blows.py").read_text(encoding="utf-8") + "\n\n" + code, encoding="utf-8")
        return pieces.Engine(self.tools).module("acoustic.blows")

    def test_what_is_new_makes_nothing_stale(self) -> None:
        self.assertEqual(self.stale(
            ("struck", "def debris(", "def gong(layer, n, pitch, time, r):\n    return dsp.white(n, r)\n\n\ndef debris("),
            ("render", 'SOURCES = {', 'SOURCES = {"gong": struck.gong, '),
            ("render", 'MASTER_CHAIN = {', 'MASTER_CHAIN = {"echo": lambda x, echo, circular: x, '),
            ("players", 'PLAYERS = {', 'PLAYERS = {"lute": _struck, '), ("players", 'STRUCK = {', 'STRUCK = {"lute": harp, '),
            ("instruments", 'DEFAULTS: dict[str, dict] = {', 'DEFAULTS: dict[str, dict] = {\n    "lute": {"ring": 1.0},')), set())

    def test_what_says_nothing_makes_nothing_stale(self) -> None:
        inside = "    blocks = _blocks(x)\n"
        self.assertEqual(self.stale(("meter", inside, f"    # a remark\n{inside}"), ("dsp", "sections, each causal", "sections, every one causal"),
                                    ("blows", "\ndef impact(", "\n\n\ndef impact("),
                                    ("recipe", '"limit": number(3.0, 24.0)', '"limit": number(3.0, 25.0)')), set())

    def test_only_a_docstring_is_cut_from_its_lines(self) -> None:
        for code, other in (('def f(x=2.0): "Doc."\n', 'def f(x=3.0): "Doc."\n'), ('def f():\n    """Doc."""; return 2.0\n', 'def f():\n    """Doc."""; return 3.0\n')):
            self.assertNotEqual(self.added(code).pieces["f"].text, self.added(other).pieces["f"].text)
            self.assertEqual(self.added(code).pieces["f"].text, self.added(code.replace("Doc", "Said")).pieces["f"].text)

    def test_the_meters_that_set_the_level_count(self) -> None:
        self.assertEqual(self.stale(("meter", "-0.691 + 10.0", "-3.691 + 10.0")), {*SOUNDS, "score"})

    def test_a_statement_that_names_nothing_counts(self) -> None:
        self.assertEqual(self.stale(("meter", "_K: list[np.ndarray] = []", "_K: list[np.ndarray] = []\n_K.append(1)")), {*SOUNDS, "score"})

    def test_what_checking_makes_of_a_recipe_counts(self) -> None:
        engine = pieces.engine()
        for name, roots, checked, change in (
                ("bell", pieces.SOUND, CHECKED["bell"][1], lambda c: c["layers"][0].update(pitch=1.5)),
                ("score", pieces.MUSIC, CHECKED["score"][1], lambda c: next(iter(c["instruments"].values())).update(gain=-6.0)),
                ("score's notes", pieces.MUSIC, CHECKED["score"][1], lambda c: next(iter(next(iter(c["sections"].values()))["parts"].values()))[0].pop())):
            changed = copy.deepcopy(checked)
            change(changed)
            with self.subTest(name):
                self.assertNotEqual(engine.stamp(roots, checked), engine.stamp(roots, changed))
        noted = {**CHECKED["bell"][1], "notes": "said otherwise"}
        self.assertEqual(engine.stamp(pieces.SOUND, CHECKED["bell"][1]), engine.stamp(pieces.SOUND, noted))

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
        both = acoustic.recipe.validate(one({"source": "push", "from": 90, "to": 60, "drive": 3, "env": {"decay": 1}}), {})
        self.assertNotEqual(pieces.engine().stamp(pieces.SOUND, both), pieces.Engine(self.tools).stamp(pieces.SOUND, both))

    def test_a_patch_and_a_default_say_words_too(self) -> None:
        checked = acoustic.recipe.validate(one({"patch": "chime", "line": "D4:0.1"}), {"chime": PATCHED})
        found = pieces.engine().reached(pieces.SOUND, pieces.words(checked))
        self.assertIn("acoustic.players.bell", found)
        self.assertIn("acoustic.materials.MATERIALS[metal]", found)  # a bell's own, when nothing says another

    def test_what_cannot_be_followed_is_refused(self) -> None:
        for why, code in (("used whole", "def odd() -> object:\n    return getattr(dsp, 'white')\n"),
                          ("relative import", "from .dsp import white\n"), ("import \\*", "from acoustic.dsp import *\n"),
                          ("import ENGINE", "from acoustic import ENGINE\n"), ("a package", "import acoustic\n"),
                          ("never names it", "from acoustic import weather\n"), ("globals", "def odd() -> object:\n    return globals()\n"),
                          ("decorator of ours", "@impact\ndef odd() -> None:\n    pass\n")):
            with self.subTest(why), self.assertRaisesRegex(ValueError, why):
                self.added(code)

    def test_a_table_is_written_once(self) -> None:
        path = self.tools / "acoustic" / "render.py"
        path.write_text(path.read_text(encoding="utf-8") + "\nLAYER_CHAIN = {**LAYER_CHAIN}\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "written once"):
            pieces.Engine(self.tools).module("acoustic.render")

    def test_a_row_may_say_a_row_of_a_table_gone_through_before(self) -> None:
        # Each row says the next one's key, back and forth between the tables, whichever is first.
        for file, tables in (("rooms", "ROOMS = {'a1': 'a2', 'a3': 'a4', 'a5': 'a6'}\n"), ("materials", "MATERIALS = {'a2': 'a3', 'a4': 'a5', 'a6': 1}\n")):
            (self.tools / "acoustic" / f"{file}.py").write_text(tables, encoding="utf-8")
        found = pieces.Engine(self.tools).reached([("acoustic.rooms", "ROOMS"), ("acoustic.materials", "MATERIALS")], ["a1"])
        self.assertEqual({label for label in found if "[" in label}, {f"acoustic.{t}[a{i}]" for t, own in (("rooms.ROOMS", (1, 3, 5)), ("materials.MATERIALS", (2, 4, 6))) for i in own})

    def test_no_kind_is_named_as_a_recipes_key(self) -> None:
        # A row is played by whoever says its key: one named `gain` would make every sound stale.
        recipe, score = acoustic.recipe, acoustic.score
        keys = {*recipe.SOUND, *recipe.EACH, *recipe.LAYER, *recipe.ROOM, *recipe.MASTER, *recipe.FILTERS, *recipe.KINDS,
                *score.SCORE, *score.SECTION, *score.LAYER, *score.PLACED, *(key for own, _ in recipe.SOURCES.values() for key in own)}
        keys.remove("drum")  # a skin has one too: a change to the drum reaches a few skins it need not
        for module, table in pieces.TABLES - {("acoustic.render", "LAYER_CHAIN"), ("acoustic.render", "MASTER_CHAIN")}:
            with self.subTest(table):
                self.assertEqual(keys & pieces.engine().module(module).rows[table].keys(), set())

    @unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
    def test_nothing_runs_that_was_not_reached(self) -> None:
        from acoustic import choir, dsp, meter, players, render
        engine = pieces.engine()
        files = {str(pieces.TOOLS / (name.replace(".", "/") + ".py")): name
                 for name in ("sound_schema", "sound_meter", *(f"acoustic.{p.stem}" for p in (pieces.TOOLS / "acoustic").glob("*.py"))) if "__" not in name}
        for name, (roots, checked) in CHECKED.items():
            for held in (dsp, players, render, choir):  # what a cache answers would not be seen to run
                for value in vars(held).values():
                    if hasattr(value, "cache_clear"):
                        value.cache_clear()
            ran: set[tuple[str, int]] = set()

            def watch(frame: object, event: str, _: object) -> None:
                if event == "call" and frame.f_code.co_filename in files:
                    ran.add((files[frame.f_code.co_filename], frame.f_code.co_firstlineno))
            sys.setprofile(watch)
            try:
                x = sum(render.music(checked, workers=1).values()) if name == "score" else render.sound(checked, 1)
                meter.momentary_max(x), meter.integrated(x)
            finally:
                sys.setprofile(None)
            reached = engine.reached(roots, pieces.words(checked))
            spans = {(module, top): spans for module in {m for m, _ in ran} for top, spans in engine.module(module).spans.items()}
            for module, line in ran:
                owner = [top for (m, top), parts in spans.items() if m == module and any(a <= line <= b for a, b in parts)]
                with self.subTest(name, ran=f"{module}, line {line}"):
                    self.assertTrue(any(f"{module}.{top}" in reached for top in owner), owner)
            self.assertGreater(len(ran), 5)


if __name__ == "__main__":
    unittest.main()
