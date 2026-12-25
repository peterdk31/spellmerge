#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lies on the jungle's floor and stands along its lip (docs/milestones/third-place.md, "White noon, green cave"):
roots, a great stump cut level with the ground, still water, moss, fallen leaves, mushrooms, the dark leaves along the
edge, and one shape of sun a room, in content/rooms/shore/lying/; the leaves and vines on the rim (`RoomRim`), and the
beach's dune grass, in content/rooms/shore/rim/. At 2x detail.

    python3 tools/jungle_lying_art.py [names]    # writes every file, or those named
    python3 tools/jungle_lying_art.py --check    # fails when a file differs from what the rules draw

As tools/shore_lying_art.py's: part of the ground, never turned over, no outline of what stands on it. Python 3.10 and
the standard library only.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shore_paint import RGB, ROOT, Looks, Noise, Point, Sheet, fill, frond, leaf, rgb, run, smooth, stroke  # noqa: E402

HERE = ROOT / "content/rooms/shore/lying"
RIM = ROOT / "content/rooms/shore/rim"
MOSS = tuple(rgb(c) for c in ("#1b2e22", "#2a4530", "#3f6640", "#5f8a4c", "#8db45c"))
BARK = tuple(rgb(c) for c in ("#2a2020", "#4a3628", "#6d5138", "#92704a"))
CUT = tuple(rgb(c) for c in ("#8a6236", "#b98a4c", "#d8b06c", "#efd595"))
WATER = tuple(rgb(c) for c in ("#0c2630", "#123946", "#1d5560", "#5fa39a", "#b9e2c8"))
FALLEN = tuple(rgb(c) for c in ("#7a5a30", "#9a7a3a", "#6e7a3c", "#a8602f"))
DARK_LEAF = tuple(rgb(c) for c in ("#0b1713", "#12251c", "#1c3a28", "#2f5a38"))
SHADOW: RGB = (10, 20, 18)
SUN: RGB = (255, 214, 112)
SUN_HEART: RGB = (255, 236, 156)


# --- roots and wood -----------------------------------------------------------------------------


