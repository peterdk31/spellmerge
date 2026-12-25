# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rake, the castle gardens' first mini boss (docs/BOSS-DESIGN.md, "the Crown", which the owner picked): a long
springy ash staff with a wooden block for a face and a crown of iron tines over it.

The shaft is cut into three lengths, each hung from the one below, with a brass band over each joint, so it bends as one
(`BodyPart.bend_share`); its head hangs from the last, and its tines from the head in three fans that ring by themselves.
With half its health gone it wears the `torn` ones: bent, broken, and its gold bar snapped."""

from __future__ import annotations

import math

from boss_designs.shapes import along, band, clip, curve, eye, lidded, limb, mass, relit, stretch, tuft, turned
from sprite_rules import Part, Point, ball, poly, ring, rod
import sprite_rules as sr

from . import LoosePart

_WOOD = dict(material="Wood", surface="grain")
_GOLD = dict(material="Spark")
_TALL = 150
_SIZE = 0.82
_FOOT = (16.0, 28.0)
_LINE = [(_FOOT[0] + x * _SIZE, _FOOT[1] + y * _SIZE) for x, y in ((0, 0), (-6, -30), (-6, -62), (0, -92))]
_THICK = [6.0, 5.6, 5.2, 5.0]
_JOINTS = [0.0, 0.36, 0.68, 1.0]


def _half(p: Point) -> Point:
    """The nearest whole art pixel: what a part turns about."""
    return round(p[0] * 2) / 2, round(p[1] * 2) / 2


_AT = [_half(along(_LINE, t)[0]) for t in _JOINTS]
_NECK = _AT[3]


def _length(n: int) -> list[Part]:
    """Length `n` of the shaft, cut under the band at its lower end; its upper end is round, under the next one's."""
    a, b = _JOINTS[n], _JOINTS[n + 1]
    line = curve(_LINE)
    last = len(line) - 1
    points = line[int(a * last) : int(b * last) + 1]
    thick = [(_THICK[0] + (_THICK[3] - _THICK[0]) * (a + (b - a) * k / 3)) * _SIZE for k in range(4)]
    wood = limb(points, thick, smooth=False, seed=9 + n, **_WOOD)
    if n == 1:
        # Little of it shows past the tape: less of that in the light.
        wood = relit(wood, 0.32, 0.9)
    if n == 0:
        return [wood]
    (x, y), (dx, dy) = along(_LINE, a)
    return [clip(wood, lambda px, py: (px - x) * dx + (py - y) * dy > -0.8), _band(a)]


def _band(t: float) -> Part:
    return relit(band(_LINE, t, 7.0 * _SIZE, 1.9 * _SIZE, **_GOLD), 0.32, 0.95)


def _butt() -> list[Part]:
    x, y = _FOOT
    return [
        relit(ball((x, y - 3 * _SIZE), 8.6 * _SIZE, 7.4 * _SIZE, seed=2, **_WOOD), 0.25, 0.72),
        ring((x, y - 3 * _SIZE), 3.0 * _SIZE, 1.6 * _SIZE, **_GOLD),
    ]


def _wrap() -> list[Part]:
    """Red tape where a hand goes, just over the second joint."""
    return [stretch(_LINE, 0.45, 0.62, 6.8 * _SIZE, material="Fire", surface="wrap"), _band(0.44), _band(0.63)]


def _on_head(parts: list[Part]) -> list[Part]:
    """`parts` drawn about (0, 0), where the shaft goes in, put on the head."""
    return turned(parts, (0, 0), 0.0, _NECK, _SIZE)


def _tine(k: int, long: float = 1.0, bent: float = 0.0) -> Part:
    """Tine `k` of the crown (-4 to 4), `long` times as long, its upper half turned `bent` (radians)."""
    a = k * 0.2
    whole = (54 - abs(k) * 3.0) * long
    root = (k * 5.4, -36 + abs(k) * 1.2)
    half = (root[0] + math.sin(a) * whole * 0.5, root[1] - math.cos(a) * whole * 0.5)
    tip = (half[0] + math.sin(a + bent) * whole * 0.5, half[1] - math.cos(a + bent) * whole * 0.5)
    if long < 0.6:
        return limb([root, half, tip], [2.5, 2.4, 2.0], material="Stone")
    side = 1 if k >= 0 else -1
    return relit(limb([root, half, tip, (tip[0] + side * 6, tip[1] + 6)], [2.7, 2.7, 2.5, 1.1], material="Bone"), 0.33, 0.9)


