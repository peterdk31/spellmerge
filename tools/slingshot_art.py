#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Sendoff's slingshot, drawn at 2x detail from its own shapes (kept staffs KS2,
docs/milestones/kept-staffs.md, "The Sendoff, the room").

A forked tree grown into a slingshot, twice as tall as a wizard's staff, stones heaped round its foot and a
glass ball on each tip (`sling@2x.png`, one picture). Its bands and the empty pouch between them are
a strip of their own over it (`band@2x.png`, FRAMES frames, one slow swing from side to side and back,
each frame ending where the next begins), so what moves is only what hangs.

    tools/slingshot_art.py           # writes both files
    tools/slingshot_art.py --check   # fails when a file differs from what the rules draw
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
from sprite_rules import Part, Point, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

FOLDER = sr.ROOT / "content/props/sendoff_sling"
W, H = 80, 96
FRAMES = 8
MIDDLE = W / 2.0
# Where the trunk forks, how high the tips are and how far out, and how low the empty pouch hangs.
FORK_Y = 50.0
TIP_Y = 14.0
OUT = 24.0
POUCH_Y = 65.0
# How far the pouch swings to a side, and how much it lifts at either end (world units).
SWING = 2.4
LIFT = 1.0


def limb(points: list[Point], radii: list[float]) -> list[Part]:
    """A bent piece of bark through `points`, as thick as `radii` there, one seam where it begins."""
    return [
        rod(a, b, ra, rb, seam=at == 0, surface="bark")
        for at, (a, b, ra, rb) in enumerate(zip(points, points[1:], radii, radii[1:]))
    ]


def prong(side: float) -> tuple[list[Point], list[float]]:
    """One prong from the fork to its tip, bowed outward, and how thick it is along the way."""
    steps = 9
    points: list[Point] = []
    for at in range(steps + 1):
        t = at / steps
        turn = t * math.pi / 2.0
        up = (1.0 - math.cos(turn)) * 0.55 + t * 0.45
        points.append((MIDDLE + side * OUT * math.sin(turn) ** 0.9, FORK_Y + (TIP_Y - FORK_Y) * up))
    return points, [5.0 - 1.6 * at / steps for at in range(steps + 1)]


def tip(side: float) -> Point:
    return prong(side)[0][-1]


def sling() -> list[Part]:
    parts: list[Part] = [
        ball((x, y), r, r * 0.62, material="Stone", raised=True)
        for x, y, r in ((21.5, 85.5, 6.6), (58.5, 85.5, 6.6), (30.0, 88.0, 6.0), (50.0, 88.0, 6.0), (40.0, 89.5, 6.6))
    ]
    parts += limb([(40.0, 87.0), (39.2, 75.0), (40.8, 63.0), (MIDDLE, FORK_Y)], [6.6, 5.8, 5.5, 5.3])
    for side in (-1.0, 1.0):
        parts += limb(*prong(side))
    parts += [rod((34.4, y), (45.6, y), 1.7, material="Spark", surface="wrap") for y in (54.6, 58.2)]
    for side in (-1.0, 1.0):
        x, y = tip(side)
        parts += [
            box(x - 4.3, y + 1.6, x + 4.3, y + 4.9, bevel=0.7, corner=0.8, material="Spark"),
            ball((x, y - 2.2), 4.2, 4.2, material="Ice", glint=True),
        ]
    return parts


def pouch_at(frame: int) -> Point:
    """Where the pouch hangs, `frame` of FRAMES into its swing."""
    out = math.sin(math.tau * frame / FRAMES)
    return MIDDLE + SWING * out, POUCH_Y - LIFT * out ** 2


def band(frame: int) -> list[Part]:
    """The two bands and the empty pouch they hold."""
    x, y = pouch_at(frame)
    parts: list[Part] = []
    for side in (-1.0, 1.0):
        at = tip(side)
        parts.append(rod((at[0], at[1] + 3.2), (x + side * 7.0, y), 1.2, 1.5, material="Fire"))
    parts.append(poly([(x - 9.0, y - 3.0), (x + 9.0, y - 3.0), (x + 7.6, y + 3.8), (x, y + 6.0), (x - 7.6, y + 3.8)], bevel=1.1, material="Wood"))
    return parts


@functools.cache
def still() -> Canvas:
    return sr.draw(sling(), W, H)


@functools.cache
def swing() -> Canvas:
    out = Canvas(W * sr.DETAIL * FRAMES, H * sr.DETAIL)
    for frame in range(FRAMES):
        out.blit(sr.draw(band(frame), W, H), frame * W * sr.DETAIL, 0)
    return out


def files() -> dict[Path, Callable[[], Canvas]]:
    return {FOLDER / "sling@2x.png": still, FOLDER / "band@2x.png": swing}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(sr.ROOT)} differs from what tools/slingshot_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(sr.ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
