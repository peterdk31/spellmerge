# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What stands in the castle's halls: his things, as big as a player's house. What stands stops a body and a shot and
throws a shade; what lies flat (`lying.py`) does neither."""
from __future__ import annotations

import math
from typing import Callable

import numpy as np

from .kit import BOTTLE, BRASS, CHINA, GREEN, INK, IRON, IVORY, PAPER, RED, ROBE, SILVER, WOOD, Sheet, Window, block, capsule, hx, noise, oval, polygon, ramp, solid, union, wax
from .walker import stick

FLAMES = 8


def in_a_row(cells: list[Sheet]) -> Sheet:
    whole = Sheet(sum(cell.wide for cell in cells), cells[0].high)
    x = 0
    for cell in cells:
        whole.paste(cell, x, 0)
        x += cell.wide
    return whole


# ---- Candlesticks

STICK_WIDE, STICK_FOOT = 152, 24
FLAME_WIDE, FLAME_HIGH = 32, 60


def candlestick(high: int, half: int, seed: int, burns: bool) -> Sheet:
    """A candle `high` art pixels high in a brass dish one could sleep in. Its foot's middle: 12 pixels over the last row."""
    sheet = Sheet(STICK_WIDE, high + 78)
    x, y = 66, sheet.high - 26
    dish = BRASS * np.array([0.96, 0.9, 0.84])
    solid(sheet, oval(sheet.xx, sheet.yy, x, y, 46, 15), dish, 8)
    solid(sheet, oval(sheet.xx, sheet.yy, x, y - 4, 36, 9), dish * 0.86, 4)
    solid(sheet, np.abs(oval(sheet.xx, sheet.yy, x + 55, y - 6, 14, 13)) - 3.4, dish, 4)
    dice = np.random.default_rng(seed)
    pool = [oval(sheet.xx, sheet.yy, x, y - 7, 24, 8)] + [capsule(sheet.xx, sheet.yy, x, y - 8, x + dice.uniform(-40, 40), y + dice.uniform(0, 11), 5, 3) for _ in range(5)]
    wax(sheet, union(pool, 4), IVORY * 0.92, 5, (2, 3))
    solid(sheet, block(sheet, x, y - 18, 2 * half + 8, 20)[0], BRASS, 6)
    stick(sheet, x, y - 24, high, half, seed, burns)
    sheet.outline()
    return sheet


def flames(scale: float = 1.0) -> Sheet:
    """A candle's flame, eight frames that loop. Its wick: the middle of a frame, 6 pixels over its last row."""
    cells = []
    for k in range(FLAMES):
        cell = Sheet(FLAME_WIDE, FLAME_HIGH)
        turn = k * math.tau / FLAMES
        tall = 1 + 0.10 * math.sin(turn) + 0.05 * math.sin(2 * turn + 1)
        for wide, high, up, colour in ((8.6, 44, 0, "#e0592f"), (6.4, 34, 1, "#ffa23c"), (4.2, 23, 2, "#fff3a6")):
            rise = (FLAME_HIGH - 7 - up - cell.yy) / (high * tall * scale)
            lean = np.sin(rise * 3 - turn) * 2.6 * np.clip(rise, 0, 1) * scale
            half = wide * scale * np.sqrt(np.clip(rise + 0.12, 0, 1)) * np.clip(1 - rise, 0, 1) ** 0.75 * 1.75
            cell.put((np.abs(cell.xx + 0.5 - FLAME_WIDE / 2 - lean) <= half) & (rise > -0.12) & (rise < 1), hx(colour))
        cells.append(cell)
    return in_a_row(cells)


# ---- His things


def books() -> Sheet:
    sheet = Sheet(210, 176)
    y = 162.0
    dice = np.random.default_rng(3)
    for wide, high, cover in ((176, 36, RED * 0.94), (150, 28, ROBE * 1.35), (166, 40, BOTTLE), (122, 24, WOOD * 1.1), (138, 34, RED)):
        x = 105 + dice.uniform(-10, 10)
        middle = y - high / 2
        shape = block(sheet, x, middle, wide, high, 0, 4)[0]
        solid(sheet, shape, cover, 7)
        pages = (np.abs(sheet.yy - middle) < high / 2 - 6) & (sheet.xx > x + wide / 2 - 22) & (sheet.xx < x + wide / 2 - 1)
        sheet.put(pages, PAPER[2] * 0.96)
        sheet.put(pages & (np.mod(sheet.yy, 3) < 1), PAPER[1])
        for band in (-wide / 2 + 18, wide / 2 - 36):
            sheet.put((np.abs(sheet.xx - x - band) < 2.5) & (shape < -1), BRASS[3])
        sheet.put((np.abs(sheet.xx - x + 8) < wide * 0.17) & (np.abs(sheet.yy - middle) < 1.2), BRASS[3])
        y -= high - 1
    # A ribbon left in one, dust on the topmost.
    ribbon = capsule(sheet.xx, sheet.yy, 150, 66, 158, 100, 2.4, 2.4)
    sheet.put(ribbon < 0, RED[3])
    sheet.outline()
    return sheet


