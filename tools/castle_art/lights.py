# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The one big light each of three dark halls has (content/rooms/README.md, "The castle's halls"): the Corridor's moonlit
window at its one end, the Post Room's sorting lamp, the Round's clock glass with the moon behind it; and how a window's
light lies on the floor before it."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .kit import BRASS, INK, IRON, IVORY, MOON, Sheet, block, capsule, noise, oval, polygon, ramp, shades, solid
from .walls import HIGH

FRAME = ramp("#1f141b", "#36262c", "#523c40", "#75594f", "#a07d64")
# The window's light on the floor, and how far aside its far end lies from its near one.
FALL = (168, 300)
GLASS = ramp("#59627a", "#8b93a4", "#b9bdc0", "#dedccf", "#f7f2df")
# The clock glass: half as wide as it is, and where its hands point (turns from the top; the moon shines through
# from outside, so they are seen from behind).
ROUND, HANDS = 122.0, ((0.045, 0.56, 7.0), (-0.115, 0.84, 4.6))
ROUND_AT = (150.0, 160.0)


def tall_window() -> Sheet:
    """A window as high as the wall, a full moon low in it: leaded panes, two of them gone."""
    wide = 212
    sheet = Sheet(wide, HIGH)
    xx, yy = sheet.xx, sheet.yy
    middle = wide / 2
    off = np.abs(xx - middle)
    hole = np.where(yy > 96, off - 72, np.hypot(off * (1 + np.clip(96 - yy, 0, 96) / 240), yy - 96) - 72)
    hole = np.maximum(hole, yy - 322)
    solid(sheet, np.maximum(hole - 24, -hole), FRAME, 10)
    pane = hole < 0
    cloud = noise(HIGH, wide, 70, 511, 3)
    moon = np.hypot(xx - 84, yy - 156)
    near = np.exp(-((moon / 120) ** 2))
    sheet.put(pane, MOON[np.clip((0.35 + cloud * 1.7 + near * 2.3).astype(int), 0, 3)])
    sheet.put(pane & (moon < 33), MOON[4])
    sheet.put(pane & (moon < 33) & (noise(HIGH, wide, 15, 512) > 0.62), MOON[4] * 0.9)
    lead = (np.abs(off - 24) < 1.8) | (np.mod(yy - 96, 45) < 3.2)
    sheet.put(pane & lead, INK)
    # A pane gone, its splinters still in the lead.
    for x, y in ((24, 276), (-48, 231)):
        gone = pane & ~lead & (np.abs(xx - middle - x - 23) < 22) & (yy > y - 1) & (yy < y + 46) & (noise(HIGH, wide, 9, 513 + x) + np.abs(yy - y - 22) / 60 < 0.72)
        sheet.put(gone, MOON[0] * 0.7)
    solid(sheet, block(sheet, middle, 334, 204, 24)[0], FRAME, 6)
    below = (yy > 346) & (off < 92)
    sheet.put(below, FRAME[np.where(yy < 352, 0, 1)])
    sheet.put(below & (np.abs(off - 74) < 1.4), FRAME[0])
    # Dust on its sill.
    sheet.put((np.abs(yy - 323 - noise(HIGH, wide, 12, 516) * 4) < 2.4) & (off < 88), FRAME[4])
    return sheet


def window_fall() -> Sheet:
    """That window's light on the floor, straight out from under it, as a mirrored hall never flips it: its panes, softer
    and paler the farther. White: the scene gives it its colour."""
    wide, high = FALL
    sheet = Sheet(wide, high)
    down = sheet.yy / high
    along = (sheet.xx - wide / 2) / (136 + 22 * down) + 0.5
    ragged = (noise(high, wide, 26, 521, 2) - 0.5) * 0.12
    inside = (along > 0.02 + ragged) & (along < 0.98 + ragged) & (down < 0.97 + ragged)
    lead = 0.018 + down * 0.02
    bars = (np.abs(along - 1 / 3) < lead) | (np.abs(along - 2 / 3) < lead) | (np.abs(np.mod(down * 5 + 0.5, 1) - 0.5) < 0.07)
    # An arch at its far end, as the window has one.
    inside &= (down < 0.8) | (np.hypot((along - 0.5) * 2, (down - 0.8) / 0.18) < 1)
    sheet.put(inside & ~bars, (255, 255, 255))
    sheet.pixels[..., 3] *= np.select([down < 0.2, down < 0.4, down < 0.6, down < 0.8], [1.0, 0.8, 0.62, 0.45], 0.28)
    return sheet


def _hands(across: np.ndarray, down: np.ndarray, size: float, thicker: float = 1.0) -> np.ndarray:
    """Below 0 in the clock's hands, about its middle."""
    out = np.hypot(across, down) - 0.075 * size * thicker
    for turn, long, thick in HANDS:
        way = np.array([np.sin(turn * 2 * np.pi), -np.cos(turn * 2 * np.pi)]) * size
        out = np.minimum(out, capsule(across, down, -way[0] * 0.16, -way[1] * 0.16, way[0] * long, way[1] * long, thick * thicker, thick * 0.35 * thicker))
        out = np.minimum(out, np.hypot(across - way[0] * long * 0.7, down - way[1] * long * 0.7) - thick * 1.5 * thicker)
    return out


