# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The stairs up to the roof (content/rooms/castle/castle_stairs): steps as high as you, the scarf and the books one gets up
by, the clock on the way, and the door to the storm."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .kit import BOTTLE, BRASS, CHINA, INK, MOON, PAPER, RED, ROBE, WOOD, Sheet, Window, block, capsule, chance, hx, lit, moved, noise, oval, polygon, ramp, rounded, shades, solid, union
from .walls import HIGH

WIDE = 512
STONE = ramp("#1d141b", "#2f2229", "#46343a", "#624a4b", "#8b6c62")
OAK = ramp("#20131a", "#392326", "#573630", "#7a4f3c", "#a8764e")
# A step's front, high as a player (art pixels), and a tread's depth.
FRONT, TREAD = 64, 128


def wall() -> Sheet:
    """A length of the stairwell's wall: big dressed stones, a red line painted along them at his elbow's height."""
    sheet = Sheet(WIDE, HIGH)
    xx, yy = sheet.xx, sheet.yy
    high, long = 64, 128
    row = np.floor(yy / high)
    shifted = np.mod(xx + np.mod(row, 2) * long / 2, WIDE)
    column = np.floor(shifted / long)
    along, down = np.mod(shifted, long), np.mod(yy, high)
    tone = 0.9 + chance(column, row) * 1.0 + (noise(HIGH, WIDE, 44, 601, 3, wraps=True) - 0.5) * 2.6
    sheet.put(np.ones_like(xx, bool), STONE[np.clip(tone, 0, 2).astype(int)])
    sheet.put((along < 3) | (down < 3), INK)
    sheet.put(((down >= 3) & (down < 5)) | ((along >= 3) & (along < 5) & (down > 3)), STONE[3] * 0.92)
    band = (yy > 226) & (yy < 246) & (noise(HIGH, WIDE, 8, 602, wraps=True) > 0.3)
    sheet.put(band, RED[1])
    sheet.put(band & ((yy < 229) | (yy > 243)), BRASS[1])
    sheet.times(yy > HIGH - 5, 0.5)
    for least, by in ((140, 0.84), (76, 0.78), (30, 0.7)):
        sheet.times(yy < least + (noise(HIGH, WIDE, 30, 603, wraps=True) - 0.5) * 24, by)
    return sheet


def tread() -> Sheet:
    """A step's top, a length of it: worn oak, light where feet go, its front edge bright, dark at the next step's foot."""
    sheet = Sheet(896, TREAD)
    _oak(sheet, 611, TOPS)
    _edges(sheet, 612)
    return sheet


def landing(high: int, seed: int) -> Sheet:
    """A floor of the same boards, for the landings; dark at its far side."""
    sheet = Sheet(896, high)
    _oak(sheet, seed, TOPS)
    _edges(sheet, seed + 2)
    return sheet


# What one stands on is lighter than any front: a step is told by that at a glance.
TOPS = ramp("#4a2f2a", "#64423a", "#7d5546", "#a87a58", "#dba873")


def _edges(sheet: Sheet, seed: int) -> None:
    """The front edge of what one stands on, round and worn bright, and the shade the step behind it lays on it."""
    yy, high = sheet.yy, sheet.high
    near = high - 1 - yy
    worn = noise(high, sheet.wide, 22, seed, 2)
    sheet.put(near < 13, TOPS[3])
    sheet.put((near < 11) & (near >= 4) & (worn > 0.36), TOPS[4])
    sheet.put((near >= 13) & (near < 15), TOPS[0])
    sheet.times(near < 3, 0.7)
    lies = (noise(high, sheet.wide, 30, seed + 1) - 0.5) * 8
    for least, by in ((46, 0.78), (30, 0.7), (14, 0.6)):
        sheet.times(yy < least + lies, by)


