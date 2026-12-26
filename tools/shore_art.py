#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The beach's and the jungle's props, drawn at 2x detail from their own shapes (docs/milestones/third-place.md, BJ2):
palms, a great trunk with creepers, a rock the tide left, a sandcastle, shells, a fern and broad leaves.

What stands and stops a shot (`palm`, `great_trunk`, `beach_rock`) is drawn darker and heavier than what only lies there.

    tools/shore_art.py            # writes every file
    tools/shore_art.py --check    # fails when a file differs from what the rules draw
    tools/shore_art.py palm       # only these (a prop's folder name)
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from graveyard_art import WOOD, about, clipped, inside, pebble, strokes, tuft  # noqa: E402
from prop_art import STONE, mound, spine  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
Point = tuple[float, float]
LEAF = dict(material="Leaf")
SAND = dict(material="Skin", surface="pores")


# The shore's own shades of three materials (docs/milestones/third-place.md, "White noon, green cave"): leaves
# greener and deeper than the palette's dull olive, sun-bleached wood, sea-blue rock with a pale top. Its props alone wear
# them: they stand nowhere else.
SHORE = {
    "Leaf": ("#1b4a34", "#46823e", "#b6cc58"),
    "Wood": ("#3d2a2e", "#7a4a35", "#c08a58"),
    "Stone": ("#39405c", "#69708c", "#b0b2ba"),
}
_WORN = {was: now for name, ramp in SHORE.items() for was, now in zip(PALETTE[name], ramp)}


def _along(points: list[Point], t: float) -> tuple[Point, Point]:
    """The point `t` (0 to 1) along the line `points`, and which way it runs there."""
    lengths = [math.dist(a, b) for a, b in zip(points, points[1:])]
    left = t * sum(lengths)
    for (a, b), length in zip(zip(points, points[1:]), lengths):
        if left <= length:
            k = left / length
            return (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k), ((b[0] - a[0]) / length, (b[1] - a[1]) / length)
        left -= length
    a, b = points[-2:]
    return b, ((b[0] - a[0]) / lengths[-1], (b[1] - a[1]) / lengths[-1])


def _bend(start: Point, over: Point, end: Point, steps: int = 12) -> list[Point]:
    """A curve from `start` to `end`, drawn toward `over`."""
    return [
        ((1 - t) ** 2 * start[0] + 2 * t * (1 - t) * over[0] + t * t * end[0], (1 - t) ** 2 * start[1] + 2 * t * (1 - t) * over[1] + t * t * end[1])
        for t in (i / steps for i in range(steps + 1))
    ]


def frond(start: Point, over: Point, end: Point, wide: float, shade: int = 1) -> list[Part]:
    """A palm's leaf: a rib along a curve, its fringe cut into fingers that hang from it on both sides."""
    rib = _bend(start, over, end)
    count = 9
    upper: list[Point] = []
    lower: list[Point] = []
    for i in range(count + 1):
        t = i / count
        (x, y), (dx, dy) = _along(rib, t)
        reach = wide * math.sin(math.pi * min(0.16 + 0.84 * t, 1.0)) ** 0.7 + 0.5
        # A finger's tip leans on toward the leaf's end and sinks; the cut beside it comes back to the rib.
        for side, line in ((-1.0, upper), (1.0, lower)):
            line.append((x - dy * side * 0.7, y + dx * side * 0.7))
            line.append((x - dy * side * reach + dx * 2.6, y + dx * side * reach + dy * 2.6 + reach * 0.25))
    return [
        poly([*upper, end, *reversed(lower)], bevel=0.7, colour=PALETTE["Leaf"][shade], **LEAF),  # type: ignore[arg-type]
        strokes([rib], PALETTE["Leaf"][min(shade + 1, 2)], 0.4),
    ]


PALM_W, PALM_H = 96, 112


