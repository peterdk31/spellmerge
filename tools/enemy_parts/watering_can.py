# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Watering Can: enamel and gold on the wizard's own shaft. A round window in its belly shows the water in it, which
stays level however it tips, its eyes behind the glass; its spout is a swan's neck with a crown for a rose, and ivy and
daisies grow over its handles. A little rainbow stands over what it waters."""

from __future__ import annotations

import math

from boss_designs.shapes import clip, curve, limb, mass, turned
from garden_shapes import GOLD, bar, collar, daisy, dot, leaf, shaft, star
from sprite_rules import PALETTE, Part, Point, ball, poly, ring

from . import LoosePart

_TALL = 24
_ROOM = 24
_ENAMEL = dict(material="Water")
# The middle of its belly and of its window, how wide that is, and how large the whole of it is drawn about its collar.
_X, _Y = 16.0, -1.0
_WINDOW: Point = (_X, _Y + 0.9)
_WIDE = 6.9
_SIZE = 0.9
_NECK: Point = (16.0, 8.0)


def _sized(parts: list[Part]) -> list[Part]:
    return turned(parts, _NECK, 0.0, _NECK, _SIZE)


def _handles() -> list[Part]:
    x, y = _X, _Y
    parts: list[Part] = [
        limb([(x - 9.0, y + 5.0), (x - 14.6, y + 3.4), (x - 15.0, y - 5.0), (x - 9.4, y - 7.4)], [1.3, 1.4, 1.4, 1.2], **GOLD),  # type: ignore[arg-type]
        limb([(x - 6.4, y - 8.0), (x - 5.4, y - 15.2), (x + 3.4, y - 16.0), (x + 6.4, y - 8.0)], [1.3, 1.4, 1.4, 1.3], **GOLD),  # type: ignore[arg-type]
    ]
    for dx, dy, turn in ((-6.6, -11.0, -1.1), (-5.0, -15.0, -0.7), (-1.0, -17.0, 0.1), (3.6, -16.0, 0.7), (6.4, -12.0, 1.2)):
        parts += leaf(x + dx, y + dy + 0.8, turn, 3.4, 1.4)
    return [*parts, *daisy(x - 3.2, y - 16.4), *daisy(x + 4.6, y - 14.6)]


def _spout() -> list[Part]:
    x, y = _X, _Y
    line = [(x + 8.4, y + 6.0), (x + 12.4, y + 4.4), (x + 12.4, y - 3.0), (x + 15.4, y - 7.6)]
    parts: list[Part] = [limb(line, [2.7, 2.1, 1.6, 1.6], **_ENAMEL)]  # type: ignore[arg-type]
    way = curve(line)
    parts += [ball(way[i], 2.3 - 0.05 * i, 0.9, **GOLD) for i in (5, 10, 15)]  # type: ignore[arg-type]
    rx, ry = x + 16.2, y - 8.8
    points = [(-3.4, 1.8), (3.4, 1.8), (5.8, -6.6), (3.0, -3.4), (2.2, -8.0), (0.0, -3.8), (-2.2, -8.0), (-3.0, -3.4), (-5.8, -6.6)]
    crown: list[Part] = [poly([(rx + px, ry + py) for px, py in points], bevel=0.7, **GOLD)]  # type: ignore[arg-type]
    crown += [ball((rx + px, ry + py), 1.15, 1.15, material="Ice", glint=True) for px, py in ((-5.8, -7.0), (-2.2, -8.4), (2.2, -8.4), (5.8, -7.0))]
    crown += [limb([(rx - 3.8, ry + 1.0), (rx, ry + 2.2), (rx + 3.8, ry + 1.0)], [1.2, 1.3, 1.2], **GOLD), ball((rx, ry - 0.8), 1.3, 1.3, material="Fire", glint=True)]  # type: ignore[arg-type]
    return [*parts, *turned(crown, (rx, ry + 1.8), 0.62)]


def _belly() -> list[Part]:
    x, y = _X, _Y
    parts: list[Part] = [mass([(x - 9.8, y - 7.0), (x + 9.8, y - 7.0), (x + 12.0, y + 1.0), (x + 9.6, y + 8.6), (x, y + 10.6), (x - 9.6, y + 8.6), (x - 12.0, y + 1.0)], rim=3.6, lean=0.75, **_ENAMEL)]  # type: ignore[arg-type]
    parts += [star((x + side * 9.6, y + 1.0), 1.5) for side in (-1.0, 1.0)]
    parts += [bar(x - 10.4, y - 8.6, x + 10.4, y - 6.0, 1.0), limb([(x - 9.0, y + 7.6), (x, y + 9.8), (x + 9.0, y + 7.6)], [1.0, 1.1, 1.0], **GOLD)]  # type: ignore[arg-type]
    return [*parts, ball(_WINDOW, _WIDE, _WIDE, colour=PALETTE["Water"][0], seam=False)]


def _water() -> list[Part]:
    """What is in it, seen through its window: the lower part of a round of the window's own size, so turned about its
    middle it never leaves it."""
    cx, cy = _WINDOW

    def filled(colour: str, under: float) -> Part:
        whole = ball(_WINDOW, _WIDE - 0.2, _WIDE - 0.2, colour=colour, seam=False)
        return clip(whole, lambda x, y: y > cy - 1.4 + math.sin((x - cx) * 0.8) * 0.5 + under)

    bright, mid, deep = PALETTE["Ice"][2], PALETTE["Ice"][1], PALETTE["Ice"][0]
    return [filled(bright, 0.0), filled(mid, 1.1), filled(deep, 6.0), *(dot(cx + dx, cy + dy, r, bright) for dx, dy, r in ((-4.2, 3.0, 0.7), (4.4, 1.6, 0.55), (3.6, 4.2, 0.8), (-3.2, 4.8, 0.5)))]


def _glass() -> list[Part]:
    """The window's gold ring with its studs, and the light on the glass."""
    cx, cy = _WINDOW
    studs = [dot(cx + math.sin(i * math.tau / 8 + 0.39) * (_WIDE + 0.75), cy - math.cos(i * math.tau / 8 + 0.39) * (_WIDE + 0.75), 0.45, PALETTE["Spark"][0]) for i in range(8)]
    return [ring(_WINDOW, _WIDE + 1.5, _WIDE - 0.1, **GOLD), *studs, limb([(cx - 5.2, cy - 2.5), (cx - 3.8, cy - 4.9), (cx - 1.6, cy - 5.9)], [0.45, 0.6, 0.4], colour=PALETTE["Bone"][2], seam=False)]  # type: ignore[arg-type]


