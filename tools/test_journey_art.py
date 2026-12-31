# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The journey's pictures and its road (art/journey/, hud/panels/journey/road.json) are what tools/journey_art draws."""

import subprocess
import sys
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent / "journey_art"


class JourneyArt(unittest.TestCase):
    def test_it_is_as_drawn(self) -> None:
        done = subprocess.run([sys.executable, str(TOOL), "--check"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)


if __name__ == "__main__":
    unittest.main()