def palm(lean: float) -> list[Part]:
    """A palm bent by the wind off the sea (`lean`: -1 or 1), its trunk in rings, its crown over it."""
    foot, top = (48.0 - 6.0 * lean, 104.0), (48.0 + 7.0 * lean, 38.0)
    trunk = _bend(foot, (48.0 - 9.0 * lean, 66.0), top)
    x, y = top
    behind = [((-20.0, -20.0), (-33.0, -5.0)), ((17.0, -22.0), (32.0, -9.0)), ((-3.0, -24.0), (-9.0, -33.0)), ((8.0, -23.0), (15.0, -31.0))]
    before = [((-25.0, -8.0), (-36.0, 17.0)), ((25.0, -9.0), (36.0, 14.0)), ((-13.0, 1.0), (-20.0, 27.0)), ((15.0, 0.0), (21.0, 26.0))]
    parts: list[Part] = []
    for over, end in behind:
        parts += frond((x, y), (x + over[0], y + over[1]), (x + end[0], y + end[1]), 5.2, 0)
    parts += [rod((foot[0] + s * 1.0, 103.0), (foot[0] + s * 7.4, 107.4), 2.4, 0.9, **WOOD) for s in (-1.0, 1.0)]  # type: ignore[arg-type]
    parts.append(spine(trunk, 4.6, 3.0, seed=31, **WOOD))  # type: ignore[arg-type]
    # The rings old leaves left on it.
    rings = []
    for i in range(1, 11):
        (px, py), (dx, dy) = _along(trunk, i / 11.5)
        half = 4.6 - 1.6 * i / 11.5 - 0.7
        rings.append([(px - dy * half, py + dx * half + 0.0), (px + dx * -1.2, py - dy * 1.2), (px + dy * half, py - dx * half)])
    parts.append(strokes(rings, PALETTE["Wood"][0], 0.38))
    for over, end in before:
        parts += frond((x, y), (x + over[0], y + over[1]), (x + end[0], y + end[1]), 5.6, 1)
    parts += [ball((x + cx, y + cy), 3.3, 3.5, material="Wood", surface="grain", glint=True) for cx, cy in ((-3.6, 4.4), (3.4, 4.8), (0.0, 7.0))]
    return parts + tuft(foot[0] - 9.0, 107.0, 4.6, -0.5, 41) + tuft(foot[0] + 9.6, 107.4, 4.0, 0.6, 44)


TRUNK_W, TRUNK_H = 80, 112


