# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Lost Shore: a bay of pale sand under the jungle's dark, the last ember of the day on the water; at the land's edge
the sea is cut open too, and pours over."""

from __future__ import annotations

import math

import numpy as np
import shore_art as sa
import sprite_rules as sr

from .paint import INK, X, Y, Canvas, along, blur, crown, curve, edge, inside, layered_noise, ramp, rgb, rock, shade, small
from .plan import CLIFF_FOOT, CREST, HORIZON, LIP, PLATEAU_LIP, ROAD, SHORE, UNDER

SEA = ramp("#0a2036", "#0c3044", "#0f4452", "#125c62", "#1a7a78", "#2ba397", "#5fd3bd", "#a9efda")
SAND = ramp("#4e3a52", "#7a5a5e", "#a67f68", "#cfa678", "#ecca96", "#fae6bb")
LEAVES = ramp("#07161c", "#0c2424", "#12362c", "#1c4d33", "#33693a", "#5c8c45", "#93b45c")
CLIFF = ramp("#17152a", "#25223f", "#383556", "#4f4d72", "#6c6d94", "#93a0c4")
SURFACE = 644
FALL = (1118, 1216)


def beach() -> np.ndarray:
    """The sand, from the hill's grass to the rocks under the cliff steps."""
    bay = inside(curve([(640, 470), (720, 500), (820, 520), (920, 526), (1020, 520), (1072, 500), (1104, 480), (1128, 484), (1132, 512),
                        (1108, 552), (1060, 590), (980, 612), (890, 622), (800, 628), (756, 636), (720, 624), (640, 560)]))
    left = (X > 660) & (X < 762 + 5 * layered_noise(Y / 6, Y * 0, 153, 2)) & (Y > 560) & (Y < LIP + 1)
    return bay | left | ((X > 560) & (X < 750) & (Y > 462) & (Y < LIP + 1) & (Y > CREST - 2))


def paint(canvas: Canvas) -> None:
    canvas.place = SHORE
    sand = beach()
    _sea(canvas, sand)
    _cut(canvas)
    _sand(canvas, sand)
    _wreck(canvas)
    _cliff(canvas)
    _jungle(canvas)
    _things(canvas)


def _sea(canvas: Canvas, sand: np.ndarray) -> None:
    sea = (Y > HORIZON) & (Y < SURFACE) & (X > 700)
    canvas.own(sea)
    near = blur(sand.astype(float), 13)
    far = np.clip((Y - HORIZON) / 150, 0, 1)
    ripple = (layered_noise(X / (10 + 26 * far), Y / (1.3 + 2.6 * far), 121, 3) - 0.5)
    level = 0.20 + near * 1.25 + ripple * 0.17 + (1 - far) * 0.06
    canvas.lay(sea, shade(level, SEA, 0.5))
    # The ember of the day lies on it in short strokes, thickest under the horizon.
    ember = np.clip(1 - (Y - HORIZON) / 120, 0, 1) * np.clip(1 - np.abs(X - 1215) / 190, 0, 1)
    glint = sea & (layered_noise(X / (7 + 16 * far), Y / 1.5, 122, 2) > 0.82 - ember * 0.44) & (ember > 0.02)
    canvas.lay(glint, shade(ember * 1.1, ramp("#8c3f60", "#cf5b50", "#ee8a4c", "#ffc27a")))
    canvas.lay(sea & (Y < HORIZON + 1.5), rgb("#f3a868"))
    # The moon's own glitter, nearer.
    glint = sea & (layered_noise(X / 14, Y / 1.7, 123, 2) > 0.77) & (Y > 520)
    canvas.lay(glint, SEA[6], 0.7)
    canvas.water |= sea
    # Three lines of foam where it runs out on the sand.
    wash = near + (layered_noise(X / 16, Y / 9, 124, 2) - 0.5) * 0.08
    for at, thick, much in ((0.40, 0.045, 0.95), (0.27, 0.022, 0.7), (0.17, 0.014, 0.45)):
        canvas.lay(sea & (np.abs(wash - at) < thick), rgb("#d6fff0"), much)


