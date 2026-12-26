# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lies flat on the castle's floors: walked and shot over, so it throws no shade, only the dark line where it
touches the floor. Quieter than what stands."""
from __future__ import annotations

import numpy as np

from .floors import DUST
from .kit import BRASS, CHINA, GREEN, INK, PAPER, RED, ROBE, SILVER, Sheet, block, capsule, hx, noise, oval, ramp, solid, turned, union, wax

# Where a flat thing's edge touches the floor.
LINE = (1, 2)
QUIET = 0.82


def _sheet(wide: int, high: int, turn: float) -> tuple[Sheet, np.ndarray, np.ndarray]:
    sheet = Sheet(wide, high)
    along, across = turned(sheet, wide / 2, high / 2, turn)
    return sheet, along, across


def key() -> Sheet:
    sheet, u, v = _sheet(240, 130, 0.22)
    bow = np.min([np.abs(np.hypot(u + 82 + dx, v + dy) - 15) - 5 for dx, dy in ((0, -16), (0, 16), (22, 0))], axis=0)
    bit = np.minimum(np.maximum(np.abs(u - 62) - 7, np.abs(v - 18) - 16), np.maximum(np.abs(u - 82) - 6, np.abs(v - 22) - 20))
    solid(sheet, np.min([bow, capsule(u, v, -62, 0, 86, 0, 6.5, 6.5), bit, np.hypot(u + 50, v) - 11], axis=0), BRASS * QUIET, 5)
    return sheet


def glasses() -> Sheet:
    sheet, u, v = _sheet(240, 170, 0.16)
    v = v - 26
    for side in (-1, 1):
        lens = np.hypot(u - side * 42, v) < 31
        sheet.put(lens & (np.abs(u - side * 42 + v * 0.8 + 12) < 4), hx("#8d8a90"))
        sheet.put(lens & (np.abs(u - side * 42 + v * 0.8 + 2) < 1.5), hx("#6c686f"))
    crack = np.abs(u + 42 - np.abs(np.mod(v + 40, 18) - 9) * 0.8) < 1
    sheet.put(crack & (np.hypot(u + 42, v) < 30), hx("#cfc6c4"))
    rims = [np.abs(np.hypot(u - side * 42, v) - 33) - 3 for side in (-1, 1)]
    solid(sheet, np.min(rims + [capsule(u, v, -10, -6, 10, -6, 3, 3), capsule(u, v, 74, -4, 104, -62, 3, 3), capsule(u, v, -74, -4, -88, -70, 3, 3)], axis=0), BRASS * QUIET, 3)
    return sheet


def watch() -> Sheet:
    sheet = Sheet(230, 150)
    x, y = 62, 92
    dx, dy = sheet.xx - x, sheet.yy - y
    off = np.hypot(dx, dy)
    for i in range(17):
        at, up = 58 + i * 7 - 26 * (i > 9) * (i - 9) / 8, -40 + 22 * np.sin(i / 2.4)
        solid(sheet, np.abs(oval(sheet.xx, sheet.yy, x + at - 20, y + up - 6, 5.5 if i % 2 else 3.6, 3.6)) - 1.3, BRASS * 0.78, 2, lined=False)
    solid(sheet, np.minimum(off - 46, np.hypot(dx - 34, dy + 38) - 9), BRASS * QUIET, 9)
    sheet.put(off < 35, PAPER[2] * 0.9)
    sheet.put((off < 35) & (off > 33), INK)
    turn = np.arctan2(dy, dx)
    sheet.put((off < 31) & (off > 25) & (np.abs(np.mod(turn / (np.pi / 6) + 0.5, 1) - 0.5) < 0.09), INK)
    for angle, long in ((-1.1, 24), (0.35, 15)):
        sheet.put(capsule(dx, dy, 0, 0, np.cos(angle) * long, np.sin(angle) * long, 1.6, 0.8) < 0, INK)
    sheet.put((np.abs(dx - dy * 0.4 + 7 + np.abs(np.mod(dy, 12) - 6) * 0.7) < 0.8) & (off < 34), PAPER[4])
    return sheet


def letter(turn: float, seed: int) -> Sheet:
    sheet = Sheet(130, 104)
    shape, u, v = block(sheet, 65, 52, 96, 62, turn, 2)
    solid(sheet, shape, PAPER * 0.8, 2, extra=-0.12)
    sheet.put((np.abs(v + 31 - (48 - np.abs(u)) * 0.72) < 1.2) & (shape < -1) & (v < 6), PAPER[0])
    seal = np.hypot(u, v - 2) - 8 + np.sin(np.arctan2(v - 2, u) * 7)
    solid(sheet, seal, RED, 4, lined=False)
    sheet.times((shape < 0) & (noise(104, 130, 14, seed, 2) > 0.66), 0.86)
    return sheet


def spoon() -> Sheet:
    sheet, u, v = _sheet(170, 220, 2.2)
    u = u + 14
    solid(sheet, union([np.hypot((u + 66) / 1.5, v) - 20, capsule(u, v, -30, 0, 90, 0, 4, 6)], 3), SILVER * QUIET, 5)
    bowl = np.hypot((u + 66) / 1.5, v) < 14
    sheet.times(bowl, 0.72)
    sheet.put(bowl & (np.hypot((u + 60) / 1.5, v - 6) < 5), SILVER[3])
    return sheet


def fork() -> Sheet:
    sheet, u, v = _sheet(240, 120, -0.3)
    tines = [capsule(u, v, -52, k, -104, k, 3.4, 2) for k in (-15, -5, 5, 15)]
    solid(sheet, np.min(tines + [capsule(u, v, -20, 0, 100, 0, 4.5, 7), capsule(u, v, -52, -15, -52, 15, 4, 4), capsule(u, v, -52, 0, -20, 0, 10, 4)], axis=0), SILVER * QUIET, 5)
    return sheet


def sock() -> Sheet:
    sheet = Sheet(150, 120)
    foot = union([capsule(sheet.xx, sheet.yy, 26, 30, 80, 44, 20, 18), capsule(sheet.xx, sheet.yy, 80, 46, 112, 84, 19, 15)], 5)
    solid(sheet, foot, ROBE * 1.5, 9)
    sheet.put((foot < -1) & (np.mod(sheet.xx * 0.95 + sheet.yy * 0.35, 26) < 8), BRASS[1])
    sheet.put(oval(sheet.xx, sheet.yy, 112, 88, 8, 6) < 0, INK)
    return sheet


def button(colours: np.ndarray, size: int = 14) -> Sheet:
    sheet = Sheet(size * 2 + 6, size * 2 + 6)
    x = size + 2.5
    dx, dy = sheet.xx - x, sheet.yy - x
    solid(sheet, np.hypot(dx, dy) - size, colours, 4)
    for a in (-4, 4):
        for b in (-4, 4):
            sheet.put(np.hypot(dx - a, dy - b) < 2, INK)
    return sheet


def footprint(turn: float, flip: int) -> Sheet:
    """One of his slippers in the dust, its toe's curl and all: the floor shows, darker, a thin ridge round it."""
    sheet, u, v = _sheet(130, 130, turn)
    v = v * flip
    sole = union([np.hypot((u - 10) / 1.75, v + 2) - 13, np.hypot((u + 30) / 1.2, v) - 10, capsule(u, v, 18, -2, 44, 8, 9, 2.5)], 3)
    sheet.put((sole < 0) & (noise(130, 130, 5, 7) > 0.3), hx("#241519"))
    sheet.put((sole >= 0) & (sole < 2.2) & (sheet.yy > 65), DUST[3])
    return sheet


