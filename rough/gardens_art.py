#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' props, drawn at 2x detail (docs/milestones/castle-gardens.md, CG3): clipped hedges tall and
cut, the wizard's statue, lamps, and bushes in pots.

    tools/gardens_art.py            # writes every file
    tools/gardens_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from graveyard_art import strokes  # noqa: E402
from prop_shapes import column, spine  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
Point = tuple[float, float]
LEAF = PALETTE["Leaf"]
STONE = dict(material="Stone")


# --- clipped leaves: a hedge's faces, a bush's side -----------------------------------------------


def leaves(x: int, y: int, tone: float, seed: int) -> str:
    """The colour of pixel (x, y) of a clipped face `tone` bright (0 shadow, 1 base, 2 light): small leaves in
    rows set half a leaf over, each lit at its upper left and dark under it."""
    row = y // 3
    across = x + (2 if row % 2 else 0) + sr._hash(row, seed) % 3
    leaf, px, py = across // 4, across % 4, y % 3
    roll = sr._hash(leaf * 31 + row, seed + 7) % 100
    shade = tone
    if py == 2 or px == 3:
        shade -= 0.75 if roll < 70 else 0.0
    elif py == 0 and px < 2 and roll < 38:
        shade += 0.8
    if roll > 94:
        shade -= 1.0
    return LEAF[max(0, min(2, round(shade)))]


def hedge(wide: int, deep: int, high: int, seed: int) -> Canvas:
    """A clipped hedge on `wide` x `deep` world units of ground, `high` tall: its top seen from above and its front
    face under it, every line dead straight. Its picture is (deep + high) tall, its foot at the bottom."""
    w, top, face = wide * 2, deep * 2, high * 2
    canvas = Canvas(w, top + face)
    for y in range(top + face):
        for x in range(w):
            edge = x in (0, w - 1) or y in (0, top + face - 1)
            if edge:
                colour = OUTLINE
            elif y < top:
                # The low sun lies on the top's west and north edges.
                tone = 1.15 if x > 3 and y > 3 else 1.8
                colour = leaves(x, y, tone - (0.45 if x > w - 5 else 0.0), seed)
            elif y < top + 2:
                colour = LEAF[2] if y == top else LEAF[0]
            else:
                down = (y - top) / face
                colour = leaves(x, y, (0.42 if x > 5 else 0.95) - (0.35 if down > 0.75 else 0.0), seed + 3)
            canvas.pixels[y][x] = colour
    return canvas


def clipped_side(part: Part, seed: int) -> Part:
    part.surface = "pores"
    part.seed = seed
    return part


# --- what stands ----------------------------------------------------------------------------------

STATUE_W, STATUE_H = 64, 104


def statue() -> list[Part]:
    """The wizard in stone, looking wise: chin up, a staff in one hand, the other raised to make a point."""
    parts: list[Part] = [
        box(7.0, 88.0, 57.0, 101.0, 1.4, **STONE), box(11.0, 80.0, 53.0, 89.0, 1.2, **STONE),
        box(24.0, 90.6, 40.0, 97.0, 0.8, colour=PALETTE["Stone"][2], **STONE),
        strokes([[(26.0, 92.6), (38.0, 92.6)], [(27.0, 95.0), (37.0, 95.0)]], PALETTE["Stone"][0], 0.4),
        rod((14.4, 78.0), (14.4, 22.0), 1.5, 1.3, **STONE), ball((14.4, 18.4), 3.8, 3.8, **STONE),
        poly([(22.0, 44.0), (42.0, 44.0), (46.0, 62.0), (49.0, 80.6), (15.6, 80.6), (19.0, 62.0)], 1.8, **STONE),
        strokes([[(27.0, 58.0), (24.6, 80.0)], [(32.0, 62.0), (32.0, 80.0)], [(37.6, 58.0), (40.6, 80.0)]], PALETTE["Stone"][0], 0.55),
        spine([(24.0, 46.0), (18.0, 53.0), (14.6, 58.0)], 4.6, 2.8, **STONE), ball((14.6, 58.4), 2.7, 2.7, **STONE),
        spine([(40.0, 46.0), (48.0, 47.0), (52.0, 38.0)], 4.6, 2.8, **STONE), ball((52.6, 35.6), 2.6, 2.8, **STONE), rod((53.0, 34.0), (53.6, 29.0), 0.9, 0.8, **STONE),
        ball((32.0, 36.6), 7.4, 8.0, **STONE),
        poly([(24.6, 37.0), (39.4, 37.0), (38.6, 50.0), (32.6, 63.0), (30.6, 61.0), (25.4, 50.0)], 1.6, colour=PALETTE["Stone"][2], **STONE),
        strokes([[(29.0, 42.0), (30.4, 56.0)], [(35.0, 42.0), (33.4, 57.0)]], PALETTE["Stone"][1], 0.45),
        strokes([[(27.4, 34.4), (30.2, 34.8)], [(33.8, 34.8), (36.6, 34.4)]], PALETTE["Stone"][0], 0.6),
        ball((32.0, 38.0), 1.8, 2.4, **STONE),
        ball((32.0, 29.6), 15.4, 3.6, **STONE),
        poly([(22.4, 28.6), (27.0, 14.0), (32.0, 5.0), (39.6, 2.0), (37.0, 9.0), (38.6, 16.0), (41.6, 28.6)], 1.8, **STONE),
        strokes([[(22.8, 26.0), (32.0, 27.4), (41.0, 26.0)]], PALETTE["Stone"][0], 0.7),
    ]
    return parts


