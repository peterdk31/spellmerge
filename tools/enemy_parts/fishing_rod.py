# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Fishing Rod, the beach's mini boss (docs/BOSS-DESIGN.md, "the Long Bend", which the owner picked): one great arc
from its foot to its tip, and in the crook of it a brass reel as big as a shield, with the face on its line.

The arc is cut into six lengths, each hung from the one below, with a brass ring over each joint, so it bends as one.
The reel's rim keeps its light while what is wound on it, the face, spins."""

from __future__ import annotations

import math

from boss_designs.shapes import along, band, clip, curve, eye, limb, relit, stretch, turned
from sprite_rules import OUTLINE, Part, Point, ball, poly, ring

from . import LoosePart

_CANE = dict(material="Wood", surface="grain")
_BRASS = dict(material="Spark")
_IRON = dict(material="Stone")

# The arc from its foot to its tip, and how thick it is there, `_SIZE` times as large about its foot.
_SIZE = 0.88
_FOOT = (16.0, 21.0)
_ARC = [
    (_FOOT[0] + (x - 62) * _SIZE, _FOOT[1] + (y - 176) * _SIZE)
    for x, y in ((62, 176), (52, 142), (46, 106), (50, 68), (72, 32), (106, 20), (134, 36), (142, 62))
]
_THICK = [7.2, 7.0, 6.8, 6.4, 5.4, 4.2, 3.0, 1.9]
# Where along it (a share) one length ends and the next begins.
_JOINTS = [0.0, 0.36, 0.62, 0.72, 0.82, 0.91, 1.0]
_TALL = 136


def _half(p: Point) -> Point:
    """The nearest whole art pixel: what a part turns about."""
    return round(p[0] * 2) / 2, round(p[1] * 2) / 2


_AT = [_half(along(_ARC, t)[0]) for t in _JOINTS]
_SEAT = along(_ARC, 0.5)[0]
_REEL = _half((_SEAT[0] + 27 * _SIZE, _SEAT[1] + 12 * _SIZE))
_R = 26.0 * _SIZE
_TIP = _ARC[-1]


def _thick(t: float) -> float:
    at = t * (len(_THICK) - 1)
    k = min(len(_THICK) - 2, int(at))
    return (_THICK[k] + (_THICK[k + 1] - _THICK[k]) * (at - k)) * _SIZE


def _brass_ring(t: float, wide: float, thick: float) -> Part:
    """A thin ring is nearly all edge: lit so its base shade still covers the most of it."""
    return relit(band(_ARC, t, wide * _SIZE, thick * _SIZE, **_BRASS), 0.32, 0.95)


def _ring(t: float) -> Part:
    return _brass_ring(t, 7.8 - t * 5.0, 1.9)


def _length(n: int) -> list[Part]:
    """Length `n` of the arc, cut straight under the ring at its lower end; its upper end is round, under the next's."""
    a, b = _JOINTS[n], _JOINTS[n + 1]
    line = curve(_ARC)
    last = len(line) - 1
    points = line[int(a * last) : int(b * last) + 1]
    cane = limb(points, [_thick(a + (b - a) * k / 4) for k in range(5)], smooth=False, seed=4 + n, **_CANE)
    if n == 0:
        return [cane]
    (x, y), (dx, dy) = along(_ARC, a)
    return [clip(cane, lambda px, py: (px - x) * dx + (py - y) * dy > -0.8), _ring(a)]


def _grip() -> list[Part]:
    """Cork where the hand goes, an iron foot, brass at both ends."""
    x, y = _FOOT
    cork = relit(stretch(_ARC, 0.02, 0.13, 8.0 * _SIZE, material="Skin", surface="pores", seed=6), 0.34, 0.86)
    foot = limb([(x, y - 3 * _SIZE), (x, y + 2 * _SIZE)], [8.6 * _SIZE, 8.2 * _SIZE], **_IRON)
    return [cork, foot, _brass_ring(0.025, 8.0, 2.0), _brass_ring(0.135, 7.6, 2.0)]


def _on_reel(parts: list[Part]) -> list[Part]:
    """`parts` drawn about (0, 0), put on the reel."""
    return turned(parts, (0, 0), 0.0, _REEL, _SIZE)


def _feather(at: Point, turn: float, size: float, flip: int) -> list[Part]:
    """One side of a tied fly."""
    f = flip
    points = [(0, -2.6), (8 * f, -6.4), (17 * f, -4.4), (12 * f, -2.6), (18.6 * f, 0.4), (11 * f, 0.8), (14 * f, 4.0), (6 * f, 3.4), (0, 2.6)]
    parts = [poly(points, material="Water", bevel=1.1, cracks=[[(1 * f, 0), (12 * f, -2.4)]]), ball((-1 * f, 0), 3.2, 2.8, **_BRASS)]
    return turned(parts, (0, 0), turn, at, size)


