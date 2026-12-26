# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle's walls, seen from below: the camera sees their foot and never their top. A length of wall goes on into
itself; what is in it (an arch, a portrait, the hearth, the sink) is a piece laid over it, its foot in its last row."""
from __future__ import annotations

from collections.abc import Callable

import numpy as np
from scipy import ndimage as nd

from .kit import BRASS, CHINA, GREEN, INK, MOON, RED, ROBE, STONE, WOOD, Sheet, Window, block, capsule, chance, hx, lit, moved, noise, oval, polygon, ramp, rounded, shades, solid, union

HIGH = 384
SKIRTING = 54
# The arch: half as wide as its way, and where its round top begins.
WAY, SPRINGS, FRAME = 150, 166, 22
DAMASK = ramp("#200f17", "#2f141d", "#3f1a23", "#54252a")


def papered() -> Sheet:
    """The hall's paper: red damask, gone in places, with older papers under it, and a skirting as high as a player."""
    wide = 416
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    wall = yy < HIGH - SKIRTING
    sheet.put(np.ones_like(wall), DAMASK[np.clip((1.0 + (noise(HIGH, wide, 60, 71, 3, wraps=True) - 0.5) * 3.4).astype(int), 0, 2)])
    across, down = np.abs(np.mod(xx, 52) - 26) / 26, np.abs(np.mod(yy + np.mod(np.floor(xx / 52), 2) * 38, 76) - 38) / 38
    figure = across + down
    leaf = np.hypot(across * 1.1, down - 0.42)
    motif = (np.abs(figure - 0.66) < 0.06) | (figure < 0.16) | ((np.abs(leaf - 0.2) < 0.05) & (figure < 0.6))
    sheet.put(wall & motif, DAMASK[3])
    # Where it peels: what was under it, and the lath under that.
    peel = noise(HIGH, wide, 118, 72, 3, wraps=True) + (noise(HIGH, wide, 14, 73, wraps=True) - 0.5) * 0.1
    layers = ((0.63, "#6d3a34"), (0.67, "#7a5a2c"), (0.71, "#6b4a38"))
    pictures = (ramp("#4a3320", "#5b4026")[(np.mod(xx, 26) < 13).astype(int)], ramp("#23302a", "#2c3c32")[(np.mod(xx + yy, 26) < 13).astype(int)], np.where((np.mod(yy, 12) < 2)[..., None], hx("#150b0f"), hx("#3a2624")))
    for (least, edge), picture in zip(layers, pictures):
        bare = (peel > least) & wall
        sheet.put(bare, picture)
        sheet.put(nd.binary_dilation(bare) & ~bare & wall, hx(edge))
        sheet.times(bare & ~moved(bare, 5, 3), 0.6)
    # The skirting.
    board = yy - (HIGH - SKIRTING)
    profile = np.select([board < 4, board < 9, board < 13, board < 40, board < 44], [3, 2, 0, 2, 3], 1)
    sheet.put(~wall, (WOOD * 0.72)[profile])
    grain = nd.gaussian_filter1d(noise(HIGH, wide, 3, 82, wraps=True), 9, axis=1, mode="wrap")
    sheet.times(~wall & (grain > 0.53), 0.84)
    # It lies in the dark toward its top.
    for least, by in ((150, 0.86), (96, 0.84), (46, 0.8)):
        sheet.times(yy < least + (noise(HIGH, wide, 30, 83, wraps=True) - 0.5) * 26, by)
    sheet.times(yy >= HIGH - 3, 0.4)
    return sheet


def _way(sheet: Sheet, middle: float) -> np.ndarray:
    """The arch's way: below 0 in it."""
    off = np.abs(sheet.xx - middle)
    return np.where(sheet.yy > SPRINGS, off - WAY, np.hypot(off, sheet.yy - SPRINGS) - WAY)


def arch_way() -> Sheet:
    """What one sees through an arch: the dark passage he walks (gameplay/feel/passer.gd). Its shape is the arch's, so he
    is seen in it and nowhere else."""
    wide = WAY * 2 + 4
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    here = _way(sheet, wide / 2) < 1
    dark = ramp("#0b070b", "#120a0f", "#1b0f15", "#27151b")
    far = 1.4 + (noise(HIGH, wide, 60, 61, 3) - 0.5) * 2.6 - np.abs(xx - wide / 2) / WAY * 0.9
    sheet.put(here, dark[np.clip(far.astype(int), 0, 3)])
    sheet.times(here & ((np.mod(xx, 74) < 3) | (np.abs(yy - 236) < 2)), 0.62)
    floor = here & (yy > HIGH - 34)
    sheet.put(floor, dark[np.clip((far * 0.7 + 0.6).astype(int), 0, 3)] * 1.25)
    sheet.put(floor & (yy < HIGH - 31), hx("#070408"))
    # Not where the frame's stones are: he is drawn over the frame, and must stay behind it.
    frame = arch_frame().pixels[..., 3] > 0
    beside = (frame.shape[1] - wide) // 2
    sheet.clear(frame[:, beside:beside + wide])
    return sheet


