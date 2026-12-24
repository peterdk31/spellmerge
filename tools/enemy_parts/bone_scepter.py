# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bone Scepter: two tusks curled up round a drop of the void, which looks out from between them.
Three knuckles on a thin rod carry them, the upper one turning loose; as it
winds up the tusks draw apart and the void flares behind its eyes."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_BONE = dict(material="Bone")
_PORES = dict(material="Bone", surface="pores")


def _tusk(side: float) -> list:
    def at(x: float, y: float) -> tuple[float, float]:
        return (16.0 + side * x, y)

    return [
        poly([at(0.4, 19.0), at(1.0, 16.4), at(5.4, 15.4), at(7.6, 12.0), at(8.0, 7.6), at(6.8, 3.6), at(4.0, -1.0), at(8.6, 1.2), at(11.4, 6.0), at(11.6, 11.6), at(9.4, 16.6), at(5.4, 19.4)],
             bevel=1.0, seed=5 if side < 0 else 9, **_PORES),
        # A ring of void round its root.
        rod(at(4.6, 14.8), at(6.4, 19.0), 0.9, material="Void"),
    ]


PARTS = {
    "flare": LoosePart(
        [
            poly([(16.0, -4.4), (18.0, 0.4), (21.8, -1.6), (21.6, 3.6), (25.0, 6.6), (22.4, 9.8), (23.2, 14.4), (8.8, 14.4), (9.6, 9.8), (7.0, 6.6), (10.4, 3.6), (10.2, -1.6), (14.0, 0.4)], material="Void", bevel=1.4, surface="streak"),
        ],
        (16.0, 9.0),
    ),
    "core": LoosePart(
        [
            rod((16.0, 14.0), (16.0, 27.0), 1.1, material="Wood", surface="grain", seed=8),
            poly([(14.4, 26.4), (17.6, 26.4), (17.2, 28.4), (16.0, 30.6), (14.8, 28.4)], material="Void", glint=True),
            # The two of its knuckles that hold still, under the one that turns.
            ball((13.9, 25.1), 1.4, 1.1, **_BONE),
            ball((18.1, 25.1), 1.4, 1.1, **_BONE),
            ball((16.0, 25.1), 2.0, 0.9, seam=False, **_BONE),
            ball((13.4, 22.4), 1.6, 1.3, **_BONE),
            ball((18.6, 22.4), 1.6, 1.3, **_BONE),
            ball((16.0, 22.4), 2.3, 1.1, seam=False, **_BONE),
            poly([(16.4, -0.4), (17.8, 2.8), (21.2, 6.0), (22.4, 9.4), (21.2, 13.0), (18.6, 15.2), (13.6, 15.2), (10.8, 13.0), (9.8, 9.4), (11.0, 6.0), (14.8, 3.4)], material="Void", bevel=1.1),
            box(12.0, 6.6, 20.4, 12.8, corner=2.6, material="Void", colour="#4a1450", seam=False),
        ],
        (16.0, 24.0),
    ),
    "knuckle": LoosePart(
        [
            ball((13.0, 20.2), 1.9, 1.5, **_BONE),
            ball((19.0, 20.2), 1.9, 1.5, **_BONE),
            ball((16.0, 20.2), 2.7, 1.3, seam=False, **_BONE),
        ],
        (16.0, 20.0),
    ),
    "tusk_left": LoosePart(_tusk(-1.0), (14.0, 18.0)),
    "tusk_right": LoosePart(_tusk(1.0), (18.0, 18.0)),
}
