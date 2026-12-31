# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The shaft from the hole in his carpet down to the hub, and the hub: a piece of grass in his whole pot of ink, with
the rune circle the party stands before."""

from __future__ import annotations

import math

import numpy as np

from .. import plan
from ..paint import X, Y, curve, hash2
from . import heads
from .raster import Marks
from .sheet import GROUND, INK, SIDES, TOOTH, Sheet, noise, oval, rim, ring, shape

LEFT, RIGHT = plan.SHAFT - plan.SHAFT_HALF, plan.SHAFT + plan.SHAFT_HALF
STONE = "#b4a8e0"
RUNE = "#16b0c4"
# The rune circle's middle and its size; the grass it lies on is wider all round, with room for the party before it.
CIRCLE_X, CIRCLE_Y, CIRCLE_R, FLAT = 616.0, 663.0, 45.0, 0.34
GRASS_X, GRASS_Y, GRASS_WIDE, GRASS_HIGH = 616.0, 667.0, 116.0, 37.0


def shaft(s: Sheet) -> None:
    """Its walls and its dark sides; what turns and falls in it is drawn live."""
    s.begin(plan.HUB, 401, True)
    row = np.floor(Y / 9)
    hollow = (X > LEFT + 6 * (hash2(row, Y * 0, 5) - 0.5)) & (X < RIGHT + 6 * (hash2(row, Y * 0, 6) - 0.5)) & (Y >= 257) & (Y < 604)
    walls = (X > LEFT - 10) & (X < RIGHT + 10) & (Y >= 257) & (Y < 606) & ~hollow
    s.bare(walls | hollow, 0.6)
    s.wash(walls, STONE, 0.7, 121, 0.4, 0.2, (0, 0))
    s.put(walls & ((np.mod(Y, 9) < 1) | (np.mod(X + row * 4, 10) < 1)), INK, 0.8)
    s.hatch(walls & (X > 610), 62, 3, 1, INK, 0.9, 0.05)
    aside = np.abs(X - 598) / plan.SHAFT_HALF
    s.wash(hollow, "#6a68b8", 0.55, 122, 0.3, 0.1, (0, 0))
    s.hatch(hollow & (aside > 0.62), 88, 2.4, 1, INK, 1, 0.05)
    s.hatch(hollow & (aside > 0.36) & (X > 600), 62, 4, 1, INK, 0.9, 0.15)
    s.hatch(hollow & (aside > 0.45) & (X < 600), 62, 5, 1, INK, 0.8, 0.25)
    sides = rim(hollow, ((1, 0), (-1, 0)))
    s.put(sides | np.roll(sides, 1, 1), INK)
    s.put(hollow & (np.abs(X - 598) < 13 - (Y - 257) * 0.018), "#fff0c8", np.where(TOOTH < 0.5, 0.75, 0.55))


# What was lost down the hole and caught on a ledge: the ledge's height and side, the thing's colour, its outline
# round the ledge's middle, and lines over it.
LOST = {
    "slipper": (332, -1, "#e03a30", [(-9, -1), (-8, -10), (-2, -10), (3, -5), (11, -4), (13, -1)], [[(-7, -9), (-3, -7)]]),
    "cup": (376, 1, "#f8f0dc", [(-7, -13), (7, -13), (4, -1), (-4, -1)], [[(-7, -10), (-12, -9), (-11, -4), (-5, -4)], [(-6, -12), (6, -12)]]),
    "book": (426, -1, "#20a0a8", [(-9, -3), (-7, -15), (11, -12), (9, 0)], [[(-8, -5), (9, -2)]]),
    "hat": (520, 1, "#6a48c8", [(-11, -1), (-5, -4), (-1, -15), (4, -4), (9, -1)], [[(-5, -5), (4, -5)]]),
    "duck": (556, -1, "#ffc02c", [(-9, -5), (-5, -9), (1, -9), (2, -15), (7, -16), (9, -12), (13, -11), (9, -9), (8, -3), (3, 0), (-5, 0)], [[(5, -13), (6, -13)]]),
}


def lost(s: Sheet, name: str) -> None:
    y, side, colour, outline, over = LOST[name]
    s.begin(plan.HUB, 410 + y, True)
    wall = LEFT if side < 0 else RIGHT
    ledge = [(wall, y), (wall - side * 17, y), (wall - side * 12, y + 6), (wall, y + 8)]
    s.fill(shape(ledge), STONE, 0.6, 3)
    x = wall - side * 8
    with s.pen() as pen:
        pen.line(ledge, 1.8, False, 0.3)
    s.fill(shape([(x + dx, y + dy) for dx, dy in outline]), colour, 0.95, 4, 0.8)
    with s.pen() as pen:
        for line in over:
            pen.line([(x + dx, y + dy) for dx, dy in line], 1.6, wobble=0.2)


def bridge(s: Sheet) -> None:
    """Planks on two ropes from the hill to the shore, over the shaft."""
    s.begin(plan.HUB, 402, True)
    count, left, right = 12, 558.0, 642.0

    def at(i: int, off: float = 0.0) -> tuple[float, float]:
        share = i / count
        return left + (right - left) * share, 466 + share * 8 + 9 * math.sin(share * math.pi) + off

    planks = shape([at(i, -5) for i in range(count + 1)] + [at(i, 5) for i in range(count, -1, -1)])
    s.bare(planks, 0.5)
    s.wash(planks, "#c87840", 0.85, 151, 0.3, 0.2, (0, 0))
    with s.pen() as pen:
        for off in (-5, 5):
            pen.line([at(i, off) for i in range(count + 1)], 1.8)
        for i in range(count + 1):
            pen.line([at(i, -5), at(i, 5)], 1.3, False, 0.2)
        for off, high in ((-5, 14), (5, 15)):
            pen.line([at(0, off - high), at(count // 2, off - high + 7), at(count, off - high)], 1.5)
            for i in range(0, count + 1, 3):
                pen.line([at(i, off), at(i, off - high + 4)], 1.8 if i in (0, count) else 1, False, 0.2)


def hub(s: Sheet) -> None:
    s.begin(plan.HUB, 403, True)
    _dark(s)
    grass = np.hypot((X - GRASS_X) / GRASS_WIDE, (Y - GRASS_Y) / GRASS_HIGH) < 0.97 + 0.06 * noise(X / 9, Y / 9, 144, 2)
    out = np.clip(1 - ((X - GRASS_X) / (GRASS_WIDE - 4)) ** 2, 0, 1)
    under = (np.abs(X - GRASS_X) < GRASS_WIDE - 4) & (Y > GRASS_Y) & (Y < GRASS_Y + 6 + GRASS_HIGH * out**0.5 + 15 * out * noise(X / 6, 0, 145, 3))
    s.bare(grass | under, 0.7)
    s.wash(under, "#a07cc8", 0.85, 146, 0.3, 0.2, (0, 0))
    s.hatch(under & ~grass, 82, 3, 1.2, INK, 1, 0.05)
    s.wash(grass, "#7cd068", 0.85, 147, 0.4, 0.3, (0, 0))
    s.wash(grass & (np.hypot((X - 590) / 80, (Y - 650) / 22) > 1.0), "#6cb488", 0.55, 148, 0.4, 0.2, (0, 0))
    s.outline(grass, heavy=(0, 1))
    with s.pen("#2c6a48", grass) as pen:
        for _ in range(110):
            x, y = GRASS_X + s.rng.uniform(-1, 1) * GRASS_WIDE, GRASS_Y + s.rng.uniform(-1, 1) * GRASS_HIGH
            if np.hypot((x - CIRCLE_X) / (CIRCLE_R + 7), (y - CIRCLE_Y) / ((CIRCLE_R + 7) * FLAT)) > 1:
                pen.line([(x, y), (x + s.rng.uniform(-2, 2), y - s.rng.uniform(3, 6))], 1, False, 0.1)
    _fallen_tower(s, 676, 646)
    _gong(s, 536, 653)
    _keeper(s, 640, 645)
    _cauldron(s, 706, 668)
    _circle(s)
    for x, y in ((505, 658), (489, 656)):  # stones of runes to the vaults' mouth
        s.put(oval(x, y, 7, 3.4), INK)
        s.put(oval(x, y, 5.4, 2.2), RUNE)
        s.put(oval(x, y, 1.8, 0.9), "#d8fff4")


def _dark(s: Sheet) -> None:
    """The void it floats in: ink poured out until the pot was empty."""
    far, ragged = np.hypot((X - 616) / 160, (Y - 666) / 66), noise(X / 16, Y / 10, 141, 3) - 0.5
    held = (Y > plan.UNDER - 1) & (far < 1 + ragged * 0.8) & (Y > 590)
    s.wash(held, "#3a3a90", 0.92, 142, 0.35, 0.25, (0, 0))
    s.wash(held & (far < 0.8 + ragged * 0.6), "#3c3478", 0.8, 143, 0.3, 0.2, (0, 0))
    with s.pen("#ffeec0") as pen:
        for _ in range(60):
            angle, out = s.rng.uniform(0, math.tau), s.rng.uniform(0.6, 1.02)
            x, y = 616 + 146 * out * math.cos(angle), 664 + 56 * out * math.sin(angle)
            if y > plan.UNDER[int(x)] + 4 and y < 706:
                pen.dot(x, y, s.rng.choice([0.4, 0.4, 1.0]))
    with s.pen("#ffeec0", much=0.7) as pen:  # what light comes down the shaft
        for x in (586, 594, 604, 612):
            for y in range(606 + int(x) % 5, 646, 7):
                pen.line([(x, y), (x + (x - 600) * 0.05, y + 4)], 1, False, 0.2)


def _circle(s: Sheet) -> None:
    """Cut into the grass, stone round it, its runes bright."""

    def round_of(radius: float) -> np.ndarray:
        return oval(CIRCLE_X, CIRCLE_Y, radius, radius * FLAT)

    slab = round_of(CIRCLE_R + 4)
    s.bare(slab, 0.8)
    s.wash(slab, "#c0b4e4", 0.7, 149, 0.25, 0.2, (0, 0))
    s.outline(slab, heavy=(0, 1))
    groove = round_of(CIRCLE_R) & ~round_of(CIRCLE_R - 12)
    s.put(groove, "#1c2c5c")
    turn = np.arctan2((Y - CIRCLE_Y) / FLAT, X - CIRCLE_X) / math.tau * 14
    step, within = np.floor(turn), turn - np.floor(turn)
    far = np.hypot(X - CIRCLE_X, (Y - CIRCLE_Y) / FLAT)
    stave = np.abs(within - 0.5) < 0.09
    arm = (np.abs(within - 0.5) < 0.30) & (np.abs(far - (CIRCLE_R - 6) - 3.4 * (hash2(step, step * 0, 3) - 0.5)) < 1.9)
    s.put(groove & (far < CIRCLE_R - 2) & (far > CIRCLE_R - 10) & (stave | arm), "#6ff4ee")
    well = round_of(CIRCLE_R - 15)
    s.put(well, RUNE)
    s.put(round_of(CIRCLE_R - 20), "#5ce0dc")
    s.put(round_of(CIRCLE_R - 28), "#d4fff4")
    for mask in (round_of(CIRCLE_R), round_of(CIRCLE_R - 12), well):
        s.outline(mask)


def _fallen_tower(s: Sheet, x: float, y: float) -> None:
    trunk = shape([(x - 26, y + 9), (x - 23, y - 12), (x + 20, y - 16), (x + 23, y + 8)])
    roof = shape([(x + 19, y - 20), (x + 46, y - 4), (x + 23, y + 13)])
    s.bare(trunk | roof, 0.7)
    s.wash(trunk, "#c0b4e4", 0.7, 148, 0.3, 0.2, (0, 0))
    s.wash(roof, "#e86830", 0.95, 149, 0.2, 0.2, (0, 0))
    for mask in (trunk, roof):
        s.outline(mask, heavy=(0, 1))
    with s.pen() as pen:
        for a, b in (((-24, -4), (20, -7)), ((-25, 2), (21, 0)), ((-12, -12), (-12, -5)), ((2, -6), (2, 1)), ((12, -14), (12, -7))):
            pen.line([(x + a[0], y + a[1]), (x + b[0], y + b[1])], 1, False, 0.3)
    s.hatch(trunk & (Y > y + 1), 60, 3)
    s.put(oval(x - 4, y - 1, 5, 5), INK)
    s.put(oval(x - 4, y - 1, 3.4, 3.4), "#ffc23c")


def _gong(s: Sheet, x: float, y: float) -> None:
    disc = oval(x, y - 17, 11, 11)
    s.bare(disc, 0.6)
    s.wash(disc, "#ffb020", 1, 150, 0.2, 0.4, (0, 0))
    with s.pen() as pen:
        for side in (-1, 1):
            pen.line([(x + side * 16, y + 3), (x + side * 15, y - 32)], 2.8, False, 0.3)
        pen.line([(x - 20, y - 32), (x + 20, y - 33)], 3.2, False, 0.3)
        for r, wide in ((11, 1.8), (5, 1.2)):
            pen.line(ring(x, y - 17, r, count=18), wide, wobble=0.2)


def _keeper(s: Sheet, x: float, y: float) -> None:
    """The hub's old staff, a crook, watching the party off."""
    marks = Marks()
    run = curve([(x, y), (x - 1, y - 12), (x + 1, y - 26), (x, y - 34)], 2)
    marks.line(run, np.full(len(run) - 1, 7.0))
    held = marks.mask | heads.held("crook", x + 1, y - 40, 0.95)
    s.put(rim(held | np.roll(held, 1, 1), SIDES), GROUND)
    s.fill(held, "#a868c8", 0.9, 152, 0.6, (1, 0))
    s.put(oval(x + 3, y - 42, 2.4, 2.4), "#7ff0ec")
    for side in (-1, 1):
        s.put(oval(x + side * 3.6, y - 25, 3.8, 4.2), INK)
        s.put(oval(x + side * 3.6, y - 25, 2.8, 3.2), "#fffbee")
        s.put(oval(x + side * 3.6 - 1, y - 24, 1.3, 1.5), INK)


def _cauldron(s: Sheet, x: float, y: float) -> None:
    pot = oval(x, y - 6, 11, 8)
    s.fill(pot, "#6a5ab0", 0.9, 153, 0.5)
    s.put(oval(x, y - 12, 9, 2.8), INK)
    s.put(oval(x, y - 12, 7.6, 1.8), "#ff8030")
    with s.pen("#ff7028") as pen:
        for off in (-5, 0, 5):
            pen.line([(x + off, y - 14), (x + off + 1, y - 19 - abs(5 - abs(off)))], 2)