def great_trunk() -> list[Part]:
    """What is left of a very great tree: ribbed roots like walls, creepers round it, its trunk its top
    long gone in some storm."""
    bark = dict(material="Wood", surface="grain")
    parts: list[Part] = []
    # Its roots, standing out like boards.
    for a, b, r0, r1, seed in (
        ((30.0, 84.0), (9.0, 104.0), 6.4, 2.0, 51), ((50.0, 84.0), (71.0, 103.0), 6.4, 2.0, 52),
        ((34.0, 88.0), (24.0, 107.4), 6.0, 2.2, 53), ((47.0, 88.0), (56.0, 107.2), 6.0, 2.2, 54),
    ):
        parts.append(spine(_bend(a, (a[0] + (b[0] - a[0]) * 0.35, b[1] - 6.0), b), r0, r1, seed=seed, **bark))  # type: ignore[arg-type]
    # Its trunk, broken off by some old storm.
    snag = [(20.0, 14.0), (25.0, 7.0), (29.0, 11.0), (34.0, 3.6), (39.0, 10.0), (44.0, 4.4), (48.0, 9.6), (53.0, 6.0), (60.0, 15.0), (60.0, 106.0), (20.0, 106.0)]
    parts.append(clipped(spine([(40.0, 101.0), (40.0, 80.0), (40.0, 40.0), (40.0, 2.0)], 16.6, 14.8, seed=55, **bark), lambda x, y: inside(snag, x, y)))  # type: ignore[arg-type]
    # The bark's long folds, a knot, moss on the side the light is not.
    folds = [_bend((31.0, 14.0), (29.0, 50.0), (31.0, 94.0)), _bend((38.0, 14.0), (40.4, 46.0), (36.6, 99.0)), _bend((47.0, 13.0), (45.0, 52.0), (49.0, 97.0)), _bend((52.0, 14.0), (52.6, 50.0), (54.0, 88.0))]
    parts.append(strokes(folds, PALETTE["Wood"][0], 0.6))
    parts.append(strokes([[(p[0] - 1.1, p[1]) for p in fold] for fold in folds[:2]], PALETTE["Wood"][2], 0.36))
    parts += [ball((43.0, 58.0), 3.6, 5.0, material="Wood"), ball((43.2, 58.2), 1.9, 3.0, colour=OUTLINE)]
    parts += [ball(at, rx, ry, material="Leaf", surface="pores") for at, rx, ry in (((52.6, 78.0), 4.0, 6.0), ((27.0, 90.0), 5.0, 3.6), ((55.0, 88.0), 3.6, 4.4))]
    # A creeper winding up it, its leaves in pairs.
    creeper = [(60.0, 98.0), (48.0, 86.0), (30.0, 74.0), (25.6, 62.0), (36.0, 50.0), (54.0, 40.0), (55.0, 28.0), (42.0, 20.0), (28.0, 16.0)]
    parts.append(spine(creeper, 1.5, 1.1, seed=57, colour=PALETTE["Leaf"][0], **LEAF))  # type: ignore[arg-type]
    for i in range(13):
        (x, y), (dx, dy) = _along(creeper, (i + 0.5) / 13)
        side = 1.0 if i % 2 else -1.0
        tip = (x - dy * side * 5.6 + dx * 1.6, y + dx * side * 5.6 + 2.0)
        mid = ((x + tip[0]) / 2, (y + tip[1]) / 2)
        parts.append(poly([(x, y), (mid[0] + dx * 2.2, mid[1] + dy * 2.2), tip, (mid[0] - dx * 2.2, mid[1] - dy * 2.2)], bevel=0.5, colour=PALETTE["Leaf"][2 if i % 3 == 0 else 1], **LEAF))  # type: ignore[arg-type]
    return parts + tuft(14.0, 108.0, 6.0, -0.5, 61) + tuft(66.0, 107.6, 6.4, 0.6, 64) + tuft(41.0, 109.0, 4.4, 0.1, 67)


ROCK_W, ROCK_H = 64, 48


def beach_rock(kind: int) -> list[Part]:
    """A rock the sea rounded, weed over its shoulder and limpets on its side."""
    points: list[Point] = [(7.0, 39.0), (5.6, 29.0), (12.0, 17.0), (24.0, 8.4), (37.0, 7.0), (49.0, 13.6), (57.6, 25.0), (58.6, 37.0), (52.0, 42.4), (32.0, 44.0), (13.0, 42.6)]
    if kind == 1:
        points = [(64.0 - x, y + (3.0 if y < 20.0 else 0.0)) for x, y in points]
    s = 1.0 if kind == 0 else -1.0
    at = lambda x: x if kind == 0 else 64.0 - x  # noqa: E731
    parts: list[Part] = [
        poly(points, bevel=4.0, seed=71 + kind, **STONE),  # type: ignore[arg-type]
        strokes([[(at(24.0), 13.0), (at(28.0), 20.0), (at(25.0), 27.0)], [(at(45.0), 18.0), (at(41.0), 26.0), (at(43.0), 34.0)]], PALETTE["Stone"][0], 0.5),
        poly([(at(34.0), 10.6), (at(46.0), 14.0), (at(52.0), 24.0), (at(48.6), 35.0), (at(46.6), 25.0), (at(43.0), 32.0), (at(41.0), 21.0), (at(37.0), 25.0)], bevel=0.8, **LEAF),  # type: ignore[arg-type]
        strokes([_bend((at(38.0), 13.0), (at(46.0), 17.0), (at(48.6), 29.0))], PALETTE["Leaf"][2], 0.4),
    ]
    parts += [mound(at(x), y, 2.6, 2.4, 0.4, material="Bone") for x, y in ((14.0, 34.0), (19.0, 38.0), (18.0, 30.6))]
    return parts + [pebble(32.0 - s * 25.0, 44.0, 1.8), pebble(32.0 + s * 22.0, 44.6, 1.4)]


