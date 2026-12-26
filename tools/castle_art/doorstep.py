# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle from outside (CS8a): its wall, the door whose top nobody sees, the cat flap in it, what the flap shows as it
opens, and what lies on the step. Painted for the gardens' evening: cold stone and a dark door, brass, and one warm light."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .kit import BRASS, INK, IRON, Sheet, block, capsule, chance, hx, moved, noise, oval, polygon, ramp, solid, union

# The front: art pixels. The door's middle is the picture's, its foot the last row.
WIDE, HIGH = 1920, 448
DOOR, JAMB = 236, 50
# The flap's way: half as wide as it is, and how high its round top begins.
WAY, SPRINGS, TALL = 74, 116, 190
STRIP = 400

SLATE = ramp("#1a1c3a", "#272b52", "#343a66", "#444c7c", "#606a98")
PLANK = ramp("#1b1030", "#2a1942", "#392455", "#4b316b", "#64458a")
MOSS = ramp("#16302f", "#1f4640", "#2f6254", "#4a8068")
GLOW = ramp("#6e2b1e", "#b85a24", "#e8973a", "#ffc65e", "#fff0b0", "#fffbe0")
SHADE = hx("#100a14")


def _arch(sheet: Sheet, x: float, foot: float, half: float, springs: float) -> np.ndarray:
    """A round-topped way standing on `foot`: below 0 in it."""
    off, up = np.abs(sheet.xx - x), foot - sheet.yy
    return np.maximum(np.where(up < springs, off - half, np.hypot(off, up - springs) - half), -up - 1)


def front() -> Sheet:
    """The wall and the door, whole: baked into the room's floor."""
    sheet = Sheet(WIDE, HIGH)
    xx, yy = sheet.xx, sheet.yy
    middle = WIDE / 2
    everywhere = np.ones_like(xx, bool)
    # Courses of blocks as long as a hedge.
    course, long = 80, 196
    row = np.floor(yy / course)
    shifted = xx + np.mod(row, 2) * long / 2
    column = np.floor(shifted / long)
    along, down = np.mod(shifted, long), np.mod(yy, course)
    tone = chance(column, row) * 1.5 + noise(HIGH, WIDE, 70, 3, 3) * 2.6 - 0.6
    sheet.put(everywhere, SLATE[np.clip(tone.astype(int), 0, 2)])
    ragged = (noise(HIGH, WIDE, 9, 4) - 0.5) * 4
    sheet.put((down + ragged > 4) & (down + ragged < 8), SLATE[3])
    sheet.put((along + ragged > 4) & (along + ragged < 7) & (down > 6), SLATE[3])
    sheet.put((along + ragged < 3) | (down + ragged < 3), hx("#0f1026"))
    # Moss at its foot, damp running down from it.
    damp = noise(HIGH, WIDE, 60, 9, 3)
    for least, shade in ((70, 0), (46, 1), (22, 2)):
        sheet.put((HIGH - yy < least * (0.4 + damp * 1.2)) & (noise(HIGH, WIDE, 7, 10) > 0.42), MOSS[shade])
    _ivy(sheet)
    _door(sheet, middle)
    # Up into the dark, and off into it at either end.
    for least, by in ((250, 0.82), (170, 0.78), (100, 0.7), (44, 0.55), (14, 0.3)):
        sheet.times(yy < least + (damp - 0.5) * 44, by)
    for least, by in ((190, 0.8), (110, 0.72), (50, 0.5)):
        sheet.times(np.minimum(xx, WIDE - 1 - xx) < least + (damp - 0.5) * 60, by)
    return sheet