def _fan(*tines: Part) -> list[Part]:
    return _on_head(list(tines))


def _leaf(at: Point, turn: float, size: float, material: str) -> list[Part]:
    leaf = [mass([(0, 0), (4, -4), (10, -3.4), (15, 0), (10, 3.4), (4, 4)], rim=2, lean=0.6, material=material), rod((0, 0), (12, 0), 0.5, colour=sr.PALETTE[material][0], seam=False)]
    return turned(leaf, (0, 0), turn, at, size)


def _bar(points: list[Point]) -> list[Part]:
    return _on_head([limb(points, [2.7] * len(points), **_GOLD)])


_EYES = [((side * 10.8, -18.0), 9.0, 8.4) for side in (-1, 1)]
_BLOCK = [(-28, -31), (-14, -38), (14, -38), (28, -31), (27, -15), (16, -5), (8, 5), (-8, 5), (-16, -5), (-27, -15)]


def _block() -> list[Part]:
    return _on_head(
        [
            relit(mass(_BLOCK, rim=5, lean=0.8, seed=4, cracks=[[(17, -32), (14, -26), (18, -21)]], **_WOOD), 0.2, 0.74),
            limb([(-9, 4), (0, 3), (9, 4)], [3.4, 3.6, 3.4], material="Stone"),
            *[p for c, rx, ry in _EYES for p in eye(c, rx, ry)[:3]],
        ]
    )


def _brows() -> list[Part]:
    parts: list[Part] = []
    for side, (c, rx, ry) in zip((-1, 1), _EYES):
        parts += lidded(c, rx, ry, (0.06, 0.44) if side < 0 else (0.44, 0.06), "Wood")
        parts.append(limb([(side * 2.5, -23), (side * 12.75, -29.5), (side * 23, -33)], [3.4, 3.8, 2.2], material="Oil"))
    return _on_head(parts)


def _lid(n: int) -> LoosePart:
    """Its eye `n` shut, with its lashes of straw: a lid for each, so that one can open alone."""
    c, rx, ry = _EYES[n]
    lash = rod((c[0] - rx, c[1] + ry * 0.6), (c[0] + rx, c[1] + ry * 0.6), 1.0, material="Oil")
    at = _half((_NECK[0] + c[0] * _SIZE, _NECK[1] - 27 * _SIZE))
    return LoosePart(_on_head([*lidded(c, rx, ry, (0.8, 0.8), "Wood"), lash]), at, "head", room=_TALL)


# Where the tines sink into the turf (about the head), and how big the tuft over each is.
_SUNK = [((-46, -62), 13.0), ((-17, -80), 11.0), ((16, -82), 12.0), ((47, -60), 13.0)]


def _turf(n: int) -> LoosePart:
    (x, y), size = _SUNK[n]
    at = _half((_NECK[0] + x * _SIZE, _NECK[1] + y * _SIZE))
    clods = [ball((at[0] + dx * size, at[1] + dy), size * wide, 2.6, material="Oil", surface="pores", seed=20 + n) for dx, dy, wide in ((-0.45, 0.8, 0.4), (0.4, 1.2, 0.45), (0.0, 1.8, 0.4))]
    return LoosePart([*clods, *tuft((at[0], at[1] + 2), size, 0.12 * (n - 1.5), 5)], at, "head", room=_TALL)


# The grass that stands over it as it lies: where on it, how tall, and which part it hangs from.
_OVER = [(0.13, 17.0, "shaft_1"), (0.3, 20.0, "shaft_1"), (0.47, 17.0, "shaft_2"), (0.63, 20.0, "shaft_2"), (0.86, 18.0, "shaft_3")]


