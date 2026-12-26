# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Post Room (docs/milestones/wizards-castle.md): a wall of parcels, a landslide of letters nobody opened, new staffs in
their open boxes, and in the middle a box of straw with four empty places in it, shaped like the staffs the players are."""
from __future__ import annotations

import math
from functools import partial
from typing import Callable

import numpy as np
from scipy import ndimage as nd

from .floors import SQUARE
from .kit import BRASS, INK, PAPER, RED, WOOD, Sheet, Window, block, capsule, chance, hx, lit, moved, noise, oval, ramp, rounded, shades, solid, union
from .walls import HIGH, lip as board, near_side, length_end

FOLDER, PROPS = "content/rooms/castle/post", "content/props"

CARD = ramp("#38221b", "#553524", "#775033", "#9a6d45", "#c09460")
TISSUE = ramp("#54474b", "#7b6b6a", "#a69488", "#cfbea8", "#f0e3cb")
STRAW = ramp("#3f2a18", "#6b4a22", "#96702f", "#c39a48", "#ecd080")
STRING = PAPER * 0.86
JADE = ramp("#152f33", "#1f5054", "#328079", "#66b6a0", "#c8ecd0")
# Under a lid that is not impressed.
WHITE = hx("#f6edda")


# ---- Boxes and paper


def _string(sheet: Sheet, inside: np.ndarray, x: float, y: float) -> None:
    """String round a parcel, crossed and tied at (x, y)."""
    for off in (sheet.xx - x, sheet.yy - y):
        sheet.put(inside & (np.abs(off) < 2.4), STRING[2])
        sheet.put(inside & (np.abs(off - 2) < 1), STRING[0])
    for side in (-1, 1):
        solid(sheet, oval(sheet.xx, sheet.yy, x + side * 8, y - 3, 8, 5), STRING, 4, lined=False)
        solid(sheet, capsule(sheet.xx, sheet.yy, x, y, x + side * 10, y + 11, 1.6, 1.2), STRING, 2, lined=False)


def _label(sheet: Sheet, x: float, y: float, wide: float = 54, turn: float = 0.0) -> None:
    shape, along, down = block(sheet, x, y, wide, 32, turn, 1)
    sheet.times(moved(shape < 0, 1, 2) & (shape >= 0), 0.6)
    sheet.put(shape < 0, PAPER[3] * 0.94)
    for i in range(3):
        sheet.put((np.abs(down + 7 - i * 7) < 1) & (np.abs(along + 5) < wide / 2 - 11 - i * 4), PAPER[0] * 0.55)
    sheet.put(block(sheet, x + math.cos(turn) * (wide / 2 - 9), y - 8, 11, 12, turn, 0)[0] < 0, RED[3])


def _parcel(sheet: Sheet, x: float, y: float, wide: float, high: float, seed: int, colours: np.ndarray, shadow: tuple[int, int] | None = None, labelled: bool = True, tied: int = 2) -> None:
    """The front of a parcel round (x, y), in brown paper."""
    near = Window(sheet, x - wide / 2 - 8, y - high / 2 - 8, x + wide / 2 + 16, y + high / 2 + 16)
    shape = block(near, x, y, wide, high, 0, 2)[0]
    solid(near, shape, colours, 5, shadow=shadow)
    grain = nd.gaussian_filter1d(noise(near.high, near.wide, 3, seed + 5), 6, axis=1)
    near.times((shape < -4) & (grain > 0.57), 0.92)
    at = x + wide * (0.2 if seed % 2 else -0.22)
    if tied == 2:
        _string(near, shape < -1, at, y - high * 0.06)
    elif tied == 1:
        for off in (-0.3, 0.3):
            near.put((shape < -1) & (np.abs(near.xx - x - off * wide) < 2), STRING[1])
    if labelled and wide > 100 and high > 40:
        _label(near, x + (wide * -0.2 if seed % 2 else wide * 0.22), y + high * 0.1)


def _creased(sheet: Sheet, size: float, seed: int) -> np.ndarray:
    """How light crumpled paper is: flat facets, each turned its own way, a sharp fold between two."""
    dice = np.random.default_rng(seed)
    count = max(6, int(sheet.wide * sheet.high / size**2))
    at, up, own = dice.uniform(0, sheet.wide, count), dice.uniform(0, sheet.high, count), dice.uniform(0.06, 0.98, count)
    left, top = sheet.xx[0, 0], sheet.yy[0, 0]
    off = np.stack([np.abs(sheet.xx - left - a) * 0.8 + np.abs(sheet.yy - top - b + (sheet.xx - left - a) * 0.4) for a, b in zip(at, up)])
    order = np.argsort(off, axis=0)[:2]
    first, second = np.take_along_axis(off, order, axis=0)
    light = own[order[0]]
    return np.where((second - first < 1.6) & (light > 0.4), 1.0, light)


def _tissue(sheet: Sheet, x: float, y: float, wide: float, high: float, seed: int) -> None:
    """Tissue paper crumpled in a box's mouth."""
    count = max(3, int(wide / 16))
    puffs = [oval(sheet.xx, sheet.yy, x - wide / 2 + (i + 0.5) * wide / count, y + high * 0.22 * math.sin(i * 2.1 + seed), wide / count * 0.95, high * 0.7) for i in range(count)]
    shape = np.maximum(union(puffs, 5), np.abs(sheet.xx - x) - wide / 2)
    inside = shape < 0
    light = _creased(sheet, 17, seed) * 0.6 + lit(rounded(shape, 12), 1.0) * 0.4
    sheet.put(inside, shades(light, TISSUE * 0.94, (0.16, 0.38, 0.62, 0.9)))
    sheet.put(nd.binary_dilation(inside) & ~inside & (np.abs(sheet.xx - x) < wide / 2 + 2), INK)


