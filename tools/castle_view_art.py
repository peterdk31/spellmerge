#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The view the Shears's hedge stood in front of (content/props/castle_view/), at 2x detail: the castle, dark against the
last of the sun. Its sky goes out in dots to its top and its sides, so it ends nowhere.

    tools/castle_view_art.py            # writes its files
    tools/castle_view_art.py --check    # fails when one differs from what is drawn here
"""
from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from sprite_rules import OUTLINE, PALETTE, ROOT  # noqa: E402
from staff_art import Canvas  # noqa: E402

OUT = ROOT / "content/props/castle_view"
WIDE, HIGH = 1400, 150
# Low in the west, where the gardens' shadows come from.
SUN = (330, 122, 40)
CASTLE = 860
# Dots of a 4x4 pattern: where a shade gives way to the next.
DOTS = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
SKY = (PALETTE["Stone"][0], PALETTE["Void"][0], PALETTE["Fire"][0], PALETTE["Fire"][1], PALETTE["Fire"][2], PALETTE["Spark"][1])
# The castle's pieces: middle, how wide, how high its wall is, and how high its roof (0: battlements).
TOWERS = ((-124, 34, 34, 0), (-86, 24, 58, 30), (-44, 62, 46, 0), (-6, 30, 82, 38), (36, 52, 52, 0), (66, 20, 68, 26), (104, 44, 36, 0), (134, 22, 50, 22))


def sky(sheet: Canvas) -> None:
    for y in range(HIGH):
        for x in range(WIDE):
            dot = (DOTS[y % 4][x % 4] + 0.5) / 16
            out = min(min(x, WIDE - 1 - x) / 240, y / 56, 1.0)
            if out < dot:
                continue
            near = math.hypot((x - SUN[0]) / 420, (y - SUN[1]) / 100)
            warm = max(0.0, 1.0 - near) * 0.65 + (y / HIGH) * 0.42
            shade = warm * (len(SKY) - 1)
            sheet.pixels[y][x] = SKY[max(0, min(len(SKY) - 1, int(shade) + (shade % 1 > dot)))]
    for y in range(HIGH):
        for x in range(SUN[0] - SUN[2], SUN[0] + SUN[2] + 1):
            off = math.hypot(x + 0.5 - SUN[0], y + 0.5 - SUN[1])
            if off < SUN[2]:
                sheet.pixels[y][x] = PALETTE["Spark"][2] if off < SUN[2] - 5 else PALETTE["Spark"][1]


def castle(sheet: Canvas, foot: int) -> None:
    dark, wall = PALETTE["Stone"][0], PALETTE["Stone"][1]
    for middle, wide, high, roof in TOWERS:
        left, top = CASTLE + middle - wide // 2, foot - high
        for y in range(top, HIGH):
            for x in range(left, left + wide):
                # The sun is on its left.
                sheet.pixels[y][x] = PALETTE["Fire"][1] if x < left + 2 else wall if x < left + 6 else dark
        if roof:
            for up in range(roof):
                half = (wide / 2 + 4) * (1 - up / roof)
                for x in range(math.floor(CASTLE + middle - half), math.ceil(CASTLE + middle + half)):
                    sheet.pixels[top - 1 - up][x] = PALETTE["Fire"][0] if x < CASTLE + middle - half + 3 else OUTLINE
        else:
            for x in range(left, left + wide):
                if (x - left) // 5 % 2 == 0:
                    for up in range(5):
                        sheet.pixels[top - 1 - up][x] = PALETTE["Fire"][1] if x < left + 2 else dark
    for x, y in ((-86, 40), (-6, 62), (-6, 34), (24, 26), (48, 26), (66, 48), (134, 32), (-56, 22), (-34, 22)):
        for dy in range(6):
            for dx in range(3):
                sheet.pixels[foot - y + dy][CASTLE + x + dx] = PALETTE["Spark"][1]


def hills(sheet: Canvas) -> None:
    """A dark line of trees along its foot."""
    dice = random.Random(7)
    crowns = [(dice.randrange(WIDE), dice.randrange(7, 15)) for _ in range(150)]
    for x in range(WIDE):
        high = 12 + 5 * math.sin(x / 90) + max((math.sqrt(max(r * r - (x - c) ** 2, 0)) for c, r in crowns), default=0)
        for y in range(HIGH - round(high), HIGH):
            if min(x, WIDE - 1 - x) / 240 > (DOTS[y % 4][x % 4] + 0.5) / 16:
                sheet.pixels[y][x] = PALETTE["Leaf"][0] if y == HIGH - round(high) else OUTLINE


def files() -> dict[str, Canvas]:
    """By night only its trees are to be seen."""
    night, evening = Canvas(WIDE, HIGH), Canvas(WIDE, HIGH)
    sky(evening)
    castle(evening, HIGH - 14)
    for sheet in (night, evening):
        hills(sheet)
    return {"night": night, "evening": evening}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    check = parser.parse_args(argv).check
    status = 0
    for name, sheet in files().items():
        path, data = OUT / f"{name}@2x.png", sheet.png()
        if not check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/castle_view_art.py draws", file=sys.stderr)
            status = 1
    return status



if __name__ == "__main__":
    sys.exit(main())
