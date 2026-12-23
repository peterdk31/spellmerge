# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Crypt Mite: a bundle of splints strapped into a beetle: six legs of kindling, a coat of quills
over one eye, and a splint of bone before it that it cuts with. It bunches up, quills thrown back, and springs."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart, upright

_WOOD = dict(material="Wood", surface="grain")
_THIN = dict(material="Wood")


def _legs(side: float) -> list:
    def at(x: float, y: float) -> tuple[float, float]:
        return (16.0 + side * x, y)

    legs = []
    for hip, knee, foot in (((2.8, 23.6), (5.6, 21.2), (7.0, 25.4)), ((3.0, 25.2), (5.4, 23.8), (6.2, 28.0)), ((2.6, 26.4), (4.0, 26.0), (4.2, 30.0))):
        legs += [rod(at(*knee), at(*foot), 0.7, 0.4, **_THIN), rod(at(*hip), at(*knee), 0.7, 0.6, seam=False, **_THIN)]
    return legs


PARTS = {
    "legs_left": LoosePart(_legs(-1.0), (13.0, 25.0)),
    "legs_right": LoosePart(_legs(1.0), (19.0, 25.0)),
    "quills": LoosePart(
        [
            upright([(12.2, 21.8), (9.6, 16.2), (13.0, 18.2), (12.2, 12.4), (14.9, 16.2), (15.8, 10.2), (17.4, 16.0), (20.0, 12.0), (19.2, 17.8), (22.4, 15.8), (20.0, 21.8)], bevel=0.7, seed=3, **_WOOD),
            rod((13.0, 14.6), (14.4, 20.0), 0.4, material="Bone"),
        ],
        (16.0, 21.5),
    ),
    "bundle": LoosePart(
        [
            ball((16.0, 23.4), 4.6, 4.5, lean=0.7, seed=5, **_WOOD),
            # The strap that holds it together.
            box(11.2, 25.6, 20.8, 27.4, corner=0.7, material="Skin"),
            ball((16.2, 22.4), 2.9, 2.7, material="Wood", colour=OUTLINE, seam=False),
        ],
        (16.0, 27.0),
    ),
    "fang": LoosePart(
        [
            poly([(17.2, 26.4), (19.8, 24.8), (21.4, 21.8), (21.4, 17.6), (23.4, 21.2), (23.0, 25.0), (20.4, 27.8), (17.8, 28.4)], material="Bone", bevel=0.7),
        ],
        (17.5, 27.0),
    ),
}