def arch_frame() -> Sheet:
    """The arch's stones round its way."""
    wide = (WAY + FRAME + 6) * 2
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    way = _way(sheet, wide / 2)
    ring = (way >= 0) & (way < FRAME)
    tone = lit(rounded(np.maximum(-way, way - FRAME), 9), 1)
    warm = ramp("#1f141b", "#36262c", "#523c40", "#75594f", "#a07d64")
    sheet.put(ring, shades(tone, warm, (0.1, 0.4, 0.75, 0.92)))
    turn = np.arctan2(yy - SPRINGS, xx - wide / 2)
    joint = np.where(yy > SPRINGS, np.mod(yy, 38) < 2, np.mod(turn * 4.6, 1) < 0.045)
    sheet.put(ring & joint, INK)
    sheet.put(np.abs(way) < 1.2, INK)
    sheet.put((way >= FRAME) & (way < FRAME + 1.6), INK)
    # Wax and dust on its shoulders, chips off its edges.
    chip = noise(HIGH, wide, 7, 64)
    sheet.put(ring & (way < 5) & (chip > 0.74), INK)
    return sheet


def portrait(seed: int, wide: int = 150, high: int = 214) -> Sheet:
    """He had himself painted, often. The staff he held is painted over; its eyes are not (the eyes are a piece of
    their own: `portrait_eyes`)."""
    sheet = Sheet(wide + 12, high + 14)
    x, y = 4 + wide / 2, 4 + high / 2
    across, down = sheet.xx - x, sheet.yy - y
    frame = np.maximum(np.abs(across) - wide / 2, np.abs(down) - high / 2)
    solid(sheet, np.maximum(frame, -(frame + 18)), BRASS * np.array([0.92, 0.82, 0.72]), 8, lined=True)
    inside = frame < -18
    sheet.put(inside, hx("#1c0f17"))
    sheet.put(inside & (noise(sheet.high, sheet.wide, 18, seed, 2) > 0.52), hx("#28151d"))

    def flat(points: list[tuple[float, float]], colour: object) -> None:
        sheet.put(inside & (polygon(sheet.xx, sheet.yy, [(x + a, y + b) for a, b in points]) < 0), colour)

    flat([(-46, 2), (12, 2), (34, high), (-66, high)], ROBE[2])
    flat([(-22, 2), (-6, 2), (2, high), (-34, high)], ROBE[1])
    flat([(-12, -high * 0.34), (20, -high * 0.46), (32, -high * 0.36), (18, -high * 0.36), (24, -32), (-46, -32)], ROBE[3])
    flat([(-12, -high * 0.34), (6, -high * 0.41), (4, -32), (-46, -32)], ROBE[2])
    flat([(-64, -36), (40, -36), (36, -27), (-60, -27)], ROBE[1])
    sheet.put(inside & (oval(sheet.xx, sheet.yy, x - 13, y - 14, 17, 17) < 0) & (down > -27), hx("#a5745c"))
    flat([(-31, -8), (4, -8), (-2, 48), (-13, 72), (-25, 46)], hx("#cbb9ae"))
    flat([(-31, -8), (-20, -8), (-18, 40), (-25, 46)], hx("#9c8783"))
    for side in (-20, -6):
        sheet.put(inside & (np.abs(down + 15) < 1) & (np.abs(across - side) < 4), INK)
    dice = np.random.default_rng(seed)
    staff = wide * 0.27
    for i in range(9):
        top = -high * 0.36 + i * high * 0.095
        smear = capsule(across, down, staff - 15 + dice.uniform(-4, 4), top, staff + 15 + dice.uniform(-4, 4), top + dice.uniform(-7, 7), 7, 7)
        sheet.put(inside & (smear < 0), hx("#10080d"))
        sheet.put(inside & (np.abs(smear + 3) < 0.8), hx("#34212a"))
    # Dust on the frame's top, and its shade down the wall.
    sheet.put((np.abs(frame + 2) < 1.4) & (down < -high / 2 + 6) & (noise(sheet.high, sheet.wide, 7, seed + 9) > 0.42), hx("#8b7568"))
    return sheet


