# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What stands round the ending's near pictures: the wizard's shelves behind his face, and the hole's shaft and its
bottom, the same the intro's staffs fell down (gameplay/flow/intro.gd)."""

from __future__ import annotations

import numpy as np

from .kit import BOTTLE, INK, IRON, RED, WOOD, Sheet, chance, hx, noise, ramp

SHAFT = ramp("#0d0a18", "#1a1629", "#2b2840", "#3b3654", "#4f4869")
DEEP = ramp("#08060f", "#0c0916", "#120e1f")
TURN = 2.0 * np.pi
# A wall of the shaft: whole rows of bricks high, so it goes on for ever.
BRICK = (104, 46)
WALL_SIZE = (400, BRICK[1] * 16)
BACK_SIZE = (62 * 8, 28 * 16)
FLOOR_SIZE = (1280, 270)
STUDY_SIZE = (1280, 960)
CLOTHS = (RED, BOTTLE, IRON, ramp("#1a1836", "#2b2a5a", "#444487", "#6a6cb0", "#9fa3d6"), ramp("#3a2618", "#5e3f20", "#8a6230", "#b98a48", "#e0b878"))


def _shades(value: np.ndarray, colours: np.ndarray, steps: tuple[float, ...]) -> np.ndarray:
    return colours[np.digitize(value, steps)]


def shaft_wall() -> Sheet:
    """The shaft's left wall, its ragged side to the right; its foot goes on from its top."""
    wide, high = WALL_SIZE
    sheet = Sheet(wide, high)
    x, y = sheet.xx, sheet.yy
    edge = 338 + 24 * np.sin(y * TURN * 2 / high) + 12 * np.sin(y * TURN * 5 / high + 1) + 5 * np.sin(y * TURN * 13 / high)
    row = np.floor(y / BRICK[1])
    aside = x + np.where(row % 2 == 0, 0, BRICK[0] / 2)
    column = np.floor(aside / BRICK[0])
    in_x, in_y = np.mod(aside, BRICK[0]), np.mod(y, BRICK[1])
    wall = x < edge
    each = chance(column, row)
    value = 0.42 + each * 0.34 - (edge - x) / 560 + ((in_x < 5) | (in_y < 5)) * 0.20 - ((in_x > 97) | (in_y > 40)) * 0.34
    value += (noise(high, wide, 9, 3, 2) - 0.5) * 0.20
    sheet.put(wall, _shades(value, SHAFT, (0.0, 0.2, 0.42, 0.62)))
    # A crack through some of the bricks, and the mortar.
    crack = np.abs(in_x - 40 - each * 30 - 6 * np.sin(in_y / 5 + each * 9)) < 1.0
    sheet.put(wall & crack & (each > 0.72), SHAFT[0])
    sheet.put(wall & ((in_x < 2) | (in_y < 2)), hx("#0a0814"))
    sheet.put(wall & (edge - x < 4), INK)
    return sheet


def shaft_back() -> Sheet:
    """The shaft's far wall, nearly black; it goes on every way."""
    wide, high = BACK_SIZE
    sheet = Sheet(wide, high)
    row = np.floor(sheet.yy / 28)
    column = np.floor(np.mod(sheet.xx + np.where(row % 2 == 0, 0, 31), wide) / 62)
    value = chance(column, row) * 0.36
    sheet.put(np.ones((high, wide)), _shades(value, DEEP, (0.12, 0.27)))
    return sheet


