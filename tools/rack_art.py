#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2027 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub's rack for the staffs sent home, drawn at 2x detail from its own shapes (kept staffs KS4,
docs/milestones/kept-staffs.md).

Two posts of bark with a glass ball on each, two boards between them, and a gold peg for each staff the save
keeps (PEGS, `RunMeta.MOST_RACK`), PEG_GAP apart. The staffs on it are drawn by the game
(`gameplay/feel/rack_looks.gd`, which knows the same PEG_GAP), so the picture is the empty rack.

    tools/rack_art.py           # writes the file
    tools/rack_art.py --check   # fails when it differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, box, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

FILE = sr.ROOT / "content/props/staff_rack/rack@2x.png"
PEGS = 14
PEG_GAP = 13.0
W, H = 206, 52
MIDDLE = W / 2.0
# The ground its posts stand on, and the boards' middles over it.
FOOT = 48.0
TOP_BOARD = FOOT - 33.0
LOW_BOARD = FOOT - 12.0
POST = 95.0


def peg_x(peg: int) -> float:
    return MIDDLE + (peg - (PEGS - 1) / 2.0) * PEG_GAP


def rack() -> list[Part]:
    parts: list[Part] = []
    for side in (-1.0, 1.0):
        x = MIDDLE + side * POST
        parts.append(ball((x + side * 0.5, FOOT - 1.4), 5.4, 2.8, material="Stone", raised=True))
        parts.append(rod((x, FOOT - 2.5), (x, TOP_BOARD - 5.0), 3.0, 2.7, surface="bark"))
    for y in (LOW_BOARD, TOP_BOARD):
        parts.append(box(MIDDLE - POST - 4.0, y - 2.8, MIDDLE + POST + 4.0, y + 2.8, bevel=0.8, corner=0.8, material="Wood"))
    for side in (-1.0, 1.0):
        x = MIDDLE + side * POST
        parts += [rod((x - 3.4, y), (x + 3.4, y), 1.3, material="Spark", surface="wrap") for y in (LOW_BOARD, TOP_BOARD)]
        parts.append(ball((x, TOP_BOARD - 7.8), 3.7, 3.7, material="Ice", glint=True))
    # A peg is a little gold hook to either side of where the staff leans.
    for peg in range(PEGS):
        x = peg_x(peg)
        parts.append(box(x - 3.0, TOP_BOARD - 0.9, x + 3.0, TOP_BOARD + 0.9, bevel=0.4, corner=0.6, material="Spark"))
        parts += [box(x + side * 2.6 - 0.9, TOP_BOARD - 3.4, x + side * 2.6 + 0.9, TOP_BOARD + 0.9, bevel=0.4, corner=0.5, material="Spark") for side in (-1.0, 1.0)]
    return parts


@functools.cache
def still() -> Canvas:
    return sr.draw(rack(), W, H)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when the file differs")
    args = parser.parse_args(argv)
    data = still().png()
    if args.check:
        if not FILE.exists() or FILE.read_bytes() != data:
            print(f"{FILE.relative_to(sr.ROOT)} differs from what tools/rack_art.py draws", file=sys.stderr)
            return 1
        return 0
    FILE.parent.mkdir(parents=True, exist_ok=True)
    FILE.write_bytes(data)
    print(f"wrote {FILE.relative_to(sr.ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