def _ivy(sheet: Sheet) -> None:
    """Nobody has cut it back since the shears went."""
    xx, yy = sheet.xx, sheet.yy
    dice = np.random.default_rng(12)
    for foot, lean, most in ((372, -30, 560), (330, 40, 420), (1604, 44, 600), (1660, -34, 470)):
        x, y = float(foot), float(HIGH)
        points = [(x, y)]
        while HIGH - y < most:
            x += lean * 0.12 + dice.uniform(-14, 14)
            y -= dice.uniform(18, 34)
            points.append((x, y))
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            around = (slice(max(0, int(y1) - 6), int(y0) + 8), slice(int(min(x0, x1)) - 8, int(max(x0, x1)) + 8))
            stem = capsule(xx[around], yy[around], x0, y0, x1, y1, 3, 3) < 0
            sheet.pixels[around][stem] = (*hx("#121327"), 255)
        for x0, y0 in points:
            for _ in range(int(9 * (1.15 - (HIGH - y0) / most))):
                at, up, size = x0 + dice.normal(0, 26), y0 + dice.normal(0, 16), dice.uniform(6, 11)
                a, b, c, d = int(max(0, up - 14)), int(max(1, up + 14)), int(max(0, at - 14)), int(min(WIDE, at + 14))
                if b <= a or a >= HIGH:
                    continue
                lx, ly = xx[a:b, c:d] - at, yy[a:b, c:d] - up
                leaf = np.abs(lx) * 0.9 + np.abs(ly + np.abs(lx) * 0.4) < size
                sheet.pixels[a:b, c:d][leaf] = (*(hx("#10182a")), 255)
                leaf = np.abs(lx) * 0.9 + np.abs(ly + np.abs(lx) * 0.4) < size - 1.6
                sheet.pixels[a:b, c:d][leaf] = (*MOSS[int(dice.integers(0, 3))], 255)
                sheet.pixels[a:b, c:d][leaf & (lx < 0) & (ly < 0)] = (*MOSS[int(dice.integers(1, 4))], 255)


def _door(sheet: Sheet, middle: float) -> None:
    xx, yy = sheet.xx, sheet.yy
    across = xx - middle
    off = np.abs(across)
    # The jambs, each stone of them as high as a lamp.
    jamb = (off >= DOOR) & (off < DOOR + JAMB)
    sheet.put((off >= DOOR - 3) & (off < DOOR + JAMB + 4), INK)
    stone = np.minimum(off - DOOR, DOOR + JAMB - off)
    tone = 1.9 + (stone > 6) * 0.7 + (across < 0) * (off > DOOR + JAMB - 12) * 0.9 - (off < DOOR + 10) * 0.8 + (noise(HIGH, WIDE, 34, 20, 2) - 0.5) * 1.4
    sheet.put(jamb, SLATE[np.clip(tone.astype(int), 0, 4)])
    sheet.put(jamb & (np.mod(yy + 24, 124) < 3), INK)
    sheet.put(jamb & (np.mod(yy + 24, 124) >= 3) & (np.mod(yy + 24, 124) < 5), SLATE[4])
    # The door: planks, their grain, and two bands of iron.
    leaf = off < DOOR - 3
    plank = np.floor((across + DOOR) / 79)
    at = np.mod(across + DOOR, 79)
    grain = nd.gaussian_filter1d(noise(HIGH, WIDE, 5, 21), 22, axis=0) + (noise(HIGH, WIDE, 90, 22, 2) - 0.5) * 0.3
    tone = 0.9 + chance(plank, plank * 0 + 5) * 0.9 + (grain - 0.5) * 5
    sheet.put(leaf, PLANK[np.clip(tone.astype(int), 0, 3)])
    sheet.put(leaf & (at < 3), hx("#0d0718"))
    sheet.put(leaf & (at >= 3) & (at < 5), PLANK[4])
    sheet.times(leaf & (off > DOOR - 34), 0.66)
    sheet.times(leaf & (yy < 340), 0.92)
    for top, high in ((302, 40), (40, 40)):
        band = leaf & (np.abs(yy - top) < high / 2)
        sheet.put(leaf & (np.abs(yy - top - 5) < high / 2 + 4), hx("#0d0718"))
        sheet.put(band, IRON[2])
        sheet.put(band & (yy < top - high / 2 + 4), IRON[4])
        sheet.put(band & (yy > top + high / 2 - 5), IRON[1])
        for stud in range(-3, 4):
            around = np.hypot(across - stud * 66, yy - top)
            sheet.put(around < 10, INK)
            sheet.put(around < 8, IRON[3])
            sheet.put(np.hypot(across - stud * 66 + 2, yy - top + 3) < 3, IRON[4])
    # A kick plate of brass along its foot, dull, scratched by claws.
    kick = leaf & (yy > HIGH - 74)
    metal = 1.2 + (noise(HIGH, WIDE, 40, 23, 2) - 0.5) * 2.2 + (yy < HIGH - 69) * 1.6
    sheet.put(kick, (BRASS * np.array([0.8, 0.72, 0.8]))[np.clip(metal.astype(int), 0, 4)])
    sheet.put(leaf & (yy > HIGH - 78) & (yy <= HIGH - 74), hx("#0d0718"))
    for x in (-196, -184, -172, 150, 163, 178):
        scratch = np.abs(across - x - (yy - HIGH + 40) * 0.34) < 1.3
        sheet.put(kick & scratch & (yy > HIGH - 62) & (yy < HIGH - 14), hx("#2a1a1c"))
    for x in (-220, -110, 110, 220):
        sheet.put(np.hypot(across - x, yy - HIGH + 64) < 4, BRASS[3])
    _flap_frame(sheet, middle)
    # Up there it is lost in the dark: its top is out of every picture from the step, and in the hall's behind it.
    lost = np.floor((yy + (noise(HIGH, WIDE, 40, 41, 3) - 0.5) * 34) / 14) / 9
    sheet.pixels[..., :3] *= np.clip(lost, 0, 1)[..., None]