def _envelope(sheet: Sheet, x: float, y: float, turn: float, seed: int, tone: float, size: float = 1.0) -> None:
    """One of the letters, sealed."""
    near = Window(sheet, x - 62 * size, y - 56 * size, x + 62 * size, y + 56 * size)
    if min(near.wide, near.high) < 6:
        return
    shape, along, down = block(near, x, y, 84 * size, 54 * size, turn, 2)
    face = seed % 4 == 0
    solid(near, shape, PAPER * tone, 2, shadow=(2, 4), extra=-0.12)
    if face:
        for i in range(3):
            near.put((shape < -2) & (np.abs(down + 2 - i * 7) < 1) & (np.abs(along + 8) < 20 - i * 4), PAPER[0] * 0.6)
        near.put((np.abs(along - 31 * size) < 6) & (np.abs(down + 16 * size) < 7) & (shape < -2), RED[2 + seed % 2])
        return
    near.put((np.abs(down + 27 * size - (42 * size - np.abs(along)) * 0.72) < 1.1) & (shape < -1) & (down < 6), PAPER[0] * tone)
    solid(near, np.hypot(along, down - 2) - 6.5 * size, RED * (0.9 + 0.08 * (seed % 3)), 4, lined=False)


# ---- New staffs


def _head(sheet: Sheet, x: float, y: float, kind: str) -> tuple[np.ndarray, np.ndarray]:
    dx, dy = sheet.xx - x, sheet.yy - y
    if kind == "star":
        return np.hypot(dx, dy) - (35 + 13 * np.cos(np.arctan2(dy, dx) * 5 + np.pi / 2)), BRASS * 1.02
    if kind == "moon":
        return np.maximum(np.hypot(dx, dy) - 44, 30 - np.hypot(dx - 3, dy + 29)), JADE
    return np.hypot(dx, dy) - 37, RED * 1.08


# How far under the head's middle its eyes are, how far and how big.
LOOKERS = {"star": 2.0, "moon": 16.0, "orb": 4.0}
LOOK_APART, LOOK = 27.0, (10.0, 9.0)