LAMP_W, LAMP_H = 24, 64


def lamp() -> list[Part]:
    """A garden lamp on its post."""
    glass = PALETTE["Fire"][2]
    return [
        box(7.0, 58.6, 17.0, 62.0, 0.8, **STONE), box(9.0, 55.6, 15.0, 59.0, 0.7, **STONE), rod((12.0, 57.0), (12.0, 22.0), 1.4, 1.2, **STONE),
        box(6.4, 19.4, 17.6, 22.0, 0.6, **STONE),
        box(7.0, 8.6, 17.0, 19.6, 0.5, colour=glass, material="Fire"), box(9.6, 10.0, 14.4, 19.0, 0.0, colour=PALETTE["Spark"][2], material="Spark"),
        rod((12.0, 8.6), (12.0, 19.6), 0.5, 0.5, colour=PALETTE["Stone"][0], **STONE),
        poly([(4.4, 9.0), (8.0, 4.6), (16.0, 4.6), (19.6, 9.0)], 0.8, **STONE), ball((12.0, 3.4), 1.7, 1.7, **STONE),
    ]


BUSH_W, BUSH_H = 32, 64


def pot(cx: float, foot: float) -> list[Part]:
    clay = dict(material="Wood", colour=PALETTE["Wood"][2])
    return [poly([(cx - 7.0, foot - 12.0), (cx + 7.0, foot - 12.0), (cx + 5.0, foot), (cx - 5.0, foot)], 1.0, **clay), box(cx - 8.4, foot - 14.6, cx + 8.4, foot - 11.0, 0.8, **clay)]  # type: ignore[arg-type]


def cone() -> list[Part]:
    bush = clipped_side(poly([(16.0, 4.0), (26.4, 46.6), (24.0, 49.0), (8.0, 49.0), (5.6, 46.6)], 2.6, material="Leaf"), 5)
    return [*pot(16.0, 62.0), bush]


def balls() -> list[Part]:
    return [*pot(16.0, 62.0), rod((16.0, 50.0), (16.0, 16.0), 1.2, 1.2, material="Wood"),
            *(clipped_side(ball((16.0, y), r, r, material="Leaf"), 9 + int(y)) for y, r in ((39.0, 11.0), (21.6, 7.6), (9.6, 5.0)))]


def looks() -> dict[Path, Callable[[], Canvas]]:
    """Every file drawn here."""
    return {
        PROPS / "hedge_wide/tall@2x.png": lambda: hedge(128, 32, 26, 1),
        PROPS / "hedge_wide/low@2x.png": lambda: hedge(128, 32, 8, 1),
        PROPS / "garden_statue/still@2x.png": lambda: sr.draw(statue(), STATUE_W, STATUE_H),
        PROPS / "garden_lamp/still@2x.png": lambda: sr.draw(lamp(), LAMP_W, LAMP_H),
        PROPS / "bush_cone/still@2x.png": lambda: sr.draw(cone(), BUSH_W, BUSH_H),
        PROPS / "bush_balls/still@2x.png": lambda: sr.draw(balls(), BUSH_W, BUSH_H),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in looks().items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/gardens_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
