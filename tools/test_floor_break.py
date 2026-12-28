#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""The floors that give way (tools/floor_break.py): what is committed is what the tool makes of its data."""

import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


class FloorBreakTest(unittest.TestCase):
    def test_the_committed_files_are_the_tools(self) -> None:
        done = subprocess.run([sys.executable, str(ROOT / "tools/floor_break.py"), "--check"], capture_output=True, text=True, check=False)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)


if __name__ == "__main__":
    unittest.main()
