# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Under the wizard's table (content/rooms/castle/castle_table): the cloth that hangs down all round, he who sits at it,
the table's legs, what fell off it, and the hand that comes down for its spoon."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .floors import GOLD
from .kit import BRASS, INK, PAPER, RED, ROBE, ROBE_BY_CANDLE, SILVER, WOOD, Sheet, block, capsule, hx, moved, noise, oval, polygon, ramp, shades, solid, union
from .walker import FLESH
from .walls import HIGH

# A length of cloth goes on into itself.
WIDE = 512
LINEN = ramp("#24151a", "#3d2527", "#5b3a34", "#7d5645", "#a57c5b", "#cda679")
# How high over the floor its hem hangs (art pixels): the fire he sits by shines in under it.
GAP = 14


def _folds(xx: np.ndarray, yy: np.ndarray, wide: int) -> np.ndarray:
    """Linen hanging: folds that open toward the hem. From -1 to 1."""
    turn = xx / wide * 2 * np.pi
    down = yy / HIGH
    return np.sin(turn * 7 + 1.1 * np.sin(turn * 2 + 0.6)) * (0.35 + 0.5 * down) + np.sin(turn * 17 + 2.2 * np.sin(turn * 3)) * 0.3 * (1 - down * 0.5)


def _hem(xx: np.ndarray, wide: int) -> np.ndarray:
    """Where the cloth ends, down the sheet."""
    turn = xx / wide * 2 * np.pi
    return HIGH - GAP - 4 + 4.5 * np.sin(turn * 7 + 1.1 * np.sin(turn * 2 + 0.6))


def _linen(sheet: Sheet, here: np.ndarray, hem: np.ndarray, wide: int) -> None:
    """The cloth where `here`, lit through from behind and most at its foot, a red border sewn along its hem."""
    xx, yy = sheet.xx, sheet.yy
    up = hem - yy
    weave = noise(sheet.high, wide, 40, 301, 2, wraps=True) - 0.5
    light = _folds(xx, yy, wide) * 0.9 + 2.3 - np.clip(up, 0, 300) / 105 + weave * 0.9
    sheet.put(here, LINEN[np.clip(light + 0.7, 0, 5).astype(int)])
    dark = _folds(xx, yy, wide) < -0.35
    # The border: two bands and a row of diamonds between them, in red and gold thread.
    red, gold = RED[1:4], GOLD
    for low, high, colours in ((12, 17, red), (52, 57, red), (20, 22, gold), (47, 49, gold)):
        band = here & (up >= low) & (up < high)
        sheet.put(band, np.where(dark[..., None], colours[0], colours[1]))
    u, v = np.abs(np.mod(xx, 32) - 16) / 16, np.abs(up - 34.5) / 12
    motif = here & (np.abs(u + v - 0.8) < 0.17)
    sheet.put(motif, np.where(dark[..., None], RED[1], RED[2]))
    sheet.put(here & (u + v < 0.28), np.where(dark[..., None], gold[0], gold[2]))
    sheet.put(here & (up < 3), np.where(dark[..., None], LINEN[2], LINEN[5]))


# How far down the sheet the part of the cloth that sways begins.
SWAYS_FROM = 200


def cloth() -> Sheet:
    """A length of the cloth seen from under the table, down to where it sways, and behind that its shade and the
    firelight under its hem."""
    sheet = _cloth()
    xx, yy = sheet.xx, sheet.yy
    under = (yy >= SWAYS_FROM + 12) & (yy < _hem(xx, WIDE) + 2.5)
    sheet.put(under, LINEN[0])
    sheet.put(under & (yy > HIGH - GAP - 22), ramp("#1a0d0f", "#4a1f18")[(yy > HIGH - GAP - 12).astype(int)])
    return sheet


def swaying() -> Sheet:
    """The foot of that cloth alone, which sways about its first row (gameplay/feel/hanging_cloth.gd)."""
    whole = _cloth()
    hem = _hem(whole.xx, WIDE)
    sheet = Sheet(WIDE, HIGH - SWAYS_FROM)
    sheet.paste(whole, 0, -SWAYS_FROM)
    sheet.pixels[(whole.yy >= hem)[SWAYS_FROM:]] = 0
    return sheet


