# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Flat planes and placed marks for a mini boss's loose parts (tools/enemy_parts/): each function says
which of its material's three shades a place takes (0 shadow, 1 base, 2 light), and never changes what a part covers.

finish.py marks a surface that is given its shades once a whole pose stands; a loose part stands as it is drawn, so
here each place takes its shade at once, and every mark is put by hand. Stone never shows its shadow (sprite_rules.draw): there 0 comes out as 1."""

from __future__ import annotations

import math
import sys
from collections.abc import Callable
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shapes import _FACING  # noqa: E402  First: it sets the path to sprite_rules.

import sprite_rules as sr  # noqa: E402
from sprite_rules import Hit, Part, Point  # noqa: E402

Shade = Callable[[float, float, Hit], int]


def shaded(part: Part, shade: Shade) -> Part:
    """`part` in the shades `shade` gives for a place and what the part says of it, and nothing else on it."""
    inner = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        return None if hit is None else Hit(_FACING[max(0, min(2, shade(x, y, hit)))], hit.u, hit.v)

    return replace(part, test=test, surface="", cracks=[])


def plain(part: Part, shade: int = 1) -> Part:
    """`part` in one shade."""
    return shaded(part, lambda _x, _y, _hit: shade)


def flat(part: Part, dark: float = 0.3, light: float = 0.84) -> Part:
    """`part` in three flat planes by its light, with hard edges between them."""

    def shade(_x: float, _y: float, hit: Hit) -> int:
        level = sr.lit(hit.normal)
        return 0 if level < dark else 2 if level > light else 1

    return shaded(part, shade)


def timber(part: Part, grain: list[tuple[float, float, float]]) -> Part:
    """`part` as worn wood: a plane of light, its base and a plane of shadow, and the long lines of `grain`, each so far
    across it (-1 to 1), from where to where along it."""

    def shade(_x: float, _y: float, hit: Hit) -> int:
        level = sr.lit(hit.normal)
        out = 0 if level < 0.12 else 2 if level > 0.76 else 1
        return max(0, out - 1) if any(abs(hit.v - v) < 0.1 and a < hit.u < b for v, a, b in grain) else out

    return shaded(part, shade)


def undercut(part: Part, dx: float, dy: float) -> Part:
    """`part` in its base, its far side a shade down: all that is nearer its edge than (`dx`, `dy`) reaches."""
    held = part.test
    return shaded(part, lambda x, y, _hit: 1 if held(x + dx, y + dy) is not None else 0)


def bound(part: Part, wide: float, slope: float, right: float) -> Part:
    """`part`, standing, as a strip of cloth wound round it: a fold every `wide`, all falling the one way, dark right of `right`."""
    return shaded(part, lambda x, y, _hit: 0 if (y - x * slope) % wide < 0.6 or x > right else 1)


def ferrule(part: Part, long: float, way: Point) -> Part:
    """`part`, a band `long` units across a shaft and running along `way`, as a turned ring: a plane of light at the end
    that is nearer the light, a plane of shadow at the other."""
    flip = way[0] * sr.LIGHT[0] + way[1] * sr.LIGHT[1] < 0.0

    def shade(_x: float, _y: float, hit: Hit) -> int:
        share = hit.u / long
        share = share if flip else 1.0 - share
        return 0 if share > 0.74 else 2 if 0.08 < share < 0.3 else 1

    return shaded(part, shade)


def rim(part: Part, c: Point, r: float, wide: float) -> Part:
    """`part`, a round plate about `c`, as a turned rim `r` in radius and `wide` across: a bevel outside that turns from
    light to shadow in hard steps, and inside of that its base, with an arc of shadow at the lit end and one across from it."""

    def shade(x: float, y: float, _hit: Hit) -> int:
        dx, dy = x - c[0], y - c[1]
        away = math.hypot(dx, dy)
        facing = (dx * sr.LIGHT[0] + dy * sr.LIGHT[1]) / ((away or 1.0) * math.hypot(sr.LIGHT[0], sr.LIGHT[1]))
        if away > r - wide * 0.55:
            return 2 if facing > 0.62 else 0 if facing < -0.35 else 1
        return 0 if facing > 0.72 or facing < -0.85 else 1

    return shaded(part, shade)
