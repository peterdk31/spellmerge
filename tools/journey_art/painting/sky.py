# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The night behind the land: the last ember of the day at the horizon, a huge moon, long clouds, and the void under it."""

from __future__ import annotations

import numpy as np

from ..paint import HIGH, WIDE, X, Y, Canvas, dither, hash2, layered_noise, ramp, rgb, shade
from ..plan import HORIZON, MOON, MOON_SIZE, VOID

NIGHT = ramp("#0c0a1f", "#110e2a", "#181436", "#211a45", "#2f2054", "#432660", "#5d2c68", "#7d3568", "#a54260", "#cf5b50", "#ee8a4c")
VOID_COLOURS = ramp("#07060f", "#0a0817", "#0f0c21", "#15112d")
SEAS = ((-32, -30, 30, 20), (-52, 6, 17, 26), (-4, -50, 24, 11), (20, -22, 17, 13), (-22, 20, 22, 14), (44, 0, 14, 22), (30, -54, 11, 8), (10, 44, 26, 9))


def paint(canvas: Canvas) -> None:
    canvas.place = VOID
    canvas.region[:] = VOID
    # The sky: dark high up, the day's last light low.
    wave = (layered_noise(X / 230, Y / 26, 3, 4) - 0.5) * 0.17
    height = np.clip(Y / HORIZON, 0, 1)
    level = height ** 2.1 * 0.93 + 0.03 + wave * (0.25 + height)
    near_moon = np.clip(1 - np.hypot(X - MOON[0], Y - MOON[1]) / 330, 0, 1)
    canvas.day[:] = shade(level * 0.97, NIGHT, 0.75)
    glow = np.floor(near_moon ** 2.2 * 14 + 0.5 + dither(HIGH, WIDE) * 0.95) / 14
    canvas.day += glow[..., None] * rgb("#8a86d8") * 0.34
    _stars(canvas, 420, 11, 300)
    _moon(canvas)
    _clouds(canvas)
    # Under the horizon there is only the void.
    below = Y > HORIZON + 30
    deep = layered_noise(X / 120, Y / 60, 21, 4)
    canvas.lay(below, shade(deep * 0.9 - 0.05, VOID_COLOURS, 0.8))
    _stars(canvas, 90, 12, HIGH, 470)
    # Far land between the hill and the cliff, one ridge behind the other.
    for seed, top, tall, colour, rim in ((23, 372, 16, "#5a2b5e", "#c0566a"), (24, 398, 20, "#38204f", "#7a3f72"), (25, 430, 22, "#22163c", "#46305f")):
        ridge = top - tall * (layered_noise(X / 26, X * 0 + seed, seed, 4) - 0.5) * 2
        body = (Y > ridge) & (X > 470) & (X < 780) & (Y < 510)
        canvas.lay(body, rgb(colour))
        canvas.lay(body & (Y < ridge + 1.3), rgb(rim))


def _stars(canvas: Canvas, count: int, seed: int, foot: float, top: float = 0) -> None:
    dice = np.random.default_rng(seed)
    for _ in range(count):
        x, y = int(dice.integers(1, WIDE - 1)), int(top + (foot - top) * dice.random() ** 1.4)
        if y >= HIGH - 1:
            continue
        bright = dice.random() ** 2.2
        colour = rgb("#fff3d8") if dice.random() < 0.3 else rgb("#c4d2ff")
        k = 0.2 + 0.75 * bright
        canvas.day[y, x] = canvas.day[y, x] * (1 - k) + colour * k
        if bright > 0.8:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                canvas.day[y + dy, x + dx] = canvas.day[y + dy, x + dx] * 0.6 + colour * 0.4 * 0.7


def _moon(canvas: Canvas) -> None:
    dx, dy = X - MOON[0], Y - MOON[1]
    far = np.hypot(dx, dy)
    disc = far < MOON_SIZE
    uneven = (layered_noise(X / 15, Y / 15, 31, 4) - 0.5) * 1.0
    deep = np.max([1 - np.hypot((dx - sx) / w, (dy - sy) / h) for sx, sy, w, h in SEAS], axis=0) + uneven
    face = ramp("#8f9ed0", "#b3c2e6", "#d3def5", "#eef3ff", "#fffdf0")
    level = 0.86 - np.clip(deep, 0, 0.6) * 0.95 - np.clip((dx + dy) / MOON_SIZE, 0, 2) * 0.12
    canvas.lay(disc, shade(level, face, 0.7))
    canvas.lay(disc & (far > MOON_SIZE - 2.2), face[4])
    for reach, much in ((7, 0.20), (18, 0.09)):
        canvas.lay((far >= MOON_SIZE) & (far < MOON_SIZE + reach), rgb("#b9c4ff"), much)


def _clouds(canvas: Canvas) -> None:
    """Long flat clouds, lit by the moon from one side and by the ember from below."""
    for seed, y, thick, x0, x1, colour, rim in (
            (41, 92, 15, -60, 230, "#2c2458", "#a7b0ec"), (42, 206, 17, 90, 560, "#38285f", "#c2b8ee"),
            (43, 64, 13, 470, 760, "#1d1840", "#565198"), (44, 232, 19, 980, 1340, "#4b2a62", "#93527f"),
            (45, 286, 15, 1060, 1340, "#6b2f62", "#d06a5c"), (46, 128, 16, 1060, 1340, "#251c4a", "#554a8c"),
            (47, 268, 13, 440, 700, "#4a2a62", "#a45a7c"), (48, 322, 8, 1110, 1340, "#9a3f5e", "#f39a58"),
            (49, 34, 9, 1010, 1200, "#191538", "#443f78")):
        t = np.clip((X - x0) / (x1 - x0), 0, 1)
        swell = np.sin(t * np.pi) ** 0.6 * (0.35 + 1.3 * layered_noise(X / 34, X * 0 + seed, seed, 3))
        top, foot = y - thick * swell, y + thick * 0.34 * swell * (0.6 + layered_noise(X / 50, X * 0 + 3, seed + 9, 2))
        body = (Y > top) & (Y < foot) & (X > x0) & (X < x1)
        # Slits of sky through it.
        body &= layered_noise(X / 60, Y / 5, seed + 2, 2) > 0.34
        canvas.lay(body, rgb(colour))
        lit_top = body & (Y < top + 1.4 + 2.2 * hash2(np.floor(X / 5), np.floor(X * 0), seed))
        ember = y > 215 and x0 > 400
        if ember:
            canvas.lay(body & (Y > foot - 2.2), rgb(rim))
            canvas.lay(body & (Y > foot - 5) & (Y <= foot - 2.2), rgb(rim), 0.4)
        else:
            canvas.lay(lit_top, rgb(rim), 0.85)
