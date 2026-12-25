# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The finish of a boss's surfaces: what makes wood look like wood and steel like steel, every mark on purpose.

A design marks a part with one of the surfaces below while it draws it, about its own middle. Once the whole pose
stands as it should, `dressed` gives each its shades in the picture's own light (sprite_rules' three shades a material,
light from the top-left). It never changes what a part covers.

- **`wood`:** big calm planes of light, and a few long lines of grain. On a `limb` the grain runs along it. On any other
  shape say where it runs: `grain` along a line, `knot` in rings round an eye.
- **`sawn`:** pale and flat, with the saw's marks straight across.
- **`calm`:** one flat shade and its shadow, for what must not be looked at first. (sprite_rules still lights the
  outermost pixels at the picture's top-left, as on every part.)
- **`steel`** (a function, as it follows the blade's own line): flat planes along a blade.
"""
from __future__ import annotations

import math
from collections.abc import Callable
from dataclasses import replace
from itertools import pairwise

from shapes import _FACING  # First: it sets the path to sprite_rules.

import sprite_rules as sr
from sprite_rules import Hit, Part, Point

Shade = Callable[[Hit], int]


def knot(part: Part, eye: Point) -> Part:
    """`part` with its grain in rings round `eye`, as round a knot."""
    inner = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        if hit is None:
            return None
        dx, dy = x - eye[0], y - eye[1]
        away = math.hypot(dx, dy)
        return Hit(hit.normal, math.atan2(dy, dx) * away, away / 7.0)

    return replace(part, test=test, surface="wood")


def grain(part: Part, a: Point, b: Point, half: float) -> Part:
    """`part` with its grain along the line from `a` to `b`, spaced for wood that reaches `half` to each side of it."""
    inner = part.test
    long = math.dist(a, b)
    ux, uy = (b[0] - a[0]) / long, (b[1] - a[1]) / long

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        if hit is None:
            return None
        dx, dy = x - a[0], y - a[1]
        return Hit(hit.normal, dx * ux + dy * uy, (dy * ux - dx * uy) / half)

    return replace(part, test=test, surface="wood")


def steel(part: Part, back: list[Point], side: int) -> Part:
    """`part`, a blade along +x with its ground edge at y 0, in flat planes: its back (the line `back`, points in any
    order), its middle and the hollow before the edge. `side`: 1, the back is up (y below 0) as drawn; -1, down. Which
    planes are in the light is worked out from how the blade stands once turned."""
    inner = part.test
    heights: dict[float, float] = {}
    for x, y in back:
        heights[x] = max(heights.get(x, 1.0), -y * side)
    line = sorted(heights.items())
    facing = sr.unit(0.0, -0.6 * side, 0.8)

    def high(x: float) -> float:
        if x <= line[0][0]:
            return line[0][1]
        for (ax, ay), (bx, by) in pairwise(line):
            if x <= bx:
                return ay + (by - ay) * (x - ax) / (bx - ax)
        return line[-1][1]

    def test(x: float, y: float) -> Hit | None:
        return None if inner(x, y) is None else Hit(facing, -y * side / high(x), 0.0)

    return replace(part, test=test, surface="planes")


def _wood(part: Part) -> Shade:
    def shade(hit: Hit) -> int:
        lane = (hit.v + 1.0) * 2.4
        row = math.floor(lane)
        # The edge of the light runs along the grain, a strand further here and there.
        strand = sr._hash(row, int(hit.u / 11.0 + row * 0.37), part.seed) % 3 - 1
        level = sr.lit(hit.normal) + strand * 0.05
        out = 0 if level < 0.2 else (2 if level > 0.83 else 1)
        line = lane - row < 0.2 and sr._hash(row, int(hit.u / 15.0 + row * 0.61), part.seed + 7) % 5 < 3
        return max(0, out - 1) if line else out

    return shade


def _sawn(_part: Part) -> Shade:
    return lambda hit: 0 if hit.u % 7.0 < 0.6 else 1


def _calm(_part: Part) -> Shade:
    return lambda hit: 0 if sr.lit(hit.normal) < 0.5 else 1


def _planes(_part: Part) -> Shade:
    flat = sr.lit((0.0, 0.0, 1.0))

    def shade(hit: Hit) -> int:
        if sr.lit(hit.normal) > flat:  # Its back is in the light, and the hollow before its edge in the shade.
            return 2 if hit.u > 0.72 else (1 if hit.u > 0.3 else 0)
        return 0 if hit.u > 0.5 else 1

    return shade


_SURFACES: dict[str, Callable[[Part], Shade]] = {"wood": _wood, "sawn": _sawn, "planes": _planes, "calm": _calm}


def dressed(part: Part) -> Part:
    """`part` with its surface's shades for good; one with no surface of this page is left as it is."""
    made = _SURFACES.get(part.surface)
    if made is None:
        return part
    inner, shade = part.test, made(part)

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        return None if hit is None else Hit(_FACING[shade(hit)], hit.u, hit.v)

    return replace(part, test=test, surface="")