def slit() -> Sheet:
    """A window no wider than a book: the one cold light in the hall."""
    sheet = Sheet(76, 190)
    x = 38.0
    off = np.abs(sheet.xx - x)
    hole = np.where(sheet.yy > 40, off - 14, np.hypot(off, sheet.yy - 40) - 14)
    hole = np.maximum(hole, sheet.yy - 168)
    warm = ramp("#1f141b", "#36262c", "#523c40", "#75594f", "#a07d64")
    solid(sheet, np.maximum(hole - 14, -hole), warm, 8)
    pane = hole < 0
    sheet.put(pane, MOON[np.clip((3.2 - sheet.yy / 70 + (noise(190, 76, 20, 5, 2) - 0.5) * 1.4).astype(int), 1, 3)])
    sheet.put(pane & ((np.abs(sheet.xx - x) < 1.6) | (np.mod(sheet.yy, 34) < 3)), INK)
    sheet.put(pane & (np.hypot(sheet.xx - 45, sheet.yy - 44) < 6), MOON[4])
    solid(sheet, block(sheet, x, 175, 66, 12)[0], warm, 5)
    return sheet


def lip(colours: np.ndarray) -> Sheet:
    """The floor's south edge: a board seen from above, cobwebs and dust hanging off it into the dark."""
    wide, high = 416, 88
    sheet = Sheet(wide, high)
    yy = sheet.yy
    board = yy < 40
    sheet.put(board, colours[np.select([yy < 3, yy < 12, yy < 15, yy < 34], [3, 1, 0, 1], 0)])
    sheet.times(board & (noise(high, wide, 8, 21, wraps=True) > 0.62), 0.85)
    dice = np.random.default_rng(9)
    for _ in range(17):
        x, long = dice.uniform(6, wide - 6), dice.uniform(6, 44)
        thread = np.abs(sheet.xx - x - np.sin(yy / 9) * 2) < 1.1
        sheet.put(thread & (yy >= 34) & (yy < 40 + long), hx("#3a2b30"))
    return sheet


def near_side(draw: Callable[[], Sheet], wide: int) -> Sheet:
    """A near side's edge `wide` art pixels long, up to a doorway or on from it: `draw`'s length laid again and again.
    One whole picture: a room with a cut one in its `Lying` cannot be baked (gameplay/feel/ground/floor_bake.gd)."""
    length = draw()
    sheet = Sheet(wide, length.high)
    for x in range(0, wide, length.wide):
        sheet.paste(length, x, 0)
    return sheet


def length_end(draw: Callable[[], Sheet], wide: int) -> Sheet:
    """The first `wide` art pixels of `draw`'s length of wall or floor, which goes on into itself: the end of one that is no
    whole number of lengths long. A picture of its own for the same reason as `near_side`'s."""
    length = draw()
    sheet = Sheet(wide, length.high)
    sheet.pixels[:] = length.pixels[:, :wide]
    return sheet


def glazed() -> Sheet:
    """The kitchen's wall: small glazed tiles under years of smoke and fat, some with a sprig on them."""
    wide, tile = 416, 32
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    column, row = np.floor(xx / tile), np.floor(yy / tile)
    one = chance(column, row)
    glaze = ramp("#221a22", "#2e232a", "#3b2d32", "#4b3a3c")
    smoke = noise(HIGH, wide, 90, 4, 3, wraps=True)
    sheet.put(np.ones_like(one, bool), glaze[np.clip((one * 1.7 + smoke * 2.6 - 0.5).astype(int), 0, 3)])
    along, down = np.mod(xx, tile), np.mod(yy, tile)
    gone = chance(column + 5, row + 2) > 0.955
    sheet.put(gone, np.where((noise(HIGH, wide, 5, 8, wraps=True) > 0.5)[..., None], hx("#17100f"), hx("#241816")))
    sheet.put(~gone & (down >= 2) & (down < 3.4) & (one > 0.35), hx("#6b5450"))
    sprig = ~gone & (one > 0.84)
    sheet.put(sprig & (np.abs(along - 16 - np.sin(down / 5) * 2) < 1) & (down > 9) & (down < 27), hx("#8a4a3a"))
    for x, y in ((11, 13), (21, 17), (12, 21)):
        sheet.put(sprig & (np.hypot((along - x) / 1.6, down - y) < 2.4), hx("#8a4a3a"))
    sheet.put((along < 2) | (down < 2), hx("#140d11"))
    # Fat ran down it.
    runs = nd.gaussian_filter1d(noise(HIGH, wide, 8, 44, wraps=True), 34, axis=0)
    sheet.times(runs > 0.56, 0.8)
    kerb = yy > HIGH - 26
    sheet.put(kerb, STONE[np.select([yy > HIGH - 4, yy > HIGH - 22], [0, 1], 3)])
    for least, by in ((130, 0.84), (64, 0.8)):
        sheet.times(yy < least + (smoke - 0.5) * 40, by)
    return sheet


