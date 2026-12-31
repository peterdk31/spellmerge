# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Wizard's Castle on its crag, over everything: the great tower wears his hat, and one window of it is lit."""

from __future__ import annotations

import math

import numpy as np

from ..paint import INK, X, Y, Canvas, along, curve, edge, fades, hash2, inside, layered_noise, ramp, rgb, rock, shade
from ..plan import CASTLE, GARDENS, ROAD

STONE = ramp("#141226", "#1f1d3a", "#2c2f50", "#3f4a70", "#5e6f98", "#8fa3c8", "#cfe0f4")
HAT = ramp("#130f24", "#1f1838", "#2f2553", "#443672", "#63519a", "#9a86cc")
CRAG = ramp("#12101f", "#1e1b33", "#2f2c4a", "#454468", "#666a92", "#a0aed0")
GOLD = ramp("#8a5a1c", "#d79a2c", "#ffd766")
WINDOW = (600.0, 143.0)


def paint(canvas: Canvas) -> None:
    canvas.place = CASTLE
    _crag(canvas)
    # Far to near.
    _tower(canvas, 748, 34, 128, 286, "cone", 66, 201)
    _bridge(canvas)
    _tower(canvas, 546, 26, 116, 240, "cone", 50, 202)
    _tower(canvas, 656, 32, 104, 240, "teeth", 0, 203)
    _wall(canvas, 490, 710, 206, 262, 204)
    _great(canvas)
    _tower(canvas, 500, 38, 158, 272, "cone", 58, 205)
    _tower(canvas, 696, 42, 168, 270, "teeth", 0, 206)
    _tower(canvas, 672, 15, 132, 176, "cone", 30, 207, hung=True)
    _gate(canvas)
    _window(canvas)


def _crag(canvas: Canvas) -> None:
    # A pillar more than a hill: it goes on down between the graves and the bay, for the shaft is in it.
    shape = curve([(428, 344), (446, 302), (468, 268), (500, 250), (600, 247), (690, 250), (738, 256), (772, 272), (796, 300), (812, 344), (760, 352), (700, 350),
                   (672, 380), (662, 430), (664, 500), (600, 510), (536, 500), (534, 440), (506, 420), (470, 372), (428, 344)], 3.0)
    ragged = shape.copy()
    ragged[:, 1] += (np.random.default_rng(208).random(len(shape)) - 0.5) * 5
    body = inside(ragged)
    canvas.own(body)
    rock(canvas, body, CRAG, 19, 28, 209, 0.60 - (X - 450) / 800 - (Y - 250) / 620)
    canvas.lay(edge(body, 0, -1), CRAG[5])
    line = curve([*ROAD[GARDENS][-2:], *ROAD[CASTLE][1:]], 1.5)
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
    x, top, foot, half = 600.0, 100.0, 254.0, 35.0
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
    line = curve([(600, 104), (594, 78), (596, 52), (612, 30), (636, 20), (656, 26), (666, 40)], 1.0)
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
    buckle = (np.abs(X - 588) < 8) & (np.abs(Y - 92) < 8)
    canvas.lay(buckle & ~((np.abs(X - 588) < 4.6) & (np.abs(Y - 92) < 4.6)), GOLD[2])
    canvas.lay(edge(buckle, 1, 0) | edge(buckle, 0, 1), INK)
    # Stars sewn on it, a patch.
    for sx, sy, r in ((610, 66, 5.4), (590, 54, 3.4), (618, 40, 3.0), (584, 74, 2.6)):
        a = np.arctan2(Y - sy, X - sx) + math.pi / 2 + sx
        d = np.hypot(X - sx, Y - sy)
        star = d < r * (0.42 + 0.58 * np.abs(np.cos(a * 2.5)) ** 2.2)
        canvas.lay(star & cone, GOLD[1])
        canvas.lay(star & cone & (X + Y < sx + sy), GOLD[2])
    canvas.ink_round(cone)
    brim_y = 104 - np.abs(X - 598) * 0.03 + 5 * np.sin((X - 548) / 17)
    brim = (((X - 599) / 58) ** 2 + ((Y - brim_y) / 7.5) ** 2) < 1
    canvas.own(brim)
    canvas.lay(brim, shade(0.62 - (X - 599) / 58 * 0.34 - (Y - brim_y) / 16, HAT, 0.3))
    canvas.lay(edge(brim, 0, -1), HAT[5])
    canvas.ink_round(brim)
    canvas.dim(body & (Y > 110) & (Y < 119), 0.6)


