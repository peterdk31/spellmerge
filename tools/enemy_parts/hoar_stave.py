# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Hoar Stave: a knot of dark wood with a fan of ice shards standing in it; the long middle one comes out."""
import math

import sprite_rules as sr
from sprite_rules import Part, box, poly, rod
from . import LoosePart
_ROOM = 24
def _shard(foot, top, wide, **how):
    (fx, fy), (tx, ty) = foot, top
    dx, dy = tx - fx, ty - fy
    far = (dx * dx + dy * dy) ** 0.5
    nx, ny = -dy / far * wide, dx / far * wide
    sx, sy = fx + dx * 0.72, fy + dy * 0.72
    return poly([(fx - nx * 0.7, fy - ny * 0.7), (sx - nx, sy - ny), (tx, ty), (sx + nx, sy + ny), (fx + nx * 0.7, fy + ny * 0.7)], bevel=1.2, material="Ice", **how)
PARTS = {
    "shard": LoosePart([_shard((16.0, -6.0), (16.0, -21.6), 3.6, glint=True)], (16.0, -8.0), room=_ROOM),
    "fan": LoosePart([
        _shard((9.0, -3.0), (-0.5, -11.0), 2.5), _shard((23.0, -3.0), (32.5, -11.0), 2.5),
        _shard((11.6, -6.0), (5.4, -19.0), 3.0), _shard((20.4, -6.0), (26.6, -19.0), 3.0),
    ], (16.0, -4.0), room=_ROOM),
    "stem": LoosePart([
        rod((16.0, 2.0), (16.0, 26.0), 2.2, 2.0, seed=1, material="Oil", surface="grain"),
        box(13.0, 10.0, 19.0, 11.8, corner=0.5, material="Ice"), box(13.0, 19.4, 19.0, 21.2, corner=0.5, material="Ice"),
        poly([(14.0, 25.4), (18.0, 25.4), (17.0, 28.2), (16.0, 30.6), (15.0, 28.2)], material="Ice", glint=True),
    ], (16.0, 26.0)),
    "knot": LoosePart([
        poly([(7.0, -4.0), (10.4, -8.0), (21.6, -8.0), (25.0, -4.0), (23.6, 1.4), (19.6, 4.4), (12.4, 4.4), (8.4, 1.4)], bevel=1.2, material="Oil", surface="grain"),
    ], (16.0, 3.0), room=_ROOM),
}

# --- its totem --------------------------------------------------------------------------------------
# What it plants: its head alone, all of ice and cracked from the first, so it reads as the brittle one of the two
# (gameplay/actor/copy_art.gd). Three hits break it, and each of the first two knocks a pair of its shards off: the
# outer, then the inner, until only the middle one stands. Frame 0 is whole, every fourth has taken one more hit, those
# between are the pair on its way down.
_TOTEM_SIZE = (44, 34)
_TOTEM_MIDDLE, _TOTEM_FOOT = 22.0, 33.0
# Each pair of shards: foot and tip from the middle of the head's foot (the right one; the left is its mirror), half width.
_PAIRS = [((6.6, -6.4), (15.4, -14.4), 2.5), ((4.2, -8.6), (10.0, -21.4), 3.0)]
# How far a pair has gone at each frame of its fall: out, down, turned (radians), its size.
_FALL = [(1.0, 0.6, 0.25, 1.0), (2.8, 2.4, 0.7, 0.8), (4.6, 4.0, 1.1, 0.45)]
# So many frames a hit takes, its last the head as it stands on.
_A_HIT = len(_FALL) + 1


def _totem_pair(pair: int, fallen: int) -> list[Part]:
    foot, tip, wide = _PAIRS[pair]
    out, down, turn, size = _FALL[fallen - 1] if fallen else (0.0, 0.0, 0.0, 1.0)
    shapes = []
    for side in (-1.0, 1.0):
        shard = _shard((0.0, 0.0), (side * (tip[0] - foot[0]), tip[1] - foot[1]), wide)
        shapes.append(sr.moved(shard, _TOTEM_MIDDLE + side * (foot[0] + out), _TOTEM_FOOT + foot[1] + down, size, side * turn))
    return shapes


def _totem_stubs(pair: int) -> list[Part]:
    (fx, fy), (tx, ty), wide = _PAIRS[pair]
    far = math.hypot(tx - fx, ty - fy)
    ux, uy = (tx - fx) / far, (ty - fy) / far
    shapes = []
    for side in (-1.0, 1.0):
        points = [(-wide * 0.8, 0.0), (-wide * 0.9, -3.4), (-wide * 0.2, -2.2), (wide * 0.3, -4.4), (wide * 0.9, -2.6), (wide * 0.8, 0.0)]
        turned = [(_TOTEM_MIDDLE + side * (fx - a * uy - b * ux), _TOTEM_FOOT + fy + a * ux - b * uy) for a, b in points]
        shapes.append(poly(turned, bevel=0.8, material="Ice"))
    return shapes


def _totem(frame: int) -> list[Part]:
    """Its totem's head at `frame` (0 to 8), back to front."""
    shapes: list[Part] = []
    for pair in range(len(_PAIRS)):
        fallen = frame - pair * _A_HIT
        if fallen > 0:
            shapes += _totem_stubs(pair)
        if fallen < _A_HIT:
            shapes += _totem_pair(pair, max(fallen, 0))
    m, f = _TOTEM_MIDDLE, _TOTEM_FOOT
    shapes.append(_shard((m, f - 8.0), (m, f - 27.0), 3.6, glint=True))
    cracks = [[(m - 8.0, f - 9.6), (m - 4.6, f - 7.0), (m - 5.4, f - 4.6), (m - 2.6, f - 2.4)], [(m + 2.0, f - 10.6), (m + 3.6, f - 7.4), (m + 1.8, f - 5.2)]]
    if frame >= 1:
        cracks += [[(m + 8.6, f - 7.0), (m + 5.4, f - 5.6), (m + 6.0, f - 3.0)]]
    if frame > _A_HIT:
        cracks += [[(m - 2.0, f - 11.0), (m - 1.4, f - 7.4), (m + 1.8, f - 5.2), (m + 1.0, f - 1.0)]]
    shapes.append(poly([(m - 9.0, f - 7.4), (m - 5.6, f - 11.4), (m + 5.6, f - 11.4), (m + 9.0, f - 7.4), (m + 7.6, f - 2.6), (m + 3.8, f - 0.6), (m - 3.8, f - 0.6), (m - 7.6, f - 2.6)], bevel=1.6, material="Ice", cracks=cracks))
    return shapes


SHEETS = {"totem": lambda: sr.strip([_totem(frame) for frame in range(len(_PAIRS) * _A_HIT + 1)], *_TOTEM_SIZE)}
