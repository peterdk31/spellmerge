#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The graveyard's props, its decor, the Fallen Staffs and the Grave Lantern, drawn at 2x detail from their own shapes
(docs/milestones/graveyard.md, GY5 and GY7).

- **Broken staffs** (`content/props/broken_<head>_<pose>/`): each was somebody once, so each is a whole
  staff first (a head of its own, a burl with its eyes shut, a wrap or a keepsake on its shaft) and
  broken after. A head is drawn once (`HEADS`) and posed: stuck in the ground, lying, leaning.
- **The Fallen Staffs** (`content/enemies/fallen_<element>/`) are the stuck staffs, drawn in
  the parts they move by (`fallen()`, written by tools/enemy_art.py): `stuck()` lays those parts over
  each other, so a foe in the ground can't be told from a dead one. Their
  shut eyes are where the game's `Face` opens its own.
- **Tombstones** (`content/props/tombstone_<shape>/`): a shape is its parts (`STONES`); how it cracks,
  loses its corner and falls is one set of cuts through any of them (`_broken`), each stage starting
  on the last frame of the stage before (docs/STYLE.md, "Smooth"). No crosses (docs/STORY.md).
- **Decor**: a staff's stump, an open grave, a hut's floor, the iron fence, a bare tree, the lantern.
- **The Grave Lantern** (`content/enemies/grave_lantern/`): a wooden crook with that same lantern hung
  from it (`_lantern`, `_cold_flame`), its flame a strip of its own.

Drawn by tools/sprite_rules.py, as tools/prop_art.py draws the other props.

    tools/graveyard_art.py            # writes every file
    tools/graveyard_art.py --check    # fails when a file differs from what the rules draw
    tools/graveyard_art.py open_grave # only these (a prop's or an enemy's folder name)
"""

from __future__ import annotations

import argparse
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import enemy_parts  # noqa: E402
import prop_art as pa  # noqa: E402
import sprite_rules as sr  # noqa: E402
from enemy_parts import LoosePart  # noqa: E402
from prop_art import STONE, line, mound, spine, tilted  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Hit, Part, ball, box, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
ENEMIES = ROOT / "content/enemies"
Point = tuple[float, float]
WOOD = dict(material="Wood", surface="grain")
EARTH = dict(material="Oil", surface="pores")


# --- shapes of their own ------------------------------------------------------------------------


def strokes(lines: list[list[Point]], colour: str, r: float = 0.32) -> Part:
    """Thin lines of one colour as one part (carving, cracks), no seam."""
    segments = [(a, b) for points in lines for a, b in zip(points, points[1:])]
    xs = [p[0] for s in segments for p in s]
    ys = [p[1] for s in segments for p in s]
    x0, x1, y0, y1 = min(xs) - r, max(xs) + r, min(ys) - r, max(ys) + r

    def test(x: float, y: float) -> Hit | None:
        if not (x0 <= x <= x1 and y0 <= y <= y1):
            return None
        for a, b in segments:
            t, _across, _length = sr._seg(x, y, a, b)
            t = min(1.0, max(0.0, t))
            if math.hypot(x - a[0] - (b[0] - a[0]) * t, y - a[1] - (b[1] - a[1]) * t) <= r:
                return Hit((0.0, 0.0, 1.0), 0.0, 0.0)
        return None

    return Part(test, colour=colour, seam=False, box=(x0, y0, x1, y1))


def inside(points: list[Point], x: float, y: float) -> bool:
    """True when (x, y) is in the polygon `points`."""
    within = False
    for i, (ax, ay) in enumerate(points):
        bx, by = points[(i + 1) % len(points)]
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            within = not within
    return within


def clipped(part: Part, keep: Callable[[float, float], bool]) -> Part:
    """`part` where `keep` says so: a piece broken off a thing, or what is left of it."""

    def test(x: float, y: float) -> Hit | None:
        return part.test(x, y) if keep(x, y) else None

    return Part(test, part.material, part.surface, part.colour, part.seam, part.glint, part.cracks, part.seed, part.raised, part.box)


def remembered(keep: Callable[[float, float], bool]) -> Callable[[float, float], bool]:
    """`keep`, asked once a point: a block's parts are each asked for the same one in turn."""
    last: tuple[float, float, bool] = (math.inf, math.inf, False)

    def ask(x: float, y: float) -> bool:
        nonlocal last
        if last[0] != x or last[1] != y:
            last = (x, y, keep(x, y))
        return last[2]

    return ask


def _faced(part: Part, facings: tuple[sr.Vec3 | None, sr.Vec3 | None, sr.Vec3 | None]) -> Part:
    """`part` with its shades swapped: `facings` the facing a shadow, a base and a light turn take
    (None: their own)."""

    def test(x: float, y: float) -> Hit | None:
        hit = part.test(x, y)
        if hit is None:
            return None
        return Hit(facings[sr.shade_of(hit.normal)] or hit.normal, hit.u, hit.v)

    return Part(test, part.material, part.surface, part.colour, part.seam, part.glint, part.cracks, part.seed, part.raised, part.box)


_FLAT: sr.Vec3 = (0.0, 0.0, 1.0)
_AWAY: sr.Vec3 = sr.unit(1.0, 1.0, 0.2)


def dull(part: Part) -> Part:
    """`part` with nothing left that shines: no turn of it takes its light shade (damp earth, whose
    material's light is oil's amber sheen)."""
    return _faced(part, (None, None, _FLAT))


def tarnished(part: Part) -> Part:
    """`part` a shade down all over (gold gone brown): a bright head would read as loot."""
    return _faced(part, (None, _AWAY, _FLAT))


def unshadowed(part: Part) -> Part:
    """`part` never in the shadow shade: a foe's iron, whose shadow would be the floor's own."""
    return Part(part.test, part.material, part.surface, part.colour, part.seam, part.glint, part.cracks, part.seed, raised=False, box=part.box)


def about(parts: list[Part], pivot: Point, dx: float = 0.0, dy: float = 0.0, turn: float = 0.0) -> list[Part]:
    """`parts` turned by `turn` radians about `pivot`, then moved by (dx, dy)."""
    cs, sn = math.cos(turn), math.sin(turn)
    ox = pivot[0] + dx - (pivot[0] * cs - pivot[1] * sn)
    oy = pivot[1] + dy - (pivot[0] * sn + pivot[1] * cs)
    return [sr.moved(part, ox, oy, 1.0, turn) for part in parts]


def tuft(x: float, y: float, height: float = 4.0, lean: float = 0.0, seed: int = 0) -> list[Part]:
    """A tuft of grass standing on (x, y): three blades fanning up."""
    blades = ((-1.1, -1.6, 0.7), (1.1, 1.7, 0.75), (0.0, 0.2, 1.0))
    return [poly([(x + at - 0.6, y), (x + to + lean, y - height * tall), (x + at + 0.6, y)], bevel=0.3, material="Leaf", seam=False, seed=seed + i)
            for i, (at, to, tall) in enumerate(blades)]


def pebble(x: float, y: float, r: float = 1.1) -> Part:
    return ball((x, y), r, r * 0.75, material="Stone", surface="speckle")


# --- the broken staffs --------------------------------------------------------------------------
#
# A head stands on (0, 0), its shaft's top, and points up (y below 0). Its stone is dark: it went out
# with its staff. Only a line of its own colour is left in it.


def _dead_gem(points: list[Point], material: str, crack: list[Point]) -> list[Part]:
    """A gem gone out: its shadow shade, a facet lit a little, one crack still in its colour."""
    top = min(points, key=lambda p: p[1])
    left = min(points, key=lambda p: p[0])
    middle = (sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points))
    return [
        poly(points, bevel=0.6, material=material, colour=PALETTE[material][0]),
        strokes([[lerp(top, middle, 0.2), lerp(left, middle, 0.2)]], PALETTE[material][1], 0.3),
        strokes([crack], PALETTE[material][2], 0.3),
    ]


def lerp(a: Point, b: Point, t: float) -> Point:
    return pa.lerp_point(a, b, t)


def _arc(c: Point, r: float, start: float, end: float, steps: int = 16) -> list[Point]:
    """Points round `c` from `start` to `end` degrees (0 right, 90 down)."""
    return [(c[0] + math.cos(math.radians(start + (end - start) * i / steps)) * r, c[1] + math.sin(math.radians(start + (end - start) * i / steps)) * r) for i in range(steps + 1)]


def crook() -> list[Part]:
    """A shepherd's crook of one bent branch, its curl snapped short, a cold ember hung in it."""
    curl = [(0.0, 2.0), (-0.6, -2.4), (-1.6, -5.6)] + _arc((3.4, -7.6), 5.2, 168.0, 372.0)
    tip = curl[-1]
    return [
        spine(curl, 2.0, 1.5, seed=3, **WOOD),  # type: ignore[arg-type]
        # The snapped end: two splinters of pale wood.
        poly([(tip[0] - 1.4, tip[1] - 0.2), (tip[0] - 0.9, tip[1] + 2.6), (tip[0], tip[1] + 0.6), (tip[0] + 0.7, tip[1] + 3.2), (tip[0] + 1.5, tip[1] - 0.2)], bevel=0.0, material="Wood", colour=PALETTE["Wood"][2]),
        strokes([[(3.2, -11.6), (3.3, -9.6)]], PALETTE["Bone"][0], 0.35),
        *_dead_gem([(3.4, -10.0), (6.0, -7.4), (3.6, -3.8), (0.9, -7.2)], "Fire", [(3.2, -9.0), (4.1, -7.6), (3.3, -6.4), (3.8, -5.0)]),
    ]


def claw() -> list[Part]:
    """Three prongs of antler that held a tall crystal; the right one snapped, the crystal cracked."""
    antler = dict(material="Bone", surface="pores")
    return [
        spine([(0.0, 0.0), (0.4, -4.0), (0.6, -8.0)], 1.5, 0.9, seed=5, **antler),  # type: ignore[arg-type]
        *_dead_gem([(0.2, -15.0), (3.2, -10.6), (2.6, -4.4), (-1.6, -3.8), (-2.8, -9.4)], "Ice", [(0.6, -13.0), (-0.4, -10.6), (1.4, -8.6), (0.4, -5.6)]),
        spine([(-1.0, 0.6), (-4.6, -2.2), (-6.4, -6.6), (-5.4, -11.0), (-3.2, -13.0)], 1.8, 0.6, seed=6, **antler),  # type: ignore[arg-type]
        spine([(1.0, 0.6), (4.6, -1.8), (6.2, -5.6)], 1.8, 1.4, seed=7, **antler),  # type: ignore[arg-type]
        poly([(4.8, -5.2), (5.4, -7.6), (6.2, -6.2), (7.2, -8.2), (7.6, -5.2)], bevel=0.0, material="Bone", colour=PALETTE["Bone"][2]),
        ball((0.0, 0.6), 2.8, 2.0, seed=8, **antler),  # type: ignore[arg-type]
    ]


