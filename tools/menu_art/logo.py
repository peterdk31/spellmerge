# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The logo, `Spellmerge` as two words poured out of one ladle: round strokes joined softly, so
where the words come near each other they run together, and two drips run from the l's into the
lower word."""

from __future__ import annotations

from typing import Sequence

import numpy as np

from .draw import OUTLINE, PALETTE, Point, dither, grid, grown, layered_noise, rgb, segment

# Each letter: its width, and its strokes on a cell with the baseline at 0 and y up (the x-height 10,
# the ascender 17, the descender -6).
GLYPHS: dict[str, tuple[float, list[list[Point]]]] = {
    "S": (9.5, [[(8.6, 14.6), (6.6, 16.4), (3, 16.4), (0.8, 14), (1.4, 11), (4.6, 9.2), (7.6, 7.4), (8.8, 4.4),
                 (7, 1.2), (3.6, 0.4), (0.6, 2.4)]]),
    "p": (9.5, [[(1, 9.6), (1, -7)],
                [(1, 7.6), (3.6, 9.8), (6.8, 9.2), (8.4, 6), (7.6, 2), (4.6, 0.2), (1.2, 2)]]),
    "e": (9.5, [[(1.2, 5.2), (8.2, 5.6), (7.4, 8.8), (4.6, 10), (1.8, 8.4), (0.8, 5), (2, 1.6), (5, 0.2),
                 (8.2, 1.8)]]),
    "l": (4.2, [[(1, 16.8), (1, 2.4), (2.8, 0.4)]]),
    "m": (14, [[(1, 9.8), (1, 0.2)],
               [(1, 7.6), (3.6, 9.8), (6, 8.4), (6.4, 0.2)],
               [(6.4, 7.6), (9, 9.8), (11.6, 8.4), (12, 0.2)]]),
    "r": (7.4, [[(1, 9.8), (1, 0.2)], [(1, 6.8), (3.4, 9.6), (6.4, 9.4)]]),
    "g": (9.6, [[(8.2, 9.6), (8.2, -3), (6.4, -6), (3, -6.2), (0.8, -4.6)],
                [(8.2, 7.4), (5.6, 9.8), (2.4, 9.2), (0.8, 6), (1.6, 2), (4.4, 0.4), (8, 2.2)]]),
}
# The box it is drawn in (layout units) before it is cut to what is drawn.
TOP = -8
BOX = (236, 160)
# The words: (text, left, baseline, size, how much it rises to the right).
WORDS = [("Spell", 9, 74, 3.95, 0.03), ("merge", 11, 122, 3.35, 0.03)]
# The drips: (x, from, to, radius).
DRIPS = [(134, 70, 92, 2.6), (158, 70, 92, 2.2)]
LETTER_GAP = 1.9
STROKE_RADIUS = 1.28
STROKE_MELT = 3.4
DRIP_MELT = 6


def curve(points: list[Point]) -> list[Point]:
    """A smooth way through the points (Catmull-Rom), four steps a stretch; strokes of under four
    points stay straight."""
    if len(points) < 4:
        return points
    ends = [points[0], *points, points[-1]]
    out: list[Point] = []
    for i in range(1, len(ends) - 2):
        for k in range(4):
            t = k / 4
            out.append(tuple(
                0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3)
                for a, b, c, d in zip(ends[i - 1], ends[i], ends[i + 1], ends[i + 2])))
    return out + [points[-1]]


def _melted(field: np.ndarray, distance: np.ndarray, melt: float) -> np.ndarray:
    """A soft union of two distance fields: they run together within `melt`."""
    h = np.clip(0.5 + 0.5 * (field - distance) / melt, 0, 1)
    return field * (1 - h) + distance * h - melt * h * (1 - h)


def _letters(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """Each point's distance to the lettering's edge, negative inside it."""
    field = np.full(x.shape, 99.0)
    for text, left, baseline, size, rise in WORDS:
        at = left
        for letter in text:
            width, strokes = GLYPHS[letter]
            for stroke in strokes:
                placed = [(at + a * size, baseline - b * size - (at + a * size) * rise) for a, b in curve(stroke)]
                for start, end in zip(placed, placed[1:]):
                    distance, _ = segment(x, y, start, end)
                    field = _melted(field, distance - STROKE_RADIUS * size, STROKE_MELT)
            at += (width + LETTER_GAP) * size
    for drip_x, y0, y1, radius in DRIPS:
        distance, along = segment(x, y, (drip_x, y0), (drip_x, y1))
        distance = distance - radius * (1 - 0.35 * np.sin(along * np.pi))  # thinner in its middle
        field = _melted(field, distance, DRIP_MELT)
    return field


def _ramp() -> np.ndarray:
    """The colours from the top of the logo to its foot: gold, fire, void, ice."""
    return np.array([
        PALETTE["spark"][2], PALETTE["spark"][1], PALETTE["fire"][2], PALETTE["fire"][1],
        PALETTE["void"][1] * 1.05, PALETTE["void"][1] * 0.8 + PALETTE["mana"][1] * 0.25,
        PALETTE["mana"][2] * 0.95, PALETTE["ice"][1]])


def logo() -> np.ndarray:
    """The logo (rows, columns, RGBA), cut to what is drawn."""
    x, y = grid(0, TOP, *BOX)
    field = _letters(x, y)
    inside = field < 0
    slope_y, slope_x = np.gradient(field)
    light = -slope_x * 0.55 - slope_y * 0.75
    depth = np.clip(-field / 5, 0, 1)

    # The colour changes down the logo along a wavy line.
    wave = y + 3.2 * np.sin(x * 0.085) + 2 * np.sin(x * 0.19 + 1)
    down = np.clip((wave - 14) / 112, 0, 1)
    step = np.clip(np.floor(down * 8 + dither(*down.shape) * 0.55), 0, 7).astype(int)
    colour = _ramp()[step] * np.where(depth < 0.75, np.where(light > 0.22, 1.0, 0.74), 0.93)[..., None]
    shine = inside & (depth < 0.62) & (depth > 0.2) & (light > 0.55)
    colour[shine] = colour[shine] * 0.35 + 0.65
    speckle = inside & (layered_noise(x * 0.5, y * 0.5, 5, 2) > 0.74)
    colour[speckle] = colour[speckle] * 1.15

    outline = inside.copy()
    for _ in range(3):
        outline = grown(outline)
    shadow = np.zeros(inside.shape, bool)
    for drop in range(1, 9):
        shadow[drop:] |= outline[:-drop]

    picture = np.zeros(inside.shape + (4,))
    picture[shadow] = (*rgb("0b0913"), 1)
    picture[outline] = (*OUTLINE, 1)
    picture[inside] = np.concatenate([np.clip(colour[inside], 0, 1), np.ones((inside.sum(), 1))], 1)
    picture[..., :3] = np.round(picture[..., :3] * 51) / 51
    rows, columns = np.where(picture[..., 3] > 0)
    picture = picture[rows.min():rows.max() + 1, columns.min():columns.max() + 1]
    return (picture * 255 + 0.5).astype("u1")