def _grass(at: Point, size: float, under: str, n: int) -> LoosePart:
    """Long grass in front of it, in the lawn's own greens: the blades behind darker, those in front lit."""
    at = _half(at)
    blades = []
    for row, (count, long, dark, light) in enumerate(((9, 1.0, 0.45, 2.0), (10, 0.74, 0.0, 0.7), (9, 0.5, 0.0, 0.5))):
        for i in range(count):
            share = (i - (count - 1) / 2) / count
            lean = share * 1.3 + 0.1 * math.sin(2.1 * i + n)
            tall = size * long * (1.0 - 0.5 * abs(share)) * (0.85 + 0.15 * math.sin(1.7 * i + 2 * n))
            x, y = at[0] + share * size * 1.9, at[1] + 4 + 2 * row
            tip = (x + math.sin(lean) * tall, y - math.cos(lean) * tall)
            blades.append(relit(poly([(x - 1.7, y), tip, (x + 1.7, y)], material="Leaf", bevel=0.3), dark, light))
    return LoosePart(blades, at, under, room=_TALL, outlined=False)


def _root(k: int) -> Point:
    """Where the fan about tine `k` springs from the block."""
    return _half((_NECK[0] + k * 5.4 * _SIZE, _NECK[1] - 34 * _SIZE))


_MIDDLE = _half((_NECK[0], _NECK[1] - 18 * _SIZE))

PARTS = {
    "shaft_1": LoosePart([*_length(0), *_butt()], _FOOT, room=_TALL),
    "shaft_2": LoosePart([*_length(1), *_wrap()], _AT[1], "shaft_1", room=_TALL),
    "shaft_3": LoosePart(_length(2), _AT[2], "shaft_2", room=_TALL),
    "head": LoosePart(_block(), _NECK, "shaft_3", room=_TALL),
    "tines_left": LoosePart(_fan(_tine(-4), _tine(-3), _tine(-2)), _root(-3), "head", room=_TALL),
    # (The third to the right broke on the day it was thrown out.)
    "tines_right": LoosePart(_fan(_tine(4), _tine(3, 0.28), _tine(2)), _root(3), "head", room=_TALL),
    "tines_middle": LoosePart(_fan(_tine(-1), _tine(1), _tine(0)), _root(0), "head", room=_TALL),
    "bar": LoosePart(_bar([(-33, -52), (-16, -58), (0, -60), (16, -58), (33, -52)]), _root(0), "head", room=_TALL),
    "leaves": LoosePart(_on_head([*_leaf((-18, -70), -2.2, 1.1, "Leaf"), *_leaf((15, -76), -0.7, 1.0, "Fire")]), _root(0), "head", room=_TALL),
    "pupils": LoosePart(_on_head([p for c, rx, ry in _EYES for p in eye(c, rx, ry)[3:]]), _MIDDLE, "head", room=_TALL),
    "dazed": LoosePart(_on_head([p for c, rx, ry in _EYES for p in eye(c, rx, ry, dazed=True)[3:]]), _MIDDLE, "head", room=_TALL),
    "brows": LoosePart(_brows(), _MIDDLE, "head", room=_TALL),
    "lid_left": _lid(0),
    "lid_right": _lid(1),
    **{f"turf_{n + 1}": _turf(n) for n in range(4)},
    **{f"grass_{n + 1}": _grass(along(_LINE, t)[0], size, under, n) for n, (t, size, under) in enumerate(_OVER)},
    **{f"grass_{n + 6}": _grass((_NECK[0] + x * _SIZE, _NECK[1] + y * _SIZE), 20.0, "head", n) for n, (x, y) in enumerate(((-24, -14), (22, -12)))},
    "torn_left": LoosePart(_fan(_tine(-4, 0.4), _tine(-3), _tine(-2, 1.0, -0.6)), _root(-3), "head", room=_TALL, like="tines_left"),
    "torn_right": LoosePart(_fan(_tine(4), _tine(3, 0.28), _tine(2, 0.35)), _root(3), "head", room=_TALL, like="tines_right"),
    "torn_middle": LoosePart(_fan(_tine(-1), _tine(1, 0.45), _tine(0, 1.0, 0.35)), _root(0), "head", room=_TALL, like="tines_middle"),
    "torn_bar": LoosePart(_bar([(-33, -52), (-20, -57), (-11, -53)]), _root(0), "head", room=_TALL, like="bar"),
}
