# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Vaults: two halls under the graveyard, one over the other, seen where the earth is cut open. A shaft of moonlight
falls through an open grave into both; candles stand where the staffs of before were laid to rest."""

from __future__ import annotations

import math

import numpy as np
import sprite_rules as sr

from ..paint import INK, X, Y, Canvas, along, edge, fades, hash2, inside, layered_noise, ramp, rgb, shade, small
from ..plan import CRYPT, LIP

WALL = ramp("#0d0e1f", "#151730", "#1f2242", "#2b3057", "#3b426f", "#525a8c")
FLOOR = ramp("#1f2242", "#343a62", "#4d5584", "#6f78a8", "#98a0cc")
RIM = ramp("#241d33", "#3a304c", "#574a68", "#7b6c8a")

# Each hall: left, right, the arches' springing line, how high the arches go over it, the floor.
UPPER = (118, 448, 512, 26, 548)
LOWER = (54, 468, 610, 30, 654)
MOONLIT = 268


def _hall(hall: tuple[int, int, int, int, int], bays: int) -> np.ndarray:
    """The hole a hall is in the earth: a row of vaults."""
    left, right, spring, rise, floor = hall
    t = (X - left) / (right - left) * bays
    bow = np.sqrt(np.clip(1 - (2 * (t - np.floor(t)) - 1) ** 2, 0, 1)) ** 0.8
    return (X > left) & (X < right) & (Y > spring - rise * bow) & (Y < floor)


def paint(canvas: Canvas) -> None:
    canvas.place = CRYPT
    for hall, bays, seed in ((UPPER, 5, 81), (LOWER, 5, 82)):
        _room(canvas, hall, bays, seed)
    _stairs(canvas)
    _mouth(canvas)
    _moonlight(canvas)
    _things(canvas)


def _room(canvas: Canvas, hall: tuple[int, int, int, int, int], bays: int, seed: int) -> None:
    left, right, spring, rise, floor = hall
    hole = _hall(hall, bays)
    # The cut stones round it.
    ring = np.zeros_like(hole)
    for dx, dy in ((0, -7), (0, -4), (6, 0), (-6, 0), (5, -5), (-5, -5), (0, 8), (0, 4)):
        ring |= np.roll(np.roll(hole, dy, 0), dx, 1)
    ring &= ~hole & (Y > LIP + 6)
    block = hash2(np.floor(X / 11 + np.floor(Y / 8) * 0.5), np.floor(Y / 8), seed)
    canvas.own(ring)
    canvas.lay(ring, shade(0.35 + block * 0.4 + (Y < spring) * 0.12, RIM))
    canvas.lay(ring & ((np.mod(X + np.floor(Y / 8) * 5.5, 11) < 1) | (np.mod(Y, 8) < 1)), RIM[0] * 0.7)
    canvas.ink_round(ring | hole)
    canvas.own(hole)
    # Its back wall: courses of stone, lost in the dark toward the vaults.
    high = 9
    row = np.floor((Y - floor) / high)
    column = np.floor((X + np.mod(row, 2) * 9) / 18)
    tone = 0.30 + (hash2(column, row, seed + 1) - 0.5) * 0.18 + fades(spring - rise, floor) * 0.22
    tone += (layered_noise(X / 6, Y / 6, seed + 2, 2) - 0.5) * 0.14
    canvas.lay(hole, shade(tone, WALL, 0.7))
    canvas.lay(hole & ((np.mod(Y - floor, high) < 1) | (np.mod(X + np.mod(row, 2) * 9, 18) < 1)), WALL[0])
    # Deep doorways between the pillars, each a way on into the dark.
    bay = (right - left) / bays
    for i in range(bays):
        cx = left + bay * (i + 0.5)
        door = ((np.abs(X - cx) < bay * 0.20) & (Y > spring + 8) & (Y < floor)) | (np.hypot(X - cx, (Y - spring - 8) * 1.1) < bay * 0.20)
        door &= hole
        if i % 2 == seed % 2:
            canvas.lay(door, rgb("#090a18"))
            canvas.lay(edge(door, -1, 0) | edge(door, 0, -1), WALL[4])
            canvas.lay(edge(door, 1, 0), WALL[1])
    # Pillars where two vaults meet.
    for i in range(1, bays):
        x = left + bay * i
        for part, half, y0, y1 in (("cap", 8, spring - 3, spring + 3), ("shaft", 5, spring + 3, floor - 5), ("foot", 8, floor - 5, floor)):
            body = (np.abs(X - x) < half) & (Y >= y0) & (Y < y1)
            canvas.lay(body, shade(0.75 - (X - x + half) / (2 * half) * 0.62 + (part != "shaft") * 0.1, WALL[1:]))
            canvas.lay(edge(body, 1, 0) | edge(body, -1, 0) | edge(body, 0, 1) | edge(body, 0, -1), INK)
        rib = (np.abs(X - x) < 3) & (Y < spring - 3) & hole
        canvas.lay(rib, WALL[4])
    # The floor: a lit edge of slabs, seen from a little above.
    slab = (Y >= floor - 9) & (Y < floor) & hole
    canvas.lay(slab, shade(0.42 + 0.25 * hash2(np.floor(X / 26 + 0.4 * (Y - floor) / 9), X * 0, seed) + (layered_noise(X / 5, Y / 2, seed, 2) - 0.5) * 0.2, FLOOR))
    canvas.lay(slab & (Y < floor - 8), WALL[0])
    canvas.lay(slab & (np.mod(X + (Y - floor) * 0.6, 26) < 1.1), FLOOR[0])
    front = (Y >= floor) & (Y < floor + 7) & (X > left - 6) & (X < right + 6) & ((canvas.region != CRYPT) | (Y >= floor))
    canvas.own(front)
    canvas.lay(front, shade(0.62 - (Y - floor) / 9 + (hash2(np.floor(X / 19), X * 0, seed + 4) - 0.5) * 0.25, RIM))
    canvas.lay(front & (Y < floor + 1), FLOOR[4])
    canvas.lay(front & (np.mod(X, 19) < 1), INK)
    canvas.lay(front & (Y >= floor + 6), INK)


def _stairs(canvas: Canvas) -> None:
    """The way up, seen from its side: out of the lower hall through its vault into the upper one, and from there out
    onto the hill."""
    for foot, top in (((86.0, 654.0), (158.0, 548.0)), ((384.0, 548.0), (460.0, 448.0))):
        rise, run = foot[1] - top[1], abs(foot[0] - top[0])
        gone = (X - foot[0]) * (1 if top[0] > foot[0] else -1)
        count = 15
        deep, high = run / count, rise / count
        # Over the steps the shaft it climbs in; under them the solid flight.
        at = np.clip(np.floor(gone / deep), 0, count - 1)
        tread = foot[1] - (at + 1) * high
        held = (gone > 0) & (gone < run)
        slope = foot[1] - gone / run * rise
        shaft = held & (Y < tread) & (Y > np.maximum(slope - 62, LIP - 2)) & (Y > top[1] - 48)
        halls = _hall(UPPER, 5) | _hall(LOWER, 5)
        new = shaft & ~halls
        canvas.own(new)
        canvas.lay(new, shade(0.20 + (layered_noise(X / 6, Y / 6, 83, 2) - 0.5) * 0.2, WALL))
        rim = np.zeros_like(new)
        for dx, dy in ((0, -5), (5, 0), (-5, 0), (4, -4), (-4, -4)):
            rim |= np.roll(np.roll(new, dy, 0), dx, 1)
        rim &= ~new & ~halls & ~held & (Y > LIP + 2)
        rim |= held & ~new & ~halls & (Y < slope - 62) & (Y > slope - 68) & (Y > LIP + 2)
        canvas.lay(rim, shade(0.3 + 0.4 * hash2(np.floor(X / 8), np.floor(Y / 7), 84), RIM))
        flight = held & (Y >= tread) & (Y < np.minimum(tread + 20, foot[1]))
        canvas.own(flight)
        down = Y - tread
        canvas.lay(flight, shade(0.78 - down / 40 + (hash2(at, np.floor(down / 7), 85) - 0.5) * 0.18, FLOOR))
        canvas.lay(flight & (down < 2.2), rgb("#c6cdf0"))
        canvas.lay(flight & (np.mod(gone, deep) < 1), FLOOR[0])
        canvas.lay(flight & (down > 18.6), INK)
        canvas.lay(held & (Y >= tread + 20) & (Y < tread + 25) & halls, rgb("#090a18"), 0.7)


def _mouth(canvas: Canvas) -> None:
    """The lower hall's open end: an arch in the cliff over the void, where whoever is sent from the hub comes in."""
    way = (X > 446) & (X < 500) & (Y < 654) & ((Y > 628) | (((X - 474) / 27) ** 2 + ((Y - 628) / 26) ** 2 < 1))
    way &= canvas.region != 0
    round_ = np.zeros_like(way)
    for dx, dy in ((0, -8), (0, -4), (7, -4), (-7, -4), (5, -7), (-5, -7)):
        round_ |= np.roll(np.roll(way, dy, 0), dx, 1)
    round_ &= ~way & ~_hall(LOWER, 5) & (canvas.region != 0)
    canvas.own(round_ | way)
    canvas.lay(round_, shade(0.5 + 0.4 * hash2(np.floor(X / 9), np.floor(Y / 7), 88), RIM))
    canvas.ink_round(way)
    canvas.lay(way, shade(0.34 + (layered_noise(X / 6, Y / 6, 89, 2) - 0.5) * 0.2 + (X - 446) / 260, WALL))
    slab = (X > 440) & (X < 500) & (Y >= 645) & (Y < 654)
    canvas.own(slab)
    canvas.lay(slab, shade(0.62 + (X - 460) / 160 + (layered_noise(X / 5, Y / 2, 90, 2) - 0.5) * 0.2, FLOOR))
    front = (X > 440) & (X < 502 - (Y - 654) * 0.8) & (Y >= 654) & (Y < 663)
    canvas.own(front)
    canvas.lay(front, shade(0.7 - (Y - 654) / 12, RIM))
    canvas.lay(front & (Y < 655), FLOOR[4])
    canvas.ink_round((slab | front) & (X > 474))


