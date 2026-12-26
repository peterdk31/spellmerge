# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The front hall (CS8a): what hangs and stands along its wall (his coats, the umbrella stand, a tall clock), each with its
foot in its last row, and the four pieces of a game of chess left standing on the marble."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .floors import runner
from .kit import BOTTLE, BRASS, CHINA, INK, IVORY, RED, ROBE, SILVER, WOOD, Sheet, block, capsule, hx, lit, moved, noise, oval, polygon, ramp, rounded, shades, solid, union

HIGH = 384
EBONY = ramp("#1a1017", "#2e1c24", "#472c33", "#6b4746", "#a57f6c")
WOOL = ramp("#2a1c1a", "#43302a", "#5f463a", "#7f624c", "#a5866a")


def runner_up() -> Sheet:
    """A length of the red carpet, lying from north to south."""
    lying = runner()
    sheet = Sheet(lying.high, lying.wide)
    sheet.pixels[:] = lying.pixels.transpose(1, 0, 2)
    return sheet


# ---- Coats

COAT = 330


def _coat(sheet: Sheet, x: float, wide: float, long: float, colours: np.ndarray, seed: int, fur: bool) -> None:
    """One coat on its peg over the picture's top, as wide as a hill at its hem."""
    xx, yy = sheet.xx, sheet.yy
    hem = long + 9 * np.sin((xx - x) / 26 + seed) + 5 * np.sin((xx - x) / 11 + seed * 2)
    half = wide * (0.32 + 0.68 * np.clip(yy / long, 0, 1) ** 0.75)
    shape = np.maximum(np.abs(xx - x) - half, yy - hem)
    inside = shape < 0
    sheet.times(moved(inside, 10, 9) & ~inside, 0.55)
    # Folds hang from the peg and fan out to the hem.
    fan = (xx - x) / np.maximum(half, 1)
    folds = np.sin(fan * (7.5 + seed % 3) + seed) * 0.5 + np.sin(fan * 17 + seed * 3) * 0.22
    value = folds * (0.45 + 0.55 * yy / long) - fan * 0.34 + 0.36 - (yy / long) ** 6 * 0.5
    sheet.put(inside, shades(value, colours, (0.02, 0.36, 0.7, 1.02)))
    sheet.put(nd.binary_dilation(inside) & ~inside, INK)
    # It opens down its middle; buttons as big as a player's head.
    seam = np.abs(xx - x - 6 * np.sin(yy / 60 + seed)) < 1.6
    sheet.put(inside & seam & (yy > 30), INK)
    for up in range(70, int(long) - 60, 78):
        at = np.hypot(xx - x - 16, yy - up)
        sheet.put(at < 9, INK)
        sheet.put(at < 7.4, BRASS[2])
        sheet.put(np.hypot(xx - x - 14, yy - up + 2) < 2.6, BRASS[4])
    if fur:
        trim = inside & (yy > hem - 26 + 5 * np.sin(xx / 5))
        sheet.put(trim, IVORY[np.clip((1 + noise(sheet.high, sheet.wide, 7, seed) * 2.6 - fan * 0.5).astype(int), 0, 4)] * 0.86)
    # Sleeves, hanging.
    for side in (-1, 1):
        sleeve = capsule(xx, yy, x + side * wide * 0.36, -10, x + side * wide * 0.62, long * 0.72, 22, 27)
        arm = sleeve < 0
        sheet.times(moved(arm, 6, 7) & ~arm, 0.62)
        light = lit(rounded(sleeve, 26), 1.2)
        sheet.put(arm, shades(light, colours, (0.05, 0.42, 0.78, 0.96)))
        sheet.put(nd.binary_dilation(arm) & ~arm, INK)
        cuff = arm & (yy > long * 0.72 - 6)
        sheet.put(cuff, colours[0])
        sheet.put(cuff & (yy > long * 0.72) & (yy < long * 0.72 + 4), BRASS[3])
        sheet.put(cuff & (sleeve < -4) & (yy > long * 0.72 + 7), hx("#0b0608"))


def _hung(x: float, wide: float, long: float, colours: np.ndarray, seed: int, fur: bool = False) -> Sheet:
    sheet = Sheet(COAT, HIGH)
    _coat(sheet, x, wide, long, colours, seed, fur)
    for least, by in ((120, 0.84), (60, 0.8)):
        sheet.times(sheet.yy < least + (noise(HIGH, COAT, 30, seed + 60) - 0.5) * 26, by)
    return sheet