def _oak(sheet: Sheet, seed: int, wood: np.ndarray) -> None:
    xx, yy = sheet.xx, sheet.yy
    board = 64
    row = np.floor(yy / board)
    grain = nd.gaussian_filter1d(noise(sheet.high, sheet.wide, 4, seed), 18, axis=1)
    worn = np.exp(-(((xx - sheet.wide / 2) / 250) ** 2)) * 0.5
    tone = 0.95 + chance(row, np.full_like(row, seed)) * 0.5 + (grain - 0.5) * 7 + worn
    sheet.put(np.ones_like(xx, bool), wood[np.clip(tone, 0, 2).astype(int)])
    sheet.put((np.mod(yy, board) < 2) & (yy > 4), INK)
    for x in (22, sheet.wide - 23):
        sheet.put(np.hypot(xx - x, np.mod(yy, board) - 32) < 3, BRASS[1])


def front() -> Sheet:
    """A step's front, as high as you: panelled oak under the tread's lip. A room lays as much of it as it needs."""
    sheet = Sheet(896, FRONT)
    xx, yy = sheet.xx, sheet.yy
    grain = nd.gaussian_filter1d(noise(FRONT, 896, 3, 621), 12, axis=1)
    sheet.put(np.ones_like(xx, bool), OAK[np.clip(1.0 + (grain - 0.5) * 6, 0, 2).astype(int)] * 0.58)
    sheet.put(yy < 14, OAK[0] * 0.7)
    along = np.mod(xx, 112)
    panel = np.maximum(np.abs(along - 56) - 46, np.abs(yy - 38) - 15)
    sheet.put((panel < 0) & (panel > -3), OAK[0])
    sheet.put((panel < -3) & (panel > -5) & (yy > 38), OAK[2])
    sheet.put((panel < -9) & (np.abs(np.hypot(along - 56, (yy - 38) * 1.6) - 11) < 1.6), OAK[1])
    sheet.put(yy >= FRONT - 5, INK)
    return sheet


# How far down the scarf's sheet each step's edge is, from the landing it hangs from: a step is FRONT + TREAD.
SCARF = (300, 808)
STEPS_FROM = 116


def scarf() -> Sheet:
    """His scarf, dropped from the landing: down over three steps and out on the floor, wide enough for all four of you.
    Its middle is trodden flat. It lies over each edge and down each front (`STEPS_FROM`, then every FRONT + TREAD)."""
    wide, high = SCARF
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    middle = wide / 2 + 9 * np.sin(yy / 88) + 5 * np.sin(yy / 31)
    across = xx - middle
    half = 118 + 5 * np.sin(yy / 47 + 1) + 3 * np.sin(yy / 13)
    shape = np.abs(across) - half
    ends = np.maximum(34 - yy, yy - (high - 40))
    here = np.maximum(shape, ends) < 0
    stripe = np.mod(np.floor((yy + 4 * np.sin(across / 21)) / 44), 3)
    knit = np.mod(np.floor(yy / 3) + np.floor(np.abs(np.mod(xx, 10) - 5) / 1.8), 2) * 0.3
    fold = np.sin(across / 15 + 1.4 * np.sin(yy / 70)) * 0.3 - (across / 300)
    at = np.mod(yy - STEPS_FROM, FRONT + TREAD)
    falls = (at < FRONT) & (yy > STEPS_FROM) & (yy < STEPS_FROM + 3 * (FRONT + TREAD) - TREAD)
    light = 0.66 + knit + fold - falls * (0.42 + 0.3 * at / FRONT)
    red, gold, night = RED * 0.94, BRASS * 0.8, ROBE * 1.15
    for k, colours in enumerate((red, red * 0.8, gold)):
        sheet.put(here & (stripe == k), shades(light, colours, (0.14, 0.46, 0.92, 1.4), 0))
    sheet.put(here & (stripe == 2) & (np.abs(np.mod(yy + 4 * np.sin(across / 21), 44) - 22) < 4), night[2])
    # It breaks sharp over each edge: it shines there, and right under it hangs in the dark down to the front's foot.
    edge = here & (yy > STEPS_FROM - 20) & (yy < STEPS_FROM + 2 * (FRONT + TREAD) + 8)
    sheet.times(edge & (at > FRONT + TREAD - 11), 1.5)
    sheet.times(edge & (at > FRONT + TREAD - 4), 1.12)
    sheet.times(here & falls & (at < 14), 0.55)
    sheet.times(here & falls & (at > FRONT - 12), 0.6)
    sheet.times(here & (yy > STEPS_FROM + FRONT) & (at >= FRONT) & (at < FRONT + 12) & (yy < STEPS_FROM + 3 * (FRONT + TREAD)), 0.74)
    # A moth has been at it.
    for x, y, r in ((92, 236, 7), (196, 330, 5), (120, 470, 6), (212, 604, 8)):
        hole = np.hypot(xx - x, yy - y) - r
        sheet.put(here & (hole < 0), INK)
        sheet.put(here & (np.abs(hole - 1.4) < 1), red[1])
    rim = here & (shape > -5)
    sheet.times(rim, 0.72)
    sheet.put(nd.binary_dilation(here, iterations=2) & ~here, INK)
    # Its fringe, at either end.
    for end, way in ((34, -1), (high - 40, 1)):
        off = (yy - end) * way
        tassel = (off >= 0) & (off < 24 + 9 * np.sin(np.floor(across / 13) * 2.1)) & (np.abs(across) < half - 3) & (np.mod(across + off * 0.12, 13) < 8)
        sheet.put(tassel, shades(0.9 - np.mod(across + off * 0.12, 13) / 13, gold, (0.1, 0.4, 0.7, 1.2), 0))
    return sheet


