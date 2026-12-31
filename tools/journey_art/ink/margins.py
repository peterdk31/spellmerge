# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What he scribbled round the map: staffs he thought of and struck out, sums, an arrow at the hole, a compass, blots,
and the ring his tea left."""

from __future__ import annotations

import math

import numpy as np

from .. import plan
from ..paint import X, Y, rgb
from . import heads
from .sheet import INK, RED, SOFT_INK, Sheet, noise, oval, ring

TEA = rgb("#9a5c30")
TRIED = (("crook", 64, 1.25), ("star", 52, 1.2), ("claw", 58, 1.35), ("leaf", 70, 1.35))


def margins(s: Sheet) -> None:
    s.begin(plan.HUB, 701, True)
    _tea(s, 1108, 140, 50)
    _tried(s, 826, 214)
    _sums(s)
    _compass(s, 1196, 232)
    for x, y, r in ((1064, 64, 8), (1078, 54, 3), (1052, 78, 2), (706, 20, 4), (716, 26, 1.6), (30, 560, 6), (22, 574, 2)):
        s.put(np.hypot(X - x, Y - y) < r + 1.6 * noise(np.arctan2(Y - y, X - x) * 2, 0, x, 2), INK)


def _tea(s: Sheet, x: float, y: float, r: float) -> None:
    far, ragged = np.hypot(X - x, (Y - y) * 1.02), noise(np.arctan2(Y - y, X - x) * 3, 0, 301, 3)
    s.put((np.abs(far - r) < 1.2 + 3.4 * ragged) & (ragged > 0.3), TEA, 0.42)
    s.put((np.abs(far - r + 4) < 1) & (ragged > 0.42), TEA, 0.35)
    s.put((far < r - 3) & (noise(X / 20, Y / 20, 302, 2) > 0.62), rgb("#c08a50"), 0.16)
    for at_x, at_y, size in ((1168, 186, 4), (1176, 197, 2), (1052, 196, 2.5)):
        s.put(oval(at_x, at_y, size, size), TEA, 0.45)


def _tried(s: Sheet, left: float, y: float) -> None:
    """Staffs he thought of: struck out, all but one."""
    for i, (kind, high, k) in enumerate(TRIED):
        x, top = left + i * 44, y - high
        with s.pen(SOFT_INK) as pen:
            pen.line([(x - 3.4, y), (x - 2.6, top + 22), (x - 3, top + 8)], 1.6)
            pen.line([(x + 3.6, y), (x + 3, top + 22), (x + 3, top + 8)], 2)
            pen.line([(x - 3.4, y), (x + 3.6, y)], 1.6, False)
            heads.lines(pen, kind, x, top - 4, k)
            for side in (-1, 1):
                pen.line(ring(x + side * 6, top + 20, 5.4, 6, count=14), 1.4, wobble=0.2)
                pen.dot(x + side * 6 + (2 if i < 3 else 0), top + (22 if i < 3 else 19), 1.4)
            for up in (10, 14):
                pen.line([(x - 3, y - up), (x + 4, y - up - 1)], 1.1, False)
    with s.pen(RED) as pen:
        for line in ([(806, 206), (828, 178), (846, 146)], [(852, 150), (870, 182), (890, 210)], [(892, 204), (916, 176), (932, 144)]):
            pen.line(line, 2.8, wobble=1)
        pen.line(ring(958, 174, 25, 52, -1.2, 5.7, 34), 2.4, wobble=1.4)


def _sums(s: Sheet) -> None:
    with s.pen(SOFT_INK) as pen:
        for x, y, count in ((834, 226, 9), (838, 238, 6), (1150, 38, 5), (1096, 40, 7), (1096, 52, 4)):
            for at in range(x, x + count * 7, 7):
                pen.line([(at, y), (at + 2, y - s.rng.uniform(2, 7)), (at + 4, y + s.rng.uniform(-1, 2)), (at + 6, y - 1)], 1.3, wobble=0.4)


def _compass(s: Sheet, x: float, y: float) -> None:
    """A hat for its north."""
    with s.pen(SOFT_INK) as pen:
        for r, wide in ((24, 1.6), (20, 1)):
            pen.line(ring(x, y, r, count=26), wide)
        for i in range(4):
            a = i * math.pi / 2 + 0.12
            pen.line([(x + r * math.cos(a + off), y + r * math.sin(a + off)) for r, off in ((30, 0), (5, 0.8), (5, -0.8))], 1.6, False, 0.2, close=True)
        pen.line([(x - 9, y - 33), (x - 3, y - 37), (x + 5, y - 52), (x + 7, y - 37), (x + 12, y - 33)], 1.8, close=True)