def _new_staff(sheet: Sheet, x: float, foot: float, high: float, kind: str, pupils: bool) -> None:
    """A staff nobody has dropped yet, polished, its eyes half shut. Its pupils are a piece of their own on the wall."""
    solid(sheet, capsule(sheet.xx, sheet.yy, x, foot, x, foot - high + 26, 8, 8), BRASS * 0.95, 8)
    for up in (52, 60):
        solid(sheet, block(sheet, x, foot - high + up, 26, 5)[0], BRASS, 3)
    y = foot - high
    shape, colours = _head(sheet, x, y, kind)
    solid(sheet, shape, colours, 15, (-0.05, 0.3, 0.66, 0.92))
    # The shine of a thing just unwrapped.
    sheet.put((shape < -6) & (np.hypot(sheet.xx - x + 17, sheet.yy - y + (17 if kind != "moon" else -6)) < 4.5), hx("#fff6de"))
    for side in (-1, 1):
        eye = oval(sheet.xx, sheet.yy, x + side * LOOK_APART / 2, y + LOOKERS[kind], *LOOK)
        sheet.put(eye < 2, INK)
        sheet.put(eye < 0, WHITE)
        sheet.put((eye < 0) & (sheet.yy < y + LOOKERS[kind] - 1), colours[2])
        sheet.put((eye < 0) & (np.abs(sheet.yy - y - LOOKERS[kind] + 1) < 1), colours[0])
        if pupils:
            sheet.put((eye < -1) & (sheet.yy > y + LOOKERS[kind]) & (np.abs(sheet.xx - x - side * LOOK_APART / 2 - 4) < 3), INK)


WALL_BOX = (200, 330)
WALL_STAFFS = {"star": 218.0, "moon": 208.0, "orb": 196.0}


def wall_box(kind: str) -> Sheet:
    """A long box stood on its end in the wall of parcels, its lid off beside it: a new staff looks out."""
    sheet = Sheet(*WALL_BOX)
    x, foot = 92.0, WALL_BOX[1] - 4.0
    shape = block(sheet, x, foot - 156, 146, 308, 0, 2)[0]
    solid(sheet, shape, CARD * 1.08, 6)
    inside = shape < -13
    sheet.put(inside, hx("#170d12"))
    sheet.put(inside & (sheet.xx < x - 48), hx("#251619"))
    sheet.put(inside & (sheet.yy < foot - 284), hx("#0d070b"))
    _new_staff(sheet, x, foot - 22, WALL_STAFFS[kind], kind, False)
    _tissue(sheet, x, foot - 30, 118, 50, len(kind) + ord(kind[0]))
    lid = block(sheet, x + 88, foot - 142, 26, 284, 0.045, 2)[0]
    solid(sheet, lid, CARD * 0.9, 5, shadow=(-3, 5))
    _label(sheet, x - 22, foot - 298, 58, -0.05)
    return sheet


def look_pupils() -> Sheet:
    """Their pupils, under the lids."""
    sheet = Sheet(int(LOOK_APART) + 23, 12)
    for side in (-1, 1):
        x = sheet.wide / 2 - 0.5 + side * LOOK_APART / 2
        sheet.put((np.abs(sheet.xx - x) < 3) & (np.abs(sheet.yy - 5.5) < 3), INK)
    return sheet


def look_lids(kind: str) -> Sheet:
    """What they blink with: the lower half, the upper one is down already."""
    sheet = Sheet(int(LOOK_APART) + 27, 24)
    colours = _head(sheet, 0, 0, kind)[1]
    for side in (-1, 1):
        x = sheet.wide / 2 - 0.5 + side * LOOK_APART / 2
        lid = oval(sheet.xx, sheet.yy, x, 11.5, LOOK[0] + 0.5, LOOK[1] + 0.5)
        sheet.put(lid < 0, colours[2])
        sheet.put((lid < 0) & (np.abs(sheet.yy - 17) < 1), colours[0])
    return sheet


# ---- Wall


ROWS = (78, 62, 50, 72, 66, 56)