BOOKS_UP = (270, 132)


def books_up(seed: int) -> Sheet:
    """Three books laid against a step, each a step for you: their tops are walked on, so they lie. The topmost's far
    edge is the tread; the lowest lies on the one below."""
    wide, high = BOOKS_UP
    sheet = Sheet(wide, high)
    dice = np.random.default_rng(630 + seed)
    covers = [RED * 0.92, BOTTLE * 0.95, ROBE * 1.3, WOOD * 0.95]
    dice.shuffle(covers)
    y = 4.0
    for k in range(3):
        long = 224 + k * 12 + dice.uniform(-4, 4)
        x = wide / 2 + dice.uniform(-5, 5)
        colours = covers[k]
        top, _, _ = block(sheet, x, y + 15, long, 32, 0, 3)
        solid(sheet, top, colours, 5)
        frame = block(sheet, x, y + 15, long - 16, 20, 0, 2)[0]
        sheet.put(np.abs(frame) < 1, BRASS[2])
        if k < 2:
            sheet.put((np.abs(sheet.xx - x) < 34) & (np.abs(sheet.yy - y - 15) < 1.4), BRASS[2])
        side = (np.abs(sheet.xx - x) < long / 2 - 3) & (sheet.yy >= y + 31) & (sheet.yy < y + 40)
        sheet.put(side, PAPER[1] * 0.86)
        sheet.put(side & (np.mod(sheet.yy, 3) < 1), PAPER[0])
        sheet.put(side & (np.abs(sheet.xx - x) > long / 2 - 16), colours[1])
        sheet.put((np.abs(sheet.xx - x) < long / 2) & (sheet.yy >= y + 40) & (sheet.yy < y + 43), colours[0])
        # Trodden: the middle of each is dusty with little feet.
        tread_mark = (np.abs(sheet.xx - x) < 70) & (top < -4) & (noise(high, wide, 5, 640 + k) > 0.62)
        sheet.times(tread_mark, 0.82)
        y += 41
    return sheet


DOOR = (340, HIGH)