CASTLE_W, CASTLE_H = 48, 48


def sandcastle() -> list[Part]:
    """What somebody built on holiday: a keep and two towers, a moat's bank, a leaf for a flag. One tower is going."""
    def tower(x: float, top: float, r: float) -> list[Part]:
        teeth = [box(x - r + i * (2 * r / 3.0) - 0.2, top - 2.4, x - r + i * (2 * r / 3.0) + 1.5, top + 1.0, bevel=0.4, **SAND) for i in range(3)]  # type: ignore[arg-type]
        return [*teeth, poly([(x - r, top), (x + r, top), (x + r + 1.2, 38.0), (x - r - 1.2, 38.0)], bevel=0.9, **SAND)]  # type: ignore[arg-type]

    return [
        mound(24.0, 43.0, 20.0, 8.0, 0.6, **SAND),
        *tower(24.0, 16.0, 5.2),
        *tower(12.6, 24.0, 4.2),
        poly([(32.0, 27.0), (36.0, 25.4), (39.4, 30.0), (41.6, 38.6), (31.0, 38.6)], bevel=0.9, **SAND),  # type: ignore[arg-type]
        ball((24.0, 34.0), 2.2, 3.6, colour=OUTLINE),
        ball((12.6, 30.4), 0.9, 1.3, colour=PALETTE["Skin"][0]),
        rod((24.0, 15.0), (24.0, 5.0), 0.6, 0.5, **WOOD),  # type: ignore[arg-type]
        poly([(24.4, 5.0), (31.0, 6.6), (24.4, 9.6)], bevel=0.5, **LEAF),  # type: ignore[arg-type]
        mound(35.0, 41.0, 2.4, 2.6, 0.5, material="Bone"),
    ]


SHELLS_W, SHELLS_H = 32, 16


def shells(kind: int) -> list[Part]:
    """What the last tide left: a fan and a whorl, or a starfish."""
    if kind == 0:
        fan = [(5.0, 12.0), (3.4, 7.6), (6.0, 4.4), (9.4, 3.4), (12.8, 4.6), (15.0, 7.8), (13.0, 12.0), (9.2, 13.4)]
        return [
            poly(fan, bevel=0.7, material="Bone"),
            strokes([[(9.2, 12.4), (x, y)] for x, y in ((5.4, 7.4), (8.0, 5.2), (11.0, 5.4), (13.0, 8.0))], PALETTE["Bone"][0], 0.34),
            spine([(20.0, 11.8), (23.4, 9.6), (27.6, 7.4)], 2.5, 0.7, seed=81, material="Skin"),
            strokes([[(21.4, 9.0), (22.4, 12.0)], [(23.8, 8.2), (24.8, 10.4)]], PALETTE["Skin"][0], 0.34),
        ]
    points: list[Point] = []
    for i in range(10):
        r = 6.4 if i % 2 == 0 else 2.5
        turn = -math.pi / 2 + 0.3 + i * math.pi / 5
        points.append((15.0 + r * 1.1 * math.cos(turn), 8.0 + r * 0.95 * math.sin(turn)))
    return [poly(points, bevel=0.9, material="Fire", surface="pores"), pebble(26.0, 11.6, 1.2)]


FERN_W, FERN_H = 48, 32


def fern() -> list[Part]:
    """A fern: seven fronds out of one heart, low enough to see over."""
    heart = (24.0, 27.0)
    ends = [(-20.0, -7.0, 0), (20.0, -8.0, 0), (-13.0, -18.0, 0), (13.0, -18.0, 0), (0.0, -23.0, 1), (-16.0, 1.4, 1), (16.0, 1.0, 1)]
    parts: list[Part] = []
    for x, y, shade in ends:
        parts += frond(heart, (heart[0] + x * 0.55, heart[1] + y * 1.05 - 5.0), (heart[0] + x, heart[1] + y), 2.9, shade)
    return parts


