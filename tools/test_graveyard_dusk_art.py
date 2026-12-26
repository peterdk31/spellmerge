# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The graveyard's last light (tools/graveyard_dusk_art.py) is what its tool draws."""
import subprocess
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_dusk_art as gda  # noqa: E402

TOOL = Path(__file__).resolve().parent / "graveyard_dusk_art.py"


class GraveyardDuskArt(unittest.TestCase):
    def test_it_is_as_drawn(self) -> None:
        done = subprocess.run([sys.executable, str(TOOL), "--check"], capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)

    def test_no_two_pictures_share_a_name(self) -> None:
        """They are drawn by their file's name (shore_paint.py, `run`): of two alike, one would be drawn as the other."""
        names = [path.name for path in gda.looks()]
        self.assertEqual(sorted(names), sorted(set(names)))


if __name__ == "__main__":
    unittest.main()
