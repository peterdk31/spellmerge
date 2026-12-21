# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for the physical sound engine (tools/acoustic/) and its place in tools/sound.py:
python3 -m unittest discover -s tools

What a recipe or score may say is checked with the standard library alone, and so are most of these
tests. Those that render are skipped where numpy is not installed (CI); test_acoustic_golden.py holds
the engine's sound to what it was.
"""

import copy
import importlib.util
import json
import math
import pickle
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sound  # noqa: E402
import sound_engines  # noqa: E402
import sound_meter  # noqa: E402
from acoustic import lines, recipe, score  # noqa: E402
from sound_schema import SoundError  # noqa: E402
from test_acoustic_golden import HAS_NUMPY, SCORE, SOUNDS, one  # noqa: E402

if HAS_NUMPY:
    import numpy as np
    from acoustic import meter, render

THUMP = {"source": "thump", "from": 160, "to": 60}


def fake_encode(samples: object) -> bytes:
    return sound.wav_bytes(samples)


class RecipeTest(unittest.TestCase):
    def refused(self, data: dict, where: str, patches: dict | None = None) -> str:
        with self.assertRaises(SoundError) as caught:
            recipe.validate(data, patches or {})
        self.assertIn(where, str(caught.exception))
        return str(caught.exception)

    def test_every_reference_is_a_recipe(self) -> None:
        for name, data in SOUNDS.items():
            with self.subTest(name):
                recipe.validate(data, {})

    def test_a_wrong_layer_is_named_by_its_place(self) -> None:
        self.refused(one({**THUMP, "wobble": 1}), "layers[0].wobble")
        self.refused(one({"source": "thump", "from": 160}), "layers[0].to")
        self.refused(one({"source": "sine", "pitch": 440}), "layers[0].source")
        self.refused(one({"source": "body", "material": "cheese", "pitch": 100}), "layers[0].material")
        self.refused(one({**THUMP, "start": 0.4}), "layers[0].start")
        self.refused(one({"source": "piano"}), "layers[0].line")
        self.refused(one({"source": "piano", "line": "r:1"}), "layers[0].line")
        self.refused(one({"source": "bowed", "line": "D2:1"}), "layers[0].")  # no `soft` and `loud`

    def test_a_held_sound_has_one_variant_and_a_ui_sound_is_short(self) -> None:
        self.refused(one(THUMP, kind="held", vary={"pitch": 0.1}), "variants")
        self.refused(one(THUMP, kind="ui"), "seconds")

    def test_a_patch_is_merged_under_the_layers_own_keys(self) -> None:
        patches = {"blow": {"version": 2, "layer": {**THUMP, "ring": 0.5}, "notes": "a blow"},
                   "old": {"version": 1, "layer": {"source": "sine", "pitch": 100}, "notes": "the first engine's"}}
        found = recipe.validate(one({"patch": "blow", "ring": 0.2}), patches)["layers"][0]
        self.assertEqual((found["from"], found["ring"]), (160, 0.2))
        self.refused(one({"patch": "none"}), "layers[0].patch", patches)
        self.assertIn("old engine's patch", self.refused(one({"patch": "old"}), "layers[0].patch", patches))

    def test_each_changes_its_own_variant_only(self) -> None:
        data = one({**THUMP, "name": "blow"}, variants=2, master={"drive": 2},
                   each=[{"notes": "as it is"}, {"notes": "lower", "layers": {"blow": {"to": 40}}, "master": {"limit": 9}}])
        whole = recipe.validate(data, {})
        first, second = recipe.variant(whole, 1), recipe.variant(whole, 2)
        self.assertEqual((first["layers"][0]["to"], second["layers"][0]["to"]), (60, 40))
        self.assertEqual((first["master"], second["master"]), ({"drive": 2}, {"drive": 2, "limit": 9}))
        data["each"][1]["layers"] = {"nobody": {}}
        self.refused(data, "each[1].layers.nobody")


class ErrorTest(unittest.TestCase):
    def test_an_error_comes_back_whole_from_another_process(self) -> None:
        error = pickle.loads(pickle.dumps(SoundError("layers[0]", "is wrong")))
        self.assertEqual((error.where, error.message, str(error)), ("layers[0]", "is wrong", "layers[0]: is wrong"))


class LinesTest(unittest.TestCase):
    def test_notes_lengths_touches_and_repeats(self) -> None:
        notes, beats = lines.parse("D3:2 F3 r:1 | [A3:0.5s]x2 x:1a", 5, "")
        self.assertEqual(beats, 7)
        self.assertEqual([(n.beat, n.beats, n.touch) for n in notes],
                         [(0, 2, "legato"), (2, 2, "legato"), (5, 0.5, "staccato"), (5.5, 0.5, "staccato"), (6, 1, "accent")])
        self.assertEqual(notes[-1].pitches, ())
        self.assertAlmostEqual(lines.hz("A4"), 440.0)
        self.assertAlmostEqual(lines.hz("Bb3"), lines.hz("A#3"))

    def test_loudness_steps_or_moves(self) -> None:
        notes, _ = lines.parse("p D3:2 < D3:2 D3:2 f D3:2", 8, "")
        self.assertEqual([round(n.level, 3) for n in notes], [0.35, 0.35, 0.575, 0.8])
        self.assertAlmostEqual(notes[1].level_end, 0.575, places=3)

    def test_a_chord_is_a_line_for_each_player(self) -> None:
        low, high = lines.voices(lines.parse("A3+D3:1 F3:1", 2, "")[0])
        self.assertEqual([n.pitches[0] for n in low], [lines.hz("D3"), lines.hz("F3")])
        self.assertEqual([n.beat for n in high], [0])

    def test_what_is_not_music_is_named(self) -> None:
        for line, word in (("H3:1", "'H3:1'"), ("D3:0", "lasts no time"), ("D3:3 | D3:1", "a bar line at beat 3"),
                           ("D3:1 <", "no loudness after it"), ("[D3:1", "'[D3:1'"), ("D3:1/0", "lasts no time")):
            with self.subTest(line), self.assertRaises(SoundError) as caught:
                lines.parse(line, 4, "here")
            self.assertIn(word, str(caught.exception))

    def test_the_clock_goes_forward_through_tempos_and_breath(self) -> None:
        self.assertAlmostEqual(lines.Clock([(8, 60)], 0.0, 4).seconds, 8.0)
        clock = lines.Clock([(8, 60), (8, 120)], 0.1, 4)
        times = [clock.at(b / 4) for b in range(65)]
        self.assertTrue(all(a < b for a, b in zip(times, times[1:])))
        self.assertAlmostEqual(times[-1], clock.seconds)


class ScoreTest(unittest.TestCase):
    def refused(self, where: str, **changes: object) -> None:
        with self.assertRaises(SoundError) as caught:
            score.validate({**copy.deepcopy(SCORE), **changes}, {})
        self.assertIn(where, str(caught.exception))

    def test_what_a_score_may_not_say(self) -> None:
        self.refused("form[0]", form=["b"])
        self.refused("sections.a.parts.low: lasts 3 beats; the section is 4", sections={"a": {"bars": 2, "parts": {"low": "D2:3"}}})
        self.refused("no instrument 'flute'", sections={"a": {"bars": 2, "parts": {"flute": "D4:4"}}})
        self.refused("keys plays no note", sections={"a": {"bars": 2, "parts": {"low": "D2:4"}}})
        self.refused("another layer's id", layers=SCORE["layers"] * 2)
        self.refused("more than 240", form=["a"] * 200)
        self.refused("breath", breath=2)

    def test_a_layer_count_is_the_games(self) -> None:
        text = (sound.ROOT / "core/base/music_track.gd").read_text(encoding="utf-8")
        self.assertEqual(int(re.search(r"const LAYERS_MOST: int = (\d+)", text).group(1)), score.LAYERS_MOST)

    def test_a_part_goes_on_from_section_to_section(self) -> None:
        whole = score.validate({**SCORE, "form": ["a", "a"]}, {})
        (voice,) = score.played(whole, "low")
        self.assertEqual(len(voice), 2)
        self.assertAlmostEqual(voice[1].start, score.clock(whole).seconds / 2, places=2)
        self.assertEqual(score.loop_samples(whole), round(score.clock(whole).seconds * score.RATE))


class EnginesTest(unittest.TestCase):
    """The two engines beside each other in tools/sound.py."""

    def test_the_version_picks_the_engine_and_its_hash(self) -> None:
        self.assertIs(sound_engines.of({"version": 2}), sound_engines.SECOND)
        for other in ({"version": 1}, {"version": 3}, {}, [], None):
            self.assertIs(sound_engines.of(other), sound_engines.FIRST)
        self.assertNotEqual(sound_engines.FIRST.sound_stamp(), sound_engines.SECOND.sound_stamp())

    def test_checking_needs_no_numpy(self) -> None:
        # The check CI runs, in a Python that cannot import numpy.
        code = "import sys; sys.modules['numpy'] = None; sys.path.insert(0, 'tools'); import sound; print(len(sound.check()))"
        ran = subprocess.run([sys.executable, "-c", code], cwd=sound.ROOT, capture_output=True, text=True)
        self.assertEqual((ran.returncode, ran.stdout.strip()), (0, "0"), ran.stderr)

    def test_the_style_guides_second_table_has_every_family_no_higher_than_the_first(self) -> None:
        first, second = sound.families(), sound.families(version=2)
        self.assertEqual(set(first), set(second))
        for name, family in second.items():
            self.assertIsNotNone(family.top)
            self.assertLess(family.top, first[name].top if first[name].top is not None else 0.0, name)

    def test_a_second_table_that_misses_a_family_is_refused(self) -> None:
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "docs").mkdir()
            text = (sound.ROOT / sound.STYLE).read_text(encoding="utf-8")
            (root / sound.STYLE).write_text(text.replace("| `held` | -14 LU |\n", ""), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Top, version 2"):
                sound.families(root, 2)
            sound.families(root, 1)


@unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
class RenderTest(unittest.TestCase):
    def sound(self, name: str, variant: int = 1) -> "np.ndarray":
        return render.sound(recipe.validate(SOUNDS[name], {}), variant)

    def test_one_recipe_is_one_sound_and_its_variants_are_others(self) -> None:
        a, b = self.sound("mixed"), self.sound("mixed")
        self.assertTrue(np.array_equal(a, b))
        other = self.sound("mixed", 2)
        self.assertFalse(len(a) == len(other) and np.allclose(a, other))
        self.assertAlmostEqual(meter.momentary_max(a), meter.momentary_max(other), delta=0.1)

    def test_a_one_shot_starts_and_ends_at_silence(self) -> None:
        for name, data in SOUNDS.items():
            if data["kind"] == "sfx":
                x = self.sound(name)
                self.assertTrue(np.all(np.isfinite(x)), name)
                self.assertLess(max(abs(x[0]), abs(x[-1])), sound.EDGE, name)

    def test_loops_come_round_without_a_step(self) -> None:
        track = render.music(score.validate(SCORE, {}), workers=1)["calm"]
        self.assertEqual(track.shape, (score.loop_samples(score.validate(SCORE, {})), 2))
        for name, x in (("held", self.sound("held")), ("left", track[:, 0]), ("right", track[:, 1])):
            inside = np.max(np.abs(np.diff(x)))
            self.assertLessEqual(abs(x[0] - x[-1]), inside, name)

    def test_music_is_one_loop_long_the_same_on_any_number_of_workers_and_wide(self) -> None:
        whole = score.validate({**SCORE, "layers": [{"id": "a", "instruments": ["low"]}, {"id": "b", "instruments": ["keys"]}]}, {})
        alone, together = render.music(whole, workers=1), render.music(whole, workers=2)
        for key, x in alone.items():
            self.assertEqual(x.shape, (score.loop_samples(whole), 2))
            self.assertTrue(np.array_equal(x, together[key]), key)
        self.assertFalse(np.allclose(alone["a"][:, 0], alone["a"][:, 1]), "in stereo")
        louder = np.sum(alone["a"] ** 2, axis=0)
        self.assertGreater(louder[1], louder[0], "a pan of 0.4 is to the right")

    def test_the_meter_measures_as_the_first_engines(self) -> None:
        x = self.sound("mixed") * 0.5
        plain, rate = x.tolist(), sound_engines.RATE
        self.assertAlmostEqual(meter.momentary_max(x), sound_meter.momentary_max(plain, rate), delta=0.05)
        self.assertAlmostEqual(meter.true_peak(x), sound_meter.true_peak(plain), delta=0.2)
        self.assertAlmostEqual(meter.momentary_max(meter.above(x, rate, 2000.0)),
                               sound_meter.momentary_max(sound_meter.above(plain, rate, 2000.0), rate), delta=0.2)
        long = np.tile(x, 6)
        self.assertAlmostEqual(meter.integrated(long), sound_meter.integrated(long.tolist(), rate), delta=0.05)

    def test_a_mono_file_is_as_loud_as_the_same_from_both_speakers(self) -> None:
        x = self.sound("mixed")
        self.assertAlmostEqual(meter.momentary_max(x), meter.momentary_max(np.stack([x, x], axis=1)), places=6)


@unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
class BakeTest(unittest.TestCase):
    """The bake with an encoder that writes WAV, as test_sound_bake.py has it."""

    def setUp(self) -> None:
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root, True)
        (self.root / "docs").mkdir()
        shutil.copy(sound.ROOT / sound.STYLE, self.root / sound.STYLE)

    def write(self, path: str, data: dict) -> Path:
        file = self.root / path
        file.parent.mkdir(parents=True)
        file.write_text(json.dumps(data), encoding="utf-8")
        return file.relative_to(self.root)

    def entries(self, folder: str) -> list[dict]:
        return json.loads((self.root / folder / "assets.json").read_text(encoding="utf-8"))["assets"]

    def test_a_sound_is_placed_named_and_current(self) -> None:
        data = {**SOUNDS["mixed"], "variants": 2}
        sound.bake(sound.read_recipe(self.write("audio/sfx/blow/blow.sound.json", data), self.root), self.root, fake_encode,
                   say=lambda _: None)
        self.assertEqual(sound.check(self.root), [])
        for entry in self.entries("audio/sfx/blow"):
            self.assertIn("physical modelling", entry["tool"])
            self.assertAlmostEqual(entry["loudness"], -26.0, delta=1.0)

    def test_a_sound_too_bright_for_the_second_table_fails(self) -> None:
        bright = one({"source": "air", "pitch": 6000, "focus": 4}, variants=1)
        source = sound.read_recipe(self.write("audio/sfx/hiss/hiss.sound.json", bright), self.root)
        with self.assertRaises(sound.BakeError) as caught:
            sound.bake(source, self.root, fake_encode, say=lambda _: None)
        self.assertIn("-12", str(caught.exception))

    def test_a_track_is_placed_as_one_piece(self) -> None:
        dark = [[40, 0], [300, 0], [900, -24], [9000, -70]]
        data = copy.deepcopy(SCORE)
        data["instruments"]["low"].update(soft=dark, loud=dark)
        source = sound.read_score(self.write("audio/music/calm/calm.score.json", data), self.root)
        sound.bake_score(source, self.root, fake_encode, say=lambda _: None)
        self.assertEqual(sound.check(self.root), [])
        (entry,) = self.entries("audio/music/calm")
        self.assertTrue(math.isfinite(entry["loudness"]))


if __name__ == "__main__":
    unittest.main()
