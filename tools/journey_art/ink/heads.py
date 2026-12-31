# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Staffs' heads in pen: the great staffs that stand on the hill as its stones, the far ones, and the ones he tried in
the margin. Each is told round its middle (x, y), `s` times its size."""

from __future__ import annotations

import numpy as np

from ..paint import HIGH, WIDE, curve
from .raster import Marks
from .sheet import Pen, oval, ring, shape, star


def lines(pen: Pen, kind: str, x: float, y: float, s: float) -> None:
    if kind == "crook":
        pen.line([(x, y + 12 * s), (x - 2 * s, y + 2 * s), (x - 8 * s, y - 6 * s), (x - 2 * s, y - 13 * s),
                  (x + 8 * s, y - 11 * s), (x + 9 * s, y - 2 * s), (x + 3 * s, y - s)], 3.2 * s)
    elif kind == "ring":
        for radius, wide in ((11, 3.0), (6.5, 1.2)):
            pen.line(ring(x, y - 4 * s, radius * s, None, -1.1, 4.2), wide * s)
        pen.line([(x - 3 * s, y - 4 * s), (x, y - 9 * s), (x + 3 * s, y - 4 * s), (x, y + s)], 1.4, False, 0.3, close=True)
    elif kind == "moon":
        pen.line([(x + 5 * s, y - 15 * s), (x - 6 * s, y - 12 * s), (x - 10 * s, y - 2 * s), (x - 3 * s, y + 7 * s), (x + 8 * s, y + 5 * s)], 1.8 * s)
        pen.line([(x + 5 * s, y - 15 * s), (x - s, y - 8 * s), (x - 2 * s, y - s), (x + 2 * s, y + 3 * s), (x + 8 * s, y + 5 * s)], 1.6 * s)
    elif kind == "star":
        pen.line(star(x, y - 3 * s, 11 * s, 4.6 * s), 1.8 * s, False, 0.4, close=True)
    elif kind == "claw":
        for k in (-1, 1):
            pen.line([(x + 2 * k * s, y + 6 * s), (x + 9 * k * s, y - s), (x + 7 * k * s, y - 10 * s), (x + 2 * k * s, y - 13 * s)], 2.4 * s)
        pen.line([(x, y - 10 * s), (x + 3 * s, y - 4 * s), (x, y + 3 * s), (x - 3 * s, y - 4 * s)], 1.3, False, 0.3, close=True)
    else:  # a leaf
        pen.line([(x, y + 8 * s), (x - 7 * s, y - s), (x - s, y - 15 * s), (x + 6 * s, y - 2 * s)], 1.8 * s, close=True)
        pen.line([(x, y + 8 * s), (x - s, y - 12 * s)], 1)


def held(kind: str, x: float, y: float, s: float) -> np.ndarray:
    """The pixels of the same head."""
    if kind == "crook":
        marks = Marks()
        run = curve([(x + s, y + 12 * s), (x - 3 * s, y + 4 * s), (x - 8 * s, y - 5 * s), (x - 3 * s, y - 13 * s),
                     (x + 6 * s, y - 13 * s), (x + 9 * s, y - 6 * s), (x + 4 * s, y - 2 * s)], 3)
        marks.line(run, np.linspace(6.5 * s, 4 * s, len(run) - 1))
        return marks.mask
    if kind == "ring":
        return oval(x, y - 4 * s, 12.5 * s, 12.5 * s) & (~oval(x, y - 4 * s, 8 * s, 8 * s) | oval(x, y - 4 * s, 4.5 * s, 4.5 * s))
    if kind == "moon":
        return oval(x, y - 4 * s, 11 * s, 11 * s) & ~oval(x + 6 * s, y - 7 * s, 9 * s, 9 * s)
    if kind == "star":
        return shape(star(x, y - 3 * s, 11 * s, 4.6 * s))
    if kind == "claw":
        gem = shape([(x - 3 * s, y - 4 * s), (x, y - 11 * s), (x + 3 * s, y - 4 * s), (x, y + 3 * s)])
        return (oval(x, y - 4 * s, 9.65 * s, 10.7 * s) & ~oval(x, y - 4 * s, 7.6 * s, 8.5 * s)) | gem
    if kind == "leaf":
        return shape([(x, y + 8 * s), (x - 8 * s, y - s), (x - s, y - 15 * s), (x + 7 * s, y - 2 * s)], True)
    return np.zeros((HIGH, WIDE), bool)
