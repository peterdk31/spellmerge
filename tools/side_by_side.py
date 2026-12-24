# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Slow test classes run side by side, one a core, in a plain `python3 -m unittest discover -s tools`.

CI gives the tools' tests ten minutes in all, on two cores, and most of their time is a few files that
draw or sound everything again. A test file of those takes part by naming the hook unittest asks for:

    load_tests = side_by_side.load_tests

Each of its classes is then run whole in a process of its own (`setUpClass` and what its tests share
stay shared), while unittest goes through the tests in its usual order and reports each one, passed,
failed or skipped, under its own name. A class may say `SLOW`, about how many seconds it takes: the
slowest are begun first, so none is left running alone at the end.

With one core, or only one such class to run, everything runs here as it would without this file.
"""

from __future__ import annotations

import contextlib
import importlib
import io
import os
import sys
import unittest
from concurrent.futures import Future, ProcessPoolExecutor

TOOLS = os.path.dirname(os.path.abspath(__file__))


def cores_here() -> int:
    """How many cores this process may use (Python before 3.13: how many there are)."""
    return getattr(os, "process_cpu_count", os.cpu_count)() or 1


class FailedElsewhere(AssertionError):
    """A test that failed in another process; its message is the whole report from there."""


class _Told(unittest.TestResult):
    """What became of each test: (its method, "ok", "failure", "error", "skip", "expected" or
    "unexpected", what is said of it), and how long each took."""

    def __init__(self) -> None:
        super().__init__()
        self.told: list[tuple[str, str, str]] = []
        self.took: dict[str, float] = {}

    def _tell(self, test: unittest.TestCase, what: str, said: str = "") -> None:
        # A part of a test (`subTest`) is told as its test's; a class that could not be set up is no
        # test and has no method.
        test = getattr(test, "test_case", test)
        self.told.append((getattr(test, "_testMethodName", ""), what, said))

    def addSuccess(self, test: unittest.TestCase) -> None:
        self._tell(test, "ok")

    def addFailure(self, test: unittest.TestCase, err) -> None:
        self._tell(test, "failure", self._exc_info_to_string(err, test))

    def addError(self, test: unittest.TestCase, err) -> None:
        self._tell(test, "error", self._exc_info_to_string(err, test))

    def addSkip(self, test: unittest.TestCase, reason: str) -> None:
        self._tell(test, "skip", reason)

    def addExpectedFailure(self, test: unittest.TestCase, err) -> None:
        self._tell(test, "expected", self._exc_info_to_string(err, test))

    def addUnexpectedSuccess(self, test: unittest.TestCase) -> None:
        self._tell(test, "unexpected")

    def addSubTest(self, test: unittest.TestCase, subtest, err) -> None:
        if err is not None:
            what: str = "failure" if issubclass(err[0], test.failureException) else "error"
            self._tell(test, what, f"{subtest}\n{self._exc_info_to_string(err, test)}")

    def addDuration(self, test: unittest.TestCase, elapsed: float) -> None:
        self.took[getattr(test, "_testMethodName", "")] = elapsed


def _run_there(module: str, name: str, methods: list[str]) -> tuple[list[tuple[str, str, str]], dict[str, float], str]:
    """Run `methods` of the class `name` of `module` (in a worker process): what became of each, how
    long each took, and what they printed."""
    if TOOLS not in sys.path:
        sys.path.insert(0, TOOLS)
    kind = getattr(importlib.import_module(module), name)
    result = _Told()
    printed = io.StringIO()
    with contextlib.redirect_stdout(printed), contextlib.redirect_stderr(printed):
        unittest.TestSuite([kind(method) for method in methods]).run(result)
    return result.told, result.took, printed.getvalue()


class _Runs:
    """Every `Elsewhere` of this run, begun together when the first is asked for its results: by then
    all are loaded."""

    def __init__(self) -> None:
        self.waiting: list[Elsewhere] = []
        self._pool: ProcessPoolExecutor | None = None

    def begin(self) -> None:
        waiting, self.waiting = self.waiting, []
        cores: int = cores_here()
        if cores < 2 or len(waiting) < 2:
            return
        if self._pool is None:
            self._pool = ProcessPoolExecutor(max_workers=cores)
        for one in sorted(waiting, key=lambda one: one.slow, reverse=True):
            one.future = self._pool.submit(_run_there, one.module, one.name, one.methods)


_runs = _Runs()


class Elsewhere(unittest.TestSuite):
    """Tests of one class that run in another process; unittest sees a suite of them, and running it
    waits for that process and tells what became of each."""

    def __init__(self, tests: list[unittest.TestCase], runs: _Runs = _runs) -> None:
        super().__init__(tests)
        kind = type(tests[0])
        self.module: str = kind.__module__
        self.name: str = kind.__qualname__
        self.methods: list[str] = [test._testMethodName for test in tests]
        self.slow: float = float(getattr(kind, "SLOW", 0.0))
        self.future: Future | None = None
        self._of = runs
        runs.waiting.append(self)

    def run(self, result: unittest.TestResult, debug: bool = False) -> unittest.TestResult:
        if self in self._of.waiting:
            self._of.begin()
        if self.future is None or debug:
            return super().run(result, debug)
        try:
            told, took, printed = self.future.result()
        except Exception as error:  # the process died, or its answer could not be sent
            told, took, printed = [(method, "error", f"its process gave no answer: {error!r}") for method in self.methods], {}, ""
        if printed:
            sys.stderr.write(printed)
        self._report(result, told, took)
        return result

    def _report(self, result: unittest.TestResult, told: list[tuple[str, str, str]], took: dict[str, float]) -> None:
        of: dict[str, list[tuple[str, str]]] = {}
        for method, what, said in told:
            of.setdefault(method, []).append((what, said))
        # What went wrong round the tests (`setUpClass`, `tearDownClass`) is told with the first of
        # them; a whole class skipped there is every test of it skipped.
        round_them = of.pop("", [])
        skipped = [said for what, said in round_them if what == "skip"]
        for test in list(self):
            if result.shouldStop:
                return
            method: str = test._testMethodName
            ends = round_them + of.get(method, [])
            if not ends and skipped:
                ends = [("skip", skipped[0])]
            if not ends:
                ends = [("error", "it never ran: its class could not be set up, or its process ended early")]
            round_them = []
            result.startTest(test)
            for what, said in ends:
                error = (FailedElsewhere, FailedElsewhere("\n" + said), None)
                if what == "failure":
                    result.addFailure(test, error)
                elif what == "error":
                    result.addError(test, error)
                elif what == "skip":
                    result.addSkip(test, said)
                elif what == "expected":
                    result.addExpectedFailure(test, error)
                elif what == "unexpected":
                    result.addUnexpectedSuccess(test)
                else:
                    result.addSuccess(test)
            if method in took and hasattr(result, "addDuration"):
                result.addDuration(test, took[method])
            result.stopTest(test)


def _tests_in(suite: unittest.TestSuite) -> list[unittest.TestCase]:
    found: list[unittest.TestCase] = []
    for one in suite:
        found.extend(_tests_in(one) if isinstance(one, unittest.TestSuite) else [one])
    return found


def load_tests(_loader: unittest.TestLoader, tests: unittest.TestSuite, _pattern: str | None) -> unittest.TestSuite:
    """The hook unittest calls for a file that names it: its classes, each to run elsewhere."""
    classes: dict[type, list[unittest.TestCase]] = {}
    for test in _tests_in(tests):
        classes.setdefault(type(test), []).append(test)
    suite = unittest.TestSuite()
    for its in classes.values():
        suite.addTest(Elsewhere(its))
    return suite