def _cut(canvas: Canvas) -> None:
    """The sea cut open at the land's edge: green glass, sand under it, and the lost lying there."""
    left = 744
    bed = 684 + 6 * np.sin(X / 58) + 4 * layered_noise(X / 22, X * 0, 125, 3)
    # The beach goes on down under the water.
    bed = bed - 42 * np.clip((850 - X) / 104, 0, 1) ** 1.6
    glass = (Y >= SURFACE) & (Y < bed) & (Y > LIP) & (X > left)
    canvas.own(glass)
    deep = (Y - SURFACE) / 42
    level = 0.74 - deep * 0.55 + (layered_noise((X + Y * 0.7) / 26, Y / 60, 126, 3) - 0.5) * 0.30
    canvas.lay(glass, shade(level, SEA[:7], 0.6))
    # Light coming down through it, slanting.
    beams = layered_noise((X - (Y - SURFACE) * 0.6) / 13, X * 0, 127, 2) > 0.62
    canvas.lay(glass & beams & (deep < 0.85), SEA[6], 0.26)
    canvas.lay(glass & (Y < SURFACE + 1.4), rgb("#c9fff0"))
    canvas.lay(glass & (Y < SURFACE + 3) & (Y >= SURFACE + 1.4), SEA[6], 0.7)
    canvas.water |= glass
    floor = (Y >= bed) & (Y < bed + 9) & (Y < UNDER) & (X > left - 8)
    canvas.own(floor)
    canvas.lay(floor, shade(0.6 - (Y - bed) / 16 + (layered_noise(X / 3, Y / 3, 128, 2) - 0.5) * 0.4, SAND * 0.62))
    # Weed, fish, a staff that sank.
    for x in (838, 852, 884, 996, 1004, 1078, 1244, 1256):
        foot = float(bed[0, x])
        for k in range(3):
            line = np.array([(x + k * 4 + 2.4 * math.sin(t * 0.33 + k), foot - t) for t in range(0, 14 + (k * 7 + x) % 12, 2)], float)
            far, _ = along(line, 2)
            canvas.lay(far < 1.0, rgb("#1d5a3c") if k % 2 else rgb("#2f8a5a"))
    for x, y, s in ((872, 658, 1), (884, 664, 1), (878, 669, 1), (1030, 657, -1), (1040, 663, -1)):
        body = ((X - x) / 4) ** 2 + ((Y - y) / 1.7) ** 2 < 1
        tail = (np.abs(X - x + s * 5) < 1.6) & (np.abs(Y - y) < np.abs(X - x + s * 3) * 0.9)
        canvas.lay(body | tail, rgb("#ffb46a"))
        canvas.lay(body & (Y > y + 0.4), rgb("#c9603f"))
    sunk = small([sr.rod((4, 10), (30, 13), 1.8, 2.1, material="Wood", surface="grain"), sr.ring((36, 13.6), 6, 3.2, material="Spark"), sr.ball((36, 13.6), 2, 2, material="Ice")], 44, 24, 0.8)
    canvas.stand(sunk, 956, float(bed[0, 956]) + 3, dark=0.3, toward="#0f4452")
    canvas.water[(Y >= bed) & (Y < bed + 9)] = False


def falls(canvas: Canvas) -> None:
    """The sea going over the edge into the void (last: it falls over the rock and out of the picture)."""
    x0, x1 = FALL
    ragged = 3.5 * (layered_noise(Y / 9, Y * 0, 129, 2) - 0.5)
    body = (X > x0 + ragged) & (X < x1 - ragged) & (Y > SURFACE - 2)
    canvas.place = SHORE
    canvas.own(body)
    strand = layered_noise(X / 3.4, Y / 46, 130, 3)
    canvas.lay(body, shade(0.30 + strand * 0.75 - (Y - SURFACE) / 260, SEA[2:]))
    canvas.lay(body & (strand > 0.63), rgb("#d6fff0"), 0.85)
    canvas.lay(body & (Y < SURFACE + 3), rgb("#e9fff6"))
    canvas.lay(edge(body, 1, 0) | edge(body, -1, 0), SEA[1])
    canvas.water |= body
    for k in range(60):
        x, y = x0 - 7 + (x1 - x0 + 14) * ((k * 0.618) % 1), SURFACE + 20 + (k * 37 % 66)
        if x < x0 + 1 or x > x1 - 1:
            canvas.day[min(int(y), 719), min(int(x), 1279)] = rgb("#a9efda")


