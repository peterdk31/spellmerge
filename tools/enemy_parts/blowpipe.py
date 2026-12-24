# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Blowpipe: a green bamboo tube with pale knots and a wide bone mouth. As it winds up it leans its mouth
at its aim, swells with breath, and the dart slides out; a tuft of red feathers stirs at its side."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart

_CANE = dict(material="Leaf", surface="grain")
_KNOT = dict(material="Bone", surface="pores")

PARTS = {
    "feathers": LoosePart(
        [poly([(18.0, 20.4), (25.0, 16.0), (23.4, 20.0), (27.0, 20.8), (23.0, 22.6), (25.0, 26.0), (18.0, 23.4)], material="Fire", surface="vein", bevel=0.6)],
        (18.0, 22.0),
    ),
    "tube": LoosePart(
        [
            rod((16.0, 11.0), (16.0, 27.4), 3.6, 3.0, seed=31, **_CANE),
            box(11.8, 21.2, 20.2, 24.4, corner=0.7, material="Wood", surface="grain"),
            box(12.0, 18.6, 20.0, 20.6, corner=0.7, **_KNOT),
            box(12.4, 25.0, 19.6, 26.8, corner=0.7, **_KNOT),
            poly([(14.0, 26.8), (18.0, 26.8), (16.0, 30.4)], material="Bone", glint=True),
        ],
        (16.0, 26.0),
    ),
    "breath": LoosePart(
        [ball((16.0, 15.0), 6.4, 6.0, lean=0.8, material="Leaf", surface="vein")],
        (16.0, 15.0),
    ),
    "dart": LoosePart(
        [
            rod((16.0, 4.0), (16.0, -3.6), 0.8, material="Wood"),
            poly([(14.0, -2.8), (18.0, -2.8), (16.0, -7.0)], material="Bone", glint=True),
            poly([(13.6, 2.0), (18.4, 2.0), (16.0, -1.2)], material="Fire", bevel=0.4),
        ],
        (16.0, 4.0),
        "mouth",
    ),
    "mouth": LoosePart(
        [
            rod((16.0, 4.0), (16.0, 11.4), 3.4, 3.4, seed=32, **_CANE),
            box(11.8, 9.4, 20.2, 11.4, corner=0.7, **_KNOT),
            poly([(9.8, 0.6), (22.2, 0.6), (20.4, 5.6), (11.6, 5.6)], bevel=0.9, **_KNOT),
            box(12.2, 1.4, 19.8, 3.0, corner=0.7, colour=OUTLINE, seam=False),
        ],
        (16.0, 11.0),
    ),
}
