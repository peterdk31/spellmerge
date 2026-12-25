# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Paddle: an oar stood on its grip, its blade up, bleached pale so it stands out on sand. A wet rope hangs
from its neck; it hauls its blade back as it winds up, and a wave crests over it."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_ROPE = dict(material="Bone", surface="pores")

PARTS = {
    "rope": LoosePart(
        [
            rod((20.0, 20.0), (23.6, 23.0), 0.9, 0.8, **_ROPE),
            rod((23.6, 23.0), (24.2, 26.4), 0.8, 0.6, **_ROPE),
            ball((24.3, 27.0), 1.4, 1.5, material="Water", glint=True),
        ],
        (19.5, 20.0),
    ),
    "shaft": LoosePart(
        [
            rod((16.0, 16.0), (16.0, 28.0), 1.9, 1.6, material="Wood", surface="grain", seed=21),
            rod((11.8, 28.8), (20.2, 28.8), 1.5, material="Bone", surface="pores"),
        ],
        (16.0, 26.0),
    ),
    "wave": LoosePart(
        [
            poly([(7.0, 9.0), (4.4, 3.0), (5.0, -2.2), (9.0, -5.8), (15.0, -7.2), (21.6, -6.2), (26.4, -2.6), (28.0, 2.2), (26.4, 4.4), (24.6, 1.0), (21.4, -1.0), (17.6, -0.4), (15.6, 3.0), (17.0, 9.0)], material="Water", surface="streak", bevel=1.1),
            rod((8.0, -3.6), (14.6, -6.0), 0.6, material="Ice", seam=False),
            rod((14.6, -6.0), (21.0, -5.0), 0.6, material="Ice", seam=False),
            ball((26.8, 5.4), 1.3, 1.4, material="Ice", glint=True),
            ball((23.4, 3.4), 0.9, 1.0, material="Ice", glint=True),
        ],
        (16.0, 7.0),
        "blade",
    ),
    "blade": LoosePart(
        [
            poly([(16.0, 0.4), (20.6, 1.4), (23.4, 4.6), (24.0, 10.6), (22.2, 15.4), (18.4, 18.6), (13.6, 18.6), (9.8, 15.4), (8.0, 10.6), (8.6, 4.6), (11.4, 1.4)], material="Bone", surface="grain", bevel=1.1, seed=22, cracks=[[(21.8, 12.0), (20.6, 13.2), (20.8, 14.6)]]),
            poly([(11.8, 1.8), (16.0, 0.9), (20.2, 1.8), (22.8, 5.0), (9.2, 5.0)], material="Water", bevel=0.7),
            rod((16.0, 14.4), (16.0, 18.4), 0.6, material="Bone"),
            box(12.8, 18.2, 19.2, 20.0, corner=0.6, material="Water", glint=True),
            box(13.0, 20.4, 19.0, 21.8, corner=0.6, **_ROPE),
        ],
        (16.0, 20.0),
    ),
}
