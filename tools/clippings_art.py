#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The heap of hedge clippings (docs/milestones/castle-gardens.md, "The Shears"; content/props/clippings), at 2x detail:
swept but for a few leaves, lying, its flames in a strip, and burnt. Leaves as the gardens' hedges are drawn with (tools/gardens_art.py).

    python3 tools/clippings_art.py            # writes every file
    python3 tools/clippings_art.py --check    # fails when a file differs from what the rules draw
"""
from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from gardens_art import LEAVES, SMALL  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, ROOT  # noqa: E402
from staff_art import Canvas  # noqa: E402

OUT = ROOT / "content/props/clippings"
# The heap in art pixels, and its flames' strip.
WIDE, HIGH = 88, 40
FLAMES, FLAME_HIGH = 8, 56


def _inside(x: float, y: float) -> float:
    """How far inside the heap (x, y) is: 1 at its middle, 0 at its rim, below 0 outside; flat below, round above."""
    dx = (x - WIDE / 2) / (WIDE / 2 - 3)
    dy = (y - HIGH * 0.66) / (HIGH * (0.6 if y < HIGH * 0.66 else 0.28))
    return 1.0 - math.hypot(dx, dy)


def heap(tones: tuple[str, str, str], twigs: str, seed: int, share: float) -> Canvas:
    """Leaves and twigs thrown on a heap, lit from the top left; `share` of the places hold a
    leaf (few: only strays, no heap)."""
    dice, sheet = random.Random(seed), Canvas(WIDE, HIGH)
    for y in range(HIGH):
        for x in range(WIDE):
            if share > 0.5 and _inside(x, y) > 0.12 + 0.05 * math.sin(x * 0.9):
                sheet.pixels[y][x] = tones[0]
    spots = [(x, y) for y in range(2, HIGH - 5, 3) for x in range(3, WIDE - 7, 5)]
    dice.shuffle(spots)
    for x, y in spots:
        x, y = x + dice.randrange(-2, 3), y + dice.randrange(-1, 2)
        deep = _inside(x + 2, y + 2)
        if deep < -0.02 or dice.random() > share:
            continue
        sun = 0.5 * (WIDE / 2 - x) / WIDE + 0.9 * (HIGH * 0.6 - y) / HIGH + dice.uniform(-0.25, 0.25)
        tone = 1 if sun > -0.1 else 0
        for dy, line in enumerate(dice.choice(LEAVES if deep > 0.1 else SMALL)):
            for dx, part in enumerate(line):
                if part != " " and 0 <= x + dx < WIDE and 0 <= y + dy < HIGH:
                    sheet.pixels[y + dy][x + dx] = tones[max(0, min(2, tone + {"l": 1, "b": 0, "d": -1}[part]))]
    for _ in range(7 if share > 0.5 else 0):
        x, y, turn = dice.randrange(14, WIDE - 20), dice.randrange(10, HIGH - 10), dice.uniform(-0.7, 0.7)
        for step in range(dice.randrange(7, 13)):
            sheet.pixels[max(0, min(HIGH - 1, round(y + math.sin(turn) * step)))][round(x + step)] = twigs
    return _outlined(sheet)


def _outlined(sheet: Canvas) -> Canvas:
    full = [[p is not None for p in row] for row in sheet.pixels]
    for y in range(HIGH):
        for x in range(WIDE):
            if not full[y][x] and any(0 <= x + dx < WIDE and 0 <= y + dy < HIGH and full[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                sheet.pixels[y][x] = OUTLINE
    return sheet


def flames() -> Canvas:
    """Low tongues of fire along the heap, a strip that loops: each rises and falls in a time of its own."""
    fire = PALETTE["Fire"]
    sheet = Canvas(WIDE * FLAMES, FLAME_HIGH)
    tongues = [(12, 15, 0.1), (25, 26, 0.55), (38, 34, 0.0), (51, 30, 0.35), (64, 24, 0.8), (76, 14, 0.6)]
    for frame in range(FLAMES):
        for x0, tall, phase in tongues:
            turn = math.tau * (frame / FLAMES + phase)
            high = tall * (1.0 + 0.24 * math.sin(turn))
            foot = FLAME_HIGH - 5 - round(4 * (1 - abs(x0 - WIDE / 2) / (WIDE / 2)))
            for up in range(round(high)):
                share = up / high
                half = 7.0 * (1.0 - share) ** 0.7 * (0.55 + 0.45 * math.sin(min(share * 3.2 + 0.6, math.pi / 2)))
                sway = 3.2 * share * math.sin(turn * 2 + share * 4.0)
                for x in range(math.floor(x0 + sway - half), math.ceil(x0 + sway + half) + 1):
                    off = abs(x - x0 - sway) / max(half, 0.5)
                    if off > 1.0 or not 0 <= x < WIDE or not 0 <= foot - up < FLAME_HIGH:
                        continue
                    heat = (1.0 - off) * 0.9 + (0.6 - share)
                    sheet.pixels[foot - up][frame * WIDE + x] = fire[2 if heat > 0.85 else 1 if heat > 0.3 else 0]
    return sheet


def files() -> dict[str, Canvas]:
    leaf, wood, stone = PALETTE["Leaf"], PALETTE["Wood"], PALETTE["Stone"]
    return {
        "swept": heap((leaf[0], leaf[1], leaf[2]), wood[1], 5, 0.07),
        "lying": heap((leaf[0], leaf[1], leaf[2]), wood[1], 5, 0.95),
        "burnt": heap((OUTLINE, stone[0], stone[1]), OUTLINE, 5, 0.6),
        "flames": flames(),
    }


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
            print(f"{path.relative_to(ROOT)} differs from what tools/clippings_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
