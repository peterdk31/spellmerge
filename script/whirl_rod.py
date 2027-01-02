# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Whirl Rod: a toothed wheel of iron and bone turning on the end of a red-wrapped pole."""
import math
from sprite_rules import ball, box, poly, ring, rod
from . import LoosePart
_ROOM = 20
_C = (16.0, -5.0)
def _tooth(k, n=8):
    a = 2 * math.pi * k / n + 0.2
    def at(r, t): return (_C[0] + r * math.cos(a + t), _C[1] + r * math.sin(a + t))
    return poly([at(9.0, -0.3), at(13.6, 0.22), at(9.0, 0.34)], bevel=0.6, material="Bone")
PARTS = {
    "wheel": LoosePart([*[_tooth(k) for k in range(8)], ball(_C, 10.2, 10.2, material="Stone", surface=""), ring(_C, 10.2, 7.9, material="Bone", surface="streak")], _C, room=_ROOM),
    "pole": LoosePart([
        rod((16.0, 0.0), (16.0, 26.0), 2.1, 1.9, seed=1, material="Oil", surface="grain"),
        box(13.2, 13.4, 18.8, 22.8, corner=0.6, material="Fire", surface="grain"),
        box(12.8, 12.6, 19.2, 14.0, corner=0.4, material="Bone"), box(12.8, 22.2, 19.2, 23.6, corner=0.4, material="Bone"),
        poly([(14.2, 25.4), (17.8, 25.4), (17.0, 28.2), (16.0, 30.6), (15.0, 28.2)], material="Bone", glint=True),
    ], (16.0, 26.0)),
    "hub": LoosePart([
        poly([(9.2, -6.6), (11.4, -9.6), (20.6, -9.6), (22.8, -6.6), (22.2, -2.2), (19.4, 0.4), (12.6, 0.4), (9.8, -2.2)], bevel=1.1, material="Oil"),
    ], (16.0, -5.0), room=_ROOM),
}