def parcels(seed: int) -> Sheet:
    """A length of the wall: parcels up to where nobody can see. A joint at each end of every row, so any two lie side by
    side."""
    wide = SQUARE * 4
    sheet = Sheet(wide, HIGH)
    sheet.put(np.ones_like(sheet.xx, bool), hx("#120a0d"))
    dice = np.random.default_rng(seed)
    foot = HIGH - 2.0
    for row, high in enumerate(ROWS):
        cuts = [0.0]
        while wide - cuts[-1] > 250:
            cuts.append(cuts[-1] + float(dice.uniform(96, 220)))
        cuts.append(float(wide))
        for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
            short = float(dice.uniform(0, 9))
            colours = CARD * (0.62 + 0.1 * int(dice.integers(3)))
            if dice.random() < 0.14:
                colours = RED * 0.62
            _parcel(sheet, (a + b) / 2, foot - (high - short) / 2, b - a - 4, high - short - 2, seed * 10 + row * 3 + i, colours, labelled=dice.random() < 0.5, tied=(2, 1, 1, 0)[int(dice.integers(4))])
        foot -= high
    for least, by in ((180, 0.88), (112, 0.84), (54, 0.8)):
        sheet.times(sheet.yy < least + (noise(HIGH, wide, 30, 83, wraps=True) - 0.5) * 26, by)
    sheet.times(sheet.yy >= HIGH - 5, 0.45)
    return sheet


SLIDE = (760, 560)
# Where the slide's top is and how its two sides fall, on its sheet.
SLOT = (380.0, 60.0)


def slide() -> Sheet:
    """The landslide: from the brass flap high on the wall down over the floor, letters nobody opened."""
    sheet = Sheet(*SLIDE)
    x, top = SLOT
    dice = np.random.default_rng(8)
    # The dark under them, so no gap shows the wall.
    down = (sheet.yy - top - 10) / (SLIDE[1] - top - 50)
    half = 34 + 300 * np.clip(down, 0, 1) ** 1.25 + (noise(SLIDE[1], SLIDE[0], 50, 4, 2) - 0.5) * 40
    heap = (np.abs(sheet.xx - x) < half) & (down > 0) & (down < 1 - (np.abs(sheet.xx - x) / 420) ** 2 * 0.5)
    sheet.put(heap, PAPER[0] * 0.42)
    letters = []
    for _ in range(330):
        t = float(dice.uniform(0.02, 1) ** 0.72)
        reach = 18 + 300 * t**1.25
        out = float(np.clip(dice.normal(0, 0.52), -1, 1))
        letters.append((top + 16 + t * (SLIDE[1] - top - 72) * (1 - 0.16 * out * out), x + out * reach, float(dice.uniform(-0.9, 0.9)) + out * 0.5, int(dice.integers(1000)), float(dice.uniform(0.62, 0.86)) - 0.08 * abs(out)))
    for y, at, turn, seed, tone in sorted(letters):
        _envelope(sheet, at, y, turn, seed, tone)
    # Its lee: the side away from the light.
    sheet.times((sheet.xx - x > half * 0.5) & sheet.drawn() & (noise(SLIDE[1], SLIDE[0], 36, 9, 2) > 0.44), 0.86)
    flap(sheet, x, top)
    return sheet


def flap(sheet: Sheet, x: float, y: float) -> None:
    """The slot in the wall, as wide as a door; its brass flap stuck open."""
    solid(sheet, block(sheet, x, y - 14, 156, 66, 0, 6)[0], BRASS * 0.82, 7)
    sheet.put(block(sheet, x, y - 8, 126, 36, 0, 3)[0] < 0, hx("#0c0609"))
    solid(sheet, block(sheet, x, y - 34, 132, 18, 0, 3)[0], BRASS * 0.98, 6)
    for turn, up in ((-0.3, 6), (0.24, 2)):
        _envelope(sheet, x + turn * 90, y + up, turn, 7, 0.8)


def loose() -> Sheet:
    """The one that comes down."""
    sheet = Sheet(104, 72)
    _envelope(sheet, 52, 34, 0.12, 5, 0.94)
    return sheet


# ---- Floor