def hoop() -> list[Part]:
    """A ring of old gold broken open at its shoulder, a storm stone on a wire in the middle of it."""
    c = (0.0, -8.4)

    def whole(x: float, y: float) -> bool:
        a = math.degrees(math.atan2(y - c[1], x - c[0]))
        # Gone from the top round to its right shoulder; the broken ends slant.
        d = math.hypot(x - c[0], y - c[1])
        return not (-72.0 + (d - 5.0) * 7.0 < a < -14.0 - (d - 5.0) * 6.0)

    gold = dict(material="Spark", surface="pores")
    return [
        strokes([[(-0.6, -14.0), (-0.3, -11.8)], [(0.2, -4.8), (0.0, -2.4)]], PALETTE["Bone"][0], 0.35),
        *_dead_gem([(-0.4, -12.2), (2.4, -8.8), (0.3, -4.6), (-2.6, -8.0)], "Arc", [(-0.6, -11.0), (0.8, -9.2), (-0.8, -8.2), (0.4, -6.0)]),
        tarnished(clipped(ring(c, 7.0, 4.5, seed=9, **gold), whole)),  # type: ignore[arg-type]
        ball((-6.0, -11.8), 0.9, 0.9, material="Stone", surface="speckle"),
        ball((-5.4, -4.4), 0.9, 0.9, material="Stone", surface="speckle"),
        tarnished(box(-2.4, -2.4, 2.4, 0.8, corner=0.8, seed=10, **gold)),  # type: ignore[arg-type]
    ]


def leaf() -> list[Part]:
    """A carved leaf, dry now, a bite torn from its side."""
    blade = [(0.0, 1.0), (-3.2, -1.4), (-5.6, -5.6), (-5.0, -10.0), (-2.4, -13.8), (1.0, -17.0), (2.8, -13.6), (3.4, -11.4), (1.6, -9.8), (4.2, -8.4), (2.2, -6.6), (4.8, -5.4), (3.0, -1.4)]
    return [
        poly(blade, bevel=0.9, material="Leaf", surface="pores", seed=11),
        strokes([[(0.0, 0.0), (-0.6, -6.0), (0.6, -13.8)], [(-0.5, -4.6), (-3.6, -7.0)], [(-0.4, -8.2), (-3.0, -10.8)], [(-0.4, -3.4), (2.4, -4.6)]], PALETTE["Leaf"][0], 0.36),
        ball((0.0, 0.4), 2.3, 1.5, seed=12, **WOOD),  # type: ignore[arg-type]
    ]


def star() -> list[Part]:
    """A five-pointed star that lost a point, a cold glass eye in its middle."""
    points: list[Point] = []
    for i in range(10):
        a = math.radians(-90.0 + 36.0 * i)
        r = 8.0 if i % 2 == 0 else 3.7
        if i == 2:
            # The missing point: a slanted break near its root.
            points += [(3.9, -10.6), (5.0, -9.4), (4.4, -8.4)]
            continue
        points.append((math.cos(a) * r, -8.0 + math.sin(a) * r))
    return [
        tarnished(poly(points, bevel=1.1, material="Spark", surface="pores", seed=13)),
        *_dead_gem([(0.0, -10.8), (2.4, -8.2), (0.2, -5.6), (-2.4, -8.0)], "Water", [(-0.4, -9.8), (0.7, -8.2), (-0.3, -6.8)]),
        box(-2.0, -2.6, 2.0, 0.8, corner=0.7, material="Stone", surface="speckle"),
    ]


def moon() -> list[Part]:
    """A crescent of bone, its lower horn gone, a bead still hanging from the upper."""
    def crescent(x: float, y: float) -> bool:
        return math.hypot(x - 3.4, y + 9.4) > 5.4 and not (x > 2.2 and y > -5.0)

    return [
        clipped(ball((0.0, -8.4), 7.4, 7.4, lean=0.7, material="Bone", surface="pores", cracks=[[(-6.4, -8.6), (-4.4, -7.4), (-4.6, -5.4), (-2.6, -4.2)]], seed=14), crescent),
        strokes([[(4.4, -13.8), (4.4, -10.6)]], PALETTE["Bone"][0], 0.35),
        ball((4.4, -9.4), 1.3, 1.5, material="Void", colour=PALETTE["Void"][0]),
        strokes([[(4.0, -10.0), (4.4, -9.4)]], PALETTE["Void"][2], 0.3),
        box(-2.0, -1.8, 2.0, 0.8, corner=0.7, material="Stone", surface="speckle"),
    ]


def _burl(c: Point) -> list[Part]:
    """The burl its face was in: two eyes shut for good, each a lid's line curving down."""
    x, y = c
    lids = [[(x + side - 1.4, y - 0.4), (x + side - 0.6, y + 0.6), (x + side + 0.6, y + 0.6), (x + side + 1.4, y - 0.4)] for side in (-2.0, 2.2)]
    return [ball(c, 4.9, 3.5, lean=0.7, material="Wood"), strokes(lids, OUTLINE, 0.42)]


def _splinters(x0: float, x1: float, y: float, height: float, seed: int) -> Part:
    """A snapped end: teeth of pale wood along x0..x1 at `y`, `height` tall (below 0: pointing up)."""
    teeth = 4
    step = (x1 - x0) / teeth
    points: list[Point] = [(x0, y)]
    for i in range(teeth):
        points += [(x0 + step * (i + 0.45), y + height * (0.55 + 0.45 * ((i * 7 + seed) % 3) / 2.0)), (x0 + step * (i + 1), y)]
    return poly(points, bevel=0.0, material="Wood", colour=PALETTE["Wood"][2], seam=False)


def _band(y: float, colour: str) -> list[Part]:
    """A ferrule or a band round the shaft at `y`."""
    return [box(-2.7, y - 1.1, 2.7, y + 1.1, corner=0.5, material=colour, surface="speckle" if colour == "Stone" else "")]


def _ribbon() -> list[Part]:
    """A strip of cloth somebody tied on, its two tails hanging."""
    cloth = dict(material="Skin", surface="grain")
    return [
        poly([(1.4, 8.4), (3.6, 9.0), (5.6, 13.4), (4.2, 13.0), (3.4, 14.4)], bevel=0.4, seed=22, **cloth),  # type: ignore[arg-type]
        poly([(0.8, 8.6), (2.4, 9.0), (2.6, 14.8), (1.5, 13.8), (0.4, 14.8)], bevel=0.4, seed=23, **cloth),  # type: ignore[arg-type]
        box(-2.8, 7.6, 2.8, 9.8, corner=0.6, seed=24, **cloth),  # type: ignore[arg-type]
    ]


def _charm() -> list[Part]:
    """A bone button on a string."""
    return [
        strokes([[(-2.4, 8.2), (2.4, 8.8)], [(2.2, 8.8), (3.6, 11.0)]], PALETTE["Bone"][0], 0.4),
        ball((3.8, 12.2), 1.5, 1.5, material="Bone", surface="pores", glint=True),
        strokes([[(3.5, 12.2), (3.6, 12.2)], [(4.2, 12.2), (4.3, 12.2)]], OUTLINE, 0.28),
    ]


def _grip() -> list[Part]:
    """The cord its bearer held it by, worn and coming undone."""
    return [
        box(-2.6, 7.2, 2.6, 11.6, corner=0.5, material="Bone", surface="wrap", seed=25),
        strokes([[(2.2, 11.2), (3.8, 12.4), (3.2, 14.4)]], PALETTE["Bone"][0], 0.4),
    ]


# A head's own: how it is drawn and the keepsake on its shaft. Heads in the ground are the Fallen
# Staffs' own (fire, frost, storm); the leaning ones never rise.
HEADS: dict[str, tuple[Callable[[], list[Part]], Callable[[], list[Part]]]] = {
    "crook": (crook, _ribbon),
    "claw": (claw, _charm),
    "ring": (hoop, _grip),
    "leaf": (leaf, _grip),
    "star": (star, _ribbon),
    "moon": (moon, _charm),
}

STAFF_W, STAFF_H = 32, 48
# Where a stuck staff's shaft breaks and where it goes into the ground (its sprite's units).
GROUND = (16.0, 44.6)
BREAK: Point = (16.0, 36.0)
# How each stuck staff leans above its break (radians) and slips off its lower half.
KINK: dict[str, tuple[float, float]] = {"crook": (-0.17, -1.5), "claw": (0.15, 1.6), "ring": (0.19, 1.4)}
# From its shaft's top (a head's own (0, 0)) to its burl and to its break.
BURL = 4.0
UPPER = 15.4


def _upper(head: str) -> list[Part]:
    """A staff above its break, on its own (0, 0): shaft, burl with its shut eyes, head, keepsake;
    broken off at y = UPPER in pale splinters."""
    draw, keepsake = HEADS[head]
    return [
        _splinters(-2.0, 2.0, UPPER - 0.6, 2.8, len(head)),
        rod((0.0, 0.0), (0.0, UPPER - 1.4), 2.1, 2.0, seed=31 + len(head), **WOOD),  # type: ignore[arg-type]
        *draw(),
        *_burl((0.0, BURL)),
        *keepsake(),
    ]


def _lower(top: float, foot: float, x: float = 16.0) -> list[Part]:
    """A staff's lower half, `top` its snapped end and `foot` where the ground takes it."""
    return [
        _splinters(x - 2.0, x + 2.0, top + 1.2, -4.0, 2),
        rod((x, top + 2.0), (x, foot), 2.0, 1.9, seed=41, **WOOD),  # type: ignore[arg-type]
        strokes([[(x - 0.6, top + 1.4), (x - 0.2, top + 4.0), (x - 0.8, top + 6.2)]], OUTLINE, 0.3),
    ]


