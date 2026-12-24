# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Storm Fork: a tuning fork the storm struck. Its two long prongs spring apart as it winds up and
arcs climb between them; its foot is the bolt that struck it, zigzag to the ground."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_WOOD = dict(material="Wood", surface="grain")
_ARC = dict(material="Arc", surface="streak", glint=True)


def _mirror(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
    return [(32.0 - x, y) for x, y in points]


_TIP = [(5.2, 5.4), (6.0, 1.8), (7.4, 2.8), (9.4, -2.6), (9.2, 1.6), (10.4, 1.4), (9.0, 5.4)]


def _prong(side: int) -> list:
    def at(x: float, y: float) -> tuple[float, float]:
        return (x, y) if side < 0 else (32.0 - x, y)

    return [
        rod(at(12.2, 17.0), at(8.0, 14.6), 1.9, 1.9, seam=False, seed=3 - side, **_WOOD),
        rod(at(8.0, 14.6), at(7.0, 5.6), 1.9, 1.7, seam=False, seed=5 - side, **_WOOD),
        poly(_TIP if side < 0 else _mirror(_TIP), bevel=0.6, **_ARC),
        box(4.9 if side < 0 else 22.7, 8.6, 9.3 if side < 0 else 27.1, 10.4, corner=0.5, **_ARC),
    ]


PARTS = {
    "prong_left": LoosePart(_prong(-1), (12.0, 17.0)),
    "prong_right": LoosePart(_prong(1), (20.0, 17.0)),
    "stem": LoosePart(
        [
            # The bolt it stands on.
            poly([(14.2, 21.0), (18.6, 21.0), (17.6, 23.8), (20.4, 23.8), (16.0, 30.6), (16.4, 26.4), (13.2, 26.4)], bevel=0.7, **_ARC),
            ball((16.0, 17.6), 6.9, 5.0, lean=0.7, seed=6, cracks=[[(20.8, 20.6), (21.6, 18.6), (21.0, 17.0)]], **_WOOD),
            box(12.6, 21.2, 19.4, 23.0, corner=0.6, material="Wood", surface="wrap"),
        ],
        (16.0, 22.0),
    ),
    "arc": LoosePart(
        [poly([(8.4, 9.0), (12.0, 6.6), (13.6, 8.8), (17.0, 6.0), (18.8, 8.6), (23.6, 7.0), (19.6, 10.8), (17.6, 8.6), (13.8, 11.4), (12.0, 9.2)], bevel=0.5, **_ARC)],
        (16.0, 8.5),
    ),
}
