# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The graveyard: a hill of staffs' graves under a full moon, in lilac and cold blue."""

from __future__ import annotations

import math

import numpy as np

from .. import plan
from ..paint import WIDE, X, Y, rgb
from . import heads
from .roads import road
from .sheet import INK, SEPIA, Sheet, block, heights, noise, oval, rim, ring, shape

MOON_X, MOON_Y = plan.MOON
MOON_R = plan.MOON_SIZE
# The great staffs along the crest: head, place, size, how high their heads stand over it.
GREAT = (("crook", 44, 1.7, 62), ("star", 118, 1.3, 48), ("ring", 197, 2.3, 76), ("claw", 283, 1.35, 44), ("moon", 340, 2.0, 68), ("leaf", 408, 1.3, 42))
# The brush's strokes over the sky: middle, half its height, from, to.
STROKES = ((62, 24, 120, 452), (102, 25, 96, 470), (144, 25, 60, 452), (186, 25, 52, 474), (228, 25, 40, 462), (270, 26, 34, 430))


def sky(s: Sheet) -> None:
    """The night in wide strokes round the moon, which is the bare paper."""
    s.begin(plan.GRAVEYARD, 201)
    night = np.zeros_like(s.touched)
    for y, half, left, right in STROKES:
        top = y - half + 7 * (noise(X / 40, 0, y, 3) - 0.5)
        foot = y + half + 7 * (noise(X / 30, 0, y + 1, 3) - 0.5)
        night |= (Y > top) & (Y < foot) & (X > left + 26 * noise(Y / 3.2, y, y + 2, 2)) & (X < right - 60 * noise(Y / 2.6, y, y + 3, 2))
    night &= ~oval(MOON_X, MOON_Y, MOON_R + 3, MOON_R + 3)
    s.bare(night, 0.35)
    s.wash(night, "#4c56b0", 0.82, 31, 0.4, 0.25, (0, 0))
    s.wash(night & (Y < 150 + 20 * noise(X / 50, 0, 35, 2)), "#5a52b0", 0.5, 33, 0.4, 0.3, (0, 0))
    s.wash(night & (Y > 214 + 24 * noise(X / 44, 0, 36, 2)), "#b48cd0", 0.4, 34, 0.4, 0.2, (0, 0))
    _moon(s)
    with s.pen("#fff0c8") as pen:
        for a in np.arange(0, math.tau, math.tau / 40):
            near = MOON_R + 10 + s.rng.uniform(-1, 1)
            far = near + s.rng.choice([5, 9, 14])
            pen.line([(MOON_X + r * math.cos(a), MOON_Y + r * math.sin(a)) for r in (near, far)], 1.6, False, 0.3)
        for _ in range(30):
            x, y = s.rng.integers(60, 440), s.rng.integers(48, 260)
            if math.hypot(x - MOON_X, y - MOON_Y) > MOON_R + 26:
                pen.line([(x - 2, y), (x + 3, y)], 1, False, 0)
                pen.line([(x, y - 2), (x, y + 3)], 1, False, 0)


def _moon(s: Sheet) -> None:
    disc = oval(MOON_X, MOON_Y, MOON_R, MOON_R)
    s.bare(disc, 0.7)
    s.wash(disc & ~oval(MOON_X - 12, MOON_Y - 10, MOON_R - 4, MOON_R - 4), "#e8c890", 0.6, 40, 0.3, 0.1, (0, 0))
    with s.pen() as pen:
        pen.line(ring(MOON_X, MOON_Y, MOON_R, count=40), 2.4, wobble=0.8)
        pen.line(ring(MOON_X, MOON_Y, MOON_R - 5, None, -0.6, 2.3, 26), 1, wobble=0.6)
    for dx, dy, wide, high in ((-32, -30, 28, 17), (-50, 12, 15, 21), (18, -26, 15, 11), (-18, 26, 20, 12), (44, 2, 12, 19), (20, 48, 17, 8)):
        x, y = MOON_X + dx, MOON_Y + dy
        s.wash(((X - x) / wide) ** 2 + ((Y - y) / high) ** 2 < 1 + 0.3 * (noise(X / 8, Y / 8, 41, 2) - 0.5), "#c4b4cc", 0.6, 42, 0.3, 0.4, (1, 1))
        with s.pen(SEPIA) as pen:
            pen.line(ring(x, y, wide, high, 0.2, 3.4, 12), 1, wobble=0.5)
    s.hatch(disc & ~oval(MOON_X - 12, MOON_Y - 12, MOON_R, MOON_R), 50, 4, 1, INK, 0.8)


