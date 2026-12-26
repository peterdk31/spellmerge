# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Wax Room (docs/milestones/wizards-castle.md, look A): four hundred years of wax, each age in its own colour, run over
the wall, the floor and the old staff that stuck in the heap. What it buried shows through, so it reads as wax and never as
a pool: no bright edge, no ring."""
from __future__ import annotations

import math
from functools import partial
from typing import Callable

import numpy as np
from scipy import ndimage as nd

from .floors import SQUARE, runner
from .kit import INK, IRON, IVORY, WOOD, Sheet, Window, apart, capsule, chance, hx, lit, moved, noise, oval, ramp, rounded, shades, solid, union, wax
from .walker import stick
from .walls import HIGH, lip as board, near_side, papered, length_end

FOLDER, PROPS = "content/rooms/castle/wax", "content/props"

# The wax by its age: the oldest dark and dull, the newest ivory.
UMBER = ramp("#20131a", "#341f24", "#4d3030", "#6b463d", "#8a6350")
PLUM = ramp("#1c121f", "#2d1c2e", "#432b40", "#5e4055", "#7b5a6b")
OXBLOOD = ramp("#2b0f17", "#4d1a20", "#742a2a", "#98423a", "#bd6750")
HONEY = ramp("#3f2420", "#6b4028", "#996332", "#c39046", "#e6bd70")
OLD_IVORY = IVORY * np.array([0.95, 0.91, 0.86])
STAFF_WOOD = ramp("#24161b", "#432a28", "#6b4535", "#956444", "#c08e5e")

Points = list[tuple[float, float]]


def _run(sheet: Sheet, parts: list[tuple[float, ...]], colours: np.ndarray, rim: float, soft: float = 6, **kw: object) -> np.ndarray:
    """Runs of wax (capsules) melted into one, laid over what is there."""
    shape = union([capsule(sheet.xx, sheet.yy, *part) for part in parts], soft)
    wax(sheet, shape, colours, rim, **kw)  # type: ignore[arg-type]
    return shape


# ---- The heap

HEAP = (600, 540)
HEAP_MIDDLE, HEAP_FOOT = 300.0, 520.0
EYES_AT, EYES_APART = 330.0, 92.0
EYE = (28.0, 23.0)


def _skirt(sheet: Sheet, foot: float, top: float, wide: float, narrow: float, colours: np.ndarray, count: int, seed: int, thick: tuple[float, float], uneven: float, x: float = 0.0) -> None:
    """One age of it: runs side by side from `narrow` at its top to `wide` at its foot."""
    dice = np.random.default_rng(seed)
    parts = []
    for i in range(count):
        out = -1 + 2 * (i + 0.5) / count + dice.uniform(-0.06, 0.06)
        end = foot - out * out * (foot - top) * 0.14 - dice.uniform(0, uneven)
        half = dice.uniform(*thick)
        middle = HEAP_MIDDLE + x
        knee = 0.55 + dice.uniform(-0.05, 0.05)
        kx, ky = middle + out * (narrow + (wide - narrow) * knee * 0.86), top + (end - top) * knee
        parts.append((middle + out * narrow, top + out * out * 14, kx, ky, half * 1.1, half * 1.05))
        parts.append((kx, ky, middle + out * wide, end, half * 1.05, half))
    _run(sheet, parts, colours, 9, 7, shadow=(3, 6))


def heap() -> Sheet:
    """A hill of wax as big as a boss, an old staff stuck in it up to its eyes. Its eyes are open here, whites only: its
    pupils and its lids are pieces of their own."""
    sheet = Sheet(*HEAP)
    xx, yy = sheet.xx, sheet.yy
    x, foot = HEAP_MIDDLE, HEAP_FOOT
    # The staff: a crook of old wood, leaning a little, its curl full of stubs.
    spine: Points = [(x + 14, 400), (x + 8, 250), (x + 22, 150)] + [(x - 22 + 46 * math.cos(a), 96 - 54 * math.sin(a)) for a in np.linspace(-0.5, 4.0, 18)]
    crook = np.min([capsule(xx, yy, *p, *q, 13 - 0.22 * i, 13 - 0.22 * (i + 1)) for i, (p, q) in enumerate(zip(spine, spine[1:]))], axis=0)
    solid(sheet, crook, STAFF_WOOD, 12)
    grain = nd.gaussian_filter1d(noise(sheet.high, sheet.wide, 4, 3), 7, axis=0)
    sheet.times((crook < -3) & (grain > 0.56), 0.8)
    for band in (192, 206):
        sheet.put((crook < -1) & (np.abs(yy - band) < 3), HONEY[2])
    # Its ages, the oldest widest.
    _skirt(sheet, foot, 236, 276, 58, UMBER * 0.86, 21, 1, (13, 20), 14)
    _skirt(sheet, foot - 26, 226, 236, 52, PLUM * 0.92, 19, 2, (9, 15), 66, 6)
    _skirt(sheet, foot - 44, 214, 212, 50, UMBER * 1.08, 19, 3, (9, 15), 62, -4)
    _skirt(sheet, foot - 108, 200, 168, 48, OXBLOOD, 17, 4, (7, 12), 88, 2)
    _skirt(sheet, foot - 104, 192, 156, 48, HONEY * 0.94, 17, 8, (8, 13), 108)
    _skirt(sheet, foot - 214, 170, 106, 42, OLD_IVORY, 14, 5, (7, 12), 78, -2)
    _run(sheet, [(x + 2, 186, x + 8, 150, 26, 14), (x - 26, 196, x - 8, 168, 18, 12), (x + 40, 200, x + 20, 170, 16, 11)], OLD_IVORY, 9)
    # The staff's face: great eyes sunk in it, brows of wax run down over them, a long drip of a nose.
    for side in (-1, 1):
        at = x + side * EYES_APART / 2
        socket = oval(xx, yy, at, EYES_AT, EYE[0] + 5, EYE[1] + 5)
        sheet.put(socket < 0, hx("#1a0f14"))
        white = oval(xx, yy, at, EYES_AT, *EYE)
        sheet.put(white < 0, hx("#b98d4c"))
        sheet.put((white < 0) & (white > -4), hx("#8f6534"))
        sheet.put((white < 0) & (yy < EYES_AT - EYE[1] * 0.62), hx("#7d5630"))
    for side in (-1, 1):
        at = x + side * EYES_APART / 2
        brow = [(at + side * 42, EYES_AT - 18, at, EYES_AT - 33, 10, 14), (at, EYES_AT - 33, x + side * 9, EYES_AT - 18, 14, 9), (at + side * 41, EYES_AT - 16, at + side * 47, EYES_AT + 36 + side * 9, 8, 5)]
        _run(sheet, brow, HONEY, 9, shadow=(2, 6))
    _run(sheet, [(x, EYES_AT - 14, x - 4, EYES_AT + 44, 8, 15), (x - 4, EYES_AT + 40, x - 16, EYES_AT + 112, 12, 4)], OLD_IVORY, 9, shadow=(4, 6))
    # Under its eyes, bags: it has not slept well.
    for side in (-1, 1):
        at = x + side * EYES_APART / 2
        _run(sheet, [(at - 22, EYES_AT + 27, at, EYES_AT + 34, 5, 7), (at, EYES_AT + 34, at + 22, EYES_AT + 27, 7, 5)], HONEY * 0.9, 6, shadow=(1, 4))
    # Stubs nobody lights any more, on its shoulders and along the curl.
    for at, up, high, half in ((-46, 182, 34, 7), (-24, 170, 52, 8), (40, 176, 40, 8), (58, 200, 28, 7), (-70, 214, 26, 7), (-22, 48, 20, 5), (-62, 82, 24, 6), (20, 62, 18, 5)):
        _stub(sheet, x + at, up, high, half, int(at) + 90)
    sheet.outline()
    return sheet


def heap_pupils() -> Sheet:
    sheet = Sheet(int(EYES_APART) + 60, 40)
    for side in (-1, 1):
        x = sheet.wide / 2 - 0.5 + side * EYES_APART / 2
        sheet.put(oval(sheet.xx, sheet.yy, x, 19.5, 7, 12) < 0, INK)
        sheet.put(np.hypot(sheet.xx - x + 2.5, sheet.yy - 14) < 2.4, hx("#dcb878"))
    return sheet


def heap_lids() -> Sheet:
    """Both its lids, down: each hangs from the picture's top, where the room pins it."""
    sheet = Sheet(int(EYES_APART) + 70, 56)
    for side in (-1, 1):
        x = sheet.wide / 2 - 0.5 + side * EYES_APART / 2
        lid = oval(sheet.xx, sheet.yy, x, 27, EYE[0] + 3, EYE[1] + 3)
        fold = np.abs(sheet.xx - x) / EYE[0]
        sheet.put(lid < 0, INK)
        sheet.put(lid < -2, shades(0.95 - sheet.yy / 74 - fold * 0.25, HONEY, (0.1, 0.34, 0.62, 0.86)))
        sheet.put((lid < -2) & (np.abs(sheet.yy - 14 - fold * fold * 7) < 1.2), HONEY[1])
        sheet.put((lid < -2) & (np.abs(sheet.yy - 24 - fold * fold * 8) < 1), HONEY[1])
        sheet.put((lid < 0) & (lid > -4) & (sheet.yy > 34), HONEY[0])
    return sheet


