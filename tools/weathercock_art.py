#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Lightning Rod's art (content/bosses/lightning_rod/), drawn at 2x detail by tools/sprite_rules.py: a
copper weathercock on a twisted lightning rod, in the loose parts its rig moves (docs/milestones/
boss-lightning-rod.md, "How it looks"): the shaft, the snapped earth wire, the body, the neck, the head, the
lower beak, the lit throat, the wing, one great tail feather, the small tail, its eyes and its brows; and its
intro portrait.

    tools/weathercock_art.py            # writes every file
    tools/weathercock_art.py --check    # fails when a file differs from what the rules draw

Metal is told from wood by its light alone, inside the palette's three shades a material: a hard light band, a
core shadow that goes down to the outline's ink, and a thin edge of light thrown back from below (`metal`).
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Hit, Part, ball, box, box_round, moved, poly, rod, unit  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROD = sr.ROOT / "content/bosses/lightning_rod"
Point = tuple[float, float]
Knot = tuple[float, float, float]
# What a surface adds to the light at a point: (along, across -1 to 1, half its width there) -> light.
Marks = Callable[[float, float, float], float]

COPPER = "Fire"
GREEN = "Water"
BRASS = "Spark"
IRON = "Stone"
LEATHER = "Wood"

# A facing that gives each shade of a material (sprite_rules.shade_of): the light is worked out here.
FACING = (unit(1.0, 1.0, 0.1), (0.0, 0.0, 1.0), unit(-0.7, -0.8, 0.5))
# The light under which metal is light, base, shadow; under the last it is ink.
LIGHT, BASE, SHADOW = 0.70, 0.34, 0.05


# How much a storm that stands on its left adds there and takes away on its right.
STORM = 0.34


# --- metal --------------------------------------------------------------------------------------


def _shade(level: float) -> int:
    return 2 if level > LIGHT else 1 if level > BASE else 0 if level > SHADOW else -1


def metal(level: Callable[[float, float], float | None], held: sr.Box, material: str, seam: bool = True) -> list[Part]:
    """A shape of metal: `level` says how lit a point is (None: outside). Two parts: its three shades, and its
    core shadow in the outline's ink."""
    asked = functools.cache(level)

    def shaded(x: float, y: float) -> Hit | None:
        found = asked(x, y)
        return None if found is None else Hit(FACING[max(0, _shade(found))], 0.0, 0.0)

    def ink(x: float, y: float) -> Hit | None:
        found = asked(x, y)
        return Hit(FACING[0], 0.0, 0.0) if found is not None and _shade(found) < 0 else None

    return [Part(shaded, material, seam=seam, box=held), Part(ink, colour=OUTLINE, seam=False, box=held)]


def spline(points: list[tuple[float, ...]], steps: int = 6) -> list[tuple[float, ...]]:
    """A smooth line through `points` (Catmull-Rom), every number of a point eased alike."""
    out: list[tuple[float, ...]] = []
    for i in range(len(points) - 1):
        a, b, c, d = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - w) * t * t + (3 * q - p - 3 * r + w) * t**3) for p, q, r, w in zip(a, b, c, d)))
    out.append(points[-1])
    return out


def tube(knots: list[Knot], material: str, marks: Marks | None = None, flat: float = 1.0, seam: bool = True) -> list[Part]:
    """A bent, tapering tube of metal through `knots` (x, y, half its width); `flat` below 1: a sheet, less round."""
    legs = []
    gone = 0.0
    for a, b in zip(knots, knots[1:]):
        long = math.hypot(b[0] - a[0], b[1] - a[1]) or 1e-9
        legs.append((a, b, long, gone))
        gone += long

    def level(x: float, y: float) -> float | None:
        best = None
        for a, b, long, before in legs:
            ux, uy = (b[0] - a[0]) / long, (b[1] - a[1]) / long
            t = min(1.0, max(0.0, ((x - a[0]) * ux + (y - a[1]) * uy) / long))
            wide = a[2] + (b[2] - a[2]) * t
            dx, dy = x - a[0] - (b[0] - a[0]) * t, y - a[1] - (b[1] - a[1]) * t
            far = math.hypot(dx, dy) / max(wide, 1e-6)
            if far <= 1.0 and (best is None or far < best[0]):
                best = (far, dx / max(wide, 1e-6), dy / max(wide, 1e-6), before + t * long, -dx * uy + dy * ux, wide)
        if best is None:
            return None
        far, nx, ny, along, side, wide = best
        across = math.copysign(far, side)
        lit = sr.lit((nx * flat, ny * flat, math.sqrt(max(0.0, 1.0 - (far * flat) ** 2))))
        if marks is not None:
            lit += marks(along, across, wide)
        return _thrown_back(lit - STORM * nx, far, nx, ny)

    return metal(level, box_round([(x, y) for x, y, _ in knots], max(r for _, _, r in knots)), material, seam)


