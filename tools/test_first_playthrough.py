# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/first_playthrough.py and its tables:  python3 -m unittest discover -s tools -p 'test_*.py'"""

import contextlib
import io
import json
import shutil
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import first_playthrough as bench  # noqa: E402
import first_playthrough_tables as tables  # noqa: E402


def line(save: int, run: int, depth: int, **more: object) -> dict:
    return {"save": save, "run_number": run, "depth": depth, "seconds": 120.0, "dust": 8, "heartwood": 0, "hits": 10, "folk": [], "ended_in": {"kind": "boss"}, "ended_by": "old_broom", "hurt_by": [["old_broom", 100]],
            "news": [[30.0, "card", "fire"]], "rooms": [[0.0, 0, "start", "a", 1.0, 0, 0], [60.0, 1, "shop", "b", 0.5, 12, 0]], "outcome": "lost", "beaten": [],
            "toll": [{"lost": 0.0, "mended": 0.0, "by": {}}, {"lost": 50.0, "mended": 0.0, "by": {"old_broom": 50.0}}], "bought": [["tome", "might", 15, ""]], "held": {"coins": 5, "staffs": [{"cards": ["bolt"], "slots": 6, "shows": 7.0}]}, **more}


class BenchTest(unittest.TestCase):
    def setUp(self) -> None:
        self.out = Path(tempfile.mkdtemp())
        (self.out / "logs").mkdir()
        self.addCleanup(shutil.rmtree, self.out, True)

    def game(self, runs: int, code: int = 0) -> str:
        """A stand-in for Godot that tells `runs` runs in its user folder."""
        path = self.out / "game.sh"
        path.write_text(f"#!/bin/sh\nfor run in $(seq {runs}); do echo \"{{\\\"save\\\": 3, \\\"run_number\\\": $run}}\" >> \"$XDG_DATA_HOME/{bench.LINES}\"; done\nexit {code}\n")
        path.chmod(0o755)
        return str(path)

    def test_saves(self) -> None:
        self.assertEqual(bench.saves_of("1-3,7"), [1, 2, 3, 7])

    def test_what_is_played_is_not_played_again_and_a_deeper_save_adds_only_its_new_runs(self) -> None:
        self.assertEqual(bench.missing(self.out, "novice", [3, 4], 2), [3, 4])
        self.assertEqual(bench.play_save(self.game(2), self.out, "novice", 3, 2, threading.Lock()), "")
        self.assertEqual(bench.missing(self.out, "novice", [3, 4], 2), [4])
        self.assertEqual(bench.missing(self.out, "novice", [3], 4), [3])
        self.assertEqual(bench.play_save(self.game(4), self.out, "novice", 3, 4, threading.Lock()), "")
        self.assertEqual([found["run_number"] for found in bench.read_lines(self.out / "novice.jsonl")], [1, 2, 3, 4])

    def test_first_runs_are_told_and_set_against_an_earlier_folder(self) -> None:
        (self.out / "novice.jsonl").write_text(json.dumps(line(3, 1, 4)) + "\n")
        path = self.out / "game.sh"
        path.write_text(f"#!/bin/sh\nfor word in \"$@\"; do case $word in --save=*) save=${{word#--save=}};; esac; done\necho '{json.dumps(line(0, 1, 6))}' | sed \"s/\\\"save\\\": 0/\\\"save\\\": $save/\" > \"$XDG_DATA_HOME/{bench.LINES}\"\n")
        path.chmod(0o755)
        told = io.StringIO()
        with contextlib.redirect_stdout(told), mock.patch.object(sys, "argv", ["bench", "first", "3", "--godot", str(path), "--out", str(self.out / "new"), "--against", str(self.out)]):
            self.assertEqual(bench.main(), 0)
        self.assertIn("3 saves: 6.0 (6.0 to 6.0)", told.getvalue())
        self.assertIn("1 saves in both: 2.0 (2.0 to 2.0)", told.getvalue())

    def test_a_folder_with_nothing_to_set_against_is_told_before_playing(self) -> None:
        with contextlib.redirect_stdout(io.StringIO()), mock.patch.object(sys, "argv", ["bench", "first", "3", "--against", str(self.out / "none")]):
            self.assertEqual(bench.main(), 1)

    def test_a_save_that_broke_off_is_told_and_not_counted(self) -> None:
        self.assertIn("exit 1", bench.play_save(self.game(2, 1), self.out, "novice", 3, 2, threading.Lock()))
        self.assertIn("1 of 2 runs", bench.play_save(self.game(1), self.out, "novice", 3, 2, threading.Lock()))
        self.assertEqual(bench.missing(self.out, "novice", [3], 2), [3])


class TablesTest(unittest.TestCase):
    def test_a_spread_holds_its_mean(self) -> None:
        mean, low, high = tables.spread([1.0, 2.0, 3.0, 6.0])
        self.assertEqual(mean, 3.0)
        self.assertTrue(1.0 <= low < mean < high <= 6.0)

    def test_arms_are_compared_save_by_save(self) -> None:
        one = [line(1, 1, 5), line(1, 2, 7), line(2, 1, 4), line(9, 1, 50)]
        other = [line(1, 1, 3), line(2, 1, 4)]
        self.assertEqual(tables.paired(one, other, tables.depth), [3.0, 0.0])

    def test_the_climb_is_a_slope_a_save(self) -> None:
        self.assertEqual(tables.climb([line(1, 1, 2), line(1, 2, 4), line(1, 3, 6), line(2, 1, 3)]), [2.0])

    def test_the_longest_stretch_counts_the_run_s_start_and_end(self) -> None:
        self.assertEqual(tables.longest_gap(line(1, 1, 2)), 90.0)

    def test_the_report_tells_every_part(self) -> None:
        runs = [line(save, run, save + run) for save in (1, 2) for run in (1, 2)]
        told = tables.report({"novice": runs, "never": runs, "marksman": runs})
        for part in ("Run by run", "never spending", "marksman", "tome: might", "old_broom", "1.0 of 6.0", "shop"):
            self.assertIn(part, told)

    def test_whole_saves_tell_when_a_folk_was_first_freed(self) -> None:
        runs = [line(1, 1, 2), line(1, 2, 4), line(2, 1, 2), line(2, 2, 2)]
        told = tables.whole_saves({"novice": runs, "cages": [*runs[:1], line(1, 2, 8, folk=["scribe"]), *runs[2:]], "once": runs[:1]})
        self.assertIn("1 of 2 (run 2)", told)
        self.assertNotIn("once", told)

    def test_the_curves_tell_each_run_and_when_the_first_boss_first_fell(self) -> None:
        runs = [line(1, 1, 2), line(1, 2, 4), line(2, 1, 2), line(2, 2, 2)]
        better = [line(1, 1, 4), line(1, 2, 12, beaten=["old_broom"]), line(2, 1, 4), line(2, 2, 6)]
        told = tables.curves({"novice": runs, "early": better, "once": runs[:1]})
        self.assertIn("| early | 4.0 | 9.0 |", told)
        self.assertIn("| 6.0 (4.0 to 8.0) | 1 of 2 (run 2) |", told)
        self.assertNotIn("once", told)

    def test_lines_are_read_by_arm(self) -> None:
        folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, folder, True)
        (folder / "novice.jsonl").write_text(json.dumps(line(1, 1, 2)) + "\n")
        self.assertEqual(tables.read(folder), {"novice": [line(1, 1, 2)]})


if __name__ == "__main__":
    unittest.main()
