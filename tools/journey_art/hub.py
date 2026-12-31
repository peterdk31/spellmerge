# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub: a small green islet of lost things in the void under the land, and the bridge of glyphs that leaves it."""

from __future__ import annotations

import numpy as np
import sprite_rules as sr

from .paint import X, Y, Canvas, blur, edge, layered_noise, ramp, rgb, rock, shade, small
from .plan import HUB, HUB_AT, ROAD, curve

GREEN = ramp("#152c2c", "#1f4438", "#2e5f44", "#4a7f50", "#7fa863")
ROCK = ramp("#100e1d", "#1c1931", "#2f2a4b", "#463f69", "#6b6296")


def paint(canvas: Canvas) -> None:
    canvas.place = HUB
    x, y = HUB_AT
    top = y + 2 * np.sin(X / 9)
    grass = ((X - x) / 60) ** 2 + ((Y - top) / 16) ** 2 < 1
    hang = 46 * np.clip(1 - ((X - x) / 60) ** 2, 0, 1) ** 0.7 * (0.55 + 0.8 * layered_noise(X / 7, X * 0, 221, 3))
    under = (np.abs(X - x) < 59) & (Y > top) & (Y < top + 8 + hang)
    canvas.own(under | grass)
    rock(canvas, under, ROCK, 13, 17, 222, 0.62 - (Y - y) / 90)
    canvas.lay(edge(under, 0, 1) | edge(under, 1, 0) | edge(under, -1, 0), ROCK[0])
    canvas.lay(grass, shade(0.60 - (X - x) / 190 + (layered_noise(X / 6, Y / 2.4, 223, 3) - 0.5) * 0.5, GREEN))
    canvas.lay(edge(grass, 0, -1) | edge(grass, -1, 0), GREEN[4])
    # The rune circle, lit: this is where a run is begun.
    for r, colour in ((22, "#4a4663"), (20, "#2b2840")):
        canvas.lay(((X - x - 4) / r) ** 2 + ((Y - y + 1) / (r * 0.33)) ** 2 < 1, rgb(colour))
    d = np.sqrt(((X - x - 4) / 20) ** 2 + ((Y - y + 1) / 6.6) ** 2)
    canvas.burn(((np.abs(d - 0.78) < 0.09) | (np.abs(d - 0.38) < 0.10)) & (d < 1), rgb("#7fe6e0"))
    canvas.lit(x + 4, y - 2, 40, "#5fd6e8", 0.8, 0.5, halo=0.2)
    wood = dict(material="Wood", surface="grain")
    gong = [sr.rod((5, 34), (5, 6), 1.9, seed=1, **wood), sr.rod((35, 34), (35, 6), 1.9, seed=2, **wood), sr.rod((1, 6), (39, 5), 2.2, seed=3, **wood),
            sr.ball((20, 20), 11.5, 11.5, material="Spark"), sr.ball((20, 20), 7, 7, colour="#b8801f"), sr.ball((19, 19), 3.4, 3.4, material="Spark")]
    canvas.stand(small(gong, 40, 36, 0.68), x - 34, y + 2)
    # A lamp of somebody's, a door that leads nowhere.
    door = [sr.box(0, 0, 16, 28, material="Wood", surface="grain"), sr.box(2.4, 2.4, 13.6, 27, material="Wood"), sr.ball((12, 15), 1.2, 1.2, material="Spark")]
    canvas.stand(small(door, 16, 28, 0.62, -0.1), x + 38, y - 4, tint=(0.85, 0.85, 1.0))


def bridge(canvas: Canvas) -> None:
    """Glyphs lying in the empty air between it and the Vaults' door."""
    canvas.place = HUB
    line = curve(ROAD[HUB], 1.0)
    for i in range(5):
        px, py = line[int((0.42 + i * 0.125) * len(line))]
        d = ((X - px) / 6.5) ** 2 + ((Y - py) / 2.8) ** 2
        canvas.own(d < 1)
        canvas.lay(d < 1, rgb("#2b2840"))
        canvas.burn((d < 1) & (d > 0.45) | (d < 0.1), rgb("#7fe6e0"))
        canvas.lit(px, py, 15, "#5fd6e8", 0.5, 0.5, halo=0.3)


__all__ = ["paint", "bridge", "blur"]
