from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from smbot import webswap

## The web export a local `ci/build/build.sh --web` leaves (its index.js patched since this change).
EXPORTED: Path = Path(__file__).resolve().parents[2] / "build" / "web" / "index.js"

## The glue around the ask as Emscripten 4.0.20 writes it (Godot 4.7.2's web_release.zip).
GLUE = ("if(!canvas){return 0}" + webswap.OFFSCREEN_ASK +
        "var contextHandle=GL.createContext(canvas,contextAttributes);return contextHandle};")


class WebSwapTest(unittest.TestCase):
    def test_the_offscreen_back_buffer_is_no_longer_asked_for(self) -> None:
        out = webswap.patch(GLUE)
        self.assertNotIn("renderViaOffscreenBackBuffer=true", out)
        self.assertIn("{return 0}contextAttributes.explicitSwapControl=false;var contextHandle=", out)

    def test_glue_without_the_ask_fails(self) -> None:
        with self.assertRaises(ValueError):
            webswap.patch("var contextHandle=GL.createContext(canvas,contextAttributes);")

    def test_a_patched_glue_is_not_patched_twice(self) -> None:
        with self.assertRaises(ValueError):
            webswap.patch(webswap.patch(GLUE))

    def test_glue_asking_twice_fails(self) -> None:
        with self.assertRaises(ValueError):
            webswap.patch(GLUE + GLUE)

    def test_main_patches_the_file_in_place_and_fails_on_an_unknown_one(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            js = Path(folder) / "index.js"
            js.write_text(GLUE)
            self.assertEqual(webswap.main([str(js)]), 0)
            self.assertIn(webswap.IMPLICIT_SWAP, js.read_text())
            self.assertEqual(webswap.main([str(js)]), 1)
            self.assertEqual(js.read_text(), webswap.patch(GLUE))  # a miss leaves the file as it was
        self.assertEqual(webswap.main([]), 2)

    @unittest.skipUnless(EXPORTED.is_file(), "no web export in build/web (ci/build/build.sh --web)")
    def test_the_real_exported_glue_is_patched_once(self) -> None:
        # The ask as Godot's pinned templates write it, not this module's own copy of it.
        source = EXPORTED.read_text(encoding="utf-8")
        if webswap.IMPLICIT_SWAP in source:
            self.skipTest("build/web/index.js is already patched")
        out = webswap.patch(source)
        self.assertNotIn("renderViaOffscreenBackBuffer=true}var contextHandle", out)


if __name__ == "__main__":
    unittest.main()
