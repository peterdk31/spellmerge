# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The wizard's library (content/rooms/castle/castle_library): the wall of books, the cases that make its lanes, what fell
out of them, the lamps he reads by, and the cat on the top shelf."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .floors import DUST
from .kit import BOTTLE, BRASS, GREEN, INK, IVORY, MOON, PAPER, RED, ROBE, WOOD, Sheet, block, capsule, chance, hx, noise, oval, polygon, ramp, shades, solid, union
from .walls import HIGH

WIDE = 512
OAK = ramp("#1c1016", "#33201f", "#54342c", "#7a5038", "#a5734a")
# The books' leathers, dull enough that a shot shows before them.
LEATHERS = tuple(np.asarray(colours, float) * by for colours, by in ((RED, 0.72), (BOTTLE, 0.7), (ROBE, 1.05), (WOOD, 0.8), (BRASS, 0.52), (RED, 0.5), (ramp("#1b1d2c", "#283049", "#3a4766", "#536286", "#7c8bab"), 0.8)))
# The wall's shelves: where each board lies (art pixels down).
BOARDS = (214, 352)


def parquet() -> Sheet:
    """The library's floor: oak blocks laid in a herringbone, worn, a few of them sunk."""
    wide = 512
    sheet = Sheet(wide, wide)
    xx, yy = sheet.xx, sheet.yy
    # Blocks four times as long as they are wide, on a grid of 32: it goes on into itself every 256.
    unit = 32
    column, row = np.floor(xx / unit), np.floor(yy / unit)
    step = np.mod(column - row, 8)
    lies = step < 4
    along = np.where(lies, np.mod(xx, unit) + step * unit, np.mod(yy, unit) + (7 - step) * unit)
    across = np.where(lies, np.mod(yy, unit), np.mod(xx, unit))
    first = np.where(lies, np.mod(column - step, 16), column)
    second = np.where(lies, row, np.mod(row - (7 - step), 16))
    one = chance(first, second, lies.astype(float) * 3)
    oak = ramp("#2a1a1c", "#332021", "#3d2726", "#48302b")
    grain = np.where(lies, noise(wide, wide, 10, 401, wraps=True), noise(wide, wide, 10, 402).T)
    sheet.put(np.ones_like(lies), oak[np.clip(one * 2.4 + grain * 1.5 - 0.2, 0, 3).astype(int)])
    edge = np.minimum(np.minimum(across, unit - across), np.minimum(along, unit * 4 - along))
    sheet.times((across >= 2) & (across < 3.2), 1.18)
    sheet.put(np.minimum(across, along) < 1.6, hx("#170e12"))
    sheet.put((one > 0.93) & (edge > 5) & (edge < 6.4), hx("#1c1115"))
    return sheet


def _row(sheet: Sheet, x0: float, x1: float, floor: float, least: float, most: float, seed: int, wraps: bool = False) -> None:
    """Books on a board at `floor`, from x0 to x1: some lean, some lie in a pile, here and there a gap."""
    dice = np.random.default_rng(seed)
    x = x0
    while x < x1 - 8:
        room = x1 - x
        kind = dice.random()
        if kind < 0.1 and room > 64:
            # A pile, lying down.
            wide, y = min(room, dice.uniform(58, 80)), floor
            for _ in range(int(dice.integers(2, 5))):
                high = dice.uniform(11, 19)
                long = wide - dice.uniform(2, 14)
                _spine(sheet, x + wide / 2 - long / 2, y - high, long, high, dice, lying=True)
                y -= high
            x += wide + 2
            continue
        if kind < 0.17 and room > 40:
            x += dice.uniform(12, 26)
            continue
        wide = dice.uniform(15, 34)
        if room - wide < 10:
            wide = room
        _spine(sheet, x, floor - dice.uniform(least, most), wide, 0, dice, foot=floor)
        x += wide