def _thrown_back(lit: float, far: float, nx: float, ny: float) -> float:
    """The edge turned to the bottom right takes a thin line of light back from below."""
    return max(lit, 0.2) if far > 0.84 and nx + ny > 0.5 else lit


def shell(points: list[Point], deep: float, material: str, marks: Callable[[float, float], float] | None = None, seam: bool = True) -> list[Part]:
    """A beaten hollow shape inside `points`, round for `deep` in from its edge."""
    inside = poly(points, bevel=0.0)
    legs = [(points[i], points[(i + 1) % len(points)]) for i in range(len(points))]

    def level(x: float, y: float) -> float | None:
        if inside.test(x, y) is None:
            return None
        # Every edge near pulls the facing its way, so no ridge runs where two are as near.
        pull_x = pull_y = weight = 0.0
        nearest = 1e9
        for a, b in legs:
            dx, dy = b[0] - a[0], b[1] - a[1]
            t = min(1.0, max(0.0, ((x - a[0]) * dx + (y - a[1]) * dy) / ((dx * dx + dy * dy) or 1e-9)))
            cx, cy = a[0] + dx * t - x, a[1] + dy * t - y
            d = math.hypot(cx, cy) or 1e-6
            w = math.hypot(dx, dy) / d**3
            pull_x, pull_y, weight = pull_x + cx / d * w, pull_y + cy / d * w, weight + w
            nearest = min(nearest, d)
        far = 1.0 - min(1.0, nearest / deep)
        nx, ny = pull_x / weight * far, pull_y / weight * far
        lit = sr.lit(unit(nx, ny, math.sqrt(max(0.02, 1.0 - far * far))))
        if marks is not None:
            lit += marks(x, y)
        return _thrown_back(lit - STORM * nx, 1.0 - min(1.0, nearest / 1.4) * 0.4, nx * 2.0, ny * 2.0)

    return metal(level, box_round(points), material, seam)


def scales(size: float, wide: float) -> Marks:
    """Feathers beaten into a round neck: rows of rounded tongues, each dark under its lip and lit on it."""

    def marks(along: float, across: float, half: float) -> float:
        # Round the neck: a tongue at its side is narrower.
        round_it = math.asin(max(-1.0, min(1.0, across))) * half
        row = along / size
        place = round_it / wide + 0.5 * (math.floor(row) % 2)
        fx = place - math.floor(place) - 0.5
        fy = row - math.floor(row)
        lip = fy - 1.7 * fx * fx
        return -0.62 if 0.0 <= lip < 0.17 else 0.20 - 0.42 * fy

    return marks


def blade(rib: float = 1.0) -> Marks:
    """A tail feather of sheet copper: a rib down its middle, its vane cut in slanting barbs."""

    def marks(along: float, across: float, half: float) -> float:
        off = abs(across) * half
        if off < 0.34 * rib:
            return 0.45
        if off < 0.8 * rib and across > 0.0:
            return -0.5
        barb = (along - off * 1.3) / 2.4
        return -0.45 if (barb - math.floor(barb)) < 0.28 and abs(across) < 0.8 else 0.22 if across < 0.0 else -0.08

    return marks


def twist(size: float) -> Marks:
    """A square bar twisted: slanting bands, lit on one face, dark on the next."""

    def marks(along: float, across: float, half: float) -> float:
        band = (along + across * half * 1.1) / size
        return 0.34 - 0.86 * (band - math.floor(band))

    return marks


