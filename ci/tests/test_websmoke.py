from __future__ import annotations

import os
import time
import unittest
from pathlib import Path

from smbot import websmoke


class WebSmokeTest(unittest.TestCase):
    PAGE = 'const GODOT_CONFIG = {"args":[],"canvasResizePolicy":2,"executable":"index"};'

    def test_page_args_fill_the_start_config(self) -> None:
        out = websmoke.with_page_args(self.PAGE, ["--four-bot"])
        self.assertIn('{"args":["--four-bot"],"canvasResizePolicy":2', out)

    def test_page_args_fail_without_an_args_slot(self) -> None:
        with self.assertRaises(ValueError):
            websmoke.with_page_args("<html>no config</html>", ["--four-bot"])

    def test_page_args_parse_with_an_equals_sign(self) -> None:
        # main() stops at "Chrome is not installed" or runs; only the parsing is checked here.
        from unittest import mock
        with mock.patch.object(websmoke, "find_chrome", return_value=None):
            self.assertEqual(websmoke.main(["build", "--expect", "x", "--page-args=--four-bot"]), 2)
        with self.assertRaises(SystemExit):
            websmoke.main(["build", "--expect", "x", "--page-args", "--four-bot"])

    def test_the_harmless_worker_message_is_the_pages_own(self) -> None:
        said, _dot, _rest = websmoke.WORKER_EXISTS.partition(": Error: ")
        shell = (Path(__file__).parents[1] / "build" / "web_shell.html").read_text(encoding="utf-8")
        self.assertIn(f"console.error('{said}:', err)", shell)
        self.assertIn("new Error('Service worker already exists.')", shell)
        stack = {"args": [{"value": f"{said}:"}, {"description": "Error: Service worker already exists.\n    at x"}]}
        self.assertTrue(websmoke._console_text(stack).startswith(websmoke.WORKER_EXISTS))
        other = {"args": [{"value": f"{said}:"}, {"description": "TypeError: Failed to register"}]}
        self.assertFalse(websmoke._console_text(other).startswith(websmoke.WORKER_EXISTS))

    def test_messages_that_come_together_are_all_heard(self) -> None:
        read_end, write_end = os.pipe()
        self.addCleanup(os.close, read_end)
        self.addCleanup(os.close, write_end)
        chrome = websmoke.Chrome.__new__(websmoke.Chrome)
        chrome._from_chrome, chrome._buf, chrome.events = read_end, b"", []
        os.write(write_end, b'{"n": 1}\0{"n": 2}\0')
        heard = [chrome.poll(time.monotonic() + 0.2) for _ in range(3)]
        self.assertEqual(heard, [{"n": 1}, {"n": 2}, None])

    def test_a_fast_load_gives_no_warning(self) -> None:
        self.assertIsNone(websmoke.load_warning(3.0, 10.0))
        self.assertIsNone(websmoke.load_warning(30.0, None))

    def test_a_slow_load_warns_with_fixes_and_never_fails(self) -> None:
        warning = websmoke.load_warning(12.5, 10.0)
        self.assertIsNotNone(warning)
        self.assertIn("12.5 s", warning)
        self.assertIn("Not a failure", warning)
        self.assertIn("(1)", warning)

    def test_warn_load_replaces_max_load(self) -> None:
        from unittest import mock
        with mock.patch.object(websmoke, "find_chrome", return_value=None):
            self.assertEqual(websmoke.main(["build", "--expect", "x", "--warn-load", "10"]), 2)
        with self.assertRaises(SystemExit):
            websmoke.main(["build", "--expect", "x", "--max-load", "10"])


if __name__ == "__main__":
    unittest.main()
