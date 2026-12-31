# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The earth the land stands on, cut open at the front: layers, stones, roots, and what was lost in it long ago."""

from __future__ import annotations

import graveyard_art as ga
import numpy as np

from ..paint import WIDE, X, Y, Canvas, along, cells, curve, edge, layered_noise, ramp, rgb, shade, small
from ..plan import CRYPT, LIP, UNDER, VOID

EARTH = ramp("#120d1a", "#1c1424", "#291c2e", "#372536", "#47303d", "#5b3f45")
STONES = ramp("#1d1a30", "#2b2743", "#3d3858", "#565072")


def cut() -> np.ndarray:
    """The earth's face: between the lip and the underside."""
    return (Y > LIP) & (Y < UNDER)


def paint(canvas: Canvas) -> None:
    canvas.place = CRYPT
    face = cut()
    canvas.own(face)
    deep = Y - LIP
    bend = 13 * (layered_noise(X / 90, Y / 60, 61, 3) - 0.5)
    layer = np.floor((deep + bend) / 21)
    tone = 0.62 - np.clip(deep / 260, 0, 1) * 0.42 + (np.mod(layer, 2) - 0.5) * 0.10
    grain = (layered_noise(X / 9, Y / 3, 62, 3) - 0.5) * 0.34
    canvas.lay(face, shade(tone + grain, EARTH, 0.6))
    seam = np.mod(deep + bend, 21) < 1.3
    canvas.lay(face & seam & (layered_noise(X / 22, Y / 22, 63, 2) > 0.42), EARTH[1])
    # Stones lying in it, thicker toward the bottom.
    for size, seed, share in ((26, 64, 0.80), (12, 65, 0.88)):
        name, border, ox, oy = cells(X / size, Y / (size * 0.7), seed)
        body = face & (name > share - deep / 900) & (border > 0.24) & (deep > 14)
        light = 0.5 - (ox + oy) * 0.8 - deep / 900
        canvas.lay(body, shade(light, STONES, 0.4))
        canvas.ink_round(body, EARTH[0])
    # The underside: big rocks, hanging, darker and darker.
    low = face & (Y > UNDER - 30 - 16 * layered_noise(X / 30, X * 0, 66, 3))
    name, border, ox, oy = cells(X / 24, Y / 21, 67)
    canvas.lay(low, shade(0.52 - (ox + oy) * 0.7 + (name - 0.5) * 0.35, ramp("#0f0d1c", "#19162c", "#27223f", "#383155", "#4b4470"), 0.4))
    canvas.lay(low & (border < 0.09), rgb("#0b0915"))
    canvas.lay(edge(face, 0, 1) | edge(face, -1, 0) | edge(face, 1, 0), rgb("#0b0915"))
    _threads(canvas)


def _threads(canvas: Canvas) -> None:
    """Roots and thin strands hanging out under it into the void."""
    dice = np.random.default_rng(68)
    canvas.place = VOID
    for _ in range(80):
        x = float(dice.integers(4, WIDE - 4))
        y = UNDER[int(x)] - 2
        long = float(dice.random() ** 2 * 26 + 4)
        colour = rgb("#2b2440") if dice.random() < 0.7 else rgb("#40324a")
        column = int(x)
        rows = np.arange(int(y), min(int(y + long), 719))
        canvas.day[rows, column] = colour


def roots(canvas: Canvas) -> None:
    """What grows and lies in the earth under the grass, drawn after the halls."""
    dice = np.random.default_rng(71)
    for x in (24, 70, 196, 330, 404, 520, 700, 742):
        y = LIP[x] + 5
        points = [(x, y)]
        for _ in range(4):
            points.append((points[-1][0] + float(dice.integers(-12, 13)), points[-1][1] + float(dice.integers(5, 12))))
        far, way = along(curve(points), 6)
        body = (far < 2.0 - way / 26) & (canvas.region == CRYPT)
        canvas.lay(body, rgb("#6a4a44"))
        canvas.lay(edge(body, 1, 0) | edge(body, 0, 1), rgb("#3a2530"))
    # Staffs that were thrown out before, long under the ground.
    for head, x, y, turn, scale in (("crook", 772, 668, 0.5, 0.62), ("ring", 60, 494, -0.3, 0.5)):
        canvas.stand(small(ga.lying(head), 56, 32, scale, turn), x, y, dark=0.45, toward="#2a1c2e")


def lip(canvas: Canvas, x0: int, x1: int, colours: np.ndarray, seed: int, high: float = 5.0) -> None:
    """Grass (or whatever `colours` are) hanging over the cut's edge between two columns."""
    tuft = high * (0.4 + 1.2 * layered_noise(X / 3.2, X * 0 + seed, seed, 2))
    body = (Y > LIP - 3) & (Y < LIP + tuft) & (X >= x0) & (X < x1)
    canvas.lay(body, shade(0.95 - (Y - LIP) / (high * 1.7) + (layered_noise(X / 2, Y / 4, seed, 2) - 0.5) * 0.3, colours))
    under = (Y >= LIP + tuft) & (Y < LIP + tuft + 3) & (X >= x0) & (X < x1)
    canvas.lay(under, rgb("#0d0916"), 0.6)

