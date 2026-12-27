# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Who lives in the big teacup (docs/milestones/wizards-castle.md, "Who lives in the cup"; content/lodgers): each one's
body, upright, its foot at the picture's bottom middle, bare of its eyes (the game draws those), and what hangs on it."""
from __future__ import annotations

import math

import numpy as np

from .kit import BRASS, INK, PAPER, RED, SILVER, WOOD, Sheet, block, capsule, hx, noise, ramp, solid, union

LODGERS = "content/lodgers"
WIDE, HIGH = 64, 136
# The foot, and the middle between the eyes.
FOOT = (32.0, 134.0)
HONEY = ramp("#5c2c0e", "#9a5516", "#d58a22", "#f2bb48", "#ffe9a0")
SUGAR = ramp("#71839a", "#a9bac9", "#d8e3ea", "#f3f8fa", "#ffffff")
CHAR = ramp("#1b161d", "#33292f", "#51434a", "#7a6769", "#ab9791")
PALE = ramp("#5e4030", "#94694a", "#c99a6c", "#e6c391", "#f8e4bb")
WAXED = WOOD * 1.45


def _up(length: float) -> float:
    """The picture's row `length` up from the foot."""
    return FOOT[1] - length


def stirrer() -> Sheet:
    """A tiny tea wand: a silver stem with tea up to half its height, a sugar lump for a head."""
    s = Sheet(WIDE, HIGH)
    x = FOOT[0]
    stem = capsule(s.xx, s.yy, x, FOOT[1] - 3, x, _up(96), 3.8, 3.2)
    solid(s, stem, SILVER, 4)
    s.times((stem < 0) & (s.yy > _up(52)), (0.78, 0.52, 0.34))
    lump = block(s, x, _up(102), 33, 31, 0.08, 3)[0]
    solid(s, lump, SUGAR, 7)
    s.put((lump < -2.5) & (noise(HIGH, WIDE, 2.2, 7) > 0.7), SUGAR[1])
    # A corner of it has gone into somebody's tea.
    bite = np.hypot(s.xx - x - 15, s.yy - _up(116))
    s.clear(bite < 7)
    s.put((bite >= 7) & (bite < 8.6) & (lump < 0), INK)
    solid(s, block(s, x, _up(80), 14, 5, 0.0, 2)[0], PAPER, 3)
    return s


def label() -> Sheet:
    """A tea bag's label on its string: red, a gold ring on it."""
    s = Sheet(20, 30)
    s.put(capsule(s.xx, s.yy, 10, 1, 10, 13, 0.9, 0.9) < 0, PAPER[3])
    solid(s, block(s, 10, 20, 16, 16, 0.0, 1)[0], RED, 3)
    s.put(np.abs(np.hypot(s.xx - 10, s.yy - 20) - 3.4) < 1, BRASS[4])
    return s


def dipper() -> Sheet:
    """A honey dipper: a wooden stick with a ribbed head, honey run over its crown, a button and a coin stuck to it."""
    s = Sheet(WIDE, HIGH)
    x = FOOT[0]
    solid(s, capsule(s.xx, s.yy, x, FOOT[1] - 4, x, _up(100), 4.2, 4.2), WOOD * 1.15, 5)
    for up, half in ((70, 10), (78.5, 15), (87, 18.5), (95.5, 19.5), (104, 17), (112, 11)):
        solid(s, block(s, x, _up(up), 2 * half, 7.6, 0.0, 3)[0], WAXED, 4)
    honey = union([capsule(s.xx, s.yy, x - 8, _up(114), x + 8, _up(115), 7.5, 7), capsule(s.xx, s.yy, x + 11, _up(112), x + 14.5, _up(91), 3.8, 2.8), capsule(s.xx, s.yy, x - 12, _up(112), x - 15, _up(103), 3.4, 2.4)], 3)
    solid(s, honey, HONEY, 6)
    solid(s, np.hypot(s.xx - x + 1, s.yy - _up(58)) - 6.6, RED, 5)
    for side in (-1.8, 1.8):
        s.put(np.hypot(s.xx - x + 1 - side, s.yy - _up(58)) < 1.1, INK)
    solid(s, np.hypot(s.xx - x - 17, s.yy - _up(82)) - 6, BRASS, 5)
    return s


def scrap() -> Sheet:
    """The corner of a letter, a line of ink on it."""
    s = Sheet(20, 20)
    solid(s, block(s, 10, 10, 13, 11, 0.4, 1)[0], PAPER, 4)
    s.put(capsule(s.xx, s.yy, 7, 9, 13, 11.4, 0.7, 0.7) < 0, INK)
    return s


def match() -> Sheet:
    """A match burnt halfway: a pale square stick, black from its middle up, its head curled over, an ember in it."""
    s = Sheet(WIDE, HIGH)
    x = FOOT[0]
    stick = block(s, x, _up(48), 8.6, 94, 0.0, 1)[0]
    solid(s, stick, PALE, 3)
    burnt = s.yy + 5 * noise(HIGH, WIDE, 5, 4) < _up(66) + 2.5
    solid(s, np.where(burnt, stick, 9), CHAR, 3, lined=False)
    head = union([capsule(s.xx, s.yy, x, _up(92), x - 1, _up(107), 10.5, 10), capsule(s.xx, s.yy, x - 1, _up(110), x + 7, _up(122), 8, 4.6), capsule(s.xx, s.yy, x + 7, _up(122), x + 17, _up(119), 4.4, 2)], 3)
    solid(s, head, CHAR, 8, (-0.1, 0.25, 0.6, 0.92))
    for dx, up, r in ((6, 112, 2.6), (15, 119, 1.8), (-7, 106, 1.5), (1, 72, 1.5)):
        at = np.hypot(s.xx - x - dx, s.yy - _up(up))
        s.put(at < r, hx("#e0592f"))
        s.put(at < r - 1.1, hx("#ffa23c"))
    return s


def pieces() -> dict:
    return {
        f"{LODGERS}/stirrer/body@2x.png": (stirrer, "a tiny silver tea wand standing up, brown with tea up to its middle, a lump of white sugar for a head with a corner gone"),
        f"{LODGERS}/stirrer/label@2x.png": (label, "a red tea bag label on a piece of string"),
        f"{LODGERS}/dipper/body@2x.png": (dipper, "a wooden honey dipper standing up, honey run over its ribbed head, a red button and a coin stuck to it"),
        f"{LODGERS}/dipper/scrap@2x.png": (scrap, "the torn corner of a letter"),
        f"{LODGERS}/match/body@2x.png": (match, "a match standing up, burnt black from its middle, its head curled over with embers in it"),
    }