def _flap_frame(sheet: Sheet, middle: float) -> None:
    """The one thing on it of a staff's size."""
    way = _arch(sheet, middle, HIGH, WAY, SPRINGS)
    ring = np.maximum(way - 22, -way)
    sheet.times(moved(way < 24, 5, 7) & (way >= 22), 0.6)
    solid(sheet, ring, BRASS, 11, (0.1, 0.4, 0.72, 0.93))
    sheet.put(np.abs(way - 14) < 1, BRASS[1])
    for angle in (-2.75, -2.05, -np.pi / 2, -1.1, -0.4):
        x, y = middle + np.cos(angle) * (WAY + 11), HIGH - SPRINGS + np.sin(angle) * (WAY + 11)
        sheet.put(np.hypot(sheet.xx - x, sheet.yy - y) < 4.4, BRASS[0])
        sheet.put(np.hypot(sheet.xx - x + 1, sheet.yy - y + 1) < 2.4, BRASS[4])
    sheet.clear(way < 0)


def front_strip() -> Sheet:
    """The middle of `front`, over who steps in at the flap."""
    whole = front()
    strip = Sheet(STRIP, HIGH)
    left = (WIDE - STRIP) // 2
    strip.pixels[:] = whole.pixels[:, left:left + STRIP]
    return strip


def flap() -> Sheet:
    """The flap, shut, hung from its top: brass round dark leather, a paw print worn into it. Its hinge: the first row."""
    sheet = Sheet(WAY * 2 + 4, TALL)
    x, foot = sheet.wide / 2, TALL - 1
    way = _arch(sheet, x, foot, WAY - 2, SPRINGS)
    solid(sheet, way, BRASS * 0.86, 8, (0.1, 0.4, 0.72, 0.93))
    inner = way + 13
    sheet.put(inner < 2, INK)
    hide = 1.3 + (noise(sheet.high, sheet.wide, 26, 31, 3) - 0.5) * 2.4 + (sheet.xx < x - 30) * 0.5
    leather = ramp("#2a1420", "#3f1f28", "#5a2d30", "#744038")
    sheet.put(inner < 0, leather[np.clip(hide.astype(int), 0, 3)])
    pad = union([oval(sheet.xx, sheet.yy, x, 118, 22, 17), oval(sheet.xx, sheet.yy, x, 126, 25, 12)], 4)
    toes = np.min([oval(sheet.xx, sheet.yy, x + dx, 118 - up, 8, 11) for dx, up in ((-28, 22), (-11, 35), (11, 35), (28, 22))], axis=0)
    paw = np.minimum(pad, toes)
    sheet.put((paw < 2) & (inner < 0), leather[0])
    sheet.put(paw < 0, BRASS[1])
    sheet.put(moved(paw < 0, -1, -2) & (paw < -2), BRASS[2])
    sheet.put((inner < 0) & (inner > -4) & (np.mod(np.round(sheet.yy + sheet.xx), 9) < 4), BRASS[1])
    return sheet


def inside() -> Sheet:
    """What is behind it: a hall with every candle lit."""
    sheet = Sheet(WAY * 2 + 4, TALL)
    x, foot = sheet.wide / 2, TALL - 1
    way = _arch(sheet, x, foot, WAY, SPRINGS)
    far = np.hypot((sheet.xx - x) / 0.9, (sheet.yy - foot + 62) / 1.24)
    ragged = (noise(sheet.high, sheet.wide, 12, 33, 2) - 0.5) * 9
    sheet.put(way < 0, GLOW[np.clip((5.6 - (far + ragged) / 19).astype(int), 1, 5)])
    sheet.put((way < 0) & (way > -5), GLOW[0])
    sheet.put((way < 0) & (sheet.yy > foot - 15), GLOW[2])
    sheet.put((way < 0) & (sheet.yy > foot - 15) & (sheet.yy < foot - 12), GLOW[1])
    return sheet