def _cloth() -> Sheet:
    sheet = Sheet(WIDE, HIGH)
    xx, yy = sheet.xx, sheet.yy
    glow = ramp("#1a0d0f", "#4a1f18", "#8a4424", "#c97a3a")
    under = np.clip((yy - (HIGH - GAP - 10)) / 6 + (noise(HIGH, WIDE, 60, 311, 2, wraps=True) - 0.5) * 2, 0, 3)
    sheet.put(np.ones_like(xx, bool), glow[under.astype(int)])
    hem = _hem(xx, WIDE)
    _linen(sheet, yy < hem, hem, WIDE)
    # Dark under the table's top.
    for least, by in ((132, 0.8), (74, 0.72), (30, 0.6)):
        sheet.times(yy < least + (noise(HIGH, WIDE, 40, 312, wraps=True) - 0.5) * 30, by)
    sheet.times((yy >= hem) & (yy < hem + 2.5), 0.4)
    return sheet


SITTER = (460, HIGH)


def sitter() -> Sheet:
    """He sits at the table: where his knees push the cloth aside one sees his robe, his chair's legs and the light of
    his hearth (his slippers are pieces of their own)."""
    wide = SITTER[0]
    sheet = Sheet(*SITTER)
    xx, yy = sheet.xx, sheet.yy
    middle = wide / 2
    off = np.abs(xx - middle)
    # The way in: a tent of cloth, high at his knees.
    way = off - 60 - np.clip(yy - 96, 0, 400) * 0.36 + 9 * np.sin(yy / 23)
    way = np.where(yy < 96, np.hypot(off, (yy - 96) * 1.4) - 60, way)
    glow = ramp("#1d0e10", "#3f1a17", "#7a3520", "#b9622e", "#e79a4c")
    fire = np.exp(-(((xx - middle) / 150) ** 2) - ((yy - 372) / 190) ** 2) * 5.4 + (noise(HIGH, wide, 34, 321, 2) - 0.5) * 1.3 - 0.7
    here = way < 0
    sheet.put(here, glow[np.clip(fire, 0, 4).astype(int)])
    # His chair behind him.
    for side in (-1, 1):
        leg = polygon(xx, yy, [(middle + side * 96, 150), (middle + side * 116, 150), (middle + side * 112, 372), (middle + side * 98, 372)])
        sheet.put(here & (leg < 0), WOOD[0])
        sheet.put(here & (leg < 0) & (leg > -3) & (side * (xx - middle) < 106), WOOD[2])
    # His robe over his knees, down to the floor.
    robe = polygon(xx, yy, [(middle - 74, 40), (middle + 74, 40), (middle + 84, 190), (middle + 92, 330), (middle + 60, 344), (middle + 30, 334), (middle, 346), (middle - 34, 335), (middle - 62, 345), (middle - 92, 328), (middle - 82, 190)])
    inside = here & (robe < 0)
    folds = np.sin((xx - middle) / (9 + yy / 40)) * 0.42 + np.sin((xx - middle) / 33 + 1.4) * 0.5
    # His lap, where the light from over the table's edge would lie.
    knees = 0.55 * np.exp(-(((yy - 104 - 10 * np.sin((xx - middle) / 30)) / 20) ** 2))
    sheet.put(here & (robe >= 0) & (robe < 2.4), INK)
    sheet.put(inside, shades(folds * 0.5 + 0.34 + knees - yy / 1500, ROBE_BY_CANDLE, (0.02, 0.36, 0.7, 1.0)))
    hem = inside & (robe > -12) & (yy > 300)
    sheet.put(hem, ROBE[2])
    sheet.put(inside & (np.abs(robe + 20) < 1.7) & (yy > 280) & (noise(HIGH, wide, 9, 322) > 0.4), BRASS[2])
    # Stars sewn on it, most of them gone.
    for x, y, r in ((-38, 214, 7), (46, 256, 6), (10, 176, 5)):
        dx, dy = xx - middle - x, yy - y
        star = np.hypot(dx, dy) - r + 2.6 * np.cos(np.arctan2(dy, dx) * 5)
        sheet.put(inside & (star < 0), BRASS[2])
    # The cloth, gathered up on either side of him.
    edge = (way >= 0) & (way < 34) & (yy < _hem(xx, wide) + 2)
    pleat = np.sin(way / 3.6 + yy / 60) * 0.7 + 2.9 - np.clip(300 - yy, 0, 300) / 130
    sheet.put(edge, LINEN[np.clip(pleat, 0, 5).astype(int)])
    sheet.put(edge & (np.abs(way - 8) < 2.4), RED[1])
    sheet.put(edge & (np.abs(way - 13) < 1.1), GOLD[1])
    sheet.put(np.abs(way) < 1.4, INK)
    sheet.times(edge & (way > 30), 0.7)
    for least, by in ((110, 0.78), (60, 0.66)):
        sheet.times(yy < least, by)
    return sheet


