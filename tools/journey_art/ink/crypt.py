# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The vaults: the ground cut open under the hill, two long halls in it full of candles, their stairs and their dead."""

from __future__ import annotations

import math

import numpy as np

from .. import plan
from ..paint import WIDE, X, Y
from .sheet import INK, SEPIA, Sheet, block, heights, moved, noise, oval, ring, shape

# Each hall: left, right, where its vaults spring, their rise, its floor, and which of its bays have a door.
HALLS = ((118, 448, 512, 26, 548, 1), (54, 468, 610, 30, 654, 0))
BAYS = 5
LIGHTS = ((430, 649), (298, 649), (224, 649), (64, 649), (174, 544), (330, 544), (358, 544), (132, 544))
STAIRS = ((86, 654, 158, 548), (384, 548, 460, 450))
CANDLES = ((-5, 9), (0, 13), (5, 7))


def earth(s: Sheet) -> None:
    """The ground's cut face, its stones and roots, rocks hanging under it."""
    s.begin(plan.CRYPT, 101)
    held = (Y >= plan.LIP) & (Y < plan.UNDER) & (X < 806)
    s.bare(held, 0.25)
    s.wash(held, "#dc9a5c", 0.75, 101, 0.5, 0.2, (0, 0))
    s.wash(held & (Y < plan.LIP + 16 + 14 * noise(X / 26, 0, 104, 2)), "#a8683c", 0.55, 105, 0.4, 0.2, (0, 0))
    s.wash(held & (Y > plan.UNDER - 26 - 10 * noise(X / 20, 0, 102, 2)), "#8870a8", 0.65, 103, 0.4, 0.3, (0, 0))
    with s.pen(SEPIA, held) as pen:
        for down in (24, 52, 82, 116, 152, 190):
            x = 6
            while x < 800:
                long = int(s.rng.integers(30, 110))
                run = [(q, plan.LIP[min(q, WIDE - 1)] + down + 5 * math.sin(q / 37 + down)) for q in range(x, min(x + long, 800), 9)]
                if len(run) > 1:
                    pen.line(run, 1.1)
                x += long + int(s.rng.integers(8, 46))
        for _ in range(150):
            x = int(s.rng.integers(8, 800))
            if plan.UNDER[x] - plan.LIP[x] <= 50:
                continue
            y, r = s.rng.uniform(plan.LIP[x] + 14, plan.UNDER[x] - 26), s.rng.uniform(3, 9)
            pen.line(ring(x, y, r * 1.2, r * 0.75, s.rng.uniform(0, 3), s.rng.uniform(4, 7), 9), 1.3)
            if r > 6:
                pen.line([(x + 1, y + r * 0.4), (x + r * 0.8, y)], 1)
    with s.pen(clip=held) as pen:
        for x in range(8, 806, 21):
            y, high = float(plan.UNDER[min(x + 10, WIDE - 1)]), s.rng.uniform(16, 28)
            pen.line([(x, y), (x + s.rng.uniform(-3, 3), y - high * 0.6), (x + 9, y - high), (x + 18, y - high * 0.7), (x + 21, y)], 1.8)
    s.hatch(held & (Y > plan.UNDER - 9), 62, 3.4, 1.2, INK, 1, 0.1)
    with s.pen() as pen:
        pen.line(heights(plan.UNDER, 4, 806, 6), 2.6, False, 0.8)
        pen.line(heights(plan.LIP, 0, 566, 7), 2.2, False, 0.7)
        for x in range(2, 562, 4):
            pen.line([(x, plan.LIP[x]), (x + s.rng.uniform(-2, 2), plan.LIP[x] + s.rng.uniform(4, 10))], 1.2, False, 0.2)
        pen.line([(806, 643), (802, 656), (807, 672), (800, 688), (803, 707)], 2.4)
    with s.pen(SEPIA) as pen:
        for x in (24, 70, 196, 330, 404, 520, 700, 742):
            root = [(float(x), float(plan.LIP[x]) + 6)]
            for _ in range(4):
                root.append((root[-1][0] + s.rng.uniform(-11, 11), root[-1][1] + s.rng.uniform(6, 12)))
            pen.line(root, 2.4)