def coat_robe() -> Sheet:
    return _hung(165, 142, 340, ROBE * 1.3, 1, True)


def coat_red() -> Sheet:
    return _hung(165, 134, 318, RED * 0.86, 5)


def coat_wool() -> Sheet:
    return _hung(165, 146, 348, WOOL, 9)


def coat_green() -> Sheet:
    return _hung(165, 126, 300, BOTTLE * 0.95, 13)


# ---- The umbrella stand

STAND = (350, 446)


def umbrella_stand() -> Sheet:
    """As high as a tree: a jar of blue and white china, and the sticks that were let in. Two places in it are empty."""
    sheet = Sheet(*STAND)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 160.0, STAND[1] - 6.0
    brim = foot - 192
    # What stands in it, the furthest first: two sticks, then the umbrellas, rolled.
    for at, lean, top, knob in ((-74, -52, 44, 0), (62, 34, 30, 1)):
        solid(sheet, capsule(xx, yy, x + at, brim + 20, x + at + lean, top, 7, 6), WOOD, 6)
        if knob:
            solid(sheet, np.hypot(xx - x - at - lean, yy - top) - 17, BRASS, 13)
        else:
            solid(sheet, oval(xx, yy, x + at + lean, top, 27, 13), SILVER, 9)
    for at, lean, top, cloth in ((-28, -22, 66, RED), (24, 10, 92, BOTTLE), (92, 58, 88, ROBE * 1.4)):
        tip, high = x + at + lean, brim - top
        solid(sheet, capsule(xx, yy, x + at, brim + 10, tip, top + 34, 5, 4), WOOD, 4)
        hook = np.abs(np.hypot(xx - tip - 13, yy - top - 20) - 13) - 4.5
        solid(sheet, np.where(yy > top + 20, np.where(xx > tip + 13, hook, 99), hook), WOOD * 1.12, 4)
        turn = (yy - top - 50) / max(high - 50, 1)
        middle = tip + (x + at - tip) * np.clip((yy - top) / high, 0, 1)
        half = np.where((turn > 0) & (yy < brim + 14), 8 + 20 * np.sin(np.clip(turn, 0, 1) * 2.1), -9)
        roll = np.abs(xx - middle) - half
        inside = roll < 0
        sheet.times(moved(inside, 6, 4) & ~inside, 0.6)
        twist = np.sin((xx - middle) / 7 + yy / 13) * 0.4 - (xx - middle) / 44 + 0.42
        sheet.put(inside, shades(twist, cloth, (0.0, 0.34, 0.68, 0.95)))
        sheet.put(nd.binary_dilation(inside) & ~inside, INK)
        sheet.put(inside & (np.abs(yy - top - 50 - (high - 50) * 0.46) < 5), BRASS[3])
    # The jar.
    jar = polygon(xx, yy, [(x - 112, brim), (x + 112, brim), (x + 122, brim + 60), (x + 104, brim + 150), (x + 78, foot), (x - 78, foot), (x - 104, brim + 150), (x - 122, brim + 60)])
    china = CHINA * np.array([0.9, 0.9, 0.94])
    solid(sheet, jar, china, 44, (0.12, 0.46, 0.76, 0.96))
    blue = ramp("#1d2a55", "#2f4482", "#4a69ad")
    inside = jar < -4
    round_ = (xx - x) / 118
    sheet.put(inside & (np.abs(yy - brim - 30) < 9), blue[1])
    sheet.put(inside & (np.abs(yy - brim - 30) < 3), china[3])
    sheet.put(inside & (np.abs(yy - foot + 30) < 7), blue[1])
    # A landscape on it: hills, a tower, a moon.
    hills = brim + 142 - 22 * np.abs(np.sin(round_ * 2.6 + 0.6)) - 9 * np.sin(round_ * 9)
    sheet.put(inside & (yy > hills) & (yy < foot - 44), blue[2])
    sheet.put(inside & (yy > hills + 22) & (yy < foot - 44), blue[1])
    sheet.put(inside & (np.abs(xx - x + 40) < 12) & (yy > brim + 74) & (yy < hills + 3), blue[1])
    sheet.put(inside & (polygon(xx, yy, [(x - 56, brim + 76), (x - 24, brim + 76), (x - 40, brim + 50)]) < 0), blue[0])
    sheet.put(inside & (np.hypot(xx - x - 48, yy - brim - 70) < 13) & (np.hypot(xx - x - 42, yy - brim - 74) > 11), blue[1])
    crack = np.abs(xx - x - 70 - np.abs(np.mod(yy, 26) - 13) * 0.7 + (yy - brim) * 0.18) < 1.1
    sheet.put(inside & crack & (yy < brim + 120), china[0])
    lip = oval(xx, yy, x, brim, 118, 21)
    front = np.maximum(np.abs(lip) - 5, -(yy - brim + 3))
    solid(sheet, front, china, 5)
    sheet.outline()
    return sheet


