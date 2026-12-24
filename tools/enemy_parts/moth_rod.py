# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Moth Rod: a dark rod with a moth for a head, pale wings with an eye on each. It flies lying down, head first, both
wings beating above it and its shaft swinging behind."""

from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod

from . import LoosePart

# How far past the cell its head reaches.
_TALL = 24
_WING = 1.16
_WOOD = dict(material="Wood", surface="grain")


def _wing(side: int) -> list[Part]:
    """Its hind wing, its fore wing over it, a vein and the eye on each; told on the right."""

    def at(x: float, y: float) -> tuple[float, float]:
        # (Told a little smaller than drawn, from where it is hung.)
        x, y = 17.0 + (x - 17.0) * _WING, -3.0 + (y + 3.0) * _WING
        return (x if side > 0 else 32.0 - x, y)

    fore = [(17.6, -4.6), (21.0, -9.4), (26.0, -12.6), (29.6, -12.4), (29.4, -8.4), (27.0, -3.6), (22.4, -1.0), (17.8, -1.2)]
    hind = [(17.6, -2.4), (22.6, -1.8), (26.6, 1.0), (26.0, 4.6), (23.4, 7.2), (20.6, 4.6), (17.8, 0.8)]

    def rim(points: list[tuple[float, float]]) -> Part:
        """A thin cold edge round a wing, so that it stands out in the graveyard's dark."""
        x, y = sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points)
        return poly([at(x + (p[0] - x) * 1.13, y + (p[1] - y) * 1.13) for p in points], material="Ice", colour=PALETTE["Ice"][2], seam=False)

    return [
        rim(hind),
        rim(fore),
        poly([at(*p) for p in hind], material="Bone", surface="pores", bevel=0.8, seed=4),
        ball(at(23.4, 2.6), 2.0, 2.0, material="Void"),
        poly([at(*p) for p in fore], material="Bone", surface="pores", bevel=0.9, seed=7),
        rod(at(18.4, -3.4), at(27.6, -10.6), 0.4, material="Stone", seam=False),
        ball(at(25.4, -7.6), 2.7, 2.7, material="Void"),
        ball(at(25.4, -7.6), 1.2, 1.2, material="Void", colour=OUTLINE, seam=False),
    ]


def _feeler(side: int) -> list[Part]:
    return [
        rod((16.0 + side * 1.4, -7.4), (16.0 + side * 3.6, -12.4), 0.5, material="Wood", seam=False),
        rod((16.0 + side * 3.6, -12.4), (16.0 + side * 6.6, -13.6), 0.7, 0.4, material="Bone", seam=False),
    ]


PARTS = {
    "shaft": LoosePart(
        [
            rod((16.0, 0.0), (16.0, 26.8), 1.9, 1.7, seed=12, **_WOOD),
            box(13.7, 6.6, 18.3, 8.0, corner=0.4, material="Stone", surface="rivets"),
            box(13.7, 12.4, 18.3, 13.8, corner=0.4, material="Stone", surface="rivets"),
            poly([(14.4, 26.2), (17.6, 26.2), (16.0, 30.6)], material="Bone", glint=True),
        ],
        (16.0, 1.0),
        room=_TALL,
    ),
    "wing_left": LoosePart(_wing(-1), (15.0, -3.0), room=_TALL),
    "wing_right": LoosePart(_wing(1), (17.0, -3.0), room=_TALL),
    "head": LoosePart([*_feeler(-1), *_feeler(1), ball((16.0, -3.4), 5.4, 5.0, lean=0.7, seed=5, **_WOOD)], (16.0, 0.0), room=_TALL),
}
