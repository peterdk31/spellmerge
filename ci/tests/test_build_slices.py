# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The daily build's shares (.github/workflows/build.yml): together they are every test and every
screenshot script, each once."""

import os
import re
import subprocess
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BUILD = ROOT / "ci/build/build.sh"
WORKFLOW = ROOT / ".github/workflows/build.yml"


def test_runs(slice_: str) -> list[str]:
    """The runs unit_tests.sh would make of `slice_` ("" is all of them)."""
    env = {**os.environ, "GODOT": "none", "TEST_LIST": "1", "TEST_SLICE": slice_}
    out = subprocess.run([ROOT / "ci/build/unit_tests.sh", "build/logs/slices", "build/test-runs"],
                         cwd=ROOT, env=env, capture_output=True, text=True, check=True)
    return out.stdout.splitlines()


class Slices(unittest.TestCase):
    def test_the_unit_tests_shares_are_every_run_once(self) -> None:
        with ThreadPoolExecutor() as pool:  # each listing reads every test file: seconds
            whole, *shares = pool.map(test_runs, ["", "0/4", "1/4", "2/4", "3/4"])
        self.assertTrue(whole and all(shares))
        self.assertEqual(sorted(whole), sorted(run for share in shares for run in share))

    def test_the_screenshots_shares_are_every_run_once(self) -> None:
        body = re.search(r"^shot_runs\(\).*?^}", BUILD.read_text(), re.M | re.S)
        self.assertIsNotNone(body)

        def runs(slice_: str) -> list[str]:
            return subprocess.run(["bash", "-euo", "pipefail", "-c", body.group(0) + "\nshot_runs"], cwd=ROOT,
                                  env={**os.environ, "SHOTS_SLICE": slice_}, capture_output=True, text=True,
                                  check=True).stdout.splitlines()

        whole = runs("")
        shares = [runs(f"{k}/5") for k in range(5)]
        self.assertEqual(sorted(whole), sorted(run for share in shares for run in share))
        scripts = {path.relative_to(ROOT).as_posix() for path in (ROOT / "tests/screenshots").rglob("shot_*.gd")}
        self.assertEqual(scripts, {run.split()[1] for run in whole if run.startswith("gl ")})
        self.assertIn("shaders -", whole)
        self.assertTrue(any(run.startswith("vulkan ") for run in whole))

    def test_the_long_runs_are_dealt_apart(self) -> None:
        def deal(slice_: str) -> list[str]:
            return subprocess.run([ROOT / "ci/build/deal.sh", slice_], input="5 a\n1 b\n9 c\n8 d\n4 e x\n",
                                  capture_output=True, text=True, check=True).stdout.splitlines()

        self.assertEqual(deal(""), ["c", "d", "a", "e x", "b"])
        self.assertEqual(deal("0/2"), ["c", "e x", "b"])
        self.assertEqual(deal("1/2"), ["d", "a"])

    def test_a_wrong_share_is_refused(self) -> None:
        for wrong in ("4/4", "1", "1/0", "a/b"):
            run = subprocess.run([BUILD, "--quick"], cwd=ROOT, env={**os.environ, "SHOTS_SLICE": wrong},
                                 capture_output=True, text=True, timeout=60)
            self.assertEqual(run.returncode, 2, wrong)

    def test_the_build_leaves_out_only_what_the_other_machines_run(self) -> None:
        text = WORKFLOW.read_text()
        self.assertIn("build.sh --unchecked ", text)
        for var, flag in (("TEST_SLICE", "--tests"), ("SHOTS_SLICE", "--screenshots")):
            self.assertIn(var + ": ${{ strategy.job-index }}/${{ strategy.job-total }}", text)
            self.assertIn(f"build.sh --quick {flag} ", text)
        self.assertEqual(text.count("ref: main"), 1)  # the plan's; every other job takes its commit


if __name__ == "__main__":
    unittest.main()
