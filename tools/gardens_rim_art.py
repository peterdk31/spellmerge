#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle's own wall along the gardens' north lip (docs/milestones/castle-gardens.md, "He is watching";
content/rooms/gardens/gardens_rim.tres), at 2x detail: courses of slate under battlements, towers, tall windows with a
light in them, clipped yews at its foot.

    tools/gardens_rim_art.py            # writes every file
    tools/gardens_rim_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from garden_night import SLATE, YEW, Rows, ball, blank  # noqa: E402
from gardens_art import _canvas  # noqa: E402
from sprite_rules import OUTLINE, PALETTE  # noqa: E402
from staff_art import Canvas  # noqa: E402

TILES = sr.ROOT / "art/tilesets/gardens"
# How high a piece is, its wall and its towers' battlements (world units).
HIGH, WALL = 108, 52
CRENEL, TOOTH = 12, 10
FIRE, SPARK = PALETTE["Fire"], PALETTE["Spark"]
# A piece: how wide it is and its towers, (middle, width, height) each (world units).
PIECES: tuple[tuple[int, tuple[tuple[int, int, int], ...]], ...] = (
    (236, ((60, 44, 74), (176, 52, 100))), (128, ((48, 50, 96),)), (152, ((40, 36, 80), (112, 36, 80))), (64, ()),
)


def _block(rows: Rows, dice: random.Random, x0: int, x1: int, high: int, near: bool) -> None:
    """Masonry from `x0` to `x1` (pixels), `high` tall, its top cut in teeth: the moon on its west side and its teeth."""
    h, top = len(rows), len(rows) - high
    stained = [(dice.randrange(x0, x1), dice.randrange(14, 40)) for _ in range((x1 - x0) // 40)]
    for x in range(x0, x1):
        crest = top - (TOOTH if (x - x0) // CRENEL % 2 == 0 else 0)
        for y in range(max(0, crest), h):
            course, row = divmod(y - top, 12)
            brick = (x + course * 15) // 30
            tone = 0 if x > x1 - 12 or sr._hash(brick, course, x0) % 9 < 3 or not near else 1
            if row == 0 or (x + course * 15) % 30 == 0:
                tone = 0
            if near and x < x0 + 4 and row:
                tone = 2 if x < x0 + 2 else 1
            colour = SLATE[tone]
            if y > h - 40 and dice.random() < (y - h + 40) / 50:
                colour = YEW[0]
            if y - crest < 2:
                colour = OUTLINE if y == crest else SLATE[2 if near else 1]
            elif row == 0 or (x + course * 15) % 30 == 0:
                colour = SLATE[0] if near else OUTLINE
            if x in (x0, x1 - 1) and near:
                colour = OUTLINE
            rows[y][x] = colour
    for x, long in stained:
        # Damp under the teeth.
        for i in range(long):
            if x < x1 - 1 and dice.random() < 1 - i / long:
                rows[top + 4 + i][x] = SLATE[0]


def _window(rows: Rows, cx: int, foot: int, wide: int, high: int) -> None:
    """A tall lit window, its foot `foot` over the ground: brightest low down, where the candles are."""
    h = len(rows)
    for y in range(h - foot - high - 6, h - foot + 5):
        for x in range(cx - wide - 5, cx + wide + 5):
            up, off = h - foot - y, abs(x + 0.5 - cx) / wide
            arch = high * (1 - 0.35 * min(off, 1.3) ** 2)
            if off < 1 and 0 <= up < arch:
                lead = abs(x + 0.5 - cx) < 1 or up % 14 == 6
                rows[y][x] = FIRE[0] if lead else SPARK[2] if up < arch * 0.3 and off < 0.6 else SPARK[1] if up < arch * 0.66 else FIRE[2]
            elif off < 1 + 3.5 / wide and -3 <= up < arch + 4:
                rows[y][x] = SLATE[2] if x < cx or up < 0 else SLATE[1]
            elif off < 1 + 4.6 / wide and -4 <= up < arch + 5:
                rows[y][x] = OUTLINE


def piece(number: int) -> Canvas:
    wide, towers = PIECES[number]
    rows, dice = blank(wide * 2, HIGH * 2), random.Random(f"castle {number}")
    _block(rows, dice, 0, wide * 2, WALL * 2, False)
    for cx, across, high in towers:
        _block(rows, dice, cx * 2 - across, cx * 2 + across, high * 2, True)
        _window(rows, cx * 2, 52, 9, 74)
        if high > 84:
            _window(rows, cx * 2, 146, 5, 24)
    for cx in range(26, wide - 10, 40):
        if all(abs(cx - at) > across / 2 + 8 for at, across, _ in towers):
            _window(rows, cx * 2, 30, 6, 42)
    # Clipped yews at its foot, so it stands in the garden.
    for i, cx in enumerate(range(11, wide, 22)):
        ball(rows, min(cx * 2, wide * 2 - 23), HIGH * 2 - 17, 21, 16, 60 + i + number * 20)
    return _canvas(rows)


def looks() -> dict[Path, Callable[[], Canvas]]:
    """Every file drawn here."""
    return {TILES / f"castle_wall_{i}@2x.png": lambda i=i: piece(i) for i in range(len(PIECES))}  # type: ignore[misc]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in looks().items():
        data = draw().png()
        if not args.check:
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/gardens_rim_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