def _root(sheet: Sheet, dice: random.Random, at: Point, turn: float, long: float, wide: float, noise: Noise, forks: int = 2) -> None:
    """A root lying in the moss from `at` on: rounded by three shades, its shade beside it, moss over it in places."""
    points, sway = [at], dice.uniform(0, math.tau)
    steps = max(4, int(long / 7))
    for i in range(steps):
        turn += 0.17 * math.sin(i * 0.55 + sway) + dice.uniform(-0.06, 0.06)
        points.append((points[-1][0] + 7 * math.cos(turn), points[-1][1] + 7 * math.sin(turn)))
        if forks and i in (steps // 3, steps * 2 // 3):
            _root(sheet, dice, points[-1], turn + dice.choice((-0.65, 0.65)), long * (0.62 - i / steps * 0.5), wide * 0.6 * (1 - i / steps * 0.6), noise, forks - 1)
    width = lambda t: wide * (1 - t) ** 0.8 * min(1.0, 0.15 + t / 0.09) + 0.8  # noqa: E731
    held = stroke(points, width)
    sheet.lay({(x + 3, y + 5) for x, y in held}, SHADOW, 0.42)
    lit = stroke([(x - wide * 0.24, y - wide * 0.34) for x, y in points], lambda t: width(t) * 0.42)
    low = held - stroke([(x - wide * 0.14, y - wide * 0.2) for x, y in points], lambda t: width(t) * 0.86)
    for x, y in held:
        moss = noise.deep(x / 40, y / 30, 2) > 0.63
        ramp = MOSS[1:4] if moss else BARK[:3]
        shade = 0 if (x, y) in low else (2 if (x, y) in lit else 1)
        # Its bark's grain runs with it.
        if not moss and shade == 1 and noise.at(x / 3.0 + y / 9.0, y / 4.0) > 0.78:
            shade = 0
        sheet.put(x, y, ramp[shade])


def roots(seed: int, w: int, h: int, count: int) -> Sheet:
    """A tree's roots seen from above, out from a middle where their trunk stood or stands."""
    dice, sheet, noise = random.Random(seed), Sheet(w, h), Noise(seed)
    for i in range(count):
        turn = math.tau * (i + dice.uniform(-0.25, 0.25)) / count
        reach = 1.0 / max(abs(math.cos(turn)) / (sheet.w / 2), abs(math.sin(turn)) / (sheet.h / 2))
        _root(sheet, dice, (sheet.w / 2 + 14 * math.cos(turn), sheet.h / 2 + 10 * math.sin(turn)), turn, reach * dice.uniform(0.62, 0.82), dice.uniform(6.5, 9.5), noise)
    return sheet


def root_run(seed: int) -> Sheet:
    """Two or three roots on their way somewhere, side by side, under and over one another."""
    dice, sheet, noise = random.Random(seed), Sheet(224, 112), Noise(seed)
    for i in range(3):
        _root(sheet, dice, (10, 78 + i * 34 + dice.uniform(-8, 8)), dice.uniform(-0.12, 0.12), dice.uniform(320, 380), 7.4 - i * 1.4, noise, 2)
    return sheet


def stump() -> Sheet:
    """The greatest tree there was, cut level with the ground: its rings, worn hollow in the middle where something sat
    and shone, its bark a sunk seam round it, moss creeping in. Flat: its upper left rim is in shade, its lower right lit."""
    sheet, noise, dice = Sheet(152, 120), Noise(6), random.Random(6)
    cx, cy = sheet.w / 2, sheet.h / 2

    def edge(a: float) -> float:
        return 0.86 + 0.055 * math.sin(3 * a + 0.6) + 0.045 * math.sin(5 * a + 2.0) + 0.02 * math.sin(11 * a)

    for y in range(sheet.h):
        for x in range(sheet.w):
            u, v = (x + 0.5 - cx) / (cx - 6), (y + 0.5 - cy) / (cy - 6)
            a = math.atan2(v, u)
            far = math.hypot(u, v) / edge(a)
            if far > 1.06:
                continue
            if far > 1.0:
                sheet.put(x, y, BARK[1] if u + v < 0 else BARK[2])
                continue
            if noise.deep(x / 34, y / 26, 2) + 0.42 * smooth(0.62, 1.0, far) > 0.86:
                sheet.put(x, y, MOSS[3] if noise.at(x / 5, y / 4) > 0.62 else MOSS[2])
                continue
            if far > 0.955:
                sheet.put(x, y, BARK[0] if u + v < 0 else BARK[1])
                continue
            ring = far * 17 + 1.6 * noise.at(x / 40 + 9, y / 34)
            grain = ring - math.floor(ring)
            shade = 1 if grain < 0.2 else (3 if grain > 0.72 else 2)
            if far > 0.86 and u + v < 0:
                shade -= 1
            # Cracks run in from the bark.
            crack = abs(math.sin(a * 3.5 + 0.8 + 0.25 * math.sin(far * 9)))
            if crack < 0.028 / max(far, 0.2) and far > 0.36:
                shade = 0
            # The hollow, worn and pale.
            if far < 0.24:
                shade = 0 if far > 0.2 and u + v < 0 else 3
            sheet.put(x, y, CUT[max(0, shade)])
    for _ in range(9):
        a, r = dice.uniform(0, math.tau), dice.uniform(0.35, 0.8)
        held = fill(leaf((cx + math.cos(a) * r * cx * 0.8, cy + math.sin(a) * r * cy * 0.8), dice.uniform(0, math.tau), dice.uniform(9, 14), 3.4))
        sheet.lay({(x + 1, y + 2) for x, y in held}, SHADOW, 0.3)
        sheet.lay(held, dice.choice(FALLEN), 1.0)
    return sheet


# --- water, moss, leaves ------------------------------------------------------------------------


def still(seed: int, w: int, h: int) -> Sheet:
    """Still water in a hollow of the moss, so dark it holds the leaves above it and a rag of sky. Sunk: its upper
    left bank in shade, its lower right one lit."""
    dice, noise, sheet = random.Random(seed), Noise(seed), Sheet(w, h)
    turns = [dice.uniform(0, math.tau) for _ in range(4)]

    def deep(x: float, y: float) -> float:
        u, v = (x - sheet.w / 2) / (sheet.w / 2 - 8), (y - sheet.h / 2) / (sheet.h / 2 - 8)
        a = math.atan2(v, u)
        edge = 0.78 + 0.12 * math.sin(2 * a + turns[0]) + 0.07 * math.sin(3 * a + turns[1]) + 0.04 * math.sin(5 * a + turns[2]) + 0.02 * math.sin(9 * a + turns[3])
        return (edge - math.hypot(u, v)) * min(sheet.w, sheet.h) / 2

    canopy: set[tuple[int, int]] = set()
    for _ in range(max(3, w * h // 1500)):
        canopy |= fill(leaf((dice.uniform(0.15, 0.85) * sheet.w, dice.uniform(0.2, 0.8) * sheet.h), dice.uniform(0, math.tau), dice.uniform(34, 62), dice.uniform(8, 14)))
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = deep(x + 0.5, y + 0.5)
            if far <= 0:
                if deep(x - 3, y - 4) > 0:
                    sheet.put(x, y, MOSS[3])
                elif far > -7 and noise.at(x / 5, y / 4) > 0.45:
                    sheet.put(x, y, MOSS[0], 190)
                continue
            if deep(x - 3, y - 5) <= 0:
                sheet.put(x, y, MOSS[0] if deep(x - 1, y - 2) <= 0 else WATER[0])
                continue
            # Long level rags of the sky between the leaves mirrored in it.
            sky = noise.deep(x / 90 + 3, y / 13, 2)
            colour = WATER[1] if (x, y) in canopy else WATER[2 if far > 5 else 1]
            if (x, y) not in canopy and sky > 0.60:
                colour = WATER[4] if sky > 0.71 else WATER[3]
            sheet.put(x, y, colour)
    return sheet


def moss(seed: int, w: int, h: int) -> Sheet:
    """A cushion of moss and grass, lit on its upper left, blades out over its edge."""
    dice, noise, sheet = random.Random(seed), Noise(seed), Sheet(w, h)
    grain = random.Random(seed + 1)
    for y in range(sheet.h):
        for x in range(sheet.w):
            u, v = (x + 0.5) / sheet.w * 2 - 1, (y + 0.5) / sheet.h * 2 - 1
            far = math.hypot(u, v) + 0.7 * (noise.deep(x / 46, y / 38, 3) - 0.5)
            if far > 0.82:
                continue
            lumps = noise.deep(x / 26 + 5, y / 20, 2) - noise.deep((x + 7) / 26 + 5, (y + 7) / 20, 2)
            shade = 2 + (1 if lumps + 0.14 * (grain.random() - 0.5) > 0.07 else 0) - (1 if lumps < -0.08 or far > 0.76 else 0)
            sheet.put(x, y, MOSS[shade])
    for _ in range(w * h // 150):
        a, r = dice.uniform(0, math.tau), math.sqrt(dice.random()) * 0.72
        x, y = sheet.w / 2 * (1 + math.cos(a) * r), sheet.h / 2 * (1 + math.sin(a) * r)
        for k in range(dice.randint(2, 4)):
            lean = dice.uniform(-0.7, 0.7)
            long = dice.uniform(7, 15)
            sheet.lay(stroke([(x + k * 2, y), (x + k * 2 + lean * long * 0.4, y - long * 0.6), (x + k * 2 + lean * long, y - long)], lambda t: 1.0 - 0.4 * t), MOSS[dice.choice((3, 3, 4))], 0.95)
    return sheet


def litter(seed: int) -> Sheet:
    """Leaves come down over the years, thin at the picture's rim."""
    dice, sheet = random.Random(seed), Sheet(160, 104)
    for _ in range(58):
        x, y = dice.gauss(0.5, 0.17) * sheet.w, dice.gauss(0.5, 0.17) * sheet.h
        held = fill(leaf((x, y), dice.uniform(0, math.tau), dice.uniform(8, 17), dice.uniform(2.4, 4.6)))
        colour = dice.choice(FALLEN)
        sheet.lay({(i + 1, j + 2) for i, j in held}, SHADOW, 0.35)
        sheet.lay(held, colour, 1.0)
        for i, j in held:
            if (i - 1, j - 1) not in held:
                sheet.over(i, j, (222, 190, 110), 0.38)
    return sheet


def shrooms(seed: int) -> Sheet:
    """A ring of small mushrooms seen from above, some of them glowing a little."""
    dice, sheet = random.Random(seed), Sheet(56, 44)
    for i in range(11):
        a = math.tau * i / 11 + dice.uniform(-0.2, 0.2)
        x, y, r = 56 + math.cos(a) * 36, 44 + math.sin(a) * 25, dice.uniform(3.0, 5.6)
        sheet.dab(x + 2, y + 3, r, SHADOW, 0.4)
        sheet.dab(x, y, r, (150, 108, 66))
        sheet.dab(x - 0.6, y - 0.8, r - 1.2, (206, 164, 104))
        sheet.dab(x - 1.2, y - 1.5, max(1.0, r - 3.2), (246, 224, 164))
    return sheet


def fringe(seed: int, w: int) -> Sheet:
    """Dark leaves along the room's edge, out to both sides of a line, on the floor under everyone."""
    dice, sheet = random.Random(seed), Sheet(w, 56)
    for layer, (count, long) in enumerate(((w // 7, 50), (w // 9, 40), (w // 12, 28))):
        for i in range(count):
            x = sheet.w * (i + dice.uniform(0.1, 0.9)) / count
            up = dice.random() < 0.5
            turn = (-1 if up else 1) * math.pi / 2 + dice.uniform(-0.75, 0.75)
            reach = long * dice.uniform(0.7, 1.05) * min(1.0, x / 60 + 0.35, (sheet.w - x) / 60 + 0.35)
            at = (x, 56 + dice.uniform(-5, 5))
            held = frond(at, turn, reach, dice.uniform(-0.6, 0.6), 9, 13) if dice.random() < 0.4 else fill(leaf(at, turn, reach, reach * 0.24, dice.random() < 0.3))
            sheet.lay({(p + 2, q + 3) for p, q in held}, SHADOW, 0.4)
            sheet.lay(held, DARK_LEAF[layer], 1.0)
            # A rib of light on the ones on top.
            if layer:
                tip = (at[0] + math.cos(turn) * reach * 0.8, at[1] + math.sin(turn) * reach * 0.8)
                sheet.lay(stroke([at, tip], lambda t: 0.8) & held, DARK_LEAF[layer + 1], 1.0)
    return sheet


# --- one shape of sun a room --------------------------------------------------------------------


def _sun(sheet: Sheet, inside: object, seed: int) -> Sheet:
    """Sun on the floor where `inside(x, y)` (0 at the edge, 1 deep in) says, its edge cut by the leaves it came
    through, its heart brighter, spots of it scattered round."""
    dice, noise = random.Random(seed), Noise(seed)
    cut: set[tuple[int, int]] = set()
    ends = [(x, y) for y in range(0, sheet.h, 9) for x in range(0, sheet.w, 9) if -0.05 < inside(x, y) < 0.10]  # type: ignore[operator]
    dice.shuffle(ends)
    for x, y in ends[: len(ends) // 3]:
        turn = dice.uniform(0, math.tau)
        cut |= frond((x, y), turn, dice.uniform(26, 52), dice.uniform(-0.7, 0.7), 9, 13) if dice.random() < 0.35 else fill(leaf((x, y), turn, dice.uniform(18, 40), dice.uniform(5, 9)))
    for y in range(sheet.h):
        for x in range(sheet.w):
            deep = inside(x, y)  # type: ignore[operator]
            if deep > 0 and (x, y) not in cut:
                heart = deep > 0.42 + 0.3 * (noise.at(x / 30, y / 24) - 0.5)
                sheet.put(x, y, SUN_HEART if heart else SUN, 138 if heart else 104)
            elif deep > 0:
                sheet.put(x, y, SUN, 34)
    for _ in range(26):
        x, y = dice.uniform(10, sheet.w - 10), dice.uniform(10, sheet.h - 10)
        if -0.5 < inside(x, y) < -0.08:  # type: ignore[operator]
            sheet.dab(x, y, dice.uniform(2, 5.5), SUN, 0.36)
    return sheet


def sun_round() -> Sheet:
    """The one hole in the roof: a ragged round of sun, leaves all about it."""
    sheet, noise = Sheet(240, 176), Noise(3)

    def inside(x: float, y: float) -> float:
        u, v = (x - sheet.w / 2) / (sheet.w / 2 - 12), (y - sheet.h / 2) / (sheet.h / 2 - 12)
        return 0.86 - math.hypot(u, v) + 0.30 * (noise.deep(x / 74, y / 66, 2) - 0.5)

    return _sun(sheet, inside, 3)


def sun_star() -> Sheet:
    """Four ways meet, and four rays do."""
    sheet = Sheet(320, 232)

    def inside(x: float, y: float) -> float:
        u, v = abs(x - sheet.w / 2) / (sheet.w / 2 - 12), abs(y - sheet.h / 2) / (sheet.h / 2 - 12)
        return (0.84 - (u**0.6 + v**0.6) ** (1 / 0.6) * 0.66 - 0.24 * max(u, v)) * 0.95

    return _sun(sheet, inside, 5)


def sun_slash() -> Sheet:
    """Where a giant fell, the roof is still open: one long slanted cut of sun."""
    sheet = Sheet(432, 200)

    def inside(x: float, y: float) -> float:
        along = (x - sheet.w / 2) / (sheet.w / 2 - 16)
        middle = sheet.h / 2 - 118 * along
        half = 66 * max(0.0, 1 - abs(along) ** 3.2) + 5 * math.sin(along * 17)
        return (half - abs(y - middle)) / 90 if abs(along) < 1 else -1.0

    return _sun(sheet, inside, 7)


def sun_way(seed: int) -> Sheet:
    """A stretch of a path in the sun, its ends dipping as the path does."""
    sheet = Sheet(336, 100)

    def inside(x: float, y: float) -> float:
        along = (x - sheet.w / 2) / (sheet.w / 2 - 12)
        middle = sheet.h / 2 + 10 * math.sin(along * 3 + seed)
        half = 62 * max(0.0, 1 - along**4) + 6 * math.sin(along * 12 + seed)
        return (half - abs(y - middle)) / 80 if abs(along) < 1 else -1.0

    return _sun(sheet, inside, seed)


def shafts() -> Sheet:
    """The sun on its way down through the leaves: slanted bands, soft at both ends (light, drawn added)."""
    sheet = Sheet(240, 232)
    for y in range(sheet.h):
        ends = smooth(0.0, 0.42, y / sheet.h) * (1 - smooth(0.66, 1.0, y / sheet.h))
        for x in range(sheet.w):
            across = (x - 60 - (y * 0.52)) / 150
            band = 0.0
            for at, wide, strong in ((0.13, 0.12, 0.7), (0.44, 0.20, 1.0), (0.80, 0.09, 0.55)):
                band += strong * (1 - smooth(wide * 0.45, wide, abs(across - at)))
            if band * ends > 0.02:
                sheet.put(x, y, SUN_HEART, round(66 * band * ends))
    return sheet


# --- along the lip ------------------------------------------------------------------------------


def rim_leaves(seed: int, w: int, h: int) -> Sheet:
    """Dark leaves standing on the jungle's lip, the void behind them."""
    dice, sheet = random.Random(seed), Sheet(w, h)
    for layer, share in enumerate((1.0, 0.78, 0.52)):
        for i in range(w // 9 - layer):
            x = sheet.w * (0.16 + 0.68 * dice.random())
            long = min(sheet.h * share * dice.uniform(0.6, 0.9), 14 + 1.5 * min(x, sheet.w - x))
            turn = -math.pi / 2 + (x / sheet.w - 0.5) * 1.3 + dice.uniform(-0.25, 0.25)
            at = (x, sheet.h - 1.0)
            held = frond(at, turn, long, dice.uniform(-0.7, 0.7), 11, 17) if dice.random() < 0.45 else fill(leaf(at, turn, long, long * 0.17, dice.random() < 0.35))
            sheet.lay({p for p in held if p[1] < sheet.h}, DARK_LEAF[layer], 1.0)
            tip = (x + math.cos(turn) * long * 0.8, at[1] + math.sin(turn) * long * 0.8)
            sheet.lay(stroke([at, tip], lambda t: 0.8) & held, DARK_LEAF[layer + 1], 1.0)
    return sheet


def rim_vines(seed: int, w: int, h: int) -> Sheet:
    """Vines and roots hanging off the lip into the dark."""
    dice, sheet = random.Random(seed), Sheet(w, h)
    for i in range(w // 8):
        x, long = sheet.w * dice.uniform(0.12, 0.88), sheet.h * dice.uniform(0.35, 0.95)
        sway = dice.uniform(0, math.tau)
        points = [(x + 5 * math.sin(t * 0.7 + sway), t * long / 12) for t in range(13)]
        bark = dice.random() < 0.35
        sheet.lay(stroke(points, lambda t: 2.4 * (1 - t) + 0.6), BARK[1] if bark else DARK_LEAF[1], 1.0)
        if not bark:
            for k in range(2, 13):
                px, py = points[k]
                sheet.lay(fill(leaf((px, py), math.pi / 2 + (1 if k % 2 else -1) * dice.uniform(0.7, 1.2), dice.uniform(7, 13) * (1.1 - k / 16), 3.0)), DARK_LEAF[dice.choice((1, 2, 2, 3))], 1.0)
    return sheet


def rim_grass(seed: int, w: int, h: int) -> Sheet:
    """Dune grass on the beach's far lip."""
    dice, sheet = random.Random(seed), Sheet(w, h)
    greens = tuple(rgb(c) for c in ("#4a5a38", "#66763e", "#8a964c", "#b4b066"))
    for i in range(w):
        x = sheet.w * dice.uniform(0.2, 0.8)
        long, lean = sheet.h * dice.uniform(0.4, 0.92), dice.uniform(-0.55, 0.55) + (x / sheet.w - 0.5)
        sheet.lay(stroke([(x, sheet.h - 1), (x + lean * long * 0.3, sheet.h - long * 0.6), (x + lean * long * 0.8, sheet.h - long)], lambda t: 1.7 * (1 - t) + 0.5), greens[min(3, i * 4 // w)], 1.0)
    return sheet


def looks() -> Looks:
    """Every file drawn here."""
    return {
        HERE / "roots@2x.png": lambda: roots(3, 288, 216, 9),
        HERE / "roots_b@2x.png": lambda: roots(8, 200, 144, 7),
        HERE / "root_run@2x.png": lambda: root_run(2),
        HERE / "root_run_b@2x.png": lambda: root_run(9),
        HERE / "stump@2x.png": stump,
        HERE / "still@2x.png": lambda: still(2, 208, 88),
        HERE / "still_b@2x.png": lambda: still(7, 128, 60),
        HERE / "moss@2x.png": lambda: moss(1, 176, 112),
        HERE / "moss_b@2x.png": lambda: moss(4, 112, 80),
        HERE / "litter@2x.png": lambda: litter(1),
        HERE / "litter_b@2x.png": lambda: litter(2),
        HERE / "shrooms@2x.png": lambda: shrooms(1),
        HERE / "fringe@2x.png": lambda: fringe(1, 256),
        HERE / "fringe_b@2x.png": lambda: fringe(2, 192),
        HERE / "sun_round@2x.png": sun_round,
        ROOT / "content/rooms/shore/shafts/shafts@2x.png": shafts,
        HERE / "sun_star@2x.png": sun_star,
        HERE / "sun_slash@2x.png": sun_slash,
        HERE / "sun_way@2x.png": lambda: sun_way(2),
        HERE / "sun_way_b@2x.png": lambda: sun_way(5),
        RIM / "leaves@2x.png": lambda: rim_leaves(1, 88, 48),
        RIM / "leaves_b@2x.png": lambda: rim_leaves(2, 64, 40),
        RIM / "leaves_c@2x.png": lambda: rim_leaves(3, 112, 56),
        RIM / "vines@2x.png": lambda: rim_vines(1, 72, 64),
        RIM / "vines_b@2x.png": lambda: rim_vines(2, 48, 80),
        RIM / "grass@2x.png": lambda: rim_grass(1, 36, 26),
        RIM / "grass_b@2x.png": lambda: rim_grass(2, 52, 32),
    }


def main(argv: list[str] | None = None) -> int:
    return run("jungle_lying_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
