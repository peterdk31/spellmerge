#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The props drawn at 2x detail from their own shapes (ART3, part 1: props and breakables; the
owner, 2026-11-26: real new detail, by shape and light rules of each thing, never an upscale).

Each prop's looks are its parts in world units on its 1x art's grid (so it keeps its silhouette, its
size, its frames and where it stands), drawn by tools/sprite_rules.py: lit from the top-left in three
shades a material, with its material's surface (wood grain and boards, bone pores, stone speckle,
water streaks, a flame's core, a glint where it shines), seams between its parts and a one-art-pixel
outline. Stone that stands up from the floor (a pillar, a basin's rim) is `raised`: it takes its
shadow shade on the bottom-right, as the 1x art did.

A prop's mote masks (`<name>_motes.svg`: content/props/README.md) stay at 1x: a mask is never drawn,
only read for where motes stand, one a world pixel, so the motes are as many as before. Each is
written from its prop's own list of glowing points, the parts the 2x drawing lights there.

    tools/prop_art.py           # writes every prop's art
    tools/prop_art.py --check   # fails when a file differs from what the rules draw
    tools/prop_art.py crate     # only these (a prop's folder name)
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Hit, Part, _seg, ball, box, poly, ring, rod, unit  # noqa: E402
from staff_art import Canvas  # noqa: E402
import rune_circle_art as circle  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
Point = tuple[float, float]

STONE = dict(material="Stone", raised=True)
MASK_COLOUR = PALETTE["Bone"][2]


# --- shapes of their own ------------------------------------------------------------------------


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

    return Part(test, part.material, part.surface, part.colour, part.seam, part.glint, part.cracks, part.seed, part.raised)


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


def ease_out(t: float) -> float:
    """0 to 1, fast at first and slowing to rest (a thrown piece landing)."""
    t = min(max(t, 0.0), 1.0)
    return 1.0 - (1.0 - t) ** 3


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_point(a: Point, b: Point, t: float) -> Point:
    return (lerp(a[0], b[0], t), lerp(a[1], b[1], t))


def flying(start: Point, end: Point, t: float, rise: float) -> Point:
    """A piece thrown from `start` to `end`: eased along, arcing `rise` units up on the way."""
    at = lerp_point(start, end, ease_out(t))
    return (at[0], at[1] - rise * math.sin(math.pi * min(max(t, 0.0), 1.0)))


def scaled_about(parts: list[Part], pivot: Point, scale: float) -> list[Part]:
    """`parts` scaled by `scale` about `pivot` (a body swelling from its feet)."""
    return [sr.moved(part, pivot[0] * (1.0 - scale), pivot[1] * (1.0 - scale), scale) for part in parts]


def mask_canvas(width: int, height: int, points: list[tuple[int, int]]) -> Canvas:
    """A 1x mote mask: `points` (whole world pixels) lit, every other clear."""
    canvas = Canvas(width, height)
    for x, y in points:
        canvas.pixels[y][x] = MASK_COLOUR
    return canvas


# --- the exploding barrel -----------------------------------------------------------------------


def _barrel_body() -> list[Part]:
    wood = dict(material="Wood", surface="board")
    return [
        drum(12.0, 10.4, 30.0, 5.6, 7.6, seed=1, **wood),  # type: ignore[arg-type]
        tilted(ball((12.0, 11.0), 4.6, 1.5, lean=0.3, material="Wood", surface="grain", seed=2), 0.0, -0.9),
        drum(12.0, 13.2, 15.0, 6.9, 7.2, surface="rivets", **STONE),  # type: ignore[arg-type]
        drum(12.0, 25.0, 26.8, 6.6, 6.9, surface="rivets", **STONE),  # type: ignore[arg-type]
    ]


def _fuse(spark: bool) -> list[Part]:
    parts = [rod((12.6, 10.4), (13.6, 6.0), 0.55, material="Wood", colour=PALETTE["Wood"][0])]
    if spark:
        parts += [
            ball((13.6, 5.2), 1.0, 1.0, material="Spark", glint=True, seam=False),
            ball((13.6, 4.0), 0.5, 0.7, material="Spark", colour=PALETTE["Spark"][2], seam=False),
        ]
    return parts


def _ember(hot: bool) -> list[Part]:
    """The burning rune on its front: a diamond of fire round a glowing heart."""
    rune = poly([(12.0, 15.6), (14.4, 19.4), (12.0, 22.4), (9.6, 19.4)], bevel=0.5, material="Fire", surface="flame", seam=True)
    heart = ball((12.0, 19.2), 1.1, 1.5, material="Spark" if hot else "Fire", glint=True, seam=False)
    return [rune, heart]


def barrel_idle() -> list[Part]:
    return _barrel_body() + _fuse(False) + _ember(False)


def barrel_fusing() -> list[Part]:
    """Lit: its rune burns hot; the spark on its fuse is a layer of its own (`barrel_spark`)."""
    return _barrel_body() + _fuse(False) + _ember(True)


SPARK_FRAMES = 6


def barrel_spark(frame: int) -> list[Part]:
    """The fuse's spark sputtering, a loop: its heart swells and shrinks, and bits of it fly off and
    die round it, each a little further on every frame."""
    phase = 2.0 * math.pi * frame / SPARK_FRAMES
    size = 1.0 + 0.25 * math.sin(phase)
    parts: list[Part] = [
        ball((13.6, 5.2), size, size, material="Spark", glint=True, seam=False),
        ball((13.6, 4.2 - 0.3 * math.sin(phase + 1.0)), 0.5 * size, 0.7 * size, material="Spark", colour=PALETTE["Spark"][2], seam=False),
    ]
    # Three bits thrown off in turn, each a third of a round behind the last.
    for k, (dx, dy) in enumerate(((-3.2, -2.6), (3.0, -3.4), (0.6, -4.4))):
        t = ((frame / SPARK_FRAMES) + k / 3.0) % 1.0
        x, y = 13.6 + dx * t, 4.6 + dy * t + 2.0 * t * t
        r = 0.55 * (1.0 - t) + 0.25
        parts.append(box(x - r, y - r, x + r, y + r, bevel=0.0, material="Fire", colour=PALETTE["Fire" if t > 0.5 else "Spark"][2], seam=False))
    return parts


# Its staves, where each stands in the barrel and where it lands: [start a, start b, end a, end b,
# radius, seed, how high it is thrown].
BARREL_STAVES: list[tuple[Point, Point, Point, Point, float, int, float]] = [
    ((6.0, 27.0), (5.4, 13.0), (6.0, 27.4), (6.6, 23.0), 1.1, 3, 4.0),
    ((9.0, 28.0), (8.6, 12.0), (8.8, 27.6), (9.6, 24.2), 1.0, 4, 6.0),
    ((13.0, 28.0), (13.4, 11.6), (13.6, 27.4), (13.6, 23.6), 1.0, 5, 7.0),
    ((16.0, 28.0), (16.6, 12.2), (16.6, 27.6), (17.2, 22.6), 1.1, 6, 5.0),
    ((18.4, 27.0), (18.8, 13.6), (18.6, 28.0), (18.4, 24.8), 0.9, 7, 3.0),
]
BURST_FRAMES = 7


def _barrel_rest(t: float) -> list[Part]:
    """Its staves `t` (0 to 1) of the way from standing to where they land, round its bottom; at 1
    the rubble at rest."""
    staves: list[Part] = []
    for (a0, b0, a1, b1, r, seed, rise) in BARREL_STAVES:
        a, b = flying(a0, a1, t, rise), flying(b0, b1, t, rise * 1.3)
        # Side by side as the barrel's boards at first, thinning to splinters as they fly.
        width = lerp(1.9, r, ease_out(t * 1.6))
        staves.append(rod(a, b, width, lerp(width, 0.55, ease_out(t * 1.6)), material="Wood", surface="grain", seed=seed))
    hoop_a, hoop_b = flying((6.0, 26.0), (3.4, 30.2), t, 2.0), flying((18.0, 26.0), (9.0, 30.6), t, 2.0)
    ember = max(0.2, t)
    # The blast's heart, bursting out of it and dying as the staves fly.
    blast: list[Part] = []
    if t < 0.6:
        k = 1.0 - t / 0.6
        blast = [ball((12.0, 20.0), 8.0 * k + 1.0, 7.0 * k + 1.0, material="Fire", surface="flame", seam=False),
                 ball((12.0, 20.0), 5.0 * k + 0.5, 4.4 * k + 0.5, material="Spark", colour=PALETTE["Spark"][2], seam=False)]
    return [
        tilted(ball((12.0, 28.4), 8.0, 2.4, lean=0.3, material="Wood", surface="board", seed=8), 0.0, -0.5),
        *blast,
        *staves,
        ball((11.2, 28.0), 3.0 * ember, 0.9, material="Fire", colour=PALETTE["Fire"][0], seam=False),
        ball((10.0, 27.8), 0.7, 0.6, material="Fire", glint=True, seam=False),
        ball((14.6, 28.2), 0.6, 0.5, material="Fire", glint=True, seam=False),
        rod(hoop_a, hoop_b, 0.9, surface="rivets", **STONE),  # type: ignore[arg-type]
    ]


def barrel_broken() -> list[Part]:
    """Its staves burst into a low ring of splinters round a scorched bottom, a hoop's piece, embers."""
    return _barrel_rest(1.0)


def barrel_bursting(frame: int) -> list[Part]:
    """Seven frames, the broken look's (played once, held on the last): the lit barrel swells, then its
    staves are thrown out and fall round its scorched bottom, slowing as they land, to its rubble."""
    if frame == 0:
        return scaled_about(barrel_fusing(), (12.0, 30.0), 1.06)
    if frame == BURST_FRAMES - 1:
        return barrel_broken()
    return _barrel_rest((0.12, 0.3, 0.52, 0.74, 0.9)[frame - 1])


BARREL_MASK = [(11, 17), (12, 17), (11, 18), (12, 18), (10, 19), (11, 19), (12, 19), (13, 19), (10, 20), (13, 20), (11, 21), (12, 21)]


# --- the crate ----------------------------------------------------------------------------------


def _crate_parts(cracked: bool) -> list[Part]:
    top_points = [(1.6, 1.6), (22.4, 1.6), (22.4, 7.4), (1.6, 7.4)]
    if cracked:
        top_points = [(1.6, 1.6), (18.4, 1.6), (19.6, 3.0), (21.2, 3.4), (22.4, 4.8), (22.4, 7.4), (1.6, 7.4)]
    top = tilted(poly(top_points, bevel=0.5, material="Wood", surface="grain", seed=11), 0.0, -0.9)
    parts: list[Part] = [box(1.6, 7.0, 22.4, 22.4, bevel=0.6, material="Wood", surface="board", seed=12), top]
    # The top's boards, end on: dark joints between them.
    for x in (8.0, 14.0, 20.0):
        parts += line([(x, 1.8), (x, 7.2)], PALETTE["Wood"][0], 0.28)
    # The front's planks: a dark joint under each, a lit edge over the next.
    for y in (12.0, 17.0):
        parts += line([(2.2, y), (21.8, y)], OUTLINE, 0.36)
        parts.append(box(2.2, y + 0.4, 21.8, y + 0.95, bevel=0.0, material="Wood", colour=PALETTE["Wood"][2], seam=False))
    parts += line([(2.0, 7.6), (22.0, 7.6)], OUTLINE, 0.36)
    # The frame's corner posts.
    parts.append(box(1.6, 7.6, 3.4, 22.4, bevel=0.5, material="Wood", surface="grain", seed=13))
    parts.append(box(20.6, 7.6, 22.4, 22.4, bevel=0.5, material="Wood", surface="grain", seed=14))
    if cracked:
        parts += line([(7.6, 12.6), (8.8, 14.4), (8.4, 15.4), (10.2, 16.8)], OUTLINE, 0.34)
        parts += line([(18.8, 3.2), (19.4, 5.2)], OUTLINE, 0.3)
    return parts


def crate_idle() -> list[Part]:
    return _crate_parts(False)


def crate_cracked() -> list[Part]:
    return _crate_parts(True)


# Its planks: half their length and height in the crate and on the pile, and their middle and turn
# in the crate and on the pile.
CRATE_PLANKS: list[tuple[float, float, float, Point, float, Point, float, int]] = [
    # half width (crate, pile), half height, middle (crate), turn, middle (pile), turn, seed
    (9.6, 6.8, 1.2, (12.0, 19.6), 0.0, (11.6, 20.0), 0.0, 16),
    (9.6, 7.0, 1.1, (12.0, 14.6), 0.0, (12.6, 17.4), -0.12, 17),
    (9.6, 6.2, 1.1, (12.0, 9.6), 0.0, (14.4, 22.0), 0.05, 18),
]
BREAK_FRAMES = 6


def _crate_falling(t: float) -> list[Part]:
    """Its sides fallen `t` (0 to 1) of the way from standing to the pile: the planks drop and turn,
    a post topples, the other leans and settles."""
    plank = dict(material="Wood", surface="board")
    e = ease_out(t)
    parts: list[Part] = [
        box(1.6, lerp(7.6, 12.6, e), lerp(3.4, 4.6, e), lerp(22.4, 21.6, e), bevel=0.5, material="Wood", surface="grain", seed=15),
    ]
    for (w0, w1, h, m0, turn0, m1, turn1, seed) in CRATE_PLANKS:
        hw = lerp(w0, w1, e)
        at = flying(m0, m1, t, 1.5)
        parts.append(shifted(box(-hw, -h, hw, h, bevel=0.5, seed=seed, **plank), at[0], at[1], lerp(turn0, turn1, e)))  # type: ignore[arg-type]
    post = flying((21.5, 15.0), (19.0, 17.8), t, 0.5)
    parts.append(shifted(box(-1.1, lerp(-7.4, -3.6, e), 1.1, lerp(7.4, 3.6, e), bevel=0.5, material="Wood", surface="grain", seed=19), post[0], post[1], lerp(0.0, 0.15, e)))
    if t < 0.6:
        # Its lid, thrown up and back as the sides go, falling behind the pile.
        k = 1.0 - t / 0.6
        lid = (12.0 + 1.0 * t, 4.4 - 2.0 * math.sin(math.pi * t / 0.6) + 4.0 * t)
        top = tilted(box(-10.4 * (0.5 + 0.5 * k), -2.9 * k - 0.6, 10.4 * (0.5 + 0.5 * k), 2.9 * k + 0.6, bevel=0.5, material="Wood", surface="grain", seed=11), 0.0, -0.9)
        parts.insert(0, shifted(top, lid[0], lid[1], -0.25 * t))
    parts.append(rod(flying((15.6, 4.0), (5.6, 18.4), t, 3.0), flying((19.4, 3.0), (9.4, 16.0), t, 3.0), 0.5, 0.3, material="Wood", colour=PALETTE["Wood"][2], seam=False))
    return parts


def crate_broken() -> list[Part]:
    """A low pile of loose, crossed planks and a corner post."""
    return _crate_falling(1.0)


def crate_breaking(frame: int) -> list[Part]:
    """Six frames, the broken look's (played once, held on the last): the cracked crate bursts, its
    planks drop and turn and its posts topple, slowing as they land, to its pile."""
    if frame == 0:
        return scaled_about(crate_cracked(), (12.0, 22.4), 1.04)
    return _crate_falling((0.0, 0.25, 0.55, 0.82, 1.0)[frame - 1])


# --- the burial jar -----------------------------------------------------------------------------


def _jar_band(y: float, x0: float, x1: float) -> list[Part]:
    """The void cord bound round it, stitched."""
    parts: list[Part] = [box(x0, y - 0.7, x1, y + 0.7, bevel=0.3, material="Void", surface="wrap")]
    x = x0 + 1.6
    while x < x1 - 0.8:
        parts.append(box(x - 0.35, y - 1.5, x + 0.35, y + 1.5, bevel=0.0, material="Void", colour=PALETTE["Void"][1], seam=False))
        x += 3.0
    return parts


def jar_idle() -> list[Part]:
    bone = dict(material="Bone", surface="pores")
    return [
        ball((12.0, 12.6), 8.6, 7.4, lean=0.75, cracks=[[(16.6, 14.6), (17.6, 16.2), (17.0, 17.4)]], seed=21, **bone),  # type: ignore[arg-type]
        box(6.6, 5.0, 17.4, 6.4, bevel=0.4, material="Bone", colour=OUTLINE, seam=False),
        tilted(box(5.4, 2.6, 18.6, 5.2, corner=0.8, bevel=0.6, seed=22, **bone), 0.0, -0.4),  # type: ignore[arg-type]
        ball((12.0, 1.8), 1.6, 1.4, glint=True, **bone),  # type: ignore[arg-type]
        *_jar_band(10.4, 3.8, 20.2),
    ]


# Its shards: where each is on the jar and where it lands, and how high it is thrown.
JAR_SHARDS: list[tuple[Point, Point, float]] = [
    ((6.4, 8.0), (3.6, 21.0), 3.0), ((9.0, 5.0), (8.7, 22.0), 5.0), ((15.0, 5.6), (14.6, 22.0), 5.0), ((17.6, 8.4), (18.6, 21.4), 3.0),
]
SHATTER_FRAMES = 6


def _jar_shards(t: float) -> list[Part]:
    """The shards and the cord's end `t` (0 to 1) of the way from the jar to where they land."""
    bone = dict(material="Bone", surface="pores")
    (a, b, c, d) = [flying(s, e, t, rise) for s, e, rise in JAR_SHARDS]
    return [
        ball(a, 1.6, 1.1, **bone),  # type: ignore[arg-type]
        poly([(a2[0] + b[0] - 8.7, a2[1] + b[1] - 22.0) for a2 in [(7.6, 22.8), (8.6, 21.0), (9.8, 22.8)]], bevel=0.4, **bone),  # type: ignore[arg-type]
        poly([(a2[0] + c[0] - 14.6, a2[1] + c[1] - 22.0) for a2 in [(13.2, 21.4), (15.8, 21.2), (15.0, 23.0)]], bevel=0.4, **bone),  # type: ignore[arg-type]
        ball(d, 1.5, 1.0, **bone),  # type: ignore[arg-type]
    ]


def jar_shattering(frame: int) -> list[Part]:
    """Six frames, the shattered look's (played once, held on the last): the jar swells, then its top
    bursts into shards that fly out and fall round the jagged half left standing."""
    if frame == 0:
        return scaled_about(jar_idle(), (12.0, 2.0), 1.04)
    if frame == SHATTER_FRAMES - 1:
        return jar_shattered()
    t = (0.15, 0.4, 0.68, 0.88)[frame - 1]
    whole = jar_shattered()
    # The half left standing and its dark inside; the shards on their way; the cord's end.
    parts = whole[:2] + _jar_shards(t) + whole[-1:]
    if t < 0.5:
        # Its dome and lid, thrown up and apart, breaking smaller as they go.
        bone = dict(material="Bone", surface="pores")
        k = 1.0 - t / 0.5
        dome_left = [(4.0, 12.6), (5.0, 8.0), (8.0, 5.6), (12.0, 5.0), (12.2, 11.0), (10.4, 15.2), (8.6, 12.8), (7.4, 14.6), (5.8, 12.4)]
        dome_right = [(12.0, 5.0), (16.0, 5.6), (19.0, 8.0), (20.0, 12.6), (18.0, 13.4), (16.6, 10.6), (14.4, 14.2), (12.2, 11.0)]
        for points, (dx, dy), turn in ((dome_left, (-3.0, -3.0), -0.4), (dome_right, (3.0, -2.6), 0.4)):
            cx = sum(x for x, _ in points) / len(points)
            cy = sum(y for _, y in points) / len(points)
            local = [((x - cx) * (0.4 + 0.6 * k), (y - cy) * (0.4 + 0.6 * k)) for x, y in points]
            at = (cx + dx * ease_out(t * 2.0), cy + dy * math.sin(math.pi * t))
            parts.append(shifted(poly(local, bevel=0.6, seed=21, **bone), at[0], at[1], turn * t * 2.0))  # type: ignore[arg-type]
        lid = (12.0 + 2.0 * t * 2.0, 3.9 - 1.2 * math.sin(math.pi * t))
        parts.append(shifted(box(-6.6 * (0.5 + 0.5 * k), -1.3, 6.6 * (0.5 + 0.5 * k), 1.3, corner=0.8, bevel=0.6, seed=22, **bone), lid[0], lid[1], 0.6 * t))  # type: ignore[arg-type]
    return parts


def jar_shattered() -> list[Part]:
    """Its bottom half left standing with a jagged rim, shards and the cord's ends round it."""
    bone = dict(material="Bone", surface="pores")
    rim = [(4.4, 19.4), (4.4, 15.6), (5.8, 12.4), (7.4, 14.6), (8.6, 12.8), (10.4, 15.2), (12.2, 11.0), (14.4, 14.2), (16.6, 10.6), (18.0, 13.4), (19.6, 15.6), (19.6, 19.4), (17.6, 19.8), (6.4, 19.8)]
    return [
        poly(rim, bevel=0.9, seed=23, **bone),  # type: ignore[arg-type]
        poly([(6.6, 16.0), (8.6, 14.2), (10.4, 16.4), (12.2, 13.2), (14.6, 15.6), (16.6, 12.8), (18.2, 15.8), (18.0, 17.6), (6.8, 17.6)], bevel=0.3, material="Bone", colour=PALETTE["Void"][0], seam=False),
        ball((3.6, 21.0), 1.6, 1.1, **bone),  # type: ignore[arg-type]
        poly([(7.6, 22.8), (8.6, 21.0), (9.8, 22.8)], bevel=0.4, **bone),  # type: ignore[arg-type]
        poly([(13.2, 21.4), (15.8, 21.2), (15.0, 23.0)], bevel=0.4, **bone),  # type: ignore[arg-type]
        ball((18.6, 21.4), 1.5, 1.0, **bone),  # type: ignore[arg-type]
        rod((6.6, 11.4), (7.8, 10.6), 0.5, material="Void", colour=PALETTE["Void"][1], seam=False),
    ]


# --- the dust heap ------------------------------------------------------------------------------


def mound(cx: float, base: float, rx: float, height: float, peak: float = 1.0, **kw: object) -> Part:
    """A heap on the floor: a dome `rx` wide each side and `height` tall over `base`, its sides
    falling straighter the higher `peak` (a cone at 0, a dome at 1); round both ways."""

    def test(x: float, y: float) -> Hit | None:
        if y > base:
            return None
        dx = (x - cx) / rx
        if abs(dx) > 1.0:
            return None
        top = base - height * (1.0 - abs(dx) ** (1.0 + peak)) ** (0.5 + 0.5 * peak)
        if y < top:
            return None
        up = (base - y) / height
        return Hit(unit(dx * 1.5, 0.25 - up * 0.7, 0.8), x - cx, up)

    return Part(test, **kw)  # type: ignore[arg-type]


HEAP_W, HEAP_H = 40, 28


def heap_heap() -> list[Part]:
    """A high mound of swept-up bone dust, pale at its top, with what was swept up with it: bristles of the
    broom's sticking out, a bone and a shard. It must be seen from across the hall, for it matters."""
    straw, wood = PALETTE["Spark"], PALETTE["Wood"]
    return [shifted(part, 0.0, 2.0) for part in [
        # Behind it, stuck in: bristles, and a long bone.
        rod((26.4, 12.0), (30.4, 2.6), 0.55, 0.4, material="Wood", colour=wood[2]),
        rod((24.6, 11.0), (26.2, 1.4), 0.55, 0.4, material="Wood", colour=straw[0]),
        rod((28.0, 14.0), (34.4, 6.8), 0.5, 0.35, material="Wood", colour=wood[2]),
        rod((13.4, 12.0), (8.2, 4.6), 1.0, 0.9, material="Bone"),
        ball((7.4, 4.4), 1.3, 1.1, material="Bone"),
        ball((8.7, 3.3), 1.2, 1.1, material="Bone"),
        mound(20.0, 22.6, 17.0, 16.0, 0.45, material="Bone", surface="pores", seed=31),
        # Its pale top, where the light lies.
        mound(19.0, 12.6, 6.4, 5.8, 0.6, material="Bone", colour=PALETTE["Bone"][2], seam=False),
        # Swept up in it.
        ball((10.6, 19.0), 1.6, 1.1, lean=0.9, material="Bone", surface="pores", seam=False, seed=34),
        ball((26.6, 17.4), 1.4, 1.0, lean=0.9, material="Bone", surface="pores", seam=False, seed=35),
        poly([(28.4, 19.2), (31.4, 18.0), (32.6, 20.6), (29.4, 21.4)], bevel=0.6, material="Stone"),
        rod((14.0, 20.6), (20.6, 18.8), 0.5, 0.4, material="Wood", colour=straw[0]),
    ]]


def heap_embers() -> list[Part]:
    """What glows in the heap once the broom burns: specks of ember caught in it, over the heap's own frame."""
    parts: list[Part] = []
    for x, y, size, hot in ((14.0, 15.4, 0.8, 1), (17.6, 11.4, 0.6, 1), (22.6, 13.4, 0.9, 2), (25.6, 16.6, 0.6, 1), (11.0, 19.4, 0.7, 1), (18.6, 17.2, 0.9, 2), (22.6, 20.0, 0.6, 1), (29.6, 20.4, 0.6, 1), (15.4, 21.2, 0.6, 2), (26.3, 2.0, 0.5, 2), (30.4, 3.0, 0.5, 2), (34.2, 7.0, 0.5, 1)):
        parts.append(ball((x, y + 2.0), size, size * 0.85, material="Fire", colour=PALETTE["Fire"][hot], seam=False))
    return parts


def heap_scattered() -> list[Part]:
    """The heap kicked flat: a thin drift with flecks thrown round it."""
    parts: list[Part] = [
        mound(14.6, 11.6, 13.4, 4.2, 0.6, material="Bone", surface="pores", seed=32),
    ]
    for x, y in ((3.5, 7.5), (19.5, 5.5), (28.5, 9.5), (10.5, 13.5), (24.5, 13.5)):
        parts.append(box(x - 0.25, y - 0.25, x + 0.25, y + 0.25, bevel=0.0, material="Bone", colour=PALETTE["Bone"][0], seam=False))
    return parts


def heap_burnt() -> list[Part]:
    """The heap burnt to a slab of dark ash, embers glowing in it."""
    parts: list[Part] = [
        tilted(poly([(1.6, 11.0), (4.4, 8.4), (8.6, 7.4), (22.0, 7.4), (26.6, 8.4), (28.4, 10.6), (27.0, 12.8), (4.0, 12.8)], bevel=1.0, surface="pores", seed=33, **STONE), 0.0, 0.6),  # type: ignore[arg-type]
    ]
    for x, y, hot in ((9.6, 11.0, False), (14.6, 9.0, True), (23.2, 10.0, True), (6.6, 10.4, False), (18.2, 11.6, False)):
        parts.append(ball((x, y), 0.6, 0.5, material="Fire", colour=PALETTE["Fire"][1 if hot else 0], seam=False))
    return parts


PUFF_FRAMES = 7
PUFF_W, PUFF_H = 48, 36
# Its clouds of dust: which way each is thrown (x, y), how far, how big it swells, its seed.
PUFF_CLOUDS: list[tuple[float, float, float, float, int]] = [
    (-1.0, -0.3, 16.0, 4.6, 36), (1.0, -0.25, 16.0, 4.4, 37), (-0.4, -1.0, 13.0, 5.2, 38), (0.5, -1.0, 14.0, 4.9, 39),
    (0.0, -1.0, 9.0, 5.8, 40), (-1.0, 0.15, 18.0, 3.4, 41), (1.0, 0.2, 18.0, 3.2, 42),
]


def heap_puff(frame: int) -> list[Part]:
    """Seven frames over the scattered look (played once, its last clear): the heap where it stood
    bursts into clouds of dust thrown out and up round it, swelling, then thinning to specks and
    gone. Its frame stands on the scattered look's feet, wider and taller for the clouds."""
    if frame == 0:
        # The heap as it stood (its look stands a unit higher than the scattered one).
        return [shifted(part, (PUFF_W - HEAP_W) / 2.0, PUFF_H - HEAP_H - 1.0) for part in heap_heap()]
    if frame == PUFF_FRAMES - 1:
        return []
    t = (0.12, 0.32, 0.54, 0.74, 0.9)[frame - 1]
    parts: list[Part] = []
    for dx, dy, reach, swell, seed in PUFF_CLOUDS:
        size = swell * (1.15 + 0.5 * t) * (1.0 - t * t)
        if size < 0.45:
            continue
        # From all over the heap, not from its middle.
        far = 0.45 + 0.55 * ease_out(t)
        x, y = PUFF_W / 2.0 + dx * reach * far, 28.0 + dy * reach * far - 3.0 * t
        parts.append(ball((x, y), size, size * 0.85, lean=0.6, material="Bone", surface="pores", seam=False, seed=seed))
    return parts


# --- the arc lodestone --------------------------------------------------------------------------

LODESTONE_VEIN: list[Point] = [(11.4, 12.4), (12.4, 14.0), (12.6, 15.4), (11.4, 17.0), (10.6, 18.6), (11.0, 20.2), (12.4, 21.4), (13.6, 22.6), (13.0, 24.4)]
LODESTONE_ARCS: list[list[Point]] = [
    [(6.4, 15.0), (5.8, 17.0), (6.4, 19.0), (6.9, 21.0)],
    [(17.0, 11.6), (16.6, 14.0), (17.0, 16.6), (16.6, 19.0)],
]


def _lodestone(vein: str | None, arc: str | None, hot: bool) -> list[Part]:
    rock = [(9.0, 7.6), (14.8, 7.6), (16.4, 9.6), (16.4, 22.8), (17.6, 24.2), (17.6, 30.0), (16.4, 30.6), (7.6, 30.6), (6.4, 30.0), (6.4, 24.2), (7.4, 22.8), (7.4, 9.6)]
    cracks = [[(13.6, 26.0), (14.4, 27.6), (14.0, 29.0)]] if vein is not None else [[(11.4, 12.4), (12.4, 14.4), (11.0, 17.4), (11.2, 20.4), (13.4, 22.4), (13.0, 24.4)], [(13.6, 26.0), (14.4, 27.6), (14.0, 29.0)]]
    parts: list[Part] = [poly(rock, bevel=1.6, surface="pores", seed=41, **STONE)]  # type: ignore[arg-type]
    for crack in cracks:
        parts += line(crack, OUTLINE, 0.34)
    if vein is not None:
        parts += line(LODESTONE_VEIN, vein, 0.42)
        nodes = (LODESTONE_VEIN[0], LODESTONE_VEIN[4], LODESTONE_VEIN[7])
        for x, y in nodes:
            parts.append(ball((x, y), 0.8, 0.8, material="Arc", colour=PALETTE["Arc"][2] if hot else PALETTE["Arc"][1], seam=False))
    if arc is not None:
        for points in LODESTONE_ARCS:
            parts += [rod(a, b, 0.45, material="Arc", colour=arc, seam=True) for a, b in zip(points, points[1:])]
    return parts


def lodestone_idle() -> list[Part]:
    return _lodestone(PALETTE["Arc"][0], PALETTE["Arc"][1], False)


def lodestone_charged() -> list[Part]:
    """Charged: its vein bright; its arcs a shade down, the crackle over them a layer of its own
    (`lodestone_crackle`)."""
    return _lodestone(PALETTE["Arc"][2], PALETTE["Arc"][1], True)


def lodestone_veins() -> list[Part]:
    """Its vein and its nodes alight, light over the idle stone's dim vein (`LIGHTS`): the layer
    breathes (`pulse`), so the vein glows up and dims again."""
    parts = line(LODESTONE_VEIN, PALETTE["Arc"][1], 0.42)
    for x, y in (LODESTONE_VEIN[0], LODESTONE_VEIN[4], LODESTONE_VEIN[7]):
        parts.append(ball((x, y), 0.8, 0.8, material="Arc", colour=PALETTE["Arc"][2], seam=False))
    return parts


CRACKLE_FRAMES = 6


def _bolt(points: list[Point], frame: int, seed: int, reach: float) -> list[Point]:
    """`points` broken into a jagged bolt, its kinks thrown `reach` across, new each frame."""
    out: list[Point] = [points[0]]
    for i, (a, b) in enumerate(zip(points, points[1:])):
        kink = math.sin(frame * 2.3 + i * 1.7 + seed) * reach
        mid = ((a[0] + b[0]) * 0.5 + kink, (a[1] + b[1]) * 0.5 + kink * 0.3)
        out += [mid, b]
    return out


def lodestone_crackle(frame: int) -> list[Part]:
    """The charged stone's arcs crackling, a loop of six (light, `LIGHTS`): a jagged bolt along each
    side that jumps a little each frame, and a spark leaping off its top in turn."""
    parts: list[Part] = []
    for k, points in enumerate(LODESTONE_ARCS):
        if (frame + k * 3) % CRACKLE_FRAMES == 5:
            continue  # Each side's arc gone for a frame, in turn: a flicker.
        parts += line(_bolt(points, frame, k * 4, 0.9), PALETTE["Arc"][2], 0.36)
    # A spark leaping from its top to one side and back, a frame at a time.
    tip = (11.8, 7.2)
    ends = [(9.0, 4.4), (14.6, 3.8), (12.4, 3.0), (8.4, 5.6), (15.6, 5.2), (11.0, 3.6)]
    parts += line(_bolt([tip, ends[frame]], frame, 7, 0.7), PALETTE["Arc"][2], 0.3)
    return parts


def lodestone_spent() -> list[Part]:
    return _lodestone(None, None, False)


LODESTONE_MASK = [(11, 12), (12, 15), (10, 19), (13, 22)]


# --- the fire pit -------------------------------------------------------------------------------

PIT_STONES: list[tuple[float, float, float, float]] = [
    (12.0, 13.0, 2.0, 1.6), (8.2, 13.8, 2.0, 1.5), (15.8, 13.8, 2.0, 1.5), (4.8, 15.6, 2.0, 1.6), (19.2, 15.6, 2.0, 1.6),
    (3.8, 18.6, 1.8, 1.6), (20.2, 18.6, 1.8, 1.6), (6.4, 20.8, 2.0, 1.5), (17.6, 20.8, 2.0, 1.5), (12.0, 21.4, 2.2, 1.6),
]


def _fire_pit(lit: bool) -> list[Part]:
    parts: list[Part] = [ball((12.0, 17.4), 7.4, 3.6, lean=0.2, material="Stone", colour=OUTLINE, seam=False)]
    # The logs, crossed over the dark hollow.
    parts.append(rod((6.8, 18.0), (12.6, 15.8), 1.0, material="Wood", surface="grain", seed=51))
    parts.append(rod((17.2, 18.0), (11.4, 15.8), 1.0, material="Wood", surface="grain", seed=52))
    parts.append(rod((9.2, 18.4), (15.0, 18.6), 0.9, material="Wood", surface="grain", seed=53))
    if lit:
        for x, y, shade in ((9.4, 16.8, 1), (12.0, 17.2, 2), (14.6, 16.8, 1), (11.0, 19.4, 0), (13.4, 19.4, 1)):
            parts.append(ball((x, y), 0.9, 0.6, material="Fire", colour=PALETTE["Fire"][shade], seam=False))
        parts.append(ball((12.0, 17.0), 0.5, 0.4, material="Spark", colour=PALETTE["Spark"][2], seam=False))
    for i, (x, y, rx, ry) in enumerate(PIT_STONES):
        parts.append(ball((x, y), rx, ry, lean=0.8, surface="pores", seed=54 + i, **STONE))  # type: ignore[arg-type]
    return parts


def pit_unlit() -> list[Part]:
    return _fire_pit(False)


def pit_lit() -> list[Part]:
    return _fire_pit(True)


FLAME_FRAMES = 8


def _flame(frame: int) -> list[Part]:
    """One frame of the pit's fire, a loop of eight: tongues of flame round a bright core, licking up
    in turn (each tongue on its own wave, so the fire never repeats a beat), sparks rising and dying."""
    phase = 2.0 * math.pi * frame / FLAME_FRAMES
    tips = (12.0 + 0.6 * math.sin(phase), 3.6 + 0.6 * math.cos(phase * 2.0))
    left = (8.4 + 0.4 * math.sin(phase + 2.0), 9.0 + 0.6 * math.sin(phase * 2.0 + 1.0))
    right = (15.4 + 0.4 * math.sin(phase + 4.0), 8.8 + 0.8 * math.cos(phase + 0.5))
    flame = dict(material="Fire", surface="flame", seam=False)
    parts: list[Part] = [
        poly([(7.6, 17.6), (left[0], left[1] + 3.0), left, (9.6, 12.0), tips, (14.4, 11.4), right, (right[0] + 0.6, right[1] + 3.6), (16.4, 17.6)], bevel=0.6, **flame),  # type: ignore[arg-type]
        poly([(9.4, 17.6), (10.0, 12.4), (tips[0], tips[1] + 4.2), (14.0, 12.8), (14.6, 17.6)], bevel=0.4, material="Spark", surface="flame", seam=False),
        ball((12.0, 15.8), 1.6, 1.8, material="Spark", colour=PALETTE["Spark"][2], seam=False),
    ]
    # Two sparks rising out of step, drifting as they go, gone at the top of their rise.
    for k, (x0, drift) in enumerate(((9.6, -1.2), (14.2, 1.4))):
        t = (frame / FLAME_FRAMES + k * 0.5) % 1.0
        if t > 0.85:
            continue
        x, y = x0 + drift * t + 0.4 * math.sin(phase * 2.0 + k), 8.0 - 7.0 * t
        parts.append(box(x - 0.5, y - 0.5, x + 0.5, y + 0.5, bevel=0.0, material="Fire", colour=PALETTE["Fire"][2], seam=False))
    return parts


# --- the fountain -------------------------------------------------------------------------------


def _fountain(welling: bool) -> list[Part]:
    water = dict(material="Water", surface="streak")
    parts: list[Part] = [
        # The basin: a round stone bowl, its rim lit at the back, its front face shaded.
        ball((15.4, 23.4), 14.0, 7.4, lean=0.55, surface="pores", seed=61, **STONE),  # type: ignore[arg-type]
        tilted(ball((15.4, 20.8), 12.4, 4.4, lean=0.25, material="Water", surface="streak", glint=True, seed=62), 0.0, -0.2),
        ball((15.4, 20.8), 10.4, 3.2, lean=0.25, material="Water", colour=PALETTE["Water"][1], seam=False),
    ]
    for x, y in ((8.0, 22.2), (12.4, 23.0), (19.0, 22.4), (22.6, 23.0)):
        parts.append(rod((x - 1.0, y), (x + 1.0, y), 0.4, material="Water", colour=PALETTE["Water"][2], seam=False))
    # The column and its bowl.
    parts.append(column(13.6, 18.4, 10.0, 21.0, surface="pores", cracks=[[(13.8, 16.6), (18.2, 16.6)]], seed=63, **STONE))  # type: ignore[arg-type]
    parts.append(box(11.4, 9.6, 20.6, 11.4, bevel=0.6, corner=0.6, **STONE))  # type: ignore[arg-type]
    parts.append(tilted(ball((16.0, 8.8), 4.6, 1.6, lean=0.3, glint=True, **water), 0.0, -0.4))  # type: ignore[arg-type]
    # Its trickle down the right side into the basin.
    parts.append(rod((20.4, 11.6), (20.4, 18.6), 0.5, material="Water", colour=PALETTE["Water"][2] if welling else PALETTE["Water"][1], seam=True))
    if welling:
        # Spilling down its left side too; the spout over the bowl is a layer of its own (`fountain_spout`).
        parts.append(rod((11.6, 11.6), (11.6, 17.4), 0.5, material="Water", colour=PALETTE["Water"][2], seam=True))
    return parts


def fountain_still() -> list[Part]:
    return _fountain(False)


def fountain_welling() -> list[Part]:
    return _fountain(True)


WATER_FRAMES = 8


def fountain_spout(frame: int) -> list[Part]:
    """The spout welling up out of the bowl, a loop of eight: it rises and sinks a little, white foam
    tumbling at its top, and drops spill from it down both sides into the basin."""
    phase = 2.0 * math.pi * frame / WATER_FRAMES
    top = 2.6 + 0.7 * math.sin(phase)
    parts: list[Part] = [
        rod((16.0, 8.4), (16.0, top), 2.2, 1.5 + 0.2 * math.cos(phase), surface="streak", glint=True, material="Water", seed=64 + frame % 2),
        ball((16.0 + 0.3 * math.sin(phase * 2.0), top - 0.2), 0.9 + 0.15 * math.cos(phase), 0.9, material="Bone", colour=PALETTE["Bone"][2], seam=False),
    ]
    # Drops thrown from its top falling to the basin either side, out of step.
    for k, (end_x, side) in enumerate(((6.6, -1.0), (25.4, 1.0))):
        t = (frame / WATER_FRAMES + k * 0.5) % 1.0
        x = 16.0 + (end_x - 16.0) * t
        y = top + (21.0 - top) * t * t - 3.0 * math.sin(math.pi * t)
        size = 0.55 if t < 0.85 else 0.8
        parts.append(ball((x, y), size, size * (0.6 if t >= 0.85 else 1.0), material="Bone" if t >= 0.85 else "Water",
                          colour=PALETTE["Bone"][2] if t >= 0.85 else PALETTE["Water"][2], seam=False))
    return parts


def fountain_ripples(frame: int) -> list[Part]:
    """Light on the basin's water, a loop of eight: rings spreading from under the column, out of step,
    thinning to nothing at the rim. Light, not a thing: no outline of its own (`LIGHTS`)."""
    parts: list[Part] = []
    for k in range(2):
        t = (frame / WATER_FRAMES + k * 0.5) % 1.0
        rx, ry = 5.0 + 6.0 * t, 1.6 + 2.0 * t
        width = 0.3 * (1.0 - t) + 0.2
        if t > 0.9:
            continue
        def ring_test(x: float, y: float, rx: float = rx, ry: float = ry, width: float = width) -> sr.Hit | None:
            d = math.hypot((x - 15.4) / rx, (y - 20.8) / ry)
            if abs(d - 1.0) * (rx + ry) * 0.5 > width or y < 19.4:
                return None
            return sr.Hit(unit(0.0, 0.0, 1.0), 0.0, 0.0)
        parts.append(sr.Part(ring_test, "Water", None, PALETTE["Bone"][2], False))
    return parts


FOUNTAIN_STILL_MASK = [(15, 9), (16, 9)]
FOUNTAIN_WELLING_MASK = [(15, 2), (16, 3), (14, 4), (17, 5)]


# --- the cracked pillar -------------------------------------------------------------------------

CRACK_DOWN: list[Point] = [(12.6, 7.6), (11.4, 10.6), (13.0, 13.4), (11.6, 16.6), (12.8, 19.6), (11.0, 23.4), (12.4, 26.6), (11.6, 30.4), (13.0, 33.8)]


def _square_pillar(cracks: list[list[Point]]) -> list[Part]:
    """Stacked blocks with dark joints between them, its cracks dark lines that read in a fight."""
    parts: list[Part] = [box(4.4, 7.0, 19.6, 41.6, bevel=1.6, surface="pores", seed=71, **STONE)]  # type: ignore[arg-type]
    for y in (14.0, 22.0, 30.0, 38.0):
        parts += line([(5.0, y), (19.0, y)], OUTLINE, 0.32)
        parts.append(box(5.0, y + 0.35, 19.0, y + 0.85, bevel=0.0, material="Stone", colour=PALETTE["Stone"][2], seam=False))
    parts += [
        box(2.4, 41.4, 21.6, 46.4, bevel=1.0, surface="pores", seed=72, **STONE),  # type: ignore[arg-type]
        tilted(box(1.4, 1.4, 22.6, 7.4, bevel=1.0, surface="pores", seed=73, **STONE), 0.0, -0.3),  # type: ignore[arg-type]
    ]
    for crack in cracks:
        parts += line(crack, OUTLINE, 0.36)
    return parts


def pillar_intact() -> list[Part]:
    return _square_pillar([])


def pillar_cracked() -> list[Part]:
    return _square_pillar([CRACK_DOWN, [(18.6, 2.6), (19.6, 4.6), (19.0, 6.6)], [(15.6, 44.6), (16.6, 46.0)]])


CRACK_FRAMES = 5
# The crack's points down it a frame, and whether its cap's and its foot's small cracks show yet.
CRACK_GROWTH: list[tuple[int, bool, bool]] = [(0, False, False), (3, True, False), (5, True, False), (7, True, True), (9, True, True)]


def pillar_cracking(frame: int) -> list[Part]:
    """Five frames, the cracked look's (played once, held on the last): a crack runs down it from
    under its cap, its cap's corner and its foot cracking as it goes, from whole to cracked."""
    points, cap, foot = CRACK_GROWTH[frame]
    cracks = [CRACK_DOWN[:points]] if points >= 2 else []
    if cap:
        cracks.append([(18.6, 2.6), (19.6, 4.6), (19.0, 6.6)])
    if foot:
        cracks.append([(15.6, 44.6), (16.6, 46.0)])
    return _square_pillar(cracks)


# Its pieces as it falls: where each stands in the pillar (middle, width, height) and the rubble's
# chunk it lands as (middle, width, height, turn), with its seed and how high it is thrown. The
# rubble lies at the foot of its 48 unit frame.
PILLAR_PIECES: list[tuple[Point, float, float, Point, float, float, float, int, float]] = [
    ((12.0, 4.4), 21.2, 6.0, (6.6, 39.0), 3.6, 2.8, -0.2, 77, 3.0),  # its cap, thrown off as it goes
    ((12.0, 14.0), 15.2, 14.0, (18.6, 44.4), 8.0, 4.0, 0.0, 75, 2.0),
    ((12.0, 26.0), 15.2, 10.0, (12.0, 42.8), 6.4, 7.0, 0.0, 76, 1.0),
    ((12.0, 38.6), 19.2, 15.6, (5.0, 44.0), 7.0, 4.4, 0.0, 74, 0.0),  # its last block and its foot
]
COLLAPSE_FRAMES = 7


def _pillar_falling(t: float) -> list[Part]:
    """Its pieces `t` (0 to 1) of the way from standing to the rubble, each turning as it drops; at
    1 the rubble at rest. The top falls furthest, so it is drawn first, under what lands after."""
    parts: list[Part] = []
    for (m0, w0, h0, m1, w1, h1, turn, seed, rise) in PILLAR_PIECES:
        e = ease_out(t)
        at = flying(m0, m1, t, rise)
        spin = turn + (0.0 if t >= 1.0 else 0.5 * math.sin(math.pi * t) * (1.0 if m1[0] > 12.0 else -1.0))
        parts.append(chunk(at[0], at[1], lerp(w0, w1, e), lerp(h0, h1, e), spin, seed))
    return parts


def pillar_rubble() -> list[Part]:
    """What is left: three blocks fallen in a heap, a chip on top, at the foot of its frame."""
    return _pillar_falling(1.0)


def pillar_collapsing(frame: int) -> list[Part]:
    """Seven frames, the rubble look's (played once, held on the last): the cracked pillar shudders,
    breaks along its joints, and its blocks fall and turn, slowing as they land, to its rubble."""
    if frame == 0:
        return pillar_cracked()
    if frame == COLLAPSE_FRAMES - 1:
        return pillar_rubble()
    return _pillar_falling((0.04, 0.22, 0.48, 0.74, 0.92)[frame - 1])


# --- the crypt pillar and its crumble -----------------------------------------------------------

CAP_Y0, CAP_Y1 = 3.4, 10.6
SHAFT_X0, SHAFT_X1 = 13.4, 34.6
SHAFT_Y1 = 54.6
BASE_Y0, BASE_Y1 = 54.4, 62.4
CRYPT_CRACK: list[Point] = [(31.6, 14.6), (30.4, 18.4), (31.8, 22.2), (30.0, 26.4), (31.4, 30.6), (29.6, 35.0), (31.0, 39.4), (29.8, 43.4), (31.2, 47.6)]
CRYPT_CRACK_2: list[Point] = [(20.6, 14.6), (21.8, 19.0), (20.2, 23.6), (22.0, 28.4), (20.6, 33.4), (22.2, 38.6), (20.8, 43.6)]


def _shaft(top: float, cracks: list[list[Point]], jagged: bool = False) -> list[Part]:
    """The fluted column from `top` down to its base: flutes and drum joints in its shadow shade (a
    lit ridge beside each flute on its lit side), its cracks dark lines that read in a fight."""
    parts: list[Part] = [column(SHAFT_X0, SHAFT_X1, top, SHAFT_Y1, surface="pores", seed=81, **STONE)]  # type: ignore[arg-type]
    for x in (17.4, 21.4, 26.6, 30.6):
        parts += line([(x, top + 0.8), (x, SHAFT_Y1 - 0.8)], PALETTE["Stone"][0], 0.3)
        if x < 24.0:
            parts += line([(x + 0.8, top + 0.8), (x + 0.8, SHAFT_Y1 - 0.8)], PALETTE["Stone"][2], 0.25)
    for y in (27.4, 41.4):
        if y > top + 1.0:
            parts += line([(SHAFT_X0 + 0.6, y), (SHAFT_X1 - 0.6, y)], PALETTE["Stone"][0], 0.32)
    for crack in cracks:
        # Only what is left of the shaft keeps its crack.
        parts += line([point for point in crack if point[1] > top + 1.0], OUTLINE, 0.36)
    if jagged:
        # A broken top: a row of teeth knocked out of it, dark where the stone broke.
        for i, x in enumerate((14.6, 18.4, 22.2, 26.0, 29.8, 33.4)):
            parts.append(poly([(x - 1.2, top - 0.2), (x, top - 0.2), (x + 1.4, top + 1.6 + (i % 2) * 0.8), (x - 1.2, top + 1.6)], bevel=0.0, material="Stone", colour=OUTLINE, seam=False))
    return parts


def _cap(right_chip: bool, left_gone: bool) -> list[Part]:
    """The capital: a lit slab over a moulding that narrows into the shaft."""
    x0 = 22.4 if left_gone else 8.4
    slab_points = [(x0, CAP_Y0), (39.6, CAP_Y0), (39.6, CAP_Y1), (x0, CAP_Y1)]
    if right_chip:
        slab_points = [(x0, CAP_Y0), (35.8, CAP_Y0), (37.0, 4.8), (39.6, 5.4), (39.6, CAP_Y1), (x0, CAP_Y1)]
    neck_x0 = 22.4 if left_gone else 10.4
    return [
        poly([(neck_x0, 10.4), (37.6, 10.4), (34.6, 14.8), (SHAFT_X0 if not left_gone else 22.4, 14.8)], bevel=0.8, surface="pores", seed=82, **STONE),  # type: ignore[arg-type]
        tilted(poly(slab_points, bevel=1.0, surface="pores", seed=83, **STONE), 0.0, -0.5),  # type: ignore[arg-type]
    ]


def _base() -> list[Part]:
    return [
        box(9.4, BASE_Y0 + 2.6, 38.6, BASE_Y1, bevel=1.0, corner=0.8, surface="pores", cracks=[[(10.0, 59.4), (38.0, 59.4)]], seed=84, **STONE),  # type: ignore[arg-type]
        tilted(rod((11.4, BASE_Y0 + 1.6), (36.6, BASE_Y0 + 1.6), 1.6, surface="pores", seed=85, **STONE), 0.0, -0.2),  # type: ignore[arg-type]
    ]


def _crypt_pillar(crack: int = 0, crack_2: int = 0, chip: Point | None = None, right_chip: bool = False,
                  left_cap: tuple[float, float, float] | None = None, rest_chunk: bool = False) -> list[Part]:
    """The whole pillar: `crack` and `crack_2` points of its cracks grown down it, a falling `chip`,
    its cap's right corner gone (`right_chip`), its cap's left half moved by `left_cap` (dx, dy,
    turn), or lying at its foot (`rest_chunk`)."""
    cracks = [CRYPT_CRACK[:crack]] if crack >= 2 else []
    if crack_2 >= 2:
        cracks.append(CRYPT_CRACK_2[:crack_2])
    parts = _base() + _shaft(14.6, cracks) + _cap(right_chip, left_cap is not None or rest_chunk)
    if left_cap is not None:
        dx, dy, turn = left_cap
        slab = poly([(-7.0, -3.6), (7.0, -3.6), (7.0, 2.0), (5.4, 3.6), (-7.0, 3.6)], bevel=1.0, surface="pores", seed=86, **STONE)  # type: ignore[arg-type]
        parts.append(shifted(tilted(slab, 0.0, -0.5), 15.4 + dx, 7.0 + dy, turn))
    if rest_chunk:
        parts.append(chunk(9.4, 58.6, 9.0, 4.6, 0.0, 87))
    if chip is not None:
        parts.append(chunk(chip[0], chip[1], 2.6, 2.2, 0.4, 88))
    return parts


CHIP_FALL: list[Point | None] = [None, (40.6, 6.4), (41.4, 11.6), (41.8, 22.4), (41.4, 37.2), (40.6, 60.4)]


def crypt_intact() -> list[Part]:
    return _crypt_pillar()


def crypt_cracking(frame: int) -> list[Part]:
    """Six frames: a chip knocked off its cap falls to its foot as a crack runs down its shaft."""
    return _crypt_pillar(crack=(0, 3, 4, 6, 8, 9)[frame], chip=CHIP_FALL[frame], right_chip=frame > 0)


LEFT_FALL: list[tuple[float, float, float] | None] = [None, None, (-1.0, -1.0, -0.12), (-6.4, 2.4, -0.5), (-7.4, 12.0, -1.1), (-8.4, 34.0, -1.4), None]


def crypt_splitting(frame: int) -> list[Part]:
    """Seven frames: a second crack splits it, the cap's left half breaks off and falls to its foot."""
    return _crypt_pillar(crack=9, crack_2=(0, 4, 7, 7, 7, 7, 7)[frame], chip=CHIP_FALL[-1], right_chip=True, left_cap=LEFT_FALL[frame], rest_chunk=frame == 6)


def _rubble_heap(share: float) -> list[Part]:
    """The heap at its foot, `share` (0 to 1) of the way to all the pillar's drums."""
    stones = [
        (12.6, 59.0, 9.0, 4.6, 0.0), (35.6, 59.4, 7.0, 4.0, 0.1), (24.0, 58.6, 10.0, 5.0, -0.05),
        (17.6, 55.6, 8.0, 4.4, 0.25), (30.4, 55.8, 8.4, 4.2, -0.2), (6.4, 60.4, 4.6, 3.2, 0.3),
        (41.4, 60.6, 4.4, 3.0, -0.3), (23.6, 53.0, 7.0, 4.0, 0.1), (27.6, 51.0, 4.0, 3.0, -0.4),
    ]
    count = max(1, round(share * len(stones)))
    return [chunk(x, y, w, h, t, 90 + i) for i, (x, y, w, h, t) in enumerate(stones[:count])]


CAP_FLIGHT: list[tuple[float, float, float] | None] = [None, (2.0, -1.4, 0.2), (5.0, 0.2, 0.5), (7.0, 6.0, 0.9), (8.0, 20.0, 1.3), (6.0, 40.0, 1.5), None, None, None]
SHAFT_TOP: list[float] = [14.6, 20.6, 27.0, 34.0, 41.0, 48.0, 0.0, 0.0, 0.0]


def crypt_collapsing(frame: int) -> list[Part]:
    """Nine frames: what is left of its cap flies off, the shaft comes down drum by drum, and the
    drums settle into a heap."""
    if frame == 0:
        return crypt_splitting(6)
    parts: list[Part] = []
    top = SHAFT_TOP[frame]
    share = (0.15, 0.3, 0.45, 0.6, 0.75, 0.88, 0.96, 1.0, 1.0)[frame]
    parts += _base()
    if top > 0.0:
        parts += _shaft(top, [CRYPT_CRACK[1:], CRYPT_CRACK_2[1:]], jagged=True)
    parts += _rubble_heap(share)
    flight = CAP_FLIGHT[frame]
    if flight is not None:
        dx, dy, turn = flight
        parts.append(chunk(30.0 + dx, 7.0 + dy, 14.0, 6.0, turn, 99))
    if frame >= 1 and frame <= 3:
        parts.append(chunk(10.0 - frame * 1.4, 18.0 + frame * 10.0, 2.4, 2.2, 0.6 * frame, 100))
    if frame == 6:
        parts.append(chunk(34.0, 52.6, 3.0, 2.4, 0.5, 101))
    if frame == 7:
        parts.append(chunk(34.6, 55.4, 3.0, 2.4, 0.9, 101))
    if frame == 8:
        parts.append(chunk(35.0, 55.6, 3.0, 2.4, 1.1, 101))
    return parts


# --- the Armory's stand (run loop RL8) -----------------------------------------------------------


def stand_idle() -> list[Part]:
    """The Armory's stand: a low worn stone plinth, its top caught by the light, and at its back a
    wooden rack of two posts and a crossbar with pegs, where a starter build's staffs are shown."""
    parts: list[Part] = []
    # The rack at the back: two posts and the bar, pegs along it.
    parts.append(rod((5.0, 19.0), (5.0, 3.4), 1.3, material="Wood", surface="grain", seed=41))
    parts.append(rod((27.0, 19.0), (27.0, 3.4), 1.3, material="Wood", surface="grain", seed=42))
    parts.append(box(3.0, 3.0, 29.0, 5.6, bevel=0.5, material="Wood", surface="board", seed=43))
    for x in (10.0, 16.0, 22.0):
        parts.append(ball((x, 6.4), 0.9, 0.8, material="Wood"))
    # The plinth: its top tilted to the light, its front in its own shade, a joint across it.
    top = tilted(box(1.6, 16.0, 30.4, 21.6, bevel=0.6, corner=1.2, **STONE, seed=44), 0.0, -0.9)
    parts.append(box(1.6, 20.6, 30.4, 30.4, bevel=0.6, corner=1.0, **STONE, seed=45))
    parts.append(top)
    parts += line([(2.2, 25.6), (29.8, 25.6)], OUTLINE, 0.34)
    parts += line([(16.0, 25.8), (16.0, 30.0)], OUTLINE, 0.3)
    # Three runes carved along its front, dark in the stone: lit by `stand_runes`.
    for at, glyph in STAND_RUNES:
        parts += _glyph(KEEPER_GLYPHS[glyph], at, PALETTE["Stone"][0], 1.2, 0.32)
    return parts


# The runes along the stand's front: where, and which of the island's glyphs.
STAND_RUNES: list[tuple[Point, int]] = [((8.6, 23.0), 1), ((16.0, 23.0), 4), ((23.4, 23.0), 3)]


def stand_runes() -> list[Part]:
    """Its runes alight, light over their carving (`LIGHTS`): the layer breathes (`pulse`), a slow
    glow as the island's runes keep."""
    parts: list[Part] = []
    for at, glyph in STAND_RUNES:
        parts += _glyph(KEEPER_GLYPHS[glyph], at, PALETTE["Ice"][1], 1.2, 0.32)
    return parts


# --- the hub's run switch (chamber runs CH1c; for the trial, deleted after it) ------------------


def switch_stone() -> list[Part]:
    """A small rune stone, worn round at the top and leaning a little, on a low foot: its face holds a
    round field sunk in the stone, where the rune of the kind of run chosen glows (`switch_world`,
    `switch_other`)."""
    parts: list[Part] = [box(3.6, 27.2, 20.4, 30.6, bevel=0.6, corner=1.2, **STONE, seed=61)]
    body: list[Point] = [(5.2, 28.0), (4.8, 10.6), (6.4, 5.4), (10.2, 2.4), (14.6, 2.2), (17.8, 5.0), (19.2, 10.2), (18.8, 28.0)]
    parts.append(poly(body, bevel=0.9, surface="pores", seed=62, **STONE))  # type: ignore[arg-type]
    parts.append(ball(SWITCH_AT, 5.9, 5.9, lean=0.2, material="Stone", colour=PALETTE["Stone"][0], seam=False))
    # Its joints, and the chips time took.
    parts += line([(6.0, 22.6), (18.2, 22.6)], OUTLINE, 0.3)
    parts += line([(15.6, 3.8), (14.8, 5.4)], OUTLINE, 0.26)
    return parts


# The middle of the stone's rune field.
SWITCH_AT: Point = (12.0, 13.0)


def switch_world() -> list[Part]:
    """The world run's rune: one open world, a ring crossed by its ways (light, `LIGHTS`)."""
    cx, cy = SWITCH_AT
    light = PALETTE["Ice"][1]
    points = [(cx + 4.2 * math.cos(math.tau * i / 16), cy + 4.2 * math.sin(math.tau * i / 16)) for i in range(17)]
    parts = line(points, light, 0.45)
    parts += line([(cx, cy - 4.2), (cx, cy + 4.2)], light, 0.4) + line([(cx - 4.2, cy), (cx + 4.2, cy)], light, 0.4)
    parts.append(ball(SWITCH_AT, 1.3, 1.3, material="Ice", colour=PALETTE["Ice"][2], seam=False))
    return parts


def switch_other() -> list[Part]:
    """Any other run's rune: rooms one after another, three squares up a stair (light, `LIGHTS`)."""
    cx, cy = SWITCH_AT
    light = PALETTE["Spark"][1]
    parts: list[Part] = []
    for dx, dy in ((-3.0, 3.0), (0.0, 0.0), (3.0, -3.0)):
        x, y, h = cx + dx, cy + dy, 1.4
        parts += line([(x - h, y - h), (x + h, y - h), (x + h, y + h), (x - h, y + h), (x - h, y - h)], light, 0.4)
    return parts


# --- the Runekeeper -----------------------------------------------------------------------------
# A bent old staff planted in the landing (hub awakening HA2, docs/milestones/hub-awakening.md, "The
# Runekeeper"): a knotted shaft carved with the island's runes, its crook curled round a disc of
# stone carved with its larger rune (its ember), small heavy-lidded eyes in a burl under grey
# brows. Asleep it smoulders (its rune a dim ember breathing, its eyes half shut); each pulse lights
# its rune hotter, a step more of the runes down its shaft and opens its eyes a step; awake, its
# runes glow and it blinks and lifts its brows. Its levels: 0 smoulder, 1 stirred, 2 roused, 3 awake.

KEEPER_W, KEEPER_H = 32, 56
# The shaft from its foot up to where the crook leaves it, swaying a little as old wood grows.
KEEPER_SHAFT: list[Point] = [(16.0, 53.4), (16.7, 47.0), (15.7, 40.6), (16.5, 34.4), (15.5, 28.6), (15.4, 23.0), (14.4, 17.4)]
# The crook: round its disc from the shaft's top, over and down its right, curling in to touch it.
KEEPER_DISC: Point = (19.4, 11.2)
KEEPER_DISC_R = 3.7
KEEPER_CROOK_R = 5.3
# Knots on the shaft (centre, size): the bark gathered where a branch was.
KEEPER_KNOTS: list[tuple[float, float, float]] = [(17.6, 44.0, 0.9), (14.6, 37.4, 0.8), (17.4, 31.6, 0.8)]
# The runes carved down the shaft, from the foot up (where, glyph): stirred lights two, roused four,
# awake all six.
KEEPER_RUNES: list[tuple[Point, int]] = [((16.2, 50.4), 0), ((16.5, 46.0), 1), ((16.0, 41.8), 2), ((16.1, 37.6), 3), ((16.3, 33.4), 4), ((15.9, 29.4), 5)]
KEEPER_LIT_RUNES = (0, 2, 4, 6)
# The small glyphs, strokes from their centre (world units); the island's own runes' kind of marks.
KEEPER_GLYPHS: list[list[list[Point]]] = [
    [[(0.0, -0.9), (0.0, 0.9)], [(-0.7, -0.2), (0.0, 0.4), (0.7, -0.2)]],
    [[(-0.6, -0.9), (0.6, 0.0), (-0.6, 0.9)]],
    [[(-0.7, -0.8), (0.7, -0.8)], [(0.0, -0.8), (0.0, 0.9)]],
    [[(-0.7, 0.9), (0.0, -0.9), (0.7, 0.9)]],
    [[(0.0, -0.9), (0.0, 0.9)], [(-0.7, 0.0), (0.7, 0.0)]],
    [[(-0.7, -0.9), (0.7, -0.9), (-0.7, 0.9), (0.7, 0.9)]],
]
# Its own larger rune, on the disc: a stem through a crown and a hook (its ember).
KEEPER_RUNE: list[list[Point]] = [
    [(0.0, -2.5), (0.0, 2.5)],
    [(-1.9, -1.1), (0.0, 0.3), (1.9, -1.1)],
    [(-1.6, 2.2), (0.0, 1.2), (1.6, 2.2)],
]
# The face: a burl on the shaft, the eyes in it (left, right), the brows over them.
KEEPER_BURL: Point = (15.4, 24.4)
KEEPER_EYES: list[float] = [13.2, 17.6]
KEEPER_EYE_Y = 24.6
# An eye's openness: 0 shut, 1 heavy (asleep), 2 half, 3 most, 4 open; a level's own, and how
# lit the whites are (asleep they are dim).
KEEPER_OPEN = (1, 2, 3, 4)
# Where a waking burst's sparks leave the crook, and their way a frame (world units).
KEEPER_SPARKS: list[tuple[Point, Point]] = [((18.6, 5.4), (-1.5, -1.2)), ((23.6, 7.6), (1.4, -1.0)), ((14.4, 10.0), (-1.6, -0.2)), ((24.6, 13.2), (1.3, 0.4))]
# The ember's two shades a level breathes between (its rune's lines); a flare burns them white.
KEEPER_EMBER: list[tuple[str, str]] = [
    (PALETTE["Fire"][0], PALETTE["Fire"][1]),
    (PALETTE["Fire"][2], PALETTE["Spark"][1]),
    (PALETTE["Spark"][1], PALETTE["Spark"][2]),
    (PALETTE["Spark"][2], PALETTE["Bone"][2]),
]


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

    return Part(test, **kw)  # type: ignore[arg-type]


def _crook_points() -> list[Point]:
    """The crook's line: from the shaft's top round the disc (over its top, down its right side),
    then in toward the disc, its tip resting on it."""
    cx, cy = KEEPER_DISC
    points: list[Point] = [KEEPER_SHAFT[-1]]
    for i in range(29):
        a = math.radians(150.0 + i * 7.5)
        r = KEEPER_CROOK_R - max(0, i - 22) * 0.22
        points.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return points


def _glyph(strokes: list[list[Point]], at: Point, colour: str, scale: float = 1.0, r: float = 0.3) -> list[Part]:
    parts: list[Part] = []
    for stroke in strokes:
        parts += line([(at[0] + x * scale, at[1] + y * scale) for x, y in stroke], colour, r)
    return parts


def _keeper_eye(x: float, openness: int, white: str) -> list[Part]:
    """One eye: a white under a bark lid that hides `openness` of it (0 shut: the lid's line only)."""
    y = KEEPER_EYE_Y
    parts: list[Part] = [ball((x, y), 1.75, 1.45, colour=OUTLINE, seam=False)]
    if openness == 0:
        parts.append(rod((x - 1.3, y + 0.3), (x + 1.3, y + 0.3), 0.35, colour=PALETTE["Wood"][0], seam=False))
        return parts
    parts.append(ball((x, y + 0.1), 1.35, 1.1, colour=white, seam=False))
    # The pupil, round, a catchlight in it, looking a little down as a sleepy old thing does.
    parts.append(ball((x, y + 0.45), 0.75, 0.75, colour=OUTLINE, seam=False))
    parts.append(box(x - 0.5, y - 0.05, x, y + 0.45, bevel=0.0, colour=white, seam=False))
    # The lid: bark down to how shut the eye is, its edge a dark line.
    edge = y + 1.25 - openness * 0.6
    lid = ball((x, y), 1.5, 1.25, colour=PALETTE["Wood"][2], seam=False)
    parts.append(Part(lambda px, py: lid.test(px, py) if py <= edge else None, colour=PALETTE["Wood"][2], seam=False))
    parts.append(rod((x - 1.3, edge), (x + 1.3, edge), 0.3, colour=PALETTE["Wood"][0], seam=False))
    return parts


def _keeper_brows(lift: float) -> list[Part]:
    """Its grey brows: bushy, drooping at the outer ends; `lift` raises them."""
    parts: list[Part] = []
    for x, side in zip(KEEPER_EYES, (-1.0, 1.0)):
        inner = (x - side * 0.9, KEEPER_EYE_Y - 2.4 - lift)
        peak = (x + side * 0.6, KEEPER_EYE_Y - 2.7 - lift)
        outer = (x + side * 2.1, KEEPER_EYE_Y - 1.3 - lift * 0.5)
        parts.append(spine([inner, peak, outer], 0.75, 0.4, material="Bone", colour=PALETTE["Bone"][0], seam=True))
        parts.append(rod((inner[0], inner[1] - 0.3), (peak[0], peak[1] - 0.3), 0.3, colour=PALETTE["Bone"][1], seam=False))
    return parts


def keeper(level: int, ember: int = 0, openness: int | None = None, lit_runes: int | None = None, flare: int = 0,
           lift: float = 0.0, sparks: int = -1) -> list[Part]:
    """The Runekeeper at `level` (0 smoulder to 3 awake). `ember` picks the shade its rune breathes
    at (0 or 1); `openness` and `lit_runes` override the level's eyes and its shaft's lit runes;
    `flare` 1-2: the newest runes flaring (a pulse), the ember's core white-hot; `lift` raises its
    brows; `sparks` 0-3: the sparks a waking burst throws off (frame by frame)."""
    eyes = KEEPER_OPEN[level] if openness is None else openness
    lit = KEEPER_LIT_RUNES[level] if lit_runes is None else lit_runes
    wood = dict(material="Wood", surface="grain")
    parts: list[Part] = []
    # Roots gripping the landing's rock, and two stones they hold.
    parts.append(ball((10.6, 53.9), 2.0, 1.25, lean=0.8, surface="pores", seed=71, **STONE))  # type: ignore[arg-type]
    parts.append(ball((22.0, 54.0), 1.6, 1.1, lean=0.8, surface="pores", seed=72, **STONE))  # type: ignore[arg-type]
    for end, mid in (((9.0, 54.6), (12.6, 53.0)), ((23.4, 54.7), (20.0, 53.4)), ((13.6, 54.8), (14.8, 54.0)), ((19.2, 54.8), (17.8, 54.1))):
        parts.append(spine([(16.0, 52.2), mid, end], 1.1, 0.5, seed=73, **wood))  # type: ignore[arg-type]
    # The shaft, thick at its foot, and its knots.
    parts.append(spine(KEEPER_SHAFT, 2.3, 1.7, seed=74, **wood))  # type: ignore[arg-type]
    for i, (x, y, r) in enumerate(KEEPER_KNOTS):
        parts.append(ball((x, y), r * 1.3, r, lean=0.9, seed=75 + i, **wood))  # type: ignore[arg-type]
    # The crook, curled round its disc of stone.
    parts.append(spine(_crook_points(), 1.7, 1.15, seed=78, **wood))  # type: ignore[arg-type]
    parts.append(ball(KEEPER_DISC, KEEPER_DISC_R, KEEPER_DISC_R, lean=0.5, surface="worn", seed=79, **STONE))  # type: ignore[arg-type]
    parts.append(ring(KEEPER_DISC, KEEPER_DISC_R, KEEPER_DISC_R - 0.6, material="Stone", raised=True, seam=False))
    # Its rune: carved dark, lit as the level's ember; at a flare its stem burns white.
    dim, bright = KEEPER_EMBER[level]
    shade = bright if ember else dim
    parts += _glyph(KEEPER_RUNE, KEEPER_DISC, shade, r=0.42)
    if flare:
        parts += line([(KEEPER_DISC[0], KEEPER_DISC[1] - 2.0), (KEEPER_DISC[0], KEEPER_DISC[1] + 2.0)], PALETTE["Bone"][2], 0.42)
        if flare > 1:
            parts += _glyph(KEEPER_RUNE[1:], KEEPER_DISC, PALETTE["Bone"][2], r=0.42)
    # The face's burl, its eyes and brows.
    parts.append(ball(KEEPER_BURL, 4.6, 3.9, lean=0.85, seed=80, **wood))  # type: ignore[arg-type]
    white = (PALETTE["Bone"][0], PALETTE["Bone"][1], PALETTE["Bone"][2], PALETTE["Bone"][2], PALETTE["Bone"][2])[eyes]
    for x in KEEPER_EYES:
        parts += _keeper_eye(x, eyes, white)
    parts += _keeper_brows(lift)
    # The runes down the shaft: carved dark, the lit ones Ice; the newest flare white then Ice light.
    for i, (at, glyph) in enumerate(KEEPER_RUNES):
        colour = PALETTE["Wood"][0]
        if i < lit:
            newest = flare and i >= KEEPER_LIT_RUNES[max(0, level - 1)]
            colour = (PALETTE["Bone"][2] if flare > 1 else PALETTE["Ice"][2]) if newest else PALETTE["Ice"][1]
        parts += _glyph(KEEPER_GLYPHS[glyph], at, colour, 0.9, 0.3)
    # A waking burst's sparks, flung out of the crook and falling, cooling a shade a frame.
    if sparks >= 0:
        t = float(sparks + 1)
        colour = (PALETTE["Bone"][2], PALETTE["Spark"][2], PALETTE["Spark"][1], PALETTE["Fire"][2])[sparks]
        for (sx, sy), (vx, vy) in KEEPER_SPARKS:
            x, y = sx + vx * t, sy + vy * t + 0.3 * t * t
            parts.append(box(x - 0.5, y - 0.5, x + 0.5, y + 0.5, bevel=0.0, colour=colour, seam=False))
    return parts


# A level at rest, a loop of eight (ember, how much more shut its eyes are, brows' lift): its rune
# breathes in slowly between its two shades and out, and once a round its eyes sink a step and its
# brows settle, as an old thing dozing; it starts and ends where a pulse leaves it.
KEEPER_REST: list[tuple[int, int, float]] = [
    (0, 0, 0.0), (0, 0, 0.0), (1, 0, 0.0), (1, 0, 0.0), (1, 0, 0.0), (0, 0, 0.0), (0, 1, -0.25), (0, 0, 0.0),
]


def _keeper_rest(level: int) -> Callable[[int], list[Part]]:
    """A level at rest (`KEEPER_REST`)."""

    def frame(i: int) -> list[Part]:
        ember, sink, lift = KEEPER_REST[i]
        return keeper(level, ember, openness=max(0, KEEPER_OPEN[level] - sink), lift=lift)

    return frame


def _keeper_pulse(level: int) -> Callable[[int], list[Part]]:
    """A pulse into `level` (1-2): from the level below at rest, its rune flaring and the next runes
    down its shaft lighting over three frames while its eyes open a step, to the level at rest."""
    below = level - 1
    frames = [
        lambda: keeper(below, 0),
        lambda: keeper(level, 1, openness=KEEPER_OPEN[below], lit_runes=KEEPER_LIT_RUNES[below] + 1, flare=1),
        lambda: keeper(level, 1, flare=2),
        lambda: keeper(level, 1, flare=1),
        lambda: keeper(level, 0),
    ]
    return lambda frame: frames[frame]()


def _keeper_wake(frame: int) -> list[Part]:
    """The third pulse: its rune and every rune down its shaft flare white-hot, sparks fly from the
    crook, its eyes open wide and its brows go up, then it settles awake."""
    frames = [
        lambda: keeper(2, 0),
        lambda: keeper(3, 1, openness=3, lit_runes=5, flare=2, lift=0.5, sparks=0),
        lambda: keeper(3, 1, flare=2, lift=1.0, sparks=1),
        lambda: keeper(3, 1, flare=2, lift=1.0, sparks=2),
        lambda: keeper(3, 1, flare=1, lift=1.0, sparks=3),
        lambda: keeper(3, 1, lift=0.5),
        lambda: keeper(3, 0),
    ]
    return frames[frame]()


# Awake: its rune breathing, a lift of its brows as if about to speak, and a blink (open, half,
# shut, half), a step a frame; it starts where the third pulse settles.
KEEPER_AWAKE: list[tuple[int, int, float]] = [
    (0, 4, 0.0), (0, 4, 0.0), (1, 4, 0.0), (1, 4, 0.0), (1, 4, 0.5), (1, 4, 1.0),
    (0, 4, 1.0), (0, 4, 0.5), (0, 4, 0.0), (0, 2, 0.0), (0, 0, 0.0), (0, 2, 0.0),
]


def _keeper_awake(frame: int) -> list[Part]:
    ember, openness, lift = KEEPER_AWAKE[frame]
    return keeper(3, ember, openness=openness, lift=lift)


# Talking (hub awakening HA-N: while a seat's speech box is open on it, in place of its body's frames):
# eyes open, its rune brightening and dimming as it speaks and its brows working up and down, a step a
# frame; it starts on its first awake frame and its last leads back to its first, so it loops.
KEEPER_TALK: list[tuple[int, int, float]] = [
    (0, 4, 0.0), (1, 4, 0.5), (1, 4, 1.0), (1, 4, 0.5), (1, 4, 0.0), (0, 4, 0.5), (0, 4, 1.0), (0, 4, 0.5),
]


def _keeper_talk(frame: int) -> list[Part]:
    ember, openness, lift = KEEPER_TALK[frame]
    return keeper(3, ember, openness=openness, lift=lift)


def keeper_frame(state: str, frame: int) -> list[list[str | None]]:
    """Frame `frame` of the look of `state` (or "talk", its talking frames), drawn (its pixels), for
    the tests."""
    look = next(f for s, f, _count in KEEPER_LOOKS + [KEEPER_TALK_LOOK] if s == state)
    return sr.draw(look(frame), KEEPER_W, KEEPER_H).pixels


# Its looks by state: (state, its frames, how many).
KEEPER_LOOKS: list[tuple[str, Callable[[int], list[Part]], int]] = [
    ("smoulder", _keeper_rest(0), len(KEEPER_REST)),
    ("pulse_1", _keeper_pulse(1), 5),
    ("stirred", _keeper_rest(1), len(KEEPER_REST)),
    ("pulse_2", _keeper_pulse(2), 5),
    ("roused", _keeper_rest(2), len(KEEPER_REST)),
    ("pulse_3", _keeper_wake, 7),
    ("awake", _keeper_awake, len(KEEPER_AWAKE)),
]
# Its talking frames, a strip of the awake look's own (`PropStateLook.talk`), apart from its states.
KEEPER_TALK_LOOK: tuple[str, Callable[[int], list[Part]], int] = ("talk", _keeper_talk, len(KEEPER_TALK))


# --- the files ----------------------------------------------------------------------------------


def _one(parts: Callable[[], list[Part]], w: int, h: int) -> Callable[[], Canvas]:
    return lambda: sr.draw(parts(), w, h)


def _strip(frame: Callable[[int], list[Part]], count: int, w: int, h: int) -> Callable[[], Canvas]:
    return lambda: sr.strip([frame(i) for i in range(count)], w, h)


def _light_strip(frame: Callable[[int], list[Part]], count: int, w: int, h: int) -> Callable[[], Canvas]:
    """A strip of light (`LIGHTS`): its frames drawn with no outline of their own."""
    def draw() -> Canvas:
        out = Canvas(w * sr.DETAIL * count, h * sr.DETAIL)
        for i in range(count):
            out.blit(sr.draw(frame(i), w, h, outline=False), i * w * sr.DETAIL, 0)
        return out
    return draw


def _mask(w: int, h: int, points: list[tuple[int, int]]) -> Callable[[], Canvas]:
    return lambda: mask_canvas(w, h, points)


def _circle_files() -> dict[Path, Callable[[], Canvas]]:
    """The great rune circle's looks (tools/rune_circle_art.py draws them)."""
    c = PROPS / "rune_circle"
    return {
        c / "carving@2x.png": circle.carving,
        c / "glyphs@2x.png": circle.glyphs,
        c / "runes@2x.png": circle.runes,
        c / "disc@2x.png": circle.disc,
        c / "wake_glyphs@2x.png": circle.wake_glyphs,
        c / "wake_runes@2x.png": circle.wake_runes,
        c / "wake_disc@2x.png": circle.wake_disc,
        c / "flare@2x.png": circle.flare,
        c / "flare_dim@2x.png": circle.flare_dim,
        c / "rise_motes.svg": _mask(circle.WORLD, circle.WORLD, circle.mote_points()),
    }


# Looks that are light, not things: flat colours laid over a prop's own art, with no outline of
# their own (the rune circle's lit runes, its disc and its flares).
LIGHTS = {PROPS / "rune_circle" / name for name in (
    "glyphs@2x.png", "runes@2x.png", "disc@2x.png", "wake_glyphs@2x.png", "wake_runes@2x.png", "wake_disc@2x.png",
    "flare@2x.png", "flare_dim@2x.png")} | {PROPS / name for name in (
    "fountain/ripples@2x.svg", "arc_lodestone/veins@2x.svg", "arc_lodestone/crackle@2x.svg", "armory_stand/runes@2x.svg",
    "run_switch/world@2x.svg", "run_switch/other@2x.svg")}


def files() -> dict[Path, Callable[[], Canvas]]:
    p = PROPS
    return {
        p / "armory_stand/idle@2x.svg": _one(stand_idle, 32, 32),
        p / "armory_stand/runes@2x.svg": _light_strip(lambda _frame: stand_runes(), 1, 32, 32),
        **_circle_files(),
        p / "run_switch/stone@2x.svg": _one(switch_stone, 24, 32),
        p / "run_switch/world@2x.svg": _light_strip(lambda _frame: switch_world(), 1, 24, 32),
        p / "run_switch/other@2x.svg": _light_strip(lambda _frame: switch_other(), 1, 24, 32),
        p / "arc_lodestone/idle@2x.svg": _one(lodestone_idle, 24, 32),
        p / "arc_lodestone/charged@2x.svg": _one(lodestone_charged, 24, 32),
        p / "arc_lodestone/spent@2x.svg": _one(lodestone_spent, 24, 32),
        p / "arc_lodestone/veins@2x.svg": _light_strip(lambda _frame: lodestone_veins(), 1, 24, 32),
        p / "arc_lodestone/crackle@2x.svg": _light_strip(lodestone_crackle, CRACKLE_FRAMES, 24, 32),
        p / "arc_lodestone/idle_motes.svg": _mask(24, 32, LODESTONE_MASK),
        p / "arc_lodestone/charged_motes.svg": _mask(24, 32, LODESTONE_MASK),
        p / "burial_jar/idle@2x.svg": _one(jar_idle, 24, 24),
        p / "burial_jar/shattered@2x.svg": _strip(jar_shattering, SHATTER_FRAMES, 24, 24),
        p / "cracked_pillar/intact@2x.svg": _one(pillar_intact, 24, 48),
        p / "cracked_pillar/cracked@2x.svg": _strip(pillar_cracking, CRACK_FRAMES, 24, 48),
        p / "cracked_pillar/rubble@2x.svg": _strip(pillar_collapsing, COLLAPSE_FRAMES, 24, 48),
        p / "crate/idle@2x.svg": _one(crate_idle, 24, 24),
        p / "crate/cracked@2x.svg": _one(crate_cracked, 24, 24),
        p / "crate/broken@2x.svg": _strip(crate_breaking, BREAK_FRAMES, 24, 24),
        p / "crypt_pillar/intact@2x.svg": _one(crypt_intact, 48, 64),
        p / "crypt_pillar/cracking@2x.png": _strip(crypt_cracking, 6, 48, 64),
        p / "crypt_pillar/splitting@2x.png": _strip(crypt_splitting, 7, 48, 64),
        p / "crypt_pillar/collapsing@2x.png": _strip(crypt_collapsing, 9, 48, 64),
        p / "dust_heap/heap@2x.svg": _one(heap_heap, HEAP_W, HEAP_H),
        p / "dust_heap/heap_embers@2x.svg": _one(heap_embers, HEAP_W, HEAP_H),
        p / "dust_heap/scattered@2x.svg": _one(heap_scattered, 32, 16),
        p / "dust_heap/burnt@2x.svg": _one(heap_burnt, 32, 16),
        p / "dust_heap/puff@2x.svg": _strip(heap_puff, PUFF_FRAMES, PUFF_W, PUFF_H),
        p / "exploding_barrel/idle@2x.svg": _one(barrel_idle, 24, 32),
        p / "exploding_barrel/fusing@2x.svg": _one(barrel_fusing, 24, 32),
        p / "exploding_barrel/broken@2x.svg": _strip(barrel_bursting, BURST_FRAMES, 24, 32),
        p / "exploding_barrel/spark@2x.svg": _strip(barrel_spark, SPARK_FRAMES, 24, 32),
        p / "exploding_barrel/idle_motes.svg": _mask(24, 32, BARREL_MASK),
        p / "fire_pit/unlit@2x.svg": _one(pit_unlit, 24, 24),
        p / "fire_pit/lit@2x.svg": _one(pit_lit, 24, 24),
        p / "fire_pit/flames@2x.svg": _strip(_flame, FLAME_FRAMES, 24, 24),
        p / "fountain/still@2x.svg": _one(fountain_still, 32, 32),
        p / "fountain/welling@2x.svg": _one(fountain_welling, 32, 32),
        p / "fountain/spout@2x.svg": _strip(fountain_spout, WATER_FRAMES, 32, 32),
        p / "fountain/ripples@2x.svg": _light_strip(fountain_ripples, WATER_FRAMES, 32, 32),
        p / "fountain/still_motes.svg": _mask(32, 32, FOUNTAIN_STILL_MASK),
        p / "fountain/welling_motes.svg": _mask(32, 32, FOUNTAIN_WELLING_MASK),
        **{p / f"runekeeper/{state}@2x.png": _strip(frame, count, KEEPER_W, KEEPER_H) for state, frame, count in KEEPER_LOOKS + [KEEPER_TALK_LOOK]},
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("names", nargs="*", help="only these (a prop's folder name)")
    args = parser.parse_args(argv)
    every = files()
    known = {path.parent.name for path in every}
    unknown = [n for n in args.names if n not in known]
    if unknown:
        parser.error(f"no such prop: {', '.join(unknown)}")
    status = 0
    for path, draw in every.items():
        if args.names and path.parent.name not in args.names:
            continue
        picture = draw()
        data = picture.png() if path.suffix == ".png" else picture.svg().encode("utf-8")
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/prop_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
