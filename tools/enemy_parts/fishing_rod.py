# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Fishing Rod, the beach's mini boss (docs/BOSS-DESIGN.md, "the Long Bend", which the owner picked): one great arc
from its foot to its tip, and in the crook of it a brass reel as big as a shield, with the face on its line.

The arc is cut into six lengths, each hung from the one below, with a brass ring over each joint, so it bends as one.
The reel's rim keeps its light while what is wound on it, the face, spins."""

from __future__ import annotations

import math
from itertools import accumulate, pairwise

from boss_designs.planes import ferrule, flat, plain, rim, shaded, undercut
from boss_designs.shapes import along, band, clip, curve, eye, limb, stretch, turned
from sprite_rules import OUTLINE, Hit, Part, Point, ball, lit, poly, ring

from . import LoosePart

# The two draughts of its finish, till the owner has picked one.
_FIRM = False

_CANE = dict(material="Wood")
_THREAD = dict(material="Water")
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


def _band(t: float, wide: float, thick: float) -> Part:
    """A turned brass ring round the arc."""
    (_x, _y), (dx, dy) = along(_ARC, t)
    r = wide * _SIZE
    return ferrule(band(_ARC, t, r, thick * _SIZE, **_BRASS), 2 * r, (dy, -dx))


def _ring(t: float) -> Part:
    return _band(t, 7.8 - t * 5.0, 1.9)


# The arc's own line, and how far along it each of its points lies.
_LINE = curve(_ARC)
_FAR = [0.0, *accumulate(math.dist(a, b) for a, b in pairwise(_LINE))]


def _far(t: float) -> float:
    return _FAR[int(t * (len(_LINE) - 1))]


# The joints cane grows with, one between every two rings; and its few long lines of grain: how far across it (-1 to 1), from where to where.
_NODES = [0.235, 0.55, 0.67, 0.77, 0.865, 0.955]
_GRAIN = [(-0.4, 0.15, 0.33), (0.15, 0.19, 0.43), (-0.1, 0.46, 0.6), (0.35, 0.5, 0.75), (-0.4, 0.58, 0.67), (0.05, 0.7, 0.86), (-0.35, 0.8, 0.93)]


def _cane(part: Part, start: float) -> Part:
    """`part`, a length of the arc that starts `start` along it, in the planes, the grain and the joints that run
    through all of them, so that the six are one rod."""
    nodes = [_far(t) for t in _NODES]
    grain = [(v, _far(a), _far(b)) for v, a, b in _GRAIN]

    def shade(_x: float, _y: float, hit: Hit) -> int:
        level, u = lit(hit.normal), hit.u + start
        out = 0 if level < 0.14 else 2 if level > 0.86 else 1
        for node in nodes:
            if abs(u - node) < 0.45:
                return 0
            if 0.45 <= u - node < 1.3:
                return min(2, out + 1)
        return max(0, out - 1) if any(abs(hit.v - v) < 0.055 and a < u < b for v, a, b in grain) else out

    return shaded(part, shade)


def _whipping(t: float) -> Part:
    """The thread wound over the end of a joint, where the ring is glued on."""
    r = _thick(t) - 0.5
    (_x, _y), (dx, dy) = along(_ARC, t)
    away = 2.6 * _SIZE
    wound = band([(x + dx * away, y + dy * away) for x, y in _ARC], t, r, 1.5 * _SIZE, **_THREAD)
    return shaded(wound, lambda _x, _y, hit: 0 if abs(hit.v) < 0.25 or hit.u > r * 1.5 else 1)


def _length(n: int) -> list[Part]:
    """Length `n` of the arc, cut straight under the ring at its lower end; its upper end is round, under the next's."""
    a, b = _JOINTS[n], _JOINTS[n + 1]
    last = len(_LINE) - 1
    points = _LINE[int(a * last) : int(b * last) + 1]
    cane = _cane(limb(points, [_thick(a + (b - a) * k / 4) for k in range(5)], smooth=False, **_CANE), _far(a))
    if n == 0:
        return [cane]
    (x, y), (dx, dy) = along(_ARC, a)
    return [clip(cane, lambda px, py: (px - x) * dx + (py - y) * dy > -0.8), *([_whipping(a)] if _FIRM else []), _ring(a)]