def planks() -> Sheet:
    """Broad boards, worn grey-brown by boxes dragged over them; goes on into itself every way."""
    wide, deep = SQUARE * 4, SQUARE // 2
    sheet = Sheet(wide, wide)
    row = np.floor(sheet.yy / deep)
    shifted = np.mod(sheet.xx + np.mod(row * 157, wide), wide)
    half = np.floor(shifted / (wide / 2))
    one = chance(row, half)
    oak = ramp("#24171a", "#302022", "#3c292a", "#4a3431")
    grain = nd.gaussian_filter1d(noise(wide, wide, 4, 2, 2, wraps=True), 14, axis=1, mode="wrap")
    sheet.put(np.ones_like(row, bool), oak[np.clip((one * 1.8 + grain * 3.4 - 0.9).astype(int), 0, 3)])
    down, along = np.mod(sheet.yy, deep), np.mod(shifted, wide / 2)
    sheet.times((down >= 2.6) & (down < 4), 1.18)
    sheet.put((down < 2.6) | (along < 2.6), hx("#130c0f"))
    for at in (12, wide / 2 - 12):
        for up in (15, deep - 13):
            sheet.put(np.hypot(along - at, down - up) < 2.2, hx("#130c0f"))
    # A knot here and there.
    knot = np.hypot((along - 40 - one * 120) / 2.2, down - 28)
    sheet.put((one > 0.62) & (np.abs(knot - 5) < 1), oak[0])
    sheet.put((one > 0.62) & (knot < 2.4), oak[0])
    return sheet


STRAW_BOX = (660, 300)
# The four places: the heads the players' staffs have (content/wizard/staffs).
PLACES = ("curl", "star", "moon", "crystal")


def _place(sheet: Sheet, x: float, y: float, kind: str) -> np.ndarray:
    """The shape a staff of this head left, its foot down: below 0 in it. (x, y): its head's middle."""
    dx, dy = sheet.xx - x, sheet.yy - y
    shaft = capsule(sheet.xx, sheet.yy, x, y + 26, x, y + 136, 8.5, 7)
    if kind == "curl":
        ring = np.abs(np.hypot(dx, dy) - 25) - 8.5
        gem = np.hypot(dx, dy) - 7
        shaft = np.minimum(capsule(sheet.xx, sheet.yy, x + 24, y + 6, x + 12, y + 60, 8.5, 8), capsule(sheet.xx, sheet.yy, x + 12, y + 60, x + 4, y + 136, 8, 7))
        return np.min([ring, gem, shaft], axis=0)
    if kind == "star":
        u, v = np.abs(dx), np.abs(dy)
        point = (u**0.62 + v**0.62) ** (1 / 0.62) - 44
        return np.minimum(np.maximum(point, np.hypot(dx, dy) - 42), np.minimum(shaft, np.hypot(dx, dy) - 14))
    if kind == "moon":
        return np.minimum(np.maximum(np.hypot(dx, dy) - 38, 27 - np.hypot(dx, dy + 24)), shaft)
    gem = np.maximum(np.abs(dx) / 24 + np.abs(dy + 4) / 42 - 1, np.abs(dx) / 19 - 1) * 22
    return np.min([gem, shaft, np.maximum(np.abs(dx) - 15, np.abs(dy - 34) - 5)], axis=0)


