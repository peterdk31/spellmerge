# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The finish of a boss's surfaces: what makes wood look like wood and steel like steel, every mark on purpose.

A design marks a part with one of the surfaces below while it draws it, about its own middle. Once the whole pose
stands as it should, `dressed` gives each its shades in the picture's own light (sprite_rules' three shades a material,
light from the top-left). It never changes what a part covers.

- **`wood`:** big calm planes of light, and a few long lines of grain. `knot` first lays the grain in rings round an eye.
- **`sawn`:** pale and flat, with the saw's marks straight across.
- **`calm`:** one flat shade and its shadow, for what must not be looked at first.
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


def steel(part: Part, back: list[Point], side: int) -> Part:
    """`part`, a blade along +x with its ground edge at y 0, in flat planes: its back (the line `back`, from the root to
    the tip), its middle and the hollow before the edge. `side`: 1, its back is up and in the light; -1, down."""
    inner = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        if hit is None:
            return None
        a, b = next((pair for pair in pairwise(back) if x <= pair[1][0]), (back[-2], back[-1]))
        high = abs(a[1] + (b[1] - a[1]) * (max(x, a[0]) - a[0]) / (b[0] - a[0]))
        share = -y * side / max(1.0, high)
        plane = (0 if share > 0.5 else 1) if side < 0 else 2 if share > 0.72 else 1 if share > 0.3 else 0
        return Hit(hit.normal, plane, 0.0)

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
    return lambda hit: int(hit.u)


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
