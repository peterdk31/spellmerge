# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/sound_fixtures.py (the sound room's fixtures):
python3 -m unittest discover -s tools
"""

import copy
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sound  # noqa: E402
import sound_fixtures  # noqa: E402
from test_sound_bake import fake_encode, stand_in  # noqa: E402


class FixturesTest(unittest.TestCase):
    def test_every_fixture_is_baked_from_its_recipe_now(self) -> None:
        problems = sound_fixtures.check()
        self.assertEqual(problems, [], "\n".join(problems))

    def test_the_tracks_layers_are_of_one_length(self) -> None:
        lengths = {recipe["seconds"] for name, recipe in sound_fixtures.FIXTURES.items() if name.startswith("room_track_")}
        self.assertEqual(len(lengths), 1, f"the layers differ in length: {lengths}")


class CheckTest(unittest.TestCase):
    """The check on a repository of its own, baked with a stand-in encoder and engine (no ffmpeg, no numpy)."""

    def setUp(self) -> None:
        stand_in(self)
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root, True)
        (self.root / "docs").mkdir()
        shutil.copy(sound.ROOT / sound.STYLE, self.root / sound.STYLE)
        one = {"room_hum": sound_fixtures.FIXTURES["room_hum"]}
        patcher = mock.patch.dict(sound_fixtures.FIXTURES, one, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        sound_fixtures.bake(self.root, fake_encode, lambda _: None)

    def test_a_fresh_bake_names_its_recipe_and_is_up_to_date(self) -> None:
        self.assertEqual(sound_fixtures.check(self.root), [])
        entries = sound.read_json(self.root / sound_fixtures.FOLDER / "room_hum/assets.json")["assets"]
        self.assertEqual({e["prompt"] for e in entries}, {"tools/sound_fixtures.py FIXTURES['room_hum']"})

    def test_a_changed_recipe_is_stale(self) -> None:
        changed = copy.deepcopy(sound_fixtures.FIXTURES["room_hum"])
        changed["seconds"] = 1.5
        sound_fixtures.FIXTURES["room_hum"] = changed
        problems = sound_fixtures.check(self.root)
        self.assertTrue(any("older" in p for p in problems), problems)

    def test_a_second_bake_writes_nothing(self) -> None:
        self.assertEqual(sound_fixtures.bake(self.root, fake_encode, lambda _: None), [])

    def test_a_held_fixture_without_its_import_is_named(self) -> None:
        (self.root / sound_fixtures.FOLDER / "room_hum/room_hum.ogg.import").unlink()
        problems = sound_fixtures.check(self.root)
        self.assertTrue(any(".import: missing" in p for p in problems), problems)

    def test_a_folder_no_fixture_names_is_named(self) -> None:
        (self.root / sound_fixtures.FOLDER / "room_gone").mkdir()
        problems = sound_fixtures.check(self.root)
        self.assertTrue(any("room_gone" in p for p in problems), problems)

    def test_a_missing_file_is_named(self) -> None:
        (self.root / sound_fixtures.FOLDER / "room_hum/room_hum.ogg").unlink()
        problems = sound_fixtures.check(self.root)
        self.assertTrue(any("missing" in p for p in problems), problems)


if __name__ == "__main__":
    unittest.main()