def _sand(canvas: Canvas, sand: np.ndarray) -> None:
    canvas.own(sand)
    near = blur((~sand & (canvas.water)).astype(float), 11)
    level = 0.80 - near * 1.15 + (layered_noise(X / 30, Y / 6, 131, 3) - 0.5) * 0.32 - np.clip((560 - Y) / 60, 0, 1) * 0.16
    level = np.where(near > 0.36, 0.24, level)
    canvas.lay(sand, shade(level, SAND, 0.55))
    # Ripples the wind left.
    lines = np.mod(Y + 3 * np.sin(X / 15) + 5 * layered_noise(X / 40, Y / 20, 132, 2), 7) < 1
    canvas.lay(sand & lines & (near < 0.22) & (layered_noise(X / 18, Y / 9, 133, 2) > 0.52), SAND[2], 0.55)
    # The road: trodden sand, deep prints in it.
    line = curve(ROAD[SHORE][:10], 2.0)
    far, way = along(line, 14)
    track = (far < 6.5 + 1.5 * layered_noise(way / 9, way * 0, 134, 2)) & sand
    canvas.lay(track, shade(0.52 + (layered_noise(X / 4, Y / 2, 135, 2) - 0.5) * 0.4, SAND), 0.85)
    canvas.lay(edge(track, 0, -1), SAND[1])
    canvas.lay(edge(track, 0, 1), SAND[5])


def _wreck(canvas: Canvas) -> None:
    """A ship that ran onto the shoal: half its hull, bare ribs, a mast with what is left of its sail."""
    wood = dict(material="Wood", surface="grain")
    ribs = []
    for i, (x, tall) in enumerate(((60, 20), (69, 27), (78, 23), (87, 31), (96, 24), (104, 16))):
        ribs.append(sr.rod((x, 62), (x + 6, 62 - tall), 2.0, 1.2, seed=i, **wood))
    hull = [(4, 34), (18, 40), (40, 43), (62, 43), (70, 47), (66, 52), (82, 54), (112, 56), (104, 70), (24, 70), (12, 56)]
    parts = [
        sr.rod((44, 50), (54, -14), 2.6, 1.7, seed=8, **wood), sr.rod((34, 6), (72, 0), 1.5, 1.3, seed=9, **wood),
        sr.poly([(36, 7), (69, 2), (72, 18), (64, 16), (66, 30), (56, 24), (50, 34), (44, 26), (38, 30)], material="Bone", surface="grain", seed=3),
        *ribs, sr.poly(hull, bevel=1.4, seed=5, **wood),
        *[sr.rod((10 + k, 45 + k * 5.6), (100 + k * 2, 59 + k * 4.0), 0.6, colour="#3d2a2e", seam=False) for k in range(3)],
        sr.ball((30, 52), 3.0, 3.0, colour="#14121f"), sr.ball((44, 54), 3.0, 3.0, colour="#14121f"),
        sr.rod((4, 34), (-8, 26), 1.8, 1.0, seed=6, **wood),
    ]
    body = small([sr.moved(p, 10, 18) for p in parts], 130, 92, 0.94)
    mask = canvas.stand(body, 1206, 560, tint=(0.82, 0.76, 0.95))
    wet = mask & (Y > 554)
    canvas.lay(wet, SEA[4])
    for y, much in ((554, 0.9), (559, 0.5), (565, 0.35)):
        line = (np.abs(Y - y - 1.6 * np.sin(X / 9)) < 0.8) & (np.abs(X - 1206) < 68 - (y - 554)) & (layered_noise(X / 9, Y, 136, 2) > 0.36)
        canvas.lay(line, rgb("#d6fff0"), much)