def _spine(sheet: Sheet, x: float, y: float, wide: float, high: float, dice: np.random.Generator, foot: float | None = None, lying: bool = False) -> None:
    xx, yy = sheet.xx, sheet.yy
    high = high if foot is None else foot - y
    colours = LEATHERS[int(dice.integers(len(LEATHERS)))]
    here = (xx >= x) & (xx < x + wide) & (yy >= y) & (yy < y + high)
    along, across = ((xx - x) / wide, (yy - y) / high) if not lying else ((yy - y) / high, (xx - x) / wide)
    light = 1.1 - ((along - 0.34) * 1.75) ** 2
    sheet.put(here, shades(light, colours, (0.16, 0.5, 0.86, 1.4), 0))
    ends = (xx < x + 1.4) | (yy < y + 1.4)
    sheet.put(here & ends, INK)
    for band in (0.12, 0.2, 0.8):
        if dice.random() < 0.7:
            sheet.put(here & (np.abs(across - band) * (wide if lying else high) < 1.3) & ~ends, BRASS[2] * 0.82)
    if dice.random() < 0.3:
        sheet.put(here & (np.hypot((along - 0.5) * (high if lying else wide), (across - 0.5) * (wide if lying else high)) < 4.4), BRASS[2] * 0.82)


def _boards(sheet: Sheet, y: float, thick: float, x0: float, x1: float) -> None:
    xx, yy = sheet.xx, sheet.yy
    board = (yy >= y) & (yy < y + thick) & (xx >= x0) & (xx < x1)
    sheet.put(board, OAK[np.select([yy < y + 3, yy < y + thick - 4], [4, 2], 1)])
    sheet.times(board & (nd.gaussian_filter1d(noise(sheet.high, sheet.wide, 3, 411, wraps=True), 9, axis=1, mode="wrap") > 0.53), 0.86)
    sheet.put(board & (yy >= y + thick - 1.4), INK)