def crumbs(seed: int) -> Sheet:
    """Crumbs and a crust, a trail one can follow."""
    sheet = Sheet(150, 90)
    dice = np.random.default_rng(seed)
    crust = ramp("#4a2a1c", "#7a4a2a", "#a8743c", "#cf9f5a", "#ecca86") * 0.86
    for _ in range(16):
        x, y, size = dice.uniform(8, 142), dice.uniform(8, 82), dice.uniform(1.6, 5.2)
        solid(sheet, oval(sheet.xx, sheet.yy, x, y, size * 1.2, size), crust, 3, lined=size > 3.4)
    return sheet


def pea() -> Sheet:
    sheet = Sheet(22, 22)
    solid(sheet, np.hypot(sheet.xx - 10.5, sheet.yy - 10.5) - 8, GREEN * 0.84, 7)
    return sheet


def egg() -> Sheet:
    sheet = Sheet(200, 104)
    white = union([oval(sheet.xx, sheet.yy, 92, 48, 62, 34), oval(sheet.xx, sheet.yy, 142, 70, 38, 22), oval(sheet.xx, sheet.yy, 48, 66, 30, 18)], 8)
    solid(sheet, white, CHINA * 0.72, 5)
    solid(sheet, oval(sheet.xx, sheet.yy, 98, 44, 24, 15), BRASS * 0.94, 10)
    return sheet