def bottom() -> Sheet:
    """The floor the hole ends at, its far edge at the top."""
    wide, high = FLOOR_SIZE
    sheet = Sheet(wide, high)
    x, y = sheet.xx, sheet.yy
    top = 16 + 7 * np.sin(x / 140) + 4 * np.sin(x / 37 + 1) + 2 * np.sin(x / 9)
    here = y > top
    # Flags seen aslant: their rows deepen towards us.
    deep = np.clip((y - top) / (high - 16), 0, 1)
    row = np.floor(6.5 * deep**0.62)
    broad = 120 + 26 * row
    aside = (x - 640) + row * 47
    column = np.floor(aside / broad)
    in_x = np.mod(aside, broad)
    under = np.floor(6.5 * np.clip((y + 3 - top) / (high - 16), 0, 1) ** 0.62) != row
    value = 0.34 + chance(column, row) * 0.26 + (noise(high, wide, 40, 4, 3) - 0.5) * 0.6 + 0.12 * deep
    sheet.put(here, _shades(value, SHAFT, (0.24, 0.42, 0.62, 0.86)))
    sheet.put(here & ((in_x < 3) | under), hx("#0a0814"))
    sheet.put(here & (in_x >= 3) & (in_x < 6) & ~under, SHAFT[2])
    sheet.put(here & (y - top < 3), INK)
    return sheet


def study() -> Sheet:
    """His shelves, behind his face."""
    wide, high = STUDY_SIZE
    sheet = Sheet(wide, high)
    x, y = sheet.xx, sheet.yy
    grain = noise(high, wide, 26, 6, 2)
    sheet.put(np.ones((high, wide)), _shades(0.2 + grain * 0.3, WOOD, (0.42, 0.8, 0.9, 0.95)))
    dice = np.random.default_rng(11)
    tall, board = 158, 16
    for shelf in range(high // tall + 1):
        foot = (shelf + 1) * tall - board
        at = 0.0
        while at < wide:
            if np.mod(at, 426) < 24:
                post = (x >= at) & (x < at + 24) & (y >= foot - tall + board) & (y < foot + board)
                sheet.put(post, _shades(0.34 + grain * 0.4 - np.abs(x - at - 9) / 40, WOOD, (0.16, 0.42, 0.7, 0.95)))
                at += 24
                continue
            left = 426 - np.mod(at, 426)
            broad = float(min(dice.integers(15, 40), left))
            up = float(dice.integers(84, 130))
            colours = CLOTHS[int(dice.integers(len(CLOTHS)))]
            if dice.random() < 0.13:
                at += broad
                continue
            if dice.random() < 0.10 and left > 52:
                # A jar, something pale in it.
                mid, broad = at + 26, 52.0
                jar = ((np.abs(x - mid) / 22) ** 4 + (np.abs(y - (foot - 40)) / 40) ** 4 < 1)
                sheet.put(jar, _shades(0.52 - (x - mid) / 60 + (np.abs(x - mid + 12) < 3) * 0.4, BOTTLE, (0.2, 0.45, 0.72, 0.9)))
                thing = np.hypot((x - mid) / 11, (y - (foot - 28)) / 16) < 1
                sheet.put(thing, _shades(0.5 - (x - mid) / 30, BOTTLE, (0.0, 0.2, 0.5, 0.8)))
                sheet.put((np.abs(x - mid) < 17) & (np.abs(y - (foot - 82)) < 5), WOOD[3])
            else:
                book = (x >= at) & (x < at + broad - 1) & (y >= foot - up) & (y < foot)
                sheet.put(book, _shades(0.72 - np.abs(x - at - broad * 0.36) / broad * 0.9 + (grain - 0.5) * 0.3, colours, (0.18, 0.40, 0.72, 0.94)))
                for band in (0.16, 0.24, 0.78):
                    sheet.put(book & (np.abs(y - (foot - up * band)) < 2), colours[4])
                sheet.put(book & ((x < at + 1.5) | (y < foot - up + 2)), INK)
            at += broad
        plank = (y >= foot) & (y < foot + board)
        sheet.put(plank, _shades(0.55 + grain * 0.3 - (y - foot) / 26, WOOD, (0.14, 0.34, 0.66, 0.95)))
        sheet.put((y >= foot + board) & (y < foot + board + 12), WOOD[0] * 0.6)
        sheet.put(np.abs(y - foot) < 1, INK)
    return sheet