def _crutch(xx: np.ndarray, yy: np.ndarray, x: float, foot: float) -> np.ndarray:
    legs = [capsule(xx, yy, x, foot - 4, x, foot - 38, 5, 4), capsule(xx, yy, x, foot - 38, x - 13, foot - 66, 4, 3.6), capsule(xx, yy, x, foot - 38, x + 13, foot - 66, 4, 3.6),
        capsule(xx, yy, x - 13, foot - 66, x - 13, foot - 118, 3.6, 3.6), capsule(xx, yy, x + 13, foot - 66, x + 13, foot - 118, 3.6, 3.6), capsule(xx, yy, x - 13, foot - 82, x + 13, foot - 82, 3.4, 3.4)]
    pad = [capsule(xx, yy, x - 24, foot - 124, x + 24, foot - 124, 10, 10), capsule(xx, yy, x + 22, foot - 120, x + 34, foot - 112, 5, 3)]
    return np.min(legs + pad, axis=0)


def _cane(xx: np.ndarray, yy: np.ndarray, x: float, foot: float) -> np.ndarray:
    hook = np.abs(np.hypot(xx - x - 15, yy - foot + 104) - 15) - 5
    hook = np.where((yy > foot - 104) & (xx < x + 15), 99, hook)
    return np.min([capsule(xx, yy, x, foot - 1, x, foot - 12, 0.6, 4), capsule(xx, yy, x, foot - 10, x, foot - 104, 3.8, 4.4), hook, capsule(xx, yy, x + 30, foot - 104, x + 30, foot - 94, 5, 4)], axis=0)


def crutch() -> Sheet:
    """The Crutch against the light: black, its edge burnt."""
    sheet = Sheet(84, 140)
    return _against_light(sheet, _crutch(sheet.xx, sheet.yy, 38, sheet.high - 2))


def cane() -> Sheet:
    sheet = Sheet(64, 128)
    return _against_light(sheet, _cane(sheet.xx, sheet.yy, 18, sheet.high - 2))


def _against_light(sheet: Sheet, shape: np.ndarray) -> Sheet:
    sheet.put(shape < 1.6, hx("#8a3d1e"))
    sheet.put(shape < 0, SHADE)
    return sheet


def eyes_big() -> Sheet:
    """The Crutch's eyes, under heavy lids."""
    return _eyes(24, 7, 5, True)


def eyes_small() -> Sheet:
    return _eyes(13, 4.2, 4.6, False)


def _eyes(apart_by: float, wide: float, high: float, heavy: bool) -> Sheet:
    sheet = Sheet(int(apart_by + wide * 2 + 6), int(high * 2 + 6))
    x, y = sheet.wide / 2 - 0.5, sheet.high / 2 - 0.5
    for side in (-1, 1):
        white = oval(sheet.xx, sheet.yy, x + side * apart_by / 2, y, wide, high) < 0
        sheet.put(white, hx("#fff3cf"))
        if heavy:
            sheet.clear(white & (sheet.yy < y - 1 + side * (sheet.xx - x) * 0.05))
    return sheet


# ---- What falls out of it onto the step

FALL = (1040, 440)


def light_fall() -> Sheet:
    """The light as it lies over the mat, down the step and out along the path: brightest in its middle, spent at its end.
    White: the scene gives it its colour."""
    sheet = Sheet(*FALL)
    ragged = noise(FALL[1], FALL[0], 22, 41, 2) - 0.5
    aside = np.abs(sheet.xx - sheet.wide / 2) + ragged * 16
    # Down on the path, past the landing's edge, it has had further to spread.
    below = sheet.yy >= LANDING
    half = WAY + sheet.yy * 0.5 + below * 16
    into = np.clip((half - aside) / (30 + sheet.yy * 0.42), 0, 1)
    spent = np.clip((FALL[1] - 6 - sheet.yy + ragged * 60) / (FALL[1] * 0.62), 0, 1)
    shines = into * (0.55 + 0.45 * into) * spent
    # The step's front turns away from it.
    shines[(sheet.yy >= LANDING) & (sheet.yy < LANDING + RISE)] *= 0.4
    tone = np.floor(shines * 9 + (noise(FALL[1], FALL[0], 5, 43) - 0.5) * 0.7).clip(0, 9)
    sheet.pixels[..., :3] = 255
    sheet.pixels[..., 3] = tone * 21
    return sheet


