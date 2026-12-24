# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The shapes the props share beyond tools/sprite_rules.py's own (a barrel's body, a column, a bent
staff, a knocked-off block of stone, a thin line) and how a look is drawn to a picture or a strip.
tools/prop_art.py and tools/hub_art.py draw with them.

Standard library only (tools/README.md).
"""

from __future__ import annotations

import math
from typing import Callable

import sprite_rules as sr
from sprite_rules import Hit, Part, _seg, poly, rod, unit
from staff_art import Canvas

Point = tuple[float, float]
STONE = dict(material="Stone", raised=True)


def drum(cx: float, y0: float, y1: float, r_end: float, r_mid: float, **kw: object) -> Part:
    """A barrel's body: round across, bulging to `r_mid` at its middle from `r_end` at its ends;
    u down it, v across it (-1 to 1), so boards run down it."""
    mid, half = (y0 + y1) / 2.0, (y1 - y0) / 2.0

    def test(x: float, y: float) -> Hit | None:
        if not (y0 <= y <= y1):
            return None
        t = (y - mid) / half
        r = r_end + (r_mid - r_end) * (1.0 - t * t)
        s = (x - cx) / r
        if abs(s) > 1.0:
            return None
        return Hit(unit(s * 1.1, t * 0.35, math.sqrt(max(0.0, 1.0 - s * s)) + 0.25), y - y0, s)

    return Part(test, **kw)  # type: ignore[arg-type]


def column(x0: float, x1: float, y0: float, y1: float, **kw: object) -> Part:
    """A round column seen from the front: lit down its left, shaded down its right."""
    cx, r = (x0 + x1) / 2.0, (x1 - x0) / 2.0

    def test(x: float, y: float) -> Hit | None:
        if not (x0 <= x <= x1 and y0 <= y <= y1):
            return None
        s = (x - cx) / r
        return Hit(unit(s * 1.15, 0.0, math.sqrt(max(0.0, 1.0 - s * s)) + 0.15), y - y0, s)

    return Part(test, **kw)  # type: ignore[arg-type]


def tilted(part: Part, dx: float, dy: float) -> Part:
    """`part` with its facing leant by (dx, dy): a top face turned to the light (dy below 0)."""

    def test(x: float, y: float) -> Hit | None:
        hit = part.test(x, y)
        if hit is None:
            return None
        n = hit.normal
        return Hit(unit(n[0] + dx, n[1] + dy, n[2]), hit.u, hit.v)

    return Part(test, part.material, part.surface, part.colour, part.seam, part.glint, part.cracks, part.seed, part.raised, part.box)


def shifted(part: Part, ox: float, oy: float, turn: float = 0.0) -> Part:
    """`part` moved by (ox, oy) and turned by `turn` radians about its moved place's origin."""
    return sr.moved(part, ox, oy, 1.0, turn)


def line(points: list[Point], colour: str, r: float = 0.32) -> list[Part]:
    """A thin line of one colour along `points` (a vein, a crack drawn over a part), no seam."""
    return [rod(a, b, r, colour=colour, seam=False) for a, b in zip(points, points[1:])]


def chunk(cx: float, cy: float, w: float, h: float, turn: float = 0.0, seed: int = 0) -> Part:
    """A broken block of stone, its corners knocked off, turned by `turn` radians."""
    hw, hh = w / 2.0, h / 2.0
    k = min(hw, hh) * 0.45
    pts = [(-hw + k, -hh), (hw - k * 0.6, -hh), (hw, -hh + k), (hw, hh - k * 0.7), (hw - k, hh), (-hw + k * 0.5, hh), (-hw, hh - k), (-hw, -hh + k * 0.8)]
    return shifted(poly(pts, bevel=0.6, surface="pores", seed=seed, **STONE), cx, cy, turn)  # type: ignore[arg-type]


def spine(points: list[Point], r0: float, r1: float, **kw: object) -> Part:
    """One smooth rod along the line `points` (a bent staff), `r0` thick at the first point and
    `r1` at the last, round across all its length and round at its ends: no joints to show."""
    lengths = [math.dist(a, b) for a, b in zip(points, points[1:])]
    total = sum(lengths) or 1.0

    def test(x: float, y: float) -> Hit | None:
        best: tuple[float, float, float, float, float] | None = None
        done = 0.0
        for (a, b), step in zip(zip(points, points[1:]), lengths):
            t, across, _ = _seg(x, y, a, b)
            tc = min(1.0, max(0.0, t))
            d = math.hypot(x - (a[0] + (b[0] - a[0]) * tc), y - (a[1] + (b[1] - a[1]) * tc))
            if best is None or d < best[0]:
                # The signed distance across (the nearer side's sign at a joint or an end).
                best = (d, done + step * tc, math.copysign(d, across), (b[0] - a[0]) / (step or 1.0), (b[1] - a[1]) / (step or 1.0))
            done += step
        assert best is not None
        d, along, across, dx, dy = best
        radius = r0 + (r1 - r0) * along / total
        if d > radius:
            return None
        sv = across / radius
        if along <= 1e-6 or along >= total - 1e-6:
            # A round end, shaded as a ball's.
            return Hit(unit(-dy * sv * 1.2, dx * sv * 1.2, 0.6), along, sv)
        return Hit(unit(-dy * sv, dx * sv, 0.75), along, sv)

    return Part(test, box=sr.box_round(points, max(r0, r1)), **kw)  # type: ignore[arg-type]


def one(parts: Callable[[], list[Part]], w: int, h: int) -> Callable[[], Canvas]:
    return lambda: sr.draw(parts(), w, h)


def strip(frame: Callable[[int], list[Part]], count: int, w: int, h: int) -> Callable[[], Canvas]:
    return lambda: sr.strip([frame(i) for i in range(count)], w, h)


def light_strip(frame: Callable[[int], list[Part]], count: int, w: int, h: int) -> Callable[[], Canvas]:
    """A strip of light (`LIGHTS`): its frames drawn with no outline of their own."""
    def draw() -> Canvas:
        out = Canvas(w * sr.DETAIL * count, h * sr.DETAIL)
        for i in range(count):
            out.blit(sr.draw(frame(i), w, h, outline=False), i * w * sr.DETAIL, 0)
        return out
    return draw