def _earth(cx: float, base: float, rx: float, height: float, seed: int) -> list[Part]:
    """The heap a thing stands in: turned earth, a pebble or two, grass come up round it."""
    return [
        dull(mound(cx, base, rx, height, 0.8, seed=seed, **EARTH)),  # type: ignore[arg-type]
        pebble(cx - rx * 0.45, base - 0.9),
        *tuft(cx + rx * 0.72, base + 0.1, 3.8, 0.6, seed),
        *tuft(cx - rx * 0.85, base + 0.1, 3.0, -0.6, seed + 3),
    ]


# The roots of the grave that hold a broken staff up, each kind its own way: green with moss, nothing on them shines.
ROOTS = dict(material="Leaf", surface="grain")


def _root(points: list[Point], r0: float, r1: float, seed: int) -> Part:
    return dull(spine(points, r0, r1, seed=seed, **ROOTS))  # type: ignore[arg-type]


def _roots(head: str) -> list[Part]:
    """The roots come up out of the earth behind the break: they stretch as the staff strains."""
    if head == "crook":
        # Two that wind round each other.
        return [
            _root([(12.0, 45.6), (9.6, 41.6), (12.2, 38.6), (17.6, 36.0), (19.0, 32.6), (16.0, 29.0)], 1.25, 0.8, 301),
            _root([(20.2, 45.6), (22.4, 41.4), (19.6, 38.2), (14.0, 35.8), (12.6, 32.8), (15.0, 29.4)], 1.25, 0.8, 302),
        ]
    if head == "claw":
        # Three that stand up straight and close on it like a hand.
        return [
            _root([(12.0, 45.6), (9.8, 40.6), (12.0, 35.6), (14.6, 31.0)], 1.3, 0.7, 303),
            _root([(20.4, 45.6), (23.2, 39.6), (21.8, 34.2), (18.8, 30.4)], 1.3, 0.7, 304),
            _root([(16.0, 45.0), (16.0, 38.0), (16.4, 31.0)], 1.3, 0.9, 305),
        ]
    # One thick one, up one side.
    return [
        _root([(12.4, 45.8), (9.4, 41.8), (11.6, 38.4), (13.2, 34.4), (15.0, 29.6)], 1.9, 1.0, 306),
        _root([(10.0, 41.2), (7.2, 38.8), (7.0, 36.4)], 0.8, 0.45, 307),
    ]


def _grip_of_roots(head: str) -> list[Part]:
    """The roots' ends round the staff above its break, on its own (0, 0): what mends it."""
    if head == "crook":
        return [
            _root([(-2.6, 14.0), (0.0, 13.2), (2.8, 11.8), (2.4, 10.6)], 1.0, 0.7, 311),
            _root([(2.6, 14.6), (0.0, 12.0), (-2.8, 10.8), (-2.6, 9.6)], 1.0, 0.6, 312),
        ]
    if head == "claw":
        return [
            _root([(-2.8, 15.6), (-2.7, 12.4), (-0.6, 9.4)], 1.0, 0.6, 313),
            _root([(3.0, 15.4), (2.7, 11.6), (0.9, 9.8)], 1.0, 0.6, 314),
        ]
    return [_root([(-3.0, 15.2), (-2.6, 12.8), (0.6, 13.2), (2.8, 12.0), (2.6, 10.8)], 1.2, 0.7, 315)]


# How far up the parts of a tall foe are drawn over a stray's cell (tools/enemy_parts), and the room
# they take past it.
RAISED = STAFF_H - 32
TALL_ROOM = 18


def raised(shapes: list[Part], pivot: Point, under: str = "") -> LoosePart:
    """A part of a foe `STAFF_H` tall, its shapes and its pivot told in its own 32 by 48 cell."""
    return LoosePart(_shift(shapes, 0.0, -float(RAISED)), (pivot[0], pivot[1] - RAISED), under, TALL_ROOM)


# A Fallen Staff's stone alight: its points and its crack (its head's own, as `_dead_gem`'s), and what
# grows out of it as it winds up, on the head's (0, 0) with the point it grows from.
def _lit_gem(head: str) -> list[Part]:
    points, material, crack = {
        "crook": ([(3.4, -10.0), (6.0, -7.4), (3.6, -3.8), (0.9, -7.2)], "Fire", [(3.2, -9.0), (4.1, -7.6), (3.3, -6.4), (3.8, -5.0)]),
        "claw": ([(0.2, -15.0), (3.2, -10.6), (2.6, -4.4), (-1.6, -3.8), (-2.8, -9.4)], "Ice", [(0.6, -13.0), (-0.4, -10.6), (1.4, -8.6), (0.4, -5.6)]),
        "ring": ([(-0.4, -12.2), (2.4, -8.8), (0.3, -4.6), (-2.6, -8.0)], "Arc", [(-0.6, -11.0), (0.8, -9.2), (-0.8, -8.2), (0.4, -6.0)]),
    }[head]
    return [poly(points, bevel=0.6, material=material, colour=PALETTE[material][1]), strokes([crack], PALETTE[material][2], 0.55)]


def _growth(head: str) -> tuple[list[Part], Point]:
    if head == "crook":
        # A lick of flame off its curl.
        return [
            poly([(1.0, -12.2), (0.6, -14.8), (2.2, -17.4), (2.6, -20.4), (4.4, -17.6), (5.6, -14.8), (5.0, -12.2)], bevel=0.0, material="Fire", colour=PALETTE["Fire"][0]),
            poly([(2.2, -12.4), (2.0, -14.6), (3.0, -17.0), (4.2, -14.6), (4.0, -12.4)], bevel=0.0, material="Fire", colour=PALETTE["Fire"][1], seam=False),
        ], (3.0, -12.5)
    if head == "claw":
        # A tooth of ice where a prong was.
        return [poly([(4.6, -5.0), (5.0, -9.2), (7.0, -13.6), (8.4, -9.0), (7.8, -5.0)], bevel=0.8, material="Ice", surface="streak", glint=True)], (6.0, -5.0)
    # A spark across the gap in its ring.
    return [poly([(1.6, -14.8), (4.2, -14.4), (3.8, -12.6), (7.0, -11.8), (5.6, -10.4), (6.8, -8.6), (3.8, -10.2), (4.8, -11.4), (1.8, -12.6)], bevel=0.0, material="Arc", colour=PALETTE["Arc"][2])], (2.0, -13.5)


def fallen(head: str) -> dict[str, LoosePart]:
    """The staff of `head` stuck in the ground, broken halfway up and held together by grave roots, in
    the parts its Fallen Staff moves by (back to front); at rest the decor's stuck staff is their very
    picture (`stuck`)."""
    turn, slip = KINK[head]

    def upper(shapes: list[Part]) -> list[Part]:
        """Told on the upper half's own (0, 0), put where it hangs."""
        return about(_shift(shapes, BREAK[0], BREAK[1] - UPPER), BREAK, slip, 0.0, turn)

    def place(at: Point) -> Point:
        x, y = at[0], at[1] - UPPER
        there = (BREAK[0] + slip + x * math.cos(turn) - y * math.sin(turn), BREAK[1] + x * math.sin(turn) + y * math.cos(turn))
        return (round(there[0] * 2.0) / 2.0, round(there[1] * 2.0) / 2.0)

    growth, root = _growth(head)
    return {
        "roots": raised(_roots(head), (16.0, 45.0)),
        "foot": raised([*_lower(BREAK[1] - 2.2, GROUND[1]), *_earth(16.0, 46.2, 7.4, 4.2, 50 + len(head))], (16.0, 46.0)),
        "head": raised(upper([*_upper(head), *_grip_of_roots(head)]), BREAK),
        "stone": raised(upper(_lit_gem(head)), place((0.0, -8.0)), "head"),
        "growth": raised(upper(growth), place(root), "head"),
    }


def stuck(head: str) -> Canvas:
    """The decor's stuck staff: the Fallen Staff that waits among them at rest."""
    return enemy_parts.composed(fallen(head), ["roots", "foot", "head"], STAFF_W, STAFF_H)


def _shift(parts: list[Part], dx: float, dy: float) -> list[Part]:
    return [pa.shifted(part, dx, dy) for part in parts]


LYING_W, LYING_H = 56, 24


def lying(head: str) -> list[Part]:
    """The same staff lying in the grass in two pieces: its head's half, and its foot rolled a little
    away, its bone ferrule still on."""
    lay = {"crook": 0.10, "claw": -0.06, "ring": 0.05}[head]
    # Turned a quarter to the left: its head at the picture's left, its break in the middle.
    top = about(_upper(head), (0.0, 0.0), 18.4, 13.4, -math.pi / 2.0 + lay)
    foot = [
        _splinters(-2.0, 2.0, 0.6, -2.8, 1),
        rod((0.0, 1.6), (0.0, 12.0), 2.0, 1.8, seed=43, **WOOD),  # type: ignore[arg-type]
        poly([(-2.0, 11.4), (2.0, 11.4), (1.2, 14.2), (0.0, 15.6), (-1.2, 14.2)], material="Bone", surface="pores"),
    ]
    return [
        *tuft(37.0, 12.6, 4.4, 0.8, 71),
        *about(foot, (0.0, 0.0), 37.6, 16.2, -math.pi / 2.0 - 0.22),
        *top,
        *tuft(29.0, 19.0, 4.2, -0.5, 74),
        *tuft(47.0, 21.4, 3.2, 0.5, 77),
        *tuft(21.6, 20.0, 2.8, 0.4, 80),
    ]


LEANING_W, LEANING_H = 48, 48


def leaning(head: str, lean: float) -> list[Part]:
    """A staff whole to its foot but fallen askew, half out of its heap; cracked where it bent."""
    draw, keepsake = HEADS[head]
    length = 25.0
    parts: list[Part] = [
        rod((0.0, 0.0), (0.0, length), 2.1, 1.9, seed=47 + len(head), **WOOD),  # type: ignore[arg-type]
        strokes([[(-1.9, 17.0), (-0.4, 17.8), (0.2, 19.2), (1.8, 19.6)], [(0.2, 19.2), (-0.4, 21.6)]], OUTLINE, 0.34),
        poly([(1.6, 18.6), (3.6, 17.2), (2.6, 19.4), (3.4, 20.4), (1.6, 20.6)], bevel=0.0, material="Wood", colour=PALETTE["Wood"][2]),
        *draw(),
        *_burl((0.0, BURL)),
        *keepsake(),
    ]
    return [
        *about(_shift(parts, 24.0, 44.6 - length), (24.0, 44.6), 0.0, 0.0, lean),
        *_earth(24.0, 46.2, 7.8, 3.8, 60 + len(head)),
    ]