def long_shade(which: str) -> Sheet:
    """One of the two, thrown down the steps by the light behind it: thin at its foot, broad at its head."""
    shape, high, x = (_crutch, 134, 0.0) if which == "crutch" else (_cane, 124, 8.0)
    sheet = Sheet(300, 400)
    # Its foot at the top, its head far away and wide.
    along = sheet.yy / sheet.high
    wide = 1.05 + along * 1.9
    xx, yy = (sheet.xx - sheet.wide / 2) / wide + x, high - along * (high + 4)
    sheet.put(shape(xx, yy, 0.0, high) < 0, (0, 0, 0))
    return sheet


# ---- The step

# The landing before the door, as deep as the mat, and the front of its one step.
LANDING, RISE = 196, 24
STEPS = (1180, LANDING + RISE + 4)


def steps() -> Sheet:
    """The landing the mat lies on and one step down from it, worn hollow in its middle by one pair of boots."""
    sheet = Sheet(*STEPS)
    xx, yy = sheet.xx, sheet.yy
    middle = STEPS[0] / 2
    off = np.abs(xx - middle)
    half = middle - 4
    here = off < half
    grain = noise(STEPS[1], STEPS[0], 40, 51, 3)
    edge = LANDING - 2 + 5 * np.exp(-((xx - middle) / 190) ** 2)
    foot = LANDING + RISE
    row = np.floor(yy / 66)
    slab = xx + row * 71
    up = here & (yy < edge)
    tone = 2.0 + (grain - 0.5) * 2.6 + chance(np.floor(slab / 171), row) * 0.7
    sheet.put(up, SLATE[np.clip(tone.astype(int), 1, 3)])
    sheet.put(up & ((np.mod(slab, 171) < 3) | (np.mod(yy, 66) < 3)) & (yy < LANDING - 12), hx("#0f1026"))
    sheet.put(here & (yy >= edge - 5) & (yy < edge), SLATE[4])
    front_ = here & (yy >= edge) & (yy < foot)
    sheet.put(front_, SLATE[np.clip((0.9 + (grain - 0.5) * 2).astype(int), 0, 1)])
    sheet.put(here & (yy >= edge) & (yy < edge + 5), hx("#0f1026"))
    sheet.put(front_ & (np.mod(xx, 171) < 3), hx("#0f1026"))
    sheet.put(here & (off > half - 4) & (yy < foot), INK)
    sheet.put(here & (yy >= foot - 8) & (yy < foot) & (noise(STEPS[1], STEPS[0], 7, 52) > 0.5) & (off > 200), MOSS[1])
    # Its shade on the ground.
    sheet.put((off < half + 4) & (yy >= foot), hx("#0b1420"))
    return sheet


LETTERS = {
    "G": (" ### ", "#   #", "#    ", "#  ##", "#   #", "#   #", " ### "),
    "O": (" ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "),
    "A": (" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"),
    "W": ("#   #", "#   #", "#   #", "# # #", "# # #", "## ##", "#   #"),
    "Y": ("#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  "),
    " ": ("  ",) * 7,
}


def mat() -> Sheet:
    """The doormat. Straw, trodden, and it means it."""
    wide, high = 560, 176
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    straw = ramp("#4a3524", "#6b4d2c", "#8a6736", "#a98446")
    rim = np.minimum(np.minimum(xx, wide - 1 - xx), np.minimum(yy, high - 1 - yy)) - (noise(high, wide, 7, 61) * 11)
    lies = rim > 0
    pile = noise(high, wide, 4, 62) * 1.7 + noise(high, wide, 60, 63, 2) * 2.4 + np.mod(yy, 6) * 0.06 - 0.5
    sheet.put(lies, straw[np.clip(pile.astype(int), 0, 3)])
    inner = np.minimum(np.minimum(xx, wide - 1 - xx), np.minimum(yy, high - 1 - yy))
    ink = np.abs(inner - 19) < 3
    size = 11
    text = "GO AWAY"
    x = (wide - sum(len(LETTERS[c][0]) + 1 for c in text) * size + size) / 2
    for letter in text:
        rows = LETTERS[letter]
        for r, line in enumerate(rows):
            for c, cell in enumerate(line):
                if cell == "#":
                    ink |= (xx >= x + c * size) & (xx < x + (c + 1) * size) & (yy >= 49 + r * size) & (yy < 49 + (r + 1) * size)
        x += (len(rows[0]) + 1) * size
    trodden = noise(high, wide, 5, 64) * 0.6 + noise(high, wide, 46, 65, 2) * 0.62 < 0.79
    sheet.put(lies & ink & trodden, hx("#23141c"))
    sheet.put(lies & (rim < 2), straw[0])
    sheet.put(moved(lies, 2, 4) & ~lies, hx("#0b1420"))
    return sheet


