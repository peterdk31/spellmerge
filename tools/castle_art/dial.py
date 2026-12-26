# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The floor of the Snuffer's round: a clock's face let into the marble, an hour for each of its twelve candles. It has
no hands; what goes round it is the Snuffer. Dull and worn all over, so nothing of it looks like a warning."""
from __future__ import annotations

import numpy as np

from .kit import Sheet, apart, noise, ramp

# Where the candles stand about its middle (world units), on the outer edge of the hours.
RX, RY = 230.0, 150.0
SIZE = (1072, 712)
_HOURS = ("XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI")
_DARK = ramp("#170f16", "#1e141b", "#281a22", "#33232a")
_PALE = ramp("#3f2a2c", "#4b3332", "#573d39", "#644843")
_RED = ramp("#33141a", "#41191e", "#4e2023", "#5b2828")
_INLAY = ramp("#3d2817", "#5c3f20", "#7a572a", "#94703a")
_QUIET = ramp("#38251f", "#432d23")
_WIDE = {"I": 0.034, "V": 0.082, "X": 0.082}


def _hour(turn: np.ndarray, radius: np.ndarray, name: str) -> np.ndarray:
    """Where the letters of an hour are: `turn` from its middle (in shares of the radius, along the ring), read from the middle."""
    gap = 0.014
    wide = sum(_WIDE[c] for c in name) + gap * (len(name) - 1)
    out = np.zeros(turn.shape, bool)
    up = (radius - 0.66) / 0.17
    held = (up > 0) & (up < 1)
    x = -wide / 2
    for c in name:
        w = _WIDE[c]
        at = (turn - x) / w
        ends = np.minimum(np.abs(at - 0.16), np.abs(at - 0.84)) < 0.2
        serif = held & ends & ((up < 0.09) | (up > 0.91))
        if c == "I":
            out |= held & (np.abs(at - 0.5) < 0.3)
            out |= held & (at > -0.1) & (at < 1.1) & ((up < 0.09) | (up > 0.91))
        elif c == "V":
            out |= held & ((np.abs(at - (0.5 - 0.34 * up)) < 0.13) | (np.abs(at - (0.5 + 0.34 * up)) < 0.07))
            out |= serif & (up > 0.5)
        else:
            out |= held & ((np.abs(at - (0.84 - 0.68 * up)) < 0.13) | (np.abs(at - (0.16 + 0.68 * up)) < 0.07)) | serif
        x += w + gap
    return out


def dial() -> Sheet:
    wide, high = SIZE
    sheet = Sheet(wide, high)
    x, y = (sheet.xx - wide / 2 + 0.5) / 2 / RX, (sheet.yy - high / 2 + 0.5) / 2 / RY
    radius, turn = np.hypot(x, y), np.arctan2(x, -y)
    vein = np.clip(1 - np.abs(noise(high, wide, 110, 71, 3) - 0.5) * 16, 0, 1)
    cloud = noise(high, wide, 60, 72, 2)
    stone = lambda mask, colours, lift=0.0: sheet.put(mask, colours[np.clip((0.35 + cloud * 2.4 + vein * 1.5 + lift).astype(int), 0, 3)])  # noqa: E731
    stone(radius < 1.14, _DARK)
    stone((radius < 1.06) & (radius >= 0.93), _RED)
    stone((radius < 0.9) & (radius >= 0.59), _PALE)
    # The face: a rose of twelve points, two reds and the dark, as a compass is inlaid.
    stone(radius < 0.56, _DARK)
    step = np.pi / 6
    for points, long, half in ((12, 0.53, 0.5), (4, 0.53, 0.62)):
        share = 2 * np.pi / points
        off = np.mod(turn + share / 2, share) - share / 2
        reach = np.abs(off) / (share / 2)
        edge = long * half / (half + reach * (1 - half) * 2.2 + reach * 0.9)
        ray = (radius < edge) & (radius > 0.13)
        stone(ray & (off < 0), _RED if points == 12 else _PALE, 0.3)
        stone(ray & (off >= 0), _DARK if points == 12 else _RED, 0.0)
        line = ray & ((np.abs(off) * radius < 0.0035) | (edge - radius < 0.011))
        sheet.put(line, _DARK[0] * 0.7)
    stone(radius < 0.13, _PALE)
    metal = noise(high, wide, 24, 73, 2)
    brass = lambda mask: sheet.put(mask, _INLAY[np.clip((metal * 3.6 - 0.2).astype(int), 0, 3)])  # noqa: E731
    worn = noise(high, wide, 11, 74, 2)
    for at, thick in ((1.135, 0.008), (0.915, 0.011), (0.575, 0.009), (0.13, 0.008)):
        brass((np.abs(radius - at) < thick) & (worn > 0.27))
        sheet.put((radius > at + thick) & (radius < at + thick + 0.006), _DARK[0] * 0.7)
    minute = np.abs(np.mod(turn + step / 10, step / 5) - step / 10) * radius
    brass((minute < 0.0045) & (radius > 0.93) & (radius < 0.965) & (worn > 0.33))
    for n, name in enumerate(_HOURS):
        off = np.mod(turn - n * step + np.pi, 2 * np.pi) - np.pi
        near = np.abs(off) < step / 2
        letters = _hour(np.where(near, off * 0.75, 9.0), radius, name)
        # Trodden nearly out: eleven foes' warnings are read over them (the owner, 2026-12-26).
        sheet.put(letters & (worn > 0.34), _QUIET[np.clip((metal * 2.4 - 0.1).astype(int), 0, 1)])
    # Where its hands were pinned.
    hole = np.hypot(sheet.xx - wide / 2, sheet.yy - high / 2)
    sheet.put(hole < 13, _INLAY[1])
    sheet.put(hole < 9, _DARK[0] * 0.5)
    # Its round, four hundred years of it: the foot has ground a dull track between the hours and the candles.
    track = np.abs(radius - 0.985 - (noise(high, wide, 50, 75, 2) - 0.5) * 0.05)
    scrape = noise(high, wide, 5, 76)
    sheet.times((track < 0.026) & (scrape > 0.42), 0.84)
    sheet.times((track > 0.026) & (track < 0.031) & (scrape > 0.5), 1.18)
    # Cracks from when it was dropped in, and its joints.
    for a, bend in ((0.62, 0.5), (3.6, -0.4), (5.0, 0.3)):
        way = np.mod(turn - a - (noise(high, wide, 40, int(a * 10), 3) - 0.5) * 0.35 - bend * (radius - 0.5) + np.pi, 2 * np.pi) - np.pi
        sheet.put((np.abs(way) * radius < 0.0034) & (radius > 0.2) & (radius < 1.13), _DARK[0] * 0.6)
    edge = apart(radius < 1.14)
    sheet.put((edge < 0) & (edge > -3), _DARK[0] * 0.6)
    return sheet