LEAVES_W, LEAVES_H = 56, 48


def broad_leaves() -> list[Part]:
    """Leaves as big as doors, folded along the middle, on stalks of their own."""
    def leaf(foot: Point, neck: Point, turn: float, size: float, shade: int) -> list[Part]:
        blade = [(0.0, 3.0), (-5.6, 0.4), (-8.0, -6.0), (-6.4, -13.0), (0.0, -20.0), (6.4, -13.0), (8.0, -6.0), (5.6, 0.4)]
        ribs = [[(0.0, 2.0), (0.0, -18.0)], *[[(0.0, -2.0 - k * 4.4), (s * 5.4, -5.4 - k * 4.4)] for k in range(3) for s in (-1.0, 1.0)]]
        put = lambda points: [(x * size, y * size) for x, y in points]  # noqa: E731
        shape = [poly(put(blade), bevel=0.9, colour=PALETTE["Leaf"][shade], **LEAF), strokes([put(rib) for rib in ribs], PALETTE["Leaf"][min(shade + 1, 2)], 0.42)]  # type: ignore[arg-type]
        return [spine(_bend(foot, (foot[0], neck[1]), neck), 1.2, 0.8, seed=91, **LEAF), *about(shape, (0.0, 0.0), neck[0], neck[1], turn)]  # type: ignore[arg-type]

    foot = (28.0, 45.0)
    return [
        *leaf(foot, (17.0, 25.0), -0.7, 1.0, 0), *leaf(foot, (39.0, 26.0), 0.75, 1.0, 0),
        *leaf(foot, (27.0, 24.0), 0.05, 1.05, 1),
        *leaf(foot, (15.0, 36.0), -1.25, 0.72, 1), *leaf(foot, (41.0, 37.0), 1.2, 0.72, 1),
    ]


# --- the files ----------------------------------------------------------------------------------


def looks() -> dict[Path, tuple[Callable[[], list[Part]], int, int]]:
    """Every file drawn here: how, its width and its height in world units."""
    return {
        PROPS / "palm/still@2x.png": (lambda: palm(1.0), PALM_W, PALM_H),
        PROPS / "palm/still_b@2x.png": (lambda: palm(-1.0), PALM_W, PALM_H),
        PROPS / "great_trunk/still@2x.png": (great_trunk, TRUNK_W, TRUNK_H),
        PROPS / "beach_rock/still@2x.png": (lambda: beach_rock(0), ROCK_W, ROCK_H),
        PROPS / "beach_rock/still_b@2x.png": (lambda: beach_rock(1), ROCK_W, ROCK_H),
        PROPS / "sandcastle/still@2x.png": (sandcastle, CASTLE_W, CASTLE_H),
        PROPS / "shells/still@2x.png": (lambda: shells(0), SHELLS_W, SHELLS_H),
        PROPS / "shells/still_b@2x.png": (lambda: shells(1), SHELLS_W, SHELLS_H),
        PROPS / "fern/still@2x.png": (fern, FERN_W, FERN_H),
        PROPS / "broad_leaves/still@2x.png": (broad_leaves, LEAVES_W, LEAVES_H),
    }


_drawn: dict[Path, Canvas] = {}


def picture(path: Path) -> Canvas:
    """The file `path` drawn."""
    if path not in _drawn:
        draw, w, h = looks()[path]
        drawn = sr.draw(draw(), w, h)
        drawn.pixels = [[_WORN.get(c, c) if c is not None else None for c in row] for row in drawn.pixels]
        _drawn[path] = drawn
    return _drawn[path]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("names", nargs="*", help="only these (a prop's folder name)")
    args = parser.parse_args(argv)
    every = list(looks())
    unknown = [n for n in args.names if n not in {path.parent.name for path in every}]
    if unknown:
        parser.error(f"no such prop: {', '.join(unknown)}")
    status = 0
    for path in every:
        if args.names and path.parent.name not in args.names:
            continue
        data = picture(path).png()
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/shore_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
