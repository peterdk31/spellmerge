# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Topiary as an elite: clipped as a peacock, crest, hooked beak and star of gold. It lies in wait as the gardens'
bush of three balls (their own picture), a tuft of it a little wrong. Winding up its tail is shut and all thorns; as its
ring leaves, the tail fans out, an eye on every feather."""

from __future__ import annotations

from boss_designs.shapes import limb, turned
from garden_shapes import GOLD, OUTLINE, bar, bare, clipped, leaf, round_of, shaft, star, thorns
from sprite_rules import PALETTE, Part, Point, ball, box, poly

from . import LoosePart

_TALL = 40
_UP = -5.0
# Where the tail's feathers meet.
_HUB: Point = (15.0, 7.0)


def _at(points: list[Point]) -> list[Point]:
    return [(x, y + _UP) for x, y in points]


_BODY = _at([(8.0, 9.0), (12.0, 4.4), (18.0, 4.0), (23.4, 8.0), (24.6, 14.0), (20.0, 19.6), (13.0, 20.4), (8.0, 16.0)])
_NECK = _at([(16.4, 9.0), (15.8, 2.0), (15.6, -4.4), (18.0, -8.6), (22.4, -6.4), (22.0, -2.6), (21.2, 3.0), (23.6, 9.6), (20.0, 13.0)])
_WING = _at([(9.0, 8.4), (14.0, 7.2), (18.0, 11.0), (15.0, 16.4), (10.4, 17.4), (7.0, 14.0)])
_HEAD = _at(round_of(18.8, -9.4, 5.4, 5.0))


def _feather() -> list[Part]:
    """One feather of the tail, upright, the eye near its end."""
    x, foot = _HUB
    top = foot - 25.0
    points = [(x - 1.0, foot), (x - 2.6, top + 10.4), (x - 3.2, top + 4.0), (x, top - 1.4), (x + 3.2, top + 4.0), (x + 2.6, top + 10.4), (x + 1.0, foot)]
    parts = [*clipped(points, 30, 0.8, rim=1.6, lean=0.5), limb([(x, foot - 3.0), (x, top + 7.0)], [0.35, 0.35], colour=PALETTE["Leaf"][0], seam=False)]
    gold = PALETTE["Spark"]
    return [*parts, ball((x, top + 3.6), 2.6, 3.1, colour=OUTLINE, seam=False), ball((x, top + 3.6), 2.0, 2.5, colour=gold[1], seam=False),
            ball((x - 0.3, top + 3.2), 1.0, 1.4, colour=gold[2], seam=False), box(x - 0.35, top + 2.0, x + 0.35, top + 5.2, colour=OUTLINE, seam=False)]


def _head() -> list[Part]:
    """Its neck and its head, its crest, and a short beak hooked at the end."""
    parts = [*clipped(_NECK, 7, rim=2.4), limb(_at([(14.8, 1.2), (18.0, 3.0), (22.0, 1.4)]), [1.1, 1.3, 1.1], **GOLD), star((18.6, 3.0 + _UP), 1.9, material="Bone")]  # type: ignore[arg-type]
    beak = _at([(22.8, -12.2), (26.0, -11.6), (28.6, -9.6), (28.8, -6.0), (26.6, -7.8), (22.8, -6.8)])
    parts += [poly(beak, bevel=0.8, **GOLD), limb(_at([(23.2, -9.0), (26.8, -8.6)]), [0.35, 0.3], colour=OUTLINE, seam=False)]  # type: ignore[arg-type]
    parts += clipped(_HEAD, 6, rim=2.2)
    for turn in (-0.75, -0.3, 0.15):
        parts += turned([limb([(17.0, -13.4), (17.0, -18.0)], [0.5, 0.45], **GOLD), ball((17.0, -19.4), 1.35, 1.35, **GOLD)], (17.0, -13.0), turn, (17.0, -13.0 + _UP))  # type: ignore[arg-type]
    return [*parts, ball((19.6, -10.0 + _UP), 3.0, 2.7, colour=OUTLINE, seam=False)]


PARTS = {
    "tuft": LoosePart(leaf(12.0, -19.0, -0.7, 4.4, 1.4), (12.0, -19.0), room=_TALL),
    "feather": LoosePart(_feather(), _HUB, room=_TALL),
    "shaft": LoosePart([*shaft(10.0, 5, (19.6, 24.0), "Void", False), bar(12.6, 14.6, 19.4, 16.6)], (16.0, 26.0)),
    "thorns": LoosePart([*thorns(_BODY, 4), *thorns(_NECK, 7, 1.8), *thorns(_HEAD, 6, 1.6)], (16.0, 8.0), room=_TALL),
    "twigs": LoosePart(bare(_BODY, 4), (16.0, 8.0), room=_TALL),
    "body": LoosePart([*clipped(_BODY, 4), *clipped(_WING, 9, 1.1, rim=1.8, lean=0.7)], (16.0, 8.0), room=_TALL),
    "head": LoosePart(_head(), (19.0, 4.0), room=_TALL),
}
