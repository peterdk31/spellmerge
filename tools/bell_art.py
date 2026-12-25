#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bell card's bell, drawn at 2x detail from its own shapes (content/spells/carriers/bell/;
gameplay/feel/bell_looks.gd draws it): dark cast iron, tall and flared, with a yoke of horn-like bars
to hang by, three rims cast round it and a belt of runes between two of them.

Three sprites of one size, laid over one another:
- `bell@2x.svg`: the bell;
- `bell_runes@2x.svg`: its runes alone, in Bone light, tinted by the game to its spell's colour;
- `bell_cracks@2x.svg`: its cracks alone, that show as it wears.

The bell is a turned shape: `_half_width` says how wide it is at each height, and every line round it
is a circle seen a little from above (`_on`), so its front bulges down as its hit circle does. Its rim's
front stands on the sprite's lowest row of the bell; the middle of its rim's circle is `CENTRE`.

    tools/bell_art.py            # writes every file
    tools/bell_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from functools import lru_cache
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Hit, Part, ball, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
FOLDER = ROOT / "art/vfx/bell"
# The sprite's size and the middle of the bell's rim in it, world units; its rim's half-width there.
SIZE = (64, 80)
CENTRE = (32.0, 52.0)
RIM = 27.0
# How round a circle about the bell looks from above: its half-height over its half-width.
TILT = 0.5
# The heights (y) of its crown and of its rim's circle's middle; the front of the rim is below that.
CROWN = 14.0
LIP = 64.0
Point = tuple[float, float]
# Its profile, from its crown down: (y, half-width), smoothed between.
PROFILE: list[Point] = [
    (14.0, 0.0), (14.6, 5.5), (16.0, 9.6), (18.5, 12.8), (22.0, 14.8), (28.0, 16.2), (36.0, 17.4), (44.0, 19.0),
    (51.0, 21.0), (56.5, 23.4), (60.5, 25.8), (62.0, RIM), (64.0, RIM),
]
# The rims cast round it: (top, bottom) heights.
BANDS: list[Point] = [(21.2, 23.0), (33.0, 34.4), (48.6, 50.0), (60.6, 64.0)]
# The runes' belt: how high its runes stand and their shapes, as strokes in a cell 1 wide and 1 high.
BELT = (36.8, 46.4)
RUNES: list[list[tuple[Point, Point]]] = [
    [((0.0, 0.0), (0.5, 0.4)), ((0.5, 0.4), (1.0, 0.0)), ((0.0, 0.5), (0.5, 0.9)), ((0.5, 0.9), (1.0, 0.5))],
    [((0.5, 0.0), (0.0, 0.5)), ((0.0, 0.5), (0.5, 1.0)), ((0.5, 1.0), (1.0, 0.5)), ((0.5, 0.45), (0.5, 0.55))],
    [((0.5, 0.0), (0.5, 1.0)), ((0.0, 0.2), (0.0, 0.8)), ((1.0, 0.2), (1.0, 0.8))],
    [((0.5, 0.0), (1.0, 0.5)), ((1.0, 0.5), (0.5, 1.0)), ((0.5, 0.0), (0.0, 0.5)), ((0.5, 0.45), (0.5, 0.55))],
    [((0.0, 1.0), (0.5, 0.6)), ((0.5, 0.6), (1.0, 1.0)), ((0.0, 0.5), (0.5, 0.1)), ((0.5, 0.1), (1.0, 0.5))],
]
# Where on the bell each rune stands: its middle's turn round it, radians (0: its front).
RUNE_TURNS = [-1.02, -0.5, 0.0, 0.5, 1.02]
RUNE_WIDTH = 5.2
# The cracks: lines of (turn round it, height).
CRACKS: list[list[Point]] = [
    [(-0.34, 63.6), (-0.28, 58.0), (-0.42, 54.5), (-0.26, 50.0), (-0.36, 45.0), (-0.2, 40.0), (-0.28, 34.0)],
    [(-0.26, 50.0), (-0.08, 47.0), (-0.02, 42.5), (0.1, 40.0)],
    [(0.62, 63.6), (0.7, 58.0), (0.58, 53.0), (0.7, 47.5)],
    [(0.58, 53.0), (0.4, 50.5), (0.34, 46.5)],
    [(-0.95, 63.6), (-0.9, 58.0), (-1.05, 53.0)],
    [(0.5, 16.0), (0.36, 20.0), (0.5, 25.0), (0.34, 30.0)],
]


def _half_width(y: float) -> float:
    """How wide the bell is to either side at height `y`."""
    for (y0, w0), (y1, w1) in zip(PROFILE, PROFILE[1:]):
        if y0 <= y <= y1:
            return w0 + (w1 - w0) * (y - y0) / (y1 - y0)
    return 0.0