def beaten(seed: int, size: float = 3.4) -> Callable[[float, float], float]:
    """Hammer marks: small flats, each tipped its own way."""

    def marks(x: float, y: float) -> float:
        gx, gy = math.floor(x / size), math.floor(y / size)
        best, tipped = 1e9, 0.0
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                cx = (gx + i + 0.2 + 0.6 * (sr._hash(gx + i, gy + j, seed) % 97) / 97.0) * size
                cy = (gy + j + 0.2 + 0.6 * (sr._hash(gx + i, gy + j, seed + 1) % 97) / 97.0) * size
                d = (x - cx) ** 2 + (y - cy) ** 2
                if d < best:
                    best, tipped = d, -0.10 * ((x - cx) + (y - cy)) / size + 0.16 * ((sr._hash(gx + i, gy + j, seed + 2) % 97) / 97.0 - 0.5)
        return tipped

    return marks


def clamp(a: Point, b: Point, r: float) -> list[Part]:
    return tube([(*a, r), (*b, r)], IRON)


# --- the shaft ----------------------------------------------------------------------------------

# Upright, its foot at the bottom's middle; the rig leans it. It is a wizard's staff first: whole, long (half of
# all there is) and no thicker than a hand can close round; the bird is that staff's head.
SHAFT_SIZE = (28, 104)
SHAFT_FOOT = (14.0, 102.0)
SHAFT_TOP = (14.0, 20.0)


def shaft() -> list[Part]:
    """The twisted copper staff (28x104): an iron point, a leather grip where a hand held it, and the clamps that
    held it to the roof."""
    x = SHAFT_FOOT[0]
    parts = tube([(x, 102.0, 0.4), (x - 0.3, 94.0, 3.6), (x - 0.3, 89.0, 4.3)], IRON)
    parts += tube([(x - 0.3, 90.0, 4.1), (x - 0.6, 74.0, 4.3), (x + 0.4, 50.0, 4.6), (x + 0.4, 30.0, 5.0), (x, 8.0, 6.6)], COPPER, twist(5.0))
    wraps: Marks = lambda along, across, half: -0.5 if (along + across * half * 0.6) / 2.8 % 1.0 < 0.26 else 0.05
    parts += tube([(x - 0.2, 66.0, 5.2), (x + 0.2, 55.0, 5.6), (x + 0.4, 44.0, 5.4)], LEATHER, wraps)
    # An end of the grip come loose.
    parts += [poly([(x + 4.2, 60.0), (x + 7.4, 62.0), (x + 8.4, 67.0), (x + 6.8, 72.0), (x + 6.0, 67.0), (x + 3.8, 64.0)], bevel=0.7, material=LEATHER)]
    parts += clamp((x - 5.4, 89.4), (x + 4.8, 90.4), 1.4)
    parts += clamp((x - 5.8, 67.6), (x + 5.4, 66.8), 1.2) + clamp((x - 5.4, 43.6), (x + 6.2, 42.8), 1.2)
    for y in (25.0, 29.4):
        parts += clamp((x - 7.2, y + 0.8), (x + 7.2, y - 0.8), 1.4)
    return parts + [ball((x - 7.6, 26.0), 1.6, 1.6, material=IRON), ball((x + 7.8, 28.4), 1.6, 1.6, material=IRON)]


WIRE_SIZE = (34, 34)
WIRE_FROM = (4.0, 4.0)


def wire() -> list[Part]:
    """The earth wire, snapped, with the clamp that held it to the ground still on its end (34x34)."""
    line = spline([(4.0, 4.0, 1.1), (13.0, 7.6, 1.1), (15.0, 17.0, 1.05), (17.4, 26.0, 1.0), (24.0, 28.6, 1.0)], 7)
    return tube(line, IRON, lambda along, across, half: -0.35 if along / 1.6 % 1.0 < 0.4 else 0.1) + tube([(23.0, 27.4, 2.2), (30.0, 30.6, 2.4)], IRON) + [rod((30.6, 29.0), (32.4, 28.2), 0.7, material=IRON), rod((30.0, 32.4), (31.6, 33.0), 0.6, material=IRON)]


