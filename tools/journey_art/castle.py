# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Wizard's Castle on its crag, over everything: the great tower wears his hat, and one window of it is lit."""

from __future__ import annotations

import math

import numpy as np

from .paint import INK, X, Y, Canvas, along, curve, edge, hash2, inside, layered_noise, ramp, rgb, rock, shade
from .plan import CASTLE, ROAD

STONE = ramp("#141226", "#1f1d3a", "#2c2f50", "#3f4a70", "#5e6f98", "#8fa3c8", "#cfe0f4")
HAT = ramp("#130f24", "#1f1838", "#2f2553", "#443672", "#63519a", "#9a86cc")
CRAG = ramp("#12101f", "#1e1b33", "#2f2c4a", "#454468", "#666a92", "#a0aed0")
GOLD = ramp("#8a5a1c", "#d79a2c", "#ffd766")
WINDOW = (852.0, 143.0)


def paint(canvas: Canvas) -> None:
    canvas.place = CASTLE
    _crag(canvas)
    # Far to near.
    _tower(canvas, 1000, 34, 128, 286, "cone", 66, 201)
    _bridge(canvas)
    _tower(canvas, 798, 26, 116, 240, "cone", 50, 202)
    _tower(canvas, 908, 32, 104, 240, "teeth", 0, 203)
    _wall(canvas, 742, 962, 206, 262, 204)
    _great(canvas)
    _tower(canvas, 752, 38, 158, 272, "cone", 58, 205)
    _tower(canvas, 948, 42, 168, 270, "teeth", 0, 206)
    _tower(canvas, 924, 15, 132, 176, "cone", 30, 207, hung=True)
    _gate(canvas)
    _window(canvas)


def _crag(canvas: Canvas) -> None:
    shape = curve([(690, 322), (712, 286), (724, 262), (752, 250), (840, 246), (930, 250), (984, 254), (1020, 268), (1040, 300), (1060, 334), (980, 326), (860, 322), (760, 330), (690, 322)], 3.0)
    ragged = shape.copy()
    ragged[:, 1] += (np.random.default_rng(208).random(len(shape)) - 0.5) * 5
    body = inside(ragged)
    canvas.own(body)
    rock(canvas, body, CRAG, 19, 26, 209, 0.56 - (X - 700) / 900 - (Y - 250) / 420)
    canvas.lay(edge(body, 0, -1), CRAG[5])
    line = curve(ROAD[CASTLE], 1.5)
    far, way = along(line, 9)
    steps = far < 6
    canvas.own(steps & (Y > 250))
    canvas.lay(steps, CRAG[2])
    canvas.lay(steps & (np.mod(way, 5) < 3), CRAG[4])
    canvas.lay(steps & (np.mod(way, 5) < 1), CRAG[5])
    canvas.lay(edge(steps, 0, 1) | edge(steps, 1, 0), INK)


def _stones(canvas: Canvas, body: np.ndarray, light: np.ndarray, seed: int) -> None:
    row = np.floor(Y / 6)
    column = np.floor((X + np.mod(row, 2) * 5) / 10)
    tone = light + (hash2(column, row, seed) - 0.5) * 0.13 + (layered_noise(X / 7, Y / 7, seed, 2) - 0.5) * 0.12
    canvas.lay(body, shade(tone, STONE, 0.35))
    joint = (np.mod(Y, 6) < 1) | (np.mod(X + np.mod(row, 2) * 5, 10) < 1)
    canvas.lay(body & joint & (hash2(column, row, seed + 1) > 0.42), STONE[0], 0.45)


