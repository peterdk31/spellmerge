# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Storm Fork: a long staff whose head is a tuning fork. Its two prongs spring apart as it winds up and arcs
climb between them; its tip is the bolt that struck it, zigzag to the ground."""

from sprite_rules import box, poly, rod

from . import LoosePart, upright

_WOOD = dict(material="Wood", surface="grain")
_ARC = dict(material="Arc", surface="streak", glint=True)
# How far past the cell it reaches up.
_ROOM = 18

_TIP = [(6.6, -10.2), (6.4, -12.4), (8.2, -16.0), (10.0, -12.4), (9.8, -10.2)]


def _prong(side: int) -> list:
    def at(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
        return points if side < 0 else [(32.0 - x, y) for x, y in points]

    left, right = sorted(x for x, _ in at([(5.8, 0.0), (10.6, 0.0)]))
    return [
        upright(at([(6.4, -10.4), (10.0, -10.4), (10.2, -0.6), (6.2, -0.6)]), bevel=0.5, seed=5 - side, **_WOOD),
        poly(at(_TIP), bevel=0.7, **_ARC),
        box(left, -10.6, right, -9.2, corner=0.4, **_ARC),
    ]


PARTS = {
    "prong_left": LoosePart(_prong(-1), (8.0, -1.0), room=_ROOM),
    "prong_right": LoosePart(_prong(1), (24.0, -1.0), room=_ROOM),
    "stem": LoosePart(
        [
            # The bolt it stands on.
            poly([(14.2, 24.0), (18.2, 24.0), (17.2, 26.2), (19.0, 26.2), (15.8, 30.6), (16.2, 27.8), (13.8, 27.8)], bevel=0.7, **_ARC),
            rod((16.0, 7.0), (16.0, 24.0), 2.2, 2.1, seed=6, **_WOOD),
            # Its grip, between two rings of the storm.
            box(13.2, 15.6, 18.8, 22.6, corner=0.6, **_WOOD),
            box(12.8, 14.4, 19.2, 15.8, corner=0.5, **_ARC),
            box(12.8, 22.4, 19.2, 23.8, corner=0.5, **_ARC),
            # The fork's round, where the shaft parts in two.
            upright([(6.2, -1.6), (10.2, -1.6), (10.6, -0.4), (12.4, 0.6), (19.6, 0.6), (21.4, -0.4), (21.8, -1.6), (25.8, -1.6), (25.2, 2.6), (23.0, 5.6), (19.4, 7.2), (18.4, 9.4), (13.6, 9.4), (12.6, 7.2), (9.0, 5.6), (6.8, 2.6)],
                    bevel=1.0, seed=9, **_WOOD),
        ],
        (16.0, 22.0),
        room=_ROOM,
    ),
    "arc": LoosePart(
        [poly([(8.4, 9.0), (12.0, 6.6), (13.6, 8.8), (17.0, 6.0), (18.8, 8.6), (23.6, 7.0), (19.6, 10.8), (17.6, 8.6), (13.8, 11.4), (12.0, 9.2)], bevel=0.5, **_ARC)],
        (16.0, 8.5),
    ),
}