def cup() -> Sheet:
    """His cup, lying on its side, its mouth to the left. Something moved in (its eyes are a piece of their own)."""
    sheet = Sheet(180, 148)
    xx, yy = sheet.xx + 20, sheet.yy
    china = CHINA * np.array([0.96, 0.92, 0.88])
    solid(sheet, np.abs(oval(xx, yy, 136, 56, 30, 24)) - 6, china, 6)
    side = polygon(xx, yy, [(46, 22), (70, 18), (130, 34), (158, 58), (162, 92), (134, 116), (72, 134), (46, 132)])
    solid(sheet, side, china, 26, (0.12, 0.5, 0.8, 0.97))
    sheet.put((side < -2) & (np.abs(xx - 86 - 6 * np.sin(yy / 18)) < 5), RED[2])
    sheet.put((side < -2) & (np.abs(xx - 98 - 6 * np.sin(yy / 18)) < 1.6), BRASS[3])
    crack = np.abs(xx - 118 - np.abs(np.mod(yy, 22) - 11) * 0.6 - (yy - 60) * 0.2) < 1
    sheet.put(crack & (side < -1) & (yy < 104), CHINA[0])
    mouth = oval(xx, yy, 50, 77, 22, 57)
    solid(sheet, mouth, china, 5)
    sheet.put(mouth < -6, hx("#1a0d12"))
    sheet.put((mouth < -6) & (oval(xx, yy, 56, 122, 26, 22) < 0), hx("#3a1f18"))
    sheet.outline()
    return sheet


def slipper() -> Sheet:
    sheet = Sheet(212, 112)
    xx, yy = sheet.xx + 26, sheet.yy + 34
    solid(sheet, capsule(xx, yy, 40, 126, 190, 130, 10, 10), WOOD, 6)
    upper = union([capsule(xx, yy, 52, 104, 120, 96, 22, 30), capsule(xx, yy, 120, 98, 190, 108, 28, 20), capsule(xx, yy, 190, 106, 222, 84, 17, 10), capsule(xx, yy, 222, 84, 214, 54, 10, 6), capsule(xx, yy, 214, 54, 200, 56, 6, 5)], 8)
    solid(sheet, upper, RED, 20, (0, 0.42, 0.74, 0.95))
    mouth = oval(xx, yy, 78, 82, 44, 17)
    solid(sheet, mouth, RED * 1.12, 5)
    sheet.put(mouth < -6, hx("#1a0a10"))
    star = np.abs(np.hypot(xx - 160, yy - 96) - 15 - 3 * np.sin(np.arctan2(yy - 96, xx - 160) * 5)) < 1.6
    sheet.put((upper < -3) & star, BRASS[3])
    solid(sheet, np.hypot(xx - 196, yy - 60) - 9, BRASS, 7)
    sheet.outline()
    return sheet


# ---- The kitchen's


def plates(seed: int, count: int, lean: float, crowned: bool) -> Sheet:
    """A tower of plates and bowls nobody washed. Its foot's middle: (112, 14 over the last row)."""
    sheet = Sheet(224, 300)
    xx, yy = sheet.xx, sheet.yy
    dice = np.random.default_rng(seed)
    x, y = 112.0, sheet.high - 14.0
    for i in range(count):
        size = dice.uniform(56, 82) * (1 - 0.014 * i)
        x += lean + dice.uniform(-3.5, 3.5)
        deep = dice.uniform(11, 17)
        if dice.random() < 0.24:
            bowl = np.maximum(oval(xx, yy, x, y - 26, size * 0.6, 28), (y - 26) - yy)
            solid(sheet, bowl, (RED, BOTTLE, BRASS * 0.8)[i % 3], 16)
            solid(sheet, oval(xx, yy, x, y - 26, size * 0.62, 7), CHINA * 0.94, 4)
            y -= 27
        else:
            solid(sheet, np.maximum(oval(xx, yy, x, y - deep, size, deep), (y - deep) - yy), CHINA * (0.96 - 0.09 * (i % 3)), 8, (0.1, 0.45, 0.8, 0.96))
            solid(sheet, oval(xx, yy, x, y - deep, size, 6), CHINA, 3)
            sheet.put((np.abs(yy - y + deep - 3) < 1.2) & (np.abs(xx - x) < size * 0.8) & (np.mod(xx, 9) < 5), RED[2])
            y -= deep * 0.82
        if dice.random() < 0.3:
            at = x + dice.uniform(-size * 0.7, size * 0.7)
            solid(sheet, capsule(xx, yy, at, y, at + dice.uniform(-4, 4), y + dice.uniform(18, 44), 5, 4), GREEN * 0.86, 4)
    if crowned:
        spoon = np.minimum(capsule(xx, yy, x - 10, y, x + 30, y - 46, 4, 5), oval(xx, yy, x + 37, y - 56, 12, 17))
        solid(sheet, spoon, SILVER, 6)
    bone = union([capsule(xx, yy, x - 46, y - 3, x - 16, y - 12, 5, 5), oval(xx, yy, x - 50, y - 8, 7, 6), oval(xx, yy, x - 48, y, 7, 6)], 3)
    solid(sheet, bone, PAPER, 5)
    sheet.outline()
    return sheet