def _moonlight(canvas: Canvas) -> None:
    """Moonlight through an open grave, a hole in the floor under it, and a round of light where it ends."""
    x = MOONLIT
    neck = (np.abs(X - x) < 12 + 3 * (layered_noise(Y / 7, Y * 0, 86, 2) - 0.5)) & (Y > LIP - 4) & (Y < 500) & (canvas.region == CRYPT)
    canvas.lay(neck, rgb("#171531"))
    canvas.ink_round(neck, rgb("#0d0a18"))
    hole = (np.abs(X - x + 9) < 13 + 4 * (layered_noise(X / 4, Y / 4, 87, 2) - 0.5)) & (Y > 538) & (Y < 594)
    canvas.lay(hole, rgb("#141430"))
    canvas.ink_round(hole, rgb("#0d0a18"))
    beam = inside([(x - 7, LIP[x] - 4), (x + 8, LIP[x] - 4), (x + 4, 648), (x - 40, 648)]) & (canvas.region == CRYPT)
    soft = np.clip(1 - np.abs(X - (x - (Y - LIP[x]) * 0.085)) / (9 + (Y - LIP[x]) * 0.07), 0, 1)
    canvas.day[beam] += (rgb("#aab8ff") * 0.40)[None] * np.floor(soft[beam] * 4 + 0.6)[:, None] / 4
    pool = (((X - x + 19) / 34) ** 2 + ((Y - 650) / 6) ** 2 < 1) & (Y < 654)
    canvas.lay(pool, rgb("#c3cdfb"), 0.55)