# --- the bird -----------------------------------------------------------------------------------

# The bird's own measures below are of a bird this much bigger than the one drawn: `drawn_small` asks its shapes
# at every pixel of the smaller picture, so it is as crisp as anything else.
BIRD = 0.84


def drawn_small(parts: list[Part], size: tuple[int, int], outline: bool = True) -> Canvas:
    def small(part: Part) -> Part:
        test, held = part.test, part.box
        part.test = lambda x, y: test(x / BIRD, y / BIRD)
        part.box = tuple(side * BIRD for side in held) if held is not None else None
        return part

    return sr.draw([small(part) for part in parts], *small_size(size), outline=outline)


def small_size(size: tuple[int, int]) -> tuple[int, int]:
    return (math.ceil(size[0] * BIRD), math.ceil(size[1] * BIRD))


BODY_SIZE = (68, 66)
# Where it sits on its shaft; its neck, its wing, its small tail and its great feathers are bound to it.
BODY_SEAT = (36.0, 60.0)
NECK_AT = (23.0, 25.0)
WING_AT = (30.0, 25.0)
TAIL_AT = (52.0, 30.0)


def body() -> list[Part]:
    """Its body (68x66), one proud egg: chest out to the left, the root of its tail to the right, narrowing into
    the socket of its shaft. Rain has run green down it."""
    egg = [tuple(p) for p in spline([(9.0, 20.0), (8.0, 30.0), (13.0, 41.0), (23.0, 50.0), (28.0, 60.0), (43.6, 60.0), (45.0, 50.0), (52.0, 42.0), (60.0, 33.0), (60.4, 25.0), (52.0, 22.0), (43.0, 19.0), (34.0, 12.0), (24.0, 8.0), (14.0, 11.0), (9.0, 20.0)], 5)][:-1]
    hammered = beaten(5)

    def marks(x: float, y: float) -> float:
        # Rows of feathers over the chest, thinning out to hammered plain copper below.
        row = (y * 0.92 + x * 0.36) / 4.4
        place = (x * 0.92 - y * 0.36) / 4.8 + 0.5 * (math.floor(row) % 2)
        fx, fy = place - math.floor(place) - 0.5, row - math.floor(row)
        lip = fy - 1.7 * fx * fx
        feathers = -0.6 if 0.0 <= lip < 0.16 else 0.1 - 0.2 * fy
        # Its far side and its belly are turned from the storm.
        return (feathers if y < 41.0 else 0.0) + hammered(x, y) - 0.5 * max(0.0, (x + 0.5 * y - 44.0) / 24.0)

    parts = shell(egg, 17.0, COPPER, marks)
    for x, top, long, r in ((21.0, 43.0, 7.0, 0.8), (33.0, 41.0, 15.0, 1.1), (35.6, 45.0, 8.0, 0.7), (47.0, 36.0, 9.0, 0.8)):
        parts += tube([(x, top, r), (x + 0.3, top + long * 0.7, r * 0.8), (x + 0.2, top + long, 0.2)], GREEN, seam=False)
    return parts


NECK_SIZE = (46, 52)
# Its root in the body, and where the head sits on it.
NECK_ROOT = (32.0, 38.0)
NECK_TOP = (13.0, 9.0)


def neck() -> list[Part]:
    """Its neck (46x52), leaning to the left, with a cape of beaten feathers that falls over the chest."""
    knots = spline([(13.0, 9.0, 7.6), (16.4, 17.0, 8.8), (23.0, 27.0, 11.0), (31.0, 37.6, 12.6)], 6)
    cape = []
    for i, turn in enumerate((-1.02, 0.86, -0.66, 0.52, -0.3, 0.14)):
        way = math.pi / 2.0 - 0.62 + turn
        root = (31.0 + math.cos(way) * 7.0, 36.0 + math.sin(way) * 6.0)
        tip = (31.0 + math.cos(way) * 16.0, 36.0 + math.sin(way) * 14.8)
        cape += tube([(*root, 4.4), ((root[0] + tip[0]) / 2.0, (root[1] + tip[1]) / 2.0, 4.0), (*tip, 0.8)], COPPER, lambda along, across, half: -0.5 if abs(across) < 0.14 else 0.05, flat=0.8)
    return cape + tube(knots, COPPER, scales(5.2, 5.8))


