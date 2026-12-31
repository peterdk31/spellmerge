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
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import side_by_side  # noqa: E402
import sound  # noqa: E402
import sound_meter  # noqa: E402
from acoustic import instruments, lines, recipe, score  # noqa: E402
from sound_schema import SoundError, patches_named  # noqa: E402
from test_acoustic_golden import HAS_NUMPY, SCORE, SOUNDS, one  # noqa: E402

load_tests = side_by_side.load_tests

if HAS_NUMPY:
    import numpy as np
    from acoustic import analyse, blown, bounces, burning, choir, dragged, dsp, meter, paint, players, render, strings, swings
    from acoustic.dsp import RATE

PUSH = {"source": "push", "from": 160, "to": 60}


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
        self.refused(one({**PUSH, "wobble": 1}), "layers[0].wobble")
        self.refused(one({"source": "push", "from": 160}), "layers[0].to")
        self.refused(one({"source": "sine", "pitch": 440}), "layers[0].source")
        self.refused(one({"source": "body", "material": "cheese", "pitch": 100}), "layers[0].material")
        self.refused(one({**PUSH, "start": 0.4}), "layers[0].start")
        self.refused(one({"source": "piano"}), "layers[0].line")
        self.refused(one({"source": "piano", "line": "r:1"}), "layers[0].line")
        self.refused(one({"source": "brass", "line": "D2:1"}), "layers[0].")  # no `soft` and `loud`
        self.refused(one({"source": "impact", "weight": 2}), "layers[0].weight")
        self.refused(one({"source": "painted", "tone": [[400, 0], [100, 0]]}), "layers[0].tone[1]")
        self.refused(one({"source": "choir", "line": "D3:1", "vowels": "ah ee"}), "layers[0].vowels")

    def test_what_would_never_sound_as_written_is_refused(self) -> None:
        self.refused(one({**PUSH, "env": {"points": []}}), "layers[0].env.points")
        self.refused(one({**PUSH, "env": {"points": [[0.2, 1], [0.1, 0]]}}), "layers[0].env.points")
        self.refused(one({**PUSH, "env": {"points": [[0, 1]], "decay": 1}}), "layers[0].env")
        self.refused(one({**PUSH, "env": {"hold": 0.1}}), "layers[0].env.hold")
        self.refused(one({"source": "strings", "line": "C9:0.1"}), "layers[0].line")
        self.refused(one({"source": "crowd", "pitch": 5000, "line": "x:0.1"}), "layers[0].line")
        self.refused(one({"source": "cello", "line": "D3:0.1t"}), "layers[0].line")
        self.refused(one({"source": "piano", "line": "r:12.4 D3:0.3"}), "layers[0].line")
        self.refused(one({**PUSH, "length": 0.2}, kind="held"), "layers[0].length")
        two = [{"source": "piano", "line": "D3:0.1"}, {"source": "harp", "name": "piano", "line": "D3:0.1"}]
        self.refused(one(PUSH, layers=two, variants=1, each=[{"notes": "x", "layers": {"piano": {"gain": -3}}}]), "layers")

    def test_a_held_sound_has_one_variant_and_a_ui_sound_is_short(self) -> None:
        self.refused(one(PUSH, kind="held", vary={"pitch": 0.1}), "variants")
        self.refused(one(PUSH, kind="ui"), "seconds")

    def test_a_patch_is_merged_under_the_layers_own_keys(self) -> None:
        patches = {"blow": {"version": 2, "layer": {**PUSH, "ring": 0.5}, "notes": "a blow"},
                   "old": {"version": 1, "layer": PUSH, "notes": "of a version that is no more"}}
        found = recipe.validate(one({"patch": "blow", "ring": 0.2}), patches)["layers"][0]
        self.assertEqual((found["from"], found["ring"]), (160, 0.2))
        self.refused(one({"patch": "none"}), "layers[0].patch", patches)
        self.refused(one({"patch": "old"}), "patch old.version", patches)

    def test_each_changes_its_own_variant_only(self) -> None:
        data = one({**PUSH, "name": "blow"}, variants=2, master={"drive": 2},
                   each=[{"notes": "as it is"}, {"notes": "lower", "layers": {"blow": {"to": 40}}, "master": {"limit": 9}}])
        whole = recipe.validate(data, {})
        first, second = recipe.variant(whole, 1), recipe.variant(whole, 2)
        self.assertEqual((first["layers"][0]["to"], second["layers"][0]["to"]), (60, 40))
        self.assertEqual((first["master"], second["master"]), ({"drive": 2}, {"drive": 2, "limit": 9}))
        data["each"][1]["layers"] = {"nobody": {}}
        self.refused(data, "each[1].layers.nobody")

    def test_each_is_checked(self) -> None:
        def broken(where: str, layers: dict | None = None, **first: object) -> None:
            each = [{"notes": "as it is", **first}, {"notes": "lower", "layers": layers or {}}]
            self.refused(one({**PUSH, "name": "blow"}, variants=2, each=each), where)
        self.refused(one(PUSH, variants=3, each=[{"notes": "x"}]), "each")
        self.refused(one(PUSH, each=[{"notes": "x"}]), "each")
        self.refused(one({"source": "air", "pitch": 300}, kind="held", family="held", each=[{"notes": "x"}]), "variants")
        self.refused(one(PUSH, variants=1, each=[{}]), "each[0].notes")
        broken("each[1].layers.blow", {"blow": 3})
        broken("each[1].layers.blow", {"blow": {"patch": "p"}})
        broken("each[1] as a whole: layers[0].to", {"blow": {"to": -5}})
        broken("each[0].add[0].wobble", add=[{**PUSH, "wobble": 1}])

    def test_a_patch_named_by_an_added_layer_is_the_recipes(self) -> None:
        data = one(PUSH, variants=2, each=[{"notes": "as it is"}, {"notes": "two", "add": [{"patch": "blow"}]}])
        self.assertEqual(patches_named(data), ["blow"], "so its hash follows the patch")
        whole = recipe.validate(data, {"blow": {"version": 2, "layer": {**PUSH, "to": 50}, "notes": "a blow"}})
        self.assertEqual([layer["to"] for layer in recipe.variant(whole, 2)["layers"]], [60, 50])

    def test_a_crackles_moments(self) -> None:
        def fire(kind: str = "sfx", start: float = 0.0, **own: object) -> dict:
            return {**one({"source": "crackle", "rate": 5, **({"start": start} if start else {}), **own}),
                    "seconds": 2.0, "kind": kind, "family": "held" if kind == "held" else "combat"}
        recipe.validate(fire(rate=[[0, 80], [3, 2]], snaps=[[0, 1], [1.9, 0.5]]), {})
        self.refused(fire(rate=[[1, 80], [0.5, 2]]), "layers[0].rate[1]")
        self.refused(fire(rate=[[0, 80], [0, 2]]), "layers[0].rate[1]")
        self.refused(fire(rate=[[0, 500]]), "layers[0].rate[0][1]")
        self.refused(fire(rate=500), "layers[0].rate")
        self.refused(fire(rate=[]), "layers[0].rate")
        self.refused(fire(snaps=[[0.5, 9]]), "layers[0].snaps[0][1]")
        self.refused(fire(snaps=[[2.0, 1]]), "layers[0].snaps")
        self.refused(fire(start=1.5, snaps=[[0.6, 1]]), "layers[0].snaps")
        self.refused(fire("held", rate=[[0, 80]]), "layers[0].rate")
        self.refused(fire("held", snaps=[[1, 1]]), "layers[0].snaps")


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
        self.refused("instruments.extra", instruments={**SCORE["instruments"], "extra": {"source": "harp"}})
        self.refused("ride[1]", ride=[[1, 0], [1, 3]])
        self.refused("ride[0][0]", ride=[[9, 0]])  # past the last bar

    def test_a_layer_count_is_the_games(self) -> None:
        text = (sound.ROOT / "core/base/music_track.gd").read_text(encoding="utf-8")
        self.assertEqual(int(re.search(r"const LAYERS_MOST: int = (\d+)", text).group(1)), score.LAYERS_MOST)

    def test_a_part_goes_on_from_section_to_section(self) -> None:
        whole = score.validate({**SCORE, "form": ["a", "a"]}, {})
        (voice,) = score.played(whole, "low")
        self.assertEqual(len(voice), 2)
        self.assertAlmostEqual(voice[1].start, score.clock(whole).seconds / 2, places=2)
        self.assertEqual(score.loop_samples(whole), round(score.clock(whole).seconds * score.RATE))