# Where a bit of the cork has crumbled out: how far along the grip, how far across.
_CRUMBLED = [(5.6, -0.3), (9.0, 0.35), (13.4, -0.5), (16.2, 0.1)]


def _grip() -> list[Part]:
    """Cork where the hand goes, in the discs it is glued up from; an iron foot, brass at both ends."""
    x, y = _FOOT

    def cork(_x: float, _y: float, hit: Hit) -> int:
        if _FIRM and hit.u % 3.6 < 0.55 or any(abs(hit.u - u) < 0.6 and abs(hit.v - v) < 0.1 for u, v in _CRUMBLED):
            return 0
        level = lit(hit.normal)
        return 0 if level < 0.3 else 2 if level > 0.88 else 1

    foot = limb([(x, y - 3 * _SIZE), (x, y + 2 * _SIZE)], [8.6 * _SIZE, 8.2 * _SIZE], **_IRON)
    return [shaded(stretch(_ARC, 0.02, 0.13, 8.0 * _SIZE, material="Skin"), cork), flat(foot, light=0.88), _band(0.025, 8.0, 2.0), _band(0.135, 7.6, 2.0)]


def _on_reel(parts: list[Part]) -> list[Part]:
    """`parts` drawn about (0, 0), put on the reel."""
    return turned(parts, (0, 0), 0.0, _REEL, _SIZE)


def _feather(at: Point, turn: float, size: float, flip: int) -> list[Part]:
    """One side of a tied fly: a feather split along its rib, the lower half in its own shadow, and the bead it is tied behind."""
    f = flip
    points = [(0, -2.6), (8 * f, -6.4), (17 * f, -4.4), (12 * f, -2.6), (18.6 * f, 0.4), (11 * f, 0.8), (14 * f, 4.0), (6 * f, 3.4), (0, 2.6)]
    if _FIRM:
        points = [(0, -2.4), (7 * f, -6.5), (14 * f, -6.3), (16.6 * f, -4.2), (12.8 * f, -2.2), (18.2 * f, 0.2), (12 * f, 1.6), (14 * f, 4.0), (6 * f, 3.6), (0, 2.6)]
    vane = shaded(poly(points, **_THREAD), lambda x, y, _hit: 1 if y < 1.7 - abs(x) * 0.12 else 0)
    return turned([vane, undercut(ball((-1 * f, 0), 3.2, 2.8, **_BRASS), 1.0, 1.1)], (0, 0), turn, at, size)


def _line_wound(x: float, y: float, _hit: Hit) -> int:
    """Line wound level on the reel: turn beside turn, darker where it goes in under the rim."""
    return 0 if math.hypot(x, y) > 19.9 or (y + x * 0.05 + 40.0) % 3.4 < 0.6 else 1


def _spool() -> list[Part]:
    """What is wound on the reel, its screws, and the whites of its eyes: all that spins."""
    step = 2 if _FIRM else 1
    screws = [plain(ball((math.cos(a * math.pi / 4 + 0.3) * 23.7, math.sin(a * math.pi / 4 + 0.3) * 23.7), 1.3, 1.3, **_IRON)) for a in range(0, 8, step)]
    whites = [p for c, rx, ry in _EYES for p in eye(c, rx, ry)[:3]]
    return _on_reel([shaded(ball((0, 0), 21.4, 21.4, material="Bone"), _line_wound), *screws, *whites])


# Its lids, as a share of its eyes' height, and how much further down they come at the nose.
LID = 0.18
FROWN = 0.17
_EYES = [((-9.4, -1.0), 9.0, 10.0), ((9.4, -1.0), 8.4, 9.2)]


