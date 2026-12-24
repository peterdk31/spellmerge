#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' flowers (docs/milestones/castle-gardens.md, "The flower beds"), at 2x detail: one sheet a bed's
element, `content/cover/<element>_bed/flowers@2x.png`.

    python3 tools/gardens_flowers_art.py            # writes every file
    python3 tools/gardens_flowers_art.py --check    # fails when a file differs from what the rules draw

A sheet is two clumps of 24 frames, 24 x 24 units each, a clump a cell (16 units) of the bed: `STAGES` says what each
frame shows, and a kind's states (its `.tres`) name them by number. After them come `ALIVE` frames of each open clump, the
flowers' own life, played round while the bed is open: no sign stands by a bed (the owner, 2026-12-24), so the flowers say
their element. A tulip is a small flame that flickers, a frosted daisy glints and breathes cold over the soil, a kinked
spike throws an arc to its neighbour now and then. A clump's flowers stand in rows that go on into its neighbours'
(`CoverKind.in_rows`), over leaves that hide the soil; closed, it is a low clipped border, the rim of the bed.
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
        ("    2    ", "   221   ", "2  221  1", "22 2y21 1", "222yzy211", "22yzzy110", "21yzyy110", " 21yy110 ", "  11100  "),
    ),
    "frost": (
        ("   22  ", " 222221", " 22z221", " 12zy10", "  1110 ", "   00  "),
        ("   22 1  ", " 2 22 21 ", " 22zz221 ", "222zyy211", " 22yyx21 ", " 2212211 ", "  1 11 1 "),
    ),
    "lightning": (
        ("  221", " 221 ", "221  ", " 221 ", "  210", " 110 "),
        ("   222", "  222 ", " 222  ", "222211", " 12222", "  222 ", " 222  ", "221110", " 110  "),
    ),
}
PETALS = {"fire": ("Fire", "Spark"), "frost": ("Ice", "Spark"), "lightning": ("Arc", "Arc")}
# The daisy's petals are pale, its shade alone Ice.
DAISY = (ICE[1], ICE[2], PALETTE["Bone"][2])
# Where a clump's flowers stand, back to front: across, how far up the bed from its foot, the stem's height.
FLOWERS = (
    ((13, 20, 14), (24, 20, 14), (35, 20, 14), (13, 10, 14), (24, 10, 14), (35, 10, 14), (13, 0, 14), (24, 0, 14), (35, 0, 14)),
    ((13, 19, 14), (24, 20, 14), (35, 19, 14), (13, 10, 14), (24, 9, 14), (35, 10, 14), (13, 0, 14), (24, 0, 13), (35, 0, 14)),
)
# How wide a clump's leaves are and how high, closed (a cell of the border) and in flower.
CUSHION = ((32, 32), (32, 37))
# The frames of an open clump's own life.
ALIVE = 16
# Which way a tulip's tip leans, a step each two frames of its life.
FLICKER = (0, 1, 0, 0, 2, 0, 1, 2)


def _put(rows: Rows, x: int, y: int, colour: str) -> None:
    if 0 <= x < W and 0 <= y < H:
        rows[y][x] = colour


def _flower(rows: Rows, element: str, x: int, foot: int, stem: int, stage: int, back: bool, lean: int = 0) -> None:
    """One flower, its stem's foot at (x, foot); a flower at the back stands a shade darker on its stem. `lean`: which
    way a flame's tip flickers (0 up, 1 east, 2 west)."""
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
        off = (0, 1, -1)[lean] if dy < 3 else 0
        for dx, part in enumerate(line):
            if part != " ":
                _put(rows, left + dx + off, up + dy, heart[min(2, "xyz".index(part) + (1 if lean else 0))] if part in "xyz" else ramp[int(part)])