def _bridge(canvas: Canvas) -> None:
    """A thin bridge out to the farthest tower."""
    sag = 196 + ((X - 713) / 30) ** 2 * -3 + 3
    deck = (X > 688) & (X < 736) & (Y > sag) & (Y < sag + 7)
    canvas.own(deck)
    _stones(canvas, deck, 0.52 + X * 0, 213)
    canvas.lay(edge(deck, 0, -1), STONE[5])
    canvas.ink_round(deck)


def hall() -> np.ndarray:
    """The room at the great tower's foot, where the wall is left out so that one sees in."""
    x, spring, foot = 600.0, 222.0, 255.0
    return (np.abs(X - x) < 45) & (Y < foot) & ((Y > spring) | (((X - x) / 45) ** 2 + ((Y - spring) / 15) ** 2 < 1))


def _gate(canvas: Canvas) -> None:
    """The room with the hole in its carpet, and the door the road comes in by."""
    room = hall()
    ring = np.zeros_like(room)
    for dx, dy in ((0, -6), (0, -3), (6, 0), (-6, 0), (4, -4), (-4, -4)):
        ring |= np.roll(np.roll(room, dy, 0), dx, 1)
    ring &= ~room & (Y < 256)
    canvas.own(ring | room)
    canvas.lay(ring, shade(0.72 - (X - 550) / 260 + (hash2(np.floor(X / 8), np.floor(Y / 7), 214) - 0.5) * 0.24, STONE))
    canvas.ink_round(ring | room)
    canvas.ink_round(room)
    # Panelled in dark wood, with shelves; the things in it are the wizard's size.
    wall = shade(0.30 + fades(212, 256) * 0.25 + (layered_noise(X / 3, Y / 14, 215, 2) - 0.5) * 0.2, ramp("#1c1220", "#2a1a2a", "#3d2433", "#54303a", "#70433f"))
    canvas.lay(room, wall)
    canvas.lay(room & (np.mod(X - 556, 11) < 1), rgb("#1c1220"))
    for x0, x1, y in ((560, 582, 226), (560, 582, 238), (620, 636, 222)):
        shelf = (X > x0) & (X < x1) & (Y > y) & (Y < y + 2)
        books = (X > x0 + 1) & (X < x1 - 1) & (Y > y - 4 - 4 * hash2(np.floor(X / 2.6), X * 0 + y, 216)) & (Y <= y)
        pick = (hash2(np.floor(X / 2.6), X * 0 + y, 217) * 5).astype(int)
        canvas.lay(books & room, ramp("#8f2d2a", "#31407c", "#3f6b4a", "#b8801f", "#5a3a78")[np.clip(pick, 0, 4)])
        canvas.lay(shelf & room, rgb("#8a5a3a"))
    # The carpet, and the hole that was made in it: every staff on this road went down there.
    rug = room & (Y > 245) & (np.abs(X - 600) < 41 + (Y - 245) * 0.5)
    canvas.lay(rug, rgb("#a8323a"))
    canvas.lay(rug & ((Y < 246.4) | (np.abs(np.abs(X - 600) - 37 - (Y - 245) * 0.5) < 1.0)), GOLD[2])
    canvas.lay(rug & (Y > 252), rgb("#7a2030"))
    torn = ((X - 600) / (22 + 3 * (hash2(np.floor(X / 3), np.floor(Y / 3), 218) - 0.5))) ** 2 + ((Y - 252) / 5) ** 2 < 1
    canvas.lay(torn & room, rgb("#0b0915"))
    canvas.lay(edge(torn & room, 0, -1), rgb("#e0596a"))
    # The way in, from the side the road comes from.
    door = (X > 632) & (X < 646) & (Y > 232) & (Y < 255) & ((Y > 237) | (np.hypot(X - 639, Y - 238) < 7))
    canvas.own(door)
    canvas.lay(door, rgb("#14101f"))
    canvas.ink_round(door)
    canvas.lay(edge(door, -1, 0) | edge(door, 0, -1), STONE[5])
    candle = (np.abs(X - 624) < 2) & (Y > 238) & (Y < 247)
    canvas.lay(candle, rgb("#ecdcc0"))
    canvas.burn((np.abs(X - 624) < 1.4) & (Y > 233) & (Y < 238), rgb("#ffd766"))
    canvas.lit(624, 236, 40, "#ff9a4a", 0.8, 0.9, within=room, halo=0.25)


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


