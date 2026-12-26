# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""tools/web_budget.py: a row's frames read into a cost, and the cost held against its budget."""

import io
import json
import os
import sys
import time
import unittest
from contextlib import redirect_stdout
from dataclasses import replace
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import web_budget  # noqa: E402
import web_profile  # noqa: E402
from web_budget import Cost, Played  # noqa: E402

websmoke = web_budget.websmoke

BUDGET: Cost = Cost(12.0, 20.0, 5.0, 50.0, 30.0)
REPO: Path = Path(__file__).resolve().parent.parent
FRAMES: int = 600
BOTS: str = "BENCH: stress row bots thinking (us by drawn frame): " + " ".join(["2000"] * FRAMES)
## A row's lines as the benchmark writes them.
PLAYED: list = [("error", "Error while registering service worker"), web_budget.READY,
                "BENCH: biome frames row measuring", "BENCH: biome frames row frame: avg 10 ms",
                     ("error", "WARNING: a mote source gives off nothing"), "BENCH: stress row tick parts (ms a tick over 780 ticks, total 4.303): Flow.Flow 0.909", BOTS, "Spellmerge benchmark\nNote: Speed is the game's time a second of real time.\n",
                "BENCHMARK DONE: 1 scenarios"]


class FakeChrome:
    """A browser whose page writes `lines` (a line, its type and the line, or None: an exception) and counted `seen`."""

    lines: list = []
    seen: dict = {}

    def __init__(self, binary: str, profile: str) -> None:
        self.events = [{"method": "Runtime.exceptionThrown", "params": {}} if each is None else self._line(*(each if isinstance(each, tuple) else ("log", each)))
                       for each in self.lines]

    def _line(self, kind: str, line: str) -> dict:
        return {"method": "Runtime.consoleAPICalled", "params": {"type": kind, "args": [{"value": line}]}}

    def send(self, method: str, params: dict | None = None, session: str | None = None) -> dict:
        if method == "Runtime.evaluate":
            return {"result": {"value": json.dumps(self.seen)}}
        return {"targetId": "t", "sessionId": "s"}

    def poll(self, deadline: float) -> dict | None:
        return self.events.pop(0) if self.events else None

    def close(self) -> None:
        pass


class LumpedChrome(websmoke.Chrome):
    """The real client on a pipe whose browser writes its messages at once, then only answers what it is asked."""

    def __init__(self, messages: list[dict]) -> None:
        self._from_chrome, self._browser = os.pipe()
        self._buf = b""
        self._next_id = 0
        self.events = []
        self.say(messages)

    def say(self, messages: list[dict]) -> None:
        os.write(self._browser, b"".join(json.dumps(each).encode() + b"\0" for each in messages))

    def send(self, method: str, params: dict | None = None, session: str | None = None) -> dict:
        self._to_chrome = os.open(os.devnull, os.O_WRONLY)
        self.say([{"id": self._next_id + 1, "result": {}}])
        try:
            return super().send(method, params, session)
        finally:
            os.close(self._to_chrome)


class NextEventTest(unittest.TestCase):
    def test_lines_read_together_are_all_heard(self) -> None:
        chrome = LumpedChrome([{"method": name} for name in ("table", "done", "after")])
        with mock.patch.object(web_profile, "QUIET_SECONDS", 0.05):
            heard = [web_profile.next_event(chrome, time.monotonic() + 5.0) for _ in range(3)]
            self.assertEqual([each["method"] for each in heard if each], ["table", "done", "after"])
            self.assertIsNone(web_profile.next_event(chrome, time.monotonic() + 0.1), "and it ends at the deadline")


