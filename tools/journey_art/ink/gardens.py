# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens on their plateau: mown in stripes, a glasshouse, a pond, his statue, hedges and lamps."""

from __future__ import annotations

import numpy as np

from .. import plan
from ..paint import X, Y
from .green import clipped, hedge
from .roads import road, track
from .sheet import INK, SEPIA, Point, Sheet, block, heights, noise, oval, ring, shape

GLASS = ((848, 34, 20, 13), (928, 34, 20, 13), (888, 25, 30, 27))  # each room: middle, half its width, its walls' height, its roof's
GLASS_FOOT = 318
BEDS = ((846, 372, 26, 9, "#f04838"), (800, 360, 20, 7, "#fff4ff"), (1062, 368, 20, 7, "#ffa030"), (930, 342, 22, 4, "#d070e8"))


def gardens(s: Sheet) -> None:
    s.begin(plan.GARDENS, 601)
    lawn = (Y > plan.PLATEAU_BACK) & (Y < plan.PLATEAU_LIP + 1) & (X > 700 + np.abs(Y - 340) * 0.25) & (X < 1140)
    s.bare(lawn, 0.6)
    s.wash(lawn, "#9ce070", 0.75, 251, 0.35, 0.25, (1, 1))
    mown = (X - 850) / (1 + (Y - 280) / 150 * 0.55)
    s.wash(lawn & (np.mod(np.floor(mown / 15), 2) < 1), "#7cc868", 0.55, 252, 0.2, 0.2, (0, 0))
    with s.pen() as pen:
        pen.line(heights(plan.PLATEAU_BACK, 704, 1138, 10), 2.2)
    for points, wide in (([(752, 344), (820, 340), (888, 334), (980, 332), (1070, 344)], 4), ([(894, 404), (890, 370), (888, 340), (888, 326)], 5)):
        path = track(points, wide * 1.4, wide * 0.7) & lawn
        s.bare(path, 0.4)
        s.outline(path, SEPIA)
    road(s, plan.GARDENS, 7, "#fff0cc")
    _pond(s)
    _glasshouse(s)
    for points, high in (([(966, 302), (1040, 306), (1104, 332)], 10), ([(984, 316), (1040, 320)], 8), ([(1006, 330), (1072, 336)], 8), ([(712, 344), (740, 336)], 8)):
        hedge(s, points, high, int(points[0][0]))
    for bed in BEDS:
        _flowers(s, *bed)
    for x, y, cone in ((868, 334, True), (908, 334, True), (728, 364, True), (1040, 354, False), (822, 340, False)):
        clipped(s, x, y, cone)
    for x, y in ((764, 336), (1010, 350)):
        _lamp(s, x, y)
    _statue(s, 834, 394)
    for x, y, cone in ((908, 394, True), (1030, 392, False), (786, 402, True)):
        clipped(s, x, y, cone)
    for left, right in ((716, 846), (866, 958), (982, 1050)):
        hedge(s, heights(plan.PLATEAU_LIP, left, right + 1, 10, 1), 13, left, True)
    for x, y in ((776, 404), (870, 416), (940, 396), (1020, 412), (1098, 392)):
        _lamp(s, x, y)


def _pond(s: Sheet) -> None:
    stone, water = oval(962, 366, 56, 19), oval(962, 365, 50, 15)
    s.fill(stone, "#dcd4f0", 0.4, 256, 0.7)
    s.bare(water, 0.6)
    s.wash(water, "#30b4d4", 0.95, 253, 0.4, 0.3, (0, 0))
    s.outline(water)
    s.put(oval(944, 363, 9, 4), "#f8fcff")
    with s.pen("#145a80", water) as pen:
        for x, y in ((968, 372), (988, 362), (934, 372), (948, 374)):
            pen.line([(x - 7, y), (x + 7, y)], 1.2)
    for x, y in ((980, 358), (990, 369)):
        s.fill(oval(x, y, 5.5, 2.6), "#58c060", 1, 257, 0.2)
        s.put(oval(x + 1, y - 1, 1.6, 1.2), "#ff90b8")