def slipper() -> Sheet:
    """One of his slippers from before: its toe curls up to a bell. It taps about its heel, the middle of its top."""
    sheet = Sheet(120, 130)
    xx, yy = (sheet.xx - 10) / 1.4 + 7, sheet.yy / 1.4
    x = 50.0
    sole = union([oval(xx, yy, x, 40, 33, 38), oval(xx, yy, x, 62, 27, 22)], 6)
    solid(sheet, sole + 0.0, WOOD * 0.8, 6)
    upper = union([oval(xx, yy, x, 34, 31, 35), oval(xx, yy, x, 58, 24, 20)], 6)
    solid(sheet, upper, RED, 22, (0.05, 0.42, 0.76, 0.95))
    toe = np.minimum(capsule(xx, yy, x, 74, x + 5, 60, 10, 7), capsule(xx, yy, x + 5, 60, x + 1, 50, 7, 4.5))
    solid(sheet, toe, RED * 1.08, 7)
    solid(sheet, np.hypot(xx - x, yy - 44) - 7.5, BRASS, 6)
    sheet.put((upper < -3) & (np.abs(np.abs(xx - x) - 21 + yy * 0.05) < 1.4) & (yy < 58), BRASS[2])
    sheet.outline()
    return sheet


def hanging(high: int = 272) -> Sheet:
    """The cloth at the table's ends, seen from above as it hangs: its folds, edge on."""
    wide = 64
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    _ribbon(sheet, xx - wide / 2, yy, 331)
    return sheet


def lip() -> Sheet:
    """The cloth along the near side, seen from above as it hangs."""
    sheet = Sheet(WIDE, 88)
    _ribbon(sheet, sheet.yy - 26, sheet.xx, 332)
    dice = np.random.default_rng(6)
    # Its fringe, down into the dark.
    for x in np.arange(5, WIDE, 9):
        long = 9 + dice.uniform(0, 9)
        thread = (np.abs(sheet.xx - x - np.sin(sheet.yy / 5) * 1.2) < 1.2) & (sheet.yy > 40) & (sheet.yy < 46 + long)
        sheet.put(thread & ~sheet.drawn(), LINEN[2])
    return sheet


def _ribbon(sheet: Sheet, across: np.ndarray, along: np.ndarray, seed: int) -> None:
    turn = along / 512 * 2 * np.pi
    sway = 9 * np.sin(turn * 7 + 1.1 * np.sin(turn * 2)) + 3 * np.sin(turn * 17)
    ribbon = np.abs(across - sway) - 13
    slope = np.cos(turn * 7 + 1.1 * np.sin(turn * 2))
    sheet.put(ribbon < 0, LINEN[np.clip(2.6 + slope * 1.3 - (across - sway) / 13 * 0.9, 1, 4).astype(int)])
    sheet.put((ribbon < 0) & (np.abs(across - sway - 5) < 1.6), RED[2])
    sheet.put((ribbon >= 0) & (ribbon < 2.2), INK)