def _cliff(canvas: Canvas) -> None:
    """The rock the gardens stand on."""
    face = (Y > PLATEAU_LIP) & (Y < CLIFF_FOOT + 26) & (X > 566 + np.clip(Y - 345, 0, 200) * 0.40 + 12 * layered_noise(Y / 11, Y * 0, 150, 3)) & (X < 1126)
    canvas.ink_round(face)
    canvas.own(face)
    level = 0.62 - (Y - PLATEAU_LIP) / 210 - np.clip((X - 900) / 500, 0, 1) * 0.35
    rock(canvas, face, CLIFF, 15, 38, 137, level)
    canvas.lay(face & (Y < PLATEAU_LIP + 2), CLIFF[5])
    # The steps up it, cut to and fro, to the gardens' gate.
    line = np.array([(1090, 512), (1062, 480), (1094, 452), (1056, 424), (1066, 402)], float)
    far, way = along(line, 12)
    steps = (far < 7) & (Y < 516)
    canvas.own(steps)
    canvas.lay(steps, CLIFF[2])
    canvas.lay(steps & (np.mod(Y, 5) < 3), CLIFF[5])
    canvas.lay(steps & (np.mod(Y, 5) < 1), rgb("#dbe6f7"))
    canvas.lay(edge(steps, 1, 0) | edge(steps, 0, 1), INK)
    # Ivy down from the gardens.
    for x, long in ((612, 34), (636, 48), (690, 30), (752, 40), (770, 26), (848, 44), (872, 30), (936, 38), (1010, 26)):
        y = float(PLATEAU_LIP[x])
        for k in range(int(long / 6)):
            crown(canvas, x + 3 * math.sin(k * 1.3), y + 3 + k * 6, 8 - k * 0.7, 5, LEAVES[1:], x + k, 3.0, 0.42, ink=False)


def stream(canvas: Canvas) -> None:
    """The gardens' pond runs over the cliff and down through the trees to the sea."""
    canvas.place = SHORE
    top = float(PLATEAU_LIP[962])
    fall = (np.abs(X - 962 - 1.6 * np.sin(Y / 11)) < 6 + (Y - top) * 0.02) & (Y > top - 2) & (Y < 500)
    canvas.own(fall)
    strand = layered_noise(X / 2.2, Y / 24, 138, 2)
    canvas.lay(fall, shade(0.42 + strand * 0.6, SEA[3:]))
    canvas.lay(fall & (strand > 0.62), rgb("#e9fff6"))
    canvas.ink_round(fall, CLIFF[0])
    canvas.water |= fall


def _jungle(canvas: Canvas) -> None:
    dice = np.random.default_rng(139)
    canvas.place = SHORE
    line = curve([(600, 456), (650, 474), (720, 494), (800, 508), (880, 514), (960, 510), (1030, 496)], 2.0)

    def edge_at(x: float) -> float:
        return float(np.interp(x, line[:, 0], line[:, 1]))

    stream(canvas)
    for row, (lift, size, level) in enumerate(((50, 21, 0.30), (34, 20, 0.40), (17, 18, 0.50), (2, 15, 0.60))):
        step = 19 - row
        for i in range(int(430 / step)):
            x = 612 + i * step + float(dice.integers(-6, 7))
            if x > 1050 or abs(x - 962) < 13 and row < 3:
                continue
            r = size * (0.75 + 0.5 * dice.random())
            y = edge_at(x) - lift - r * 0.3 + float(dice.integers(-4, 5))
            crown(canvas, x, y, r, r * 0.74, LEAVES, 140 + row * 40 + i, 4.2, level + (dice.random() - 0.5) * 0.12)
        if row in (1, 2):
            for x, lean, scale in (((664, -1.0, 0.62), (842, 1.0, 0.70), (1002, 1.0, 0.6)) if row == 1 else ((736, 1.0, 0.6), (906, -1.0, 0.62))):
                canvas.stand(small(sa.palm(lean), sa.PALM_W, sa.PALM_H, scale), x, edge_at(x) - lift + 22, tint=(0.62, 0.78, 0.80))
    # Mouths where the dark comes out between the trees, and eyes in one.
    for x, w, h in ((788, 13, 20), (876, 10, 15)):
        y = edge_at(x) + 6
        mouth = ((X - x) / w) ** 2 + ((Y - y) / h) ** 2 < 1
        mouth &= Y < y + 1
        canvas.own(mouth)
        canvas.lay(mouth, rgb("#050d12"))
        canvas.ink_round(mouth & (Y < y), LEAVES[1])
    for x in (784, 791):
        canvas.burn((np.abs(X - x) < 1.6) & (np.abs(Y - edge_at(788) + 3) < 1.2), rgb("#e3cf6b"))
    for x, scale in ((706, 0.5), (822, 0.56)):
        canvas.stand(small(sa.great_trunk(), sa.TRUNK_W, sa.TRUNK_H, scale), x, edge_at(x) + 13, tint=(0.62, 0.68, 0.72))
    for i in range(34):
        x = 616 + i * 12.4
        if abs(x - 788) < 14 or abs(x - 876) < 11 or x > 1040:
            continue
        crown(canvas, x, edge_at(x) + 5 + float(dice.integers(-2, 3)), 9, 6, LEAVES[1:], 300 + i, 3.2, 0.56)


