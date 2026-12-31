# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub: an island of lost things afloat in the dark under everything, right below the shaft that dropped them; and the
stones of runes that its circle lays out over the void to the Vaults."""

from __future__ import annotations

import math

import hub_art as ha
import numpy as np
import prop_art as pa
import sprite_rules as sr

from ..paint import INK, X, Y, Canvas, curve, dither, edge, hash2, layered_noise, ramp, rgb, rock, shade, small
from ..plan import HUB, HUB_AT, ROAD

GREEN = ramp("#152c2c", "#1f4438", "#2e5f44", "#4a7f50", "#7fa863", "#b4d27c")
ROCK = ramp("#100e1d", "#1c1931", "#2f2a4b", "#463f69", "#6b6296")
RUNE = "#7fe6e0"
WIDE_HALF, DEEP_HALF = 88.0, 18.0


def paint(canvas: Canvas) -> None:
    canvas.place = HUB
    x, y = HUB_AT
    _dark(canvas)
    uneven = 0.90 + 0.22 * layered_noise(np.arctan2((Y - y) * 4, X - x) * 1.6, X * 0, 219, 3)
    grass = np.hypot((X - x) / WIDE_HALF, (Y - y) / DEEP_HALF) < uneven
    hang = 40 * np.clip(1 - ((X - x) / 84) ** 2, 0, 1) ** 0.6 * (0.35 + 1.1 * layered_noise(X / 6, X * 0, 221, 3))
    under = (np.abs(X - x) < 84) & (Y > y) & (Y < y + 9 + hang)
    canvas.own(under | grass)
    rock(canvas, under, ROCK, 12, 19, 222, 0.66 - (Y - y) / 90)
    canvas.lay(edge(under, 0, 1) | edge(under, 1, 0) | edge(under, -1, 0), ROCK[0])
    level = 0.50 + 0.34 * np.clip(1 - np.hypot((X - x + 14) / 70, (Y - y) / 15), 0, 1) + (layered_noise(X / 6, Y / 2.4, 223, 3) - 0.5) * 0.45
    canvas.lay(grass, shade(level, GREEN))
    # The seam of magic along its coast, in its five colours.
    turn = np.mod((np.arctan2(Y - y, X - x) / math.tau + 0.5) * 5, 5).astype(int)
    coast = edge(grass, 0, 1) | edge(grass, 1, 0) | edge(grass, -1, 0) | (edge(grass, 0, -1) & (hash2(X, Y, 224) > 0.35))
    colours = ramp("#c04fe0", "#ff8a3c", "#ffd766", "#9be04a", "#4fd6dc")
    canvas.burn(coast, colours[turn])
    _circle(canvas, x, y + 2)
    _things(canvas, x, y)
    for dx, dy, r in ((-128, 12, 13), (118, 22, 10), (100, -22, 7)):
        _crumb(canvas, x + dx, y + dy, r)


def _dark(canvas: Canvas) -> None:
    """The hollow it floats in: a blue-violet breath of motes, thickest about the island."""
    x, y = HUB_AT
    empty = canvas.region == 0
    near = np.clip(1 - np.hypot((X - x) / 190, (Y - y + 10) / 92), 0, 1)
    glow = np.floor(near ** 1.5 * 8 + dither(*X.shape) * 0.95) / 8
    canvas.day += np.where((empty & (Y > 560))[..., None], glow[..., None] * rgb("#5a4fa8") * 0.55, 0)
    canvas.lay(empty & (Y > 580) & (hash2(X, Y, 225) > 0.9945) & (near > 0.05), rgb("#9be8f0"), 0.8)


def _circle(canvas: Canvas, x: float, y: float) -> None:
    """The rune circle, awake: a run begins on it."""
    squash = 0.27
    d = np.hypot(X - x, (Y - y) / squash)
    slab = d < 34
    canvas.lay(slab, shade(0.6 - d / 90 + (layered_noise(X / 3, Y / 2, 226, 2) - 0.5) * 0.3, ramp("#1b1930", "#2b2843", "#403c5e", "#5a5680")))
    canvas.lay(edge(slab, 0, -1), rgb("#8a86b0"))
    canvas.lay(edge(slab, 0, 1), INK)
    angle = np.arctan2((Y - y) / squash, X - x)
    marks = (np.abs(d - 23.5) < 2.6) & (np.mod(angle * 14 / math.tau, 1) < 0.55)
    canvas.burn((np.abs(d - 30) < 1.9) | (np.abs(d - 17) < 1.9) | marks | (d < 6), rgb(RUNE))
    canvas.burn(d < 3.6, rgb("#ffffff"))
    canvas.lit(x, y - 2, 62, "#5fd6e8", 0.9, 0.45, halo=0.22)
    # It stands up as light.
    for r, high, much in ((30, 26, 0.34), (17, 38, 0.30)):
        wall = np.abs(np.abs(X - x) - r) < 2.2
        rise = np.clip((y - Y) / high, 0, 1)
        up = wall & (Y < y) & (rise < 1)
        canvas.fire[up] += (rgb(RUNE) * much)[None] * (1 - rise[up])[:, None]


def _things(canvas: Canvas, x: float, y: float) -> None:
    def put(parts: list[sr.Part], wide: float, high: float, scale: float, dx: float, dy: float) -> None:
        canvas.stand(small(parts, wide, high, scale), x + dx, y + dy)

    keeper = next(look for state, look, _ in pa.KEEPER_LOOKS if state == "awake")
    canvas.stand(small(ha.fallen_tower(), ha.TOWER_W, ha.TOWER_H, 0.32), x + 48, y - 6, flip=True)
    put(ha.gong(), ha.GONG_W, ha.GONG_H, 0.52, -58, -4)
    put(keeper(0), pa.KEEPER_W, pa.KEEPER_H, 0.60, -34, -8)
    put(ha.lantern(), 24, 52, 0.46, 10, -10)
    put(ha.cauldron(True), ha.FIRE_W, ha.FIRE_H, 0.42, 62, 7)
    canvas.lit(x + 64, y - 4, 40, "#ff9a3c", 0.9, 0.6, halo=0.25)
    canvas.lit(x + 12, y - 26, 24, "#ffc060", 0.6, 0.8, halo=0.3)


def _crumb(canvas: Canvas, x: float, y: float, r: float) -> None:
    """A small stone afloat beside it."""
    top = np.hypot((X - x) / r, (Y - y) / (r * 0.3)) < 1
    body = top | ((np.abs(X - x) < r * (1 - (Y - y) / r / 1.1)) & (Y > y) & (Y < y + r))
    canvas.own(body)
    canvas.lay(body, shade(0.95 - (Y - y) / r * 0.5 - (X - x) / r * 0.25, ROCK))
    canvas.lay(top, GREEN[2])
    canvas.lay(edge(top, 0, -1), GREEN[4])


def bridge(canvas: Canvas) -> None:
    """Stones of light lying in the empty air, one after another, to the Vaults' open arch."""
    canvas.place = HUB
    line = curve(ROAD[HUB], 1.0)
    way = np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
    for i, at in enumerate((0.70, 0.79, 0.88)):
        px, py = line[int(np.searchsorted(way, at * way[-1]))]
        d = np.hypot((X - px) / 6.2, (Y - py + (i % 2)) / 2.5)
        canvas.own(d < 1)
        canvas.lay(d < 1, rgb("#2b2843"))
        canvas.burn(((d < 1) & (d > 0.62)) | (d < 0.25), rgb(RUNE))
        canvas.lit(px, py, 17, "#5fd6e8", 0.6, 0.5, halo=0.3)
        canvas.lay((np.abs(X - px) < 0.6) & (Y > py + 3) & (Y < py + 9 + i * 2), rgb(RUNE), 0.35)