def leg() -> Sheet:
    """A leg of the table: a lion's paw on a brass ball, turned as it goes up, and up there it is dark. Its foot's
    middle: 14 pixels over the last row."""
    wide, high = 148, 300
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    x, foot = wide / 2, high - 14.0
    oak = ramp("#1f1217", "#3b2125", "#613735", "#8b5641", "#b98052")
    solid(sheet, oval(xx, yy, x, foot - 12, 40, 22), BRASS * 0.9, 12)
    column = np.interp(yy, [0, 60, 66, 84, 90, 130, 168, 196, 206, 220, 232, 262], [25, 25, 33, 33, 22, 30, 41, 26, 31, 31, 40, 44])
    shaft = np.maximum(np.abs(xx - x) - column, yy - 262)
    light = 1.06 - ((xx - x + column * 0.42) / (column * 1.3)) ** 2 * 1.35
    inside = shaft < 0
    sheet.put(inside, shades(light + (noise(high, wide, 16, 341, 2) - 0.5) * 0.24, oak, (0.12, 0.48, 0.78, 1.0)))
    for y in (62, 86, 200, 224):
        sheet.put(inside & (np.abs(yy - y - (xx - x) ** 2 / -260) < 1.6), INK)
    sheet.put(inside & (np.abs(yy - 75 + (xx - x) ** 2 / 260) < 3), BRASS[2])
    # The paw's toes over the ball.
    toes = [capsule(xx, yy, x + side * 12, 246, x + side * 25, foot - 16, 13, 11) for side in (-1.7, -0.58, 0.58, 1.7)]
    for toe in toes:
        solid(sheet, toe, oak, 9, (0.05, 0.4, 0.72, 0.95))
    for side in (-1.7, -0.58, 0.58, 1.7):
        solid(sheet, capsule(xx, yy, x + side * 25, foot - 10, x + side * 26, foot - 3, 4, 2), PAPER * 0.86, 3)
    # Somebody whittled a mark in it once.
    for dx in (-8, -2, 4):
        sheet.put(inside & (np.abs(xx - x - dx) < 1.1) & (yy > 142) & (yy < 158), oak[0])
    sheet.outline()
    # Up into the dark: in steps, then in single pixels.
    for least, by in ((96, 0.78), (60, 0.62), (34, 0.5)):
        sheet.times(yy < least + 3 * np.sin(xx / 7), by)
    grid = np.mod(xx, 2) * 2 + np.mod(yy + xx, 2)
    sheet.clear(yy < 6 + grid * 7)
    return sheet


def apple() -> Sheet:
    """An apple he ate and dropped, as high as you. Its foot's middle: 12 pixels over the last row."""
    sheet = Sheet(128, 150)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 64.0, 138.0
    skin = union([oval(xx, yy, x - 18, foot - 98, 30, 17), oval(xx, yy, x + 18, foot - 98, 30, 17)], 6)
    base = union([oval(xx, yy, x - 15, foot - 14, 27, 14), oval(xx, yy, x + 15, foot - 14, 27, 14)], 6)
    core = np.abs(xx - x) - np.interp(yy, [foot - 104, foot - 82, foot - 56, foot - 30, foot - 10], [34, 21, 15, 21, 34])
    core = np.maximum(core, np.maximum(foot - 100 - yy, yy - foot + 12))
    flesh = ramp("#6d4a30", "#a07848", "#cfa766", "#ecd08f", "#fbeab8")
    solid(sheet, core, flesh, 14, (0.1, 0.42, 0.76, 0.95))
    for side in (-1, 1):
        for y in (foot - 78, foot - 56, foot - 36):
            bite = np.hypot(xx - x - side * 30, yy - y) - 13
            sheet.put((np.abs(bite - 2) < 1.2) & (core < -1), flesh[1])
    for dx, dy in ((-3, -62), (5, -50)):
        solid(sheet, oval(xx, yy, x + dx, foot + dy, 3.2, 6), WOOD, 3)
    for part in (skin, base):
        solid(sheet, part, RED, 13, (0.0, 0.36, 0.7, 0.93))
    solid(sheet, capsule(xx, yy, x + 2, foot - 108, x + 12, foot - 130, 3.5, 5), WOOD, 4)
    sheet.outline()
    return sheet