def graves(s: Sheet) -> None:
    """The great staffs on the crest, faces cut in their knobs, and small ones far behind them."""
    s.begin(plan.GRAVEYARD, 202)
    with s.pen("#6a5a98", much=0.85) as pen:
        for i in range(15):
            x = 10 + i * 30 + s.rng.integers(-6, 7)
            y, high = plan.CREST[min(x, WIDE - 1)], s.rng.integers(26, 44)
            pen.line([(x, y + 4), (x + s.rng.uniform(-3, 3), y - high)], 1.6, False)
            heads.lines(pen, ("crook", "star", "ring", "moon", "leaf")[i % 5], x, y - high - 3, 0.62)
    for kind, x, size, tall in GREAT:
        _great(s, kind, x, size, tall)


def _great(s: Sheet, kind: str, x: float, k: float, tall: float) -> None:
    foot = float(plan.CREST[int(x)]) + 4
    top = foot - tall - 6 * k
    left = [(-4.4, None), (-3, 13), (-6.4, 12), (-6.8, 22), (-3.3, 25)]
    half = [(x + dx * k, foot + 2 if dy is None else top + dy * k) for dx, dy in left]
    body = shape([*half, (x - 4.4 * k, foot), (x + 4.4 * k, foot),
                  (x + 3.3 * k, top + 25 * k), (x + 6.8 * k, top + 22 * k), (x + 6.4 * k, top + 12 * k), (x + 3 * k, top + 11 * k), (x - 3 * k, top + 11 * k)])
    knob = oval(x, top + 17 * k, 8.2 * k, 7 * k)
    head = heads.held(kind, x, top, k)
    whole = body | knob | head
    if kind == "ring":
        s.bare(oval(x, top - 4 * k, 9 * k, 9 * k), 0.4)
    s.bare(whole, 0.55)
    s.wash(whole, "#8c84d0", 0.8, 60 + x, 0.35, 0.3, (1, 1))
    with s.pen(clip=~knob) as pen:
        pen.line([(x - 3.2 * k, top + 10 * k), (x - 3.4 * k, top + 26 * k), (x - 4.4 * k, foot)], 1.8)
        pen.line([(x + 3.2 * k, top + 10 * k), (x + 3.4 * k, top + 26 * k), (x + 4.6 * k, foot)], 2.4)
    with s.pen() as pen:
        pen.line(ring(x, top + 17 * k, 8.2 * k, 7 * k, count=18), 1.9)
        if kind not in ("ring", "crook"):
            heads.lines(pen, kind, x, top, k)
        for side in (-1, 1):
            middle = x + side * 4 * k
            pen.line([(middle - 2.4 * k, top + 17 * k), (middle, top + 19 * k), (middle + 2.4 * k, top + 17 * k)], 1.5)
        for y in (30, 34):
            pen.line([(x - 3.2 * k, top + y * k), (x + 3.5 * k, top + (y + 1) * k)], 1.3)
    s.outline(head, heavy=(1, 0))
    s.hatch(whole & (X > x + 1.5 * k), 65, 3.2, 1, INK, 1, 0.1)