LEAN: dict[str, float] = {"leaf": 0.42, "star": -0.40, "moon": -0.30}


def stump() -> list[Part]:
    """All that still stands of a staff: a foot of its shaft, a band, the cord that held it."""
    return [
        _splinters(5.6, 10.6, 8.6, -4.4, 1),
        rod((8.1, 9.0), (8.0, 20.4), 2.5, 2.2, seed=44, **WOOD),  # type: ignore[arg-type]
        strokes([[(8.6, 9.0), (8.0, 11.0), (9.0, 12.6)]], OUTLINE, 0.32),
        box(5.2, 13.4, 11.0, 15.6, corner=0.5, material="Stone", surface="rivets"),
        strokes([[(10.4, 15.4), (12.2, 17.0), (11.6, 19.2)]], PALETTE["Bone"][0], 0.4),
        *_earth(8.0, 22.2, 6.0, 3.0, 58),
    ]


# --- the tombstones and how they fall -----------------------------------------------------------
#
# 48 by 48 units, the stone 22 wide and 34 tall over its feet at (24, 45).

TOMB_W, TOMB_H = 48, 48
TOMB_FOOT = 45.0


def _spiral(c: Point, r: float, turns: float) -> list[Point]:
    steps = int(turns * 14)
    return [(c[0] + math.cos(-1.2 + i / 14.0 * math.tau) * r * (1.0 - 0.86 * i / steps), c[1] + math.sin(-1.2 + i / 14.0 * math.tau) * r * (1.0 - 0.86 * i / steps)) for i in range(steps + 1)]


def _carved(lines: list[list[Point]], r: float = 0.4) -> list[Part]:
    """Lines cut into the stone: dark, with their lower right lip catching the light."""
    lip = [[(x + 0.55, y + 0.55) for x, y in points] for points in lines]
    return [strokes(lip, PALETTE["Stone"][2], 0.28), strokes(lines, PALETTE["Stone"][0], r)]


def _slab_of(outline: list[Point], seed: int) -> list[Part]:
    """A standing slab with its thickness showing down its right side."""
    side = [(x + 2.0, y - 0.8) for x, y in outline]
    return [
        tilted(poly(side, bevel=0.0, surface="worn", seed=seed, **STONE), 0.9, 0.7),  # type: ignore[arg-type]
        poly(outline, bevel=1.1, surface="worn", seed=seed + 1, **STONE),  # type: ignore[arg-type]
    ]


def _moss(spots: list[tuple[float, float, float, float]]) -> list[Part]:
    return [ball((x, y), rx, ry, lean=0.4, material="Leaf", surface="speckle", seam=False, seed=int(x)) for x, y, rx, ry in spots]


def round_stone() -> list[Part]:
    """A round top, a staff's curl cut in it and three lines whose words are worn away."""
    outline = [(13.0, 44.0), (13.0, 22.0)] + _arc((23.0, 21.4), 10.0, 180.0, 360.0, 18) + [(33.0, 22.0), (33.0, 44.0)]
    return [
        *_slab_of(outline, 101),
        *_carved([_spiral((23.0, 20.4), 4.6, 1.7), [(20.6, 24.4), (22.8, 27.4)]]),
        *_carved([[(16.6, 31.0), (21.0, 31.0)], [(22.8, 31.0), (28.8, 31.0)], [(17.4, 34.2), (26.0, 34.2)], [(19.0, 37.4), (22.0, 37.4)], [(24.0, 37.4), (27.6, 37.4)]], 0.34),
        *_moss([(14.6, 41.4, 2.4, 2.6), (17.0, 43.4, 3.4, 1.6)]),
    ]


def slab_stone() -> list[Part]:
    """A tall slab cut on the slant, a frame round it, a small staff lying down in the frame."""
    outline = [(13.0, 44.0), (13.0, 17.2), (15.2, 14.6), (30.4, 11.2), (33.0, 13.0), (33.0, 44.0)]
    return [
        *_slab_of(outline, 111),
        *_carved([[(15.8, 40.4), (15.8, 18.4), (30.2, 15.0), (30.2, 40.4)]], 0.34),
        *_carved([[(18.6, 26.6), (26.0, 24.6)], _arc((27.0, 22.6), 1.9, 100.0, -160.0, 10)], 0.4),
        *_carved([[(18.4, 31.0), (24.0, 31.0)], [(25.8, 31.0), (27.6, 31.0)], [(18.4, 34.2), (21.0, 34.2)], [(22.8, 34.2), (27.6, 34.2)]], 0.34),
        *_moss([(31.0, 14.6, 2.6, 1.5), (31.6, 42.0, 1.8, 2.4), (28.4, 13.2, 1.8, 1.0)]),
    ]


def ring_stone() -> list[Part]:
    """A staff's ring carved in stone, notched round, standing on a stepped foot."""
    c = (23.6, 21.0)
    notches = [[(c[0] + math.cos(a) * 6.9, c[1] + math.sin(a) * 6.9), (c[0] + math.cos(a) * 8.7, c[1] + math.sin(a) * 8.7)] for a in (math.radians(22.5 + 45.0 * i) for i in range(8))]
    return [
        tilted(ring((c[0] + 1.6, c[1] - 0.6), 10.0, 5.6, surface="worn", seed=121, **STONE), 0.9, 0.7),  # type: ignore[arg-type]
        ring(c, 10.0, 5.4, surface="worn", seed=122, **STONE),  # type: ignore[arg-type]
        *_carved(notches, 0.4),
        tilted(poly([(20.2, 30.0), (28.8, 29.6), (30.6, 36.6), (18.6, 36.6)], bevel=0.0, surface="worn", seed=123, **STONE), 0.7, 0.5),  # type: ignore[arg-type]
        poly([(19.0, 30.0), (27.4, 30.0), (28.8, 36.6), (17.4, 36.6)], bevel=0.9, surface="worn", seed=124, **STONE),  # type: ignore[arg-type]
        tilted(box(12.6, 35.4, 35.4, 37.4, bevel=0.4, surface="worn", seed=125, **STONE), 0.0, -0.8),  # type: ignore[arg-type]
        box(12.6, 37.2, 35.4, 44.4, bevel=0.9, surface="worn", seed=126, **STONE),  # type: ignore[arg-type]
        *_carved([[(16.0, 40.8), (20.4, 40.8)], [(22.0, 40.8), (28.0, 40.8)], [(29.6, 40.8), (31.6, 40.8)]], 0.36),
        *_moss([(14.4, 43.4, 2.8, 1.6), (21.0, 30.2, 2.2, 1.0)]),
    ]


def mourner_stone() -> list[Part]:
    """The Last Mourner's own, a little finer than the rest: a pointed arch with a cut border on a
    stepped foot, clean of moss, its broken ring carved large and one line under it."""
    left = [(14.2, 38.0), (14.2, 20.6), (15.4, 16.4), (18.4, 12.8), (23.0, 9.6)]
    outline = left + [(46.0 - x, y) for x, y in left[::-1][1:]]
    border = [(16.6, 36.4), (16.6, 21.0), (17.6, 17.6), (20.0, 14.8), (23.0, 12.6)]
    c = (23.0, 23.0)
    return [
        *_slab_of(outline, 151),
        *_carved([border + [(46.0 - x, y) for x, y in border[::-1][1:]]], 0.3),
        # The gap of its ring where it broke, as its staff's head has it (up on the right).
        *_carved([_arc(c, 4.2, 10.0, 290.0, 20)], 0.75),
        *_carved([[(23.0, 27.6), (23.0, 30.4)], [(20.8, 30.6), (25.2, 30.6)]], 0.45),
        *_carved([[(18.8, 33.8), (22.0, 33.8)], [(23.6, 33.8), (27.2, 33.8)]], 0.34),
        tilted(box(13.0, 36.4, 35.0, 38.2, bevel=0.4, surface="worn", seed=154, **STONE), 0.0, -0.8),  # type: ignore[arg-type]
        box(13.0, 38.0, 35.0, 41.0, bevel=0.7, surface="worn", seed=155, **STONE),  # type: ignore[arg-type]
        tilted(box(11.6, 40.6, 36.4, 42.2, bevel=0.4, surface="worn", seed=156, **STONE), 0.0, -0.8),  # type: ignore[arg-type]
        box(11.6, 42.0, 36.4, 45.0, bevel=0.7, surface="worn", seed=157, **STONE),  # type: ignore[arg-type]
    ]


STONES: dict[str, Callable[[], list[Part]]] = {"round": round_stone, "slab": slab_stone, "ring": ring_stone, "mourner": mourner_stone}
# Two of them years later: which one it is, how far it leans (radians) and how deep it has sunk (units). Only their look
# until the first crack is their own: the blow knocks one upright, and from there it is the stone it always was.
SETTLED: dict[str, tuple[str, float, float]] = {"leaning": ("round", -0.2, 2.0), "tilted": ("slab", 0.17, 3.0)}

# The cuts a stone breaks along (its frame's units), the same for every shape: `BREAK_HIGH` across
# its shoulders, `BREAK_LOW` just over its foot, `BREAK_DOWN` between them; and its upper left corner.
BREAK_HIGH: list[Point] = [(4.0, 23.0), (13.0, 22.0), (17.0, 24.2), (21.0, 21.4), (24.6, 23.6), (29.0, 20.6), (33.0, 22.6), (44.0, 22.0)]
BREAK_LOW: list[Point] = [(4.0, 38.0), (14.0, 38.8), (18.0, 36.6), (22.0, 39.0), (27.0, 37.2), (31.0, 39.0), (44.0, 37.6)]
BREAK_DOWN: list[Point] = [(24.6, 23.6), (22.8, 28.0), (25.8, 31.4), (22.0, 39.0)]
CORNER: list[Point] = [(4.0, 4.0), (25.0, 4.0), (23.2, 13.0), (20.4, 15.4), (19.2, 19.4), (15.0, 20.6), (4.0, 22.6)]
CRACK_A: list[Point] = [(31.4, 12.0), (28.8, 16.6), (30.2, 20.0), (27.2, 24.2), (28.6, 28.6), (25.4, 32.6), (26.8, 37.0), (25.0, 41.0)]
CRACK_B: list[Point] = CORNER[1:6] + [(12.0, 21.4)]
CRACK_C: list[Point] = [(19.2, 19.4), (18.0, 24.4), (20.0, 28.2), (17.8, 32.4)]