def candles(canvas: Canvas, x: float, y: float, count: int, seed: int, strength: float = 1.0) -> None:
    """A cluster of candles, each a few pixels, and the light they give."""
    dice = np.random.default_rng(seed)
    for i in range(count):
        cx, high = int(x + (i - count / 2) * 4 + dice.integers(-1, 2)), int(dice.integers(4, 10))
        body = (X > cx) & (X < cx + 3) & (Y > y - high) & (Y < y)
        canvas.own(body)
        canvas.lay(body, rgb("#d4d0e0"))
        canvas.lay(body & (X > cx + 2), rgb("#a39fb8"))
        flame = (np.abs(X - cx - 1.5) < 1.6 - np.abs(Y - y + high + 2.5) * 0.35) & (np.abs(Y - y + high + 2.5) < 3)
        canvas.burn(flame, rgb("#ffa23c"))
        canvas.burn(flame & (Y > y - high - 3) & (np.abs(X - cx - 1.5) < 1), rgb("#fff3a6"))
    canvas.lit(x, y - 10, 62, "#ff9a3c", 0.95 * strength, 0.85)


def _coffin(open_: bool) -> np.ndarray:
    """A staff's own coffin, long and narrow, on its slab."""
    wood = dict(material="Wood", surface="grain")
    parts = [sr.box(1, 11, 39, 15, material="Tomb", surface="speckle", raised=True), sr.poly([(3, 4), (32, 3), (37, 7), (32, 11), (3, 11)], seed=3, **wood)]
    if open_:
        parts += [sr.poly([(5, 5), (31, 4.4), (34, 7), (31, 9.4), (5, 9.4)], colour="#14121f"), sr.rod((8, 7), (25, 7), 1.0, material="Bone"), sr.ring((28, 7), 2.6, 1.3, material="Spark")]
    else:
        parts += [sr.rod((9, 7.3), (24, 7.3), 0.5, material="Spark"), sr.ring((27, 7.3), 2.2, 1.2, material="Spark")]
    return small(parts, 40, 16, 0.55)


