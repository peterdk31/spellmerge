# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spitter: a snake of a vine wound up its stick, seen from its side. A ruff of leaves stands round
its neck, its throat fills with acid as it winds up, and its beak gapes to spit."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart

_LEAF = dict(material="Leaf", surface="vein")
_WOOD = dict(material="Wood", surface="grain")

PARTS = {
    "ruff": LoosePart(
        [
            poly([(13.4, 14.2), (7.0, 14.6), (3.4, 11.8), (7.6, 11.4)], bevel=0.7, **_LEAF),
            poly([(13.4, 13.4), (6.8, 9.2), (4.4, 4.6), (9.4, 6.4)], bevel=0.7, **_LEAF),
            poly([(12.6, 12.6), (9.6, 5.6), (10.0, 0.4), (13.6, 5.2)], bevel=0.7, **_LEAF),
            poly([(13.4, 14.0), (8.6, 18.6), (4.8, 18.8), (8.2, 15.6)], bevel=0.7, **_LEAF),
        ],
        (13.0, 13.0),
    ),
    "stalk": LoosePart(
        [
            rod((16.0, 13.0), (16.0, 28.6), 1.5, 1.1, seed=9, **_WOOD),
            poly([(14.6, 27.6), (17.4, 27.6), (16.0, 30.6)], material="Bone", glint=True),
            # Its coils: the nearer half of each turn, going down to its tail.
            rod((13.6, 14.0), (13.2, 18.4), 2.0, 2.0, seam=False, **_LEAF),
            rod((13.2, 18.4), (20.6, 21.0), 2.1, 1.9, **_LEAF),
            rod((11.8, 24.0), (20.0, 26.2), 1.7, 1.4, **_LEAF),
            rod((11.8, 24.0), (9.4, 22.8), 1.3, 0.5, seam=False, **_LEAF),
        ],
        (16.0, 26.0),
    ),
    "jaw": LoosePart(
        [
            poly([(12.4, 13.0), (23.0, 12.6), (26.6, 11.8), (24.0, 14.8), (18.0, 16.2), (13.4, 15.6)], material="Skin", bevel=0.8),
        ],
        (14.0, 13.0),
    ),
    "tongue": LoosePart(
        [
            rod((19.0, 12.6), (27.4, 12.4), 0.6, material="Fire", glint=True),
            rod((27.2, 12.3), (28.8, 11.0), 0.45, material="Fire"),
            rod((27.2, 12.5), (28.8, 13.8), 0.45, material="Fire"),
        ],
        (19.0, 12.5),
        "jaw",
    ),
    "throat": LoosePart(
        [ball((16.4, 16.6), 5.6, 4.6, lean=0.9, material="Blight", glint=True)],
        (15.5, 13.5),
    ),
    "head": LoosePart(
        [
            poly([(11.0, 13.6), (10.4, 8.6), (12.6, 5.0), (17.0, 3.8), (20.6, 5.4), (22.4, 8.2), (27.6, 10.2), (28.0, 12.6), (24.6, 12.2), (20.0, 13.4), (15.0, 14.2)], bevel=1.1, seed=4, **_LEAF),
            # The dark line of its lip, its nostril, and its brow ridge's thorns.
            rod((16.0, 13.0), (24.0, 12.0), 0.3, colour=OUTLINE, seam=False),
            box(25.0, 10.4, 26.0, 11.2, colour=OUTLINE, seam=False),
            poly([(13.0, 5.6), (12.4, 1.8), (16.0, 4.4)], material="Bone", bevel=0.5),
        ],
        (14.0, 13.0),
    ),
}
