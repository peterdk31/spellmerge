# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Topiary: a bush clipped as the wizard himself, hat, beard and all, on the wizard's own shaft, a bird's nest on its
brim. It lies in wait as one of the gardens' potted bushes (their own picture); a leaf of it that trembles and the nest
give it away. Winding up it is all thorns, and its ring takes the leaves off its robe, down to the twigs."""

from __future__ import annotations

from boss_designs.shapes import limb, mass
from garden_shapes import GOLD, OUTLINE, bare, clipped, daisy, leaf, nest, shaft, star, thorns
from sprite_rules import Part, Point

from . import LoosePart

_TALL = 32
# How far over the cell's own height the drawing sits.
_UP = -8.0


def _at(points: list[Point]) -> list[Point]:
    return [(x, y + _UP) for x, y in points]


_ROBE = _at([(10.6, 3.4), (16.0, 2.0), (21.4, 3.4), (24.2, 12.0), (27.0, 21.6), (24.4, 25.0), (20.6, 24.0), (16.0, 25.6), (11.4, 24.0), (7.6, 25.0), (5.0, 21.6), (7.8, 12.0)])
_CONE = _at([(10.0, -6.0), (12.2, -13.0), (14.4, -19.0), (18.0, -22.4), (23.4, -21.4), (24.8, -18.0), (21.0, -18.4), (20.4, -13.4), (22.0, -6.0)])
_BRIM = _at([(4.0, -4.6), (8.8, -7.4), (16.0, -6.4), (23.2, -7.4), (28.0, -4.6), (24.8, -2.4), (16.0, -1.4), (7.2, -2.4)])
_BEARD = _at([(9.4, 2.2), (12.6, 4.2), (16.0, 3.2), (19.4, 4.2), (22.6, 2.2), (21.6, 9.4), (18.4, 15.0), (16.0, 20.0), (13.6, 15.0), (10.4, 9.4)])


def _sleeve(side: int) -> list[Part]:
    ax, ay = 16.0 + side * 6.8, 8.0 + _UP
    points = [(ax - side * 1.6, ay - 3.2), (ax + side * 3.4, ay - 0.4), (ax + side * 6.2, ay + 6.0), (ax + side * 5.6, ay + 9.4), (ax + side * 1.4, ay + 8.4), (ax - side * 1.6, ay + 3.4)]
    return clipped(points, 11 + side, 0.9, rim=2.0)


def _beard() -> list[Part]:
    """The dark under the brim, which its eyes look out of, and its beard in flower."""
    dark = _at([(9.6, -3.6), (22.4, -3.6), (22.8, 2.6), (16.0, 5.4), (9.2, 2.6)])
    parts = [mass(dark, rim=1.0, colour=OUTLINE, seam=False), *clipped(_BEARD, 21, 0.7, material="Bone", rim=2.0, lean=0.6)]
    for x, y in ((12.4, 7.4), (19.0, 8.6), (15.4, 11.4), (17.6, 14.4), (14.6, 16.0), (16.4, 6.6)):
        parts += daisy(x, y + _UP, 0.62)
    parts += [mass(_at([(16.0, 2.6), (16.0 + side * 3.4, 2.2), (16.0 + side * 6.8, 4.2), (16.0 + side * 3.0, 5.2)]), rim=1.0, material="Bone") for side in (-1, 1)]
    return parts


def _hat() -> list[Part]:
    band = _at([(10.6, -8.2), (16.0, -6.6), (21.6, -8.2)])
    return [
        *clipped(_CONE, 8, rim=2.6), *clipped(_BRIM, 15, rim=1.6),
        limb(band, [1.2, 1.3, 1.2], **GOLD), star((16.0, -8.0 + _UP), 3.0), *nest(24.6, -7.4 + _UP, 0.1),  # type: ignore[arg-type]
    ]


PARTS = {
    "tuft": LoosePart(leaf(9.5, -3.5, -0.9, 4.6, 1.5, "Yew"), (9.5, -3.5), room=_TALL),
    "nest": LoosePart(nest(21.4, -4.0, 0.32), (21.5, -4.0), room=_TALL),
    "shaft": LoosePart(shaft(12.0, 5, (20.6, 24.6), "Void", False), (16.0, 26.0)),
    "thorns": LoosePart([*thorns(_ROBE, 4), *thorns(_CONE, 8), *thorns(_BRIM, 15, 1.6)], (16.0, 14.0), room=_TALL + 4),
    "twigs": LoosePart(bare(_ROBE, 4), (16.0, 16.0), room=_TALL),
    "robe": LoosePart(clipped(_ROBE, 4), (16.0, 16.0), room=_TALL),
    "sleeve_left": LoosePart(_sleeve(-1), (9.0, 0.0), room=_TALL),
    "sleeve_right": LoosePart(_sleeve(1), (23.0, 0.0), room=_TALL),
    "beard": LoosePart(_beard(), (16.0, -6.0), room=_TALL),
    "hat": LoosePart(_hat(), (16.0, -10.5), room=_TALL),
}