def _pupils() -> list[Part]:
    return _on_reel([p for c, rx, ry in _EYES for p in eye(c, rx, ry)[3:]])


def _stunned() -> list[Part]:
    return _on_reel([p for c, rx, ry in _EYES for p in eye(c, rx, ry, dazed=True)[3:]])


def _brow() -> list[Part]:
    """The fly in its eyes: two lids, and a feather over each."""
    lids = [eye(*_EYES[0], lid=(LID, LID + FROWN), lid_material="Water")[-1], eye(*_EYES[1], lid=(LID + FROWN, LID), lid_material="Water")[-1]]
    return _on_reel([*[plain(lid, 0) for lid in lids], *_feather((-4, -12), -0.3, 1.0, -1), *_feather((4, -12), 0.3, 1.0, 1)])


def _hook() -> list[Part]:
    iron = dict(material="Bone")
    parts = [
        flat(limb([(0, 0), (0, 13), (-1, 20), (-7, 24), (-14, 21), (-15.6, 13)], [2.0, 2.2, 2.4, 2.4, 2.0, 0.7], **iron)),
        plain(poly([(-15.6, 12), (-10, 17), (-13.4, 18.6)], **iron)),
        plain(ring((0, -1), 2.6, 1.0, **iron)),
        *_feather((-1, 1), 0.5, 0.85, 1),
        *_feather((-1, 1), -0.5, 0.85, -1),
    ]
    return turned(parts, (0, 0), 0.0, (64.0, -60.0), _SIZE)


def _seats() -> list[Part]:
    """What holds the reel to the arc."""
    (x, y), (cx, cy), k = _SEAT, _REEL, _SIZE
    return [
        flat(limb([(x, y - 4 * k), (cx - 12 * k, cy - 6 * k)], [5.0 * k, 5.0 * k], **_IRON), light=0.9),
        flat(limb([(x - 2 * k, y + 16 * k), (cx - 12 * k, cy + 10 * k)], [4.4 * k, 4.4 * k], **_IRON), light=0.9),
    ]


PARTS = {
    "rod_1": LoosePart([*_length(0), *_grip()], _half(_FOOT), room=_TALL),
    "rod_2": LoosePart([*_length(1), _ring(0.44)], _AT[1], "rod_1", room=_TALL),
    "rod_3": LoosePart(_length(2), _AT[2], "rod_2", room=_TALL),
    "rod_4": LoosePart(_length(3), _AT[3], "rod_3", room=_TALL),
    "rod_5": LoosePart(_length(4), _AT[4], "rod_4", room=_TALL),
    "rod_6": LoosePart([*_length(5), flat(ring((_TIP[0], _TIP[1] + 1), 3.6 * _SIZE, 1.6 * _SIZE, **_BRASS), 0.2, 0.9)], _AT[5], "rod_5", room=_TALL),
    "crank": LoosePart(
        _on_reel([flat(limb([(14, 16), (27, 26)], [3.4, 3.0], **_IRON)), flat(limb([(31, 19), (25, 32)], [4.4, 4.8], material="Bone"), 0.36, 0.93)]),
        _REEL,
        "rod_2",
        room=_TALL,
    ),
    "reel": LoosePart([*_seats(), rim(ball(_REEL, _R, _R, **_BRASS), _REEL, _R, 4.0), ball(_REEL, _R - 4.0, _R - 4.0, colour=OUTLINE, seam=False)], _REEL, "rod_2", room=_TALL),
    "spool": LoosePart(_spool(), _REEL, "reel", room=_TALL),
    "pupils": LoosePart(_pupils(), _REEL, "spool", room=_TALL),
    "stunned": LoosePart(_stunned(), _REEL, "spool", room=_TALL),
    "brow": LoosePart(_brow(), _REEL, "spool", room=_TALL),
    # The hook, hung by its eye; its line is drawn to there.
    "hook": LoosePart(_hook(), (64.0, -61.0), room=_TALL),
}
