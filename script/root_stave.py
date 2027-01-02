# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Root Stave: a stout stick whose top is the root it was cut from: five crooked roots over a knot."""
from sprite_rules import ball, box, poly, rod
from . import LoosePart
_W = dict(material="Wood", surface="grain")
_B = dict(material="Wood", seam=False)
_L = dict(material="Leaf", surface="grain")
_ROOM = 18
def _m(pts): return [(32.0 - x, y) for x, y in pts]
def _root(a, b, c, r0, r1, r2, seed):
    return [rod(b, c, r1, r2, seed=seed + 1, **_B), rod(a, b, r0, r1, seed=seed, **_W)]
PARTS = {
    "roots_left": LoosePart([*_root((13.0, -2.6), (4.6, -6.4), (0.6, -2.0), 2.7, 2.0, 0.8, 3), *_root((14.0, -4.0), (8.6, -12.4), (1.6, -13.6), 2.5, 1.8, 0.7, 5), rod((4.4, -6.2), (2.4, -9.2), 1.1, 0.5, **_B)], (13.0, -2.0), room=_ROOM),
    "roots_right": LoosePart([*_root((19.0, -2.6), (27.0, -5.0), (31.0, -11.0), 2.6, 1.9, 0.8, 7), *_root((17.4, -4.0), (18.8, -13.0), (24.4, -17.0), 2.5, 1.8, 0.7, 9), rod((27.0, -5.0), (30.6, -2.4), 1.1, 0.5, **_B)], (19.0, -2.0), room=_ROOM),
    "stem": LoosePart([
        rod((15.2, 15.6), (16.0, 26.0), 2.2, 1.7, seed=2, **_W),
        rod((16.4, 3.0), (15.2, 15.6), 2.6, 2.2, seed=4, **_W),
        rod((15.4, 12.2), (11.4, 9.8), 1.1, 0.6, **_B),
        poly([(14.1, 24.4), (18.0, 24.4), (17.3, 28.0), (16.0, 30.6), (14.9, 28.0)], material="Oil", surface="pores"),
        # Its grip: a green bine wound three times about it.
        box(12.4, 16.0, 18.4, 17.6, corner=0.6, **_L), box(12.5, 18.6, 18.6, 20.2, corner=0.6, **_L), box(12.8, 21.2, 18.8, 22.8, corner=0.6, **_L),
    ], (16.0, 26.0)),
    "knot": LoosePart([
        poly([(8.2, -1.0), (9.6, -4.4), (13.0, -6.0), (17.6, -6.2), (21.8, -4.8), (24.0, -1.4), (23.4, 3.0), (20.2, 6.2), (15.6, 7.0), (11.0, 5.6), (8.6, 2.6)], bevel=1.3, seed=8, cracks=[[(20.0, 5.0), (21.8, 2.6), (22.0, 0.4)], [(10.2, 2.8), (11.6, 4.6)]], **_W),
        poly([(8.8, -2.4), (10.2, -5.0), (13.4, -6.6), (17.4, -6.8), (21.0, -5.6), (19.0, -4.0), (16.6, -4.6), (14.0, -3.6), (11.6, -3.8), (10.0, -1.8)], bevel=0.6, material="Leaf"),
    ], (16.0, 6.0), room=_ROOM),
}