def _tower(canvas: Canvas, x: float, wide: float, top: float, foot: float, roof: str, high: float, seed: int, hung: bool = False) -> None:
    """A round tower, lit from the moon's side; `hung` from a wall, it ends in a point."""
    half = wide / 2
    body = (np.abs(X - x) < half) & (Y > top) & (Y < foot)
    if hung:
        body |= (np.abs(X - x) < half * (1 - (Y - foot) / 18)) & (Y >= foot) & (Y < foot + 18)
    across = (X - x) / half
    canvas.own(body)
    _stones(canvas, body, 0.56 - across * 0.40 - np.where(across < -0.82, -0.25, 0) - (Y - top) / 900, seed)
    canvas.ink_round(body)
    if roof == "teeth":
        head = (np.abs(X - x) < half + 4) & (Y > top - 9) & (Y < top + 5)
        head &= ~((Y < top - 3) & (np.mod(X - x + half + 4, 9) > 5))
        canvas.own(head)
        _stones(canvas, head, 0.66 - (X - x) / (half + 4) * 0.36, seed + 3)
        canvas.lay(edge(head, 0, -1), STONE[6])
        canvas.ink_round(head)
        canvas.dim((np.abs(X - x) < half) & (Y > top + 5) & (Y < top + 9), 0.55)
    else:
        lean = 2.5 * np.sin((top - Y) / high * 3)
        t = np.clip((top + 3 - Y) / high, 0, 1)
        flare = (half + 6) * (1 - t) ** 1.25
        head = (np.abs(X - x - lean) < flare) & (Y < top + 3) & (Y > top + 3 - high)
        across = (X - x - lean) / (flare + 0.1)
        canvas.own(head)
        tile = (np.mod(Y, 5) < 1) * 0.10
        canvas.lay(head, shade(0.56 - across * 0.42 - tile + (hash2(np.floor(X / 4 + np.floor(Y / 5) * 0.5), np.floor(Y / 5), seed) - 0.5) * 0.12, HAT, 0.3))
        canvas.lay(edge(head, -1, 0), HAT[5])
        canvas.ink_round(head)
        canvas.dim((np.abs(X - x) < half) & (Y > top + 3) & (Y < top + 7), 0.5)
        ball = np.hypot(X - x, Y - top + high) < 2.4
        canvas.own(ball)
        canvas.lay(ball, GOLD[1])
        canvas.ink_round(ball)
    for y in range(int(top + 18), int(foot - 14), 30):
        slit = (np.abs(X - x - half * 0.12) < 1.8) & (Y > y) & (Y < y + 9)
        canvas.lay(slit, rgb("#0a0918"))
        canvas.lay(edge(slit, 1, 0), STONE[4])


def _wall(canvas: Canvas, x0: float, x1: float, top: float, foot: float, seed: int) -> None:
    body = (X > x0) & (X < x1) & (Y > top) & (Y < foot)
    body &= ~((Y < top + 6) & (np.mod(X, 11) > 6))
    canvas.own(body)
    _stones(canvas, body, 0.44 - (X - x0) / 1500 - (Y - top) / 420, seed)
    canvas.lay(edge(body, 0, -1), STONE[5])
    canvas.ink_round(body)


def _great(canvas: Canvas) -> None:
    """The great tower and the hat on it: bent, patched, its brim over the parapet."""
    x, top, foot, half = 852.0, 100.0, 254.0, 35.0
    flare = half + 5 * np.clip((Y - 200) / 54, 0, 1) ** 2
    body = (np.abs(X - x) < flare) & (Y > top) & (Y < foot)
    across = (X - x) / flare
    canvas.own(body)
    _stones(canvas, body, 0.60 - across * 0.42 - np.where(across < -0.88, -0.22, 0) - (Y - top) / 900, 211)
    canvas.ink_round(body)
    for y in (182, 205):
        band = body & (np.abs(Y - y) < 2.4)
        canvas.lay(band, shade(0.74 - across * 0.4, STONE))
        canvas.lay(body & (np.abs(Y - y - 3) < 0.8), STONE[0])
    # The hat: its cone up a bent line, thinner and thinner, the tip hanging over to the right.
    line = curve([(852, 104), (846, 78), (848, 52), (864, 30), (888, 20), (908, 26), (918, 40)], 1.0)
    long = float(np.hypot(*np.diff(line, axis=0).T).sum())
    far, way = along(line, 46)
    thick = 38 * np.clip(1 - way / long, 0, 1) ** 0.86 + 1.6
    cone = (far < thick) & (Y < 104)
    canvas.own(cone)
    side = ((X - np.interp(way, np.linspace(0, long, len(line)), line[:, 0])) + (Y - np.interp(way, np.linspace(0, long, len(line)), line[:, 1])) * 0.5) / (thick + 0.1)
    fold = np.sin(way / 7.5 + side * 1.6) * 0.09
    canvas.lay(cone, shade(0.50 - side * 0.44 + fold + (layered_noise(X / 9, Y / 9, 212, 2) - 0.5) * 0.14, HAT, 0.35))
    canvas.lay(edge(cone, -1, 0) & (side < 0), HAT[5])
    band = cone & (way > 5) & (way < 17)
    canvas.lay(band, shade(0.75 - side * 0.5, GOLD))
    canvas.lay(cone & ((np.abs(way - 5) < 0.8) | (np.abs(way - 17) < 0.8)), INK)
    buckle = (np.abs(X - 840) < 8) & (np.abs(Y - 92) < 8)
    canvas.lay(buckle & ~((np.abs(X - 840) < 4.6) & (np.abs(Y - 92) < 4.6)), GOLD[2])
    canvas.lay(edge(buckle, 1, 0) | edge(buckle, 0, 1), INK)
    # Stars sewn on it, a patch.
    for sx, sy, r in ((862, 66, 5.4), (842, 54, 3.4), (870, 40, 3.0), (836, 74, 2.6)):
        a = np.arctan2(Y - sy, X - sx) + math.pi / 2 + sx
        d = np.hypot(X - sx, Y - sy)
        star = d < r * (0.42 + 0.58 * np.abs(np.cos(a * 2.5)) ** 2.2)
        canvas.lay(star & cone, GOLD[1])
        canvas.lay(star & cone & (X + Y < sx + sy), GOLD[2])
    canvas.ink_round(cone)
    brim_y = 104 - np.abs(X - 850) * 0.03 + 5 * np.sin((X - 800) / 17)
    brim = (((X - 851) / 58) ** 2 + ((Y - brim_y) / 7.5) ** 2) < 1
    canvas.own(brim)
    canvas.lay(brim, shade(0.62 - (X - 851) / 58 * 0.34 - (Y - brim_y) / 16, HAT, 0.3))
    canvas.lay(edge(brim, 0, -1), HAT[5])
    canvas.ink_round(brim)
    canvas.dim(body & (Y > 110) & (Y < 119), 0.6)