def _glasshouse(s: Sheet) -> None:
    foot = GLASS_FOOT
    for x, half, high, bow in GLASS:
        roof = foot - high + 2 - bow * np.sqrt(np.clip(1 - np.clip((X - x) / half, -1, 1) ** 2, 0, 1))
        held = (np.abs(X - x) < half) & (Y > roof) & (Y < foot)
        s.bare(held, 0.75)
        s.wash(held, "#90e4e0", 0.7, x, 0.4, 0.3, (1, 1))
        s.wash(held & (Y > foot - 6 - 15 * noise(X / 5, 0, x, 2)), "#4cb050", 0.85, 254, 0.3, 0.2, (0, 0))
        s.outline(held, heavy=(0, 1), sides=((1, 0), (-1, 0), (0, -1)))
        with s.pen(clip=held) as pen:
            for k in (-0.66, -0.33, 0, 0.33, 0.66):
                pen.line([(x + k * half, foot), (x + k * half, foot - high + 2),
                          (x + k * half * 0.55, foot - high - bow * 0.6), (x, foot - high - bow + 2)], 1.1, wobble=0.2)
            pen.line([(x - half, foot - high + 2), (x + half, foot - high + 2)], 1.5, False, 0.3)
    s.put(block(883, 303, 893, foot - 1), "#ffd050")
    with s.pen() as pen:
        pen.line([(812, foot), (964, foot)], 2.2, False, 0.4)
        pen.line([(888, 263), (888, 252)], 2.2, False)
        pen.line([(882, foot), (882, 304), (888, 299), (894, 304), (894, foot)], 1.8, False, 0.2)


def _flowers(s: Sheet, x: float, y: float, wide: int, high: int, colour: str) -> None:
    bed = shape([(x - wide, y - high), (x + wide, y - high), (x + wide + 3, y + high), (x - wide - 3, y + high)])
    s.fill(bed, "#8a5848", 0.85, 5, 0.3)
    spots = [(x + i + s.rng.uniform(-1, 1), y + j) for i in range(-wide + 4, wide - 1, 6) for j in range(-high + 3, high, 5)]
    with s.pen("#2c6a48", bed) as pen:
        for at_x, at_y in spots:
            pen.line([(at_x, at_y), (at_x, at_y + 4)], 1, False, 0)
    with s.pen(colour, bed) as pen:
        for at_x, at_y in spots:
            pen.dot(at_x, at_y, 1.8)


def _lamp(s: Sheet, x: float, y: float) -> None:
    for r, much in ((17, 0.5), (10, 0.7)):
        s.put(np.hypot(X - x, Y - y + 22) < r - 4 * noise(X / 4, Y / 4, 3, 2), "#ffe480", much)
    with s.pen() as pen:
        pen.line([(x, y), (x, y - 18)], 2, False, 0.2)
        pen.line([(x - 4, y - 27), (x, y - 31), (x + 4, y - 27)], 2, False, 0.1)
    s.put(block(x - 3.4, y - 27, x + 3.4, y - 18), INK)
    s.put(block(x - 2, y - 26, x + 2, y - 19), "#ffb830")


def _statue(s: Sheet, x: float, y: float) -> None:
    """Himself in stone, as he sees himself."""
    robe: list[Point] = [(x - 15, y), (x - 11, y - 34), (x - 6, y - 44), (x + 6, y - 44), (x + 12, y - 34), (x + 15, y)]
    hat: list[Point] = [(x - 13, y - 45), (x - 4, y - 52), (x + 2, y - 74), (x + 6, y - 52), (x + 14, y - 45)]
    plinth: list[Point] = [(x - 19, y), (x + 19, y), (x + 19, y + 7), (x - 19, y + 7)]
    held = shape(robe) | shape(hat)
    s.bare(held | shape(plinth), 0.7)
    s.wash(held | shape(plinth), "#b4b4e8", 0.7, 255, 0.3, 0.3, (1, 1))
    with s.pen() as pen:
        pen.line(robe, 2, False, 0.5)
        pen.line(hat, 2, False, 0.5, close=True)
        pen.line([(x - 5, y - 42), (x - 6, y - 26), (x, y - 14), (x + 6, y - 26), (x + 5, y - 42)], 1.4)
        pen.line([(x - 3, y - 39), (x - 1, y - 38)], 1.5)
        pen.line([(x + 2, y - 38), (x + 4, y - 39)], 1.5)
        pen.line(plinth, 1.8, False, 0.3, close=True)
    s.hatch(held & (X > x + 4), 66, 3.2)
    with s.pen(SEPIA) as pen:
        pen.line(ring(x, y + 3, 5, 1.5, count=8), 1)