def door() -> Sheet:
    """The door to the roof, blown open: the night, rain across it, and the first wet slates."""
    wide = DOOR[0]
    sheet = Sheet(*DOOR)
    xx, yy = sheet.xx, sheet.yy
    middle = wide / 2
    off = np.abs(xx - middle)
    way = np.where(yy > 138, off - 96, np.hypot(off, yy - 138) - 96)
    frame = ramp("#1f141b", "#36262c", "#523c40", "#75594f", "#a07d64")
    ring = (way >= 0) & (way < 26)
    sheet.put(ring, shades(lit(rounded(np.maximum(-way, way - 26), 9), 1), frame, (0.1, 0.4, 0.75, 0.92)))
    turn = np.arctan2(yy - 138, xx - middle)
    sheet.put(ring & np.where(yy > 138, np.mod(yy, 44) < 2.4, np.mod(turn * 4.2, 1) < 0.045), INK)
    here = way < 0
    cloud = noise(HIGH, wide, 70, 651, 4)
    night = ramp("#0f1424", "#18213a", "#263457", "#3a4f78", "#5a779f")
    sheet.put(here, night[np.clip(cloud * 4.4 - 0.3 + (yy - 150) / 260, 0, 3).astype(int)])
    # The roof's ridge and a chimney, far off.
    ridge = 262 + np.abs(xx - middle - 30) * 0.34
    sheet.put(here & (yy > ridge), night[0])
    sheet.put(here & (np.abs(xx - middle + 48) < 14) & (yy > 226) & (yy <= ridge + 2), night[0])
    sheet.put(here & (np.abs(yy - ridge) < 1.4), night[4])
    rain = np.mod(xx * 1.0 + yy * 0.32, 19)
    fall = noise(HIGH, wide, 7, 652)
    sheet.put(here & (rain < 1.3) & (fall > 0.6), night[4])
    slates = here & (yy > 340)
    sheet.put(slates, night[np.where(np.mod(yy, 15) < 2, 0, 1 + (chance(np.floor((xx + np.mod(np.floor(yy / 15), 2) * 14) / 28), np.floor(yy / 15)) > 0.6))])
    sheet.put(np.abs(way) < 1.3, INK)
    sheet.put((way >= 26) & (way < 28), INK)
    # Its leaf, thrown back against the frame.
    leaf = polygon(xx, yy, [(middle + 92, 60), (middle + 60, 92), (middle + 52, 372), (middle + 96, HIGH + 4)])
    solid(sheet, np.maximum(leaf, way), OAK, 7)
    for y in (142, 306):
        sheet.put((leaf < -2) & here & (np.abs(yy - y - (middle + 96 - xx) * 0.16) < 7), hx("#4b4048"))
    return sheet


# How far down the door's picture lies over who goes out by it: to below the far roofs, clear of the slates at its foot.
OVER = 300


def door_over() -> Sheet:
    """The upper part of that door, laid over whoever goes out by it, as the front door's strip lies over the flap."""
    sheet = door()
    sheet.clear(sheet.yy >= OVER)
    return sheet


CLOCK = (176, 372)


def clock() -> Sheet:
    """The long clock by the door, stopped at supper; its case is open (its eyes and its pendulum are pieces of their
    own). Its face's middle: (88, 86); its pendulum hangs from (88, 152)."""
    wide, high = CLOCK
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    x = 88.0
    solid(sheet, block(sheet, x, high - 26, 148, 50, 0, 3)[0], OAK, 8)
    solid(sheet, block(sheet, x, 230, 104, 200, 0, 3)[0], OAK * 1.06, 8)
    solid(sheet, block(sheet, x, 86, 146, 126, 0, 5)[0], OAK * 1.1, 9)
    hood = np.minimum(np.maximum(oval(xx, yy, x, 26, 66, 20), yy - 30), np.hypot(xx - x, yy - 9) - 7)
    solid(sheet, hood, OAK * 1.1, 8)
    case = block(sheet, x, 230, 72, 164, 0, 6)[0]
    sheet.put(case < 0, hx("#120a10"))
    sheet.put(np.abs(case + 1) < 1.4, BRASS[2])
    dial = np.hypot(xx - x, yy - 86)
    solid(sheet, dial - 54, BRASS * 0.94, 7)
    face = dial < 45
    sheet.put(face, np.where((yy > 104)[..., None], CHINA[2] * np.array([0.92, 0.84, 0.76]), CHINA[3] * np.array([0.94, 0.88, 0.78])))
    turn = np.arctan2(yy - 86, xx - x)
    sheet.put(face & (dial > 37) & (np.mod(turn / (2 * np.pi) * 12, 1) < 0.16), INK)
    # A sleepy moon of a face: its eyes' whites, a nose, a mouth.
    for side in (-1, 1):
        white = oval(xx, yy, x + side * 17, 78, 11, 9)
        sheet.put(white < 1.4, INK)
        sheet.put(white < 0, hx("#fff4d8"))
    sheet.put(np.abs(capsule(xx, yy, x + 1, 84, x - 4, 97, 1, 5)) < 1, hx("#7d6250"))
    sheet.put((np.abs(yy - 109 + ((xx - x) / 16) ** 2 * 4) < 1.3) & (np.abs(xx - x) < 15), INK)
    return sheet