HEAD_SIZE = (66, 60)
# Its middle; the neck holds it here.
HEAD_AT = (44.0, 36.0)
JAW_AT = (38.0, 40.0)


def head() -> list[Part]:
    """Its head (66x60), looking left: a crown of spikes, a hooked brass beak, the dark inside of its mouth and a
    wattle."""
    x, y = HEAD_AT
    parts: list[Part] = []
    # The comb: the sharpest thing on it, and what the lightning comes to.
    for tip, root, wide in (((-13.0, -22.0), (-6.0, -4.0), 3.0), ((17.0, -22.0), (7.0, -4.0), 3.2), ((-4.0, -31.0), (-2.6, -6.0), 4.2), ((7.6, -33.0), (3.0, -6.0), 4.4)):
        parts += tube([(x + root[0], y + root[1], wide), (x + tip[0], y + tip[1], 0.25)], COPPER, lambda along, across, half: 0.35 if across < 0.0 else -0.5)
    # Its mouth's inside, seen as the lower beak drops.
    parts += [poly([(x - 2.0, y - 2.0), (x - 14.0, y - 1.0), (x - 12.0, y + 4.0), (x - 6.0, y + 9.0), (x + 1.0, y + 8.0)], bevel=0.0, seam=False, colour=PALETTE[COPPER][0])]
    parts += tube([(x - 4.0, y + 8.0, 2.2), (x - 6.0, y + 13.0, 3.4), (x - 5.4, y + 18.4, 2.6), (x - 5.0, y + 20.0, 0.6)], COPPER, lambda along, across, half: -0.12)
    skull = beaten(11, 3.0)
    parts += shell([(x + 9.4 * math.cos(i * math.tau / 28), y + 9.0 * math.sin(i * math.tau / 28)) for i in range(28)], 9.0, COPPER, skull)
    beak = [tuple(p) for p in spline([(x - 5.0, y - 6.6), (x - 16.0, y - 7.6), (x - 28.0, y - 3.4), (x - 35.6, y + 9.0), (x - 26.0, y + 4.0), (x - 14.0, y + 3.2), (x - 5.0, y + 3.6)], 5)]
    parts += shell(beak, 5.4, BRASS)
    parts += [rod((x - 20.0, y - 4.0), (x - 22.6, y - 2.8), 0.6, colour=OUTLINE, seam=False)]
    return parts


JAW_SIZE = (35, 14)
JAW_ROOT = (31.0, 4.0)


def jaw() -> list[Part]:
    """Its lower beak (35x14), hung on its right end."""
    return shell([tuple(p) for p in spline([(32.0, 2.0), (18.0, 2.6), (4.6, 3.6), (9.0, 7.8), (19.0, 10.6), (32.0, 8.8)], 5)], 3.6, BRASS)


THROAT_SIZE = (30, 22)
THROAT_AT = (25.0, 11.0)


def throat() -> list[Part]:
    """The lightning in its throat (30x22), seen between the beaks as it crows: the rig fades it in."""
    x, y = THROAT_AT
    return [ball((x - 9.0, y + 0.6), 10.0, 6.4, colour=PALETTE["Arc"][1]), ball((x - 8.0, y + 0.6), 7.8, 4.4, colour=PALETTE["Arc"][2], seam=False), ball((x - 7.0, y + 0.6), 5.0, 2.6, colour=PALETTE["Bone"][2], seam=False)]


WING_SIZE = (48, 34)
WING_ROOT = (8.0, 10.0)