def cork() -> Sheet:
    """A wine cork, on end. Its foot's middle: 12 pixels over the last row."""
    sheet = Sheet(92, 116)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 46.0, 104.0
    tan = ramp("#4a2c20", "#7a4e33", "#a97a4c", "#cfa36a", "#ecc88e")
    side = np.maximum(np.abs(xx - x) - 32, np.maximum(foot - 82 - yy, yy - foot + 8 + ((xx - x) / 32) ** 2 * 8 - 8))
    light = 1.02 - ((xx - x + 14) / 42) ** 2 * 1.2
    sheet.put(side < 0, shades(light + (noise(116, 92, 9, 351) - 0.5) * 0.3, tan, (0.1, 0.45, 0.8, 1.1)))
    pits = noise(116, 92, 6, 352)
    sheet.put((side < -2) & (pits > 0.72), tan[0])
    stain = (side < 0) & (yy > foot - 26 + 5 * np.sin(xx / 6))
    sheet.put(stain, shades(light, RED * 0.8, (0.1, 0.5, 0.9, 1.2)))
    solid(sheet, oval(xx, yy, x, foot - 82, 32, 10), tan * 1.04, 5)
    sheet.outline()
    return sheet


def rug() -> Sheet:
    """The carpet he had his table set on: deep red, bordered in gold, the same from either end."""
    wide, high = 1360, 416
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    across, down = np.abs(xx - wide / 2 + 0.5), np.abs(yy - high / 2 + 0.5)
    edge = np.minimum(wide / 2 - across, high / 2 - down)
    red = ramp("#48161c", "#5a1c21", "#6b2326", "#7d2d2b")
    pile = noise(high, wide, 5, 361)
    tone = 1.1 + (pile - 0.5) * 1.5 + (noise(high, wide, 90, 362, 2) - 0.5) * 2.6
    fringe = (wide / 2 - across) < 22
    sheet.put(~fringe, red[np.clip(tone, 0, 3).astype(int)])
    edge = np.where(fringe, 0, np.minimum(wide / 2 - 22 - across, high / 2 - down))
    night = ramp("#1d1222", "#281a30")
    sheet.put((edge > 22) & (edge < 62), night[(pile > 0.5).astype(int)])
    frayed = noise(high, wide, 6, 363)
    for low, top, colour, least in ((12, 19, GOLD[1], 0.28), (12, 14, GOLD[2], 0.42), (62, 68, GOLD[1], 0.28), (74, 77, GOLD[0], 0.4)):
        sheet.put((edge >= low) & (edge < top) & (frayed > least), colour)
    # Moons and stars go round in the border.
    along = np.where(high / 2 - down < wide / 2 - 22 - across, across, down)
    u, v = np.mod(along, 68) - 34, edge - 42
    star = np.hypot(u, v) - 8 + 4 * np.cos(np.arctan2(v, u) * 4)
    sheet.put((edge > 22) & (edge < 62) & (star < 0) & (frayed > 0.25), GOLD[1])
    # Its middle: a great sun, trodden pale.
    dx, dy = xx - wide / 2 + 0.5, (yy - high / 2 + 0.5) * 1.35
    off, turn = np.hypot(dx, dy), np.arctan2(dy, dx)
    field = edge > 80
    for shape, colour in ((np.abs(off - 122 - 16 * np.cos(turn * 12)) - 4, GOLD[1]), (np.abs(off - 78) - 3, GOLD[0]), (off - 40 + 5 * np.cos(turn * 8), GOLD[1])):
        sheet.put(field & (shape < 0) & (frayed > 0.25), colour)
    diamonds = np.abs(np.mod(across, 120) - 60) / 60 + down / 100
    sheet.put(field & (off > 190) & (np.abs(diamonds - 0.86) < 0.05) & (frayed > 0.25), GOLD[0])
    worn = noise(high, wide, 70, 364, 3)
    sheet.times((worn > 0.66) & ~fringe, 1.14)
    sheet.put((worn > 0.72) & (edge > 10) & (np.mod(yy, 5) < 1), hx("#4a2523"))
    thread = fringe & (np.mod(yy, 8) < 4) & (wide / 2 - across > 6 + noise(high, wide, 12, 365) * 14)
    sheet.put(thread, GOLD[1])
    return sheet