def _rainbow() -> list[Part]:
    """Half a ring in six colours."""
    colours = (PALETTE["Fire"][1], PALETTE["Fire"][2], PALETTE["Spark"][2], PALETTE["Leaf"][2], PALETTE["Ice"][1], PALETTE["Void"][1])
    at = (40.0, 10.0)
    return [clip(ring(at, 14.0 - i * 1.1, 12.9 - i * 1.1, colour=colour, seam=False), lambda x, y: y < at[1]) for i, colour in enumerate(colours)]


def _placed(point: Point) -> Point:
    """`point` of the belly as it is drawn, on a whole art pixel."""
    return tuple(round((n + (p - n) * _SIZE) * 2.0) / 2.0 for p, n in zip(point, _NECK))  # type: ignore[return-value]


_VINE = [limb([(14.2, 25.4), (18.2, 23.8), (17.8, 22.0)], [0.6, 0.6, 0.5], material="Leaf"), *leaf(18.0, 23.4, 1.0, 3.0, 1.2), *leaf(14.2, 25.0, -1.0, 2.6, 1.1)]

PARTS = {
    "rainbow": LoosePart(_rainbow(), (40.0, 10.0), room=_ROOM + 8, outlined=False),
    "shaft": LoosePart([*shaft(9.0, 3, (15.6, 20.8), "Bone", False), *_VINE], (16.0, 26.0)),
    "belly": LoosePart(_sized([*_handles(), *_spout(), *_belly()]), _NECK, room=_TALL),
    "water": LoosePart(_sized(_water()), _placed(_WINDOW), under="belly", room=_TALL, outlined=False),
    "glass": LoosePart(_sized(_glass()), _placed(_WINDOW), under="belly", room=_TALL, outlined=False),
    "collar": LoosePart(collar(8.2, 11.6), (16.0, 10.0)),
}