def _stub(sheet: Sheet, x: float, foot: float, high: float, half: float, seed: int, colours: np.ndarray = OLD_IVORY) -> None:
    """A candle burnt down and out, its wick black."""
    near = Window(sheet, x - half - 8, foot - high - 14, x + half + 8, foot + 8)
    dice = np.random.default_rng(seed)
    top = foot - high
    across = np.abs(near.xx - x)
    inside = (across <= half) & (near.yy <= foot) & (near.yy >= top + np.sin((near.xx - x) * 0.9 + seed) * 1.4)
    shine = 1 - ((near.xx - x + half * 0.45) / half * 0.75) ** 2 - (near.xx - x) / half * 0.18
    near.put(inside, shades(shine, colours, (0.1, 0.45, 0.75, 1.02), 0))
    near.put(inside & (across > half - 1), colours[0])
    _run(near, [(x + dice.uniform(-half, half) * 0.8, top + 2, x + dice.uniform(-half, half) * 0.8, top + high * dice.uniform(0.3, 0.8), 2, 3) for _ in range(2)], colours, 3, 2)
    near.put((across <= 1) & (near.yy < top + 1) & (near.yy > top - 6), INK)


# ---- Wall


def drape(seed: int) -> Sheet:
    """What ran down a length of the wall from the ledge high on it, age over age; any two lie side by side."""
    wide = 416
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    dice = np.random.default_rng(seed)
    ledge = 150
    clumps = dice.uniform(70, wide - 70, 3)
    for colours, least, most, count, thick in (
        (UMBER * 0.8, 330, 378, 13, (11, 18)), (PLUM * 0.86, 230, 330, 9, (8, 14)), (UMBER, 220, 350, 11, (8, 13)),
        (OXBLOOD * 0.9, 210, 316, 7, (6, 11)), (HONEY * 0.82, 200, 306, 9, (6, 11)), (OLD_IVORY * 0.88, 190, 268, 8, (5, 9))):
        parts = []
        for _ in range(count):
            x = float(np.clip(dice.choice(clumps) + dice.normal(0, 40), 26, wide - 26))
            half = dice.uniform(*thick)
            near = math.exp(-float(np.abs(clumps - x).min()) / 70)
            parts.append((x, ledge, x + dice.uniform(-2, 2), least + (most - least) * dice.beta(1.4, 1.6) * near, half * 0.6, half))
        shape = union([capsule(xx, yy, *part) for part in parts], 7)
        wax(sheet, shape, colours, 8, shadow=(3, 9))
    # The ledge, its edge drowned.
    shelf = np.maximum(np.abs(yy - ledge + 4 + 3 * np.sin(xx / 416 * 2 * np.pi * 3)) - 13, -1e3)
    light = lit(rounded(shelf, 9), 1.1)
    sheet.put(shelf < 0, shades(light, HONEY * 0.8, (-0.05, 0.28, 0.62, 0.88)))
    sheet.times((shelf > 0) & (yy > ledge) & (yy < ledge + 22), 0.62)
    # Stubs in a row, some fallen over.
    x = 20.0
    while x < wide - 18:
        half = dice.uniform(5, 9)
        _stub(sheet, x, ledge - 6 + dice.uniform(-3, 3), dice.uniform(14, 66), half, int(x), (OLD_IVORY, OLD_IVORY, HONEY, OXBLOOD)[int(dice.integers(4))] * 0.86)
        x += dice.uniform(16, 40)
    for least, by in ((120, 0.84), (72, 0.8)):
        sheet.times(yy < least + (noise(HIGH, wide, 30, 83, wraps=True) - 0.5) * 26, by)
    return sheet


