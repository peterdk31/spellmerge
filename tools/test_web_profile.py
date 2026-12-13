# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""tools/web_profile.py: a Chrome CPU profile read into self time by function and by kind."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import web_profile  # noqa: E402


def _profile() -> dict:
    """A main thread of 10 ms: 4 waiting on the GPU, 3 in the engine, 1 in JavaScript, 1 the browser's,
    1 idle."""
    frames = {
        1: {"functionName": "(root)"},
        2: {"functionName": "getParameter", "url": "http://127.0.0.1/index.js"},
        3: {"functionName": "wasm-function[5933]", "url": "wasm://wasm/0a515982"},
        4: {"functionName": "_emscripten_get_now", "url": "http://127.0.0.1/index.js"},
        5: {"functionName": "(program)"},
        6: {"functionName": "(idle)"},
    }
    nodes = [{"id": i, "callFrame": frame, "children": [2, 3, 4, 5, 6] if i == 1 else []} for i, frame in frames.items()]
    samples = [2, 2, 2, 2, 3, 3, 3, 4, 5, 6]
    return {"nodes": nodes, "samples": samples, "timeDeltas": [1000] * len(samples), "startTime": 0, "endTime": 10000}


class WebProfileTest(unittest.TestCase):
    def test_self_times_by_function_and_file(self) -> None:
        by_name, span = web_profile.self_times(_profile())
        self.assertEqual(span, 10.0)
        self.assertEqual(by_name["getParameter (index.js)"], 4.0)
        self.assertEqual(by_name["wasm-function[5933] (0a515982)"], 3.0)

    def test_kinds_split_the_gpu_wait_from_the_cpu(self) -> None:
        kinds = web_profile.kinds(_profile())
        self.assertEqual(kinds["gpu wait"], 4.0)
        self.assertEqual(kinds["wasm"], 3.0)
        self.assertEqual(kinds["javascript"], 1.0)
        self.assertEqual(kinds["program"], 1.0)
        self.assertEqual(kinds["idle"], 1.0)

    def test_report_names_busy_and_the_top_function(self) -> None:
        lines = web_profile.report(_profile(), top=1)
        self.assertIn("busy 9 ms", lines[0])
        self.assertIn("gpu wait 4", lines[1])
        self.assertIn("getParameter", lines[2])


if __name__ == "__main__":
    unittest.main()
