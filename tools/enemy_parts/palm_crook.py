# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Palm Crook: a bent palm trunk with a leaf-wrapped grip, its coconut for a head under a crest of fronds.
Its trunk is in three lengths, each joint under a ring of its bark, so it bends as it is hauled back; the
fronds hang from the nut and whip after it."""

import math

from boss_designs.shapes import along, band, limb, relit, stretch
from sprite_rules import PALETTE, Part, ball, poly

from . import LoosePart

_BARK = dict(material="Wood", surface="grain")
# The trunk's line from its foot, and where its two joints are (shares of it).
_LINE = [(15.5, 30.0), (12.6, 20.0), (12.4, 9.0), (16.5, -1.0)]
_LOW, _HIGH = 0.27, 0.74
_NUT = (18.0, -7.0)
_ROOM = 24


def _joint(share: float) -> tuple[float, float]:
    """A joint, on a whole art pixel."""
    (x, y), _ = along(_LINE, share)
    return round(x * 2) / 2, round(y * 2) / 2


def _trunk(low: float, high: float) -> Part:
    """The trunk between two shares of its line, a little past each so its joints never gape."""
    a, b = max(0.0, low - 0.05), min(1.0, high + 0.05)
    thick = [2.7 - 0.8 * (a + (b - a) * k / 4) for k in range(5)]
    return limb([along(_LINE, a + (b - a) * k / 4)[0] for k in range(5)], thick, seed=5, **_BARK)


def _ring(share: float) -> Part:
    return band(_LINE, share, 2.5, 0.55, material="Wood", slant=0.3)


def _frond(turn: float, long: float) -> list[Part]:
    """A frond out of the top of the nut, drooping the more the farther out, its leaflets in pairs."""
    at = (_NUT[0], _NUT[1] - 4.0)
    side = 1.0 if turn > 0.0 else -1.0
    line = []
    for i in range(6):
        t = i / 5
        way = turn + 0.75 * t * side
        line.append((at[0] + math.sin(way) * long * t, at[1] - math.cos(way) * long * t))
    out = []
    for (px, py), (x, y), wide in zip(line, line[1:], (3.4, 4.0, 3.6, 2.8, 1.6)):
        dx, dy = x - px, y - py
        size = math.hypot(dx, dy)
        for s in (-1.0, 1.0):
            out.append(relit(poly([(px, py), (px + dx * 1.35 - dy / size * wide * s, py + dy * 1.35 + dx / size * wide * s), (x, y)], material="Leaf", bevel=0.3, seam=False), 0.2, 1.0))
    out.append(limb(line, [0.7, 0.5], colour=PALETTE["Leaf"][2], seam=False))
    return out


_CROWN = (_NUT[0], _NUT[1] - 4.0)

PARTS = {
    "neck": LoosePart([_trunk(_HIGH, 1.0), _ring(0.87)], _joint(_HIGH), "trunk", room=_ROOM),
    "trunk": LoosePart([_trunk(_LOW, _HIGH), stretch(_LINE, 0.42, 0.6, 2.7, material="Leaf", surface="wrap"), _ring(_HIGH)], _joint(_LOW), room=_ROOM),
    "foot": LoosePart([_trunk(0.1, _LOW), _ring(0.14), _ring(_LOW)], (15.5, 30.0), room=_ROOM),
    "frond_left": LoosePart(_frond(-1.35, 13.0) + _frond(-0.75, 14.0), _CROWN, "nut", room=_ROOM),
    "frond_right": LoosePart(_frond(1.35, 13.0) + _frond(0.75, 14.0), _CROWN, "nut", room=_ROOM),
    "frond_top": LoosePart(_frond(0.05, 12.5), _CROWN, "nut", room=_ROOM),
    "nut": LoosePart(
        [
            relit(ball(_NUT, 7.2, 7.5, seed=3, **_BARK), 0.1, 0.8),
            limb([(_NUT[0] - 6.0, _NUT[1] + 4.4), (_NUT[0], _NUT[1] + 7.0), (_NUT[0] + 6.0, _NUT[1] + 4.4)], [1.1, 1.4, 1.1], material="Leaf"),
        ],
        (16.5, -1.0),
        "neck",
        room=_ROOM,
    ),
}
