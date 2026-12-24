# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Torch: a garden torch of green bamboo with a bast-wrapped grip, a woven bowl for a head and a tall flame out of
it, which leans behind it as it goes, flares as it winds up and sinks when it is hit or wet."""

from boss_designs.shapes import band, curve, limb, mass, relit, stretch
from sprite_rules import poly

from . import LoosePart

_CANE = [(16.0, 30.0), (15.6, 18.0), (16.2, 5.0), (16.0, -3.0)]
_X, _Y = 16.0, -6.0
_ROOM = 30

PARTS = {
    "flame": LoosePart(
        [
            poly(curve([(_X - 5.6, _Y - 3.0), (_X - 6.0, _Y - 10.0), (_X - 3.4, _Y - 13.0), (_X - 2.6, _Y - 19.0), (_X + 1.0, _Y - 14.5), (_X + 3.4, _Y - 17.0), (_X + 5.8, _Y - 10.0), (_X + 5.4, _Y - 3.0)], True), material="Fire", bevel=1.0),
            poly(curve([(_X - 3.2, _Y - 3.0), (_X - 3.0, _Y - 8.5), (_X - 0.4, _Y - 12.5), (_X + 2.6, _Y - 8.5), (_X + 3.2, _Y - 3.0)], True), material="Spark", bevel=0.6, seam=False),
        ],
        (_X, _Y - 4.0),
        room=_ROOM,
    ),
    "cane": LoosePart(
        [
            limb(_CANE, [2.0, 2.0, 2.0], material="Leaf", surface="grain", seed=4),
            *[band(_CANE, share, 2.3, 0.6, material="Leaf") for share in (0.1, 0.32, 0.62, 0.85)],
            stretch(_CANE, 0.4, 0.55, 2.6, material="Wood", surface="wrap"),
        ],
        (16.0, 26.0),
        room=_ROOM,
    ),
    "bowl": LoosePart(
        [
            relit(mass([(_X - 6.6, _Y - 6.0), (_X + 6.6, _Y - 6.0), (_X + 5.4, _Y + 3.0), (_X + 2.4, _Y + 6.4), (_X - 2.4, _Y + 6.4), (_X - 5.4, _Y + 3.0)], rim=2.4, smooth=False, material="Wood", surface="board"), 0.1, 0.8),
            limb([(_X - 6.8, _Y - 6.0), (_X, _Y - 5.2), (_X + 6.8, _Y - 6.0)], [1.1, 1.2, 1.1], material="Leaf"),
        ],
        (_X, _Y + 6.0),
        room=_ROOM,
    ),
}