def wing() -> list[Part]:
    """Its wing folded (48x34), hung on its shoulder's bolt."""
    x, y = WING_ROOT
    parts: list[Part] = []
    for bend, long, r in ((17.0, 25.0, 4.6), (12.4, 31.0, 4.8), (6.6, 36.0, 5.0)):
        line = spline([(x - 1.0, y + bend * 0.3, r * 0.8), (x + long * 0.36, y + bend * 0.42 - 1.0, r), (x + long * 0.74, y + bend * 0.8, r * 0.86), (x + long, y + bend * 1.25 + 2.0, 0.5)], 6)
        parts += tube(line, COPPER, blade(), flat=0.85)
    return parts + shell([(x + 1.0 + 7.4 * math.cos(i * math.tau / 22), y + 1.0 + 7.4 * math.sin(i * math.tau / 22)) for i in range(22)], 7.0, COPPER) + [ball((x + 1.0, y + 1.0), 2.1, 2.1, material=BRASS)]


FEATHER_SIZE = (74, 50)
FEATHER_ROOT = (6.0, 43.0)


def feather(material: str) -> list[Part]:
    """A great tail feather (74x50), arching up from its root and over: one charge. The rig turns it up."""
    line = spline([(6.0, 43.0, 2.4), (18.0, 22.0, 5.8), (37.0, 10.0, 7.4), (56.0, 14.4, 6.4), (69.6, 36.0, 0.5)], 8)
    return tube(line, material, blade(1.5), flat=0.85)


TAIL_SIZE = (44, 40)
TAIL_ROOT = (6.0, 6.0)


def tail() -> list[Part]:
    """The small feathers under its tail (44x40), which never rise."""
    parts = tube(spline([(6.0, 6.0, 2.0), (16.0, 16.0, 4.0), (24.0, 26.0, 3.8), (28.0, 37.0, 0.4)], 7), GREEN, blade(), flat=0.85)
    return parts + tube(spline([(6.0, 5.0, 2.0), (20.0, 8.6, 4.4), (32.0, 17.0, 4.0), (40.0, 30.0, 0.4)], 7), COPPER, blade(), flat=0.85)


# --- its face -----------------------------------------------------------------------------------

# An eye frame and its two eyes' middles: alike, as the bird is seen from both sides.
# They fill the head: its glare is what you see first.
FACE_SIZE = (40, 28)
EYES_AT = (12.2, 27.4)
EYE_AT = 16.0
CALM, ANGRY, WILD, DAZED = range(4)


# How far its lids hang over an eye, at its outer side and by the beak: always slanted, it glares.
LIDS = {CALM: (4.4, 9.0), ANGRY: (4.6, 11.4)}


def _eye(look: tuple[int, int], cx: float, near: bool, mood: int, shut: bool) -> list[Part]:
    cy = EYE_AT
    wide, high = (7.8, 8.6)
    white, shade = PALETTE["Bone"][2], PALETTE["Bone"][0]
    lid = PALETTE[COPPER][1]
    parts: list[Part] = [ball((cx, cy), wide, high, colour=shade), ball((cx - 0.5, cy - 0.5), wide - 0.7, high - 0.7, colour=white, seam=False)]

    def kept(found: list[Part]) -> list[Part]:
        def cut(part: Part) -> Part:
            test = part.test
            part.test = lambda x, y: test(x, y) if ((x - cx) / wide) ** 2 + ((y - cy) / high) ** 2 <= 1.0 else None
            return part

        return [cut(part) for part in found]

    if shut:
        return kept(parts + [ball((cx, cy), wide, high, colour=lid, seam=False), rod((cx - wide + 1.0, cy + 2.0), (cx + wide - 1.0, cy + 2.4), 0.6, colour=OUTLINE, seam=False)])
    if mood == DAZED:
        swirl = [(cx + (0.5 + a * 0.46) * math.cos(a), cy + (0.5 + a * 0.5) * math.sin(a)) for a in (i * 0.5 for i in range(31))]
        return kept(parts + [rod(a, b, 0.55, colour=OUTLINE, seam=False) for a, b in zip(swirl, swirl[1:])])
    size = 2.2 if mood == WILD else 3.1
    px, py = cx + look[0] * (wide - size - 1.4), cy + 1.0 + look[1] * (high - size - 2.4)
    parts.append(ball((px, py), size, size * 1.1, colour=OUTLINE, seam=False))
    parts.append(box(px - size * 0.75, py - size * 0.85, px - size * 0.75 + 1.0, py - size * 0.85 + 1.0, colour=white, seam=False))
    if mood != WILD:
        # Heavy lids: it looks down its beak at you. Angry, they meet over it.
        outer, inner = LIDS[mood]
        left, right = (inner, outer) if near else (outer, inner)
        top = cy - high
        parts.append(poly([(cx - 11.0, -1.0), (cx + 11.0, -1.0), (cx + 11.0, top + right), (cx - 11.0, top + left)], colour=lid, seam=False))
        parts.append(poly([(cx - 11.0, -1.0), (cx + 2.0, -1.0), (cx - 3.0, top + left - 1.6), (cx - 11.0, top + left - 1.6)], colour=PALETTE[COPPER][2], seam=False))
        parts.append(rod((cx - 11.0, top + left), (cx + 11.0, top + right), 0.6, colour=OUTLINE, seam=False))
    return kept(parts)