HIGH_PIECE: list[Point] = [(4.0, 0.0), (44.0, 0.0)] + BREAK_HIGH[::-1]
FOOT_PIECE: list[Point] = BREAK_LOW + [(44.0, 48.0), (4.0, 48.0)]
LEFT_PIECE: list[Point] = BREAK_HIGH[:5] + BREAK_DOWN[1:] + BREAK_LOW[:3][::-1]
RIGHT_PIECE: list[Point] = BREAK_HIGH[4:] + BREAK_LOW[3:][::-1] + BREAK_DOWN[1:3][::-1]

Move = tuple[float, float, float]


def _tomb_ground() -> list[Part]:
    """Behind a stone: the grass and the earth it stands in."""
    return [dull(mound(24.0, 46.4, 14.4, 4.6, 0.7, seed=130, **EARTH))]  # type: ignore[arg-type]


def _tomb_front() -> list[Part]:
    """Before it: the earth's lip and grass, so it stands in the ground and not on it."""
    return [
        dull(mound(18.0, 46.8, 8.6, 2.2, 0.8, seed=131, seam=False, **EARTH)),  # type: ignore[arg-type]
        dull(mound(31.0, 46.8, 7.4, 2.0, 0.8, seed=132, seam=False, **EARTH)),  # type: ignore[arg-type]
        *tuft(12.0, 46.6, 4.4, -0.8, 133),
        *tuft(34.4, 46.8, 5.0, 0.8, 136),
        *tuft(22.0, 47.0, 2.8, 0.2, 139),
    ]


def _piece(stone: list[Part], keep: Callable[[float, float], bool], pivot: Point, move: Move | None) -> list[Part]:
    """The part of `stone` that `keep` holds, moved as one block (None: not there any more)."""
    if move is None:
        return []
    held = remembered(keep)
    cut = [clipped(part, held) for part in stone]
    if move == (0.0, 0.0, 0.0):
        return cut
    # A block that comes down sinks a little into the earth, and stays inside its frame.
    above = remembered(lambda x, y: y < TOMB_H - 1.4 and 0.6 < x < TOMB_W - 0.6)
    return [clipped(part, above) for part in about(cut, pivot, *move)]


def _cracks(stone: list[Part], lines: list[list[Point]]) -> list[Part]:
    """Cracks drawn only where there is stone to crack."""
    drawn = [points for points in lines if len(points) >= 2]
    if not drawn:
        return []
    return [clipped(strokes(drawn, OUTLINE, 0.42), lambda x, y: any(part.test(x, y) is not None for part in stone))]


def _broken(shape: str, crack_a: int = 0, crack_b: int = 0, crack_c: int = 0, corner: Move | None = (0.0, 0.0, 0.0),
            high: Move | None = (0.0, 0.0, 0.0), left: Move | None = (0.0, 0.0, 0.0), right: Move | None = (0.0, 0.0, 0.0),
            chips: list[tuple[float, float, float]] | None = None) -> list[Part]:
    """The stone of `shape` as far broken as asked: the points grown of its three cracks, where each
    block has got to (dx, dy, turn), and bits (x, y, size) flying off it."""
    stone = STONES[shape]()
    stone = stone + _cracks(stone, [CRACK_A[:crack_a], CRACK_B[:crack_b], CRACK_C[:crack_c]])
    still = (0.0, 0.0, 0.0)
    parts = _tomb_ground()
    if corner == high == left == right == still:
        parts += stone
    else:
        parts += _piece(stone, lambda x, y: inside(FOOT_PIECE, x, y), (24.0, 42.0), still)
        parts += _piece(stone, lambda x, y: inside(RIGHT_PIECE, x, y), (29.0, 30.0), right)
        parts += _piece(stone, lambda x, y: inside(LEFT_PIECE, x, y), (18.0, 30.0), left)
        parts += _piece(stone, lambda x, y: inside(HIGH_PIECE, x, y) and not inside(CORNER, x, y), (27.0, 16.0), high)
        parts += _piece(stone, lambda x, y: inside(CORNER, x, y), (17.0, 16.0), corner)
    parts += _tomb_front()
    for i, (x, y, size) in enumerate(chips or []):
        parts.append(pa.chunk(x, y, size, size * 0.85, 0.5 * i + y * 0.05, 140 + i))
    return parts


def grave_light(frame: int) -> list[Part]:
    """The small cold light at the foot of the Last Mourner's stone, a loop of eight."""
    phase = math.tau * frame / LANTERN_FRAMES
    lean, tall = 0.5 * math.sin(phase), 0.6 * math.sin(phase * 2.0 + 0.8)
    x, foot = 15.6, 46.6
    return [
        poly([(x - 1.5, foot - 0.6), (x - 1.4, foot - 2.0), (x - 0.6 + lean * 0.5, foot - 3.8), (x + lean, foot - 5.8 - tall), (x + 0.8 + lean * 0.4, foot - 3.6), (x + 1.5, foot - 2.0), (x + 1.5, foot - 0.6), (x, foot)], bevel=0.0, material="Ice", colour=PALETTE["Ice"][1], seam=False),
        poly([(x - 0.7, foot - 0.7), (x - 0.4 + lean * 0.3, foot - 2.4), (x + lean * 0.7, foot - 3.8 - tall * 0.6), (x + 0.6 + lean * 0.2, foot - 2.2), (x + 0.7, foot - 0.7)], bevel=0.0, material="Ice", colour=PALETTE["Ice"][2], seam=False),
    ]


CRACKING, SPLITTING, FALLING = 6, 7, 10


def tomb_intact(shape: str) -> list[Part]:
    return _broken(shape)


def tomb_cracking(shape: str, frame: int) -> list[Part]:
    """A crack runs down it and a chip jumps off its shoulder to the grass."""
    chip = [None, (36.0, 11.0), (38.6, 12.4), (40.2, 20.6), (41.0, 33.4), (41.4, 45.0)][frame]
    return _broken(shape, crack_a=(0, 3, 4, 6, 7, 8)[frame], chips=[(chip[0], chip[1], 2.6)] if chip else None)


# How much of its lean and its depth it still has, a frame each of its cracking.
RIGHTING: tuple[float, ...] = (1.0, 1.0, 0.72, 0.34, 0.08, 0.0)


def tomb_settled(shape: str, frame: int) -> list[Part]:
    """The stone `shape` of SETTLED as it cracks: its cracks and its chip are the upright one's."""
    of, turn, deep = SETTLED[shape]
    left = RIGHTING[frame]
    if left == 0.0:
        return tomb_cracking(of, frame)
    ground = remembered(lambda x, y: y < 45.4 and 0.6 < x < TOMB_W - 0.6)
    upright = tomb_cracking(of, frame)
    before, after = len(_tomb_ground()), len(_tomb_front()) + int(frame > 0)
    stone = [clipped(part, ground) for part in about(upright[before:-after], (24.0, 44.0), 0.0, deep * left, turn * left)]
    return upright[:before] + stone + upright[-after:]