def straw_box() -> Sheet:
    """The box the four of them came in: a flat crate of straw, and in the straw four empty places. It lies flat: one walks
    over it."""
    sheet = Sheet(*STRAW_BOX)
    x, y = STRAW_BOX[0] / 2, STRAW_BOX[1] / 2 - 4
    wide, high = 612, 264
    whole = block(sheet, x, y, wide, high, 0, 3)[0]
    solid(sheet, whole, WOOD * 1.02, 6)
    for at in (-1, 1):
        for up in (-1, 1):
            solid(sheet, block(sheet, x + at * (wide / 2 - 14), y + up * (high / 2 - 14), 26, 26, 0, 3)[0], BRASS * 0.82, 5)
            sheet.put(np.hypot(sheet.xx - x - at * (wide / 2 - 14), sheet.yy - y - up * (high / 2 - 14)) < 3, INK)
    inner = block(sheet, x, y, wide - 34, high - 34, 0, 2)[0]
    inside = inner < 0
    sheet.put(inside, STRAW[1])
    dice = np.random.default_rng(3)
    spots = [(x - 219 + i * 146, y - 52) for i in range(4)]
    holes = [_place(sheet, at, up, kind) for (at, up), kind in zip(spots, PLACES)]
    every = np.minimum.reduce(holes)
    # Straw, thicker and paler where it was pressed up round each of them.
    for i in range(2300):
        at, up = float(dice.uniform(x - wide / 2 + 22, x + wide / 2 - 22)), float(dice.uniform(y - high / 2 + 22, y + high / 2 - 22))
        turn, long = float(dice.uniform(0, math.pi)), float(dice.uniform(7, 15))
        off = float(every[int(np.clip(up, 0, sheet.high - 1)), int(np.clip(at, 0, sheet.wide - 1))])
        near = Window(sheet, at - 18, up - 18, at + 18, up + 18)
        blade = capsule(near.xx, near.yy, at - math.cos(turn) * long, up - math.sin(turn) * long, at + math.cos(turn) * long, up + math.sin(turn) * long, 1.2, 1.2)
        shade = int(np.clip(3.6 - off / 16 + dice.uniform(-0.9, 0.9), 0, 3)) if off < 44 else int(dice.integers(0, 3))
        near.put((blade < 0) & (block(near, x, y, wide - 34, high - 34, 0, 2)[0] < 0), STRAW[shade] * (1.0 if off < 44 else 0.86))
    sheet.times(inside & (inner > -9) & ((sheet.yy < y) | (sheet.xx < x)), 0.6)
    sheet.put((inner >= 0) & (inner < 2), INK)
    # The places themselves, deep and clean.
    sheet.put(inside & (every < 7) & (every >= 0), STRAW[3])
    sheet.put(inside & (every < 7) & (every >= 4) & (noise(sheet.high, sheet.wide, 5, 6) > 0.5), STRAW[4])
    sheet.put(inside & (every < 1.6), INK)
    sheet.put(every < 0, hx("#0d070a"))
    sheet.put((every < 0) & moved(every < 0, 5, 7), hx("#2a1a18"))
    sheet.outline()
    return sheet


GLOW = (140, 220)
GLOW_HEAD = (70.0, 58.0)


def place_glow(kind: str) -> Sheet:
    """The straw round one of the places, in white: the game tints it as its player steps onto it."""
    sheet = Sheet(*GLOW)
    hole = _place(sheet, *GLOW_HEAD, kind)
    dice = np.random.default_rng(PLACES.index(kind))
    sheet.put((hole >= 1.6) & (hole < 6), hx("#ffffff"))
    for _ in range(420):
        at, up = float(dice.uniform(16, GLOW[0] - 16)), float(dice.uniform(14, GLOW[1] - 14))
        off = float(hole[int(up), int(at)])
        if not 3 < off < 15:
            continue
        turn, long = float(dice.uniform(0, math.pi)), float(dice.uniform(5, 10))
        blade = capsule(sheet.xx, sheet.yy, at - math.cos(turn) * long, up - math.sin(turn) * long, at + math.cos(turn) * long, up + math.sin(turn) * long, 1.1, 1.1)
        sheet.put((blade < 0) & (hole >= 1.6), hx(("#ffffff", "#d6d6d6", "#a8a8a8")[min(int(off / 5), 2)]))
    return sheet


def straw(seed: int) -> Sheet:
    """Straw that fell out of the box."""
    sheet = Sheet(190, 100)
    dice = np.random.default_rng(seed)
    for _ in range(46):
        x, y = float(np.clip(dice.normal(95, 34), 18, 172)), float(np.clip(dice.normal(50, 16), 18, 82))
        turn, long = float(dice.uniform(0, math.pi)), float(dice.uniform(6, 14))
        blade = capsule(sheet.xx, sheet.yy, x - math.cos(turn) * long, y - math.sin(turn) * long, x + math.cos(turn) * long, y + math.sin(turn) * long, 1.1, 1.1)
        sheet.put(blade < 0, STRAW[int(dice.integers(1, 4))] * 0.86)
    return sheet


