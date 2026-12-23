# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Cinder Rod: a brazier on a charred rod. It looks out of its coal basket; the flames in it lean
behind it as it goes, a great one flares up out of the coals as it winds up, and they go out as it dies."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_CHAR = dict(material="Oil", surface="grain")
_WOOD = dict(material="Wood", surface="grain")
_FIRE = dict(material="Fire", surface="flame")
_CORE = dict(material="Spark", seam=False, bevel=0.4)


def _tongue(x: float, foot: float, tip: float, w: float, bend: float) -> list[tuple[float, float]]:
    """A tongue of flame standing on (`x`, `foot`), its tip at `tip`, licking over to one side."""
    tall = foot - tip
    return [
        (x - w * 0.7, foot), (x - w, foot - tall * 0.28), (x - w * 0.62, foot - tall * 0.55), (x - w * 0.1 + bend * 0.4, foot - tall * 0.78), (x + bend, tip),
        (x + w * 0.5 + bend * 0.5, foot - tall * 0.66), (x + w * 0.72, foot - tall * 0.46), (x + w, foot - tall * 0.24), (x + w * 0.7, foot),
    ]


PARTS = {
    "flame": LoosePart(
        [poly(_tongue(16.0, 12.5, 0.6, 3.5, 1.4), bevel=0.8, **_FIRE), poly(_tongue(16.0, 12.5, 5.0, 1.6, 0.6), **_CORE)],
        (16.0, 12.0),
    ),
    "flare": LoosePart(
        [poly(_tongue(16.0, 13.0, -5.0, 5.4, -1.8), bevel=1.1, **_FIRE), poly(_tongue(16.0, 13.0, 0.6, 2.8, -0.8), **_CORE)],
        (16.0, 13.0),
        "flame",
    ),
    "rod": LoosePart(
        [
            rod((16.0, 20.0), (16.0, 27.0), 1.9, 1.6, seed=1, **_WOOD),
            # The charred claws that hold the basket.
            rod((15.0, 24.4), (9.8, 20.6), 1.0, 0.8, **_CHAR),
            rod((17.0, 24.4), (22.2, 20.6), 1.0, 0.8, **_CHAR),
            box(13.2, 23.6, 18.8, 25.6, corner=0.5, material="Fire", glint=True),
            poly([(14.0, 26.8), (18.0, 26.8), (17.0, 29.0), (16.0, 30.4), (15.0, 29.0)], material="Bone", surface="pores", glint=True),
        ],
        (16.0, 26.0),
    ),
    "basket": LoosePart(
        [
            # The coals heaped over its rim.
            ball((11.4, 11.8), 2.3, 1.8, material="Fire"),
            ball((20.8, 11.6), 2.3, 1.9, material="Fire"),
            ball((16.2, 11.2), 3.0, 2.0, material="Fire"),
            # Its rim's thorns, and the charred bowl.
            poly([(6.0, 14.4), (4.6, 8.4), (8.6, 12.2)], bevel=0.7, **_CHAR),
            poly([(26.0, 14.4), (27.4, 8.4), (23.4, 12.2)], bevel=0.7, **_CHAR),
            poly([(6.6, 14.4), (25.4, 14.4), (24.4, 18.6), (21.4, 21.8), (16.0, 23.0), (10.6, 21.8), (7.6, 18.6)], bevel=1.3, seed=5, **_CHAR),
            # Embers glow through its cracks.
            poly([(8.6, 17.0), (9.4, 16.6), (10.2, 19.0), (11.6, 20.6), (10.6, 20.6), (9.2, 19.0)], material="Fire", seam=False),
            poly([(23.4, 17.0), (22.6, 16.6), (22.0, 18.8), (20.4, 20.8), (21.4, 20.6), (22.8, 19.0)], material="Fire", seam=False),
            box(5.4, 12.2, 26.6, 14.8, corner=1.0, material="Oil", surface="rivets"),
        ],
        (16.0, 22.5),
    ),
}