class EngineTest(unittest.TestCase):
    """The engine as tools/sound.py has it."""

    def test_checking_needs_no_numpy(self) -> None:
        # The check CI runs, in a Python that cannot import numpy.
        code = "import sys; sys.modules['numpy'] = None; sys.path.insert(0, 'tools'); import sound; print(len(sound.check()))"
        ran = subprocess.run([sys.executable, "-c", code], cwd=sound.ROOT, capture_output=True, text=True)
        self.assertEqual((ran.returncode, ran.stdout.strip()), (0, "0"), ran.stderr)

    def test_without_numpy_a_bake_says_what_to_install(self) -> None:
        with mock.patch.dict(sys.modules, {"numpy": None, "acoustic.render": None}):
            with self.assertRaises(sound.sound_engine.EngineError) as caught:
                sound.sound_engine.sound(SOUNDS["body"], 1)
        self.assertIn("pip install numpy", str(caught.exception))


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

    def test_the_meter_measures_as_the_plain_one(self) -> None:
        x = self.sound("mixed") * 0.5
        plain, rate = x.tolist(), RATE
        self.assertAlmostEqual(meter.momentary_max(x), sound_meter.momentary_max(plain, rate), delta=0.05)
        self.assertAlmostEqual(meter.true_peak(x), sound_meter.true_peak(plain), delta=0.2)
        self.assertAlmostEqual(meter.momentary_max(meter.above(x, rate, 2000.0)),
                               sound_meter.momentary_max(sound_meter.above(plain, rate, 2000.0), rate), delta=0.2)
        long = np.tile(x, 6)
        self.assertAlmostEqual(meter.integrated(long), sound_meter.integrated(long.tolist(), rate), delta=0.05)

    def test_a_mono_file_is_as_loud_as_the_same_from_both_speakers(self) -> None:
        x = self.sound("mixed")
        self.assertAlmostEqual(meter.momentary_max(x), meter.momentary_max(np.stack([x, x], axis=1)), places=6)


def spectrum(x: "np.ndarray") -> tuple["np.ndarray", "np.ndarray"]:
    """(Hz, power) of a mono buffer, or of a stereo one's middle."""
    x = x.mean(axis=1) if x.ndim == 2 else x
    return np.fft.rfftfreq(len(x), 1.0 / RATE), np.abs(np.fft.rfft(x * np.hanning(len(x)))) ** 2


def centre(x: "np.ndarray") -> float:
    """The pitch half a sound's power lies under."""
    hz, power = spectrum(x)
    return float(hz[np.searchsorted(np.cumsum(power), power.sum() / 2)])


@unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
class BlockTest(unittest.TestCase):
    SLOW = 60

    """Each building block does what it says: pitch, length, colour, silence."""

    def played(self, spec: dict, line: str, seconds: float) -> "np.ndarray":
        whole = {**instruments.complete(spec, "test")}
        written, beats = lines.parse(line, 100, "")
        notes = lines.timed(written, lines.Clock([(beats, 60)], 0.0, 100), 110.0)
        return players.play([note.moved(0.5) for note in notes], int(seconds * RATE), whole, "test")

    def test_a_players_note_is_in_tune(self) -> None:
        for spec in ({"source": "cello"}, {"source": "strings", "players": 3}, {"source": "choir", "players": 4}, {"source": "crowd"},
                     {"source": "trembling", "players": 2}, {"source": "pluck"}, *({"source": "blown", "pipe": pipe} for pipe in instruments.PIPES)):
            for name in ("G2", "D3", "A3"):
                with self.subTest(spec["source"], note=name):
                    hz, power = spectrum(self.played(spec, f"mf {name}:3", 5.0))
                    want = lines.hz(name)
                    # The comb of the note's harmonics fits best near the note itself, not beside it.
                    cents = np.arange(-120, 121, 5)
                    fit = [sum(math.sqrt(power[np.abs(hz - want * 2 ** (c / 1200) * k) < 2.0 * k].sum()) for k in range(1, 7)) for c in cents]
                    self.assertLess(abs(int(cents[int(np.argmax(fit))])), 45)

    def test_no_hiss_runs_on_under_a_held_note(self) -> None:
        # What the owner heard as static (2026-12-22): bow noise and breath that never stop. Between a held
        # note's harmonics there must be next to nothing. As it was: -25 dB for the cello, -34 for the choir.
        for spec, low, top, between in (({"source": "cello"}, 700, 1500, -35.0), ({"source": "choir", "players": 6}, 4000, 9000, -36.5)):
            x = self.played(spec, "mf D3:6", 7.5)[int(2.0 * RATE):int(5.5 * RATE)]
            hz, power = spectrum(x)
            f0, high = lines.hz("D3"), (hz > low) & (hz < top)
            quiet = high & (np.abs(hz / f0 - np.round(hz / f0)) > 0.42)
            floor = 10 * math.log10(power[quiet].mean() * high.sum() / power.sum())
            self.assertLess(floor, between, spec["source"])

    def test_a_painted_noise_dies_when_told_and_has_its_tone(self) -> None:
        r = dsp.dice("test")
        x = paint.painted(RATE, r, lambda hz, t: (0.0 if hz < 500 else -60.0) + paint.dying(t, 0.0, 0.002, 0.5), 0.0)
        level = [10 * math.log10(float(np.mean(x[int(a * RATE):int((a + 0.05) * RATE)] ** 2))) for a in (0.05, 0.3)]
        self.assertAlmostEqual(level[0] - level[1], 30.0, delta=4.0)  # 60 dB in half a second
        self.assertLess(centre(x), 500)

    def test_a_shock_is_a_push_and_a_pull(self) -> None:
        x = paint.shock(2000, 0.0, 0.01, dsp.dice("test"), rough=0.0)
        self.assertGreater(x[10], 0.8)
        self.assertLess(x[415], -0.8)
        self.assertLess(abs(float(np.sum(x))) / float(np.sum(np.abs(x))), 0.03, "it leaves the air where it was")

    def test_chatter_comes_in_bouts_with_silence_between(self) -> None:
        layer = {"pitch": 400, "rate": {"from": 90}, "bouts": 2, "last": 0.12}
        x = paint.chatter(layer, 5 * RATE, 1.0, 1.0, dsp.dice("test"))
        loud = np.array([np.max(np.abs(p)) for p in np.array_split(x, 100)])
        self.assertGreater(float(np.mean(loud < 0.001 * loud.max())), 0.3)

    def test_a_dragged_things_catches_follow_its_speed(self) -> None:
        layer = {"pitch": 180, "speed": {"from": 0.2, "to": 2.0}, "catches": 20, "stroke": 2.0, "pull": 0.8}
        early, late, still = 0.0, 0.0, 0.0
        for k in range(6):
            x = dragged.dragged(layer, 2 * RATE, 1.0, 1.0, dsp.dice("test", k))
            power = [float(np.mean(part * part)) for part in np.array_split(x, 20)]
            early, late, still = early + sum(power[:3]), late + sum(power[12:15]), still + sum(power[18:])
        self.assertGreater(late, 2.0 * early, "faster is louder and busier")
        self.assertLess(still, 0.02 * late, "it lies still between strokes")

    def test_a_stroke_begins_where_it_is_told(self) -> None:
        v = dragged.speed(3 * RATE, 1.0, 0.5, 1.0, 1.0, 0.8)
        self.assertEqual(float(v[int(0.5 * RATE)]), 0.0)
        self.assertGreater(float(v[int(0.55 * RATE)]), 0.9)
        self.assertEqual(float(v[int(1.4 * RATE)]), 0.0)
        np.testing.assert_allclose(v[:RATE], v[RATE:2 * RATE], atol=1e-6)

    def test_a_swing_swells_and_brightens_with_its_stroke_and_sinks_again(self) -> None:
        layer = {"speed": 30, "thick": 10, "last": 0.6, "lean": 0.4}
        x = np.mean([np.square(swings.swing(layer, RATE * 6 // 10, 1.0, 1.0, dsp.dice("test", k))) for k in range(8)], axis=0)
        level = [float(np.mean(part)) for part in np.array_split(x, 6)]
        self.assertIn(int(np.argmax(level)), (1, 2), "loudest where it is fastest")
        self.assertGreater(max(level), 30.0 * level[0])
        self.assertGreater(max(level), 30.0 * level[-1])
        x = swings.swing(layer, RATE * 6 // 10, 1.0, 1.0, dsp.dice("test"))
        early, fastest, late = (centre(x[int(a * RATE):int((a + 0.06) * RATE)]) for a in (0.03, 0.21, 0.5))
        self.assertGreater(fastest, 1.3 * early)
        self.assertGreater(fastest, 1.3 * late)

    def test_a_thick_or_slow_edge_is_low(self) -> None:
        def heard(**more: float) -> float:
            layer = {"speed": 30, "thick": 10, "last": 0.3, **more}
            return centre(swings.swing(layer, RATE * 3 // 10, 1.0, 1.0, dsp.dice("test")))
        self.assertLess(heard(thick=30), 0.6 * heard())
        self.assertLess(heard(speed=15), 0.8 * heard())

    def test_cloth_beats_for_as_long_as_told(self) -> None:
        layer = {"pitch": 400, "rate": {"from": 30, "to": 15}, "over": 0.3}
        x = swings.flaps(layer, RATE, 1.0, 1.0, dsp.dice("test"))
        self.assertFalse(np.any(x[int(0.36 * RATE):]), "silent once it is over")
        loud = np.array([np.max(np.abs(part)) for part in np.array_split(x[:int(0.3 * RATE)], 60)])
        self.assertGreater(float(np.mean(loud < 0.15 * loud.max())), 0.2, "apart, not a noise that runs on")

    def test_thin_steel_ticks_and_never_rings(self) -> None:
        for k in range(6):
            x = render.SOURCES["body"]({"material": "thin_steel", "pitch": 500}, RATE // 2, 1.0, 1.0, dsp.dice("test", k))
            self.assertLess(float(np.sum(x[int(0.12 * RATE):] ** 2)), 0.001 * float(np.sum(x ** 2)))

    def test_bounces_come_quicker_and_quieter_to_rest(self) -> None:
        layer = {"material": "wood", "pitch": {"from": 300}, "count": 4, "gap": 0.2, "keep": 0.5, "lose": 6, "uneven": 0, "ring": 0.2}
        x = np.abs(bounces.bounces(layer, RATE, 1.0, 1.0, dsp.dice("test")))
        loud = [float(np.max(x[int(at * RATE):int((at + 0.02) * RATE)])) for at in (0.0, 0.2, 0.3, 0.35)]
        self.assertEqual(loud, sorted(loud, reverse=True))
        self.assertGreater(loud[3], 0.01)
        for before in (0.18, 0.285):  # silence before the next knock
            self.assertLess(float(np.max(x[int(before * RATE):int((before + 0.01) * RATE)])), 0.15 * loud[2])

    def test_fire_is_breaks_with_silence_between(self) -> None:
        # Of the owner's four fires only the one with silence between its breaks was fire (2026-12-22).
        x = render.SOURCES["crackle"]({"rate": 7}, 6 * RATE, 1.0, 1.0, dsp.dice("test"))
        loud = np.array([np.sqrt(np.mean(p ** 2)) for p in np.array_split(x, 600)])
        self.assertGreater(float(np.mean(loud < 0.01 * loud.max())), 0.3)
        self.assertGreater(float(np.max(np.abs(x))) / math.sqrt(float(np.mean(x ** 2))), 12.0)

    def test_a_crackle_thins_as_its_rate_says_and_breaks_when_told(self) -> None:
        x = render.SOURCES["crackle"]({"rate": [[0, 80], [1, 80], [1.2, 2]]}, 4 * RATE, 1.0, 1.0, dsp.dice("test"))
        busy = [float(np.mean(np.abs(x[int(a * RATE):int((a + 1) * RATE)]) > 0.02)) for a in (0, 3)]
        self.assertGreater(busy[0], 4 * busy[1])
        x = render.SOURCES["crackle"]({"rate": 0.5, "snaps": [[1.0, 1.0]]}, 2 * RATE, 1.0, 1.0, dsp.dice("alone"))
        self.assertAlmostEqual(int(np.argmax(np.abs(x))) / RATE, 1.0, delta=0.02)

    def test_a_flame_is_low_and_soft(self) -> None:
        self.assertLess(centre(render.SOURCES["flame"]({}, 4 * RATE, 1.0, 1.0, dsp.dice("test"))), 150)

    def test_water_and_the_void_leave_silence_between(self) -> None:
        # Water that never lets up is heard as static (the owner, 2026-12-22).
        for layer in ({"source": "surge", "rate": 0.4, "last": 0.8},
                      {"source": "hollow", "pitch": 60, "rate": 0.5, "last": 0.6},
                      {"source": "stirring", "pitch": 60, "rate": 0.4, "last": 1.2, "ring": 0.2}):
            x = render.SOURCES[layer["source"]](layer, 10 * RATE, 1.0, 1.0, dsp.dice("test"))
            loud = np.array([np.sqrt(np.mean(p ** 2)) for p in np.array_split(x, 200)])
            self.assertGreater(float(np.mean(loud < 0.02 * loud.max())), 0.25, layer["source"])

    def test_a_thrum_neither_stops_nor_drones_nor_beats_time(self) -> None:
        # A beam is held for long: a note that stays is a drone, an even pace a motor, a gap no force at all.
        x = render.SOURCES["thrum"]({"pitch": 110, "rate": 15}, 8 * RATE, 1.0, 1.0, dsp.dice("test"))
        level = np.array([np.sqrt(np.mean(p ** 2)) for p in np.array_split(x, 800)])
        smooth = np.convolve(level, np.ones(10) / 10, mode="valid")
        self.assertGreater(float(smooth.min()), 0.03 * float(smooth.max()), "it holds on")
        self.assertGreater(float(np.percentile(level, 95)), 3.0 * float(np.percentile(level, 10)), "it is made of shoves")
        beat = level - level.mean()
        again = [float(np.sum(beat[k:] * beat[:-k])) / float(np.sum(beat * beat)) for k in range(4, 80)]
        self.assertLess(max(again), 0.35, "no pace that comes round")
        hz, power = spectrum(x)
        low = (hz > 50) & (hz < 400)
        near = [float(power[low][np.abs(np.log2(hz[low] / note)) < 1.0 / 12.0].sum()) for note in hz[low]]
        self.assertLess(max(near) / float(power[low].sum()), 0.2, "no note that stays")  # every shove at one pitch: 0.27 and over
        self.assertLess(centre(x), 400)

    def wind(self, source: str, **own: float) -> "np.ndarray":
        return render.SOURCES[source]({"source": source, **own}, 10 * RATE, 1.0, 1.0, dsp.dice("test"))

    def test_a_wind_comes_in_gusts_and_never_stops_dead(self) -> None:
        def levels(source: str, **own: float) -> "np.ndarray":
            return np.array([20.0 * math.log10(np.sqrt(np.mean(p ** 2))) for p in np.array_split(self.wind(source, **own), 25)])
        for source in ("wind_gaps", "wind_open"):
            level, without = levels(source), levels(source, rate=0.05, last=0.1)
            swing, still = (np.percentile(x[2:], 95) - np.percentile(x[2:], 10) for x in (level, without))  # past the first gust
            self.assertGreater(swing, still + 4.0, f"{source} gusts")
            self.assertGreater(level.min() - level.max(), -45.0, f"{source} never stops")

    def test_each_key_of_a_wind_is_heard(self) -> None:
        for source, own in (("wind_gaps", {"pitch": 120.0, "sing": 0.0}), ("wind_open", {})):
            for key, value in {**own, "rate": 2.0, "last": 0.5, "calm": 0.9}.items():
                self.assertGreater(np.abs(self.wind(source, **{key: value}) - self.wind(source)).max(), 0.01, f"{source} {key}")

    def test_a_wind_past_thinner_things_is_higher(self) -> None:
        self.assertGreater(centre(self.wind("wind_gaps", pitch=120.0)), 1.5 * centre(self.wind("wind_gaps", pitch=60.0)))

    def test_a_wind_is_low(self) -> None:
        for source in ("wind_gaps", "wind_open"):
            hz, power = spectrum(self.wind(source))
            self.assertLess(power[hz > 1000.0].sum(), 0.01 * power.sum(), source)

    def test_neither_wind_is_static(self) -> None:
        def stands_out(x: "np.ndarray") -> float:  # how far a moment's strongest tones rise over what is around them
            frames = np.abs(np.fft.rfft(np.lib.stride_tricks.sliding_window_view(x, 8192)[::4096] * np.hanning(8192), axis=1))[:, 12:120] ** 2
            return float(np.median(frames.max(axis=1) / np.median(frames, axis=1)))

        def lumps(x: "np.ndarray") -> float:  # 3 for any noise with a steady level
            parts = x[:len(x) // 4410 * 4410].reshape(-1, 4410)
            return float(np.median(np.mean(parts ** 4, axis=1) / np.mean(parts ** 2, axis=1) ** 2))
        static = dsp.equalise(dsp.white(10 * RATE, dsp.dice("static")), [{"type": "low", "hz": 300.0}] * 2)
        self.assertGreater(stands_out(self.wind("wind_gaps")), 2.0 * stands_out(static), "its notes")
        self.assertGreater(lumps(self.wind("wind_open")), 1.3 * lumps(static), "its whirls")

    def test_the_notes_in_the_gaps_climb_with_the_wind(self) -> None:
        self.assertGreater(centre(self.wind("wind_gaps", calm=1.0)), 1.3 * centre(self.wind("wind_gaps", calm=0.2, rate=0.05, last=0.1)))

    def sharp(self, source: str, seconds: float = 0.4, **own: object) -> "np.ndarray":
        return render.SOURCES["sharp_" + source](own, int(seconds * RATE), 1.0, 1.0, dsp.dice("test"))

    def test_a_sharp_thing_is_heard_at_once_and_is_one_event(self) -> None:
        for source, own in (("crack", {"pitch": {"from": 1400, "to": 8000}}), ("tap", {"pitch": 230}), ("disc", {"pitch": 1850}), ("spark", {})):
            x = self.sharp(source, **own)
            self.assertAlmostEqual(x[0], 0.0, 9, f"{source} starts from silence")
            self.assertLess(analyse.sharpness(x)["heard_ms"], 5.0, source)
            level = analyse.level_curve(x)
            self.assertLess(float(level[60:].max()), 0.5 * float(level[:20].max()), f"{source}: nothing after it as loud")

    def test_each_sharp_thing_has_its_own_colour(self) -> None:
        crack = {hz: centre(self.sharp("crack", pitch={"from": hz, "to": 9000})) for hz in (800, 3000)}
        self.assertGreater(crack[3000], 1.2 * crack[800])
        self.assertAlmostEqual(centre(self.sharp("rush", path=[[0, 2000]])), 2000.0, delta=300.0, msg="its path is in Hz")
        self.assertLess(centre(self.sharp("tap", pitch=200)), 600.0, "a light body")
        self.assertGreater(centre(self.sharp("disc", pitch=1850)), 1850.0, "a coin")
        down, up = (self.sharp("rush", path=path) for path in ([[0, 5000], [0.4, 1000]], [[0, 1000], [0.4, 5000]]))
        half = len(down) // 2
        self.assertGreater(centre(down[:half]), 1.5 * centre(down[half:]), "its colour goes along the path")
        self.assertLess(1.5 * centre(up[:half]), centre(up[half:]))

    def trinket(self, source: str, seconds: float = 0.5, **own: object) -> "np.ndarray":
        return render.SOURCES[source](own, int(seconds * RATE), 1.0, 1.0, dsp.dice("test"))

    def test_a_chimes_note_is_the_one_asked_for_and_is_heard_at_once(self) -> None:
        for hz in (880, 1760):
            x = self.trinket("chime", pitch=hz)
            f, power = spectrum(np.concatenate([np.zeros(RATE), x]))
            self.assertAlmostEqual(float(f[int(np.argmax(power))]), hz, delta=0.02 * hz)
            self.assertLess(analyse.sharpness(x)["heard_ms"], 3.0)

    def test_a_plop_is_one_short_gulp_that_climbs(self) -> None:
        x = self.trinket("plop", pitch=470, last=0.1)
        self.assertLess(analyse.sharpness(x)["heard_ms"], 5.0)
        self.assertLess(analyse.sharpness(x)["in95_ms"], 60.0)
        crossings = np.nonzero((x[:-1] < 0.0) & (x[1:] >= 0.0))[0] / RATE
        early, late = (1.0 / float(np.median(np.diff(crossings[(crossings > a) & (crossings < b)]))) for a, b in ((0.02, 0.045), (0.07, 0.1)))
        self.assertGreater(late, 1.1 * early)

    def test_what_passes_comes_once_a_turn_and_is_faint_between(self) -> None:
        x = self.trinket("passes", 6.0, pitch=1500, turn=1.0)
        level = np.array([np.sqrt(np.mean(part ** 2)) for part in np.split(x, 60)]).reshape(6, 10)  # a row a turn
        self.assertTrue(bool(np.all(np.isin(np.argmax(level, axis=1), (4, 5)))), "its middle is the loudest")
        behind, near = level[:, (0, 9)], level.max(axis=1)
        self.assertLess(float(behind.max()), 0.45 * float(near.min()), "behind the rim it is faint")
        self.assertGreater(float(behind.min()), 0.05 * float(near.max()), "and never gone: a hush, not a pulse")

    def test_a_held_sharp_sound_has_nothing_that_comes_once(self) -> None:
        held = {"kind": "held", "family": "held"}
        for good, bad, why in (({"source": "sharp_rush", "path": [[0, 900]]}, {"source": "sharp_rush", "path": [[0, 500], [2, 6000]]}, "one colour"),
                               ({"source": "sharp_spark", "rate": 2}, {"source": "sharp_spark"}, "some a second")):
            recipe.validate({**one(good), **held}, {})
            with self.assertRaisesRegex(SoundError, why):
                recipe.validate({**one(bad), **held}, {})

    def test_what_goes_on_is_for_held_sounds_and_what_comes_once_is_not(self) -> None:
        held = {"kind": "held", "family": "held"}
        drops, chime, arc = ({"source": "element_drops", "pitch": {"from": 700, "to": 3000}}, {"source": "element_chime", "pitch": 1000},
                             {"source": "element_arc", "pitch": 2500, "rate": {"from": 200}})
        gusts = {"source": "element_gusts", "pitch": 2600}
        for goes_on in ({**drops, "rate": 5}, {**chime, "rate": 2}, {**arc, "bouts": 2}, gusts):
            recipe.validate({**one(goes_on), **held}, {})
            with self.assertRaises(SoundError, msg=goes_on["source"]):
                recipe.validate(one(goes_on), {})
        for once in ({**drops, "count": 4}, chime, arc):
            recipe.validate(one(once), {})
            with self.assertRaises(SoundError, msg=once["source"]):
                recipe.validate({**one(once), **held}, {})
        with self.assertRaises(SoundError):
            recipe.validate({**one({**drops, "rate": 5, "count": 4}), **held}, {})

    def staged(self, source: str, seconds: float, **own: object) -> "np.ndarray":
        return render.SOURCES[source](own, int(seconds * RATE), 1.0, 1.0, dsp.dice("test"))

    def test_a_row_of_events_begins_at_once_and_has_quiet_between(self) -> None:
        for source, own in (("knocks", {"pitch": 220, "snaps": [[0, 1.0], [0.4, 0.6]], "ring": 0.08}), ("sweeps", {"pitch": 2400, "rate": 2, "last": 0.12}),
                            ("creaks", {"pitch": 210, "rate": {"from": 5}, "ring": 0.03})):
            x = self.staged(source, 0.9, **own)
            self.assertLess(analyse.sharpness(x)["heard_ms"], 5.0, source)
            level = analyse.level_curve(x)
            self.assertLess(float(np.min(level[20:350])), 0.02 * float(np.max(level)), source + " has silence in it")

    def test_a_held_row_starts_on_its_first_event_and_comes_round_unblurred(self) -> None:
        for own in ({"source": "knocks", "pitch": 220, "rate": 3}, {"source": "sweeps", "pitch": 2400, "rate": 3, "last": 0.1},
                    {"source": "creaks", "pitch": 210, "rate": {"from": 12, "to": 40}, "stroke": 0.6}):
            made = recipe.validate({"version": 2, "kind": "held", "family": "held", "seconds": 2.0, "layers": [{**own, "round": 2.0}], "notes": "x"}, {})
            x = render.sound(made)
            level = analyse.level_curve(x)
            self.assertGreater(float(np.max(level[:12])), 0.3 * float(np.max(level)), own["source"] + " is there on the loop's first sample")
            row = self.staged(own["source"], 5.0, **{key: value for key, value in own.items() if key != "source"}, round=2.0)
            np.testing.assert_allclose(row[:-2 * RATE], row[2 * RATE:], err_msg=own["source"] + " is the same each round")

    def test_a_creak_quickens(self) -> None:
        level = analyse.level_curve(self.staged("creaks", 2.0, pitch=210, rate={"from": 6, "to": 40}, ring=0.02))
        starts = np.nonzero((level[1:] > 0.25 * np.max(level)) & (level[:-1] <= 0.25 * np.max(level)))[0]
        self.assertGreater(int(np.sum(starts > 1000)), 1.5 * int(np.sum(starts <= 1000)))

    def test_a_row_that_does_not_say_when_is_refused(self) -> None:
        for kind, layer, why in (("sfx", {"source": "knocks", "pitch": 220}, "one of the two"),
                                 ("sfx", {"source": "knocks", "pitch": 220, "rate": 3, "snaps": [[0, 1]]}, "one of the two"),
                                 ("held", {"source": "creaks", "pitch": 210, "rate": {"from": 12}}, "how long one is"),
                                 ("held", {"source": "knocks", "pitch": 220, "rate": 3}, "comes round with it"),
                                 ("held", {"source": "knocks", "pitch": 220, "rate": 3, "round": 1.5}, "comes round with it"),
                                 ("sfx", {"source": "knocks", "pitch": 220, "rate": 3, "round": 2.0}, "comes round with it")):
            with self.assertRaisesRegex(SoundError, why):
                recipe.validate({"version": 2, "kind": kind, "family": "held" if kind == "held" else "combat", "seconds": 2.0, "layers": [layer], "notes": "x"}, {})

    def test_what_is_not_sharp_is_named_by_its_family(self) -> None:
        dark = {"heard_ms": 30.0, "over2k": 11.0, "over5k": 1.0, "under120": 20.0}
        self.assertEqual(analyse.not_sharp(dark, "combat"), ["heard_ms", "over2k", "under120"])
        self.assertEqual(analyse.not_sharp(dark, "big"), ["heard_ms"], "a big thing keeps some weight")
        self.assertEqual(analyse.not_sharp(dark, "ambience"), [], "a place is not held to it")
        self.assertEqual(analyse.not_sharp({"over2k": 40.0, "over5k": 25.0, "under120": 0.0}, "held"), ["over5k"], "a loop has no front")

    def test_where_in_time_it_sits_changes_no_share(self) -> None:
        low = self.sharp("tap", 0.1, pitch=200)
        found = [analyse.sharpness(np.concatenate([self.sharp("crack", 0.02 + gap, pitch={"from": 3000, "to": 9000}), low]))["over2k"]
                 for gap in (0.0, 0.026, 0.05, 0.073)]
        self.assertLess(max(found) - min(found), 3.0)

    def test_a_flame_that_burns_on_licks_and_is_no_static(self) -> None:
        def swing(x: "np.ndarray") -> float:
            level = [20.0 * math.log10(np.sqrt(np.mean(p ** 2)) + 1e-9) for p in np.array_split(x, 120)]
            return float(np.percentile(level, 95) - np.percentile(level, 5))
        self.assertGreater(swing(self.sharp("flame", 6.0, pitch=150, licks=4.5)), 20.0)
        self.assertGreater(swing(self.sharp("flame", 6.0, pitch=150, licks=4.5)), swing(self.sharp("flame", 6.0, pitch=150)) + 8.0)

    def burning(self, source: str, seconds: float, **own: object) -> "np.ndarray":
        return getattr(burning, source)(own, int(seconds * RATE), 1.0, 1.0, dsp.dice("test"))

    def heights(self, x: "np.ndarray", low: float, high: float) -> "np.ndarray":
        """Its level (dB) every 50 ms between two pitches."""
        spectrum, hz = np.fft.rfft(x), np.fft.rfftfreq(len(x), 1.0 / RATE)
        spectrum[(hz < low) | (hz >= high)] = 0.0
        parts = np.array_split(np.fft.irfft(spectrum, len(x)), round(20.0 * len(x) / RATE))
        return np.array([10.0 * math.log10(np.mean(p ** 2) + 1e-12) for p in parts])

    def test_a_flame_that_catches_is_one_breath_and_its_highs_go_first(self) -> None:
        x = self.burning("catch", 0.5, pitch=150, last=0.42)
        self.assertLess(analyse.sharpness(x)["heard_ms"], 10.0, "heard at once")
        whole = self.heights(x, 100.0, 8000.0)[:7]
        self.assertLess(float(np.max(np.diff(whole))), 3.0, "no second stroke after the first")
        low, high = self.heights(x, 100.0, 400.0), self.heights(x, 2000.0, 6000.0)
        self.assertGreater(high[0] - high[3], low[0] - low[3] + 6.0, "it closes as it goes")

    def test_a_flame_that_breathes_never_shuts_and_its_hiss_goes_its_own_way(self) -> None:
        """Every colour opening and shutting together is a scratch (the owner, 2026-12-31): `sharp_flame` with licks is one."""
        def together(x: "np.ndarray") -> float:
            return float(np.corrcoef(self.heights(x, 150.0, 600.0), self.heights(x, 2000.0, 6000.0))[0, 1])
        def shut(x: "np.ndarray") -> float:
            level = self.heights(x, 150.0, 8000.0)
            return float(np.mean(level < np.percentile(level, 90) - 12.0))
        x, scratch = self.burning("breath", 12.0, pitch=170, tilt=-2.3, rate=3.0, depth=8.5, hiss=3.8), self.sharp("flame", 12.0, pitch=150, licks=4.5)
        self.assertGreater(together(scratch), 0.8)
        self.assertLess(together(x), 0.4)
        self.assertGreater(shut(scratch), 0.25)
        self.assertLess(shut(x), 0.05)
        level = self.heights(x, 150.0, 600.0)
        self.assertGreater(float(np.percentile(level, 95) - np.percentile(level, 5)), 8.0, "it laps: a steady noise is static")

    def test_a_flames_hiss_and_pace_are_as_told(self) -> None:
        def breath(**own: float) -> "np.ndarray":
            return self.burning("breath", 12.0, **{"pitch": 170, "tilt": -2.3, "rate": 2.0, "depth": 8.0, "hiss": 0.0, **own})

        def over(x: "np.ndarray") -> float:
            return float(np.mean(self.heights(x, 2000.0, 6000.0)) - np.mean(self.heights(x, 150.0, 600.0)))

        def moves(x: "np.ndarray") -> float:
            return float(np.mean(np.abs(np.diff(self.heights(x, 150.0, 600.0)[::4]))))
        self.assertAlmostEqual(over(breath(hiss=9.0)) - over(breath()), 9.0, delta=1.0)
        self.assertGreater(moves(breath(rate=5.0)), 1.3 * moves(breath(rate=0.8)), "a livelier flame moves quicker")

    def test_sparks_come_as_often_as_they_are_told(self) -> None:
        def count(rate: float) -> int:
            level = analyse.level_curve(self.sharp("spark", 10.0, rate=rate))
            loud = level > 0.02 * level.max()
            return int(np.sum(loud[1:] & ~loud[:-1]))
        self.assertGreater(count(6.0), 1.5 * count(2.0))
        self.assertGreater(count(2.0), 5)

    def test_sharpness_says_when_it_is_heard_and_where_its_energy_is(self) -> None:
        t = np.arange(RATE // 2) / RATE
        for hz, over2k, over5k, under120 in ((60, 0, 0, 100), (1000, 0, 0, 0), (3000, 100, 0, 0), (7000, 100, 100, 0)):
            found = analyse.sharpness(np.sin(2 * np.pi * hz * t) * np.exp(-20 * t))
            for key, want in (("over2k", over2k), ("over5k", over5k), ("under120", under120)):
                self.assertAlmostEqual(found[key], want, delta=6.0, msg=f"{hz} Hz {key}")
        late = np.concatenate([np.zeros(RATE // 10), np.sin(2 * np.pi * 1000 * t) * np.exp(-20 * t)])
        self.assertAlmostEqual(analyse.sharpness(late)["heard_ms"], 101.0, delta=3.0)
        self.assertEqual(set(analyse.sharpness(late, loop=True)), {"over2k", "over5k", "under120"})
        # A click at the very first sample counts: a window that starts there hears nothing of it.
        click = 0.05 * np.sin(2 * np.pi * 300 * t) * np.exp(-8 * t)
        click[:20] += dsp.white(20, dsp.dice("click"))
        self.assertGreater(analyse.sharpness(click)["over2k"], 40.0)

    def element(self, source: str, seconds: float = 0.4, **own: object) -> "np.ndarray":
        return render.SOURCES["element_" + source](own, int(seconds * RATE), 1.0, 1.0, dsp.dice("test"))

    @staticmethod
    def levels(x: "np.ndarray", seconds: float = 0.02) -> "np.ndarray":
        return np.array([np.sqrt(np.mean(p ** 2)) for p in np.array_split(x, int(len(x) / RATE / seconds))])

    def test_what_an_element_is_made_of_is_heard_at_once(self) -> None:
        for source, own in (("arc", {"pitch": 2500, "rate": {"from": 500, "to": 80}}), ("drops", {"pitch": {"from": 700, "to": 3000}, "count": 6}),
                            ("chime", {"pitch": 1046})):
            self.assertLess(analyse.sharpness(self.element(source, **own))["heard_ms"], 15.0, source)

    def test_an_arc_is_about_its_pitch_and_runs_out(self) -> None:
        low, high = (centre(self.element("arc", 2.0, pitch=hz, rate={"from": 200})) for hz in (800, 2400))
        self.assertGreater(high, 1.8 * low)
        x = self.element("arc", 1.0, pitch=2500, rate={"from": 500, "to": 20})
        self.assertGreater(float(np.sum(x[:RATE // 4] ** 2)), 4.0 * float(np.sum(x[-RATE // 4:] ** 2)))

    def test_an_arc_that_is_held_lets_go_between_its_bouts(self) -> None:
        level = self.levels(self.element("arc", 8.0, pitch=2500, rate={"from": 130}, bouts=2.0))
        self.assertGreater(float(np.mean(level < 0.01 * level.max())), 0.4, "silence between")
        self.assertGreater(int(np.sum((level[1:] > 0.01 * level.max()) & (level[:-1] <= 0.01 * level.max()))), 8, "and many bouts")

    def test_a_storms_gusts_climb_with_their_strength(self) -> None:
        x = self.element("gusts", 8.0, pitch=2600, rate=0.9)
        self.assertTrue(np.all(np.isfinite(self.element("gusts", 2.0, pitch=20, wide=0.2))), "at the ends of its keys too")
        level = self.levels(x, 0.1)
        self.assertGreater(float(np.percentile(level, 95)), 10.0 * float(np.percentile(level, 10)), "nearly still between them")
        parts = np.array_split(x, len(level))
        order = np.argsort(level)
        loud, soft = (np.mean([centre(parts[i]) for i in some]) for some in (order[-8:], order[len(order) // 3:len(order) // 3 + 8]))
        self.assertGreater(loud, 1.3 * soft)

    def test_drops_are_as_many_and_as_high_as_told(self) -> None:
        self.assertGreater(centre(self.element("drops", pitch={"from": 3000, "to": 4000}, count=4)),
                           2.0 * centre(self.element("drops", pitch={"from": 600, "to": 900}, count=4)))
        one_drop, ten = (float(np.sum(self.element("drops", pitch={"from": 800, "to": 3000}, count=count, over=0.3) ** 2)) for count in (1, 10))
        self.assertGreater(ten, 1.5 * one_drop)
        few, many = (float(np.mean(self.levels(self.element("drops", 6.0, pitch={"from": 800, "to": 3000}, rate=rate)) > 0.02)) for rate in (2.0, 12.0))
        self.assertGreater(many, 2.0 * few)

    def test_a_chime_is_in_tune_and_dies(self) -> None:
        x = self.element("chime", 1.0, pitch=1000, ring=0.4)
        hz, power = spectrum(x)
        self.assertAlmostEqual(float(hz[int(np.argmax(power))]), 1000.0, delta=10.0)
        self.assertLess(float(np.abs(x[RATE // 2:]).max()), 0.002 * float(np.abs(x).max()))
        self.assertGreater(float(np.sum(self.element("chime", 6.0, pitch=1000, rate=3.0)[3 * RATE:] ** 2)), 0.0, "with a rate it goes on")

    def fly(self, source: str, seconds: float = 0.4, **own: object) -> "np.ndarray":
        return render.SOURCES["fly_" + source](own, int(seconds * RATE), 1.0, 1.0, dsp.dice("test"))

    def test_what_flies_is_heard_at_once_and_only_fades(self) -> None:
        for source, own in (("beats", {"pitch": {"from": 2400, "to": 1500}, "rate": {"from": 30, "to": 16}, "lose": 4}),
                            ("snaps", {"pitch": {"from": 1500, "to": 7500}, "count": 6, "gap": 0.07, "keep": 0.7}),
                            ("hoop", {"pitch": 980}), ("drops", {"pitch": {"from": 500, "to": 1400}, "count": 4})):
            x = self.fly(source, **own)
            self.assertAlmostEqual(x[0], 0.0, 9, f"{source} starts from silence")
            self.assertLess(analyse.sharpness(x)["heard_ms"], 6.0, source)
            level = analyse.level_curve(x)
            self.assertLess(float(level[60:].max()), 0.75 * float(level[:30].max()), f"{source}: nothing after it as loud")

    def test_snaps_come_as_many_and_as_quick_as_told(self) -> None:
        x = self.fly("snaps", pitch={"from": 1500, "to": 7500}, count=4, gap=0.1, keep=0.5, lose=0.0, uneven=0.0)
        for at in (0.0, 0.1, 0.15, 0.175):
            first = int(at * RATE)
            self.assertGreater(np.abs(x[first:first + 200]).max(), 0.3, f"a snap at {at} s")
        self.assertLess(np.abs(x[int(0.06 * RATE):int(0.095 * RATE)]).max(), 0.01, "silence between")
        self.assertLess(np.abs(x[int(0.187 * RATE):]).max(), 0.1, "and no fifth, only the last dying")
        long = self.fly("snaps", 0.2, pitch={"from": 1500, "to": 7500}, count=1, last=0.05)
        self.assertLess(np.abs(long[int(0.0595 * RATE):]).max(), 0.02 * np.abs(long).max(), "a long one dies away, uncut")

    def test_a_held_streams_beats_are_nearly_gone_before_the_next(self) -> None:
        x = self.fly("beats", 4.0, pitch={"from": 3000, "to": 1900}, rate={"from": 15}, last=0.32, uneven=0.35)
        level = 20.0 * np.log10(analyse.level_curve(x) + 1e-9)
        self.assertGreater(float(np.percentile(level, 95) - np.percentile(level, 10)), 15.0, "no static")
        self.assertAlmostEqual(centre(x), 2400.0, delta=500.0, msg="its colour is in Hz")
        held = {"version": 2, "kind": "held", "family": "held", "seconds": 2.0, "notes": "a test"}
        for bad in ({"rate": {"from": 15, "to": 5}}, {"rate": {"from": 15}, "lose": 2}):
            with self.assertRaisesRegex(SoundError, "keep one rate"):
                recipe.validate({**held, "layers": [{"source": "fly_beats", "pitch": {"from": 900}, **bad}]}, {})
        with self.assertRaisesRegex(SoundError, "comes once"):
            recipe.validate({**held, "layers": [{"source": "fly_hoop", "pitch": 900}]}, {})

    def test_the_void_is_the_wrong_way_round(self) -> None:
        x = render.SOURCES["hollow"]({"pitch": 60, "last": 0.5}, RATE, 1.0, 1.0, dsp.dice("test"))
        half = RATE // 2
        self.assertGreater(np.abs(x[half - 4000:half - 800]).max(), 4 * np.abs(x[:6000]).max(), "it swells")
        self.assertLess(np.abs(x[half + 50:half + 3000]).max(), 0.01, "and stops dead")

    def test_a_bigger_splash_and_a_bigger_throat_are_deeper(self) -> None:
        for layer in ({"source": "splash"}, {"source": "throat", "pitch": 90}):
            small, big = (centre(render.SOURCES[layer["source"]]({**layer, "size": size}, RATE, 1.0, 1.0, dsp.dice("test"))) for size in (0.5, 3.0))
            self.assertLess(big, 0.75 * small, layer["source"])

    def test_a_drip_is_its_bubbles_note_and_deep_water_holds_it_longer(self) -> None:
        def drop(pool: float) -> "np.ndarray":
            return render.SOURCES["drip"]({"pitch": 400, "pool": pool}, RATE, 1.0, 1.0, dsp.dice("test"))

        def long(x: "np.ndarray") -> float:
            return float(np.searchsorted(np.cumsum(x * x), 0.9 * float(np.sum(x * x)))) / RATE
        hz, power = spectrum(np.concatenate([np.zeros(RATE), drop(1.0)]))  # off the start, where the window hears nothing
        self.assertGreater(float(power[(hz > 370.0) & (hz < 500.0)].sum() / power.sum()), 0.5)
        self.assertGreater(long(drop(1.0)), 1.3 * long(drop(0.3)))

    def test_what_stirs_is_faint_between_and_where_a_loop_comes_round(self) -> None:
        for key in range(4):
            x = render.SOURCES["stirring"]({"pitch": 90, "rate": 1.0, "last": 1.0, "ring": 0.2, "material": "stone"}, 12 * RATE, 1.0, 1.0, dsp.dice("test", key))
            loud = np.array([np.sqrt(np.mean(p ** 2)) for p in np.array_split(x, 240)])  # twentieths of a second
            quiet = loud < 0.05 * loud.max()
            self.assertGreater(float(np.mean(quiet)), 0.2, key)
            self.assertTrue(bool(quiet[-20:].all()), key)  # the second a held sound folds over its start
            stirs = loud.reshape(-1, 5).max(axis=1) > 0.05 * loud.max()  # by quarter seconds
            self.assertLessEqual(int(np.sum(np.diff(stirs.astype(int)) == 1)), 9, key)

    def test_what_stirs_is_heard_in_the_shortest_sound(self) -> None:
        self.assertGreater(float(np.abs(render.SOURCES["stirring"]({"pitch": 60, "rate": 0.01}, RATE // 2, 1.0, 1.0, dsp.dice("test"))).max()), 0.1)

    def test_what_stirs_is_as_low_as_it_is_said_to_be(self) -> None:
        low, high = (centre(render.SOURCES["stirring"]({"pitch": hz, "last": 1.0}, 4 * RATE, 1.0, 1.0, dsp.dice("test"))) for hz in (45, 180))
        self.assertLess(low, 0.5 * high)

    def test_a_wide_mouth_is_brighter(self) -> None:
        growl, roar = (centre(render.SOURCES["throat"]({"pitch": 80, "gape": gape}, RATE, 1.0, 1.0, dsp.dice("test"))) for gape in (0.0, 1.0))
        self.assertGreater(roar, 1.3 * growl)

    def test_a_harder_breath_opens_the_tone(self) -> None:
        def high(pipe: str, mark: str) -> float:  # the dB of its power over 1500 Hz; a median would stay on one harmonic
            hz, power = spectrum(np.mean(self.played({"source": "blown", "pipe": pipe, "players": 1}, f"{mark} D3:2", 3.0), axis=1))
            return 10.0 * math.log10(power[hz > 1500.0].sum() / power.sum())
        for pipe in instruments.PIPES:
            self.assertGreater(high(pipe, "ff"), high(pipe, "pp") + 8.0, pipe)

    def test_a_blown_note_keeps_its_colour_beside_a_higher_one(self) -> None:
        for pipe in ("trombone", "bassoon"):
            spec = {"source": "blown", "pipe": pipe, "players": 1, "detune": 0, "loose": 0}
            alone, beside = (spectrum(np.mean(self.played(spec, line, 4.0), axis=1)[int(0.4 * RATE):int(1.8 * RATE)])
                             for line in ("mf D2:2", "mf D2:2 D4:1"))
            for low, high in ((300.0, 700.0), (700.0, 1500.0), (1500.0, 3000.0)):
                shares = [10.0 * math.log10(power[(hz > low) & (hz < high)].sum() / power.sum()) for hz, power in (alone, beside)]
                self.assertAlmostEqual(shares[0], shares[1], delta=2.5, msg=f"{pipe} {low:.0f}")

    def test_the_shortest_notes_still_sound(self) -> None:
        for source in ("trembling", "blown", "pluck"):
            self.assertGreater(np.abs(self.played({"source": source, "players": 1}, "f D3:0.01 r:1", 1.5)).max(), 0.0, source)

    def test_a_layer_a_few_samples_long_is_played(self) -> None:
        for source in ("wind_gaps", "wind_open", "splash", "surge", "hollow", "throat", "drip", "stirring"):
            x = render.SOURCES[source]({"pitch": 90}, 3, 1.0, 1.0, dsp.dice("test"))
            self.assertEqual((len(x), bool(np.isfinite(x).all())), (3, True), source)

    def test_a_clarinet_is_nearly_without_even_harmonics(self) -> None:
        hz, power = spectrum(np.mean(self.played({"source": "blown", "pipe": "clarinet", "players": 1, "vibrato": 0}, "mf D3:3", 4.0), axis=1))
        one_, two, three = (power[np.abs(hz - lines.hz("D3") * k) < 5.0 * k].sum() for k in (1, 2, 3))
        self.assertLess(two, 0.05 * three)
        self.assertLess(two, 0.05 * one_)

    def test_a_trembling_section_never_rests_on_a_note(self) -> None:
        def shivers(source: str) -> float:
            x = np.mean(self.played({"source": source, "players": 1}, "mf D3:2", 3.0), axis=1)[int(0.8 * RATE):int(2.2 * RATE)]
            level = np.sqrt(np.convolve(x * x, np.ones(900) / 900, "valid"))[::200]
            return float(np.std(level) / np.mean(level))
        self.assertGreater(shivers("trembling"), 2.0 * shivers("strings"))

    def test_a_plucked_note_is_soon_gone(self) -> None:
        x = np.abs(np.mean(self.played({"source": "pluck"}, "mf D3:2", 3.0), axis=1))
        self.assertLess(x[2 * RATE:].max(), 0.03 * x.max())

    def test_the_knobs_of_a_blow_turn_it(self) -> None:
        for source in ("impact", "shove", "shot", "lightning"):
            def heard(**knobs: float) -> float:
                make = render.SOURCES[source]
                return float(np.mean([centre(make(knobs, RATE // 2, 1.0, 1.0, dsp.dice("test", k))) for k in range(6)]))
            plain = heard()
            self.assertLess(heard(weight=1.0), plain, f"{source}: weight is deeper")
            self.assertGreater(heard(size=2.0), plain, f"{source}: half the size is higher")

    def test_a_roll_is_many_strokes_and_grows(self) -> None:
        x = self.played({"source": "drum", "pitch": 80, "ring": 0.3}, "p < x:2t ff", 3.5)[int(0.5 * RATE):int(2.5 * RATE)]
        level = np.sqrt(np.convolve(np.mean(x, axis=1) ** 2, np.ones(400) / 400, "same"))
        first, last = level[:RATE], level[RATE:]
        self.assertGreater(float(np.max(last)), 1.5 * float(np.max(first)))
        self.assertGreater(float(np.min(level[2000:-2000])), 0.05 * float(np.max(first)), "no hole between two strokes")

    def test_a_ride_ends_where_it_is_written_to(self) -> None:
        ride = render._ride(score.validate({**SCORE, "ride": [[0, 0], [2, 6]]}, {}))
        self.assertAlmostEqual(ride[len(ride) // 2], 3.0, delta=0.3)
        self.assertGreater(ride[-1], 5.9)

    def test_what_the_checks_know_of_the_engine_is_the_engines(self) -> None:
        self.assertEqual(set(instruments.VOWELS), set(choir.VOWELS))
        self.assertEqual(set(instruments.PIPES), set(blown.PIPES))
        self.assertEqual(set(instruments.BODIES), set(strings.BODIES))
        self.assertEqual(score.RATE, RATE)
        self.assertEqual(set(instruments.REACH), set(instruments.KINDS))
        self.assertEqual(set(render.SOURCES), set(recipe.SOURCES))

    def test_every_instrument_sounds_at_both_ends_of_its_reach(self) -> None:
        for source, reach in instruments.REACH.items():
            curves = {"soft": [[40, 0], [9000, -40]], "loud": [[40, 0], [9000, -20]]} if source == "brass" else {}
            for hz in reach:
                with self.subTest(source, hz=hz):
                    x = self.played({"source": source, "pitch": hz, **curves}, "f x:0.5", 1.5)
                    self.assertTrue(np.all(np.isfinite(x)) and np.any(x))

    def test_an_instruments_gain_is_a_balance_and_the_ride_moves_it(self) -> None:
        def level(**changes: object) -> list[float]:
            data = copy.deepcopy(SCORE)
            data.pop("room")
            data["instruments"]["low"].update(changes.pop("low", {}))
            data["instruments"].pop("keys")
            for section in data["sections"].values():
                section["parts"].pop("keys", None)
            x = render.music(score.validate({**data, "layers": [{"id": "a", "instruments": ["low"]}], **changes}, {}), workers=1)["a"]
            return [10 * math.log10(float(np.mean(half ** 2))) for half in np.array_split(x, 2)]
        plain = level()
        self.assertAlmostEqual(level(low={"gain": -6})[0] - plain[0], -6.0, places=3)
        ridden = level(ride=[[0, 0], [0.99, 0], [1, 6], [1.99, 6]])
        self.assertAlmostEqual(ridden[0] - plain[0], 0.0, delta=0.5)
        self.assertAlmostEqual(ridden[1] - plain[1], 6.0, delta=0.5)


@unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
class BakeTest(unittest.TestCase):
    """The bake of what the engine renders, with an encoder that writes WAV."""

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

    def test_a_track_is_placed_as_one_piece(self) -> None:
        data = copy.deepcopy(SCORE)
        source = sound.read_score(self.write("audio/music/calm/calm.score.json", data), self.root)
        sound.bake_score(source, self.root, fake_encode, say=lambda _: None)
        self.assertEqual(sound.check(self.root), [])
        (entry,) = self.entries("audio/music/calm")
        self.assertTrue(math.isfinite(entry["loudness"]))


if __name__ == "__main__":
    unittest.main()
