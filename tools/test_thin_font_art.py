# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""tools/thin_font_art.py: the thin face's sheet and metrics up to date, one-pixel strokes, every
glyph inside its cell, and a face for every text role's size (core/display/ui_text.gd)."""

import json
import re
import unittest

import font_art
import thin_font_art


class ThinFontArtTest(unittest.TestCase):
    def test_the_files_are_up_to_date(self) -> None:
        self.assertEqual(thin_font_art.main(["--check"]), 0, "run tools/thin_font_art.py")

    def test_the_game_face_is_untouched(self) -> None:
        # The thin parts are the thin face's own: the game's face draws from its own parts still.
        self.assertNotEqual(font_art.G["1"], thin_font_art.THIN["1"])
        self.assertEqual(font_art.main(["--check"]), 0, "run tools/font_art.py")

    def test_every_glyph_is_inside_its_cell_with_a_one_pixel_stroke(self) -> None:
        for cap in thin_font_art.CAPS:
            face = thin_font_art.ThinFace(cap)
            self.assertEqual(face.t, 1)
            for ch in thin_font_art.GLYPHS:
                cv = thin_font_art.draw(face, ch)
                self.assertGreater(cv.width, 0, f"{ch!r} at {cap}")
                if ch != " ":
                    self.assertTrue(cv.on, f"{ch!r} at {cap} draws something")
                for x, y in cv.on:
                    self.assertTrue(0 <= x < cv.width and -face.desc <= y < face.asc, f"{ch!r} at {cap}")

    def test_every_cell_holds_its_letter(self) -> None:
        for module, letters, faces in ((font_art, None, [font_art.Face(size) for size in font_art.FACES]), (thin_font_art, thin_font_art.GLYPHS, [thin_font_art.ThinFace(cap) for cap in thin_font_art.CAPS])):
            rows, meta = module.build()
            pad = meta["pad"]
            for face, cells in zip(faces, meta["faces"], strict=True):
                for ch, (x, y, cell, wide) in zip(meta["chars"], cells["glyphs"], strict=True):
                    on = font_art.draw(face, ch, letters).on
                    for row, look in enumerate((on, font_art._grow(on, False), font_art._grow(on, True))):
                        top = cells["top"] + y + row * cells["cell_height"]
                        drawn = {(px, face.asc - 1 - py) for px, py in look}
                        held = {(px - pad, py - pad) for py in range(cells["cell_height"]) for px in range(cell) if rows[top + py][x + px]}
                        self.assertEqual(held, drawn, f"{ch!r} at {cells['size']}, row {row}")

    def test_a_letter_more_moves_no_other(self) -> None:
        faces = [thin_font_art.ThinFace(cap) for cap in thin_font_art.CAPS]
        plain = font_art.sheet(faces, thin_font_art.SHEET_WIDTH, thin_font_art.DETAIL, thin_font_art.GLYPHS)
        more = thin_font_art.build()
        for before, after in zip(plain[1]["faces"], more[1]["faces"], strict=True):
            self.assertEqual((before["top"], before["height"], before["glyphs"]), (after["top"], after["height"], after["glyphs"][:len(before["glyphs"])]))
        self.assertEqual(plain[0], [row[:thin_font_art.SHEET_WIDTH] for row in more[0]])

    def test_every_role_size_has_its_face(self) -> None:
        ui_text = (font_art.ROOT / "core/display/ui_text.gd").read_text(encoding="utf-8")
        sizes: set[int] = set()
        for name in ("NORMAL", "LARGE"):
            row = re.search(name + r": Array\[int\] = \[([^\]]*)\]", ui_text).group(1)
            sizes |= {int(v) for v in row.split(",")}
        self.assertEqual(sorted(sizes), thin_font_art.CAPS)

    def test_the_metrics_name_every_face(self) -> None:
        meta = json.loads(thin_font_art.OUT_JSON.read_text(encoding="utf-8"))
        self.assertEqual(meta["detail"], thin_font_art.DETAIL)
        self.assertEqual([f["size"] for f in meta["faces"]], thin_font_art.CAPS)
        for face in meta["faces"]:
            self.assertEqual(face["cap"], face["size"])
            self.assertEqual(len(face["glyphs"]), len(meta["chars"]))


if __name__ == "__main__":
    unittest.main()