def napkin() -> Sheet:
    """His napkin where it slid off his knee: folded once across, a corner turned back."""
    sheet = Sheet(270, 210)
    xx, yy = sheet.xx, sheet.yy
    under = polygon(xx, yy, [(22, 74), (146, 20), (248, 104), (120, 190)])
    over = polygon(xx, yy, [(22, 74), (146, 20), (196, 62), (92, 142)])
    cloth = LINEN[1:] * np.array([0.92, 0.9, 0.92])
    weave = np.mod(np.floor(xx / 2) + np.floor(yy / 2), 2) * 0.12
    for shape, tone in ((under, 0.3), (over, 0.62)):
        inside = shape < 0
        crease = 0.24 * np.sin((xx + yy * 0.4) / 19)
        sheet.times(moved(inside, 3, 5) & ~inside, 0.6)
        sheet.put(inside, shades(tone + crease + weave, cloth, (0.0, 0.3, 0.62, 1.0)))
        sheet.put(inside & (np.abs(shape + 11) < 2.2), RED[2])
        sheet.put(inside & (np.abs(shape + 17) < 1), RED[1])
        sheet.put(inside & (shape > -3) & (np.mod(xx + yy, 5) < 2), cloth[0])
        sheet.put(nd.binary_dilation(inside) & ~inside, INK)
    return sheet


# ---- His hand (gameplay/feel/reaching_hand.gd has the same places)

HAND_CELL = (760, 280)


def hand() -> Sheet:
    """His right hand and sleeve from above, reaching down the sheet, in parts on one sheet. First the sleeve and palm
    (the palm's middle: (140, 190)); then its four fingers and the thumb, each pointing down from its knuckle (18
    pixels from its cell's top, its middle), in cells 60 wide from 300 on; then the shade of all of it."""
    whole = Sheet(*HAND_CELL)
    whole.paste(_palm(), 0, 0)
    for i, (long, thick) in enumerate(FINGERS):
        whole.paste(_finger(long, thick, 71 + i), 300 + i * 60, 0)
    return whole


# Each finger's length and half its thickness (art pixels): the first by the thumb, the little one last; the thumb.
FINGERS = ((92, 14), (104, 14.5), (96, 14), (74, 12), (70, 16))
SKIN = ramp("#4a2624", "#7c4836", "#ac7354", "#d4a07a", "#f0cba0")