class WebBudgetTest(unittest.TestCase):
    def test_a_cost_is_the_frames_median_their_p95_and_the_draws_a_frame(self) -> None:
        frames = [30.0] * 10 + [10.0] * 90
        self.assertEqual(web_budget.played(frames, [0] * 100, 4200, 5.0), Played(Cost(10.0, 30.0, 5.0, 42.0, 40.0 / 3.0), 0.0))

    def test_the_bots_thinking_is_taken_out_of_the_frame_it_was_in(self) -> None:
        # The late frames are the bots': without them every frame is the game's 10 ms. Taken a frame off, half would be 30.
        self.assertEqual(web_budget.played([30.0, 10.0] * 50, [20000, 0] * 50, 4200, 5.0), Played(Cost(10.0, 10.0, 5.0, 42.0, 10.0), 10.0))

    def test_the_worst_second_is_the_highest_mean_of_sixty_frames_in_a_row(self) -> None:
        blow = [10.0] * 200 + [40.0] * 60 + [10.0] * 200
        self.assertEqual(web_budget.worst_second(blow), 40.0)
        self.assertEqual(web_budget.worst_second([10.0, 20.0]), 15.0)

    def test_the_runs_median_is_each_figures_own(self) -> None:
        runs = [Cost(10.0, 30.0, 6.0, 40.0), Cost(12.0, 20.0, 5.0, 44.0), Cost(50.0, 25.0, 4.0, 42.0)]
        self.assertEqual(web_budget.median_cost(runs), Cost(12.0, 25.0, 5.0, 42.0))

    def test_each_figure_past_its_budget_is_named(self) -> None:
        with mock.patch.dict(web_budget.BUDGETS, {"row": BUDGET}):
            self.assertTrue(web_budget.report("row", [Played(BUDGET, 0.0)])[1])
            for figure in ("median_ms", "p95_ms", "tick_ms", "draws", "worst_second_ms"):
                line, holds = web_budget.report("row", [Played(replace(BUDGET, **{figure: 1000.0}), 0.0)])
                self.assertFalse(holds)
                self.assertIn(f"OVER ({figure})", line)

    def test_a_row_with_no_budget_is_told_and_holds(self) -> None:
        line, holds = web_budget.report("another", [Played(Cost(1.0, 2.0, 3.0, 4.0), 0.0)])
        self.assertTrue(holds)
        self.assertIn("no budget", line)

    def test_the_budgets_rows_are_the_benchmarks(self) -> None:
        rows = (REPO / "bench" / "play_frames_runner.gd").read_text()
        for row in web_budget.BUDGETS:
            # Made where it is named, or from the castle halls' list of labels (`CASTLE_HALLS`).
            self.assertRegex(rows, rf'_row\("{row}"|"{row}": &"')

    def test_the_lines_it_hears_are_the_games(self) -> None:
        biome = (REPO / "bench" / "biome_frames_runner.gd").read_text()
        for words in ("%s measuring\"", "%s frame: avg", web_budget.NOT_SPLIT):
            self.assertIn(words, biome)
        stress = (REPO / "bench" / "stress_runner.gd").read_text()
        for words in ("tick parts (ms a tick over %d ticks, total %.3f)", "bots thinking (us by drawn frame): %s", '"--bot-times"'):
            self.assertIn(words, stress)
        table = (REPO / "bench" / "benchmark.gd").read_text()
        for words in ('"%s DONE: %d scenarios"', f'"{web_budget.NOTE}" + reason', f'"{web_budget.SLOW_NOTE} '):
            self.assertIn(words, table)

    def _main(self, lines: list, frames: int = 600, draws: int = 6000) -> tuple[int, str]:
        fake = type("Fake", (FakeChrome,), {"lines": lines, "seen": {"frames": [10.0] * frames, "draws": draws}})
        out = io.StringIO()
        with mock.patch.object(web_budget.websmoke, "Chrome", fake), mock.patch.object(web_budget.websmoke, "serve", return_value=(mock.Mock(), "")), \
                mock.patch.object(web_budget, "SETTLE_SECONDS", 0.0), mock.patch.object(web_budget.web_profile, "press"), \
                mock.patch.object(web_budget.websmoke, "find_chrome", return_value="chrome"), mock.patch.dict(web_budget.BUDGETS, {"row": BUDGET}), redirect_stdout(out):
            return web_budget.main(["build", "--only", "row", "--runs", "2", "--timeout", "1"]), out.getvalue()

    def test_a_row_played_within_its_budget_passes(self) -> None:
        status, out = self._main(PLAYED)
        self.assertEqual(status, 0, out)
        self.assertIn("median 8.0 ms, p95 8.0 ms, worst second 8.0 ms, a tick 4.3 ms, 10 draw calls (2 runs; the bots' 2.0 ms a frame left out)", out)

    def test_a_row_over_its_budget_fails(self) -> None:
        self.assertEqual(self._main(PLAYED, draws=600 * 51)[0], 1)

    def test_a_broken_run_never_passes(self) -> None:
        for lines, frames, draws in [
            (PLAYED[:4] + [("error", "SCRIPT ERROR: Invalid access")] + PLAYED[4:], 600, 6000),
            (PLAYED[:4] + ["BENCH WARNING: biome frames row: the wizards stood apart but most frames drew other than 4 views"] + PLAYED[4:], 600, 6000),
            (PLAYED[:4], 600, 6000), (PLAYED[:4] + PLAYED[6:], 600, 6000), (PLAYED, 600, 0), (PLAYED, 3, 30),
            (PLAYED[:7] + ["Spellmerge benchmark\nNote: bot 1 never cast a spell while measured\n"] + PLAYED[8:], 600, 6000),
            (PLAYED[:6] + PLAYED[7:], 600, 6000), (PLAYED, 599, 6000),
            ([("error", "SCRIPT ERROR: a card's file is broken")] + PLAYED, 600, 6000), ([None] + PLAYED, 600, 6000),
        ]:
            status, out = self._main(lines, frames, draws)
            self.assertEqual(status, 1, out)
            self.assertIn("NOT MEASURED", out)
            self.assertNotIn("holds", out)


if __name__ == "__main__":
    unittest.main()