def parquet_row() -> Sheet:
    """The upper half of a piece of it, for a room's last row: it goes on from the piece over it."""
    whole = parquet()
    half = Sheet(whole.wide, whole.high // 2)
    half.paste(whole, 0, 0)
    return half


def shelves() -> Sheet:
    """A length of the wall: books as high as three of you, a board, more books, and it goes on up into the dark."""
    sheet = Sheet(WIDE, HIGH)
    xx, yy = sheet.xx, sheet.yy
    sheet.put(np.ones_like(xx, bool), hx("#130b10"))
    _row(sheet, 14, WIDE - 14, BOARDS[0], 84, 128, 421)
    _row(sheet, 14, WIDE - 14, BOARDS[1], 78, 114, 422)
    for y in BOARDS:
        _boards(sheet, y, 16, 0, WIDE)
        sheet.times((yy >= y + 16) & (yy < y + 28), 0.45)
    # Its posts, half of one at either end, and the foot.
    post = np.minimum(xx, WIDE - 1 - xx) < 14
    sheet.put(post, OAK[np.where(np.minimum(xx, WIDE - 1 - xx) > 11, 1, np.where(xx < 40, 3, 2))])
    sheet.put(np.abs(np.minimum(xx, WIDE - 1 - xx) - 14) < 1, INK)
    foot = yy >= BOARDS[1] + 16
    sheet.put(foot, OAK[np.where(yy > HIGH - 5, 0, 1)])
    for least, by in ((92, 0.86), (40, 0.74)):
        sheet.times(yy < least + (noise(HIGH, WIDE, 34, 423, wraps=True) - 0.5) * 24, by)
    return sheet


NOOK = (380, 134)


def nook() -> Sheet:
    """Where the books were pushed out for the cat: its cushion on the top shelf. Laid with its foot on the board."""
    wide, high = NOOK
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    sheet.put(yy < high - 16, ramp("#170d12", "#21131a", "#2b1a1f")[np.clip(noise(high, wide, 40, 431, 2) * 3.4 - 0.2 + yy / 160, 0, 2).astype(int)])
    _boards(sheet, high - 16, 16, 0, wide)
    # The books either side lean away.
    for x, lean, colours in ((16, 0.1, LEATHERS[0]), (wide - 18, -0.12, LEATHERS[1])):
        solid(sheet, block(sheet, x, high - 64, 26, 96, lean)[0], colours, 6)
    cushion = union([oval(xx, yy, wide / 2, high - 30, 142, 15), block(sheet, wide / 2, high - 26, 262, 18)[0]], 7)
    solid(sheet, cushion, RED * 0.8, 12)
    for x in (54, wide - 54):
        solid(sheet, capsule(xx, yy, x, high - 22, x + (8 if x > 100 else -8), high - 6, 4, 6), BRASS * 0.9, 4)
    return sheet


FUR = ramp("#1f1512", "#5a3018", "#9a5524", "#cf8038", "#f0b468")
CREAM = ramp("#7a5a48", "#b39272", "#ddc29a", "#f4e4c4")


def cat() -> Sheet:
    """His cat, asleep on its side, curled, its chin on its paws. Its foot: the last row."""
    sheet = Sheet(300, 122)
    xx, yy = sheet.xx, sheet.yy
    foot = 120.0
    body = union([oval(xx, yy, 170, 72, 98, 47), oval(xx, yy, 226, 78, 54, 42), capsule(xx, yy, 110, 96, 250, 106, 14, 13)], 10)
    body = np.maximum(body, yy - foot)
    solid(sheet, body, FUR, 40, (-0.05, 0.34, 0.68, 0.93))
    # Stripes, thinner toward its belly.
    for i, x in enumerate((128, 152, 176, 200, 224, 246)):
        stripe = np.abs(xx - x - 10 * np.sin((yy - 20) / 26)) - 4.4 * np.clip(1 - (yy - 28) / 50, 0, 1)
        sheet.put((stripe < 0) & (body < -3), FUR[1])
    solid(sheet, np.maximum(capsule(xx, yy, 222, 108, 178, 111, 12, 9), yy - foot), FUR, 8)
    # Its head, on its paws.
    for side in (-1, 1):
        solid(sheet, np.maximum(capsule(xx, yy, 104 + side * 17, 106, 62 + side * 17, 112, 9, 9), yy - foot), CREAM, 7)
    head = union([oval(xx, yy, 72, 74, 42, 34), oval(xx, yy, 72, 86, 34, 22)], 6)
    solid(sheet, head, FUR, 20, (-0.05, 0.34, 0.7, 0.94))
    muzzle = union([oval(xx, yy, 62, 90, 13, 10), oval(xx, yy, 82, 90, 13, 10)], 4)
    solid(sheet, muzzle, CREAM, 8, lined=False)
    for x in (58, 72, 86):
        sheet.put((np.abs(xx - x) < 2.4 - (yy - 42) / 18) & (yy > 42) & (yy < 60), FUR[1])
    for side in (-1, 1):
        lid = np.abs(yy - 77 - ((xx - 72 - side * 18) / 11) ** 2 * -5 - 3) < 1.4
        sheet.put(lid & (np.abs(xx - 72 - side * 18) < 11), INK)
        for k in (-1, 0, 1):
            whisker = np.abs(yy - 91 - k * 4 - side * (xx - 72) * 0.06 * k) < 0.8
            sheet.put(whisker & (side * (xx - 72) > 16) & (side * (xx - 72) < 50), CREAM[2])
    sheet.put(oval(xx, yy, 72, 84, 5, 3.6) < 0, hx("#a8524a"))
    sheet.put((np.abs(xx - 72) < 0.8) & (yy > 86) & (yy < 92), INK)
    return sheet


def ear() -> Sheet:
    """One of its ears; it turns about its foot, the middle of its last row."""
    sheet = Sheet(40, 40)
    xx, yy = sheet.xx, sheet.yy
    solid(sheet, polygon(xx, yy, [(5, 38), (12, 6), (20, 3), (35, 38)]), FUR, 7)
    sheet.put(polygon(xx, yy, [(13, 38), (17, 15), (27, 38)]) < 0, hx("#8a4a3c"))
    return sheet


TAIL_LINKS, TAIL_LINK = 7, 26


def tail() -> Sheet:
    """Its tail in links, each hung from the one before (gameplay/feel/sleeping_cat.gd): cells 40 wide, a link's top
    its joint. Thick at first, ringed, its tip cream."""
    whole = Sheet(40 * TAIL_LINKS, 48)
    for i in range(TAIL_LINKS):
        cell = Sheet(40, 48)
        thick = 11.5 + 1.6 * np.sin(i / (TAIL_LINKS - 1) * np.pi) + (1.5 if i == TAIL_LINKS - 1 else 0)
        colours = CREAM if i == TAIL_LINKS - 1 else (FUR * (0.62 if i % 2 else 1.0))
        shape = capsule(cell.xx, cell.yy, 20, 12, 20, 12 + TAIL_LINK * (0.7 if i == TAIL_LINKS - 1 else 1), thick, thick)
        light = 1.05 - ((cell.xx - 20 + 4) / 15) ** 2
        cell.put(shape < 0, shades(light, colours, (0.1, 0.45, 0.72, 0.98)[: len(colours) - 1], 0))
        side = (shape < 2) & (shape >= 0) & (cell.yy >= 12)
        cell.put(side, INK)
        whole.paste(cell, i * 40, 0)
    return whole


def moonlit() -> Sheet:
    """The library's one window, tall and narrow between the cases, a desk's candle's worth of moon in it."""
    wide = 210
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    middle = wide / 2
    off = np.abs(xx - middle)
    hole = np.where(yy > 104, off - 62, np.hypot(off * (1 + np.clip(104 - yy, 0, 104) / 190), yy - 104) - 62)
    hole = np.maximum(hole, yy - 306)
    warm = ramp("#1f141b", "#36262c", "#523c40", "#75594f", "#a07d64")
    solid(sheet, np.maximum(hole - 22, -hole), warm, 10)
    pane = hole < 0
    cloud = noise(HIGH, wide, 60, 441, 3)
    sheet.put(pane, MOON[np.clip((cloud * 3.2 + 0.1).astype(int), 0, 2)] * 0.86)
    moon = np.hypot(xx - 124, yy - 116) - 24
    sheet.put(pane & (moon < 0) & (np.hypot(xx - 112, yy - 110) > 22), MOON[4])
    sheet.put(pane & ((np.abs(off - 21) < 1.8) | (np.mod(yy - 104, 42) < 3.2)), INK)
    solid(sheet, block(sheet, middle, 318, 190, 22)[0], warm, 6)
    # Papers on its sill, and a dead plant.
    solid(sheet, block(sheet, middle - 40, 301, 58, 12, -0.03)[0], PAPER * 0.72, 3)
    solid(sheet, polygon(xx, yy, [(130, 278), (166, 278), (160, 308), (136, 308)]), RED * 0.74, 6)
    for x, y in ((136, 226), (152, 216), (166, 236), (124, 246)):
        sheet.put(capsule(xx, yy, 148, 278, x, y, 1.8, 1.4) < 0, WOOD[2])
        sheet.put(oval(xx, yy, x + 3, y + 6, 7, 3.4) < 0, WOOD[3])
    below = (yy > 329) & (off < 88)
    sheet.put(below, warm[np.where(yy < 334, 0, 1)])
    sheet.put(below & (np.abs(off - 70) < 1.4), warm[0])
    return sheet


def ladder() -> Sheet:
    """The library's ladder on its rail, up past the top shelf."""
    sheet = Sheet(112, HIGH)
    xx, yy = sheet.xx, sheet.yy
    for y in range(24, HIGH - 20, 42):
        solid(sheet, capsule(xx, yy, 24, y, 88, y, 4.5, 4.5), OAK * 1.12, 4)
    for side in (-1, 1):
        solid(sheet, capsule(xx, yy, 56 + side * 32, -20, 56 + side * 38, HIGH - 14, 6.5, 7), OAK * 1.2, 6)
        solid(sheet, np.hypot(xx - 56 - side * 38, yy - HIGH + 10) - 7, BRASS * 0.8, 5)
    return sheet


# ---- What makes its lanes


def case(seed: int) -> Sheet:
    """A low bookcase that runs away from you, seen from its end and over: its top, and the books in its near side. Its
    foot's middle: 10 pixels over the last row."""
    wide, long, high = CASE
    sheet = Sheet(wide + 12, long + high + 14)
    xx, yy = sheet.xx, sheet.yy
    x0, x1 = 6.0, 6.0 + wide
    foot = sheet.high - 10.0
    top = (xx >= x0) & (xx < x1) & (yy >= foot - high - long) & (yy < foot - high)
    grain = nd.gaussian_filter1d(noise(sheet.high, sheet.wide, 3, 451 + seed), 11, axis=0)
    sheet.put(top, OAK[np.clip(2.5 + (grain - 0.5) * 8, 1, 3).astype(int)])
    edge = np.minimum(np.minimum(xx - x0, x1 - 1 - xx), np.minimum(yy - foot + high + long, foot - high - 1 - yy))
    sheet.put(top & (edge < 7), OAK[4])
    sheet.put(top & (edge < 3), OAK[4] * 1.24)
    sheet.put(top & (np.abs(edge - 7) < 1), OAK[1])
    # Dust on it, and what he put down there.
    lie = noise(sheet.high, sheet.wide, 24, 461 + seed, 3)
    sheet.put(top & (edge > 9) & (lie > 0.56), DUST[2] * 0.92)
    sheet.put(top & (edge > 9) & (lie > 0.66), DUST[3])
    dice = np.random.default_rng(470 + seed)
    y = foot - high - long + 40
    while y < foot - high - 34:
        colours = LEATHERS[int(dice.integers(len(LEATHERS)))]
        turn = dice.uniform(-0.5, 0.5)
        shape, along, across = block(sheet, x0 + wide / 2 + dice.uniform(-8, 8), y, 50, 36, turn, 2)
        solid(sheet, shape, colours * 1.1, 5, shadow=(3, 5))
        sheet.put((np.abs(np.maximum(np.abs(along) - 19, np.abs(across) - 12)) < 1) & (shape < -2), BRASS[2] * 0.9)
        y += dice.uniform(58, 92)
    # Its near end: a carved panel over a row of small books.
    front = (xx >= x0) & (xx < x1) & (yy >= foot - high) & (yy < foot)
    sheet.put(front, OAK[1])
    _row(sheet, x0 + 10, x1 - 10, foot - 14, high - 44, high - 30, 480 + seed)
    _boards(sheet, foot - high, 9, x0, x1)
    _boards(sheet, foot - 14, 14, x0, x1)
    for x in (x0, x1 - 10):
        post = (xx >= x) & (xx < x + 10) & (yy >= foot - high) & (yy < foot)
        sheet.put(post, OAK[np.select([xx < x + 3, xx < x + 7], [3, 2], 1)])
    sheet.outline()
    return sheet


# How wide, how long (its top, away from you) and how high a case is, in art pixels.
CASE = (104, 300, 92)


def fallen() -> Sheet:
    """A great book fallen on its edges, half open, its back in the air: a tent one could sleep in. Its foot's middle:
    12 pixels over the last row."""
    sheet = Sheet(240, 128)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 120.0, 116.0
    near = polygon(xx, yy, [(x - 104, foot), (x - 4, foot - 92), (x + 14, foot - 92), (x + 106, foot)])
    hollow = polygon(xx, yy, [(x - 78, foot + 2), (x + 1, foot - 70), (x + 80, foot + 2)])
    solid(sheet, near, BOTTLE * 0.96, 9, (0.0, 0.4, 0.72, 0.95))
    pages = (hollow > -13) & (hollow < 0) & (yy < foot)
    sheet.put(hollow < 0, hx("#160d11"))
    sheet.put(pages, PAPER[2] * 0.92)
    sheet.put(pages & (np.mod(hollow, 3) < 1), PAPER[1])
    sheet.clear(yy > foot)
    for side in (-1, 1):
        for share in (0.26, 0.74):
            cx, cy = x + 5 + side * share * 99, foot - 92 + share * 92
            sheet.put((np.hypot(xx - cx + side * 7, yy - cy - 2) < 5) & (near < -2) & (hollow > 0), BRASS[3])
    # The ribbon out of it.
    solid(sheet, capsule(xx, yy, x + 12, foot - 46, x + 30, foot - 2, 3, 3), RED, 3)
    sheet.outline()
    return sheet


def open_book() -> Sheet:
    """A book lying open: a carpet with a drawing of a broom on it. Flat, walked over."""
    sheet = Sheet(330, 210)
    xx, yy = sheet.xx, sheet.yy
    shape, u, v = block(sheet, 165, 104, 296, 172, -0.09, 6)
    solid(sheet, shape, RED * 0.7, 4)
    leaf, _, _ = block(sheet, 165, 103, 276, 156, -0.09, 6)
    paper = PAPER * 0.74
    tone = 2.6 - np.exp(-((u / 17) ** 2)) * 2.4 + (noise(210, 330, 40, 491, 2) - 0.5) * 1.4
    sheet.put(leaf < 0, paper[np.clip(tone, 0, 3).astype(int)])
    sheet.put((leaf < 0) & (np.abs(u) < 1.4), INK)
    words = (leaf < -14) & (u > 18) & (np.mod(v, 11) < 2.2) & (np.abs(v) < 58)
    broken = noise(210, 330, 9, 492) > 0.36
    sheet.put(words & broken, paper[0])
    sheet.put((leaf < -14) & (np.abs(u - 34) < 11) & (np.abs(v + 48) < 13), RED[2])
    # The broom, as if it had sat for it: aslant, a ribbon round its neck.
    along, off = (u + 72) * 0.5 + v * 0.866, (u + 72) * 0.866 - v * 0.5
    for part, colour in ((capsule(off, along, 0, -56, 0, 8, 3.4, 3.8), OAK[4]), (polygon(off, along, [(-9, 6), (9, 6), (22, 50), (0, 56), (-22, 50)]), BRASS[2] * 0.82), (capsule(off, along, -9, 8, 9, 8, 4, 4), RED[2])):
        sheet.put((leaf < -8) & (part < 0), colour)
        sheet.put((leaf < -8) & (np.abs(part) < 1.4), INK)
    straw = (along > 16) & (along < 50) & (np.abs(off) < 18 * along / 50) & (np.mod(off * 40 / np.maximum(along, 1), 6) < 1.2)
    sheet.put(straw, INK)
    return sheet


AISLE = (208, 640)


def aisle() -> Sheet:
    """The carpet between two cases, from the wall to the room's near side: deep red, trodden down to its threads."""
    wide, high = AISLE
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    frayed = noise(high, wide, 7, 501, 2)
    sides = np.minimum(xx, wide - 1 - xx)
    ends = np.minimum(yy, high - 1 - yy)
    lies = ends >= 18
    red = ramp("#3f141a", "#53191f", "#682226", "#7c2c2a")
    pile = noise(high, wide, 5, 502)
    tone = 1.5 + (pile - 0.5) * 1.6 + (noise(high, wide, 80, 503, 2) - 0.5) * 2.6
    sheet.put(lies, red[np.clip(tone.astype(int), 0, 3)])
    gold = BRASS * 0.62
    u, v = np.abs(xx - wide / 2 + 0.5) / 62, np.abs(np.mod(yy - 18, 151) - 75.5) / 62
    sheet.put(lies & (np.abs(u + v - 0.94) < 0.045) & (frayed > 0.34), gold[2])
    sheet.put(lies & (u + v < 0.26), gold[1])
    band = np.minimum(sides, ends - 18)
    sheet.put(lies & (band >= 11) & (band < 18) & (frayed > 0.3), gold[2])
    sheet.put(lies & (band >= 23) & (band < 26) & (frayed > 0.4), gold[1])
    # Where he shuffles along to find a book: the threads show.
    path = np.abs(xx - wide / 2 - 5 * np.sin(yy / 110)) + (noise(high, wide, 12, 504, 2) - 0.5) * 34
    sheet.put(lies & (path < 26) & (ends > 40), ramp("#4f2a24", "#63382d")[(noise(high, wide, 4, 505) + 0.2 * np.sin(xx * 1.6) > 0.5).astype(int)])
    sheet.put(lies & (path >= 26) & (path < 28) & (ends > 40), red[0])
    fringe = (ends < 18) & (np.mod(xx, 9) < 4) & (ends > 5 + 8 * chance(np.floor(xx / 9), (yy > high / 2) * 1.0))
    sheet.put(fringe, gold[2])
    sheet.put(lies & ((sides < 2) | (ends < 20)), red[0])
    return sheet


def case_shade() -> Sheet:
    """What a case keeps from the window's light: the floor along its far side, black (a room lays it thin)."""
    _, long, high = CASE
    sheet = Sheet(120, long + 60)
    down = sheet.yy
    sheet.put((sheet.xx < 78 + 8 * (down > 40)) & (down > sheet.xx * 0.6) & (down < long + 20 + sheet.xx * 0.4), hx("#080408"))
    return sheet


def cat_eye() -> Sheet:
    """The one eye it opens: laid over its shut lid, it opens from the eye's middle."""
    sheet = Sheet(28, 20)
    xx, yy = sheet.xx + 0.5, sheet.yy + 0.5
    ball = oval(xx, yy, 14, 10, 12, 8.6)
    solid(sheet, ball, ramp("#4d5a1c", "#8fa02c", "#cdd04a", "#f0ef92"), 6)
    sheet.put(oval(xx, yy, 14, 10, 2.8, 7) < 0, INK)
    sheet.put(np.hypot(xx - 9.5, yy - 6.5) < 1.7, hx("#fff8ea"))
    return sheet


def pages() -> Sheet:
    """Loose pages, flat on the floor."""
    sheet = Sheet(210, 130)
    for x, y, turn, by in ((62, 74, 0.5, 0.62), (142, 52, -0.35, 0.7), (112, 92, 0.12, 0.76)):
        shape, u, v = block(sheet, x, y, 62, 46, turn, 2)
        solid(sheet, shape, PAPER * by, 2, extra=-0.1)
        sheet.put((shape < -6) & (np.mod(v, 8) < 1.6) & (noise(130, 210, 7, int(x)) > 0.4), PAPER[0])
    return sheet


def lamp() -> Sheet:
    """His reading lamp: brass, a green glass shade as wide as a table. Its foot's middle: (100, 14 over the last row)."""
    sheet = Sheet(200, 236)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 100.0, 222.0
    solid(sheet, oval(xx, yy, x, foot - 6, 46, 15), BRASS * 0.94, 10)
    solid(sheet, oval(xx, yy, x, foot - 13, 30, 9), BRASS, 6)
    solid(sheet, np.min([capsule(xx, yy, x, foot - 14, x, foot - 146, 6, 5), np.hypot(xx - x, yy - foot + 52) - 12, np.hypot(xx - x, yy - foot + 100) - 9], axis=0), BRASS, 7)
    # The light under the shade.
    bulb = oval(xx, yy, x, foot - 134, 66, 12)
    sheet.put(bulb < 0, IVORY[4])
    sheet.put((bulb < 0) & (yy > foot - 130), IVORY[3])
    glass = ramp("#143428", "#1f5a3c", "#358a4c", "#74bd62", "#d6eb9a")
    shade = polygon(xx, yy, [(x - 84, foot - 134), (x - 72, foot - 164), (x - 42, foot - 188), (x + 42, foot - 188), (x + 72, foot - 164), (x + 84, foot - 134)])
    shade = nd.gaussian_filter(shade, 2)
    low = (yy - foot + 188) / 56
    light = 0.34 + low * 0.62 - ((xx - x + 16) / 110) ** 2
    sheet.put(shade < 0, shades(light, glass, (0.12, 0.4, 0.68, 0.92)))
    for side in (-0.62, 0.0, 0.62):
        sheet.put((shade < 0) & (np.abs(xx - x - side * (42 + 42 * low)) < 1.3), BRASS[1])
    solid(sheet, block(sheet, x, foot - 134, 172, 8)[0], BRASS, 4)
    solid(sheet, oval(xx, yy, x, foot - 190, 20, 9), BRASS, 5)
    solid(sheet, np.hypot(xx - x, yy - foot + 204) - 7, BRASS, 5)
    # Its chain.
    sheet.put((np.abs(xx - x - 44) < 1.4) & (yy > foot - 128) & (yy < foot - 92) & (np.mod(yy, 6) < 4), BRASS[3])
    solid(sheet, np.hypot(xx - x - 44, yy - foot + 88) - 5, BRASS, 4)
    sheet.outline()
    return sheet


def pieces(lying: str, wall: str, props: str, art: str) -> dict[str, tuple]:
    """This room's files (see `bake.pieces`)."""
    from functools import partial

    out: dict[str, tuple] = {
        f"{lying}/parquet@2x.png": (parquet, "an old oak herringbone floor"),
        f"{lying}/parquet_row@2x.png": (parquet_row, "a row of an old oak herringbone floor"),
        f"{lying}/open_book@2x.png": (open_book, "a huge book lying open at a drawing of a broom"),
        f"{lying}/loose_pages@2x.png": (pages, "three loose written pages"),
        f"{wall}/shelves@2x.png": (shelves, "a wall of huge old books on oak shelves, dark toward its top"),
        f"{wall}/cat_nook@2x.png": (nook, "a red cushion on a shelf between leaning books"),
        f"{wall}/library_window@2x.png": (moonlit, "a tall leaded window with a crescent moon, papers and a dead plant on its sill"),
        f"{wall}/library_ladder@2x.png": (ladder, "a library's tall oak ladder"),
        f"{lying}/aisle@2x.png": (aisle, "a long red carpet with gold diamonds between bookcases, threadbare down its middle"),
        f"{lying}/case_shade@2x.png": (case_shade, "a bookcase's flat black shadow"),
        f"{art}/cat_eye@2x.png": (cat_eye, "a cat's open yellow-green eye"),
        f"{art}/cat@2x.png": (cat, "a big ginger cat asleep with its chin on its paws"),
        f"{art}/cat_ear@2x.png": (ear, "a ginger cat's ear"),
        f"{art}/cat_tail@2x.png": (tail, "a ginger cat's ringed tail in seven links"),
        f"{props}/castle_book_tent/tent@2x.png": (fallen, "a huge green book fallen half open on its edges like a tent"),
        f"{props}/castle_lamp/lamp@2x.png": (lamp, "a huge brass reading lamp with a green glass shade, lit"),
    }
    for seed in (1, 2):
        out[f"{props}/castle_case/case_{seed}@2x.png"] = (partial(case, seed), "a low oak bookcase seen from its end and above, dusty books on its top")
    return out