def string() -> Sheet:
    """A length of string, cut and dropped."""
    sheet = Sheet(230, 90)
    points = [(14 + i * 9.0, 46 + 22 * math.sin(i * 0.52) + i * 0.4) for i in range(23)]
    line = np.min([capsule(sheet.xx, sheet.yy, *p, *q, 2, 2) for p, q in zip(points, points[1:])], axis=0)
    solid(sheet, line, STRING * 0.8, 2, shadow=(1, 2), lined=False)
    sheet.put((line < 0) & (np.mod(sheet.xx + sheet.yy, 6) < 1.6), STRING[1] * 0.7)
    return sheet


def fallen(seed: int, count: int) -> Sheet:
    """Letters that slid farther than the rest, one on another."""
    sheet = Sheet(230, 150)
    dice = np.random.default_rng(seed)
    for i in range(count):
        _envelope(sheet, 115 + float(dice.normal(0, 34)), 75 + float(dice.normal(0, 17)), float(dice.uniform(-0.9, 0.9)), int(dice.integers(1000)), 0.74)
    return sheet


# ---- What stands


BOX_TOP = 30


def parcel(wide: int, high: int, seed: int, looks_out: str = "", over: int = 0) -> Sheet:
    """A parcel as high as a player or more, seen from before and a little from above. `looks_out`: it is open, and a new
    staff of that head stands in it. `over`: rows left empty over it, for one as big as its taller fellow."""
    room = 118 if looks_out else 8 + over
    sheet = Sheet(wide + 24, high + BOX_TOP + room + 14)
    x, foot = sheet.wide / 2, sheet.high - 14.0
    top = foot - high
    lid = block(sheet, x, top - BOX_TOP / 2 + 3, wide, BOX_TOP + 6, 0, 2)[0]
    solid(sheet, lid, CARD * 1.24, 4)
    if looks_out:
        mouth = block(sheet, x, top - BOX_TOP / 2 + 2, wide - 16, BOX_TOP - 8, 0, 2)[0]
        sheet.put(mouth < 0, hx("#170d12"))
        _new_staff(sheet, x + 4, top - 6, 104, looks_out, True)
        _tissue(sheet, x, top - 4, wide - 12, 32, seed)
    else:
        at = x + wide * (0.2 if seed % 2 else -0.22)
        sheet.put((lid < -1) & (np.abs(sheet.xx - at) < 2.4), STRING[3])
        for i in range(2):
            sheet.put((lid < -2) & (np.abs(sheet.yy - top + 9 + i * 11) < 0.9) & (np.abs(sheet.xx - x) < wide / 2 - 9), CARD[2])
    front = Sheet(sheet.wide, sheet.high)
    _parcel(front, x, foot - high / 2, wide, high, seed, CARD)
    # Darker down its front, away from the candle's height, and knocked about at a corner.
    front.times((front.yy > foot - high * 0.34) & (noise(sheet.high, sheet.wide, 26, seed, 2) > 0.36), 0.88)
    if looks_out:
        front.clear(front.yy < top - 1)
    sheet.paste(front, 0, 0)
    sheet.outline()
    return sheet


def bundles() -> Sheet:
    """Letters tied in bundles and stacked, as high as two players, leaning."""
    sheet = Sheet(150, 236)
    dice = np.random.default_rng(6)
    x, y = 72.0, sheet.high - 14.0
    for i in range(6):
        wide, high = float(dice.uniform(96, 118)), float(dice.uniform(28, 38))
        x += float(dice.uniform(-6, 7))
        shape = block(sheet, x, y - high / 2, wide, high, float(dice.uniform(-0.05, 0.05)), 3)[0]
        solid(sheet, shape, PAPER * (0.92 - 0.06 * (i % 3)), 4, (-0.05, 0.3, 0.72, 0.97))
        sheet.put((shape < -2) & (np.mod(sheet.yy + 0.3 * np.sin(sheet.xx / 9), 4) < 1), PAPER[1])
        sheet.put((shape < -2) & (np.mod(sheet.yy, 12) < 1) & (np.mod(sheet.xx + i * 31, 47) < 21), PAPER[0])
        tie = x + (-1) ** i * 14
        sheet.put((shape < 0) & (np.abs(sheet.xx - tie) < 3), RED[2])
        sheet.put((shape < 0) & (np.abs(sheet.xx - tie + 1) < 1), RED[3])
        y -= high - 1
    _envelope(sheet, x + 4, y - 8, -0.12, 5, 0.96, 0.86)
    sheet.outline()
    return sheet