def _hall(left: float, right: float, spring: float, rise: float, floor: float) -> np.ndarray:
    along = (X - left) / (right - left) * BAYS
    bow = np.sqrt(np.clip(1 - (2 * (along - np.floor(along)) - 1) ** 2, 0, 1)) ** 0.8
    return (X > left) & (X < right) & (Y > spring - rise * bow) & (Y < floor)


def vaults(s: Sheet) -> None:
    s.begin(plan.CRYPT, 102)
    mouth = (X > 446) & (X < 500) & (Y < 654) & ((Y > 628) | oval(474, 628, 27, 26))
    low = shape([(86, 654), (158, 548), (158, 500), (120, 520), (66, 620), (66, 654)])
    high = shape([(384, 548), (460, 455), (460, 450), (424, 462), (364, 520), (364, 548)])
    hollow = low | high | mouth
    for left, right, spring, rise, floor, _doors in HALLS:
        hollow |= _hall(left, right, spring, rise, floor)
    wall = hollow.copy()
    for dx, dy in ((0, -7), (6, -4), (-6, -4), (6, 0), (-6, 0), (0, 7)):
        wall |= moved(hollow, dx, dy)
    wall &= ~hollow & (Y > plan.LIP + 4)
    s.bare(wall | hollow, 0.55)
    s.wash(wall, "#d8bcd0", 0.55, 111, 0.2, 0.2, (0, 0))
    s.wash(hollow, "#4a50a0", 0.9, 112, 0.35, 0.25, (0, 0))
    for x, y in LIGHTS:  # the wash was never laid there
        far = np.hypot((X - x) / 34, (Y - y + 8) / 27) + (noise(X / 5, Y / 5, 113, 2) - 0.5) * 0.35
        for lim, colour, much in ((1, "#f0a050", 0.7), (0.62, "#ffd070", 0.85), (0.33, "#fff4c8", 0.95)):
            s.put(hollow & (far < lim), colour, much)
    s.outline(hollow, heavy=(0, 1))
    joints = ((np.mod(X + np.floor(Y / 8) * 5, 11) < 1.1) | (np.mod(Y, 8) < 1)) & (noise(X / 4, Y / 4, 114, 2) > 0.36)
    s.put(wall & joints, SEPIA)
    s.outline(wall | hollow)
    for hall in HALLS:
        _furnish(s, hollow, *hall)
    for stair in STAIRS:
        _stairs(s, *stair)
    _moonlight(s, hollow)
    for x, y in LIGHTS:
        _candles(s, x, y)
    for x, y in ((358, 649), (182, 649), (204, 544)):
        _coffin(s, x, y)
    for x, y, k in ((406, 648, 1.0), (396, 649, 0.75), (308, 544, 0.8), (242, 544, 0.9)):
        jar = oval(x, y - 7 * k, 7 * k, 7 * k)
        s.fill(jar, "#48b0a8", 0.75, 119)
        with s.pen() as pen:
            pen.line([(x - 4 * k, y - 15 * k), (x + 4 * k, y - 15 * k)], 2, False)