def hill(s: Sheet) -> None:
    s.begin(plan.GRAVEYARD, 203)
    held = (Y > plan.CREST) & (Y < plan.LIP + 3) & (X < 562 + (Y - 440) * 0.15)
    s.bare(held, 0.5)
    rays = noise(np.arctan2(X - MOON_X, Y - 206) * 11, 0, 102, 2)
    s.wash(held, "#b494e6", 0.78, 71, 0.4, 0.2, (0, 2))
    s.wash(held & (rays < 0.5) & (Y > plan.CREST + 6), "#8c78d8", 0.6, 72, 0.3, 0.35, (0, 0))
    s.wash(held & (Y > plan.LIP - 26 - 10 * noise(X / 22, 0, 74, 2)), "#7c9cc8", 0.45, 75, 0.3, 0.2, (0, 0))
    with s.pen() as pen:
        pen.line(heights(plan.CREST, 0, 556, 10), 2.6, wobble=1)
    for _kind, x, k, _tall in GREAT:  # their long shades down the hill
        off, y = (x - MOON_X) * 0.8, float(plan.CREST[x]) + 6
        shade = (shape([(x - 3.4 * k, y), (x + 3.4 * k, y), (x + off + 6 * k, y + 62), (x + off - 6 * k, y + 62)]) | oval(x + off, y + 70, 9 * k, 8 * k)) & held
        s.wash(shade, "#6c5cb8", 0.7, 73, 0.3, 0.4, (0, 0))
        s.hatch(shade, 32, 5, 1, SEPIA, 0.7, 0.3)
    road(s, plan.GRAVEYARD, 8, "#ffe9b8")
    with s.pen("#3a2a60") as pen:
        for _ in range(120):
            x = int(s.rng.integers(6, 545))
            y = s.rng.uniform(plan.CREST[x] + 10, plan.LIP[x] - 4)
            for lean in (-2, 0, 2):
                pen.line([(x + lean, y), (x + lean * 1.8, y - s.rng.uniform(3, 6))], 1, False, 0.2)
    for x, y, kind in ((78, 346, 1), (160, 344, 0), (236, 338, 2), (300, 340, 1), (372, 344, 0), (432, 354, 1)):
        _stone(s, x, y, kind, 0.92)
    _tree(s, 486, 366, 0.62, -1)
    for x, y, kind in ((140, 392, 0), (186, 394, 1), (226, 390, 2), (296, 394, 0), (338, 396, 2), (384, 402, 1), (512, 446, 0)):
        _stone(s, x, y, kind)
    for x, y, kind in ((92, 436, 1), (134, 438, 0), (172, 439, 2), (216, 437, 1)):
        _stone(s, x, y, kind)
    _tree(s, 36, 434, 1.0)
    _fence(s)
    _open_grave(s)
    _house(s, 462, 455)


def _stone(s: Sheet, x: float, y: float, kind: int, k: float = 1.0) -> None:
    """A gravestone: 0 round, 1 square, 2 a staff's knob on a foot."""
    wide, high = 8 * k, 21 * k
    if kind == 0:
        outline = [(-1, 0), (-1, 0.6), (-0.6, 0.94), (0, 1), (0.6, 0.94), (1, 0.6), (1, 0)]
    elif kind == 1:
        outline = [(-1, 0), (-1.05, 1), (0.9, 1.05), (1, 0)]
    else:
        outline = [(-1, 0), (-0.8, 0.35), (-0.4, 0.45), (-0.4, 0.6), (0.4, 0.6), (0.4, 0.45), (0.8, 0.35), (1, 0)]
    held = shape([(x + a * wide, y - b * high) for a, b in outline])
    if kind == 2:
        held |= oval(x, y - high * 0.78, 7 * k, 7 * k)
    s.bare(held, 0.6)
    s.wash(held, "#a4b0dc", 0.65, int(x), 0.3, 0.3, (1, 1))
    s.outline(held, sides=((1, 0), (-1, 0), (0, -1)))
    s.put(np.roll(rim(held, ((1, 0),)), 1, 1), INK)
    with s.pen() as pen:
        if kind == 2:
            pen.line(ring(x, y - high * 0.78, 3 * k, count=9), 1.1)
        else:
            for a, b, c, d in ((-3, 0.66, 3, 0.68), (-2, 0.48, 3, 0.5), (0, 0.8, 0, 0.35)):
                pen.line([(x + a, y - high * b), (x + c, y - high * d)], 1, False)
        pen.line([(x - wide - 3, y + 1), (x + wide + 4, y + 1)], 1.4)
    s.hatch(held & (X > x + wide * 0.4), 70, 3, 1, INK, 0.9, 0.05)
    s.hatch(shape([(x - wide * 0.5, y + 1), (x + wide, y + 1), (x + wide + 10, y + 8), (x + 3, y + 8)]), 20, 3, 1, INK, 0.7, 0.1)


