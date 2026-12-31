# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The journey's pictures and its road (art/journey/, hud/panels/journey/road.json) are what tools/journey_art draws.

Drawing them again is skipped where numpy is not installed (CI).
"""

import importlib.util
import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import side_by_side  # noqa: E402

load_tests = side_by_side.load_tests

HAS_NUMPY = importlib.util.find_spec("numpy") is not None
TOOL = Path(__file__).resolve().parent / "journey_art"


@unittest.skipUnless(HAS_NUMPY, "drawing needs numpy")
class JourneyArt(unittest.TestCase):
    def _is_as_drawn(self, style: str) -> None:
        done = subprocess.run([sys.executable, str(TOOL), style, "--check"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def test_the_painting_is_as_drawn(self) -> None:
        self._is_as_drawn("painting")

    def test_the_map_is_as_drawn(self) -> None:
        self._is_as_drawn("ink")


if __name__ == "__main__":
    unittest.main()