def _furnish(s: Sheet, hollow: np.ndarray, left: float, right: float, spring: float, _rise: float, floor: float, doors: int) -> None:
    bay = (right - left) / BAYS
    for i in range(BAYS):
        x = left + bay * (i + 0.5)
        if i % 2 == doors:
            half = bay * 0.18
            s.put(block(x - half, spring + 8, x + half, floor - 7) | (oval(x, spring + 8, half, half) & (Y <= spring + 8)), INK)
        else:
            s.hatch(hollow & (np.abs(X - x) < bay * 0.3) & (Y > spring - 10) & (Y < spring + 6), 0, 4, 1, INK, 0.7, 0.45)
    with s.pen(clip=hollow) as pen:
        for i in range(1, BAYS):
            x = left + bay * i
            pillar = block(x - 5, spring, x + 5, floor - 6)
            s.bare(pillar, 0.6)
            s.wash(pillar, "#b4a8e0", 0.6, 115, 0.2, 0.1, (0, 0))
            s.put(pillar & (X > x + 1), INK, 0.45)
            pen.line([(x - 5, spring), (x - 5, floor - 5)], 1.5, False, 0.3)
            pen.line([(x + 5, spring), (x + 5, floor - 5)], 2.2, False, 0.3)
            for y in (spring - 2, floor - 6):
                pen.line([(x - 8, y), (x + 8, y)], 2.4, False, 0.3)
    ground = block(left, floor - 6, right + (30 if floor > 600 else 0), floor + 1)
    s.bare(ground, 0.6)
    s.wash(ground, "#d4c4e4", 0.5, 116, 0.2, 0.1, (0, 0))
    s.outline(ground, sides=((0, 1), (0, -1)))


def _stairs(s: Sheet, foot_x: float, foot_y: float, top_x: float, top_y: float) -> None:
    count = 13
    run, rise = (top_x - foot_x) / count, (top_y - foot_y) / count
    steps = [(foot_x, foot_y)]
    for i in range(count):
        steps += [(foot_x + run * i, foot_y + rise * (i + 1)), (foot_x + run * (i + 1), foot_y + rise * (i + 1))]
    held = shape([*steps, (top_x, top_y + 18), (foot_x + 16, foot_y)])
    s.bare(held, 0.6)
    s.wash(held, "#d4c4e4", 0.55, 117, 0.2, 0.1, (0, 0))
    with s.pen() as pen:
        pen.line(steps, 1.7, False, 0.25)
        pen.line([(top_x, top_y + 18), (foot_x + 16, foot_y)], 1.4, False, 0.4)
    s.hatch(held & (Y > foot_y + (top_y - foot_y) * (X - foot_x) / (top_x - foot_x) + 7), 60, 3)


def _moonlight(s: Sheet, hollow: np.ndarray) -> None:
    """What falls through the open grave, down to the lower hall's floor."""
    beam = shape([(261, 442), (276, 442), (274, 648), (228, 648)]) & (((Y > 442) & (Y < 488)) | hollow | ((Y > 548) & (Y < 586)))
    s.put(beam, "#dfe8ff", 0.62)
    with s.pen() as pen:
        pen.sketch([(261, 442), (228, 648)], 0.3)
        pen.sketch([(276, 442), (274, 648)], 0.3)


def _candles(s: Sheet, x: float, y: float) -> None:
    with s.pen("#fff6d8") as pen:
        for dx, high in CANDLES:
            pen.line([(x + dx, y), (x + dx, y - high)], 2.6, False, 0, False)
    with s.pen() as pen:
        for dx, high in CANDLES:
            pen.line([(x + dx + 2, y), (x + dx + 2, y - high)], 1, False, 0)
    with s.pen("#e8581c") as pen:
        for dx, high in CANDLES:
            pen.line([(x + dx, y - high - 1), (x + dx, y - high - 5)], 2.2, False, 0)


def _coffin(s: Sheet, x: float, y: float) -> None:
    corners = [(x - 20, y - 9), (x + 12, y - 11), (x + 19, y - 6), (x + 13, y), (x - 20, y)]
    held = shape(corners)
    s.bare(held, 0.5)
    s.wash(held, "#c8683c", 0.85, 118, 0.3, 0.2, (0, 0))
    with s.pen() as pen:
        pen.line(corners, 1.7, False, 0.3, close=True)
        pen.line([(x - 15, y - 5), (x + 7, y - 6)], 1, False)
        pen.line(ring(x + 10, y - 6, 2.5, count=8), 1)