REST_CHIP = (41.4, 45.0, 2.6)
CORNER_FALL: list[Move] = [(0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (-1.2, -0.6, -0.16), (-3.6, 1.6, -0.5), (-5.6, 9.0, -1.0), (-7.0, 21.0, -1.5), (-7.4, 25.6, -1.7)]


def tomb_splitting(shape: str, frame: int) -> list[Part]:
    """A second crack cuts its corner off, which tips, falls and lies at its foot."""
    return _broken(shape, 8, (0, 5, 6, 6, 6, 6, 6)[frame], (0, 0, 2, 3, 4, 4, 4)[frame], corner=CORNER_FALL[frame], chips=[REST_CHIP])


# Its blocks coming down, a frame each: its shoulders slide off to the right, its left half folds
# out over the corner, its right half sits down last.
HIGH_FALL: list[Move] = [(0.0, 0.0, 0.0), (0.6, 0.2, 0.05), (2.4, 1.4, 0.16), (5.0, 5.0, 0.34), (7.2, 11.6, 0.56), (8.4, 19.4, 0.8), (8.8, 24.6, 0.98), (9.0, 26.4, 1.06), (9.0, 26.8, 1.1), (9.0, 26.8, 1.1)]
LEFT_FALL: list[Move] = [(0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (-0.4, 0.2, -0.05), (-1.4, 0.8, -0.2), (-2.6, 3.0, -0.5), (-3.4, 6.8, -0.95), (-3.8, 10.4, -1.32), (-4.0, 12.2, -1.5), (-4.0, 12.6, -1.54), (-4.0, 12.6, -1.54)]
RIGHT_FALL: list[Move] = [(0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (0.2, 0.6, 0.04), (0.2, 2.4, 0.12), (-0.4, 5.6, 0.34), (-1.4, 9.4, 0.7), (-2.4, 12.2, 1.12), (-2.8, 13.4, 1.4), (-2.8, 13.6, 1.46)]
BITS: list[list[tuple[float, float, float]]] = [
    [], [(12.0, 26.0, 2.0)], [(10.0, 30.0, 2.0), (36.0, 14.0, 2.0)], [(8.4, 37.0, 2.0), (39.4, 17.4, 2.0), (24.0, 18.6, 2.4)],
    [(7.4, 44.4, 2.0), (41.6, 27.0, 2.0), (23.0, 19.6, 2.4)], [(7.2, 45.4, 2.0), (43.0, 38.0, 2.0), (21.6, 25.0, 2.4)],
    [(7.2, 45.6, 2.0), (43.8, 44.4, 2.0), (20.6, 33.0, 2.4)], [(7.2, 45.6, 2.0), (44.0, 45.4, 2.0), (20.2, 40.6, 2.4)],
    [(7.2, 45.6, 2.0), (44.0, 45.6, 2.0), (20.0, 44.6, 2.4)], [(7.2, 45.6, 2.0), (44.0, 45.6, 2.0), (20.0, 45.2, 2.4)],
]


def tomb_falling(shape: str, frame: int) -> list[Part]:
    """What is left of it comes down block by block into a low heap of its own stones."""
    return _broken(shape, 8, 6, 4, CORNER_FALL[-1], HIGH_FALL[frame], LEFT_FALL[frame], RIGHT_FALL[frame], [REST_CHIP] + BITS[frame])


# --- the decor ----------------------------------------------------------------------------------

GRAVE_W, GRAVE_H = 64, 40


def _dug() -> list[Part]:
    """A grave dug, seen from above: straight sides, the far wall's earth showing and the dark under it."""
    x0, y0, x1, y1 = 7.0, 7.0, 41.0, 31.0
    spill = [(3.4, 9.0), (5.6, 4.6), (12.0, 3.4), (22.0, 4.2), (32.0, 3.2), (42.0, 4.6), (45.0, 9.4), (44.0, 18.0), (45.2, 27.0), (42.6, 33.8), (33.0, 34.8), (21.0, 34.0), (11.0, 35.0), (5.0, 33.0), (3.6, 25.0), (4.4, 16.0)]
    # Roots cut through in the far wall, pale ends.
    roots = [[(14.0, 9.4), (14.8, 11.4), (14.2, 12.8)], [(26.6, 9.0), (26.0, 11.2)], [(34.8, 9.6), (35.8, 11.2), (35.4, 13.0)]]
    return [
        dull(poly(spill, bevel=1.4, seed=150, **EARTH)),  # type: ignore[arg-type]
        box(x0, y0, x1, y1, bevel=0.0, material="Oil", colour=OUTLINE),
        box(x0 + 0.8, y0 + 0.8, x1 - 0.8, y0 + 7.0, bevel=0.0, material="Oil", colour=PALETTE["Oil"][0], seam=False),
        strokes([[(x0 + 1.2, y0 + 3.6), (17.0, y0 + 4.0)], [(20.0, y0 + 3.4), (33.0, y0 + 3.8)], [(36.0, y0 + 3.4), (x1 - 1.2, y0 + 3.8)]], PALETTE["Oil"][1], 0.3),
        strokes(roots, PALETTE["Wood"][1], 0.36),
    ]


def open_grave() -> list[Part]:
    """A grave dug and waiting, and what came out of it in a heap beside it. Flat on the floor."""
    heap = [
        dull(mound(53.0, 33.6, 9.6, 9.6, 0.6, seed=151, **EARTH)),  # type: ignore[arg-type]
        dull(mound(50.0, 37.0, 8.8, 6.4, 0.6, seed=152, **EARTH)),  # type: ignore[arg-type]
        dull(mound(57.0, 36.4, 6.0, 4.8, 0.6, seed=153, **EARTH)),  # type: ignore[arg-type]
        pebble(47.6, 32.6, 1.3), pebble(54.8, 27.6, 1.0), pebble(56.6, 33.6, 1.2),
    ]
    return [
        *_dug(),
        *heap,
        *tuft(4.6, 35.2, 4.4, -0.6, 154), *tuft(24.0, 36.6, 3.2, 0.2, 157), *tuft(39.6, 36.8, 4.4, 0.5, 160), *tuft(9.6, 4.8, 3.6, 0.0, 163),
    ]


# The Spade's grave (content/props/dug_grave): its plot, flat on the floor, and the heap standing beside it.
PLOT_W, PLOT_H = 48, 40
HEAP_W, HEAP_H = 48, 36
MARKING, HEAPING, CLOSING = 6, 6, 6
_SHARE = (0.0, 0.3, 0.62, 0.86, 1.0, 1.0)


def _turf(share: float, seed: int) -> list[Part]:
    """Turned earth, `share` of the plot across its middle."""
    w, h = 17.0 * share, 12.0 * share
    ring = [(24.0 + (w + 1.2 * math.sin(k * 2.3 + seed)) * math.cos(math.tau * k / 16), 19.0 + (h + 1.0 * math.sin(k * 1.7 + seed)) * math.sin(math.tau * k / 16)) for k in range(16)]
    return [dull(poly(ring, bevel=1.0, seed=150 + seed, **EARTH))]  # type: ignore[arg-type]


def plot_marking(frame: int) -> list[Part]:
    """A plot being marked out: a cut runs round it in the grass, then the turf inside it breaks."""
    corners = [(7.0, 7.0), (41.0, 7.0), (41.0, 31.0), (7.0, 31.0), (7.0, 7.0)]
    cuts = [[corners[k], corners[k + 1]] for k in range((2, 4, 4, 4, 4, 4)[frame])]
    parts: list[Part] = _turf((0.0, 0.0, 0.3, 0.55, 0.8, 1.0)[frame], 1) if frame >= 2 else []
    parts.append(strokes(cuts, PALETTE["Oil"][1], 1.3))
    parts.append(strokes(cuts, OUTLINE, 0.5))
    return parts


def plot_open() -> list[Part]:
    return _dug() + [*tuft(4.6, 35.2, 4.4, -0.6, 154), *tuft(24.0, 36.6, 3.2, 0.2, 157), *tuft(9.6, 4.8, 3.6, 0.0, 163)]


def plot_closing(frame: int) -> list[Part]:
    """The earth falls back in and is patted flat, neatly."""
    filled = _SHARE[frame]
    parts = _dug() if frame < CLOSING - 1 else _turf(1.0, 1)
    if 0.0 < filled and frame < CLOSING - 1:
        parts += _turf(0.95 * filled, 1)
    if frame == CLOSING - 1:
        # The back of a blade, twice.
        parts.append(strokes([[(17.0, 14.0), (17.0, 24.0)], [(31.0, 14.0), (31.0, 24.0)]], PALETTE["Oil"][0], 0.5))
    return parts


def _heap(share: float) -> list[Part]:
    """A heap of dug earth, `share` of its height, with stones, a bone and grass in it."""
    foot, tall = 34.0, 27.0 * share
    if share <= 0.0:
        return [pebble(20.0, foot, 1.2)]
    outline = [(3.0, 0.0), (6.0, 0.32), (11.0, 0.52), (15.0, 0.80), (20.0, 0.94), (25.0, 1.0), (30.0, 0.88), (35.0, 0.62), (40.0, 0.44), (44.0, 0.20), (45.0, 0.0)]
    parts: list[Part] = [dull(poly([(x, foot - tall * up) for x, up in outline], bevel=2.2, seed=171, **EARTH))]  # type: ignore[arg-type]
    for i, (x, up, r) in enumerate(((13.0, 0.30, 2.6), (22.0, 0.62, 2.2), (31.0, 0.50, 2.8), (37.0, 0.18, 2.2), (25.0, 0.22, 3.0))):
        # (Low, its clods lie on the grass, not under it.)
        y = min(foot - tall * up, foot - r * 0.8)
        parts.append(pebble(x, y, 1.7) if i in (1, 3) else dull(ball((x, y), r, r * 0.8, seed=172 + i, **EARTH)))  # type: ignore[arg-type]
    parts.append(rod((30.0, foot - tall * 0.74), (35.6, foot - tall * 0.80), 1.0, material="Bone"))
    parts += tuft(24.0, foot - tall * 0.97, 5.0 * share, 0.6, 178)
    return parts


def heap_rising(frame: int) -> list[Part]:
    """It is thrown up beside the grave in shovelfuls."""
    share = (0.18, 0.42, 0.68, 0.9, 1.06, 1.0)[frame]
    clods = [(9.0, 18.0), (16.0, 9.0), (24.0, 5.0), (30.0, 3.6)][frame:frame + 2] if frame < 4 else []
    return _heap(share) + [dull(ball((x, y), 2.4, 2.0, seed=180, **EARTH)) for x, y in clods]  # type: ignore[arg-type]


def heap_falling(frame: int) -> list[Part]:
    """It slumps and runs back into its grave."""
    share = (0.86, 0.62, 0.38, 0.2, 0.08, 0.0)[frame]
    return [sr.moved(part, -0.5 * frame, 0.0) for part in _heap(share)] if share > 0.0 else _heap(0.0)


HUT_W, HUT_H = 160, 80


def hut_floor() -> list[Part]:
    """What is left of a hut, seen from above: its boards on the bare earth, some rotted short, some
    gone, the stubs of its corner posts, and the spade of whoever dug here. Flat on the floor."""
    bed = [(7.0, 9.0), (30.0, 6.0), (72.0, 7.4), (118.0, 5.6), (152.0, 8.6), (154.4, 40.0), (152.0, 58.0), (153.6, 73.6), (120.0, 77.0), (84.0, 75.4), (40.0, 77.2), (8.0, 74.6), (5.6, 54.0), (7.8, 36.0)]
    # Each board: its row, where it starts and ends (two in a row are one broken in the middle).
    boards = [(0, 14.0, 92.0), (0, 101.0, 146.0), (1, 12.0, 147.0), (2, 13.0, 58.0), (2, 69.0, 147.6), (3, 12.4, 146.4), (4, 27.0, 148.0), (5, 12.0, 118.0), (5, 129.0, 147.0), (6, 13.6, 139.0)]
    parts: list[Part] = [dull(poly(bed, bevel=1.4, seed=210, **EARTH))]  # type: ignore[arg-type]
    for at, (row, x0, x1) in enumerate(boards):
        y0 = 10.0 + row * 9.4
        y1 = y0 + 8.4
        # Its ends broken off in splinters, each board's its own.
        jag = [1.6 * math.sin(at * 2.3 + k * 1.9) for k in range(6)]
        ends = [(x0 + jag[0], y0), (x1 + jag[1], y0), (x1 - 2.4 + jag[2], y0 + 3.2), (x1 + jag[3], y0 + 5.6), (x1 - 1.4, y1), (x0 + 1.2, y1), (x0 + 2.4 + jag[4], y0 + 5.4), (x0 + jag[5], y0 + 3.0)]
        parts.append(tarnished(poly(ends, bevel=0.7, seed=211 + at, **WOOD)))  # type: ignore[arg-type]
        nails = [(x0 + 5.0, y0 + 4.4), (x1 - 5.4, y0 + 4.4)]
        parts += [strokes([[(x, y), (x + 0.4, y)]], OUTLINE, 0.5) for x, y in nails]
        # The grain, long and broken off.
        length = x1 - x0
        grain = [[(x0 + length * a, y0 + v), (x0 + length * b, y0 + v + 0.4)] for a, b, v in ((0.12, 0.36, 2.6), (0.44, 0.71, 6.2), (0.62, 0.9, 3.0))]
        parts.append(strokes(grain, PALETTE["Wood"][0], 0.26))
    posts = [(12.0, 12.0), (147.6, 11.6), (12.6, 70.0), (147.0, 70.4)]
    for at, (x, y) in enumerate(posts):
        parts += [box(x - 4.4, y - 4.4, x + 4.4, y + 4.4, bevel=1.0, corner=1.0, seed=230 + at, **WOOD), strokes([_arc((x, y), 2.0, 0.4, 5.4)], PALETTE["Wood"][0], 0.3)]  # type: ignore[arg-type]
    spade = [
        rod((74.0, 47.6), (102.0, 38.4), 1.1, seed=240, **WOOD),  # type: ignore[arg-type]
        rod((101.4, 35.6), (103.4, 41.2), 1.1, seed=241, **WOOD),  # type: ignore[arg-type]
        poly([(75.2, 44.2), (77.2, 50.0), (68.0, 53.4), (62.6, 52.6), (65.4, 47.8)], bevel=0.9, **IRON),  # type: ignore[arg-type]
    ]
    return parts + spade + [
        *tuft(18.0, 58.4, 4.4, -0.4, 250), *tuft(23.0, 58.8, 3.2, 0.4, 253), *tuft(63.4, 39.0, 4.6, 0.2, 256), *tuft(96.8, 20.0, 4.0, -0.3, 259),
        *tuft(123.4, 69.4, 4.6, 0.3, 262), *tuft(139.6, 74.0, 3.8, 0.4, 265), *tuft(22.0, 75.4, 4.2, -0.4, 268), *tuft(86.8, 74.4, 3.4, 0.3, 271),
        pebble(65.0, 34.0, 1.2), pebble(124.4, 63.4, 1.0), pebble(130.0, 74.6, 1.1),
    ]


FENCE_W, FENCE_H = 64, 40
IRON = dict(material="Stone", raised=True)


def _spear(x: float, top: float, foot: float) -> list[Part]:
    """An upright of the fence under its spearhead."""
    return [
        rod((x, top + 4.0), (x, foot), 0.95, **IRON),  # type: ignore[arg-type]
        poly([(x, top), (x + 2.0, top + 3.4), (x + 0.9, top + 5.2), (x - 0.9, top + 5.2), (x - 2.0, top + 3.4)], bevel=0.6, **IRON),  # type: ignore[arg-type]
    ]


def _fence_grass() -> list[Part]:
    return [part for x, h, at in ((3.0, 4.6, 170), (15.0, 3.2, 173), (27.0, 5.0, 176), (41.0, 3.4, 179), (52.0, 4.8, 182), (60.0, 3.4, 185)) for part in tuft(x, 38.8, h, 0.4, at)]


def _rail(points: list[Point]) -> Part:
    return spine(points, 1.05, 1.05, seed=171, **IRON)  # type: ignore[arg-type]


BARS = [4.0 + 8.0 * i for i in range(8)]


def fence() -> list[Part]:
    """A run of iron fence, 64 across, so runs of it stand side by side as one."""
    return [part for x in BARS for part in _spear(x, 7.0 if (x - 4.0) % 16.0 else 4.6, 38.0)] + [_rail([(1.4, 15.0), (62.6, 15.0)]), _rail([(1.4, 32.0), (62.6, 32.0)])] + _fence_grass()


def fence_bent() -> list[Part]:
    """The same run where something went through it: its middle pushed out of line, a bar gone, one
    lying in the grass, its rails bowed and one snapped."""
    bend = {0: (0.0, 0.0), 1: (0.02, 0.0), 2: (-0.10, 1.0), 3: (-0.34, 4.0), 5: (0.40, 3.4), 6: (0.12, 0.6), 7: (0.0, 0.0)}
    parts: list[Part] = []
    for i, (turn, drop) in bend.items():
        x = BARS[i]
        parts += about(_spear(x, (7.0 if i % 2 else 4.6) + drop, 38.0), (x, 38.0), 0.0, 0.0, turn)
    return parts + [
        _rail([(1.4, 15.0), (12.0, 15.0), (17.0, 16.4), (22.4, 20.6), (27.0, 26.2)]),
        _rail([(62.6, 15.0), (53.0, 15.0), (49.0, 16.8), (47.4, 20.4)]),
        _rail([(1.4, 32.0), (20.0, 32.0), (30.0, 34.0), (38.0, 33.6), (46.0, 32.0), (62.6, 32.0)]),
        *about(_spear(0.0, 0.0, 26.0), (0.0, 13.0), 34.0, 23.6, 1.42),
        *_fence_grass(),
    ]


SIDE_W, SIDE_H = 16, 80


def fence_side() -> list[Part]:
    """The fence running away from you, 64 deep: its uprights one behind the other, its rails'
    edges between them."""
    parts: list[Part] = []
    for i in range(8):
        foot = 22.0 + 8.0 * i
        if i:
            parts += [_rail([(8.0, foot - 31.0 + 17.0), (8.0, foot - 23.0 + 17.0)])]
        parts += _spear(8.0, foot - (17.0 if i % 2 else 19.6), foot)
    return parts + tuft(4.0, 78.8, 4.6, -0.4, 191) + tuft(12.4, 78.8, 3.4, 0.4, 194) + tuft(3.6, 51.0, 3.6, -0.4, 197) + tuft(12.4, 34.0, 3.4, 0.4, 200)


TREE_W, TREE_H = 80, 96


def _branch(points: list[Point], r0: float, r1: float, seed: int) -> Part:
    return spine(points, r0, r1, seed=seed, **WOOD)  # type: ignore[arg-type]


def bare_tree() -> list[Part]:
    """A dead tree that grew leaning from the wind, a hollow in its trunk; somebody has hung three
    keepsakes of the buried from its branches."""
    twigs = [
        ([(15.6, 27.0), (10.0, 24.0), (6.4, 18.6)], 1.0, 0.45), ([(18.0, 23.0), (15.0, 16.6), (16.0, 11.0)], 1.0, 0.45),
        ([(30.0, 22.4), (25.4, 16.0), (25.0, 8.6)], 1.2, 0.45), ([(34.4, 14.0), (39.0, 9.0), (39.6, 4.0)], 1.0, 0.45),
        ([(57.0, 26.4), (57.6, 18.0), (54.0, 11.4)], 1.2, 0.45), ([(63.6, 23.0), (70.0, 22.0), (74.4, 17.6)], 1.0, 0.45),
        ([(60.0, 25.0), (65.6, 29.4), (71.4, 30.4)], 0.9, 0.45), ([(24.0, 35.4), (18.0, 38.4), (12.0, 37.8)], 1.1, 0.45),
        ([(49.4, 36.0), (46.0, 28.0), (47.0, 20.6)], 1.2, 0.45),
    ]
    parts = [_branch(points, r0, r1, 210 + i) for i, (points, r0, r1) in enumerate(twigs)]
    parts += [
        _branch([(37.0, 52.0), (35.0, 42.0), (31.6, 30.0), (32.0, 20.0), (35.4, 9.6)], 3.6, 0.8, 221),
        _branch([(37.0, 54.0), (29.6, 42.4), (22.0, 33.6), (16.6, 25.0), (18.6, 17.0)], 3.4, 0.7, 222),
        _branch([(41.0, 56.0), (45.6, 44.0), (53.0, 33.0), (59.6, 25.6), (66.0, 13.0)], 3.8, 0.7, 223),
        # Its roots, gripping the ground.
        _branch([(38.0, 84.0), (30.0, 88.4), (21.0, 91.6)], 3.0, 0.9, 224),
        _branch([(43.0, 84.0), (51.0, 88.4), (60.0, 91.0)], 3.0, 0.9, 225),
        _branch([(40.0, 84.0), (38.0, 90.0), (34.0, 93.4)], 3.0, 1.2, 226),
        _branch([(42.0, 84.0), (45.4, 90.0), (47.0, 93.2)], 2.8, 1.1, 227),
        spine([(41.0, 87.0), (42.6, 76.0), (39.4, 65.0), (39.0, 52.0)], 6.2, 4.6, seed=228, seam=False, **WOOD),  # type: ignore[arg-type]
        # A hollow, and the knots and splits of an old trunk.
        ball((40.6, 66.4), 2.5, 3.8, colour=OUTLINE),
        strokes([_arc((40.4, 66.2), 4.3, 130.0, 300.0, 10)], PALETTE["Wood"][2], 0.36),
        strokes([[(36.8, 82.0), (38.2, 76.0), (36.8, 72.0)], [(44.6, 84.0), (45.0, 77.6), (43.6, 73.4)], [(37.0, 58.4), (38.0, 53.0), (36.6, 48.6)]], PALETTE["Wood"][0], 0.4),
    ]
    # The keepsakes: a gold ring, a bone bead, a strip of cloth.
    parts += [
        strokes([[(12.4, 38.2), (12.4, 45.0)], [(66.0, 29.8), (66.0, 38.4)]], PALETTE["Bone"][0], 0.36),
        ring((12.4, 47.4), 2.7, 1.3, material="Spark", glint=True),
        ball((66.0, 40.2), 1.8, 2.1, material="Bone", surface="pores", glint=True),
        poly([(50.6, 34.0), (53.6, 34.6), (53.2, 45.4), (51.8, 43.8), (50.2, 45.8)], bevel=0.5, material="Skin", surface="grain", seed=229),
    ]
    return parts + tuft(26.0, 94.0, 5.0, -0.6, 230) + tuft(53.6, 94.2, 5.4, 0.6, 233) + tuft(41.0, 95.0, 3.6, 0.2, 236)


LANTERN_W, LANTERN_H = 32, 56
LANTERN_FRAMES = 8


def _lantern(x: float, y: float) -> list[Part]:
    """An iron lantern hung at (x, y), its glass dark (its flame is a layer of its own)."""
    return [
        strokes([[(x, y - 2.0), (x, y + 1.0)]], PALETTE["Stone"][2], 0.5),
        poly([(x, y), (x + 5.3, y + 4.6), (x - 5.3, y + 4.6)], bevel=0.7, **IRON),  # type: ignore[arg-type]
        box(x - 4.7, y + 4.4, x + 4.7, y + 15.8, bevel=0.0, material="Ice", colour=PALETTE["Ice"][0]),
        box(x - 4.7, y + 4.4, x - 3.3, y + 15.8, bevel=0.4, **IRON),  # type: ignore[arg-type]
        box(x + 3.3, y + 4.4, x + 4.7, y + 15.8, bevel=0.4, **IRON),  # type: ignore[arg-type]
        box(x - 5.9, y + 15.4, x + 5.9, y + 17.8, bevel=0.6, corner=0.5, **IRON),  # type: ignore[arg-type]
    ]


def _cold_flame(frame: int, x: float, foot: float) -> list[Part]:
    """A cold flame standing at (x, foot), a loop of LANTERN_FRAMES: it leans, thins and fills out again."""
    phase = math.tau * frame / LANTERN_FRAMES
    lean, tall = 0.7 * math.sin(phase), 0.8 * math.sin(phase * 2.0 + 0.8)
    return [
        poly([(x - 2.4, foot - 0.8), (x - 2.2, foot - 3.2), (x - 0.9 + lean * 0.5, foot - 5.8), (x + lean, foot - 8.6 - tall), (x + 1.2 + lean * 0.4, foot - 5.4), (x + 2.3, foot - 3.0), (x + 2.4, foot - 0.8), (x, foot)], bevel=0.0, material="Ice", colour=PALETTE["Ice"][1], seam=False),
        poly([(x - 1.2, foot - 1.0), (x - 0.7 + lean * 0.3, foot - 3.6), (x + lean * 0.7, foot - 5.8 - tall * 0.6), (x + 0.9 + lean * 0.2, foot - 3.4), (x + 1.2, foot - 1.0)], bevel=0.0, material="Ice", colour=PALETTE["Ice"][2], seam=False),
    ]


def lantern_post() -> list[Part]:
    """An iron crook in the ground with a lantern hung from it (`lantern_flame` in its glass)."""
    return [
        spine([(10.0, 51.0), (10.0, 14.0)] + _arc((15.4, 11.0), 5.6, 160.0, 352.0, 14), 1.5, 1.0, seed=241, **IRON),  # type: ignore[arg-type]
        ball((10.0, 27.0), 2.3, 1.6, **IRON),  # type: ignore[arg-type]
        ball((10.0, 43.0), 2.3, 1.6, **IRON),  # type: ignore[arg-type]
        *_lantern(20.9, 12.6),
        *_earth(10.0, 53.6, 7.2, 3.8, 242),
    ]


def lantern_flame(frame: int) -> list[Part]:
    """The cold flame in its glass."""
    return _cold_flame(frame, 20.9, 27.2)


# --- the Grave Lantern --------------------------------------------------------------------------

# Where its lantern hangs, and its burl (its sprite's units, STAFF_W by STAFF_H).
HUNG: Point = (21.6, 12.4)
LANTERN_BURL: Point = (10.4, 25.0)
# A frame of its flame, cut to it.
FLAME_W, FLAME_H = 8, 12


def grave_lantern() -> dict[str, LoosePart]:
    """A foe: a shepherd's crook that walked its flock home by night, whole to its worn tip, the
    lantern still on it, in the parts it moves by. Its burl is bare: the game's `Face` opens its eyes there."""
    x = LANTERN_BURL[0]
    ribbon = _shift(_ribbon(), x, 26.0)
    return {
        "crook": raised([
            spine([(x, 24.0), (x, 13.0)] + _arc((x + 5.6, 10.6), 5.6, 180.0, 368.0, 14), 2.1, 1.3, seed=251, **WOOD),  # type: ignore[arg-type]
            # Rings of iron it was mended with, and the hook its lantern swings on.
            *about(_band(0.0, "Stone"), (0.0, 0.0), x, 16.0),
        ], (10.5, 22.0)),
        "lantern": raised([unshadowed(part) for part in _lantern(*HUNG)], (21.5, 10.5), "crook"),
        "glare": raised([poly([(HUNG[0] - 3.4, 17.0), (HUNG[0] + 3.4, 17.0), (HUNG[0] + 3.4, 27.8), (HUNG[0] - 3.4, 27.8)], bevel=0.0, material="Ice", colour=PALETTE["Ice"][1])], (21.5, 22.5), "lantern"),
        "tails": raised(ribbon[:2], (12.5, 35.0)),
        "pole": raised([
            rod((x, 24.0), (x, 41.4), 2.1, 2.0, seed=252, **WOOD),  # type: ignore[arg-type]
            unshadowed(poly([(x - 1.9, 40.6), (x + 1.9, 40.6), (x + 0.5, 45.8), (x - 0.5, 45.8)], bevel=0.6, **IRON)),  # type: ignore[arg-type]
            ball(LANTERN_BURL, 5.3, 3.9, lean=0.7, material="Wood"),
            ribbon[2],
        ], (10.5, 46.0)),
    }


def grave_lantern_flame(frame: int) -> list[Part]:
    """The flame in its glass: a layer of its own, which burns low while its staff recharges."""
    return _cold_flame(frame, FLAME_W / 2.0, FLAME_H - 1.0)


# --- the files ----------------------------------------------------------------------------------

Look = tuple[Callable[[int], list[Part] | Canvas], int, int, int]


def looks() -> dict[Path, Look]:
    """Every file: its parts by frame (or the frame, drawn), its frames, and one frame's size in world units."""
    out: dict[Path, Look] = {}

    def still(path: Path, draw: Callable[[], list[Part] | Canvas], w: int, h: int) -> None:
        out[path] = (lambda _frame: draw(), 1, w, h)

    for head in KINK:
        still(PROPS / f"broken_{head}_stuck/still@2x.png", lambda h=head: stuck(h), STAFF_W, STAFF_H)
        still(PROPS / f"broken_{head}_lying/still@2x.png", lambda h=head: lying(h), LYING_W, LYING_H)
    out[ENEMIES / "grave_lantern/flame@2x.png"] = (grave_lantern_flame, LANTERN_FRAMES, FLAME_W, FLAME_H)
    for head, lean in LEAN.items():
        still(PROPS / f"broken_{head}_leaning/still@2x.png", lambda h=head, a=lean: leaning(h, a), LEANING_W, LEANING_H)
    for shape in STONES:
        folder = PROPS / f"tombstone_{shape}"
        still(folder / "intact@2x.png", lambda s=shape: tomb_intact(s), TOMB_W, TOMB_H)
        out[folder / "cracking@2x.png"] = (lambda f, s=shape: tomb_cracking(s, f), CRACKING, TOMB_W, TOMB_H)
        out[folder / "splitting@2x.png"] = (lambda f, s=shape: tomb_splitting(s, f), SPLITTING, TOMB_W, TOMB_H)
        out[folder / "falling@2x.png"] = (lambda f, s=shape: tomb_falling(s, f), FALLING, TOMB_W, TOMB_H)
    for shape in SETTLED:
        folder = PROPS / f"tombstone_{shape}"
        still(folder / "intact@2x.png", lambda s=shape: tomb_settled(s, 0), TOMB_W, TOMB_H)
        out[folder / "cracking@2x.png"] = (lambda f, s=shape: tomb_settled(s, f), CRACKING, TOMB_W, TOMB_H)
    out[PROPS / "tombstone_mourner/light@2x.png"] = (grave_light, LANTERN_FRAMES, TOMB_W, TOMB_H)
    still(PROPS / "staff_stump/still@2x.png", stump, 16, 24)
    still(PROPS / "open_grave/still@2x.png", open_grave, GRAVE_W, GRAVE_H)
    dug = PROPS / "dug_grave"
    out[dug / "marking@2x.png"] = (plot_marking, MARKING, PLOT_W, PLOT_H)
    still(dug / "plot@2x.png", plot_open, PLOT_W, PLOT_H)
    out[dug / "closing@2x.png"] = (plot_closing, CLOSING, PLOT_W, PLOT_H)
    out[dug / "rising@2x.png"] = (heap_rising, HEAPING, HEAP_W, HEAP_H)
    out[dug / "falling@2x.png"] = (heap_falling, HEAPING, HEAP_W, HEAP_H)
    still(PROPS / "hut_floor/still@2x.png", hut_floor, HUT_W, HUT_H)
    still(PROPS / "iron_fence/still@2x.png", fence, FENCE_W, FENCE_H)
    still(PROPS / "iron_fence_bent/still@2x.png", fence_bent, FENCE_W, FENCE_H)
    still(PROPS / "iron_fence_side/still@2x.png", fence_side, SIDE_W, SIDE_H)
    still(PROPS / "bare_tree/still@2x.png", bare_tree, TREE_W, TREE_H)
    still(PROPS / "iron_lantern/post@2x.png", lantern_post, LANTERN_W, LANTERN_H)
    out[PROPS / "iron_lantern/flame@2x.png"] = (lantern_flame, LANTERN_FRAMES, LANTERN_W, LANTERN_H)
    return out


# Light, not a thing: flat colours laid over a prop's own art, with no outline of their own.
LIGHTS = {PROPS / "iron_lantern/flame@2x.png", ENEMIES / "grave_lantern/flame@2x.png", PROPS / "tombstone_mourner/light@2x.png"}


# The files drawn so far in this process (the tests read each several times).
_drawn: dict[Path, Canvas] = {}


def picture(path: Path) -> Canvas:
    """The file `path` drawn: its frames side by side."""
    if path not in _drawn:
        _drawn[path] = _draw(path)
    return _drawn[path]


def draw_all(paths: list[Path]) -> None:
    """Draw `paths` side by side, a process a core, for `picture` to hand out."""
    missing = [path for path in paths if path not in _drawn]
    if len(missing) < 2:
        return
    with ProcessPoolExecutor() as pool:
        _drawn.update(zip(missing, pool.map(_draw, missing)))


def _draw(path: Path) -> Canvas:
    draw, count, w, h = looks()[path]
    out = Canvas(w * sr.DETAIL * count, h * sr.DETAIL)
    for i in range(count):
        frame = draw(i)
        out.blit(frame if isinstance(frame, Canvas) else sr.draw(frame, w, h, outline=path not in LIGHTS), i * w * sr.DETAIL, 0)
    return out


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("names", nargs="*", help="only these (a prop's or an enemy's folder name)")
    args = parser.parse_args(argv)
    every = list(looks())
    unknown = [n for n in args.names if n not in {path.parent.name for path in every}]
    if unknown:
        parser.error(f"no such prop or enemy: {', '.join(unknown)}")
    asked = [path for path in every if not args.names or path.parent.name in args.names]
    draw_all(asked)
    status = 0
    for path in asked:
        data = picture(path).png()
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/graveyard_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
