# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Candelabra: a brass candlestick with two arms like antlers, a fat candle dripping on each and one on its crown,
its face in the brass knob they grow from. Its three flames are parts of their own: they are what it throws."""

from boss_designs.shapes import curve, relit
from castle_shapes import BRASS, ROOM, at, bent, blob, cut, far, half, shaft, slab
from sprite_rules import Part, poly

from . import LoosePart

_REACH = 50.0
_DISH, _CROWN = 72.0, 72.0


def _candle(x: float, foot: float, tall: float, wide: float = 18.0) -> list[Part]:
    """A candle standing at `foot`, its wax run down over the edge of its dish."""
    parts = [relit(slab(x, foot - tall / 2.0, wide, tall + 2.0, 0.8, material="Wax"), 0.2, 0.8)]
    for off, long in ((-6.5, 15.0), (1.0, 5.0), (7.0, 20.0)):
        parts.append(bent([(x + off, foot - 8.0), (x + off, foot + long)], [3.8, 3.0], material="Wax"))
    parts.append(bent([(x, foot - tall), (x, foot - tall - 5.0)], [1.4, 1.2], material="Oil", seam=False))
    return parts


def _arm(side: float, tall: float) -> list[Part]:
    """An arm, up out of the knob, with its dish and its candle."""
    x = 100.0 + side * _REACH
    return [
        bent([(100.0 + side * 12.0, 108.0), (100.0 + side * 34.0, 110.0), (x - side * 2.0, 96.0), (x, _DISH + 6.0)], [6.5, 6.0, 5.4, 5.0], **BRASS),
        blob(100.0 + side * 35.0, 109.0, 5.0, 5.0, **BRASS),
        cut([(x - 19.0, _DISH - 3.0), (x + 19.0, _DISH - 3.0), (x + 11.0, _DISH + 9.0), (x - 11.0, _DISH + 9.0)], bevel=0.9, **BRASS),
        *_candle(x, _DISH, tall),
    ]


def _flame(wick: tuple[float, float]) -> list[Part]:
    """One flame, standing on its wick."""
    x, y = wick
    k = far(1.0)
    outer = [(-8.0, -2.0), (-9.5, -13.0), (-5.0, -24.0), (0.5, -40.0), (5.0, -25.0), (9.5, -13.0), (8.0, -2.0), (0.0, 2.0)]
    inner = [(-4.2, -2.5), (-4.8, -11.0), (0.2, -25.0), (5.0, -11.0), (4.2, -2.5), (0.0, 0.5)]
    return [
        poly(curve([(x + a * k, y + b * k) for a, b in outer], True), material="Fire", bevel=1.0),
        poly(curve([(x + a * k, y + b * k) for a, b in inner], True), material="Spark", bevel=0.8, seam=False),
    ]


_TALL, _ARM_TALL = 24.0, 30.0
_WICK = half(at(100.0, _CROWN - _TALL - 2.0))
_WICK_LEFT, _WICK_RIGHT = (half(at(100.0 + side * _REACH, _DISH - _ARM_TALL - 2.0)) for side in (-1.0, 1.0))

PARTS = {
    "shaft": LoosePart(shaft(112.0, 7.5, (146.0,), **BRASS), half(at(100.0, 200.0)), room=ROOM),
    "arm_left": LoosePart(_arm(-1.0, _ARM_TALL), half(at(90.0, 108.0)), room=ROOM),
    "arm_right": LoosePart(_arm(1.0, _ARM_TALL), half(at(110.0, 108.0)), room=ROOM),
    "knob": LoosePart(
        [
            *_candle(100.0, _CROWN + 6.0, _TALL + 6.0, 20.0),
            blob(100.0, 130.0, 12.0, 12.0, **BRASS),
            relit(blob(100.0, 102.0, 26.0, 26.0, 0.7, **BRASS), 0.18, 0.86),
            cut([(82.0, 80.0), (118.0, 80.0), (112.0, 88.0), (88.0, 88.0)], bevel=0.8, **BRASS),
        ],
        half(at(100.0, 128.0)),
        room=ROOM,
    ),
    "flame": LoosePart(_flame(_WICK), _WICK, under="knob", room=ROOM),
    "flame_left": LoosePart(_flame(_WICK_LEFT), _WICK_LEFT, under="arm_left", room=ROOM),
    "flame_right": LoosePart(_flame(_WICK_RIGHT), _WICK_RIGHT, under="arm_right", room=ROOM),
}