def clock_pupils() -> Sheet:
    sheet = Sheet(52, 18)
    for x in (9, 43):
        sheet.put(oval(sheet.xx + 0.5, sheet.yy + 0.5, x, 9, 4.4, 5.6) < 0, INK)
        sheet.put(np.hypot(sheet.xx + 0.5 - x + 1.6, sheet.yy + 0.5 - 6.4) < 1.5, hx("#fff8ea"))
    return sheet


def clock_lids() -> Sheet:
    sheet = Sheet(64, 28)
    for x in (15, 49):
        lid = oval(sheet.xx + 0.5, sheet.yy + 0.5, x, 14, 12.4, 10.4)
        sheet.put(lid < 0, INK)
        sheet.put(lid < -1.5, BRASS[2])
        sheet.put((lid < -1.5) & (sheet.yy < 9), BRASS[3])
    return sheet


def pendulum() -> Sheet:
    """The clock's pendulum; it swings about the middle of its first row."""
    sheet = Sheet(44, 150)
    x = 22.0
    sheet.put((np.abs(sheet.xx - x + 0.5) < 2) & (sheet.yy < 118), BRASS[2])
    solid(sheet, np.hypot(sheet.xx - x + 0.5, sheet.yy - 126) - 18, BRASS, 12)
    return sheet


def pieces(lying: str, wall_at: str, props: str, art: str) -> dict[str, tuple]:
    """This room's files (see `bake.pieces`)."""
    from functools import partial

    out: dict[str, tuple] = {
        f"{lying}/stair_tread@2x.png": (tread, "a wide worn oak stair's tread"),
        f"{lying}/stair_landing@2x.png": (partial(landing, 192, 615), "a stair's landing of worn oak boards"),
        f"{lying}/stair_top@2x.png": (partial(landing, 192, 618), "a stair's top floor of worn oak boards"),
        f"{lying}/stair_scarf@2x.png": (scarf, "a huge striped red and gold scarf lying down three steps, moth-eaten"),
        f"{wall_at}/stairwell@2x.png": (wall, "a stairwell's wall of big dressed stones with a painted red line"),
        f"{wall_at}/stair_front@2x.png": (front, "a panelled oak stair's front"),
        f"{wall_at}/roof_door@2x.png": (door, "a stone doorway blown open on a stormy night over slate roofs"),
        f"{wall_at}/roof_door_over@2x.png": (door_over, "the upper part of that doorway: the night over the far roofs"),
        f"{wall_at}/sleepy_clock@2x.png": (clock, "a long case clock with a sleepy face"),
        f"{wall_at}/clock_pupils@2x.png": (clock_pupils, "a clock face's two pupils"),
        f"{wall_at}/clock_lids@2x.png": (clock_lids, "a clock face's two brass eyelids, shut"),
        f"{wall_at}/sleepy_pendulum@2x.png": (pendulum, "a brass pendulum"),
    }
    for seed in (1, 2, 3):
        out[f"{lying}/stair_books_{seed}@2x.png"] = (partial(books_up, seed), "three huge books laid as steps")
    return out