def _palm() -> Sheet:
    sheet = Sheet(280, 280)
    xx, yy = sheet.xx, sheet.yy
    x = 140.0
    back = union([oval(xx, yy, x, 190, 54, 44), oval(xx, yy, x, 156, 38, 40), oval(xx, yy, x - 32, 212, 20, 20), oval(xx, yy, x + 30, 212, 22, 20)], 8)
    solid(sheet, back, SKIN, 24, (0.05, 0.42, 0.78, 0.96))
    for dx, bend in ((-22, 4), (0, 0), (20, -4)):
        vein = np.abs(xx - x - dx - bend * np.sin(yy / 22)) < 1.5
        sheet.put(vein & (back < -9) & (yy > 156) & (yy < 206), SKIN[2])
    # His four knuckles, each a hill with creases over it, and the bones that run up from them.
    for dx, dy, wide in ((-37, 27, 14), (-13, 36, 14.5), (13, 34, 14), (35, 23, 12)):
        for k in range(26):
            at = 190 + dy - 18 - k * 1.4
            sheet.put((np.hypot(xx - x - dx * (1 - k / 60), yy - at) < 2.0) & (back < -7), SKIN[3])
        hill = oval(xx, yy, x + dx, 190 + dy - 6, wide * 0.72, 9)
        sheet.put((hill < 0) & (hill > -3) & (yy > 190 + dy - 5) & (np.abs(xx - x - dx) < wide * 0.5) & (back < -2), SKIN[1])
        sheet.put((hill < -3) & (yy < 190 + dy - 2) & (back < -1), SKIN[3])
        sheet.put((oval(xx, yy, x + dx - 2, 190 + dy - 9, wide * 0.4, 4) < 0) & (back < -1), SKIN[4])
        for k in (-3, 1):
            sheet.put((np.abs(yy - 190 - dy + 6 - k - (xx - x - dx) ** 2 / 50) < 0.8) & (np.abs(xx - x - dx) < wide * 0.44) & (back < -2), SKIN[1])
    # Spots of age, and the ink he never gets off.
    for dx, y, r in ((-26, 176, 3), (6, 168, 2.4), (28, 184, 3.2), (-6, 186, 2)):
        sheet.put((np.hypot(xx - x - dx, (yy - y) * 1.3) < r) & (back < -6), SKIN[1])
    stain = noise(280, 280, 7, 383)
    sheet.put((oval(xx, yy, x - 40, 196, 11, 13) < (stain - 0.5) * 12) & (back < -2), hx("#2b2140"))
    # His cuff and sleeve, up under the cloth.
    sleeve = polygon(xx, yy, [(x - 74, -10), (x + 74, -10), (x + 70, 90), (x + 62, 138), (x + 24, 150), (x - 20, 146), (x - 62, 134), (x - 70, 80)])
    inside = sleeve < 0
    folds = np.sin((yy + (xx - x) * 0.25) / 11 + 0.9 * np.sin((xx - x) / 26)) * 0.52 + 0.42 - ((xx - x) / 80) ** 2 * 0.5 - (xx - x) / 260
    sheet.put((sleeve >= 0) & (sleeve < 2.2), INK)
    sheet.put(inside, shades(folds, ROBE_BY_CANDLE, (0.04, 0.36, 0.68, 0.95)))
    sheet.put(inside & (sleeve > -9) & (yy > 100), ROBE[3])
    sheet.put(inside & (np.abs(sleeve + 13) < 1.7) & (yy > 96) & (noise(280, 280, 9, 381) > 0.36), BRASS[2])
    # Stars sewn on it, as on all he wears.
    for sx, sy, r in ((x - 30, 62, 8), (x + 34, 88, 6.5), (x + 6, 30, 6)):
        turn = np.arctan2(yy - sy, xx - sx)
        sheet.put(inside & (np.hypot(xx - sx, yy - sy) < r * (0.72 + 0.34 * np.cos(turn * 5 + np.pi / 2))), BRASS[2])
    return sheet


def _finger(long: float, thick: float, seed: int) -> Sheet:
    sheet = Sheet(60, 160)
    xx, yy = sheet.xx, sheet.yy
    x = 30.0
    bone = union([capsule(xx, yy, x, 18, x, 18 + long * 0.5, thick, thick * 0.92), capsule(xx, yy, x, 18 + long * 0.5, x, 18 + long - thick, thick * 0.98, thick * 0.84)], 3)
    solid(sheet, bone, SKIN, 11, (0.05, 0.42, 0.78, 0.96))
    for share in (0.42, 0.72):
        y = 18 + long * share
        for k in (-3, 0, 3):
            sheet.put((np.abs(yy - y - k - (xx - x) ** 2 / 60) < 0.8) & (np.abs(xx - x) < thick * 0.55), SKIN[1])
        sheet.put((oval(xx, yy, x - 2, y - 6, thick * 0.42, 4) < 0), SKIN[4] * 0.96)
    nail = oval(xx, yy, x, 18 + long - thick * 0.95, thick * 0.6, thick * 0.8)
    sheet.put(nail < 1.6, SKIN[1])
    sheet.put(nail < 0, hx("#f3d9b8"))
    sheet.put((nail < 0) & (yy > 18 + long - thick * 0.58), hx("#fff3dc"))
    sheet.put((nail < 0) & (yy < 18 + long - thick * 1.42), hx("#d9a988"))
    # Ink, from four hundred years of writing.
    if seed in (71, 72):
        sheet.put((bone < -2) & (oval(xx, yy, x + 5, 18 + long * 0.86, 6, 9) < 0) & (nail > 1), hx("#2b2140"))
    return sheet