def clump(element: str, which: int, frame: int, alive: int = -1) -> Rows:
    """Frame `frame` of clump `which`: leaves, flowers, and what the frame's stage lays over them. `alive`: the frame of
    its life it is in, when it is open (-1: none)."""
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
        for x in range((W - across) // 2, (W + across) // 2):
            # Clipped straight as the border, its top ragged in flower.
            for up in range(high if closed else round((high - dice.randrange(5)) * green)):
                leaf = 0
                if closed:
                    # Small clipped leaves, the same close pattern from cell to cell.
                    leaf = (1, 1, 0, 0, 2, 1, 0, 0)[(x + (up // 2) * 3) % 8] if up % 4 != 3 else (0, 0, 1, 0)[(x + up) % 4]
                rows[H - 1 - up][x] = LEAF[leaf]
    for x, up, tall, way, roll in sorted(blades, key=lambda blade: -blade[1]):
        if closed or roll >= green or abs(x - W / 2) > across / 2 - 3:
            continue
        for i in range(max(2, round(tall * min(1.0, green + 0.2)))):
            for wide in range(2 if i < tall * 0.6 else 1):
                _put(rows, x + way * (i // 3) + wide, H - 1 - up - i, LEAF[2 if i >= tall - 2 and roll > 0.6 else 1])
    if green >= 0.6:
        for n, (x, up, stem) in enumerate(FLOWERS[which]):
            lean = FLICKER[(alive // 2 + n * 3) % len(FLICKER)] if alive >= 0 and element == "fire" else 0
            _flower(rows, element, x, H - 1 - up, stem, stage, n < 3, lean)
    if element == "frost" and stage == 3 and not (fire or burnt):
        _rime(rows, dice)
    if alive >= 0:
        _live(rows, element, which, alive)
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


def _rime(rows: Rows, dice: random.Random) -> None:
    """Hoarfrost on the leaves' tips."""
    for y in range(H):
        for x in range(W):
            if rows[y][x] == LEAF[2] or (rows[y][x] == LEAF[1] and dice.random() < 0.2):
                rows[y][x] = ICE[1 if dice.random() < 0.6 else 2]


def _live(rows: Rows, element: str, which: int, alive: int) -> None:
    """What an open clump does now and then: one of the two clumps alone, so few in a bed do it at once."""
    if element == "frost" and which == 0 and 4 <= alive < 8:
        # A glint on one flower, out and in again.
        x, y, far = 35, H - 1 - 10 - 17, (1, 3, 2, 1)[alive - 4]
        for d in range(-far, far + 1):
            _put(rows, x + d, y, PALETTE["Bone"][2])
            _put(rows, x, y + d, PALETTE["Bone"][2])
    if element == "frost" and which == 1:
        # Cold breath over the soil: a thin wisp that drifts east and thins out.
        long = min(alive, 15 - alive, 5)
        for i in range(long * 2):
            _put(rows, 6 + alive + i, H - 4 - (1 if i % 6 > 2 else 0) - alive // 6, ICE[2])
    if element == "lightning" and which == 0 and alive in (8, 9, 11):
        # An arc from one spike's tip to the next one's.
        left, right, y = 24, 35, H - 1 - 10 - 20
        for x in range(left, right + 1):
            up = (0, 2, 3, 1, -1, 0, 2, 4, 2, 1, 2, 0, 0)[(x - left + alive) % 13]
            _put(rows, x, y - up, PALETTE["Arc"][2])
            _put(rows, x, y - up + 1, PALETTE["Spark"][2])


def sheet(element: str) -> Canvas:
    """The stages of each clump, then each open clump's life."""
    canvas = Canvas(W * (len(STAGES) + ALIVE) * 2, H)
    for which in range(2):
        for frame in range(len(STAGES)):
            for y, row in enumerate(clump(element, which, frame)):
                at = (which * len(STAGES) + frame) * W
                canvas.pixels[y][at:at + W] = row
        for alive in range(ALIVE):
            at = (len(STAGES) * 2 + which * ALIVE + alive) * W
            for y, row in enumerate(clump(element, which, 0, alive)):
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
