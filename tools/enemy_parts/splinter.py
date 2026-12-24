# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Splinter: a plain long staff, split down from its top. The two halves of its upper third are jaws that
gape as it winds up and snap shut as it springs; pale raw wood shows in the split; a snapped twig
flaps at its side."""

from sprite_rules import box, poly, rod

from . import LoosePart, upright

_BARK = dict(material="Wood", surface="grain")
_RAW = dict(material="Skin", bevel=0.5)
# How far past the cell it reaches up.
_ROOM = 18

PARTS = {
    "twig": LoosePart(
        [rod((18.2, 15.4), (23.0, 11.0), 1.1, 0.6, **_BARK), rod((20.8, 13.0), (23.8, 14.0), 0.7, 0.4, **_BARK)],
        (18.0, 15.5),
    ),
    "trunk": LoosePart(
        [
            # The raw heart of the wood, at the foot of the split.
            poly([(13.8, 1.6), (14.8, -2.6), (15.4, -1.0), (16.4, -4.4), (17.0, -1.4), (18.2, 1.6)], **_RAW),
            poly([(14.2, 25.4), (17.8, 25.4), (17.2, 28.2), (16.0, 30.4), (14.8, 28.2)], material="Bone", surface="pores", glint=True),
            upright([(12.4, -0.8), (14.4, 1.0), (16.0, 0.2), (17.8, 1.0), (19.6, -0.8), (19.2, 6.0), (18.6, 9.4), (18.3, 26.2), (13.7, 26.2), (13.4, 9.4), (12.8, 6.0)],
                    bevel=0.9, seed=2, cracks=[[(17.2, 8.6), (17.4, 12.4)], [(15.0, 13.0), (15.2, 15.0)]], **_BARK),
            # Its grip: rings turned in its own wood.
            box(12.8, 18.6, 19.2, 19.9, corner=0.5, material="Wood"),
            box(12.8, 23.2, 19.2, 24.5, corner=0.5, material="Wood"),
        ],
        (16.0, 24.0),
        room=_ROOM,
    ),
    "jaw_left": LoosePart(
        [
            poly([(10.6, -13.6), (12.0, -15.0), (13.0, -11.4), (14.0, -5.0), (15.6, 0.8), (13.0, 0.8)], **_RAW),
            upright([(12.4, 0.8), (11.2, -5.0), (8.8, -12.6), (8.6, -15.4), (9.8, -14.4), (10.6, -16.8), (11.6, -13.0), (12.6, -7.0), (14.4, 0.8)], bevel=0.8, seed=4, **_BARK),
        ],
        (13.5, 0.5),
        room=_ROOM,
    ),
    "jaw_right": LoosePart(
        [
            poly([(21.2, -9.6), (19.6, -11.2), (18.8, -8.0), (18.0, -4.0), (16.4, 0.8), (19.0, 0.8)], **_RAW),
            upright([(19.6, 0.8), (21.0, -4.4), (23.0, -9.4), (23.2, -11.8), (22.0, -11.0), (21.0, -13.2), (20.4, -9.8), (19.4, -5.4), (17.6, 0.8)], bevel=0.8, seed=6, **_BARK),
        ],
        (18.5, 0.5),
        room=_ROOM,
    ),
}