# ---- The clock

CLOCK = (210, 384)


def clock() -> Sheet:
    """A longcase clock whose face is over the picture's top: its door's glass is all one sees, and what swings in it."""
    sheet = Sheet(*CLOCK)
    xx, yy = sheet.xx, sheet.yy
    x = 104.0
    solid(sheet, block(sheet, x, 150, 176, 330, 0, 2)[0], WOOD * 0.86, 10)
    solid(sheet, block(sheet, x, 340, 202, 86, 0, 3)[0], WOOD * 0.94, 9)
    for up in (300, 374):
        solid(sheet, block(sheet, x, up, 208, 12, 0, 3)[0], WOOD * 1.1, 5)
    grain = nd.gaussian_filter1d(noise(CLOCK[1], CLOCK[0], 4, 91), 16, axis=0)
    sheet.times(sheet.drawn() & (grain > 0.54), 0.86)
    pane = np.where(yy > 60, np.abs(xx - x) - 62, 1e3)
    pane = np.where(yy <= 60, np.hypot(xx - x, yy - 60) - 62, pane)
    pane = np.maximum(pane, yy - 284)
    solid(sheet, np.maximum(pane - 9, -pane), BRASS * 0.9, 5)
    sheet.put(pane < 0, hx("#140b11"))
    sheet.put((pane < 0) & (np.abs(np.mod(xx, 44) - 22) < 1), hx("#1e1118"))
    panel = np.maximum(np.abs(xx - x) - 76, np.abs(yy - 338) - 22)
    sheet.put(np.abs(panel) < 2, WOOD[0])
    sheet.put(np.abs(panel + 4) < 1, WOOD[4] * 0.8)
    return sheet


def pendulum() -> Sheet:
    """What swings: its pivot is its first row."""
    sheet = Sheet(74, 268)
    xx, yy = sheet.xx, sheet.yy
    solid(sheet, capsule(xx, yy, 36, 0, 36, 206, 3.2, 3.2), BRASS * 0.9, 3)
    solid(sheet, np.hypot(xx - 36, yy - 228) - 32, BRASS, 20, (0.1, 0.42, 0.72, 0.93))
    sheet.put(np.abs(np.hypot(xx - 36, yy - 228) - 22) < 1.2, BRASS[1])
    star = np.hypot(xx - 36, yy - 228) - 12 - 4 * np.cos(np.arctan2(yy - 228, xx - 36) * 5)
    sheet.put(star < 0, BRASS[1])
    return sheet


def clock_glass() -> Sheet:
    """The light on its glass, over what swings."""
    sheet = Sheet(*CLOCK)
    pane = np.maximum(np.abs(sheet.xx - 104) - 60, np.abs(sheet.yy - 170) - 112)
    for at, wide in ((0, 13), (30, 4)):
        streak = np.abs(sheet.xx - 74 - at + (sheet.yy - 170) * 0.42) < wide
        sheet.pixels[(pane < 0) & streak] = (255, 226, 190, 34)
    return sheet


# ---- The game of chess

# A man is drawn in measures of its own, MEN of an art pixel each.
MAN, MEN = (190, 270), 0.8