def broken_plate() -> Sheet:
    sheet = Sheet(170, 126)
    xx, yy = sheet.xx, sheet.yy
    for x, y, size, side in ((62, 62, 50, 1), (126, 74, 38, -1)):
        off = np.hypot(xx - x, yy - y)
        shape = np.maximum(off - size, side * ((xx - x) * 0.8 - (yy - y) * 0.5) - size * 0.2 + 5 * np.sin(yy * 0.5))
        solid(sheet, shape, CHINA * 0.7, 6)
        sheet.put((shape < -3) & (np.abs(off - size * 0.62) < 1.5), CHINA[0] * 0.8)
        sheet.put((shape < -3) & (np.abs(off - size * 0.86) < 2) & (np.mod(np.arctan2(yy - y, xx - x) * 9, 2) < 1.2), RED[2])
    return sheet


def spill() -> Sheet:
    """What boiled over: from the hearth's foot out over the tiles and on under the plates. Set hard, dull: no pool."""
    wide, high = 440, 300
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    uneven = (noise(high, wide, 30, 6, 3) - 0.5) * 22
    parts = [capsule(xx, yy, 96, -10, 60, 70, 46, 38), capsule(xx, yy, 60, 70, 160, 160, 36, 42), capsule(xx, yy, 160, 160, 310, 180, 40, 50), capsule(xx, yy, 310, 180, 398, 258, 34, 18), capsule(xx, yy, 160, 160, 106, 262, 26, 15)]
    flow = union(parts, 12) + uneven
    dull = GREEN * np.array([0.66, 0.48, 0.5])
    wax(sheet, flow, dull, 6, height=4, steps=(0, 0.4, 0.88, 0.96))
    wax(sheet, flow + 14 + uneven * 0.6, dull * 1.16, 5, height=3, steps=(0, 0.42, 0.9, 0.97))
    # A slipper went through it once.
    u, v = (xx - 214) * 0.94 + (yy - 172) * 0.34, -(xx - 214) * 0.34 + (yy - 172) * 0.94
    sole = union([np.hypot((u - 10) / 1.75, v + 2) - 13, np.hypot((u + 30) / 1.2, v) - 10, capsule(u, v, 18, -2, 44, 8, 9, 2.5)], 3)
    sheet.times(sole < 0, 0.72)
    return sheet


def rug() -> Sheet:
    """The rag rug before the sink: red, braided round and round."""
    wide, high = 340, 130
    sheet = Sheet(wide, high)
    off = np.hypot((sheet.xx - wide / 2) / (wide / 2 - 3), (sheet.yy - high / 2) / (high / 2 - 3))
    turn = np.arctan2(sheet.yy - high / 2, sheet.xx - wide / 2)
    ring = np.floor(off * 6)
    colours = np.array([hx(shade) for shade in ("#8f3a2c", "#6e2225", "#7a4a2a", "#852c2a", "#5a2026", "#93602f")], float)
    here = off < 1 + 0.02 * np.sin(turn * 40)
    sheet.put(here, colours[np.clip(ring, 0, 5).astype(int)])
    strands = np.mod(turn * (ring + 1) * 7 + np.mod(off * 6, 1) * 2.4, 2 * np.pi) < 1.1
    sheet.times(here & strands, 0.76)
    sheet.times(here & (np.mod(off * 6, 1) > 0.88), 0.6)
    return sheet
