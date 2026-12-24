# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spitter: a snake staff. A viper is wound up a tall shaft and rears off its top, its head seen
from its side; its throat fills with acid as it winds up, its jaw drops to spit, and the end of its tail
rattles low on the shaft."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart

_SCALES = dict(material="Leaf", surface="vein")
_SHAFT = dict(material="Wood", surface="grain")
# How far past the cell its head reaches.
_TALL = 20


def _coil(left: float, right: float, r: float) -> list:
    """The nearer half of one turn round the shaft, from its left at `left` down to its right at `right`."""
    return [rod((13.2, left), (18.8, right), r, r * 0.94, **_SCALES)]


PARTS = {
    "tail": LoosePart(
        [
            rod((17.6, 23.2), (21.0, 23.4), 1.3, 1.0, seam=False, **_SCALES),
            rod((21.0, 23.4), (22.8, 20.8), 1.0, 0.7, seam=False, **_SCALES),
            rod((22.8, 20.8), (23.0, 18.4), 0.9, 0.5, material="Bone"),
        ],
        (17.5, 23.0),
    ),
    "shaft": LoosePart(
        [
            rod((16.0, -1.0), (16.0, 27.4), 2.1, 1.8, seed=9, **_SHAFT),
            box(13.6, 25.0, 18.4, 26.6, corner=0.5, material="Spark"),
            poly([(14.4, 26.8), (17.6, 26.8), (17.0, 28.8), (16.0, 30.6), (15.0, 28.8)], material="Spark", glint=True),
            *_coil(20.8, 22.9, 1.3),
            *_coil(12.0, 14.6, 1.6),
            rod((13.6, 3.6), (18.4, 6.0), 2.2, 2.1, **_SCALES),
            rod((13.6, 3.6), (13.6, -1.6), 2.2, 2.6, seam=False, **_SCALES),
        ],
        (16.0, 26.0),
    ),
    "jaw": LoosePart(
        [
            # Its tongue lies in it.
            rod((19.0, -0.6), (26.0, -0.8), 0.6, material="Fire", glint=True),
            rod((25.8, -0.9), (27.4, -2.2), 0.45, material="Fire"),
            rod((25.8, -0.7), (27.4, 0.6), 0.45, material="Fire"),
            poly([(11.6, -1.0), (21.8, -1.2), (25.0, -1.8), (22.6, 1.0), (17.0, 2.4), (12.4, 1.8)], material="Skin", bevel=0.8),
        ],
        (13.0, -1.0),
    ),
    "throat": LoosePart(
        [ball((15.4, 3.6), 5.0, 4.6, lean=0.9, material="Blight", glint=True)],
        (14.5, 0.5),
    ),
    "head": LoosePart(
        [
            # Broad at the jaw's hinge and narrow at the snout, as a viper's.
            poly([(9.6, 0.4), (8.4, -4.0), (10.6, -8.4), (15.4, -10.0), (19.2, -8.6), (21.4, -5.6), (26.2, -3.8), (26.6, -1.4), (23.2, -1.6), (18.6, -0.4), (13.4, 0.6)], bevel=1.1, seed=4, **_SCALES),
            # The dark line of its lip, its nostril, and the horn over its eye.
            rod((14.6, -0.8), (22.8, -1.9), 0.3, colour=OUTLINE, seam=False),
            box(23.8, -3.4, 24.8, -2.6, colour=OUTLINE, seam=False),
            poly([(12.4, -8.4), (10.6, -12.6), (15.6, -9.4)], material="Bone", bevel=0.5),
        ],
        (13.0, -1.0),
        room=_TALL,
    ),
}