def _bridge(canvas: Canvas) -> None:
    """A thin bridge out to the farthest tower."""
    sag = 196 + ((X - 965) / 30) ** 2 * -3 + 3
    deck = (X > 940) & (X < 988) & (Y > sag) & (Y < sag + 7)
    canvas.own(deck)
    _stones(canvas, deck, 0.52 + X * 0, 213)
    canvas.lay(edge(deck, 0, -1), STONE[5])
    canvas.ink_round(deck)


def _gate(canvas: Canvas) -> None:
    """The front door: a black mouth, two lamps, the steps up to it."""
    x, foot = 846.0, 262.0
    for r, colour in ((17, STONE[4]), (15, INK), (13, rgb("#3d2a2e"))):
        door = ((np.abs(X - x) < r) & (Y > foot - 22) & (Y < foot)) | ((np.hypot(X - x, Y - foot + 22) < r) & (Y <= foot - 22))
        canvas.own(door)
        canvas.lay(door, colour)
    canvas.lay(door & (np.mod(X - x, 5) < 1), INK)
    canvas.lay(door & (np.abs(Y - foot + 20) < 1.4), rgb("#8e9ab2"))
    canvas.lay((np.abs(X - x) < 3.4) & (Y > foot - 8) & (Y < foot), INK)
    for lx in (822, 870):
        glass = (np.abs(X - lx) < 2.2) & (np.abs(Y - 238) < 4)
        canvas.lay((np.abs(X - lx) < 3.4) & (np.abs(Y - 238) < 5.4), INK)
        canvas.burn(glass, rgb("#ffb84a"))
        canvas.lit(lx, 240, 34, "#ffa24a", 0.9, 1.0, halo=0.22)


def _window(canvas: Canvas) -> None:
    """The one lit window: round, barred, his chair-back and his hat before the fire."""
    x, y = WINDOW
    frame = np.hypot(X - x, Y - y) < 14.5
    canvas.lay(frame, STONE[5])
    canvas.lay(frame & (X + Y > x + y + 6), STONE[3])
    canvas.ink_round(frame)
    glass = np.hypot(X - x, Y - y) < 11.5
    canvas.lay(glass, INK)
    pane = np.hypot(X - x, Y - y) < 10.6
    glow = np.clip(1 - np.hypot(X - x + 2, Y - y + 2) / 14, 0, 1)
    canvas.burn(pane, shade(glow * 1.05, ramp("#c4622a", "#f0932f", "#ffc24a", "#fff0a8")))
    canvas.burn(pane & ((np.abs(X - x) < 0.9) | (np.abs(Y - y) < 0.9)), rgb("#4a2a24"))
    canvas.lit(x, y, 58, "#ffae4a", 1.0, 1.0, halo=0.42)