def pieces() -> dict[str, tuple[Callable[[], Sheet], str]]:
    """Its files, as `bake.pieces` lists them."""
    out: dict[str, tuple[Callable[[], Sheet], str]] = {
        f"{FOLDER}/planks@2x.png": (planks, "a dark floor of broad worn boards that goes on into itself"),
        f"{FOLDER}/lip_post_west@2x.png": (partial(near_side, partial(board, WOOD * 0.8), 1152), "a board floor's south edge, up to its doorway, with cobwebs hanging off it"),
        f"{FOLDER}/lip_post_east@2x.png": (partial(near_side, partial(board, WOOD * 0.8), 832), "a board floor's south edge, on from its doorway, with cobwebs hanging off it"),
        f"{FOLDER}/parcels_end@2x.png": (partial(length_end, partial(parcels, 5), 32), "the narrow end of a wall stacked with brown paper parcels"),
        f"{FOLDER}/planks_end@2x.png": (partial(length_end, planks, 32), "the narrow end of a dark floor of broad worn boards"),
        f"{FOLDER}/slide@2x.png": (slide, "a landslide of hundreds of unopened letters from a brass letter slot high on a wall"),
        f"{FOLDER}/letter_loose@2x.png": (loose, "a sealed letter"),
        f"{FOLDER}/straw_box@2x.png": (straw_box, "a flat open crate of straw with four empty places pressed into it, shaped like a curled, a star, a moon and a crystal staff"),
        f"{FOLDER}/look_pupils@2x.png": (look_pupils, "two square pupils"),
        f"{FOLDER}/string@2x.png": (string, "a length of cut string"),
        f"{FOLDER}/fallen_a@2x.png": (partial(fallen, 3, 5), "a few unopened letters lying one on another"),
        f"{FOLDER}/fallen_b@2x.png": (partial(fallen, 12, 3), "a few unopened letters"),
        f"{FOLDER}/straw_a@2x.png": (partial(straw, 4), "a little loose straw"),
        f"{FOLDER}/straw_b@2x.png": (partial(straw, 17), "a little loose straw, strewn otherwise"),
        f"{PROPS}/castle_parcel_wide/wide@2x.png": (partial(parcel, 210, 104, 2), "a big parcel in brown paper tied with string"),
        f"{PROPS}/castle_parcel_wide/wide_2@2x.png": (partial(parcel, 210, 92, 5, over=12), "a big parcel in brown paper, tied and labelled otherwise"),
        f"{PROPS}/castle_parcel_open/open@2x.png": (partial(parcel, 136, 118, 4, "orb"), "an open box with tissue paper and a polished new staff in it, its eyes half shut"),
        f"{PROPS}/castle_bundles/bundles@2x.png": (bundles, "a leaning stack of letters tied in bundles with red ribbon"),
    }
    for seed in (1, 2, 5):
        out[f"{FOLDER}/parcels_{seed}@2x.png"] = (partial(parcels, seed), "a wall stacked with brown paper parcels, string and labels on them")
    for kind in PLACES:
        out[f"{FOLDER}/glow_{kind}@2x.png"] = (partial(place_glow, kind), f"loose straw round a place shaped like a {kind} staff, in white")
    for kind in WALL_STAFFS:
        out[f"{FOLDER}/box_{kind}@2x.png"] = (partial(wall_box, kind), "a tall open box with a polished new staff in tissue paper, its eyes half shut")
        out[f"{FOLDER}/lids_{kind}@2x.png"] = (partial(look_lids, kind), "two eyelids")
    return out
