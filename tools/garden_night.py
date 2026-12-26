# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What the castle gardens' art shares at night (docs/milestones/castle-gardens.md, "He is watching"): the moon, and
clipped yew under it. tools/gardens_art.py, gardens_lying_art.py, gardens_things_art.py and gardens_rim_art.py draw with
it. Python 3.10 and the standard library only."""

from __future__ import annotations

import math
import random
from typing import Callable

from sprite_rules import OUTLINE, PALETTE

Rows = list[list[str | None]]
# How a leaf-covered surface lies at a pixel: how far it leans east and south (-1 to 1), and how much lighter it is.
Lie = tuple[float, float, float]

YEW, MOONLIGHT, SLATE = PALETTE["Yew"], PALETTE["Moonlight"], PALETTE["Slate"]
# Clipped yew from its crevices to the leaves the moon is on.
NIGHT = (*YEW, *MOONLIGHT[:2])
# Where a leaf's light passes into the next of NIGHT.
STEPS = (0.16, 0.46, 0.84, 1.04)
# Where the moon stands: west and north, over one's shoulder.
MOON = (-0.42, -0.60, 0.68)


def rgb(name: str) -> tuple[int, int, int]:
    return (int(name[1:3], 16), int(name[3:5], 16), int(name[5:7], 16))


def blank(w: int, h: int) -> Rows:
    return [[None] * w for _ in range(h)]


def foliage(rows: Rows, lie: Callable[[int, int], Lie | None], seed: int, cell: int = 7, rough: float = 0.75,
            box: tuple[int, int, int, int] | None = None) -> None:
    """Clipped leaves drawn into `rows` wherever `lie` says how the surface lies (None: not there), inside `box`
    (left, top, right, bottom): small clumps, each lit by the moon by itself."""
    left, top, right, bottom = box or (0, 0, len(rows[0]), len(rows))
    dice = random.Random(f"yew {seed}")
    across, down = (right - left) // cell + 3, (bottom - top) // cell + 3
    clumps = [[(left + (gx - 1 + dice.random()) * cell, top + (gy - 1 + dice.random()) * cell, dice.uniform(-0.09, 0.09)) for gx in range(across)] for gy in range(down)]
    grain = [[dice.uniform(-0.12, 0.12) for _ in range((right - left) // 2 + 1)] for _ in range((bottom - top) // 2 + 1)]
    for y in range(top, bottom):
        for x in range(left, right):
            at = lie(x, y)
            if at is None:
                continue
            nx, ny, lift = at
            gx, gy = (x - left) // cell + 1, (y - top) // cell + 1
            best, bx, by, tone = 1e9, 0.0, 0.0, 0.0
            for row in clumps[max(0, gy - 1):gy + 2]:
                for cx, cy, own in row[max(0, gx - 1):gx + 2]:
                    dx, dy = x - cx, y - cy
                    far = dx * dx + dy * dy * 1.5
                    if far < best:
                        best, bx, by, tone = far, dx / cell, dy / cell, own
            ax, ay = nx + bx * rough, ny + by * rough
            az = math.sqrt(max(0.05, 1.3 - ax * ax - ay * ay))
            lit = (ax * MOON[0] + ay * MOON[1] + az * MOON[2]) / math.sqrt(ax * ax + ay * ay + az * az)
            lit = (lit - 0.55) * 1.5 + 0.5 + tone + grain[(y - top) // 2][(x - left) // 2] + lift
            rows[y][x] = NIGHT[sum(lit >= step for step in STEPS)]


# A leaf's four ways to lie, each a small picture: `l` its lit side, `b` its middle, `d` its side in shade.
LEAVES = (
    (" ll  ", "lbbb ", " bbbd", "  dd "),
    ("  ll ", " bbbl", "dbbb ", " dd  "),
    (" l ", "lbb", "lbd", "bbd", " d "),
    (" l ", "lbb", "bbb", "bdd", " d "),
)
SMALL = (("lb", " d"), ("bl", "d "), ("l", "b", "d"), ("lb", "bd"))


def leaf(rows: Rows, x: int, y: int, tone: int, turn: int, keep: tuple[int, int, int, int], leaves: tuple[tuple[str, ...], ...] = LEAVES) -> None:
    """One leaf at (x, y), lying one of four ways, its upper left lit and its lower right in shade, only inside
    `keep` (left, top, right, bottom)."""
    for dy, line in enumerate(leaves[turn]):
        for dx, part in enumerate(line):
            if part != " " and keep[0] <= x + dx < keep[2] and keep[1] <= y + dy < keep[3]:
                rows[y + dy][x + dx] = NIGHT[max(0, min(3, tone + {"l": 1, "b": 0, "d": -1}[part]))]


def sprinkled(rows: Rows, seed: int, share: float = 0.5) -> None:
    """The leaves of a yew drawn in `rows` broken up: small ones laid over it here and there, each about the shade its
    place had, so a clump reads as leaves and not as stone."""
    old, dice, h, w = [row[:] for row in rows], random.Random(f"sprinkled {seed}"), len(rows), len(rows[0])
    for gy in range(h // 3):
        for gx in range(w // 4):
            x, y, roll, turn = gx * 4 + dice.randrange(4), gy * 3 + dice.randrange(3), dice.random(), dice.randrange(4)
            if roll > share or any(not (px < w and py < h) or old[py][px] not in NIGHT for px in (x, x + 2) for py in (y, y + 2)):
                continue
            tone = NIGHT.index(old[y][x] or NIGHT[0])
            leaf(rows, x, y, min(2, tone) - (1 if roll < share * 0.3 and tone else 0), turn, (0, 0, w, h), SMALL)


def outlined(rows: Rows) -> Rows:
    """`rows` with the outer pixels of what is drawn there turned to outline."""
    h, w = len(rows), len(rows[0])
    edge = [(x, y) for y in range(h) for x in range(w) if rows[y][x] is not None and any(
        not (0 <= x + dx < w and 0 <= y + dy < h) or rows[y + dy][x + dx] is None for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))]
    for x, y in edge:
        rows[y][x] = OUTLINE
    return rows


def lay(under: Rows, over: Rows, at_x: int = 0, at_y: int = 0) -> None:
    for y, row in enumerate(over):
        if 0 <= y + at_y < len(under):
            for x, colour in enumerate(row):
                if colour is not None and 0 <= x + at_x < len(under[0]):
                    under[y + at_y][x + at_x] = colour


def ball(rows: Rows, cx: float, cy: float, rx: float, ry: float, seed: int, cell: int = 6) -> None:
    """A clipped ball of yew at (cx, cy), in its own outline."""
    x0, y0 = math.floor(cx - rx) - 1, math.floor(cy - ry) - 1
    own = blank(math.ceil(rx * 2) + 3, math.ceil(ry * 2) + 3)

    def lie(x: int, y: int) -> Lie | None:
        u, v = (x + x0 + 0.5 - cx) / rx, (y + y0 + 0.5 - cy) / ry
        return (u * 0.9, v * 0.8, 0.0) if u * u + v * v <= 1.0 else None

    foliage(own, lie, seed, cell)
    sprinkled(own, seed)
    lay(rows, outlined(own), x0, y0)


def cone(rows: Rows, cx: float, top: float, foot: float, half: float, seed: int, cell: int = 6) -> None:
    """A clipped cone of yew, `half` wide each way at its foot, in its own outline."""
    x0, y0 = math.floor(cx - half) - 1, math.floor(top) - 1
    own = blank(math.ceil(half * 2) + 3, math.ceil(foot - top) + 3)

    def lie(x: int, y: int) -> Lie | None:
        down = (y + y0 + 0.5 - top) / (foot - top)
        if not 0.0 <= down <= 1.0:
            return None
        wide = half * down ** 0.85 * (1.0 if down < 0.94 else 1.0 - (down - 0.94) * 4) + 1.0
        u = (x + x0 + 0.5 - cx) / wide
        return (u * 0.95, 0.1 + (0.5 if down > 0.93 else 0.0), -0.08 * down) if abs(u) <= 1.0 else None

    foliage(own, lie, seed, cell)
    sprinkled(own, seed)
    lay(rows, outlined(own), x0, y0)