@lru_cache(maxsize=None)
def _on(x: float, y: float) -> tuple[float, float] | None:
    """The point of the bell's front at (x, y) of the sprite: (its height, its turn round the bell), or
    None beside the bell. A line round it at height h runs h + TILT x half-width x cos(turn), so the
    front's lowest point is its rim's middle; the highest such h is what is seen (nearest the viewer)."""
    across = x - CENTRE[0]
    # Walk up from the rim: the first height whose front reaches y.
    h = LIP
    last = None
    while h >= CROWN:
        w = _half_width(h)
        if abs(across) <= w and w > 0.0:
            sin = across / w
            drop = h + TILT * _sag(h) * w * math.sqrt(1.0 - sin * sin)
            if drop <= y:
                if last is None and y - drop > 0.3:
                    return None
                return h, math.asin(sin)
            last = h
        h -= 0.125
    return None


def _sag(h: float) -> float:
    """How much of TILT a line round it at height `h` shows: little at its crown, all at its rim."""
    return 0.25 + 0.75 * (h - CROWN) / (LIP - CROWN)


def _facing(h: float, turn: float) -> tuple[float, float, float]:
    slope = (_half_width(min(LIP, h + 1.0)) - _half_width(max(CROWN, h - 1.0))) / 2.0
    return sr.unit(math.sin(turn), -0.75 * min(slope, 1.6), 0.95 * math.cos(turn))


def body() -> Part:
    def test(x: float, y: float) -> Hit | None:
        found = _on(x, y)
        if found is None:
            return None
        h, turn = found
        return Hit(_facing(h, turn), h, turn)

    return Part(test, material="Stone", raised=True, surface="worn", seam=False)


def band(top: float, bottom: float) -> Part:
    """A rim cast round it, lit along its top edge and dark under it."""

    def test(x: float, y: float) -> Hit | None:
        found = _on(x, y)
        if found is None or not top <= found[0] <= bottom:
            return None
        h, turn = found
        share = (h - top) / (bottom - top)
        return Hit(sr.unit(math.sin(turn) * 0.9, -1.0 + 1.9 * share, 0.8 * math.cos(turn)), h, turn)

    return Part(test, material="Stone", raised=True, seam=True)


def _stroked(strokes: list[tuple[Point, Point]], reach: float, colour: str) -> Part:
    """Lines on the bell's front as one flat part: each (way round, height) in world units along it."""

    def test(x: float, y: float) -> Hit | None:
        found = _on(x, y)
        if found is None:
            return None
        h, turn = found
        along = turn * _half_width(h)
        for a, b in strokes:
            t = sr._seg(along, h, a, b)[0]
            t = min(1.0, max(0.0, t))
            if math.hypot(along - a[0] - (b[0] - a[0]) * t, h - a[1] - (b[1] - a[1]) * t) <= reach:
                return Hit((0.0, 0.0, 1.0), h, turn)
        return None

    return Part(test, colour=colour, seam=False)


def runes(colour: str) -> Part:
    strokes: list[tuple[Point, Point]] = []
    for shape, turn in zip(RUNES, RUNE_TURNS):
        middle = turn * _half_width((BELT[0] + BELT[1]) / 2.0)
        for a, b in shape:
            strokes.append(tuple((middle + (p[0] - 0.5) * RUNE_WIDTH, BELT[0] + 1.2 + p[1] * (BELT[1] - BELT[0] - 2.4)) for p in (a, b)))  # type: ignore[arg-type]
    return _stroked(strokes, 0.62, colour)


def cracks() -> Part:
    strokes = [((a[0] * _half_width(a[1]), a[1]), (b[0] * _half_width(b[1]), b[1])) for line in CRACKS for a, b in zip(line, line[1:])]
    return _stroked(strokes, 0.42, OUTLINE)


def bell() -> list[Part]:
    """The whole bell: its yoke, its body, its rims, its runes cut dark into it."""
    x = CENTRE[0]
    iron = dict(material="Stone", raised=True)
    return [
        rod((x - 5.6, 15.4), (x - 7.6, 7.0), 1.5, 1.2, **iron), rod((x + 5.6, 15.4), (x + 7.6, 7.0), 1.5, 1.2, **iron),
        rod((x - 7.6, 7.0), (x - 1.0, 3.4), 1.2, 1.6, **iron), rod((x + 7.6, 7.0), (x + 1.0, 3.4), 1.2, 1.6, **iron),
        rod((x, 14.6), (x, 4.0), 1.5, **iron),
        ball((x, 3.6), 2.4, 2.4, **iron),
        body(), *[band(*edges) for edges in BANDS],
        runes(PALETTE["Stone"][0]),
    ]


def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        FOLDER / "bell@2x.svg": lambda: sr.draw(bell(), *SIZE),
        FOLDER / "bell_runes@2x.svg": lambda: sr.draw([runes(PALETTE["Bone"][2])], *SIZE, outline=False),
        FOLDER / "bell_cracks@2x.svg": lambda: sr.draw([cracks()], *SIZE, outline=False),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().svg().encode("utf-8")
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/bell_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
