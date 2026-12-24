#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' flowers (docs/milestones/castle-gardens.md, "The flower beds"), at 2x detail: one sheet a bed's
element, `content/cover/<element>_bed/flowers@2x.png`.

    python3 tools/gardens_flowers_art.py            # writes every file
    python3 tools/gardens_flowers_art.py --check    # fails when a file differs from what the rules draw

A sheet is two clumps of 24 frames, 24 x 24 units each, a clump a cell (16 units) of the bed: `STAGES` says what each frame shows, and
a kind's states (its `.tres`) name them by number. A clump holds seven flowers over a round cushion of leaves, wider than its
cell, so its neighbours run into it and an open bed hides its soil. Each element has its own flower by shape, not only by colour: a pointed tulip, a round daisy, a kinked spike.
Python 3.10 and the standard library only.
"""

from __future__ import annotations

import argparse
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import PALETTE  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
COVER = ROOT / "content/cover"
W, H = 48, 48
LEAF, WOOD, ICE, STONE, FIRE, SPARK = (PALETTE[m] for m in ("Leaf", "Wood", "Ice", "Stone", "Fire", "Spark"))
Rows = list[list[str | None]]

# What each frame of a clump shows: how far its flowers are open (0 a green nub, 1 a bud, 2 half, 3 open), how much frost
# lies on it (0 to 1), how high it burns (0 to 1), whether it is burnt, how much of its leaves stand (0 to 1), and the drops.
STAGES: tuple[tuple[int, float, float, bool, float, int], ...] = (
    (3, 0, 0, False, 1, 0), (3, 0, 0.35, False, 1, 0), (3, 0, 1, True, 0.8, 0), (0, 0, 0.7, True, 0.4, 0), (0, 0, 0.3, True, 0, 0), (0, 0, 0, True, 0, 0),
    (0, 0, 0, True, 0.3, 0), (0, 0, 0, True, 0.6, 0), (0, 0, 0, False, 0.8, 0), (1, 0, 0, False, 0.9, 0), (2, 0, 0, False, 1, 0), (3, 0, 0, False, 1, 0),
    (3, 0.3, 0, False, 1, 0), (3, 0.65, 0, False, 1, 0), (3, 1, 0, False, 1, 0), (3, 0.65, 0, False, 1, 0), (3, 0.3, 0, False, 1, 0), (3, 0, 0, False, 1, 0),
    (3, 0, 0, False, 1, 1), (3, 0, 0, False, 1, 2), (3, 0, 0, False, 1, 0), (2, 0, 0, False, 1, 0), (1, 0, 0, False, 0.9, 0), (0, 0, 0, False, 0.8, 0),
)
# The flowers' heads, half open and open: `0` to `2` the shades of `a`, the petals; `x` to `z` those of `c`, the heart.
HEADS: dict[str, tuple[tuple[str, ...], tuple[str, ...]]] = {
    "fire": (
        ("   2   ", "  221  ", " 22110 ", " 22110 ", " 21110 ", "  110  "),
        ("2    2   1", "22  221 11", "222 221 11", "2221221110", "2221221110", "2211211100", "2211211100", " 21111100 ", "  111000  "),
    ),
    "frost": (
        ("   22  ", " 222221", " 22z221", " 12zy10", "  1110 ", "   00  "),
        ("   22 22  ", " 222222221", " 222122122", "2222zzz221", "22 zzyyx21", "221zyyxx22", " 22yxxx221", "1222211221", " 122111110", "   10  00 "),
    ),
    "lightning": (
        ("  221", " 221 ", "221  ", " 221 ", "  210", " 110 "),
        ("    222", "   2221", "  2221 ", " 2221  ", "2222210", " 122221", "   2221", "  2221 ", " 2221  ", "2222110", " 111100", "  110  "),
    ),
}
PETALS = {"fire": ("Fire", "Fire"), "frost": ("Ice", "Spark"), "lightning": ("Arc", "Arc")}
# The daisy's petals are pale, its shade alone Ice.
DAISY = (ICE[1], ICE[2], PALETTE["Bone"][2])
# Where a clump's flowers stand, back to front: across, how far up the bed from its foot, the stem's height.
FLOWERS = (
    ((14, 19, 17), (31, 18, 16), (40, 12, 15), (22, 11, 15), (7, 8, 15), (32, 4, 15), (15, 2, 14)),
    ((22, 20, 16), (38, 17, 16), (9, 14, 16), (30, 10, 15), (17, 7, 15), (41, 5, 14), (26, 1, 14)),
)
# How wide a clump's cushion of leaves is and how high, closed (a low tuft of buds, the bed's rim) and in flower.
CUSHION = ((44, 20), (46, 28))


def _put(rows: Rows, x: int, y: int, colour: str) -> None:
    if 0 <= x < W and 0 <= y < H:
        rows[y][x] = colour


def _flower(rows: Rows, element: str, x: int, foot: int, stem: int, stage: int, back: bool) -> None:
    """One flower, its stem's foot at (x, foot); a flower at the back stands a shade darker on its stem."""
    tall = (4, 7, stem - 3, stem)[stage]
    for up in range(tall):
        _put(rows, x, foot - up, LEAF[0 if back else 1])
    top = foot - tall
    if stage == 0:
        for dx, dy, tone in ((0, 0, 2), (-1, 1, 1), (1, 1, 1), (0, 1, 2)):
            _put(rows, x + dx, top + dy, LEAF[tone])
        return
    ramp = DAISY if element == "frost" else PALETTE[PETALS[element][0]]
    if stage == 1:
        for dx, dy, tone in ((0, 0, 1), (0, 1, 2), (1, 1, 1), (0, 2, 1), (1, 2, 0)):
            _put(rows, x + dx, top + dy, ramp[tone])
        return
    head, heart = HEADS[element][stage - 2], PALETTE[PETALS[element][1]]
    left, up = x - len(head[0]) // 2, top - len(head) + 2
    for dy, line in enumerate(head):
        for dx, part in enumerate(line):
            if part != " ":
                _put(rows, left + dx, up + dy, heart["xyz".index(part)] if part in "xyz" else ramp[int(part)])