def _fringe(canvas: Canvas) -> None:
    """Where the trees end on the sand: their shade over it, and the grass that goes a little way out."""
    line = curve([(600, 456), (650, 474), (720, 494), (800, 508), (880, 514), (960, 510), (1040, 494)], 2.0)
    foot = np.interp(X[0], line[:, 0], line[:, 1])
    shade_foot = foot + 24 + 7 * layered_noise(X / 16, X * 0, 151, 2)
    under = (Y > foot - 4) & (Y < shade_foot) & (X > 620) & (X < 1044) & beach()
    canvas.dim(under, 0.46, "#241a3e")
    dice = np.random.default_rng(152)
    for i in range(70):
        x = int(624 + i * 6 + dice.integers(-2, 3))
        y = int(foot[x] + 12 + dice.integers(-1, 5))
        for dx, tall in ((-2, 4), (0, 8), (2, 6), (4, 3)):
            canvas.day[y - tall:y, x + dx] = LEAVES[4 if dx < 1 else 3]


def _things(canvas: Canvas) -> None:
    _fringe(canvas)

    def shadow(x: float, y: float, w: float) -> None:
        on = ((X - x - w * 0.55) / w) ** 2 + ((Y - y) / (w * 0.22)) ** 2 < 1
        canvas.dim(on & ~canvas.water, 0.42, "#2a1a40")

    palms = [(716, 538, -1.0, 0.66), (690, 530, 1.0, 0.56), (1140, 540, 1.0, 0.78), (984, 534, 1.0, 0.6), (664, 606, -1.0, 0.56)]
    for x, y, lean, scale in palms:
        shadow(x, y - 2, 26 * scale)
        canvas.stand(small(sa.palm(lean), sa.PALM_W, sa.PALM_H, scale * 0.86), x, y, tint=(0.88, 0.92, 0.96))
    for kind, x, y, scale in ((0, 1034, 622, 0.42), (1, 1060, 614, 0.3), (0, 1128, 566, 0.40), (1, 902, 624, 0.3)):
        canvas.stand(small(sa.beach_rock(kind), sa.ROCK_W, sa.ROCK_H, scale), x, y, tint=(0.9, 0.88, 1.0))
    shadow(806, 568, 12)
    canvas.stand(small(sa.sandcastle(), sa.CASTLE_W, sa.CASTLE_H, 0.6), 806, 570, tint=(0.95, 0.88, 0.92))
    canvas.stand(small(sa.shells(1), sa.SHELLS_W, sa.SHELLS_H, 0.5), 968, 604)
    canvas.stand(small(sa.shells(0), sa.SHELLS_W, sa.SHELLS_H, 0.5), 838, 612)
    # The ones who wash up here make a fire.
    for dx in (-5, 0, 5):
        far, _ = along(np.array([(890 + dx, 556), (890 - dx * 0.6, 546)], float), 3)
        canvas.lay(far < 1.4, rgb("#7a4a35"))
    flame = (np.abs(X - 890) < 5 * np.clip((550 - Y) / -14 + 1, 0, 1) ** 0.8) & (Y > 534) & (Y < 552)
    canvas.burn(flame, rgb("#e0592f"))
    canvas.burn(flame & (np.abs(X - 890) < 2.6) & (Y > 540), rgb("#ffc24a"))
    canvas.lit(890, 546, 84, "#ff8a3c", 0.9, 0.5, halo=0.2)

