# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The broom cupboard (content/rooms/castle/castle_cupboard): boards, a rail of hooks with a name under each, what hangs
on them, and the one that is empty."""
from __future__ import annotations

from functools import partial

import numpy as np
from scipy import ndimage as nd

from .kit import BRASS, CHINA, INK, IRON, IVORY, PAPER, RED, ROBE, WOOD, Sheet, block, capsule, chance, hx, noise, oval, polygon, ramp, shades, solid, union
from .walls import HIGH

WIDE = 512
PINE = ramp("#261619", "#3d2424", "#59372e", "#7a4f3a", "#a4714c")
# How high the rail of hooks hangs (art pixels down the wall), and where a hook's own middle is on a hung thing's sheet.
RAIL = 68
HUNG = (200, 300)
HOOK = (100.0, 22.0)


def boards_wall() -> Sheet:
    """A length of the cupboard's wall: rough boards on end, a rail for hooks, years of soap at its foot."""
    sheet = Sheet(WIDE, HIGH)
    xx, yy = sheet.xx, sheet.yy
    board = 64
    column = np.floor(xx / board)
    along = np.mod(xx, board)
    grain = nd.gaussian_filter1d(noise(HIGH, WIDE, 4, 501, wraps=True), 16, axis=0)
    tone = 1.05 + chance(column, np.full_like(column, 3)) * 0.9 + (grain - 0.5) * 7
    sheet.put(np.ones_like(xx, bool), PINE[np.clip(tone, 0, 2).astype(int)])
    sheet.put(along < 2, INK)
    sheet.times((along >= 2) & (along < 4), 1.25)
    for c in range(WIDE // board):
        for y in (40 + (c * 97) % 60, 250 + (c * 61) % 70):
            knot = oval(xx, yy, c * board + 20 + (c * 37) % 26, y, 6, 10)
            sheet.put(knot < 0, PINE[0])
            sheet.put(np.abs(knot + 1) < 1, PINE[2])
    rail = (yy >= RAIL - 15) & (yy < RAIL + 15)
    sheet.put(rail, PINE[np.select([yy < RAIL - 11, yy < RAIL + 9], [4, 3], 1)])
    sheet.times(rail & (nd.gaussian_filter1d(noise(HIGH, WIDE, 3, 503, wraps=True), 12, axis=1, mode="wrap") > 0.53), 0.86)
    sheet.times((yy >= RAIL + 15) & (yy < RAIL + 21), 0.55)
    foot = yy > HIGH - 30
    sheet.put(foot, PINE[np.select([yy < HIGH - 26, yy > HIGH - 5], [3, 0], 1)])
    for least, by in ((66, 0.8), (30, 0.7)):
        sheet.times(yy < least + (noise(HIGH, WIDE, 34, 504, wraps=True) - 0.5) * 20, by)
    return sheet


def flags() -> Sheet:
    """The cupboard's floor: square bricks, warm, worn hollow where the door is."""
    wide, brick = 512, 64
    sheet = Sheet(wide, wide)
    xx, yy = sheet.xx, sheet.yy
    row = np.floor(yy / brick)
    shifted = np.mod(xx + np.mod(row, 2) * brick / 2, wide)
    column = np.floor(shifted / brick)
    along, down = np.mod(shifted, brick), np.mod(yy, brick)
    clay = ramp("#33201f", "#402825", "#4d312b", "#5b3c33")
    tone = chance(column, row) * 2.0 + noise(wide, wide, 70, 511, 3, wraps=True) * 1.8 - 0.1
    sheet.put(np.ones_like(xx, bool), clay[np.clip(tone, 0, 3).astype(int)])
    sheet.times((down >= 3) & (down < 4.4) | (along >= 3) & (along < 4.2), 1.14)
    corner = np.minimum(along, brick - along) + np.minimum(down, brick - down) + (noise(wide, wide, 7, 512) - 0.5) * 8
    sheet.put((corner < 9) | (along < 3) | (down < 3), hx("#1d1214"))
    return sheet


# ---- Names

# The letters the plates need, five rows of three (M, W: five) each.
_LETTERS = {
    "A": ("010", "101", "111", "101", "101"), "B": ("110", "101", "110", "101", "110"), "C": ("011", "100", "100", "100", "011"),
    "D": ("110", "101", "101", "101", "110"), "E": ("111", "100", "110", "100", "111"), "H": ("101", "101", "111", "101", "101"),
    "L": ("100", "100", "100", "100", "111"), "M": ("10001", "11011", "10101", "10001", "10001"), "N": ("1001", "1101", "1011", "1001", "1001"),
    "O": ("010", "101", "101", "101", "010"), "P": ("110", "101", "110", "100", "100"), "R": ("110", "101", "110", "101", "101"),
    "S": ("011", "100", "010", "001", "110"), "T": ("111", "010", "010", "010", "010"), "U": ("101", "101", "101", "101", "111"),
    " ": ("00", "00", "00", "00", "00"),
}


def plate(name: str, polished: bool = False) -> Sheet:
    """A brass plate with a name cut in it. `polished`: somebody still wipes it."""
    size = 3
    wide = sum(len(_LETTERS[letter][0]) + 1 for letter in name) * size - size
    sheet = Sheet(wide + 28, 5 * size + 20)
    solid(sheet, block(sheet, sheet.wide / 2 - 0.5, sheet.high / 2 - 0.5, sheet.wide - 4, sheet.high - 4, 0, 3)[0], BRASS * (1.08 if polished else 0.78), 4)
    x, y = 14, 10
    for letter in name:
        for r, row in enumerate(_LETTERS[letter]):
            for c, dot in enumerate(row):
                if dot == "1":
                    here = (sheet.xx >= x + c * size) & (sheet.xx < x + (c + 1) * size) & (sheet.yy >= y + r * size) & (sheet.yy < y + (r + 1) * size)
                    sheet.put(here, INK)
        x += (len(_LETTERS[letter][0]) + 1) * size
    for side in (6, sheet.wide - 7):
        sheet.put(np.hypot(sheet.xx - side, sheet.yy - sheet.high / 2 + 0.5) < 2, BRASS[0])
    return sheet


# ---- What hangs


def _hook(sheet: Sheet) -> None:
    x, y = HOOK
    solid(sheet, oval(sheet.xx, sheet.yy, x, y - 6, 9, 11), IRON * 1.3, 5)
    solid(sheet, np.min([capsule(sheet.xx, sheet.yy, x, y - 2, x, y + 10, 4, 4), capsule(sheet.xx, sheet.yy, x, y + 12, x + 11, y + 10, 4, 4), capsule(sheet.xx, sheet.yy, x + 11, y + 10, x + 13, y, 4, 3)], axis=0), IRON * 1.5, 4)


def _hung(sheet: Sheet, shape: np.ndarray, colours: np.ndarray, rim: float = 7, **kw: object) -> None:
    solid(sheet, shape, colours, rim, **kw)  # type: ignore[arg-type]


def mop() -> Sheet:
    sheet = Sheet(*HUNG)
    xx, yy = sheet.xx, sheet.yy
    x = HOOK[0]
    _hung(sheet, capsule(xx, yy, x, 36, x - 3, 190, 5, 6), WOOD * 1.1, 5)
    strings = [capsule(xx, yy, x - 3 + k * 5, 188, x - 3 + k * 11 + 3 * np.sin(k), 262 + 9 * np.cos(k * 1.7), 7, 5) for k in range(-4, 5)]
    for strand in strings:
        _hung(sheet, strand, CHINA * np.array([0.72, 0.64, 0.58]), 5)
    _hung(sheet, block(sheet, x - 3, 190, 58, 18, 0, 6)[0], RED * 0.8, 6)
    _hook(sheet)
    return sheet


def apron() -> Sheet:
    sheet = Sheet(*HUNG)
    xx, yy = sheet.xx, sheet.yy
    x = HOOK[0]
    _hung(sheet, np.abs(oval(xx, yy, x, 58, 20, 32)) - 2.6, PAPER * 0.7, 3)
    cloth = polygon(xx, yy, [(x - 22, 84), (x + 20, 84), (x + 26, 130), (x + 58, 142), (x + 50, 268), (x + 14, 276), (x - 24, 270), (x - 54, 262), (x - 58, 146), (x - 28, 130)])
    inside = cloth < 0
    folds = np.sin((xx - x + (yy - 90) * 0.06) / 8) * 0.4 + 0.5 - (xx - x) / 190
    linen = PAPER * np.array([0.74, 0.7, 0.68])
    sheet.put(inside, shades(folds, linen, (0.08, 0.3, 0.62, 1.0)))
    sheet.put((cloth >= 0) & (cloth < 2), INK)
    pocket = block(sheet, x, 196, 58, 42)[0]
    sheet.put(inside & (np.abs(pocket) < 1.4), linen[0])
    sheet.put(inside & (np.hypot(xx - x - 26, (yy - 236) * 1.3) + 4 * np.sin(yy) < 14), RED[1])
    _hook(sheet)
    return sheet


def pan() -> Sheet:
    sheet = Sheet(*HUNG)
    xx, yy = sheet.xx, sheet.yy
    x = HOOK[0]
    _hung(sheet, capsule(xx, yy, x, 40, x, 120, 7, 8), WOOD, 6)
    tin = polygon(xx, yy, [(x - 28, 116), (x + 28, 116), (x + 54, 208), (x - 54, 208)])
    _hung(sheet, tin, RED * 0.86, 9)
    sheet.put((tin < -8) & (yy > 130), RED[1] * 0.8)
    sheet.put((np.abs(yy - 204) < 3) & (tin < 0), IRON[4])
    _hook(sheet)
    return sheet


def duster() -> Sheet:
    sheet = Sheet(*HUNG)
    xx, yy = sheet.xx, sheet.yy
    x = HOOK[0]
    _hung(sheet, capsule(xx, yy, x, 38, x, 150, 5, 7), BRASS * 0.85, 5)
    plume = ramp("#241a26", "#43303c", "#6b4d55", "#967178", "#c5a09b")
    for k, (dx, y, long) in enumerate(((-34, 214, 20), (34, 214, 20), (-20, 236, 24), (20, 236, 24), (0, 250, 26), (-26, 190, 18), (26, 190, 18), (0, 194, 28))):
        _hung(sheet, oval(xx, yy, x + dx, y, 17, long), plume * (0.88 + 0.04 * (k % 4)), 9)
    _hung(sheet, block(sheet, x, 158, 30, 16, 0, 5)[0], BRASS, 5)
    _hook(sheet)
    return sheet


def empty_hook() -> Sheet:
    """The Old Broom's hook. It hung there so long that the wall behind it is still clean: its outline, pale."""
    sheet = Sheet(HUNG[0], 288)
    xx, yy = sheet.xx, sheet.yy
    x = HOOK[0]
    head = polygon(xx, yy, [(x - 17, 164), (x + 17, 164), (x + 32, 190), (x + 44, 266), (x + 22, 274), (x + 2, 268), (x - 20, 275), (x - 45, 264), (x - 32, 190)])
    ghost = np.minimum(capsule(xx, yy, x, 40, x, 168, 7, 8), nd.gaussian_filter(head, 1.5) + 2.2 * np.sin(xx / 3.4) * (yy > 240))
    pale = ramp("#5e3b30", "#6a4436", "#754d3c")
    grain = nd.gaussian_filter1d(noise(288, HUNG[0], 4, 521), 14, axis=0)
    # Under the rail only: the rail was wiped.
    here = (ghost < 0) & (yy > 40)
    sheet.put(here, pale[np.clip(1.4 + (grain - 0.5) * 8, 0, 2).astype(int)])
    # The boards' seams go on through it: it is the wall, not a broom.
    sheet.put(here & (np.abs(np.mod(xx - x, 64) - 32) < 1.2), PINE[0])
    # The dust that settled round it.
    sheet.put((ghost >= 0) & (ghost < 3.4) & (yy > 40) & (noise(288, HUNG[0], 5, 522) > 0.32), PINE[0])
    _hook(sheet)
    return sheet


def coat() -> Sheet:
    """An old robe of his, gone at the elbows: it hangs down past the skirting."""
    sheet = Sheet(*HUNG)
    xx, yy = sheet.xx, sheet.yy
    x = HOOK[0]
    robe = polygon(xx, yy, [(x - 14, 34), (x + 16, 34), (x + 50, 70), (x + 64, 190), (x + 44, 194), (x + 62, 286), (x + 20, 294), (x - 16, 286), (x - 56, 294), (x - 44, 190), (x - 62, 186), (x - 46, 70)])
    inside = robe < 0
    folds = np.sin((xx - x) / (6.5 + yy / 60)) * 0.4 + 0.42 - (xx - x) / 170
    sheet.put((robe >= 0) & (robe < 2.2), INK)
    sheet.put(inside, shades(folds, ROBE, (0.06, 0.36, 0.7, 1.0)))
    patch = block(sheet, x + 22, 226, 30, 28, 0.2)[0]
    sheet.put(inside & (patch < 0), RED[1])
    sheet.put(inside & (np.abs(patch + 2.5) < 1) & (np.mod(xx + yy, 7) < 4), BRASS[3])
    _hook(sheet)
    return sheet


# ---- What stands and lies


def bucket() -> Sheet:
    """A bucket on its foot, a rag over its rim. Its foot's middle: 12 pixels over the last row."""
    sheet = Sheet(150, 156)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 75.0, 144.0
    solid(sheet, np.abs(oval(xx, yy, x, foot - 84, 56, 46)) - 2.6, IRON * 1.5, 3)
    tin = ramp("#241d24", "#453a42", "#6f5f64", "#9a878a", "#cbbab4")
    side = polygon(xx, yy, [(x - 58, foot - 86), (x + 58, foot - 86), (x + 42, foot - 4), (x + 20, foot), (x - 20, foot), (x - 42, foot - 4)])
    light = 1.04 - ((xx - x + 20) / 62) ** 2 * 1.15
    sheet.put(side < 0, shades(light, tin, (0.1, 0.42, 0.78, 1.0)))
    for y in (foot - 60, foot - 22):
        sheet.put((side < 0) & (np.abs(yy - y - 3 + ((xx - x) / 50) ** 2 * 3) < 1.6), tin[0])
    solid(sheet, oval(xx, yy, x, foot - 86, 59, 14), tin, 4)
    sheet.put(oval(xx, yy, x, foot - 85, 52, 10) < 0, hx("#1b1218"))
    rag = union([capsule(xx, yy, x + 22, foot - 92, x + 34, foot - 58, 14, 11), capsule(xx, yy, x + 34, foot - 58, x + 28, foot - 44, 10, 5)], 5)
    solid(sheet, rag, RED, 8)
    sheet.outline()
    return sheet


def soap() -> Sheet:
    """A cake of yellow soap, a bench by now: worn hollow in the middle. Its foot's middle: 12 pixels over the last row."""
    sheet = Sheet(170, 92)
    xx, yy = sheet.xx, sheet.yy
    x, foot = 85.0, 80.0
    cake = ramp("#6b4424", "#9c6c34", "#c79a4e", "#e4c376", "#f7e6ae")
    solid(sheet, block(sheet, x, foot - 23, 144, 46, 0, 12)[0], cake * 0.86, 9)
    top = np.maximum(block(sheet, x, foot - 44, 144, 34, 0, 13)[0], -99)
    solid(sheet, top, cake, 6)
    sheet.put(np.abs(oval(xx, yy, x, foot - 43, 48, 9)) < 1.2, cake[1])
    sheet.outline()
    return sheet


def matchbox() -> Sheet:
    """A matchbox half open, a red sock for a blanket: somebody sleeps here. Flat, walked over."""
    sheet = Sheet(250, 130)
    tray, u, v = block(sheet, 125, 64, 212, 92, 0.05, 3)
    solid(sheet, tray, WOOD * 0.9, 4)
    bed = block(sheet, 125, 64, 196, 76, 0.05, 3)[0]
    sheet.put(bed < 0, WOOD[1] * 0.8)
    solid(sheet, np.maximum(bed + 5, u - 20), RED * 0.84, 8)
    sheet.put((bed < -7) & (np.mod(u, 26) < 6) & (u < 16), RED[3])
    solid(sheet, block(sheet, 189, 67, 40, 58, 0.05, 10)[0], PAPER * 0.8, 9)
    return sheet


def saucer() -> Sheet:
    """A saucer set down for whoever comes by: what heals here stands in it (gameplay/feel/fountain_pool.gd)."""
    sheet = Sheet(260, 208)
    xx, yy = sheet.xx, sheet.yy
    china = CHINA * np.array([0.7, 0.62, 0.58])
    solid(sheet, oval(xx, yy, 130, 104, 122, 94), china, 10)
    ring = oval(xx, yy, 130, 104, 122, 94)
    sheet.put(np.abs(ring + 15) < 2.4, RED[2])
    sheet.put(np.abs(ring + 21) < 1, BRASS[2])
    solid(sheet, oval(xx, yy, 130, 104, 88, 67), china * 0.86, 6, lined=False)
    crack = np.abs(xx - 212 - np.abs(np.mod(yy, 16) - 8) * 0.7 + (yy - 60) * 0.2) < 1
    sheet.put(crack & (ring < -2) & (yy > 40) & (yy < 92), china[0])
    return sheet


def lantern() -> Sheet:
    """The stable lantern that hangs in there, lit, on its cord. It swings about the middle of its first row."""
    sheet = Sheet(84, 210)
    xx, yy = sheet.xx, sheet.yy
    x = 42.0
    sheet.put((np.abs(xx - x) < 1.6) & (yy < 96), WOOD[2])
    solid(sheet, np.abs(oval(xx, yy, x, 108, 15, 16)) - 2.4, IRON * 1.5, 3)
    solid(sheet, polygon(xx, yy, [(x - 11, 116), (x + 11, 116), (x + 26, 134), (x - 26, 134)]), BRASS * 0.86, 6)
    glass = block(sheet, x, 160, 44, 52, 0, 9)[0]
    sheet.put(glass < 0, hx("#f2b25a"))
    sheet.put(oval(xx, yy, x, 164, 14, 20) < 0, hx("#ffe39a"))
    sheet.put(oval(xx, yy, x, 168, 6, 13) < 0, hx("#fffbe0"))
    sheet.put((glass >= 0) & (glass < 2), INK)
    for dx in (-22, -8, 8, 22):
        sheet.put((np.abs(xx - x - dx) < 1.3) & (np.abs(yy - 160) < 27), IRON[1])
    solid(sheet, block(sheet, x, 191, 56, 14, 0, 4)[0], BRASS * 0.9, 5)
    return sheet


def pieces(lying: str, wall: str, props: str, art: str) -> dict[str, tuple]:
    """This room's files (see `bake.pieces`)."""
    out: dict[str, tuple] = {
        f"{lying}/bricks@2x.png": (flags, "a small room's floor of warm square bricks"),
        f"{lying}/matchbox@2x.png": (matchbox, "an open matchbox made up as a bed with a red blanket"),
        f"{lying}/saucer@2x.png": (saucer, "a huge china saucer with a red and gold ring, cracked"),
        f"{wall}/cupboard_boards@2x.png": (boards_wall, "a cupboard's wall of rough boards with a rail for hooks"),
        f"{wall}/hook_empty@2x.png": (empty_hook, "an empty iron hook, a broom's clean pale outline on the wall under it"),
        f"{wall}/cupboard_lantern@2x.png": (lantern, "a lit stable lantern on a cord"),
        f"{props}/castle_bucket/bucket@2x.png": (bucket, "a huge tin bucket with a red rag over its rim"),
        f"{props}/castle_soap/soap@2x.png": (soap, "a huge cake of yellow soap worn hollow"),
    }
    for draw, what in ((mop, "a mop"), (apron, "a stained linen apron"), (pan, "a red dustpan"), (duster, "a feather duster"), (coat, "a patched violet robe")):
        out[f"{wall}/hung_{draw.__name__}@2x.png"] = (draw, f"{what} hanging from an iron hook")
    for name in PLATES:
        out[f"{wall}/plate_{name.lower().replace(' ', '_')}@2x.png"] = (partial(plate, name, name == "OLD BROOM"), f"a small brass plate that says {name}")
    return out


PLATES = ("MOP", "APRON", "PAN", "DUSTER", "COAT", "OLD BROOM")