POT = (300, 250)


def pot() -> Sheet:
    """The pot, boiling since before the shore was found. What is in it, its eyes and its lid are pieces of their own."""
    sheet = Sheet(*POT)
    xx, yy = sheet.xx, sheet.yy
    x = 150.0
    body = np.maximum(oval(xx, yy, x, 142, 136, 104), 90 - yy)
    solid(sheet, body, IRON, 40, (0.1, 0.42, 0.76, 0.95))
    for side in (-1, 1):
        solid(sheet, np.abs(oval(xx, yy, x + side * 128, 122, 13, 16)) - 4, IRON, 4)
    sheet.put(oval(xx, yy, x, 92, 122, 26) < 0, hx("#0d080b"))
    runs = [capsule(xx, yy, x + at, 105, x + at, to, half * 0.7, half) for at, to, half in ((-70, 208, 10), (-52, 176, 7), (-22, 232, 9), (58, 192, 8), (80, 156, 7))]
    solid(sheet, union(runs, 5), GREEN * 0.94, 7)
    return sheet


def soup() -> Sheet:
    """What lives in it, up to its eyes, which are open: whites only (its pupils and lids move over them)."""
    sheet = Sheet(POT[0], 130)
    xx, yy = sheet.xx, sheet.yy
    x = 150.0
    head = union([oval(xx, yy, x, 92, 118, 24), oval(xx, yy, x - 50, 72, 34, 24), oval(xx, yy, x + 44, 68, 40, 28), oval(xx, yy, x, 58, 38, 32)], 8)
    solid(sheet, np.maximum(head, yy - 110), GREEN, 12)
    for at, up, size in ((-86, 72, 9), (94, 74, 11), (-22, 40, 7), (30, 34, 5)):
        solid(sheet, np.hypot(xx - x - at, yy - up) - size, GREEN * 1.08, 7)
    for side in (-1, 1):
        white = oval(xx, yy, x + side * 26, 72, 17, 15)
        sheet.put(white < 2, INK)
        sheet.put(white < 0, hx("#fff0c4"))
        sheet.put((white < 0) & (yy > 80), hx("#dcc084"))
    return sheet


def soup_pupils() -> Sheet:
    sheet = Sheet(72, 24)
    for x in (10, 62):
        sheet.put(oval(sheet.xx + 0.5, sheet.yy + 0.5, x, 12, 5, 8) < 0, INK)
        sheet.put(np.hypot(sheet.xx + 0.5 - x + 2, sheet.yy + 0.5 - 8) < 1.8, hx("#fff8ea"))
    return sheet


def soup_lids() -> Sheet:
    """Both its lids, down."""
    sheet = Sheet(96, 40)
    for x in (22, 74):
        lid = oval(sheet.xx + 0.5, sheet.yy + 0.5, x, 20, 18.6, 16.6)
        sheet.put(lid < 0, INK)
        sheet.put(lid < -1.6, GREEN[2])
        sheet.put((lid < -1.6) & (sheet.yy < 12), GREEN[3])
        sheet.put((lid < -1.6) & (np.abs(sheet.yy - 27) < 1), GREEN[0])
    return sheet


def lid() -> Sheet:
    sheet = Sheet(POT[0], 70)
    xx, yy = sheet.xx, sheet.yy
    x = 160.0
    iron = IRON * 1.12
    solid(sheet, union([oval(xx, yy, x, 46, 128, 17), oval(xx, yy, x, 38, 80, 17)], 5), iron, 14)
    solid(sheet, np.abs(oval(xx, yy, x, 18, 15, 10)) - 3.6, iron, 4)
    return sheet