def _eyes(look: tuple[int, int], mood: int, shut: bool = False) -> list[Part]:
    return _eye(look, EYES_AT[0], False, mood, shut) + _eye(look, EYES_AT[1], True, mood, shut)


def eyes() -> Canvas:
    """Its eyes (a FaceArt sheet): ten columns (nine looks, then the blink), four rows (calm, angry, wild, dazed)."""
    width, height = FACE_SIZE[0] * sr.DETAIL, FACE_SIZE[1] * sr.DETAIL
    sheet = Canvas(width * 10, height * 4)
    for mood in range(4):
        for column in range(10):
            sheet.blit(sr.draw(_eyes((column % 3 - 1, column // 3 - 1), mood, column == 9), *FACE_SIZE), column * width, mood * height)
    return sheet


# A brow's height at its outer and its inner end for each mood (Face.Mood): it lies on its lid.
BROWS = ((7.4, 12.2), (6.4, 13.4), (4.4, 12.6), (4.6, 15.0), (11.0, 6.0))


def _brows(mood: int) -> list[Part]:
    outer, inner = BROWS[mood]
    middle = (outer + inner) / 2.0 - 1.2
    lit: Marks = lambda along, across, half: 0.1
    left = tube([(1.6, outer, 0.6), (9.0, middle, 2.6), (17.4, inner, 2.4)], COPPER, lit)
    return left + tube([(38.4, outer, 0.6), (30.6, middle, 2.6), (22.2, inner, 2.4)], COPPER, lit)


def brows() -> Canvas:
    """Its brows, two beaten strips: a column a mood, one row for every look."""
    width, height = FACE_SIZE[0] * sr.DETAIL, FACE_SIZE[1] * sr.DETAIL
    sheet = Canvas(width * 5, height)
    for mood in range(5):
        sheet.blit(sr.draw(_brows(mood), *FACE_SIZE), mood * width, 0)
    return sheet


# --- its portrait -------------------------------------------------------------------------------

PORTRAIT = 96
# Its face's middle beside its head's, in the bird's own measures.
FACE_FROM_HEAD = (-1.0, -5.0)
# Its great feathers, back to front: each one's turn (radians), its size and what it is made of.
TAIL_UP = ((-1.42, 0.86, GREEN), (-1.18, 0.76, COPPER), (-0.92, 0.6, GREEN))


def _close_up(at: Point, size: float, nod: float, gape: float, mood: int, brow: int) -> tuple[list[Part], list[Part]]:
    """The bird from close by, and its eyes alone: its head's middle at `at`, `size` times the bird's own
    measures, `nod` (radians) turning its beak down, its lower beak dropped by `gape`."""

    def put(shapes: list[Part], hold: Point, there: Point, scale: float = size, turn: float = 0.0) -> list[Part]:
        ox, oy = _turned(hold, scale, turn)
        return [moved(part, there[0] - ox, there[1] - oy, scale, turn) for part in shapes]

    def on_head(point: Point) -> Point:
        ox, oy = _turned((point[0] - HEAD_AT[0], point[1] - HEAD_AT[1]), size, -nod)
        return at[0] + ox, at[1] + oy

    lean = 0.34
    ox, oy = _turned((NECK_ROOT[0] - NECK_TOP[0], NECK_ROOT[1] - NECK_TOP[1]), size, lean)
    chest = (at[0] + ox, at[1] + 2.0 + oy)
    # Its tail stands up behind it, all of it inside the picture.
    root = (76.0, chest[1] + 4.0)
    whole = [part for turn, long, material in TAIL_UP for part in put(feather(material), FEATHER_ROOT, root, long, turn)]
    whole += put(body(), NECK_AT, (chest[0], chest[1] + 4.0), 0.92) + put(neck(), NECK_TOP, (at[0], at[1] + 2.0), size, lean)
    whole += put(jaw(), JAW_ROOT, on_head(JAW_AT), size, -nod - gape)
    if gape > 0.2:
        whole += put(throat(), THROAT_AT, on_head((JAW_AT[0] + 1.0, JAW_AT[1] + 1.0)), size, -nod - gape * 0.5)
    whole += put(head(), HEAD_AT, at, size, -nod)
    middle = on_head((HEAD_AT[0] + FACE_FROM_HEAD[0], HEAD_AT[1] + FACE_FROM_HEAD[1]))
    face = (FACE_SIZE[0] / 2.0, FACE_SIZE[1] / 2.0)
    seen = put(_eyes((-1, 0), mood), face, middle, size / BIRD)
    return whole + seen + put(_brows(brow), face, middle, size / BIRD), seen


def _turned(point: Point, scale: float, turn: float) -> Point:
    cs, sn = math.cos(turn), math.sin(turn)
    return (point[0] * cs - point[1] * sn) * scale, (point[0] * sn + point[1] * cs) * scale


def portrait() -> Canvas:
    """Its intro portrait (three 96x96 frames, BossIntro): still, as a weathercock is; its beak open and
    thunder in its throat; and the eyes that open in the dark."""
    size = PORTRAIT * sr.DETAIL
    still, open_eyes = _close_up((43.0, 45.0), 1.04, 0.0, 0.0, CALM, 0)
    whole = sr.draw(still, PORTRAIT, PORTRAIT)
    sheet = Canvas(size * 3, size)
    sheet.blit(whole, 0, 0)
    sheet.blit(sr.draw(_close_up((43.0, 46.0), 1.12, 0.1, 0.62, ANGRY, 3)[0], PORTRAIT, PORTRAIT), size, 0)
    glow = {PALETTE["Bone"][2]: PALETTE["Arc"][2], PALETTE["Bone"][0]: PALETTE["Arc"][1]}
    seen = sr.draw(open_eyes, PORTRAIT, PORTRAIT, outline=False)
    for y in range(size):
        for x in range(size):
            colour = seen.pixels[y][x]
            if colour in glow and whole.pixels[y][x] == colour:
                sheet.pixels[y][x + size * 2] = glow[colour]
    return sheet


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {
        "shaft": lambda: sr.draw(shaft(), *SHAFT_SIZE),
        "wire": lambda: sr.draw(wire(), *WIRE_SIZE),
        "body": lambda: drawn_small(body(), BODY_SIZE),
        "neck": lambda: drawn_small(neck(), NECK_SIZE),
        "head": lambda: drawn_small(head(), HEAD_SIZE),
        "jaw": lambda: drawn_small(jaw(), JAW_SIZE),
        "throat": lambda: drawn_small(throat(), THROAT_SIZE, outline=False),
        "wing": lambda: drawn_small(wing(), WING_SIZE),
        "feather": lambda: drawn_small(feather(COPPER), FEATHER_SIZE),
        "feather_green": lambda: drawn_small(feather(GREEN), FEATHER_SIZE),
        "tail": lambda: drawn_small(tail(), TAIL_SIZE),
        "eyes": eyes,
        "brows": brows,
        "portrait": portrait,
    }
    return {ROD / f"{name}@2x.png": functools.cache(draw) for name, draw in drawn.items()}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(sr.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/weathercock_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