def hand_shade() -> Sheet:
    """The hand's shade on the floor, flat black: the palm's middle where the hand's is."""
    sheet = Sheet(280, 340)
    xx, yy = sheet.xx, sheet.yy
    x = 140.0
    parts = [oval(xx, yy, x, 186, 56, 50), polygon(xx, yy, [(x - 72, -10), (x + 72, -10), (x + 62, 140), (x - 62, 140)])]
    for (long, thick), (dx, dy, turn) in zip(FINGERS, KNUCKLES):
        parts.append(capsule(xx, yy, x + dx, 190 + dy, x + dx + np.sin(-turn) * (long - 14), 190 + dy + np.cos(turn) * (long - 14), thick, thick * 0.84))
    sheet.put(np.min(parts, axis=0) < 0, hx("#080408"))
    return sheet


# Each finger's knuckle from the palm's middle (art pixels) and how it is turned at rest (radians, clockwise from down).
KNUCKLES = ((-38, 26, 0.16), (-13, 36, 0.04), (13, 34, -0.07), (36, 22, -0.2), (-46, -8, 0.78))


def spoon() -> Sheet:
    """The spoon he feels about for: silver, as long as two of you, his crest on it."""
    sheet = Sheet(260, 84)
    xx, yy = sheet.xx, sheet.yy
    y = 42.0
    solid(sheet, union([oval(xx, yy, 52, y, 42, 27), capsule(xx, yy, 86, y, 224, y, 5, 8)], 4), SILVER * 0.94, 7)
    bowl = oval(xx, yy, 50, y, 33, 19)
    sheet.put(bowl < 0, SILVER[1])
    sheet.put((bowl < 0) & (oval(xx, yy, 56, y + 6, 26, 12) < 0), SILVER[2])
    sheet.put((bowl < 0) & (oval(xx, yy, 38, y - 6, 9, 4) < 0), SILVER[4])
    star = np.hypot(xx - 224, yy - y) - 4 + 2 * np.cos(np.arctan2(yy - y, xx - 224) * 5)
    sheet.put(star < 0, SILVER[1])
    return sheet


def pieces(lying: str, wall: str, props: str, art: str) -> dict[str, tuple]:
    """This room's files (see `bake.pieces`)."""
    return {
        f"{lying}/table_rug@2x.png": (rug, "a great deep red carpet with a gold sun and a border of stars, worn"),
        f"{lying}/napkin@2x.png": (napkin, "a crumpled linen napkin with a red border and a wine stain"),
        f"{lying}/table_spoon@2x.png": (spoon, "a big silver spoon with a star on its handle"),
        f"{wall}/cloth@2x.png": (cloth, "a length of linen tablecloth hanging in folds with a red and gold border, firelight under its hem"),
        f"{wall}/cloth_foot@2x.png": (swaying, "the foot of a hanging linen tablecloth with a red and gold border"),
        f"{wall}/cloth_side@2x.png": (hanging, "a hanging cloth's folds seen from above, running down"),
        f"{wall}/cloth_lip@2x.png": (lip, "a hanging cloth's folds and fringe seen from above, running across"),
        f"{wall}/sitter@2x.png": (sitter, "a seated wizard's robe and chair where the tablecloth is pushed aside, his hearth behind him"),
        f"{wall}/sitter_slipper@2x.png": (slipper, "a red slipper seen from before, its toe curled up to a bell"),
        f"{props}/castle_table_leg/leg@2x.png": (leg, "a table's huge turned oak leg on a lion's paw, its top lost in the dark"),
        f"{props}/castle_apple/apple@2x.png": (apple, "a huge apple core, red skin left at both ends"),
        f"{props}/castle_cork/cork@2x.png": (cork, "a huge wine cork on end, its foot stained red"),
        f"{art}/hand@2x.png": (hand, "an old wizard's hand and sleeve from above in parts: palm and sleeve, four fingers, a thumb"),
        f"{art}/hand_shade@2x.png": (hand_shade, "a reaching hand's flat black shadow"),
    }
