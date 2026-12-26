#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The HUD's thin face, drawn from glyph parts (HUD redesign H1; the owner's choice of 2026-12-07).

The owner, 2026-12-07: "Draw our own thin face": an original pixel face with one-pixel strokes, at
the 1280x720 picture's own pixels (not on the 2x layout grid), for the HUD's text. It is drawn the
way `tools/font_art.py` draws the game's face: every glyph from the same parts (stems, bars, round
boxes, diagonals, dots) on a face's guides, here thin guides of their own (a one-pixel stroke at
every size, wider letters and a taller x-height, so small text stays open), and a few glyphs redrawn
for the thin stroke (`THIN`). No existing font is copied or traced.

Each face is named by its cap height in picture pixels, and that is its font size in the game
(`core/display/thin_font.gd`): the text roles' sizes (`core/display/ui_text.gd`) at both text sizes,
Normal (labels 6, body 7, numbers 8, sub-titles 11, titles 14) and Large (8, 9, 10, 13, 16). It
writes a sheet and its metrics in the format of the game's face (`detail` 2: a sheet pixel is a
picture pixel, half a layout pixel):

- `art/ui/fonts/thin.png`: the glyph sheet, each face a band of three rows (glyphs, their
  one-pixel outline, the outline with a pixel's hard shadow), white on transparent.
- `art/ui/fonts/thin.json`: where each face and glyph is on the sheet, and its metrics.

    tools/thin_font_art.py            # writes both
    tools/thin_font_art.py --check    # fails if either differs from what the parts draw
    tools/thin_font_art.py --preview out.png   # a big preview (outside the repository)
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import font_art  # noqa: E402

OUT_PNG = font_art.ROOT / "art/ui/fonts/thin.png"
OUT_JSON = font_art.ROOT / "art/ui/fonts/thin.json"

## The faces drawn, by cap height in picture pixels: every size of a text role at Normal and Large
## (core/display/ui_text.gd), each drawn at its own size, never scaled.
CAPS = [6, 7, 8, 9, 10, 11, 13, 14, 16]
## Sheet pixels a layout pixel: a sheet pixel is a picture pixel.
DETAIL = 2
SHEET_WIDTH = 512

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
## Letters only this face has: those in the names of the people whose work is in the engine (the licences page).
# A new one goes last, so that no cell of the others moves.
NAMES: dict[str, tuple[str, list[tuple]]] = {
    "á": (font_art.G["a"][0], font_art.G["a"][1] + [("P", "C", "x + 2"), ("P", "C + 1", "x + 3")]),
    "é": (font_art.G["e"][0], font_art.G["e"][1] + [("P", "C", "x + 2"), ("P", "C + 1", "x + 3")]),
    "ó": (font_art.G["o"][0], font_art.G["o"][1] + [("P", "C", "x + 2"), ("P", "C + 1", "x + 3")]),
    "ö": (font_art.G["o"][0], font_art.G["o"][1] + [("P", 0, "x + 2"), ("P", "R", "x + 2")]),
    "ø": (font_art.G["o"][0], font_art.G["o"][1] + [("D", 0, 0, "R", "x - 1")]),
    "Å": ("wc", [("O", 0, "W", 0, "c - 2", "tlr"), ("H", 0, "W", "mc - 1"), ("B", "C", "C + 2", "c - 1", "c + 1")]),
}
## The thin face's parts: the game's face's, with THIN's in their place, and NAMES.
GLYPHS: dict[str, tuple[str, list[tuple]]] = font_art.G | THIN | NAMES


class ThinFace(font_art.Face):
    """A face's guides with a one-pixel stroke, from its cap height (picture pixels)."""

    def __init__(self, cap: int) -> None:  # noqa: D107 (the guides only; Face's own sizes differ)
        self.size = cap
        self.cap = cap
        self.xh = cap - 2 if cap <= 8 else round(cap * 0.72)
        self.t = 1
        self.asc = cap + 1
        self.desc = 2 if cap <= 7 else round(cap * 0.3)
        self.wc = cap - 2 if cap <= 8 else round(cap * 0.68)
        # The approved faces (6, 7, 8, 11, 14) as the mockups drew them; 9 keeps the small faces'
        # widths and gap, so letters never narrow as the cap grows.
        self.wn = self.xh if cap <= 9 else round(self.xh * 0.9)
        self.ww = self.wn * 2 - 1
        self.wW = self.wc * 2 - 1
        self.gap = 1 if cap <= 9 else 2
        self.k = 1


def draw(face: ThinFace, ch: str) -> font_art.Canvas:
    """`ch` drawn on a thin face."""
    return font_art.draw(face, ch, GLYPHS)


def build() -> tuple[list[list[int]], dict]:
    """The sheet's pixels (rows of 0/1) and its metrics."""
    return font_art.sheet([ThinFace(cap) for cap in CAPS], SHEET_WIDTH, DETAIL, GLYPHS, "".join(NAMES))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail if the files differ from the parts")
    parser.add_argument("--preview", type=Path, help="write a big preview PNG here instead")
    args = parser.parse_args(argv)
    rows, meta = build()
    if args.preview:
        args.preview.write_bytes(font_art.preview(rows, 4))
        return 0
    return font_art.write(rows, meta, OUT_PNG, OUT_JSON, args.check, "tools/thin_font_art.py")


if __name__ == "__main__":
    sys.exit(main())
