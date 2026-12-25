# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Hoe: a goose neck of polished steel on the wizard's own shaft, at its end a blade for a face: gold feathers on its
brow, a notched edge for teeth and earth in its jaw. Its neck is two lengths, each hung from the one below, so it coils
back as it winds up and strikes."""

from __future__ import annotations

import math

from boss_designs.shapes import curve, limb, mass, turned
from garden_shapes import GOLD, dot, STEEL, collar, flat, leaf, shaft
from sprite_rules import OUTLINE, PALETTE, Part, Point, poly

from . import LoosePart

_TALL = 24
# Its neck's joints, from the collar to where the blade hangs, and its line at rest.
_LOW: list[Point] = [(16.0, 10.0), (11.4, 4.6), (8.6, -3.0)]
_HIGH: list[Point] = [(8.6, -3.0), (11.4, -10.6), (18.6, -12.6), (24.0, -9.4)]
_X, _Y = _HIGH[-1]
_JAW: Point = (18.5, -1.0)


def _neck(line: list[Point], radii: list[float]) -> list[Part]:
    """A length of the neck with rings of gold square to it."""
    parts: list[Part] = [limb(line, radii, **STEEL)]  # type: ignore[arg-type]
    way = curve(line)
    for i in range(3, len(way) - 2, 4):
        (ax, ay), (bx, by), (x, y) = way[i - 1], way[i + 1], way[i]
        long = math.hypot(bx - ax, by - ay)
        ux, uy = -(by - ay) / long, (bx - ax) / long
        parts.append(limb([(x - ux * 2.4, y - uy * 2.4), (x + ux * 2.4, y + uy * 2.4)], [0.55, 0.55], colour=PALETTE["Spark"][1]))
        parts.append(dot(x - ux * 1.5 if ux > 0 else x + ux * 1.5, y - uy * 1.5 if ux > 0 else y + uy * 1.5, 0.45, PALETTE["Spark"][2]))
    return parts


def _teeth(y: float, many: int, x0: float, x1: float, long: float) -> list[Part]:
    wide = (x1 - x0) / many
    return [poly([(x0 + i * wide, y), (x0 + (i + 1) * wide, y), (x0 + (i + 0.5) * wide + 0.2, y + long * (1.0 if i % 3 else 0.7))], bevel=0.4, **STEEL) for i in range(many)]  # type: ignore[arg-type]


def _hung(parts: list[Part]) -> list[Part]:
    """The head's shapes, told about the neck's end, as large as they are drawn."""
    return turned(parts, (_X, _Y), 0.06, (_X + 1.0, _Y + 2.0), 0.86)


def _blade() -> list[Part]:
    x, y = _X, _Y
    parts: list[Part] = [
        *_teeth(y + 9.4, 7, x - 8.0, x + 9.8, 3.6),
        mass([(x - 6.6, y - 1.4), (x + 7.8, y - 1.4), (x + 10.0, y + 9.6), (x - 8.2, y + 9.6)], rim=1.6, smooth=False, lean=0.45, material="Stone",
             cracks=[[(x - 6.2, y + 6.0), (x - 3.4, y + 7.8)], [(x + 7.4, y + 1.6), (x + 8.0, y + 5.0)], [(x + 4.8, y + 7.8), (x + 7.2, y + 7.0)]]),
        poly([(x - 8.1, y + 8.3), (x + 9.8, y + 8.3), (x + 10.2, y + 10.4), (x - 8.6, y + 10.4)], bevel=0.6, **STEEL),  # type: ignore[arg-type]
        limb([(x - 5.8, y + 6.9), (x - 2.6, y + 5.9), (x + 0.8, y + 7.0), (x + 4.4, y + 5.9), (x + 7.6, y + 6.9)], [0.4, 0.4, 0.4], material="Spark", seam=False),
    ]
    for turn, long in ((-1.05, 7.6), (-0.62, 8.6), (-0.2, 7.4)):
        feather = poly([(x - 4.9, y - 1.6), (x - 3.6, y - 1.6 - long), (x - 2.3, y - 1.6)], bevel=0.5, **GOLD)  # type: ignore[arg-type]
        parts += turned([feather], (x - 3.6, y - 1.6), turn)
    brow = [(x - 7.8, y + 0.2), (x - 6.6, y - 2.6), (x + 0.6, y - 3.4), (x + 7.4, y - 2.4), (x + 9.4, y + 0.2), (x + 0.8, y - 0.8)]
    return [*parts, mass(brow, rim=1.2, smooth=False, lean=0.4, **GOLD)]  # type: ignore[arg-type]


def _lower() -> list[Part]:
    """Its lower jaw, shut behind the blade, a clod of earth with its grass in it."""
    x, y = _X, _Y
    clod = [(x - 6.0, y + 11.0), (x - 3.0, y + 9.0), (x + 4.0, y + 9.0), (x + 7.6, y + 11.0), (x + 5.6, y + 15.4), (x + 1.0, y + 16.4), (x - 4.6, y + 15.0)]
    parts: list[Part] = [flat([(x - 7.0, y + 3.0), (x + 8.4, y + 3.0), (x + 8.8, y + 9.0), (x - 7.4, y + 9.0)], OUTLINE), mass(clod, rim=1.8, material="Oil", surface="speckle")]
    for turn, at in ((-0.7, -4.4), (-0.2, -1.0), (0.25, 3.0), (0.8, 6.0)):
        parts += leaf(x + at, y + 15.4, math.pi + turn, 3.6, 0.7)
    parts.append(limb([(x - 1.0, y + 15.0), (x - 1.6, y + 18.0), (x - 0.6, y + 19.6)], [0.45, 0.35, 0.3], colour=PALETTE["Bone"][0], seam=False))
    parts += _teeth(y + 9.0, 6, x - 7.0, x + 8.8, -2.6)
    return [*parts, poly([(x - 7.6, y + 8.8), (x + 9.4, y + 8.8), (x + 8.6, y + 11.6), (x - 6.8, y + 11.6)], bevel=0.8, material="Stone")]


def _tails() -> list[Part]:
    """The loose ends of the cloth round its grip."""
    tail = poly([(12.6, 20.6), (11.2, 26.6), (13.0, 25.4), (14.2, 27.0), (14.6, 20.8)], bevel=0.5, material="Fire")
    return [*turned([tail], (13.4, 20.6), 0.35), *turned([tail], (13.4, 20.6), 0.77, (14.6, 21.0))]


PARTS = {
    "tails": LoosePart(_tails(), (13.5, 20.5)),
    "shaft": LoosePart(shaft(9.0, 8, (15.2, 21.4), "Fire"), (16.0, 26.0)),
    "neck": LoosePart(_neck(_LOW, [2.6, 2.4, 2.3]), (16.0, 10.0), room=_TALL),
    "throat": LoosePart(_neck(_HIGH, [2.3, 2.1, 2.0, 2.2]), (8.5, -3.0), under="neck", room=_TALL),
    "jaw": LoosePart(_hung(_lower()), _JAW, under="throat", room=_TALL),
    "blade": LoosePart(_hung(_blade()), (24.0, -9.5), under="throat", room=_TALL),
    "collar": LoosePart(collar(7.6, 11.4), (16.0, 9.5)),
}
