# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""tools/web_budget.py: a row's frames read into a cost, and the cost held against its budget."""

import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import web_budget  # noqa: E402
from web_budget import Cost  # noqa: E402


class WebBudgetTest(unittest.TestCase):
    def test_a_cost_is_the_frames_median_their_p95_and_the_draws_a_frame(self) -> None:
        frames = [10.0] * 90 + [30.0] * 10
        self.assertEqual(web_budget.cost_of(frames, 4200), Cost(10.0, 30.0, 42.0))

    def test_the_runs_median_is_each_figures_own(self) -> None:
        runs = [Cost(10.0, 30.0, 40.0), Cost(12.0, 20.0, 44.0), Cost(50.0, 25.0, 42.0)]
        self.assertEqual(web_budget.median_cost(runs), Cost(12.0, 25.0, 42.0))

    def test_a_figure_past_its_budget_is_named(self) -> None:
        with mock.patch.dict(web_budget.BUDGETS, {"row": Cost(12.0, 20.0, 50.0)}):
            line, holds = web_budget.report("row", [Cost(12.0, 21.0, 50.0)])
            self.assertFalse(holds)
            self.assertIn("OVER (p95_ms)", line)
            self.assertTrue(web_budget.report("row", [Cost(12.0, 20.0, 50.0)])[1])

    def test_a_row_with_no_budget_is_told_and_holds(self) -> None:
        line, holds = web_budget.report("another", [Cost(1.0, 2.0, 3.0)])
        self.assertTrue(holds)
        self.assertIn("no budget", line)

    def test_the_budgets_rows_are_the_benchmarks(self) -> None:
        rows = (Path(__file__).resolve().parent.parent / "bench" / "play_frames_runner.gd").read_text()
        for row in web_budget.BUDGETS:
            self.assertIn(f'_row("{row}"', rows)


if __name__ == "__main__":
    unittest.main()
