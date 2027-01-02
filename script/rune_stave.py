# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rune Stave: a square-cut pale post with three small marked stones hanging in the air over its head."""
from sprite_rules import ball, box, poly, rod
from . import LoosePart
_B = dict(material="Bone", surface="pores")
_R = dict(material="Fire", seam=False, bevel=0.3)
_ROOM = 20
def _stone(x, y, mark, lean=0.0):
    return [poly([(x - 3.6, y - 2.6 + lean), (x - 1.0, y - 3.9), (x + 3.0, y - 3.3 + lean), (x + 3.9, y + 1.0), (x + 1.6, y + 3.8), (x - 2.6, y + 3.4 - lean)], bevel=0.9, **_B)] + [poly(p, **_R) for p in mark]
def _bar(a, b, w=0.55):
    (x0, y0), (x1, y1) = a, b
    import math
    n = math.hypot(x1 - x0, y1 - y0); ox, oy = (y1 - y0) / n * w, -(x1 - x0) / n * w
    return [(x0 + ox, y0 + oy), (x1 + ox, y1 + oy), (x1 - ox, y1 - oy), (x0 - ox, y0 - oy)]
PARTS = {
    "stone_left": LoosePart(_stone(6.2, -8.4, [_bar((6.3, -10.6), (6.3, -6.2)), _bar((6.3, -8.6), (8.2, -10.0))]), (6.0, -8.0), room=_ROOM),
    "stone_top": LoosePart(_stone(16.0, -14.4, [_bar((14.4, -12.6), (16.1, -16.4)), _bar((16.1, -16.4), (17.8, -12.6))], 0.5), (16.0, -14.0), room=_ROOM),
    "stone_right": LoosePart(_stone(25.8, -8.0, [_bar((25.9, -10.2), (25.9, -5.8)), _bar((24.4, -8.0), (27.4, -8.0))], 0.3), (26.0, -8.0), room=_ROOM),
    "stem": LoosePart([
        box(13.9, 5.0, 18.1, 27.0, bevel=0.9, corner=0.3, seed=3, **_B),
        poly([(13.9, 26.4), (18.1, 26.4), (17.2, 28.6), (16.0, 30.6), (14.8, 28.6)], material="Oil", glint=True),
        box(13.0, 12.6, 19.0, 14.2, corner=0.5, material="Oil"), box(13.0, 21.0, 19.0, 22.6, corner=0.5, material="Oil"),
        poly(_bar((16.0, 15.6), (16.0, 19.8)), **_R), poly(_bar((16.0, 17.4), (17.5, 16.0)), **_R),
    ], (16.0, 26.0)),
    "head": LoosePart([
        poly([(8.4, -3.4), (11.0, -5.0), (21.4, -4.6), (23.8, -3.0), (23.2, 4.0), (20.0, 7.2), (12.0, 7.2), (8.8, 4.2)], bevel=1.3, seed=6, cracks=[[(21.8, -2.6), (20.4, -0.4), (21.2, 1.2)]], **_B),
        box(11.6, 6.2, 20.4, 8.0, corner=0.5, material="Oil"),
    ], (16.0, 7.0), room=_ROOM),
}
