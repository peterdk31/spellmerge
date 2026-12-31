# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Things that grow, drawn in one way everywhere: rounds of leaves, palms, hedges, clipped bushes."""

from __future__ import annotations

import math

import numpy as np

from ..paint import curve
from .raster import Marks
from .sheet import INK, Point, Sheet, shape

HEDGE = "#46b078"


def leafy(s: Sheet, x: float, y: float, wide: float, high: float, colour: str, seed: int, much: float = 0.9) -> None:
    """A round of leaves: a scalloped pen line, a wash, its shaded side scribbled."""
    count = max(7, int(wide * 0.55)) * 4
    line = []
    for i in range(count):
        a, out = i / count * math.tau, 1 + 0.13 * abs(math.sin(i / 4 * math.pi))
        line.append((x + wide * out * math.cos(a), y + high * out * math.sin(a)))
    held = shape(line)
    s.bare(held, 0.6)
    s.wash(held, colour, much, seed, 0.4, 0.25, (1, 1))
    with s.pen() as pen:
        pen.line(line, 1.7, False, 0.3, close=True)
    with s.pen(clip=held) as pen:
        for _ in range(int(wide * 0.9)):
            dx, dy = s.rng.uniform(-0.6, 1), s.rng.uniform(-0.2, 1)
            if dx + dy * 1.2 > 0.35:
                pen.line([(x + dx * wide - 3, y + dy * high), (x + dx * wide - 1, y + dy * high + 2.4),
                          (x + dx * wide + 1, y + dy * high), (x + dx * wide + 3, y + dy * high + 2.4)], 1.2, wobble=0.2)
        for _ in range(int(wide * 0.22)):
            ax, ay = x + s.rng.uniform(-0.7, 0.2) * wide, y + s.rng.uniform(-0.7, 0) * high
            pen.line([(ax - 3, ay), (ax, ay - 2.4), (ax + 3, ay)], 1, wobble=0.2)


def palm(s: Sheet, x: float, y: float, k: float, lean: int = 1) -> None:
    top_x, top_y = x + lean * 12 * k, y - 58 * k
    marks = Marks()
    run = curve([(x, y), (x + lean * 2 * k, y - 28 * k), (top_x, top_y)], 3)
    marks.line(run, np.linspace(9 * k, 5 * k, len(run) - 1))
    trunk = marks.mask
    s.fill(trunk, "#d08848", 0.85, 221, heavy=(1, 0))
    with s.pen(clip=trunk) as pen:
        for i in range(12):
            pen.line([(x - 26 * k, y - i * 5 * k), (x + 26 * k, y - i * 5 * k - 2)], 1.1, False, 0.2)
    for angle in (-2.9, -2.45, -1.9, -1.25, -0.7, -0.25, 0.2, 3.3):
        long = s.rng.uniform(30, 40) * k
        middle = (top_x + long * 0.55 * math.cos(angle), top_y + long * 0.62 * math.sin(angle) - 5 * k)
        spine = curve([(top_x, top_y), middle, (top_x + long * math.cos(angle), top_y + long * 0.72 * math.sin(angle) + 12 * k)], 3)
        under = []
        for i, (px, py) in enumerate(spine[::-1]):
            along = 1 - i / len(spine)
            under.append((px + (2 if i % 2 else -1) * k, py + (9 if i % 2 else 4) * k * math.sin(min(along * 3.4, 3.1))))
        s.fill(shape([(px, py - 2 * k) for px, py in spine] + under), "#50b050", 0.92, 222)
        with s.pen() as pen:
            pen.line([tuple(p) for p in spine], 1.3, wobble=0.2)


def hedge(s: Sheet, points: list[Point], high: float, seed: int, toothed: bool = False) -> None:
    foot = curve(points, 3)
    top = [(x, y - high - (4 if toothed and (i // 3) % 2 else 0)) for i, (x, y) in enumerate(foot)]
    base = [tuple(p) for p in foot]
    held = shape([*top, *base[::-1]])
    s.bare(held, 0.6)
    s.wash(held, HEDGE, 0.9, seed, 0.35, 0.25, (1, 1))
    with s.pen() as pen:
        pen.line(top, 1.8, False, 0.35)
        pen.line(base, 1.8, wobble=0.4)
        pen.line([top[0], base[0]], 1.6, False)
        pen.line([top[-1], base[-1]], 2, False)
    with s.pen(clip=held) as pen:
        for x, y in base[::2]:
            pen.line([(x - 2, y - high * 0.35), (x, y - high * 0.2), (x + 2, y - high * 0.35)], 1.1, wobble=0.2)


def clipped(s: Sheet, x: float, y: float, cone: bool) -> None:
    """A bush cut to a cone, or to three balls."""
    if not cone:
        for r, up in ((8, 7), (6, 19), (4, 28)):
            leafy(s, x, y - up, r, r * 0.92, HEDGE, int(x) + up)
        return
    held = shape([(x - 9, y - 3), (x, y - 34), (x + 9, y - 3)])
    s.bare(held, 0.6)
    s.wash(held, HEDGE, 0.9, int(x), 0.35, 0.25, (1, 1))
    with s.pen() as pen:
        pen.line([(x - 9, y - 3), (x - 7, y - 12), (x - 3, y - 24), (x, y - 34), (x + 4, y - 23), (x + 7, y - 12), (x + 9, y - 3)], 1.7)
        pen.line([(x - 9, y - 3), (x + 9, y - 3)], 1.5)
        pen.line([(x - 4, y - 2), (x - 3, y + 2), (x + 3, y + 2), (x + 4, y - 2)], 1.8, False)
    s.hatch(held & (np.arange(held.shape[1]) > x + 1), 75, 3, 1, INK, 0.9, 0.1)