def _things(canvas: Canvas) -> None:
    upper, lower = UPPER[4], LOWER[4]
    canvas.stand(_coffin(False), 358, lower - 5)
    canvas.stand(_coffin(True), 182, lower - 5)
    canvas.stand(_coffin(False), 204, upper - 4)
    jar = [sr.ball((6, 8), 5, 5.4, material="Tomb", surface="speckle", raised=True), sr.box(3.4, 1.6, 8.6, 3.6, material="Bone")]
    for x, y, scale in ((406, lower - 4, 0.8), (398, lower - 3, 0.6), (68, lower - 4, 0.8), (242, upper - 4, 0.7), (308, upper - 4, 0.65)):
        canvas.stand(small(jar, 12, 14, scale), x, y)
    for x, y, count, seed in ((430, lower - 5, 3, 1), (298, lower - 5, 2, 2), (224, lower - 5, 4, 3), (64, lower - 5, 2, 4),
                              (174, upper - 4, 3, 5), (330, upper - 4, 3, 6), (358, upper - 4, 3, 7), (132, upper - 5, 2, 8)):
        candles(canvas, x, y, count, seed)
    # Bones on the floor, a web in a corner.
    dice = np.random.default_rng(9)
    for x, y in ((336, lower - 3), (258, lower - 3), (144, lower - 2), (380, upper - 3), (236, upper - 2)):
        skull = (np.hypot(X - x, Y - y + 2) < 3) | ((np.abs(X - x) < 2) & (np.abs(Y - y) < 2))
        canvas.lay(skull, rgb("#d4d0e0"))
        canvas.lay(skull & (Y < y - 1) & (Y > y - 4) & ((np.abs(X - x + 1.5) < 0.8) | (np.abs(X - x - 1.5) < 0.8)), INK)
        for _ in range(3):
            bx = x + float(dice.integers(-11, 12))
            canvas.lay((np.abs(X - bx) < 2.2) & (np.abs(Y - y) < 0.7), rgb("#a39fb8"))
    for cx, cy, s in ((440, 502, -1), (62, 602, 1)):
        for k in range(4):
            a = 0.2 + k * 0.42
            far, _ = along(np.array([(cx, cy), (cx + s * math.cos(a) * 20, cy + math.sin(a) * 20)]), 2)
            canvas.lay((far < 0.6) & _hall(LOWER if s > 0 else UPPER, 5), rgb("#8a90b8"), 0.6)


__all__ = ["paint", "candles"]
