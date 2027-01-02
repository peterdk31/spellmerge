# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Hush Staff: a wide, empty hoop on a slim pale shaft."""
from sprite_rules import ball, box, poly, ring, rod
from . import LoosePart
_T = dict(material="Water", surface="streak")
_ROOM = 20
PARTS = {
    "hoop": LoosePart([
        ring((16.0, -7.6), 11.2, 8.2, **_T),
        # Four clasps, and a notch of bone at its top.
        box(3.6, -9.0, 8.8, -6.2, corner=0.6, material="Bone"), box(23.2, -9.0, 28.4, -6.2, corner=0.6, material="Bone"),
        poly([(13.6, -20.6), (18.4, -20.6), (17.6, -15.6), (14.4, -15.6)], bevel=0.7, material="Bone", glint=True),
    ], (16.0, 3.0), room=_ROOM),
    "stem": LoosePart([
        rod((16.0, 8.0), (16.0, 26.0), 2.0, 1.8, seed=1, material="Bone", surface="pores"),
        box(13.2, 13.4, 18.8, 15.0, corner=0.5, **_T), box(13.2, 20.6, 18.8, 22.2, corner=0.5, **_T),
        poly([(14.2, 25.4), (17.8, 25.4), (17.0, 28.2), (16.0, 30.6), (15.0, 28.2)], material="Water", glint=True),
    ], (16.0, 26.0)),
    "collar": LoosePart([
        poly([(8.4, 3.0), (10.6, 1.2), (21.4, 1.2), (23.6, 3.0), (22.6, 8.0), (19.0, 10.8), (13.0, 10.8), (9.4, 8.0)], bevel=1.1, material="Water"),
    ], (16.0, 10.0), room=_ROOM),
}
