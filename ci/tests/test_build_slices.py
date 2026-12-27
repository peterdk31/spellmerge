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

    def test_every_item_is_in_one_share(self) -> None:
        body = re.search(r"^in_slice\(\).*?^}", BUILD.read_text(), re.M | re.S)
        self.assertIsNotNone(body)
        script = body.group(0) + """
for item in {0..10}; do n=0
  for k in {0..3}; do if in_slice $item $k/4; then n=$((n + 1)); fi; done
  in_slice $item "" || n=9
  echo $n
done"""
        out = subprocess.run(["bash", "-euc", script], capture_output=True, text=True, check=True)
        self.assertEqual(out.stdout.split(), ["1"] * 11)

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
