# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Hoar Stave: a knot of dark wood with a fan of ice shards standing in it; the long middle one comes out."""
from sprite_rules import box, poly, rod
from . import LoosePart
_ROOM = 20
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
