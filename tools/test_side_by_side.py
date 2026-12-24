# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/side_by_side.py: a class run in another process is reported test by test, as it would
be here, and nothing that goes wrong there is lost.  python3 -m unittest discover -s tools"""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
import side_by_side  # noqa: E402

HEAD = "import multiprocessing\nimport os\nimport unittest\nimport side_by_side\nload_tests = side_by_side.load_tests\n\n"
MIXED = HEAD + '''
class MixedTest(unittest.TestCase):
    def test_a_passes(self):
        print("printed there")
    def test_b_fails(self):
        self.assertEqual(1, 2, "one is not two")
    def test_c_breaks(self):
        raise RuntimeError("broke there")
    @unittest.skip("not today")
    def test_d_skipped(self):
        pass
    @unittest.expectedFailure
    def test_e_fails_as_expected(self):
        self.fail("as said")
    @unittest.expectedFailure
    def test_f_passes_unexpected(self):
        pass
    def test_g_fails_in_one_part(self):
        for i in range(3):
            with self.subTest(i=i):
                self.assertNotEqual(i, 1, "one part")
    def test_h_skips_one_part(self):
        for i in range(2):
            with self.subTest(i=i):
                if i:
                    self.skipTest("the other part")
'''
ROUND = HEAD + '''
class NoSetUpTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raise RuntimeError("no set up")
    def test_a(self):
        pass
    def test_b(self):
        pass

class SkippedTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raise unittest.SkipTest("all of it")
    def test_a(self):
        pass
    def test_b(self):
        pass
'''
DIES = HEAD + '''
class OtherTest(unittest.TestCase):
    def test_other(self):
        pass

class DiesTest(unittest.TestCase):
    def test_dies(self):
        os._exit(3)
'''
SHARED = HEAD + '''
class SharedTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.made = [os.getpid()]
    def test_a(self):
        self.made.append(1)
    def test_b(self):
        self.assertEqual(self.made, [os.getpid(), 1], "one set up, one process")

class OtherTest(unittest.TestCase):
    def test_elsewhere(self):
        self.assertNotEqual(multiprocessing.parent_process(), None, "in a process begun for it")
'''


@unittest.skipIf(side_by_side.cores_here() < 2, "one core: nothing runs side by side")
class SideBySideTest(unittest.TestCase):
    def ran(self, text: str, *more: str) -> tuple[int, str]:
        """The exit code and what is told of a folder holding one test file of `text`."""
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "test_sample.py").write_text(text, encoding="utf-8")
            done = subprocess.run([sys.executable, "-m", "unittest", "discover", "-v", "-s", folder, *more], cwd=folder,
                                  env={**os.environ, "PYTHONPATH": str(TOOLS)}, capture_output=True, text=True, timeout=60)
        return done.returncode, done.stderr

    def test_each_test_is_told_as_it_ended(self) -> None:
        # A second class, so there is something to run it beside.
        code, told = self.ran(MIXED + "\nclass OtherTest(unittest.TestCase):\n    def test_other(self):\n        pass\n")
        self.assertEqual(code, 1)
        for name, end in (("test_a_passes", "ok"), ("test_b_fails", "FAIL"), ("test_c_breaks", "ERROR"), ("test_d_skipped", "skipped 'not today'"),
                          ("test_e_fails_as_expected", "expected failure"), ("test_f_passes_unexpected", "unexpected success"),
                          ("test_g_fails_in_one_part", "FAIL"), ("test_h_skips_one_part", "skipped 'the other part'"), ("test_other", "ok")):
            self.assertRegex(told, rf"{name} \(.*\) \.\.\. {end}")
        for said in ("one is not two", "broke there", "one part", "(i=1)", "printed there", "Ran 9 tests"):
            self.assertIn(said, told)
        self.assertRegex(told, r"FAILED \(failures=2, errors=1, skipped=2, expected failures=1, unexpected successes=1\)")

    def test_what_goes_wrong_round_the_tests_is_told(self) -> None:
        code, told = self.ran(ROUND)
        self.assertEqual(code, 1)
        self.assertIn("no set up", told)
        self.assertEqual(told.count("skipped 'all of it'"), 2, "a class skipped whole is each test skipped")

    def test_a_process_that_dies_is_an_error(self) -> None:
        code, told = self.ran(DIES)
        self.assertEqual(code, 1)
        self.assertIn("its process gave no answer", told)
        self.assertRegex(told, r"test_dies \(.*\) \.\.\. ERROR")

    def test_a_class_runs_whole_in_one_other_process(self) -> None:
        code, told = self.ran(SHARED)
        self.assertEqual(code, 0, told)
        self.assertIn("Ran 3 tests", told)


if __name__ == "__main__":
    unittest.main()