def _tree(s: Sheet, x: float, y: float, k: float, flip: int = 1) -> None:
    with s.pen() as pen:
        pen.line([(x, y), (x + 2 * flip * k, y - 22 * k), (x - 3 * flip * k, y - 44 * k), (x - k, y - 60 * k)], 7 * k)
        pen.line([(x - 10 * k, y + 2), (x, y - 6 * k), (x + 11 * k, y + 2)], 3.2 * k)

        def branch(start: tuple[float, float], angle: float, wide: float, more: int) -> None:
            long = s.rng.uniform(17, 25) * k * 0.8 ** (3 - more)
            end = (start[0] + long * math.cos(angle), start[1] + long * math.sin(angle))
            middle = ((start[0] + end[0]) / 2 + s.rng.uniform(-4, 4) * k, (start[1] + end[1]) / 2 + s.rng.uniform(-3, 3) * k)
            pen.line([start, middle, end], max(wide, 1), wobble=0.5)
            if more > 0:
                for turn in (-0.55, 0.5):
                    branch(end, angle + turn + s.rng.uniform(-0.2, 0.2), wide * 0.62, more - 1)

        for start, angle in (((x - 2 * flip * k, y - 42 * k), -2.5), ((x - k, y - 58 * k), -1.75), ((x - k, y - 52 * k), -0.75), ((x + k, y - 30 * k), -0.35)):
            branch(start, angle, 3.4 * k, 2)
    s.hatch(shape([(x + 1, y - 4), (x + 4 * k, y - 40 * k), (x + 8 * k, y - 4)]), 80, 3)


def _fence(s: Sheet) -> None:
    with s.pen() as pen:
        for y in (425, 440):
            pen.line([(308, y), (420, y + 3)], 1.4, False)
        for i in range(15):
            x, top = 310 + i * 7.8, 419 - (i % 2) * 2
            pen.line([(x, 447), (x, top)], 1.5, False, 0.3)
            pen.dot(x, top - 1, 1.4)


def _open_grave(s: Sheet) -> None:
    s.put(shape([(252, 431), (284, 430), (288, 440), (248, 441)]), INK)
    with s.pen() as pen:  # the spade
        pen.line([(296, 440), (292, 418)], 2, False)
        pen.line([(289, 417), (295, 416)], 2, False)
    heap = shape([(284, 442), (291, 434), (300, 432), (310, 442)], True)
    s.fill(heap, "#a87850", 0.8, 80)


def _house(s: Sheet, x: float, y: float) -> None:
    """The small house over the vaults' stairs, a light in its door."""
    walls = block(x - 26, y - 32, x + 26, y)
    roof = shape([(x - 32, y - 31), (x, y - 52), (x + 32, y - 31), (x + 32, y - 27), (x - 32, y - 27)])
    s.bare(walls | roof, 0.6)
    s.wash(walls, "#b0b4e0", 0.6, 81, 0.3, 0.3, (1, 1))
    s.wash(roof, "#5c60b0", 0.75, 82, 0.3, 0.3, (1, 1))
    door = shape([(x - 10, y), (x - 10, y - 16), (x - 6, y - 23), (x, y - 25), (x + 6, y - 23), (x + 10, y - 16), (x + 10, y)])
    s.put(door, INK)
    s.put(door & (Y > y - 13), rgb("#f09038"))
    s.put(door & (Y > y - 7), rgb("#ffd060"))
    with s.pen() as pen:
        pen.line([(x - 32, y - 30), (x, y - 52), (x + 32, y - 30)], 2.4, False)
        pen.line([(x - 32, y - 27), (x + 32, y - 27)], 1.8, False)
        for off in (-26, -20, 20, 26):
            pen.line([(x + off, y - 27), (x + off, y)], 1.6, False)
        pen.line([(x - 30, y + 1), (x + 32, y + 1)], 2.2, False)
        pen.line(ring(x, y - 37, 4, count=9), 1.3)
    s.hatch(walls & (X > x + 12), 60, 3)
    s.hatch(roof & (X > x + 2), 60, 4)

