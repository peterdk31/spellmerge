# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/sound.py's bake, manifest writer and sheet:  python3 -m unittest discover -s tools

The bake is run on a repository of its own with an encoder that writes no Vorbis, so no test needs
ffmpeg (tools/README.md). What it does with its files is tested on a stand-in for the engine
(`stand_in`), so CI, which has no numpy, runs those too; the tests of how loud a sound is placed render
it, and are skipped there.
"""

import json
import math
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sound  # noqa: E402
import sound_engine  # noqa: E402
from sound_engine import RATE  # noqa: E402
from test_acoustic_golden import HAS_NUMPY  # noqa: E402

BLIP = {"version": 2, "kind": "sfx", "family": "combat", "seconds": 0.05, "variants": 3,
        "vary": {"pitch": 0.02, "seed": 4}, "layers": [{"source": "push", "from": 600, "to": 500}], "notes": "a blip"}
HUM = {"version": 2, "kind": "held", "family": "held", "seconds": 0.5,
       "layers": [{"source": "air", "pitch": 300}], "notes": "a hum"}
TUNE = {"version": 2, "tempo": 120, "beats": 2, "breath": 0.04, "phrase": 2, "notes": "a tune",
        "instruments": {"low": {"source": "drum", "pitch": 80}, "keys": {"source": "piano"}},
        "sections": {"a": {"bars": 2, "parts": {"low": "[x:1]x4", "keys": "r:1 F3:1 A3:2"}}}, "form": ["a"],
        "layers": [{"id": "low_layer", "instruments": ["low"], "notes": "the drum"},
                   {"id": "top_layer", "instruments": ["keys"], "notes": "the piano"}]}


def fake_encode(samples: object) -> bytes:
    return b"ogg " + sound.pcm16(samples)


def stand_in(test: unittest.TestCase) -> None:
    """For this test nothing is rendered: a variant's or a layer's samples are the bytes of what the engine
    would be handed for it, so they change when, and only when, that does."""
    def said(*what: object) -> bytes:
        return json.dumps(what, sort_keys=True, default=repr).encode("utf-8")

    def recipe(_: sound.Recipe, data: dict, family: sound.Family) -> list[tuple[bytes, float, float]]:
        count = 1 if data["kind"] == "held" else data.get("variants", family.variants)
        return [(said(data, i), family.loudness, family.peak - 1.0) for i in range(1, count + 1)]

    def score(_: sound.Score, data: dict, family: sound.Family) -> list[tuple[str, bytes, float, float]]:
        return [(layer["id"], said(data, layer["id"]), family.loudness, family.peak - 1.0) for layer in data["layers"]]
    for name, instead in (("render_placed", recipe), ("render_score_placed", score), ("pcm16", bytes)):
        patcher = mock.patch.object(sound, name, instead)
        patcher.start()
        test.addCleanup(patcher.stop)


class Repository(unittest.TestCase):
    """A repository of its own to bake in."""

    def setUp(self) -> None:
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root, True)
        (self.root / "docs").mkdir()
        shutil.copy(sound.ROOT / sound.STYLE, self.root / sound.STYLE)
        self.said: list[str] = []

    def write(self, recipe: dict, sound_id: str = "blip", top: str = "audio/sfx") -> sound.Recipe:
        path = self.root / top / sound_id / f"{sound_id}.sound.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(recipe), encoding="utf-8")
        return sound.read_recipe(path.relative_to(self.root), self.root)

    def write_score(self, data: dict, track: str = "tune") -> sound.Score:
        path = self.root / "audio/music" / track / f"{track}.score.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(data), encoding="utf-8")
        return sound.read_score(path.relative_to(self.root), self.root)

    def bake(self, source: sound.Source) -> list[Path]:
        run = sound.bake_score if isinstance(source, sound.Score) else sound.bake
        return run(source, self.root, fake_encode, say=self.said.append)

    def entries(self, folder: str) -> dict[str, dict]:
        data = json.loads((self.root / folder / "assets.json").read_text(encoding="utf-8"))
        return {e["path"]: e for e in data["assets"]}


class BakeTest(Repository):
    """What a bake does with its files."""

    def setUp(self) -> None:
        super().setUp()
        stand_in(self)

    def test_a_one_shot_writes_its_variants_randomizer_and_manifest(self) -> None:
        written = self.bake(self.write(BLIP))
        folder = "audio/sfx/blip"
        self.assertEqual({p.as_posix() for p in written},
                         {f"{folder}/variants/{i}.ogg" for i in (1, 2, 3)} | {f"{folder}/assets.json", f"{folder}/blip.tres"})
        tres = (self.root / folder / "blip.tres").read_text(encoding="utf-8")
        self.assertIn('[gd_resource type="AudioStreamRandomizer" load_steps=4 format=3]', tres)
        self.assertIn(f'path="res://{folder}/variants/3.ogg" id="3"', tres)
        self.assertIn("random_pitch = 1.04", tres, "combat's ±4%, as a scale")
        self.assertIn("random_volume_offset_db = 1.5", tres)
        self.assertIn("streams_count = 3", tres)
        self.assertIn('stream_2/stream = ExtResource("3")', tres)
        entry = self.entries(folder)[f"{folder}/variants/2.ogg"]
        self.assertEqual({k: entry[k] for k in ("origin", "author", "license", "tier", "prompt")},
                         {"origin": "ai", "author": "Claude", "license": "CC-BY-SA-4.0", "tier": "good",
                          "prompt": f"{folder}/blip.sound.json"})
        self.assertEqual(entry["tool"], sound_engine.TOOL)
        self.assertTrue(entry["recipe_hash"].startswith("sha256:"))
        self.assertEqual((entry["loudness"], entry["peak"]), (-26.0, -4.0))
        self.assertFalse((self.root / folder / "variants/1.ogg.import").exists(), "Godot writes a one-shot's .import")

    def test_a_rebake_with_the_same_audio_writes_nothing(self) -> None:
        recipe = self.write(BLIP)
        self.bake(recipe)
        self.assertEqual(self.bake(recipe), [])

    def test_a_held_sound_is_one_looping_file(self) -> None:
        written = self.bake(self.write(HUM, "hum"))
        folder = "audio/sfx/hum"
        self.assertEqual({p.as_posix() for p in written}, {f"{folder}/hum.ogg", f"{folder}/hum.ogg.import", f"{folder}/assets.json"})
        self.assertIn("loop=true", (self.root / folder / "hum.ogg.import").read_text(encoding="utf-8"))
        self.assertFalse((self.root / folder / "hum.tres").exists())
        godot_own = '[remap]\nimporter="oggvorbisstr"\nuid="uid://x"\n[params]\nloop=true\nloop_offset=0\n'
        (self.root / folder / "hum.ogg.import").write_text(godot_own, encoding="utf-8")
        self.write(dict(HUM, seconds=0.6), "hum")
        self.bake(sound.read_recipe(Path(f"{folder}/hum.sound.json"), self.root))
        self.assertEqual((self.root / folder / "hum.ogg.import").read_text(encoding="utf-8"), godot_own,
                         "an existing .import is never rewritten")

    def test_a_promoted_sound_keeps_final_until_its_audio_changes(self) -> None:
        recipe = self.write(BLIP)
        self.bake(recipe)
        path = self.root / "audio/sfx/blip/assets.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        for entry in data["assets"]:
            entry["tier"] = "final"
        path.write_text(json.dumps(data), encoding="utf-8")
        self.bake(recipe)
        self.assertEqual({e["tier"] for e in self.entries("audio/sfx/blip").values()}, {"final"})
        self.bake(self.write(dict(BLIP, seconds=0.06)))
        self.assertEqual({e["tier"] for e in self.entries("audio/sfx/blip").values()}, {"good"})
        self.assertTrue(any("back to tier good" in s for s in self.said))

    def test_fewer_variants_remove_the_extra_files_and_entries(self) -> None:
        self.bake(self.write(BLIP))
        extra = self.root / "audio/sfx/blip/variants/3.ogg"
        Path(str(extra) + ".import").write_text("x", encoding="utf-8")
        self.bake(self.write(dict(BLIP, variants=2)))
        self.assertFalse(extra.exists())
        self.assertFalse(Path(str(extra) + ".import").exists())
        self.assertEqual(set(self.entries("audio/sfx/blip")), {f"audio/sfx/blip/variants/{i}.ogg" for i in (1, 2)})
        self.assertIn("streams_count = 2", (self.root / "audio/sfx/blip/blip.tres").read_text(encoding="utf-8"))

    def test_a_hand_written_entry_in_the_folder_is_kept(self) -> None:
        recipe = self.write(BLIP)
        self.bake(recipe)
        (self.root / "audio/sfx/blip/extra.ogg").write_bytes(b"x")
        path = self.root / "audio/sfx/blip/assets.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        data["assets"].append({"path": "audio/sfx/blip/extra.ogg", "origin": "human", "author": "A", "license": "CC0-1.0"})
        path.write_text(json.dumps(data), encoding="utf-8")
        self.bake(self.write(dict(BLIP, seconds=0.06)))
        self.assertEqual(self.entries("audio/sfx/blip")["audio/sfx/blip/extra.ogg"]["origin"], "human")

    def test_a_content_items_sound_bakes_in_its_folder(self) -> None:
        self.bake(self.write(BLIP, "zap", "content/spells/zap/sounds"))
        self.assertTrue((self.root / "content/spells/zap/sounds/zap/variants/1.ogg").is_file())
        self.assertIn("content/spells/zap/sounds/zap/variants/1.ogg", self.entries("content/spells/zap/sounds/zap"))
        self.assertEqual(sound.check(self.root), [])

    def test_variants_default_to_the_familys_count(self) -> None:
        recipe = dict(BLIP)
        del recipe["variants"]
        self.bake(self.write(recipe))
        self.assertEqual(len(self.entries("audio/sfx/blip")), 4, "combat's four")

    def test_another_encoder_rewrites_nothing_and_demotes_nothing(self) -> None:
        recipe = self.write(BLIP)
        self.bake(recipe)
        path = self.root / "audio/sfx/blip/assets.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        for entry in data["assets"]:
            entry["tier"] = "final"
        path.write_text(json.dumps(data), encoding="utf-8")
        written = sound.bake(recipe, self.root, lambda samples: b"other encoder " + sound.pcm16(samples),
                             say=self.said.append)
        self.assertNotIn(Path("audio/sfx/blip/variants/1.ogg"), written)
        self.assertEqual({e["tier"] for e in self.entries("audio/sfx/blip").values()}, {"final"})

    def test_the_manifest_is_tab_indented_like_the_others(self) -> None:
        self.bake(self.write(BLIP))
        self.assertTrue((self.root / "audio/sfx/blip/assets.json").read_text(encoding="utf-8").startswith('{\n\t"assets"'))

    def test_a_recipe_outside_the_repository_is_not_baked(self) -> None:
        outside = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, outside, True)
        (outside / "blip").mkdir()
        (outside / "blip/blip.sound.json").write_text(json.dumps(BLIP), encoding="utf-8")
        with self.assertRaises(sound.BakeError):
            self.bake(sound.read_recipe(outside / "blip/blip.sound.json", self.root))

    def test_a_kind_and_its_family_agree(self) -> None:
        with self.assertRaises(sound.BakeError):
            self.bake(self.write(dict(BLIP, family="held")))
        with self.assertRaises(sound.BakeError):
            self.bake(self.write(dict(BLIP, family="music")))
        with self.assertRaises(sound.BakeError):
            self.bake(self.write(dict(BLIP, family="loud")))

    def test_without_ffmpeg_the_bake_says_what_to_install(self) -> None:
        with mock.patch.object(sound.shutil, "which", return_value=None):
            with self.assertRaises(sound.BakeError) as caught:
                sound.ffmpeg_encode([0.0] * 10)
        self.assertIn("ffmpeg", str(caught.exception))
        self.assertIn("libvorbis", str(caught.exception))


class BakeScoreTest(Repository):
    """The same for a score."""

    def setUp(self) -> None:
        super().setUp()
        stand_in(self)

    def test_a_score_bakes_a_loop_a_layer_and_its_manifest(self) -> None:
        written = {p.as_posix() for p in self.bake(self.write_score(TUNE))}
        folder = "audio/music/tune"
        self.assertEqual(written, {f"{folder}/{i}.ogg" for i in ("low_layer", "top_layer")}
                         | {f"{folder}/{i}.ogg.import" for i in ("low_layer", "top_layer")} | {f"{folder}/assets.json"})
        self.assertIn("loop=true", (self.root / folder / "low_layer.ogg.import").read_text(encoding="utf-8"))
        entry = self.entries(folder)[f"{folder}/top_layer.ogg"]
        self.assertEqual({k: entry[k] for k in ("origin", "tier", "tool", "prompt")},
                         {"origin": "ai", "tier": "good", "tool": sound_engine.TOOL, "prompt": f"{folder}/tune.score.json"})
        self.assertEqual(sound.check(self.root), [])
        self.assertEqual(self.bake(self.write_score(TUNE)), [], "a rebake with the same audio writes nothing")

    def test_a_changed_score_is_stale_until_it_is_baked(self) -> None:
        self.bake(self.write_score(TUNE))
        self.write_score(dict(TUNE, tempo=200))
        problems = sound.check(self.root)
        self.assertEqual(len(problems), 2)
        self.assertIn("stale", problems[0])
        self.assertIn("tools/sound.py bake audio/music/tune/tune.score.json", problems[0])

    def test_a_changed_patch_makes_its_score_stale(self) -> None:
        patch = self.root / "audio/patches/tom.patch.json"
        patch.parent.mkdir(parents=True)
        tom = {"version": 2, "layer": {"source": "drum", "pitch": 80}, "notes": "a tom"}
        patch.write_text(json.dumps(tom), encoding="utf-8")
        self.bake(self.write_score(dict(TUNE, instruments={**TUNE["instruments"], "low": {"patch": "tom"}})))
        self.assertEqual(sound.check(self.root), [])
        patch.write_text(json.dumps({**tom, "layer": {"source": "drum", "pitch": 90}}), encoding="utf-8")
        self.assertIn("stale", "\n".join(sound.check(self.root)))

    def test_a_layer_the_score_no_longer_has_is_named_and_removed(self) -> None:
        self.bake(self.write_score(TUNE))
        one = dict(TUNE, layers=[dict(TUNE["layers"][0], instruments=["low", "keys"])])
        self.write_score(one)
        self.assertIn("audio/music/tune/top_layer.ogg: no recipe or score makes it", "\n".join(sound.check(self.root)))
        self.bake(self.write_score(one))
        self.assertFalse((self.root / "audio/music/tune/top_layer.ogg").exists())
        self.assertFalse((self.root / "audio/music/tune/top_layer.ogg.import").exists())
        self.assertEqual(sound.check(self.root), [])

    def test_a_score_outside_a_folder_of_its_own_is_refused(self) -> None:
        path = self.root / "audio/music/tune.score.json"
        path.parent.mkdir(parents=True)
        path.write_text(json.dumps(TUNE), encoding="utf-8")
        with self.assertRaises(sound.BakeError):
            sound.read_score(path.relative_to(self.root), self.root)

    def test_a_score_is_found_by_its_track_a_layer_or_music(self) -> None:
        self.write_score(TUNE)
        for name in ("tune", "top_layer", "music"):
            self.assertEqual([s.id for s in sound.resolve([name], self.root)], ["tune"], name)


@unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
class PlaceTest(Repository):
    """How loud a bake places what the engine renders, and what it refuses."""

    def samples(self, *each: list[float]) -> object:
        """For this test the engine renders these, a variant each."""
        import numpy
        return mock.patch.object(sound_engine, "sound", side_effect=lambda data, i: numpy.array(each[i - 1]))

    def test_every_variant_is_on_its_familys_target(self) -> None:
        self.bake(self.write(BLIP))
        for entry in self.entries("audio/sfx/blip").values():
            self.assertAlmostEqual(entry["loudness"], -26.0, delta=sound.WINDOW)
            self.assertLessEqual(entry["peak"], -4.0)

    def test_gain_places_the_level_off_the_target(self) -> None:
        self.bake(self.write(dict(BLIP, gain=-3, notes="a blip, quieter: it is heard under every step")))
        for entry in self.entries("audio/sfx/blip").values():
            self.assertAlmostEqual(entry["loudness"], -29.0, delta=sound.WINDOW)

    def test_a_peak_over_the_familys_limit_fails(self) -> None:
        with self.samples([0.0] * 9000 + [1.0] + [0.0] * 9000), self.assertRaises(sound.BakeError) as caught:
            self.bake(self.write(dict(BLIP, variants=1)))
        self.assertIn("true peak", str(caught.exception))
        self.assertIn("audio/sfx/blip/blip.sound.json variant 1", str(caught.exception))

    def test_a_variant_unlike_the_others_fails(self) -> None:
        tone = [math.sin(2.0 * math.pi * 200.0 * i / RATE) for i in range(RATE // 2)]
        with self.samples(tone, [0.25 * v for v in tone]), self.assertRaises(sound.BakeError) as caught:
            self.bake(self.write(dict(BLIP, variants=2)))
        self.assertIn("LU from the others", str(caught.exception))

    def test_a_one_shot_that_does_not_end_at_silence_fails(self) -> None:
        with self.samples([math.cos(2.0 * math.pi * 200.0 * i / RATE) for i in range(RATE // 2)]), \
                self.assertRaises(sound.BakeError) as caught:
            self.bake(self.write(dict(BLIP, variants=1)))
        self.assertIn("a click", str(caught.exception))

    def test_a_silent_sound_fails(self) -> None:
        with self.samples([0.0] * RATE), self.assertRaises(sound.BakeError) as caught:
            self.bake(self.write(dict(BLIP, variants=1)))
        self.assertIn("silent", str(caught.exception))

    def test_a_short_loop_is_measured_as_it_plays(self) -> None:
        import numpy
        recipe = self.write(dict(HUM, seconds=0.1), "hum")  # a quarter of what the meter hears at once
        data, family = sound.checked(recipe, {}, sound.families(self.root))
        ((samples, level, _),) = sound.render_placed(recipe, data, family)
        self.assertAlmostEqual(level, -24.0, delta=0.05)
        self.assertAlmostEqual(sound.sound_meter.integrated(numpy.tile(samples, 40).tolist(), RATE), -24.0, delta=0.5,
                               msg="looped round, it is on its target")

    def test_a_scores_layers_together_are_on_the_music_target_and_keep_their_balance(self) -> None:
        import numpy
        score = self.write_score(TUNE)
        data, family = sound.checked_score(score, {}, sound.families(self.root))
        raw = sound_engine.music(data)
        with mock.patch.object(sound_engine, "music", return_value=raw):
            placed = {layer: x for layer, x, _, _ in sound.render_score_placed(score, data, family)}
        self.assertAlmostEqual(family.level_of(placed["low_layer"] + placed["top_layer"], loop=True), family.loudness, delta=0.05)
        by = {layer: numpy.std(placed[layer]) / numpy.std(raw[layer]) for layer in raw}
        self.assertAlmostEqual(by["low_layer"], by["top_layer"])
        # 20 LU louder it peaks over the limit already with its first layer, which is named.
        with mock.patch.object(sound_engine, "music", return_value=raw), self.assertRaises(sound.BakeError) as caught:
            sound.render_score_placed(score, dict(data, gain=20), family)
        self.assertIn("its first layer peak", str(caught.exception))


class FamiliesTest(Repository):
    def test_the_families_are_read_from_the_style_guide(self) -> None:
        fams = sound.families()
        self.assertEqual(set(fams), {"combat", "big", "boss", "held", "ambience", "ui", "music"})
        self.assertEqual(fams["combat"], sound.Family("combat", -26.0, "momentary", -3.0, 4, 0.04, 1.5))
        self.assertEqual(fams["held"], sound.Family("held", -24.0, "integrated", -6.0, 1, 0.0, 0.0))
        self.assertEqual(fams["ui"].pitch, 0.02)
        self.assertEqual(fams["ui"].volume, 0.0)

    def test_a_family_row_that_does_not_read_is_named(self) -> None:
        style = self.root / sound.STYLE
        text = style.read_text(encoding="utf-8")
        row = next(line for line in text.splitlines() if line.startswith("| `combat`"))
        for bad in (row.rsplit("|", 2)[0] + "|", row + " -10 LU |"):  # a column left out, one too many
            style.write_text(text.replace(row, bad), encoding="utf-8")
            with self.assertRaises(ValueError) as caught:
                sound.families(self.root)
            self.assertIn("`combat`", str(caught.exception))


class SheetTest(unittest.TestCase):
    def test_the_sheet_plays_each_variant_then_four_at_once_then_all(self) -> None:
        a = [[0.1] * 100, [0.2] * 100]
        b = [[0.3] * 50]
        out = sound.sheet_timeline([("a", a), ("b", b)])
        gap = round(sound.GAP * RATE)
        crowd = round(sound.CROWD[-1] * RATE)
        expected = (100 + gap) * 2 + (crowd + 100) + 2 * gap + (50 + gap) + (crowd + 50) + 2 * gap + 100 + gap
        self.assertEqual(len(out), expected)
        self.assertEqual(out[0], 0.1)
        self.assertEqual(out[100 + gap], 0.2)
        self.assertLessEqual(max(abs(v) for v in out), 0.99, "never clips")

    def test_the_sheet_plays_each_of_a_tracks_intensities_round_twice(self) -> None:
        timeline = sound.music_timeline([[0.1] * 100, [0.2] * 100])
        gap = round(sound.GAP * RATE)
        self.assertEqual(len(timeline), 2 * (200 + gap))
        self.assertAlmostEqual(timeline[0], 0.1)
        self.assertAlmostEqual(timeline[200 + gap], 0.3)

    def test_the_sheet_is_never_written_in_the_repository(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            recipe = Path(tmp) / "blip/blip.sound.json"
            recipe.parent.mkdir()
            recipe.write_text(json.dumps(BLIP), encoding="utf-8")
            with mock.patch.object(sound, "sheet") as sheet, mock.patch("sys.stderr"):
                self.assertEqual(sound.main(["sheet", str(recipe), "--out", str(sound.ROOT / "build/sheet")]), 1)
                sheet.assert_not_called()
            with mock.patch.object(sound, "sheet", return_value=[]) as sheet:
                self.assertEqual(sound.main(["sheet", str(recipe), "--out", str(Path(tmp) / "out")]), 0)
                sheet.assert_called_once()

    @unittest.skipUnless(HAS_NUMPY and shutil.which("ffmpeg"), "the sheet needs numpy and ffmpeg")
    def test_the_sheet_writes_its_ogg_and_mp4(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            recipe = Path(tmp) / "blip/blip.sound.json"
            recipe.parent.mkdir()
            recipe.write_text(json.dumps(BLIP), encoding="utf-8")
            found = sound.sheet([sound.read_recipe(recipe)] * 2, Path(tmp) / "out")
            self.assertEqual([p.name for p in found], ["sheet.ogg", "sheet.mp4"])
            self.assertTrue(all(p.stat().st_size > 1000 for p in found))
            self.assertEqual(sorted(p.name for p in (Path(tmp) / "out").iterdir()), ["sheet.mp4", "sheet.ogg"])


if __name__ == "__main__":
    unittest.main()