HEARTH_WIDE, HEARTH_HALF = 500, 194


def hearth() -> Sheet:
    """The hearth, a cave with a fire that never goes out (the fire and the pot are pieces of their own)."""
    sheet = Sheet(HEARTH_WIDE, HIGH)
    xx, yy = sheet.xx, sheet.yy
    middle = HEARTH_WIDE / 2
    off = np.abs(xx - middle)
    cave = np.where(yy > 150, off - HEARTH_HALF, np.hypot(xx - middle, (yy - 150) * 1.25) - HEARTH_HALF)
    solid(sheet, np.maximum(-cave, cave - 46), STONE, 8)
    turn = np.arctan2(yy - 150, xx - middle)
    ring = (cave >= 0) & (cave < 46)
    sheet.put(ring & np.where(yy > 150, np.mod(yy, 44) < 2.5, np.mod(turn * 5.2, 1) < 0.035), INK)
    sheet.times(ring & (noise(HIGH, HEARTH_WIDE, 30, 6, 2) > 0.56), 0.82)
    inside = cave < 0
    glow = np.exp(-(((xx - middle) / 150) ** 2) - ((yy - 350) / 170) ** 2)
    sheet.put(inside, ramp("#120a0d", "#231015", "#421a18", "#6e2b1e", "#a84a26")[np.clip((glow * 4.6 + (noise(HIGH, HEARTH_WIDE, 26, 8, 2) - 0.5)).astype(int), 0, 4)])
    sheet.put(inside & ((np.mod(yy, 34) < 2) | (np.mod(xx + np.floor(yy / 34) * 30, 60) < 2)), hx("#100709"))
    # The pot's chain.
    sheet.put(inside & (np.abs(xx - middle) < 4) & (yy < 90) & (np.mod(yy, 14) < 10), hx("#6b5a5c"))
    # The shelf over it, and what he put there and forgot.
    return sheet


def sink() -> Sheet:
    """The stone sink, a wall of plates in it, and the tap's own foot (the tap is a piece of its own)."""
    wide, high = 560, 260
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    middle, brim = 280.0, 116.0
    for i, (x, size) in enumerate(((88, 58), (140, 72), (190, 52), (238, 66), (312, 56))):
        plate = np.maximum(np.hypot(xx - x, yy - (brim - 4)) - size, yy - (brim + 6))
        solid(sheet, plate, CHINA * (0.72 + 0.09 * (i % 3)), 6)
        sheet.put((np.abs(np.hypot(xx - x, yy - (brim - 4)) - size * 0.72) < 1.5) & (yy < brim + 4), (RED[3] if i % 2 else hx("#4b5f7c")))
    stone = ramp("#2b2228", "#4a3b40", "#6d585a", "#957b75", "#c4a898")
    solid(sheet, block(sheet, middle, 188, 520, 142)[0], stone, 10)
    front = block(sheet, middle, 200, 470, 82)[0]
    sheet.put(np.abs(front + 4) < 2, stone[0])
    sheet.put(np.abs(front + 7) < 1, stone[4])
    streaks = nd.gaussian_filter1d(noise(high, wide, 9, 44), 30, axis=0)
    sheet.times((np.abs(xx - middle) < 255) & (yy > 134) & (yy < 256) & (streaks > 0.55), 0.84)
    for x, long in ((110, 34), (160, 52), (240, 30), (450, 60)):
        run = np.minimum(capsule(xx, yy, x, 122, x, 122 + long, 8, 5), capsule(xx, yy, x - 14, 122, x + 16, 122, 5, 5))
        solid(sheet, run, GREEN * 0.82, 5)
    crack = [(270, 132), (282, 160), (272, 190), (290, 214), (284, 250)]
    sheet.put(np.min([capsule(xx, yy, *a, *b, 1.4, 1.4) for a, b in zip(crack, crack[1:])], axis=0) < 0, INK)
    return sheet