def boots() -> Sheet:
    """The boots he gardens in: he has not, for a long while. One of them stands, the other lets its shaft hang."""
    sheet = Sheet(330, 306)
    hide = ramp("#191026", "#2b1c3c", "#402b55", "#5a3f72", "#83659c")
    mud = ramp("#2a1c1c", "#40292a", "#573a30")
    _boot(sheet, 196, 26, 32, hide, mud)
    _boot(sheet, 84, -36, 92, hide, mud)
    sheet.outline()
    return sheet


def _boot(sheet: Sheet, x: float, lean: float, high: float, hide: np.ndarray, mud: np.ndarray) -> None:
    xx, yy = sheet.xx, sheet.yy
    foot = sheet.high - 14
    sole = np.maximum(capsule(xx, yy, x - 32, foot - 6, x + 96, foot - 6, 12, 12), yy - foot)
    solid(sheet, sole, mud * 1.25, 5)
    shaft = polygon(xx, yy, [(x - 40, foot - 14), (x - 36, foot - 120), (x - 44 + lean, high + 2), (x + 46 + lean, high - 4), (x + 42, foot - 118), (x + 42, foot - 14)])
    toe = capsule(xx, yy, x + 8, foot - 36, x + 78, foot - 32, 34, 24)
    leg = np.maximum(union([shaft, toe], 9), yy - foot + 10)
    solid(sheet, leg, hide, 24, (0.02, 0.4, 0.74, 0.95))
    for up, long in ((86, 34), (72, 44), (100, 26)):
        crease = np.abs(yy - foot + up - 7 * np.sin((xx - x + 30) / 24)) < 1.5
        sheet.put((leg < -3) & crease & (np.abs(xx - x) < long), hide[0])
    top = oval(xx, yy, x + 1 + lean, high, 48, 15)
    solid(sheet, top, hide * 1.15, 5)
    sheet.put(top < -6, SHADE)
    sheet.put((leg < -1) & (foot - yy < 34 + 12 * np.sin(xx / 13)) & (noise(sheet.high, sheet.wide, 6, 71) > 0.42), mud[1])
    strap = np.abs(yy - foot + 146 + (xx - x) * 0.08) < 8
    sheet.put((leg < 0) & strap, hide[0])
    solid(sheet, np.abs(block(sheet, x + 14, foot - 147, 26, 24)[0]) - 3, BRASS, 3)


def lantern() -> Sheet:
    """A lantern on the wall as big as a hut, on its iron arm. Its flame is a light of the room's."""
    sheet = Sheet(170, 270)
    xx, yy = sheet.xx, sheet.yy
    x = 85.0
    arm = np.min([capsule(xx, yy, x, 6, x, 40, 6, 6), np.abs(np.hypot(xx - x, yy - 48) - 12) - 4], axis=0)
    solid(sheet, arm, IRON * 1.2, 5)
    roof = polygon(xx, yy, [(x, 54), (x + 22, 70), (x + 70, 96), (x + 74, 106), (x - 74, 106), (x - 70, 96), (x - 22, 70)])
    solid(sheet, roof, IRON * 1.3, 12)
    glass = polygon(xx, yy, [(x - 56, 106), (x + 56, 106), (x + 42, 226), (x - 42, 226)])
    far = np.hypot((xx - x) / 0.8, (yy - 184) / 1.3)
    sheet.put(glass < 0, GLOW[np.clip((5.3 - far / 15).astype(int), 0, 4)])
    for side in (-1, 0, 1):
        bar = np.abs(xx - x - side * (56 - (yy - 106) * 0.117)) < (4.4 if side else 2.4)
        sheet.put((glass < 4) & bar, IRON[1])
    sheet.put((glass < 0) & (np.abs(yy - 166) < 2.4), IRON[1])
    flame = np.maximum(oval(xx, yy, x, 196, 11, 28), -(yy - 150) * 1.0 + 0)
    sheet.put(flame < 0, GLOW[5])
    solid(sheet, block(sheet, x, 234, 104, 18)[0], IRON * 1.3, 6)
    solid(sheet, polygon(xx, yy, [(x - 30, 243), (x + 30, 243), (x, 264)]), IRON * 1.2, 6)
    sheet.outline()
    return sheet
