"""The castle's art is what tools/castle_art draws: `python3 -m unittest discover -s tools`.

Skipped where numpy or scipy is not installed (the automation's machines): the art tool needs both, the game neither.
"""

import importlib.util
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent


@unittest.skipUnless(importlib.util.find_spec("numpy") and importlib.util.find_spec("scipy"), "needs numpy and scipy")
class CastleArtTest(unittest.TestCase):
    def test_the_committed_art_is_what_the_tool_draws(self):
        done = subprocess.run([sys.executable, "tools/castle_art", "--check"], cwd=ROOT, capture_output=True, text=True, timeout=300)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)


if __name__ == "__main__":
    unittest.main()
