#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The view the Shears's hedge stood in front of (content/props/castle_view/), at 2x detail: the castle, dark before a
huge moon coming up. Its sky goes out in dots to its top and its sides, so it ends nowhere.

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
WIDE, HIGH = 1400, 210
# The moon's middle and how far it reaches: rising out of the trees, behind the castle. Low, for where the hall lies at
# the top of its run's map the camera stops 132 pixels over the picture's foot.
MOON = (806, 120, 104)
CASTLE = 860
# Dots of a 4x4 pattern: where a shade gives way to the next.
DOTS = ((0, 8, 2, 10), (12, 4, 14, 6), (3, 11, 1, 9), (15, 7, 13, 5))
SKY = (*PALETTE["Yew"], PALETTE["Moonlight"][0])
# The moon's seas: middle from its own, how wide and how high.
SEAS = ((-40, -34, 34, 22), (-62, 4, 20, 30), (-8, -58, 26, 13), (22, -30, 20, 15), (-26, 20, 26, 17), (52, -4, 17, 26), (34, -66, 13, 9))
# The castle's pieces: middle, how wide, how high its wall is, and how high its roof (0: battlements).
TOWERS = ((-124, 34, 34, 0), (-86, 24, 58, 30), (-44, 62, 46, 0), (-6, 30, 82, 38), (36, 52, 52, 0), (66, 20, 68, 26), (104, 44, 36, 0), (134, 22, 50, 22))


def _dot(x: int, y: int) -> float:
    return (DOTS[y % 4][x % 4] + 0.5) / 16


def sky(sheet: Canvas) -> None:
    for y in range(HIGH):
        for x in range(WIDE):
            dot = _dot(x, y)
            if min(min(x, WIDE - 1 - x) / 240, y / 70, 1.0) < dot:
                continue
            far = max(0.0, math.hypot(x - MOON[0], y - MOON[1]) - MOON[2])
            shade = max(0.0, 1.0 - far / 190) ** 2 * 2.6 + y / HIGH * 0.8
            sheet.pixels[y][x] = SKY[min(len(SKY) - 1, int(shade) + (shade % 1 > dot))]


def moon(sheet: Canvas) -> None:
    """Huge and pale, its seas a shade darker, its rim another."""
    dim, light, full = PALETTE["Moonlight"][0], PALETTE["Moonlight"][1], PALETTE["Moonlight"][2]
    for y in range(max(0, MOON[1] - MOON[2]), min(HIGH, MOON[1] + MOON[2] + 1)):
        for x in range(MOON[0] - MOON[2], MOON[0] + MOON[2] + 1):
            dx, dy = x + 0.5 - MOON[0], y + 0.5 - MOON[1]
            off = math.hypot(dx, dy)
            if off >= MOON[2]:
                continue
            # How deep in a sea it lies, the shores a little uneven.
            uneven = 0.12 * math.sin(dx * 0.21 + dy * 0.13) + 0.10 * math.sin(dy * 0.27 - dx * 0.08)
            deep = max(1.0 - math.hypot((dx - sx) / wide, (dy - sy) / high) for sx, sy, wide, high in SEAS) + uneven
            shade = 1.0 if off > MOON[2] - 3 else min(1.0, max(0.0, deep * 3.0 + 0.2))
            sheet.pixels[y][x] = dim if deep > 0.62 and _dot(x, y) < 0.2 else light if shade > _dot(x, y) else full


def castle(sheet: Canvas, foot: int) -> None:
    dark, wall, rim = OUTLINE, PALETTE["Slate"][0], PALETTE["Moonlight"][0]
    for middle, wide, high, roof in TOWERS:
        left, top = CASTLE + middle - wide // 2, foot - high
        # The moon is behind it: a thin light on the side toward the moon's middle.
        east = CASTLE + middle < MOON[0]

        def lit(x: int, start: int, end: int) -> int:
            """How far (pixels) `x` is from the side the moon is on, between `start` and `end`."""
            return end - 1 - x if east else x - start

        for y in range(top, HIGH):
            for x in range(left, left + wide):
                side = lit(x, left, left + wide)
                sheet.pixels[y][x] = rim if side < 2 else wall if side < 7 else dark
        if roof:
            for up in range(roof):
                half = (wide / 2 + 4) * (1 - up / roof)
                start, end = math.floor(CASTLE + middle - half), math.ceil(CASTLE + middle + half)
                for x in range(start, end):
                    sheet.pixels[top - 1 - up][x] = rim if lit(x, start, end) < 2 else dark
        else:
            for x in range(left, left + wide):
                if (x - left) // 5 % 2 == 0:
                    for up in range(5):
                        sheet.pixels[top - 1 - up][x] = rim if up == 4 else dark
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
            if min(x, WIDE - 1 - x) / 240 > _dot(x, y):
                sheet.pixels[y][x] = PALETTE["Yew"][1] if y == HIGH - round(high) else OUTLINE


def files() -> dict[str, Canvas]:
    """Until the moon is up only its trees are to be seen (the state `evening` is the moon's)."""
    night, evening = Canvas(WIDE, HIGH), Canvas(WIDE, HIGH)
    sky(evening)
    moon(evening)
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
