# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Cinder Rod: a torch, a small brazier on a long iron-shod rod. It looks out of its coal bowl; the flames over it
lean behind it as it goes, they flare as it winds up, and they go out as it dies."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_CHAR = dict(material="Oil", surface="grain")
_WOOD = dict(material="Wood", surface="grain")
_FIRE = dict(material="Fire", surface="flame")
_CORE = dict(material="Spark", seam=False, bevel=0.4)
# How far past the cell it reaches up.
_ROOM = 18


def _tongue(x: float, foot: float, tip: float, w: float, bend: float) -> list[tuple[float, float]]:
    """A tongue of flame standing on (`x`, `foot`), its tip at `tip`, licking over to one side."""
    tall = foot - tip
    return [
        (x - w * 0.7, foot), (x - w, foot - tall * 0.28), (x - w * 0.62, foot - tall * 0.55), (x - w * 0.1 + bend * 0.4, foot - tall * 0.78), (x + bend, tip),
        (x + w * 0.5 + bend * 0.5, foot - tall * 0.66), (x + w * 0.72, foot - tall * 0.46), (x + w, foot - tall * 0.24), (x + w * 0.7, foot),
    ]


PARTS = {
    "flame": LoosePart(
        [poly(_tongue(16.0, -2.6, -16.6, 3.9, 1.5), bevel=0.8, **_FIRE), poly(_tongue(16.0, -2.6, -11.4, 1.8, 0.6), **_CORE)],
        (16.0, -3.0),
        room=_ROOM,
    ),
    "rod": LoosePart(
        [
            rod((16.0, 5.0), (16.0, 25.0), 2.2, 2.0, seed=1, **_WOOD),
            # The iron claws that hold the bowl.
            rod((15.2, 9.6), (10.8, 5.4), 1.0, 0.8, **_CHAR),
            rod((16.8, 9.6), (21.2, 5.4), 1.0, 0.8, **_CHAR),
            box(13.1, 8.8, 18.9, 10.4, corner=0.5, material="Fire", glint=True),
            # Its grip, rings turned in its own wood, and the iron it is shod with.
            box(13.2, 15.0, 18.8, 16.3, corner=0.5, material="Wood"),
            box(13.2, 19.6, 18.8, 20.9, corner=0.5, material="Wood"),
            box(13.2, 22.4, 18.8, 26.2, corner=0.6, material="Oil", surface="rivets"),
            poly([(14.0, 26.0), (18.0, 26.0), (17.2, 28.4), (16.0, 30.4), (14.8, 28.4)], material="Bone", surface="pores", glint=True),
        ],
        (16.0, 26.0),
    ),
    "basket": LoosePart(
        [
            # The coals heaped over its rim.
            ball((12.0, -3.4), 2.0, 1.6, material="Fire"),
            ball((20.2, -3.6), 2.0, 1.6, material="Fire"),
            ball((16.1, -3.9), 2.6, 1.8, material="Fire"),
            # Its rim's thorns, and the charred bowl.
            poly([(8.0, -1.2), (7.0, -5.6), (10.4, -2.8)], bevel=0.7, **_CHAR),
            poly([(24.0, -1.2), (25.0, -5.6), (21.6, -2.8)], bevel=0.7, **_CHAR),
            poly([(8.6, -1.2), (23.4, -1.2), (22.6, 3.2), (19.8, 6.2), (16.0, 7.0), (12.2, 6.2), (9.4, 3.2)], bevel=1.1, seed=5, **_CHAR),
            # Embers glow through its cracks.
            poly([(9.9, 2.2), (10.5, 1.8), (11.2, 3.6), (12.6, 5.2), (11.6, 5.0), (10.4, 3.8)], material="Fire", seam=False),
            poly([(22.1, 2.2), (21.5, 1.8), (20.8, 3.6), (19.4, 5.2), (20.4, 5.0), (21.6, 3.8)], material="Fire", seam=False),
            box(7.4, -2.8, 24.6, -0.6, corner=0.9, material="Oil", surface="rivets"),
        ],
        (16.0, 6.5),
        room=_ROOM,
    ),
}