def _man(colours: np.ndarray, top: object) -> Sheet:
    """A chessman on its turned foot; `top` draws what it is. Its foot's middle: 12 pixels over the last row."""
    sheet = Sheet(int(MAN[0] * MEN), int(MAN[1] * MEN))
    sheet.xx, sheet.yy = sheet.xx / MEN, sheet.yy / MEN
    xx, yy = sheet.xx, sheet.yy
    x, foot = 95.0, MAN[1] - 14.0
    solid(sheet, np.minimum(oval(xx, yy, x, foot - 12, 72, 24), oval(xx, yy, x, foot - 22, 72, 24)), colours, 14)
    solid(sheet, oval(xx, yy, x, foot - 40, 56, 17), colours, 11)
    body = np.abs(xx - x) - (22 + 26 * np.clip((yy - foot + 120) / 80, 0, 1) ** 2.2)
    solid(sheet, np.maximum(body, np.maximum(foot - 150 - yy, yy - foot + 40)), colours, 20, (0.05, 0.42, 0.75, 0.95))
    solid(sheet, oval(xx, yy, x, foot - 146, 42, 11), colours, 7)
    top(sheet, x, foot - 150, colours)
    # Veins, or grain, and the odd chip.
    vein = np.abs(noise(sheet.high, sheet.wide, 50, int(colours.sum()) % 97, 3) - 0.5) < 0.012
    sheet.times(sheet.drawn() & vein, 0.8)
    sheet.outline()
    return sheet


def _rook(sheet: Sheet, x: float, y: float, colours: np.ndarray) -> None:
    xx, yy = sheet.xx, sheet.yy
    solid(sheet, block(sheet, x, y - 32, 86, 62, 0, 5)[0], colours, 14)
    solid(sheet, oval(xx, yy, x, y - 62, 46, 11), colours * 0.6, 6)
    for at in (-33, 0, 33):
        solid(sheet, block(sheet, x + at, y - 70, 21, 30, 0, 3)[0], colours, 6)


def _bishop(sheet: Sheet, x: float, y: float, colours: np.ndarray) -> None:
    xx, yy = sheet.xx, sheet.yy
    head = union([oval(xx, yy, x, y - 38, 35, 36), oval(xx, yy, x, y - 66, 14, 26)], 9)
    solid(sheet, head, colours, 24, (0.05, 0.42, 0.75, 0.95))
    cut = np.abs((xx - x - 12) * 0.8 + (yy - y + 52)) < 4
    sheet.put(cut & (head < 0) & (xx > x + 1), INK)
    solid(sheet, np.hypot(xx - x, yy - y + 94) - 10, colours, 8)


def _queen(sheet: Sheet, x: float, y: float, colours: np.ndarray) -> None:
    xx, yy = sheet.xx, sheet.yy
    solid(sheet, polygon(xx, yy, [(x - 24, y), (x + 24, y), (x + 46, y - 62), (x - 46, y - 62)]), colours, 16)
    for at in (-40, -20, 0, 20, 40):
        solid(sheet, np.hypot(xx - x - at, yy - y + 68 - abs(at) * 0.1) - 11, colours, 9)
    solid(sheet, np.hypot(xx - x, yy - y + 86) - 11, colours, 9)


def _knight(sheet: Sheet, x: float, y: float, colours: np.ndarray) -> None:
    xx, yy = sheet.xx, sheet.yy
    head = polygon(xx, yy, [(x - 32, y + 2), (x + 34, y + 2), (x + 42, y - 40), (x + 30, y - 78), (x + 8, y - 98), (x + 2, y - 84), (x - 14, y - 78), (x - 34, y - 58), (x - 52, y - 40), (x - 50, y - 24), (x - 36, y - 20), (x - 14, y - 32), (x - 20, y - 14)])
    solid(sheet, head, colours, 18, (0.05, 0.42, 0.75, 0.95))
    for up in range(4):
        sheet.put((np.abs(np.hypot(xx - x - 44 + up * 3, yy - y + 22 + up * 18) - 17) < 1.8) & (head < -2) & (xx > x + 6), colours[0])
    sheet.put(np.hypot(xx - x + 12, yy - y + 58) < 4.6, INK)
    sheet.put(np.hypot(xx - x + 45, yy - y + 32) < 2.4, INK)


def rook() -> Sheet:
    return _man(IVORY * 0.94, _rook)


def bishop() -> Sheet:
    return _man(EBONY, _bishop)


def queen() -> Sheet:
    return _man(EBONY, _queen)


def knight() -> Sheet:
    return _man(IVORY * 0.94, _knight)