def lip() -> Sheet:
    """The floor's south edge under wax that ran over it."""
    sheet = board(WOOD * 0.72)
    dice = np.random.default_rng(31)
    for colours, deep, count in ((UMBER * 0.8, 40, 17), (HONEY * 0.62, 28, 10), (OLD_IVORY * 0.66, 18, 7)):
        parts = []
        for _ in range(count):
            x, half = dice.uniform(16, 400), dice.uniform(5, 11)
            parts.append((x, -16, x, 22 + dice.uniform(0, deep), half, half * 0.5))
        wax(sheet, union([capsule(sheet.xx, sheet.yy, *part) for part in parts], 5), colours, 6, shadow=(2, 5))
    return sheet


# ---- Floor


def parquet() -> Sheet:
    """Old oak laid in herringbone, dark with smoke; goes on into itself every way."""
    wide = SQUARE * 4
    sheet = Sheet(wide, wide)
    board = wide / 12 / math.sqrt(2)
    along, across = (sheet.xx + sheet.yy + 0.5) / math.sqrt(2), (sheet.xx - sheet.yy) / math.sqrt(2)
    a, b = np.floor(along / board), np.floor(across / board)
    turn = np.mod(a - b, 8)
    first = turn < 4
    at_a, at_b = np.where(first, a - turn, a), np.where(first, b, b - (7 - turn))
    down = np.where(first, along - at_a * board, across - at_b * board)
    side = np.where(first, across - b * board, along - a * board)
    # A board's own number, the same where the sheet comes round again: by its middle on the sheet.
    middle_a, middle_b = np.where(first, at_a + 2, a + 0.5) * board, np.where(first, b + 0.5, at_b + 2) * board
    x, y = np.mod(np.round((middle_a + middle_b) / math.sqrt(2)), wide), np.mod(np.round((middle_a - middle_b) / math.sqrt(2)), wide)
    one = chance(np.round(x / 4) % (wide // 4), np.round(y / 4) % (wide // 4))
    oak = ramp("#1f1317", "#29191c", "#342122", "#402a28")
    grain = np.sin(side * 1.9 + one * 40 + np.sin(down / 9 + one * 12) * 0.9) * 0.22
    sheet.put(np.ones_like(first), oak[np.clip((0.3 + one * 2.1 + first * 0.5 + grain).astype(int), 0, 3)])
    sheet.times((side >= 1.6) & (side < 2.8) & (one > 0.4), 1.16)
    sheet.put((side < 1.6) | (down < 1.6), hx("#120b0f"))
    return sheet


def flow(wide: int, high: int, seed: int, spines: list[tuple[float, ...]], over: float = 0.0) -> Sheet:
    """Old wax run out flat over the floor: dull, in two or three ages that lie one on another like spilt porridge, never
    ring in ring. `spines`: where it ran."""
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    uneven = (noise(high, wide, 44, seed, 3) - 0.5) * 26
    keep = np.minimum.reduce([xx, wide - 1 - xx, yy, high - 1 - yy])
    whole = np.maximum(union([capsule(xx, yy, *spine) for spine in spines], 14) + uneven, 5 - keep)
    ages = ((UMBER * 0.74, 0.0, 0.0), (PLUM * 0.62, 16.0, 46.0), (UMBER * 0.9, 24.0, 58.0), (HONEY * 0.5, 34.0, 84.0))
    for i, (colours, inward, wander) in enumerate(ages):
        own = (noise(high, wide, 74, seed * 7 + i, 2) - 0.42) * wander
        shape = whole + inward + own + over * (i > 0)
        if (shape < 0).sum() < 260:
            continue
        inside = nd.binary_opening(shape < 0, np.ones((7, 7)))
        shape = apart(inside)
        sheet.times(moved(inside, 2, 4) & ~inside, 0.62)
        light = lit(rounded(shape, 6, 4), 1.1)
        sheet.put(inside, shades(light, colours, (0.05, 0.45, 0.93, 0.985)))
        # Its skin sagged as it set.
        sag = np.abs(noise(high, wide, 38, seed * 5 + i, 2) - 0.5) < 0.012
        sheet.put(inside & sag & (shape < -8), colours[1])
    if not over:
        sheet.put((whole >= 0) & (whole < 1.6) & (nd.sobel(whole, axis=0) > 0), hx("#120b0f"))
    return sheet


def wheel() -> Sheet:
    """The chandelier that came down one night and stayed where it lay: flat on the floor, half sunk, its candles stubs."""
    sheet = Sheet(420, 400)
    xx, yy = sheet.xx, sheet.yy
    x, y, reach = 210.0, 200.0, 158.0
    off, turn = np.hypot(xx - x, yy - y), np.arctan2(yy - y, xx - x)
    iron = IRON * 0.92
    for angle in np.arange(6) * math.tau / 6 + 0.25:
        solid(sheet, capsule(xx, yy, x, y, x + math.cos(angle) * reach, y + math.sin(angle) * reach, 6, 6), iron, 5, shadow=(2, 3))
    solid(sheet, np.abs(off - reach) - 11, iron, 9, shadow=(2, 4))
    solid(sheet, np.abs(off - 64) - 6, iron, 5, shadow=(2, 3))
    solid(sheet, off - 24, iron, 14, shadow=(2, 4))
    rivets = np.hypot(off - reach, (np.mod(turn / math.tau * 26 + 0.5, 1) - 0.5) * math.tau * reach / 26)
    sheet.put(rivets < 2.8, iron[4])
    dice = np.random.default_rng(5)
    for i in range(8):
        angle = i * math.tau / 8 + 0.65
        at, up = x + math.cos(angle) * reach, y + math.sin(angle) * reach
        blob: list[tuple[float, ...]] = [(at - 6, up, at + 6, up + 2, 19, 19)] + [(at, up, at + dice.uniform(-40, 40), up + dice.uniform(2, 30), 8, 5) for _ in range(4)]
        _run(sheet, blob, UMBER, 7, shadow=(2, 4))
        _run(sheet, [(a, b, c, d, e - 5, max(f - 4, 1)) for a, b, c, d, e, f in blob], (HONEY, OLD_IVORY, OXBLOOD, OLD_IVORY)[i % 4] * 0.72, 6)
        sheet.put(oval(xx, yy, at, up - 2, 6, 4) < 0, UMBER[0])
        sheet.put(np.hypot(xx - at, yy - up + 2) < 1.6, INK)
    return sheet


def splash(seed: int) -> Sheet:
    """Wax that dripped on what lay there: laid over a thing, it buries a part of it."""
    dice = np.random.default_rng(seed)
    parts = [(70.0, 52.0, 118.0, 58.0, 26.0, 22.0)] + [(94.0, 54.0, 94 + dice.uniform(-76, 76), 54 + dice.uniform(-26, 34), 11.0, 6.0) for _ in range(6)]
    return flow(190, 116, seed, parts, -14)


# ---- What stands

PILE = (160, 190)
PILE_FOOT = 176.0
# Each pile's candles: across from its middle, over its foot, high, half as wide; the first is the one that burns.
PILES = {
    "a": ((-6, 44, 74, 10), (-32, 34, 50, 8), (20, 38, 44, 8), (38, 26, 28, 7)),
    "b": ((2, 40, 48, 11), (-26, 30, 30, 8), (28, 32, 36, 8)),
}


def pile(name: str, burns: bool) -> Sheet:
    """Candles on candles on candles: one still burns."""
    sheet = Sheet(*PILE)
    x, foot = PILE[0] / 2, PILE_FOOT
    seed = ord(name)
    dice = np.random.default_rng(seed)
    for colours, wide, high, uneven, half in ((UMBER, 60, 30, 6, 12), ((PLUM, OXBLOOD)[seed % 2], 52, 44, 20, 8), (HONEY * 0.96, 44, 52, 22, 8)):
        parts = []
        for i in range(9):
            out = -1 + 2 * (i + 0.5) / 9
            parts.append((x + out * wide * 0.5, foot - high - (1 - out * out) * 8, x + out * wide, foot - 8 - out * out * 8 - dice.uniform(0, uneven), half * 1.1, half))
        _run(sheet, parts, colours, 7, shadow=(2, 5))
    for i, (across, up, high, half) in enumerate(PILES[name]):
        if i:
            _stub(sheet, x + across, foot - up, high, half, seed + i, (OLD_IVORY, HONEY, OXBLOOD)[(i + seed) % 3])
    across, up, high, half = PILES[name][0]
    stick(sheet, x + across, foot - up, high, half, seed, burns)
    _run(sheet, [(x + at, foot - 50 + 0.3 * abs(at + 4) + dice.uniform(-5, 3), x + at * 1.2, foot - 34 + 0.25 * abs(at) + dice.uniform(0, 18), 6, 4.5) for at in range(-34, 40, 9)], OLD_IVORY, 6, 3, shadow=(1, 4))
    sheet.outline()
    return sheet


LEDGE = (300, 160)


def ledge(seed: int) -> Sheet:
    """A bank of old wax as high as a player: candle ends stood here once, row behind row, and melted into one."""
    sheet = Sheet(*LEDGE)
    foot = LEDGE[1] - 14.0
    dice = np.random.default_rng(seed)
    middle = LEDGE[0] / 2
    ages = ((UMBER * 0.9, 132, 30, 8, 14), (PLUM * 1.05, 120, 48, 26, 10), (UMBER * 1.12, 112, 60, 34, 9), (OXBLOOD, 98, 70, 44, 8), (HONEY * 0.92, 92, 80, 52, 8), (OLD_IVORY * 0.96, 78, 90, 60, 7))
    for k, (colours, wide, high, uneven, half) in enumerate(ages):
        if k == len(ages) - 1:
            for i in range(8):
                at = -80 + i * 23 + dice.uniform(-6, 6)
                _stub(sheet, middle + at, foot - 30 - 16 * math.cos(at / 60), dice.uniform(44, 74), dice.uniform(6, 10), seed * 9 + i, (OLD_IVORY, HONEY, OLD_IVORY, OXBLOOD)[i % 4])
        parts = []
        count = int(wide / 7)
        humps = dice.uniform(-wide, wide, 3)
        for i in range(count):
            out = -1 + 2 * (i + 0.5) / count + dice.uniform(-0.04, 0.04)
            hump = math.exp(-float(np.abs(humps - out * wide).min()) / 26)
            top = foot - high * (0.66 + 0.34 * hump) + out * out * 12
            end = foot - 6 - dice.uniform(0, uneven) - out * out * 7
            thick = half * dice.uniform(0.6, 1.15)
            parts.append((middle + out * wide * 0.94, top, middle + out * wide, max(end, top + 3), thick, thick * 0.95))
        _run(sheet, parts, colours, 7, 3, shadow=(2, 6))
    sheet.outline()
    return sheet


PILLAR = (170, 270)


def pillar() -> Sheet:
    """Wax that dripped on one spot since before anybody was here, and met itself on its way up."""
    sheet = Sheet(*PILLAR)
    x, foot = PILLAR[0] / 2, PILLAR[1] - 14.0
    dice = np.random.default_rng(12)

    def waist(y: float) -> float:
        """Half as wide as it is at the height `y`: thin in its middle, knobbed where it stood still for an age."""
        up = (foot - y) / (foot - 40)
        return 26 + 34 * max(0.0, 1 - up * 2.1) ** 1.5 + 6 * math.sin(up * 11) + 9 * max(0.0, up - 0.72)

    for k, (colours, least, most, count, half) in enumerate(((UMBER * 0.95, 0, 12, 11, 10), (PLUM * 1.05, 20, 90, 10, 8), (UMBER * 1.15, 60, 130, 10, 7), (OXBLOOD, 84, 160, 9, 7), (HONEY * 0.95, 96, 186, 9, 7), (OLD_IVORY, 136, 206, 8, 6))):
        if k == 5:
            for at, high in ((-17, 26), (3, 40), (20, 22)):
                _stub(sheet, x + at, 52, high, 8, int(at) + 30)
        parts = []
        for i in range(count):
            out = -1 + 2 * (i + 0.5) / count + dice.uniform(-0.05, 0.05)
            end = foot - 6 - out * out * 7 - dice.uniform(least, most)
            thick = half * dice.uniform(0.7, 1.15)
            rows = np.linspace(44 + out * out * 8 + dice.uniform(0, 8), end, 6)
            parts += [(x + out * waist(a), a, x + out * waist(b), b, thick, thick) for a, b in zip(rows, rows[1:])]
        _run(sheet, parts, colours, 7, 3, shadow=(2, 6))
    sheet.outline()
    return sheet


def pieces() -> dict[str, tuple[Callable[[], Sheet], str]]:
    """Its files, as `bake.pieces` lists them."""
    out: dict[str, tuple[Callable[[], Sheet], str]] = {
        f"{FOLDER}/parquet@2x.png": (parquet, "a dark oak floor in herringbone that goes on into itself"),
        f"{FOLDER}/lip_wax_west@2x.png": (partial(near_side, lip, 640), "a wooden floor's south edge, up to its doorway, with old wax run over it"),
        f"{FOLDER}/lip_wax_east@2x.png": (partial(near_side, lip, 1344), "a wooden floor's south edge, on from its doorway, with old wax run over it"),
        f"{FOLDER}/papered_end@2x.png": (partial(length_end, papered, 32), "the narrow end of a wall in peeling red damask over a tall wooden skirting"),
        f"{FOLDER}/parquet_end@2x.png": (partial(length_end, parquet, 32), "the narrow end of a dark oak floor in herringbone"),
        f"{FOLDER}/runner_tail@2x.png": (partial(length_end, runner, 32), "the narrow end of a length of deep red carpet with gold bands"),
        f"{FOLDER}/heap@2x.png": (heap, "a hill of old candle wax in many colours with an old crooked staff stuck in it, two great tired eyes in the wax"),
        f"{FOLDER}/heap_pupils@2x.png": (heap_pupils, "two tall pupils with a glint"),
        f"{FOLDER}/heap_lids@2x.png": (heap_lids, "two heavy eyelids of wax, shut"),
        f"{FOLDER}/wheel@2x.png": (wheel, "a fallen iron chandelier flat on a floor, its candles burnt down into wax"),
        f"{FOLDER}/flow_heap@2x.png": (partial(flow, 1000, 296, 3, [(500, 60, 500, 120, 150, 120), (420, 130, 170, 190, 78, 34), (560, 130, 850, 170, 84, 40), (470, 160, 430, 260, 66, 26), (640, 150, 690, 250, 56, 24)]), "old brown candle wax run out flat over a floor"),
        f"{FOLDER}/flow_a@2x.png": (partial(flow, 480, 170, 11, [(160, 40, 360, 60, 58, 46), (220, 70, 130, 130, 46, 22), (340, 70, 430, 140, 40, 18)]), "old brown candle wax run out from a wall"),
        f"{FOLDER}/flow_b@2x.png": (partial(flow, 380, 220, 24, [(190, 110, 230, 140, 82, 70), (150, 120, 70, 190, 36, 16), (240, 130, 320, 80, 34, 16)]), "an old brown spill of candle wax"),
        f"{FOLDER}/splash_a@2x.png": (partial(splash, 5), "a splash of old candle wax"),
        f"{FOLDER}/splash_b@2x.png": (partial(splash, 9), "a splash of old candle wax, lying the other way"),
    }
    for seed in (2, 6, 14):
        out[f"{FOLDER}/drape_{seed}@2x.png"] = (partial(drape, seed), "candle wax of many colours run down a wall from a ledge full of stubs")
    for name in PILES:
        for state, burns in (("lit", True), ("unlit", False)):
            out[f"{PROPS}/castle_wax_pile_{name}/{state}@2x.png"] = (partial(pile, name, burns), "a pile of melted candles, one of them " + ("aglow at its top" if burns else "out like the rest"))
    for k, seed in enumerate((4, 15)):
        out[f"{PROPS}/castle_wax_ledge/ledge_{k + 1}@2x.png"] = (partial(ledge, seed), "a bank of melted candles grown into one")
    out[f"{PROPS}/castle_wax_pillar/pillar@2x.png"] = (pillar, "a pillar of candle wax grown from the floor")
    return out