def _spool() -> list[Part]:
    """What is wound on the reel, its rivets, and the whites of its eyes: all that spins."""
    wound = [
        clip(relit(limb([(-24, n * 4.3 + 1.5), (0, n * 4.3 + 0.4), (24, n * 4.3 - 1.5)], [2.3, 2.4, 2.3], material="Bone"), 0.24 + 0.05 * n, 0.88 + 0.02 * n), lambda x, y: math.hypot(x, y) < 21.2)
        for n in range(-5, 6)
    ]
    rivets = [ball((math.cos(a * math.pi / 4 + 0.3) * 23.7, math.sin(a * math.pi / 4 + 0.3) * 23.7), 1.3, 1.3, glint=True, **_IRON) for a in range(8)]
    whites = [p for c, rx, ry in _EYES for p in eye(c, rx, ry)[:3]]
    return _on_reel([ball((0, 0), 21.4, 21.4, material="Wood"), *wound, *rivets, *whites])


_EYES = [((-9.4, -1.0), 9.0, 10.0), ((9.4, -1.0), 8.4, 9.2)]


def _pupils() -> list[Part]:
    return _on_reel([p for c, rx, ry in _EYES for p in eye(c, rx, ry)[3:]])


def _stunned() -> list[Part]:
    return _on_reel([p for c, rx, ry in _EYES for p in eye(c, rx, ry, dazed=True)[3:]])


def _brow() -> list[Part]:
    """The fly in its eyes: two lids, and a feather over each."""
    lids = [eye(*_EYES[0], lid=(0.06, 0.34), lid_material="Water")[-1], eye(*_EYES[1], lid=(0.34, 0.06), lid_material="Water")[-1]]
    return _on_reel([*lids, *_feather((-4, -12), -0.3, 1.0, -1), *_feather((4, -12), 0.3, 1.0, 1)])


def _hook() -> list[Part]:
    iron = dict(material="Bone")
    parts = [
        limb([(0, 0), (0, 13), (-1, 20), (-7, 24), (-14, 21), (-15.6, 13)], [2.0, 2.2, 2.4, 2.4, 2.0, 0.7], **iron),
        poly([(-15.6, 12), (-10, 17), (-13.4, 18.6)], bevel=0.7, **iron),
        ring((0, -1), 2.6, 1.0, **iron),
        *_feather((-1, 1), 0.5, 0.85, 1),
        *_feather((-1, 1), -0.5, 0.85, -1),
    ]
    return turned(parts, (0, 0), 0.0, (64.0, -60.0), _SIZE)


def _seats() -> list[Part]:
    """What holds the reel to the arc."""
    (x, y), (cx, cy), k = _SEAT, _REEL, _SIZE
    return [
        limb([(x, y - 4 * k), (cx - 12 * k, cy - 6 * k)], [5.0 * k, 5.0 * k], **_IRON),
        limb([(x - 2 * k, y + 16 * k), (cx - 12 * k, cy + 10 * k)], [4.4 * k, 4.4 * k], **_IRON),
    ]


PARTS = {
    "rod_1": LoosePart([*_length(0), *_grip()], _half(_FOOT), room=_TALL),
    "rod_2": LoosePart([*_length(1), _ring(0.44)], _AT[1], "rod_1", room=_TALL),
    "rod_3": LoosePart(_length(2), _AT[2], "rod_2", room=_TALL),
    "rod_4": LoosePart(_length(3), _AT[3], "rod_3", room=_TALL),
    "rod_5": LoosePart(_length(4), _AT[4], "rod_4", room=_TALL),
    "rod_6": LoosePart([*_length(5), ring((_TIP[0], _TIP[1] + 1), 3.6 * _SIZE, 1.6 * _SIZE, **_BRASS)], _AT[5], "rod_5", room=_TALL),
    "crank": LoosePart(
        _on_reel([limb([(14, 16), (27, 26)], [3.4, 3.0], **_IRON), relit(limb([(31, 19), (25, 32)], [4.4, 4.8], material="Bone"), 0.36, 0.92)]),
        _REEL,
        "rod_2",
        room=_TALL,
    ),
    "reel": LoosePart([*_seats(), relit(ball(_REEL, _R, _R, **_BRASS), 0.26, 0.93), ball(_REEL, _R - 4.0, _R - 4.0, colour=OUTLINE, seam=False)], _REEL, "rod_2", room=_TALL),
    "spool": LoosePart(_spool(), _REEL, "reel", room=_TALL),
    "pupils": LoosePart(_pupils(), _REEL, "spool", room=_TALL),
    "stunned": LoosePart(_stunned(), _REEL, "spool", room=_TALL),
    "brow": LoosePart(_brow(), _REEL, "spool", room=_TALL),
    # The hook, hung by its eye; its line is drawn to there.
    "hook": LoosePart(_hook(), (64.0, -61.0), room=_TALL),
}