def fire() -> Sheet:
    """The hearth's fire and its logs, eight frames that loop."""
    wide, high = 330, 168
    cells = []
    for k in range(FLAMES):
        cell = Sheet(wide, high)
        turn = k * math.tau / FLAMES
        for shade, (scale, up) in (("#8f2a1c", (1.24, 0)), ("#e0592f", (1.0, 0)), ("#ffa23c", (0.72, 1)), ("#fff3a6", (0.42, 2))):
            for i, (x, tall) in enumerate(((34, 58), (66, 84), (100, 62), (136, 92), (172, 74), (206, 98), (240, 66), (272, 88), (300, 54))):
                reach = tall * scale * (1 + 0.16 * math.sin(turn + i * 2.1) + 0.07 * math.sin(2 * turn + i))
                rise = (high - 16 - up - cell.yy) / reach
                lean = np.sin(rise * 3.2 - turn - i * 1.3) * 6 * np.clip(rise, 0, 1)
                half = tall * 0.25 * scale * np.sqrt(np.clip(rise + 0.12, 0, 1)) * np.clip(1 - rise, 0, 1) ** 0.8 * 1.6
                cell.put((np.abs(cell.xx - x - lean) <= half) & (rise > -0.14) & (rise < 1), hx(shade))
        for x0, y0, x1, y1 in ((22, high - 10, 176, high - 26), (308, high - 10, 150, high - 28), (54, high - 10, 280, high - 13)):
            log = np.maximum(capsule(cell.xx, cell.yy, x0, y0, x1, y1, 12, 10), cell.yy - high + 2)
            solid(cell, log, WOOD * 0.8, 9)
            ember = (log < -3) & (noise(high, wide, 8, 3) + 0.05 * math.sin(turn) > 0.66)
            cell.put(ember, hx("#e0592f"))
        cells.append(cell)
    return in_a_row(cells)


TAP = (150, 150)
DRIPS = 16


def tap() -> Sheet:
    """The tap over the sink."""
    sheet = Sheet(*TAP)
    xx, yy = sheet.xx, sheet.yy
    neck = np.min([capsule(xx, yy, 116, 146, 116, 40, 9, 9), capsule(xx, yy, 116, 40, 48, 24, 9, 9), capsule(xx, yy, 48, 24, 30, 58, 9, 11)], axis=0)
    solid(sheet, neck, BRASS, 8)
    solid(sheet, np.minimum(capsule(xx, yy, 92, 112, 140, 112, 5, 5), np.hypot(xx - 116, yy - 112) - 10), BRASS, 5)
    solid(sheet, block(sheet, 30, 64, 28, 8)[0], BRASS, 3)
    # Somebody tied a rag round it once.
    solid(sheet, block(sheet, 82, 32, 14, 24, 0.23)[0], RED, 5)
    solid(sheet, capsule(xx, yy, 82, 40, 76, 62, 5, 3), RED, 4)
    return sheet


def drip() -> Sheet:
    """Its one drop, swelling, letting go and breaking on the plates: sixteen frames that loop."""
    wide, high = 44, 84
    water = ramp("#24526b", "#4a9db4", "#8fd3dc", "#e2f8f6")
    cells = []
    for k in range(DRIPS):
        cell = Sheet(wide, high)
        x = 22.0
        if k < 8:
            size = 2.5 + k * 0.8
            drop = union([np.hypot(cell.xx - x, cell.yy - 4 - size * 0.9) - size, capsule(cell.xx, cell.yy, x, 0, x, 4 + size * 0.5, 3.5, size * 0.55)], 1.5)
            solid(cell, drop, water, 5)
        elif k < 12:
            y = 14 + (k - 7) ** 2 * 3.3
            drop = np.minimum(np.hypot(cell.xx - x, (cell.yy - y) / 1.15) - 8, capsule(cell.xx, cell.yy, x, y - 20, x, y - 6, 1, 7))
            solid(cell, drop, water, 6)
        elif k < 15:
            out = (k - 11) * 5.5
            for side in (-1, 1):
                solid(cell, np.hypot(cell.xx - x - side * out, cell.yy - high + 18 + (4 - (k - 13) ** 2) * 2) - (4.4 - (k - 12)), water, 3)
        cells.append(cell)
    return in_a_row(cells)


def eyes(colour: str, apart_by: int, round_by: int = 5) -> Sheet:
    """Two small eyes in the dark, pupils and all."""
    wide = apart_by + round_by * 2 + 6
    sheet = Sheet(wide, round_by * 2 + 6)
    middle = sheet.high / 2 - 0.5
    for x in (wide / 2 - 0.5 - apart_by / 2, wide / 2 - 0.5 + apart_by / 2):
        sheet.put(oval(sheet.xx, sheet.yy, x, middle, round_by, round_by) < 0, hx(colour))
    return sheet


def pupils(apart_by: int, round_by: int = 5) -> Sheet:
    sheet = Sheet(apart_by + round_by * 2 + 6, round_by * 2 + 6)
    middle = sheet.high / 2 - 0.5
    for x in (sheet.wide / 2 - 0.5 - apart_by / 2, sheet.wide / 2 - 0.5 + apart_by / 2):
        sheet.put(np.hypot(sheet.xx - x, sheet.yy - middle) < round_by * 0.42, INK)
    return sheet