def clock_glass() -> Sheet:
    """A tower clock's round milk glass from the inside, the moon behind it: iron hands and hours, black against it."""
    wide = 300
    sheet = Sheet(wide, HIGH)
    x, y = ROUND_AT
    across, down = sheet.xx - x, sheet.yy - y
    far = np.hypot(across, down)
    solid(sheet, np.abs(far - ROUND - 13) - 13, FRAME, 9)
    turn = np.arctan2(across, -down) / (2 * np.pi)
    sheet.put((np.abs(far - ROUND - 13) < 12) & (np.abs(np.mod(turn * 24 + 0.5, 1) - 0.5) < 0.03), INK)
    glass = far < ROUND
    moon = np.exp(-(((across + 34) ** 2 + (down + 30) ** 2) / 78**2))
    sheet.put(glass, GLASS[np.clip((0.75 + moon * 3.3 + (noise(HIGH, wide, 46, 531, 3) - 0.5) * 1.8).astype(int), 0, 4)])
    hour = np.abs(np.mod(turn * 12 + 0.5, 1) - 0.5) / 12 * 2 * np.pi * far
    quarter = np.abs(np.mod(turn * 4 + 0.5, 1) - 0.5) < 0.12
    minute = np.abs(np.mod(turn * 60 + 0.5, 1) - 0.5) / 60 * 2 * np.pi * far
    sheet.put(glass & (hour < np.where(quarter, 5.0, 3.0)) & (far > ROUND * np.where(quarter, 0.66, 0.72)) & (far < ROUND * 0.86), INK)
    sheet.put(glass & (minute < 1.1) & (far > ROUND * 0.9), INK)
    for at in (0.885, 0.62):
        sheet.put(glass & (np.abs(far - ROUND * at) < 1.3), IRON[1])
    # A crack, from the glass's edge.
    sheet.put(glass & (np.abs(across - 52 - np.sin(down / 9) * 4 + down * 0.5) < 1) & (down > 26), GLASS[0] * 0.8)
    sheet.put(_hands(across, down, ROUND) < 0, INK)
    sheet.put(np.hypot(across + 2, down + 2) < 4, BRASS[3])
    return sheet


def clock_fall() -> Sheet:
    """The clock glass's light on the floor, its hands' shade in it. White: the scene gives it its colour."""
    wide, high = 420, 250
    sheet = Sheet(wide, high)
    across, down = (sheet.xx - wide / 2) / (wide / 2 - 8), (sheet.yy - high / 2) / (high / 2 - 8)
    ragged = (noise(high, wide, 24, 541, 2) - 0.5) * 0.08
    far = np.hypot(across, down) + ragged
    turn = np.arctan2(across, -down) / (2 * np.pi)
    hour = np.abs(np.mod(turn * 12 + 0.5, 1) - 0.5) / 12 * 2 * np.pi * far
    dark = (_hands(across * 100, down * 100, 100.0, 1.25) < 0) | ((hour < 0.035) & (far > 0.68) & (far < 0.86))
    sheet.put((far < 1) & ~dark, (255, 255, 255))
    sheet.pixels[..., 3] *= np.select([far < 0.62, far < 0.86], [1.0, 0.75], 0.45)
    return sheet


def sorting_lamp() -> Sheet:
    """The lamp letters were sorted by, hung out of the dark on two chains: a brass bar, a green glass shade as wide as
    a parcel, the light full under it."""
    wide, high = 260, 236
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    x, brim = wide / 2, 176.0
    for side in (-1, 1):
        chain = np.abs(xx - x - side * (30 + (brim - 58 - yy) * 0.32)) < np.where(np.mod(yy, 12) < 7, 2.6, 1.3)
        sheet.put(chain & (yy < brim - 54), BRASS[np.where(np.mod(yy, 12) < 7, 2, 1)])
    bulb = oval(xx, yy, x, brim + 2, 92, 17)
    sheet.put(bulb < 0, IVORY[4])
    sheet.put((bulb < 0) & (yy > brim + 9), IVORY[3])
    glass = ramp("#143428", "#1f5a3c", "#358a4c", "#74bd62", "#d6eb9a")
    shade = nd.gaussian_filter(polygon(xx, yy, [(x - 116, brim), (x - 100, brim - 34), (x - 56, brim - 58), (x + 56, brim - 58), (x + 100, brim - 34), (x + 116, brim)]), 2)
    low = (yy - brim + 58) / 58
    sheet.put(shade < 0, shades(0.3 + low * 0.66 - ((xx - x + 20) / 150) ** 2, glass, (0.12, 0.4, 0.68, 0.92)))
    for side in (-0.8, -0.28, 0.28, 0.8):
        sheet.put((shade < 0) & (np.abs(xx - x - side * (56 + 58 * low)) < 1.3), BRASS[1])
    solid(sheet, block(sheet, x, brim, 238, 9)[0], BRASS, 4)
    solid(sheet, block(sheet, x, brim - 60, 124, 12)[0], BRASS, 5)
    # A letter pinned to it: the last one he meant to answer.
    letter, along, across = block(sheet, x + 78, brim + 26, 46, 32, 0.1, 1)
    solid(sheet, letter, IVORY * 0.86, 2)
    sheet.put((np.abs(across + 14 - (22 - np.abs(along)) * 0.7) < 1) & (letter < -1), IVORY[1])
    sheet.outline()
    return sheet


def pieces(wall: str, lying: str, post: str) -> dict[str, tuple]:
    """These files (see `bake.pieces`)."""
    return {
        f"{wall}/tall_window@2x.png": (tall_window, "a tall leaded window with a full moon low in it, two panes broken"),
        f"{lying}/window_fall@2x.png": (window_fall, "a tall window's light lying slanted on a floor, its bars in it, white"),
        f"{wall}/clock_glass_moon@2x.png": (clock_glass, "a tower clock's round milk glass seen from inside, the moon behind it, iron hands and hours black against it"),
        f"{lying}/clock_fall@2x.png": (clock_fall, "a round clock glass's light on a floor, the shade of its hands in it, white"),
        f"{post}/sorting_lamp@2x.png": (sorting_lamp, "a wide green glass lamp hung on two chains, lit, a letter pinned to its brim"),
    }
