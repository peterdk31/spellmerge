from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

from smbot import websw

WORKER = "\n".join(old for old, _new in websw.CHANGES)


class WebServiceWorkerTest(unittest.TestCase):
    def test_every_change_is_made(self) -> None:
        out = websw.patch(WORKER)
        for _old, new in websw.CHANGES:
            self.assertIn(new, out)

    def test_a_worker_missing_any_pattern_fails(self) -> None:
        for old, _new in websw.CHANGES:
            with self.assertRaises(ValueError):
                websw.patch(WORKER.replace(old, ""))

    def test_a_patched_worker_is_not_patched_twice(self) -> None:
        with self.assertRaises(ValueError):
            websw.patch(websw.patch(WORKER))

    def test_main_patches_the_file_and_leaves_an_unknown_one_alone(self) -> None:
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "index.service.worker.js"
            path.write_text(WORKER)
            self.assertEqual(websw.main([str(path)]), 0)
            self.assertEqual(path.read_text(), websw.patch(WORKER))
            path.write_text("other")
            self.assertEqual(websw.main([str(path)]), 1)
            self.assertEqual(path.read_text(), "other")


if __name__ == "__main__":
    unittest.main()