def clump(element: str, which: int, frame: int) -> Rows:
    """Frame `frame` of clump `which`: leaves, flowers, and what the frame's stage lays over them."""
    stage, frost, fire, burnt, green, drops = STAGES[frame]
    rows: Rows = [[None] * W for _ in range(H)]
    dice = random.Random(f"{element} {which}")
    blades = [(dice.randrange(3, W - 3), dice.randrange(0, 18), dice.randrange(5, 10), dice.choice((-1, 1)), dice.random()) for _ in range(50)]
    if burnt:
        for x, up, _tall, way, roll in blades[::3]:
            for i in range(3):
                _put(rows, x + way * i, H - 2 - up - i // 2, STONE[0] if roll < 0.7 else WOOD[0])
    # The cushion of leaves: a dark mass with a ragged top, then its blades, back to front.
    closed = stage < 2 and not burnt
    across, high = CUSHION[0 if closed else 1]
    if green >= 0.6:
        for x in range(W):
            # Round at its top's ends and its foot's, so no clump shows a box's corners.
            side = min(1.0, abs(x + 0.5 - W / 2) / (across / 2))
            top = round((high * green - dice.randrange(5)) * (1.0 - side ** 3) ** 0.5)
            for up in range(round(7 * side ** 3), top):
                rows[H - 1 - up][x] = LEAF[0]
    for x, up, tall, way, roll in sorted(blades, key=lambda blade: -blade[1]):
        if roll >= green or (closed and (abs(x - W / 2) > across / 2 - 3 or up > high - 9)):
            continue
        for i in range(max(2, round(tall * min(1.0, green + 0.2)))):
            for wide in range(2 if i < tall * 0.6 else 1):
                _put(rows, x + way * (i // 3) + wide, H - 1 - up - i, LEAF[2 if i >= tall - 2 and roll > 0.6 else 1])
    if green >= 0.6:
        for n, (x, up, stem) in enumerate(FLOWERS[which]):
            if closed:
                x, up = W // 2 + (x - W // 2) * 5 // 8, up // 2
            _flower(rows, element, x, H - 1 - up, stem, stage, n < 3)
    if frost:
        for y in range(H):
            for x in range(W):
                if rows[y][x] is None or dice.random() > frost * 0.75:
                    continue
                old = rows[y][x]
                rows[y][x] = ICE[0] if old == LEAF[0] else (ICE[1] if old == LEAF[1] else STONE[2] if (x + y) % 3 else ICE[2])
        for x in range(2, W - 1, 5):
            for i in range(round(dice.randrange(5, 11) * frost)):
                _put(rows, x, H - 1 - i, ICE[2 if i % 3 else 1])
                _put(rows, x + 1, H - 1 - i, ICE[1])
    if fire:
        for n, (x, up, _stem) in enumerate(FLOWERS[which]):
            tall = round((22 if n % 2 else 17) * fire)
            for i in range(tall):
                half = round((5 if fire > 0.5 else 3) * (1.0 - i / tall) ** 0.8)
                for dx in range(-half, half + 1):
                    inner = abs(dx) < half - 1
                    _put(rows, x + dx, H - 1 - up - i, SPARK[2] if inner and i < tall * 0.3 else FIRE[2] if abs(dx) < half and i < tall * 0.6 else FIRE[1])
    for n in range(drops * 3):
        x, y = (n * 11 + which * 5 + drops * 3) % (W - 2) + 1, 6 + (n * 13 + drops * 9) % 30
        for i in range(3):
            _put(rows, x, y + i, PALETTE["Water"][2])
    return rows


def sheet(element: str) -> Canvas:
    canvas = Canvas(W * len(STAGES) * 2, H)
    for which in range(2):
        for frame in range(len(STAGES)):
            for y, row in enumerate(clump(element, which, frame)):
                at = (which * len(STAGES) + frame) * W
                canvas.pixels[y][at:at + W] = row
    return canvas


def looks() -> dict[Path, str]:
    """Every file drawn here, and its element."""
    return {COVER / f"{element}_bed/flowers@2x.png": element for element in HEADS}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, element in looks().items():
        data = sheet(element).png()
        if not args.check:
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/gardens_flowers_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
