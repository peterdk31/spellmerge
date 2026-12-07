#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""THROWAWAY (shots/hud-style-mockups only): the HUD's thin face, for the round-two HUD mockups.

The owner, 2026-12-07: "Draw our own thin face": an original pixel face with one-pixel strokes and a
cap height of about 7 to 8 pixels, at the 1280x720 picture's own pixels (not on the 2x layout grid),
for the HUD's text. Drawn the way tools/font_art.py draws the game's face: every glyph from the same
parts (stems, bars, round boxes, diagonals, dots) on a face's guides, here thin guides of their own
(a one-pixel stroke at every size, wider letters and a taller x-height, so small text stays open), and
a few glyphs redrawn for the thin stroke (`THIN`). No existing font is copied or traced.

Each face is named by its cap height in picture pixels. It writes a sheet and its metrics in the
format of art/ui/fonts/text.png and text.json (`detail` 1: a glyph pixel is a picture pixel):

    tools/thin_font_art.py OUT_DIR        # OUT_DIR/thin.png and OUT_DIR/thin.json
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import font_art  # noqa: E402

## The faces, by cap height (picture pixels): labels, body, numbers, sub-titles, titles.
CAPS = [6, 7, 8, 11, 14]

## Glyphs redrawn for the thin stroke (the rest are font_art's parts on the thin guides).
THIN: dict[str, tuple[str, list[tuple]]] = {
    "1": ("wc - 1", [("V", "C", 0, "c"), ("P", "C - 1", "c - 1"), ("H", "C - 1", "C + 2", "t")]),
    "I": ("3", [("H", 0, "W", "c"), ("H", 0, "W", "t"), ("V", "1", 0, "c")]),
    "i": ("t", [("V", 0, 0, "x"), ("P", 0, "x + 2")]),
    "j": ("t * 2", [("O", "-t", "W", "-d", "x", "rb"), ("P", "R", "x + 2")]),
    "f": ("4", [("O", 1, "W + 2", 0, "a", "tl"), ("H", 0, "W - 1", "x")]),
    "t": ("4", [("O", 1, "W + 2", 0, "a - 1", "lb"), ("H", 0, "W - 1", "x")]),
    "r": ("wn - 1", [("V", 0, 0, "x"), ("O", 0, "W", "x - 2", "x", "tr")]),
    "4": ("wc", [("D", 0, "c // 3", "R - 1", "c - 1"), ("H", 0, "W", "c // 3 + t"), ("V", "R - 1", 0, "c")]),
    "%": ("wc + 2", [("O", 0, 3, "c - 3", "c", "tblr"), ("O", "W - 3", "W", 0, 3, "tblr"), ("D", "R", "c - 1", 0, 0)]),
    "°": ("4", [("O", 0, "W", "c - 4", "c", "tblr")]),
    "•": ("3", [("B", 0, "W", "mx - 1", "mx + 2")]),
    "…": ("7", [("P", 0, "t"), ("P", 3, "t"), ("P", 6, "t")]),
    "S": ("wc", [("H", 1, "W", "c"), ("V", 0, "mc", "c - 1"), ("H", 1, "R", "mc"), ("V", "R", 1, "mc - 1"),
                 ("H", 0, "R", "t"), ("P", "R", "c - 1"), ("P", 0, 2)]),
    "5": ("wc", [("H", 0, "W", "c"), ("V", 0, "mc", "c - 1"), ("H", 0, "R", "mc"), ("V", "R", 1, "mc - 1"),
                 ("H", 0, "R", "t"), ("P", 0, 2)]),
    "W": ("wc + 2", [("O", 0, "W", 0, "c", "lrb"), ("V", "C", 1, "mc")]),
    "w": ("wn + 2", [("O", 0, "W", 0, "x", "lrb"), ("V", "C", 1, "mx")]),
}


class ThinFace(font_art.Face):
    """A face's guides with a one-pixel stroke, from its cap height."""

    def __init__(self, cap: int) -> None:
        self.size = cap
        self.cap = cap
        self.xh = cap - 2 if cap <= 8 else round(cap * 0.72)
        self.t = 1
        self.asc = cap + 1
        self.desc = 2 if cap <= 7 else round(cap * 0.3)
        self.wc = cap - 2 if cap <= 8 else round(cap * 0.68)
        self.wn = self.xh if cap <= 8 else round(self.xh * 0.9)
        self.ww = self.wn * 2 - 1
        self.wW = self.wc * 2 - 1
        self.gap = 1 if cap <= 8 else 2
        self.k = 1


def build() -> tuple[list[list[int]], dict]:
    font_art.G.update(THIN)
    faces = [ThinFace(cap) for cap in CAPS]
    pad = font_art.PAD
    width = 512
    placed: list[tuple[int, int, set[tuple[int, int]], int]] = []
    meta: dict = {"detail": 1, "pad": pad, "chars": font_art.CHARS, "faces": [],
                  "glyph": "each glyph, in the order of chars: [x, y in its face's band, cell width, width]"}
    y = 0
    for face in faces:
        cell_h = face.asc + face.desc + pad * 2
        glyphs: list[list[int]] = []
        x = 0
        band_y = y
        for ch in font_art.CHARS:
            cv = font_art.draw(face, ch)
            cell_w = cv.width + pad * 2
            if x + cell_w > width:
                x = 0
                band_y += cell_h * 3
            for row, pixels in enumerate((cv.on, font_art._grow(cv.on, False), font_art._grow(cv.on, True))):
                placed.append((x, band_y + row * cell_h, pixels, face.asc))
            glyphs.append([x, band_y - y, cell_w, cv.width])
            x += cell_w
        meta["faces"].append({"size": face.cap, "ascent": face.asc, "descent": face.desc, "cap": face.cap,
                              "x_height": face.xh, "stroke": face.t, "gap": face.gap, "cell_height": cell_h,
                              "top": y, "height": band_y + cell_h * 3 - y, "glyphs": glyphs})
        y = band_y + cell_h * 3
    rows = [[0] * width for _ in range(y)]
    for x, top, pixels, asc in placed:
        for px, py in pixels:
            rows[top + pad + (asc - 1 - py)][x + pad + px] = 1
    return rows, meta


def main(argv: list[str]) -> int:
    out = Path(argv[0])
    out.mkdir(parents=True, exist_ok=True)
    rows, meta = build()
    (out / "thin.png").write_bytes(font_art.png(rows))
    (out / "thin.json").write_text(font_art.metrics_json(meta), encoding="utf-8")
    print(f"wrote {out}/thin.png ({len(rows[0])}x{len(rows)}) and thin.json")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
