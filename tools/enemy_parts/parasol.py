# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Parasol: a beach parasol in teal and white, shut in flight and flung open for its gust. Its canopy is five gores hung
from its top, the outer ones behind, which its scene turns out like a fan's ribs."""

from sprite_rules import Part, ball, box, poly, rod

from . import LoosePart

# How far past the cell its head reaches.
_TALL = 24
_TOP = (16.0, -13.0)


def _gore(material: str, other: str) -> list[Part]:
    """One gore hanging straight down from the top, its hem scalloped."""
    return [
        poly(
            [(15.2, -13.6), (16.8, -13.6), (18.6, -8.0), (19.9, 0.0), (18.4, 1.4), (17.2, 1.2), (16.0, 2.4), (14.8, 1.2), (13.6, 1.4), (12.1, 0.0), (13.4, -8.0)],
            material=material,
            bevel=0.8,
        ),
        # The band across it in the other colour, so shut it is teal and white too.
        poly([(13.35, -7.8), (16.0, -6.6), (18.65, -7.8), (19.25, -4.0), (16.0, -2.6), (12.75, -4.0)], material=other, bevel=0.6, seam=False),
    ]


PARTS = {
    "shaft": LoosePart(
        [
            rod((16.0, 4.0), (16.0, 27.0), 1.4, 1.3, material="Bone", surface="pores", seed=3),
            box(14.0, 14.0, 18.0, 15.4, corner=0.4, material="Water"),
            box(14.0, 20.0, 18.0, 21.4, corner=0.4, material="Water"),
            poly([(14.3, 26.6), (17.7, 26.6), (16.0, 30.6)], material="Water", glint=True),
        ],
        (16.0, 6.0),
        room=_TALL,
    ),
    "gore_teal": LoosePart(_gore("Water", "Bone"), _TOP, room=_TALL),
    "gore_white": LoosePart(_gore("Bone", "Water"), _TOP, room=_TALL),
    "head": LoosePart(
        [ball((16.0, 5.4), 5.4, 4.6, lean=0.7, material="Bone", surface="pores", seed=8)],
        (16.0, 5.0),
        room=_TALL,
    ),
    "top": LoosePart([ball((16.0, -13.8), 1.5, 1.9, material="Spark", glint=True)], (16.0, -13.0), room=_TALL),
}
