# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Castle Gardens: a terrace on the cliff where nothing grows as it likes. Hedges in lines, lawns in stripes, a round
pond, lamps along the walks."""

from __future__ import annotations

import gardens_art as gd
import numpy as np

from ..paint import INK, X, Y, Canvas, along, crown, curve, edge, inside, layered_noise, leaves, ramp, rgb, shade, small
from ..plan import GARDENS, PLATEAU_BACK, PLATEAU_LIP, ROAD

YEW = ramp("#0a1a22", "#12303a", "#1b474b", "#2f6b66", "#5b9a8c", "#a4d2c4")
LAWN = ramp("#123a38", "#1a4f46", "#246654", "#367e62", "#569a72")
GRAVEL = ramp("#3f4862", "#5a6480", "#77829c", "#96a1ba", "#bccadb")
POND = (962.0, 366.0, 52.0, 16.0)


def ground() -> np.ndarray:
    return (Y > PLATEAU_BACK) & (Y < PLATEAU_LIP) & (X > 700 + np.abs(Y - 340) * 0.25) & (X < 1140)


def paint(canvas: Canvas) -> None:
    canvas.place = GARDENS
    held = ground()
    canvas.own(held)
    # Lawns mown in stripes that run toward the castle.
    lean = (X - 850) / (1 + (Y - 280) / 150 * 0.55)
    stripe = np.mod(np.floor(lean / 13), 2)
    level = 0.50 + (stripe - 0.5) * 0.24 - (X - 700) / 1500 + (layered_noise(X / 5, Y / 2, 161, 2) - 0.5) * 0.18
    canvas.lay(held, shade(level, LAWN, 0.5))
    _walks(canvas, held)
    _pond(canvas)
    _beds(canvas)
    _glasshouse(canvas)
    _hedges(canvas)
    _things(canvas)


def _walks(canvas: Canvas, held: np.ndarray) -> None:
    ways = [(curve(ROAD[GARDENS], 2.0), 7.5), (curve([(894, 404), (890, 370), (888, 340), (888, 326)], 2.0), 5.0),
            (curve([(752, 344), (820, 340), (888, 334), (980, 332), (1070, 344)], 2.0), 4.5)]
    for line, wide in ways[::-1]:
        far, _ = along(line, wide + 3)
        kerb = (far < wide + 1.6) & held
        walk = (far < wide) & held
        canvas.lay(kerb, rgb("#2c3349"))
        canvas.lay(walk, shade(0.62 + (layered_noise(X / 2.4, Y / 1.4, 162, 2) - 0.5) * 0.5, GRAVEL))
        canvas.lay(edge(walk, 0, -1), GRAVEL[0])


def _pond(canvas: Canvas) -> None:
    x, y, rx, ry = POND
    ring = lambda grow: ((X - x) / (rx + grow)) ** 2 + ((Y - y) / (ry + grow * 0.7)) ** 2 < 1  # noqa: E731
    canvas.lay(ring(11), shade(0.62 + (layered_noise(X / 2.4, Y / 1.4, 163, 2) - 0.5) * 0.5, GRAVEL))
    side = ((X - x) / (rx + 4)) ** 2 + ((Y - y - 4) / (ry + 3)) ** 2 < 1
    canvas.lay(side, rgb("#2c3349"))
    canvas.lay(ring(4), GRAVEL[3])
    canvas.lay(ring(4) & (X > x + 10), GRAVEL[1])
    water = ring(0)
    canvas.ink_round(water, rgb("#1b2236"))
    canvas.lay(water, shade(0.30 + (layered_noise(X / 9, Y / 2, 164, 2) - 0.5) * 0.4, ramp("#0f3f4a", "#17606a", "#238a88", "#5fd3bd")))
    canvas.water |= water
    # The moon lies in it.
    canvas.lay(((X - x + 20) / 9) ** 2 + ((Y - y + 1) / 4) ** 2 < 1, rgb("#e8f2ff"))
    canvas.lay((np.abs(Y - y - 5) < 0.6) & (np.abs(X - x + 20) < 8), rgb("#c4e2ec"))
    for lx, ly in ((980, 360), (988, 371), (968, 376), (998, 363)):
        pad = ((X - lx) / 4.5) ** 2 + ((Y - ly) / 1.8) ** 2 < 1
        canvas.lay(pad, rgb("#3f8a5e"))
        canvas.lay(pad & (Y > ly + 0.5), rgb("#1f5a48"))


def _beds(canvas: Canvas) -> None:
    """Flowers in squares: some burn, some are pale as the moon."""
    for x, y, w, h, colours in ((846, 372, 30, 11, ("#8f2d2a", "#e0592f", "#ffa23c")), (802, 358, 22, 8, ("#5b8f88", "#c4e2ec", "#ffffff")),
                                      (1062, 370, 22, 8, ("#8f2d2a", "#e0592f", "#ffa23c")), (930, 342, 24, 5, ("#5b8f88", "#c4e2ec", "#ffffff"))):
        slope = (Y - y) * 0.35 * np.sign(850 - x)
        bed = (np.abs(X - x - slope) < w) & (np.abs(Y - y) < h)
        rim = (np.abs(X - x - slope) < w + 3) & (np.abs(Y - y) < h + 2.4)
        canvas.lay(rim, YEW[2])
        canvas.lay(rim & (Y < y - h), YEW[4])
        canvas.lay(rim & (Y > y + h), YEW[0])
        canvas.lay(bed, rgb("#2a1c2e"))
        name, _, ox, oy = leaves(4.2, 3.0, 173)
        round_ = np.hypot(ox, oy) < 0.42
        canvas.lay(bed & round_, rgb(colours[1]))
        canvas.lay(bed & round_ & (ox + oy < -0.12), rgb(colours[2]))
        canvas.lay(bed & round_ & (ox + oy > 0.22), rgb(colours[0]))
        canvas.lay(bed & ~round_ & (name > 0.5), YEW[3])


def _glasshouse(canvas: Canvas) -> None:
    """A house of glass at the far side, a round roof between two low ones, green in it and a light left on."""
    foot = 318.0
    parts = (((X - 848) / 34, 26.0, 13.0), ((X - 928) / 34, 26.0, 13.0), ((X - 888) / 25, 36.0, 27.0))
    for i, (across, high, bow) in enumerate(parts):
        roof = foot - high + 8 - bow * np.sqrt(np.clip(1 - across**2, 0, 1))
        body = (np.abs(across) < 1) & (Y > roof) & (Y < foot)
        canvas.own(body)
        canvas.ink_round(body)
        glass = 0.62 - across * 0.30 - (Y - roof) / 130 + (layered_noise(X / 7, Y / 5, 176, 2) - 0.5) * 0.3
        canvas.lay(body, shade(glass, ramp("#0f2a38", "#17424c", "#22616a", "#3d8c8a", "#7cc0b4", "#c4ecdd"), 0.4))
        plants = body & (Y > foot - 7 - 15 * layered_noise(X / 5, X * 0 + i, 177, 2))
        canvas.lay(plants, shade(0.5 + (layered_noise(X / 2.5, Y / 2.5, 178, 2) - 0.5) * 0.8, ramp("#0c2424", "#1a4f46", "#367e62")), 0.75)
        angle = np.mod(across * 4.0 / np.sqrt(np.clip(1 - np.clip((foot - high + 8 - Y) / bow, 0, 0.98) ** 2, 0.05, 1)) + 0.03, 1)
        canvas.lay(body & (angle < 0.12), rgb("#dce8ee"), 0.85)
        canvas.lay(body & ((np.abs(Y - foot + high - 8) < 0.9) | (Y > foot - 3)), rgb("#dce8ee"))
        canvas.lay(edge(body, 0, -1) | edge(body, -1, 0), rgb("#f4fbff"))
    knob = (np.abs(X - 888) < 1.6) & (Y > 252) & (Y < 264)
    canvas.lay(knob, rgb("#dce8ee"))
    door = (np.abs(X - 888) < 6) & (Y > 300) & (Y < foot)
    canvas.lay(door, rgb("#0f2a38"))
    canvas.lay(edge(door, 1, 0) | edge(door, -1, 0) | edge(door, 0, -1), rgb("#dce8ee"))
    canvas.lit(888, 306, 52, "#ffc060", 0.8, 0.8, halo=0.3)


def hedge(canvas: Canvas, points: list[tuple[float, float]], high: float, teeth: bool = False) -> None:
    """A clipped hedge along a line: its lit top, its face, its foot in the dark."""
    line = curve(points, 1.0)
    x0, x1 = line[:, 0].min(), line[:, 0].max()
    order = np.argsort(line[:, 0])
    foot = np.interp(X[0], line[order, 0], line[order, 1])
    span = (X >= x0) & (X <= x1)
    notch = np.where((np.mod(X, 16) < 8) & teeth, 5.0, 0.0)
    top = foot - high - notch
    body = span & (Y > top) & (Y < foot)
    canvas.dim(span & (Y >= foot) & (Y < foot + high * 0.35), 0.5, "#0a1a22")
    canvas.own(body)
    name, border, ox, oy = leaves(3.4, 3.0, 171)
    down = (Y - top) / high
    light = 0.60 - down * 0.40 + (name - 0.5) * 0.24 - (ox + oy) * 0.22 - (X - 700) / 2600
    canvas.lay(body, shade(light, YEW, 0.4))
    lid = body & (Y < top + 3.6)
    canvas.lay(lid, shade(0.82 + (name - 0.5) * 0.3 - (X - 700) / 2200, YEW, 0.4))
    canvas.lay(body & (Y < top + 1), YEW[5])
    canvas.lay(edge(body, 1, 0) | edge(body, 0, 1), YEW[0])
    canvas.ink_round(body, rgb("#08131b"))


def _hedges(canvas: Canvas) -> None:
    # The maze at the back, a few walls of it, then the long hedge along the cliff.
    for points, high in (([(800, 306), (830, 302), (848, 300)], 10), ([(966, 302), (1040, 306), (1104, 332)], 10),
                               ([(984, 316), (1040, 320)], 8), ([(1006, 330), (1072, 336)], 8), ([(1070, 352), (1112, 354)], 8),
                               ([(804, 322), (844, 318)], 8), ([(712, 344), (736, 336)], 8)):
        hedge(canvas, points, high)
    for a, b in ((716, 846), (866, 958), (982, 1050)):
        hedge(canvas, [(x, float(PLATEAU_LIP[x]) + 1) for x in range(a, b + 1, 8)], 13, teeth=True)


def _things(canvas: Canvas) -> None:
    statue = small(gd.statue(), gd.STATUE_W, gd.STATUE_H, 0.4)
    things: list[tuple[float, float, str]] = [(728, 362, "tree"), (742, 394, "ball"), (786, 400, "tree"), (870, 398, "ball"), (908, 392, "tree"),
                                              (1034, 390, "ball"), (822, 338, "ball"), (868, 334, "tree"), (908, 334, "tree"), (1084, 392, "tree"), (1040, 352, "ball")]
    for x, y, what in sorted(things, key=lambda t: t[1]):
        shadow = inside([(x - 5, y - 1), (x + 5, y - 1), (x + 24, y + 9), (x + 15, y + 10)]) & ground()
        canvas.dim(shadow, 0.45, "#0a1a22")
        if what == "tree":
            _cone(canvas, x, y)
        else:
            for r, up in ((8.0, 7), (6.0, 19), (4.0, 28)):
                crown(canvas, x, y - up, r, r * 0.92, YEW, int(x) + up, 2.6, 0.55)
    canvas.dim(inside([(822, 392), (848, 392), (884, 402), (866, 404)]) & ground(), 0.45, "#0a1a22")
    canvas.stand(statue, 834, 394, tint=(0.95, 0.97, 1.08))
    for x, y in ((776, 402), (812, 416), (900, 418), (940, 394), (1020, 412), (764, 334), (850, 346), (1096, 390), (926, 342), (1010, 350)):
        lamp(canvas, x, y)


def _cone(canvas: Canvas, x: float, y: float) -> None:
    body = (Y > y - 32) & (Y < y - 2) & (np.abs(X - x) < (Y - y + 33) * 0.27)
    name, _, ox, oy = leaves(3.0, 2.6, 172)
    across = (X - x) / ((Y - y + 33) * 0.27 + 0.1)
    canvas.own(body)
    canvas.lay(body, shade(0.52 - across * 0.36 + (name - 0.5) * 0.24 - (ox + oy) * 0.2, YEW, 0.3))
    canvas.ink_round(body, rgb("#08131b"))
    pot = (Y >= y - 3) & (Y < y + 1) & (np.abs(X - x) < 4)
    canvas.lay(pot, rgb("#8e9ab2"))
    canvas.lay(pot & (X > x), rgb("#4b556e"))


def lamp(canvas: Canvas, x: float, y: float) -> None:
    post = (np.abs(X - x) < 1.1) & (Y > y - 20) & (Y < y)
    head = (np.abs(X - x) < 3.2) & (Y > y - 27) & (Y < y - 19)
    lid = (np.abs(X - x) < 4.2 - (y - 27 - Y) * 1.1) & (Y > y - 30) & (Y < y - 26)
    canvas.own(post | head | lid)
    canvas.lay(post | head | lid, INK)
    canvas.lay(post & (X < x), rgb("#8e9ab2"))
    canvas.burn((np.abs(X - x) < 2) & (Y > y - 26) & (Y < y - 20), rgb("#ffb84a"))
    canvas.burn((np.abs(X - x) < 1) & (Y > y - 25) & (Y < y - 21), rgb("#fff6c8"))
    canvas.lit(x, y - 12, 40, "#ffb050", 0.70, 0.6, halo=0.26)
