# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bone Scepter: a slim ivory shaft with rings of void, and at its head two small tusks round a drop of
the void, which looks out from between them. The knuckle under its head turns loose; as it winds up the tusks draw apart
and the void flares behind its eyes."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_BONE = dict(material="Bone")
_PORES = dict(material="Bone", surface="pores")
# How far past the cell its head reaches.
_TALL = 20


def _tusk(side: float) -> list:
    def at(x: float, y: float) -> tuple[float, float]:
        return (16.0 + side * x, y)

    return [
        poly([at(0.4, 5.4), at(1.0, 3.2), at(4.8, 2.2), at(6.6, -0.6), at(6.8, -4.2), at(5.8, -7.6), at(3.6, -11.4), at(7.6, -9.2), at(9.8, -5.2), at(9.8, -0.6), at(8.0, 3.6), at(4.6, 5.8)],
             bevel=0.9, seed=5 if side < 0 else 9, **_PORES),
    ]


PARTS = {
    "flare": LoosePart(
        [
            poly([(16.0, -15.4), (17.8, -11.2), (21.2, -12.8), (21.0, -8.2), (24.2, -5.4), (21.8, -2.6), (22.4, 1.4), (9.6, 1.4), (10.2, -2.6), (7.8, -5.4), (11.0, -8.2), (10.8, -12.8), (14.2, -11.2)], material="Void", bevel=1.4, surface="streak"),
        ],
        (16.0, -3.0),
        room=_TALL,
    ),
    "shaft": LoosePart(
        [
            rod((16.0, 5.0), (16.0, 27.0), 1.9, 1.6, seed=8, **_PORES),
            *[box(13.6, y, 18.4, y + 1.6, corner=0.5, material="Void") for y in (13.4, 16.4, 23.6)],
            poly([(14.4, 26.6), (17.6, 26.6), (17.2, 28.6), (16.0, 30.6), (14.8, 28.6)], material="Void", glint=True),
            poly([(16.4, -12.0), (17.6, -8.8), (20.6, -6.2), (21.6, -3.0), (20.6, 0.4), (18.2, 2.4), (13.8, 2.4), (11.4, 0.4), (10.4, -3.0), (11.4, -6.2), (14.8, -8.6)], material="Void", bevel=1.1),
            box(11.8, -5.6, 20.4, 0.2, corner=2.6, material="Void", colour="#4a1450", seam=False),
        ],
        (16.0, 24.0),
        room=_TALL,
    ),
    "knuckle": LoosePart(
        [
            ball((13.6, 8.0), 1.9, 1.6, **_BONE),
            ball((18.4, 8.0), 1.9, 1.6, **_BONE),
            ball((16.0, 8.0), 2.5, 1.4, seam=False, **_BONE),
        ],
        (16.0, 8.0),
    ),
    "tusk_left": LoosePart(_tusk(-1.0), (14.5, 4.5), room=_TALL),
    "tusk_right": LoosePart(_tusk(1.0), (17.5, 4.5), room=_TALL),
}
