# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Crypt Mite: a bundle of splints strapped into a beetle: six legs of kindling, a coat of quills
over one eye, and a splint of bone before it that it cuts with. It bunches up, legs braced and the splint out wide, and springs."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart, upright

_WOOD = dict(material="Wood", surface="grain")
_THIN = dict(material="Wood")


def _legs(side: float) -> list:
    def at(x: float, y: float) -> tuple[float, float]:
        return (16.0 + side * x, y)

    legs = []
    for hip, knee, foot in (((2.8, 23.6), (4.7, 21.4), (5.4, 25.4)), ((3.0, 25.2), (4.6, 23.8), (5.0, 28.0)), ((2.6, 26.4), (4.0, 26.0), (4.2, 30.0))):
        legs += [rod(at(*knee), at(*foot), 0.7, 0.4, **_THIN), rod(at(*hip), at(*knee), 0.7, 0.6, seam=False, **_THIN)]
    return legs


PARTS = {
    "legs": LoosePart(_legs(-1.0) + _legs(1.0), (16.0, 25.0)),
    "body": LoosePart(
        [
            upright([(12.2, 21.8), (10.2, 16.2), (13.0, 18.2), (12.2, 12.4), (14.9, 16.2), (15.8, 11.4), (17.4, 16.0), (20.0, 12.0), (19.2, 17.8), (21.8, 15.8), (20.0, 21.8)], bevel=0.7, seed=3, **_WOOD),
            rod((13.0, 14.6), (14.4, 20.0), 0.4, material="Bone"),
            ball((16.0, 23.4), 4.6, 4.5, lean=0.7, seed=5, **_WOOD),
            # The strap that holds it together.
            box(11.2, 25.6, 20.8, 27.4, corner=0.7, material="Skin"),
            ball((16.2, 22.4), 2.9, 2.7, material="Wood", colour=OUTLINE, seam=False),
        ],
        (16.0, 27.0),
    ),
    "fang": LoosePart(
        [
            poly([(17.2, 26.4), (19.8, 24.8), (20.9, 21.8), (20.8, 17.6), (22.3, 21.2), (22.0, 25.0), (20.2, 27.8), (17.8, 28.4)], material="Bone", bevel=0.7),
        ],
        (17.5, 27.0),
    ),
}
