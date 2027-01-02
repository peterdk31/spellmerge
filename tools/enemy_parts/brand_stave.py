# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Brand Stave: a tall shaft under a wide iron crossbar with a red-hot point at either end; low fire runs along the bar."""
from sprite_rules import box, poly, rod
from . import LoosePart
_ROOM = 20
def _tongue(x, high, wide=2.6):
    return poly([(x - wide, -4.6), (x - wide * 0.8, -4.6 - high * 0.5), (x + 0.5, -4.6 - high), (x + wide, -4.6 - high * 0.4), (x + wide, -4.6)], bevel=0.8, seam=False, material="Fire", surface="streak")
def _tip(side):
    def at(x, y): return (16.0 + side * x, y)
    return [poly([at(12.4, -7.4), at(19.0, -4.2), at(12.4, -1.0), at(11.2, -4.2)], bevel=1.1, material="Fire", glint=True), box(*sorted((at(10.6, 0)[0], at(13.0, 0)[0]))[:1], -7.4, max(at(10.6, 0)[0], at(13.0, 0)[0]), -1.0, corner=0.5, material="Spark")]
PARTS = {
    "fire": LoosePart([
        poly([(6.0, -4.0), (6.4, -7.0), (25.6, -7.0), (26.0, -4.0)], bevel=0.6, material="Fire"),
        *[_tongue(x, h) for x, h in ((8.2, 5.4), (23.8, 6.4), (12.0, 8.8), (20.0, 9.6), (16.0, 12.6))],
        *[poly([(x - 1.2, -5.0), (x + 0.2, -5.0 - h), (x + 1.3, -5.0)], bevel=0.15, seam=False, material="Spark") for x, h in ((12.0, 4.0), (16.0, 6.4), (20.0, 4.4))],
    ], (16.0, -5.0), room=_ROOM),
    "stem": LoosePart([
        rod((16.0, 0.0), (16.0, 26.0), 2.1, 1.9, seed=1, material="Stone", surface="grain"),
        box(12.8, 10.6, 19.2, 12.2, corner=0.4, material="Spark"), box(13.4, 12.0, 18.6, 19.0, corner=0.5, material="Fire", surface="grain"), box(12.8, 18.8, 19.2, 20.4, corner=0.4, material="Spark"),
        poly([(14.2, 25.4), (17.8, 25.4), (17.0, 28.2), (16.0, 30.6), (15.0, 28.2)], material="Spark", glint=True),
    ], (16.0, 26.0)),
    "bar": LoosePart([
        *_tip(-1), *_tip(1),
        box(5.0, -6.4, 27.0, -2.0, corner=0.8, material="Stone"),
        poly([(10.4, -6.8), (21.6, -6.8), (20.8, -0.4), (18.6, 3.4), (13.4, 3.4), (11.2, -0.4)], bevel=1.1, material="Stone"),
    ], (16.0, 3.0), room=_ROOM),
}
