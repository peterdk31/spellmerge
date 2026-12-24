#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Door Staff (content/bosses/door_staff/; docs/milestones/boss-duo.md), drawn at 2x detail from
their own shapes by tools/sprite_rules.py. Rough art: the fight's first playable, before the owner has
picked a look.

- **The Crossbar:** the beam that bars the castle's front door, stood on end: dark wood in iron bands,
  with a hasp at its top.
- **The Weathervane:** the gilt vane off the porch's roof: a thin pole, a ball its face is on, the four
  points of the wind, and an arrow on top.
- **What each takes off the other as it falls:** the arrow, lashed to the Crossbar's top; the beam,
  slung across the Weathervane as a turnstile's arm.

    tools/door_staff_art.py            # writes every file
    tools/door_staff_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, box, moved, poly, rod  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "content/bosses/door_staff"

WOOD = dict(material="Wood", surface="grain")
GILT = dict(material="Spark")


def iron(x0: float, y0: float, x1: float, y1: float) -> list[Part]:
    """An iron band with a rivet at each end."""
    middle = (y0 + y1) / 2.0
    return [
        box(x0, y0, x1, y1, bevel=0.8, corner=0.6, material="Stone"),
        ball((x0 + 2.2, middle), 1.1, 1.1, material="Bone"),
        ball((x1 - 2.2, middle), 1.1, 1.1, material="Bone"),
    ]


def beam() -> list[Part]:
    """The Crossbar's body (36x84, its foot at the bottom in the middle)."""
    return [
        box(10.0, 77.0, 26.0, 82.6, bevel=1.0, corner=1.0, material="Stone"),
        box(9.0, 9.0, 27.0, 78.0, bevel=1.6, corner=1.0, seed=21, **WOOD),  # type: ignore[arg-type]
        *iron(7.4, 14.0, 28.6, 20.0),
        *iron(7.4, 44.0, 28.6, 50.0),
        *iron(7.4, 66.0, 28.6, 72.0),
        poly([(10.0, 10.0), (12.0, 3.0), (24.0, 3.0), (26.0, 10.0)], bevel=1.2, material="Stone"),
    ]


def arrow(x: float, y: float) -> list[Part]:
    """The vane's arrow, pointing right, its middle at (x, y) (44 wide)."""
    return [
        rod((x - 16.0, y), (x + 14.0, y), 1.4, seed=3, **GILT),  # type: ignore[arg-type]
        poly([(x + 11.0, y - 5.4), (x + 21.0, y), (x + 11.0, y + 5.4), (x + 13.4, y)], bevel=0.9, **GILT),  # type: ignore[arg-type]
        poly([(x - 20.0, y - 7.0), (x - 9.0, y - 7.0), (x - 5.6, y), (x - 9.0, y + 7.0), (x - 20.0, y + 7.0), (x - 15.6, y)], bevel=0.9, **GILT),  # type: ignore[arg-type]
        ball((x, y), 2.6, 2.6, glint=True, **GILT),  # type: ignore[arg-type]
    ]


def pole() -> list[Part]:
    """The Weathervane's body without its arrow (44x72)."""
    return [
        rod((22.0, 14.0), (22.0, 68.0), 2.2, 2.0, seed=31, **WOOD),  # type: ignore[arg-type]
        box(17.4, 65.6, 26.6, 70.6, bevel=0.8, corner=0.8, **GILT),  # type: ignore[arg-type]
        rod((8.0, 18.0), (36.0, 18.0), 1.1, **GILT),  # type: ignore[arg-type]
        ball((7.0, 18.0), 2.6, 2.6, **GILT),  # type: ignore[arg-type]
        ball((37.0, 18.0), 2.6, 2.6, **GILT),  # type: ignore[arg-type]
        rod((22.0, 2.0), (22.0, 14.0), 1.3, **GILT),  # type: ignore[arg-type]
        ball((22.0, 32.0), 8.4, 8.0, glint=True, **GILT),  # type: ignore[arg-type]
        box(18.6, 41.0, 25.4, 44.0, bevel=0.6, corner=0.6, **GILT),  # type: ignore[arg-type]
    ]


def lashed_arrow() -> list[Part]:
    """The arrow as the Crossbar wears it: larger, a cord round its foot (56x24)."""
    return [
        rod((28.0, 12.0), (28.0, 23.0), 1.8, seed=5, **WOOD),  # type: ignore[arg-type]
        box(24.4, 17.0, 31.6, 22.6, bevel=0.8, corner=0.8, material="Oil"),
        *(moved(part, 28.0, 10.0, 1.15) for part in arrow(0.0, 0.0)),
    ]


def slung_beam() -> list[Part]:
    """The beam as the Weathervane bears it: across, a turnstile's arm (76x18)."""
    return [
        box(3.0, 3.6, 73.0, 14.4, bevel=1.4, corner=1.0, seed=22, **WOOD),  # type: ignore[arg-type]
        box(9.0, 2.2, 15.0, 15.8, bevel=0.8, corner=0.6, material="Stone"),
        box(61.0, 2.2, 67.0, 15.8, bevel=0.8, corner=0.6, material="Stone"),
        ball((12.0, 9.0), 1.2, 1.2, material="Bone"),
        ball((64.0, 9.0), 1.2, 1.2, material="Bone"),
        box(33.4, 1.6, 42.6, 16.4, bevel=0.8, corner=0.8, material="Oil"),
    ]


FILES = {
    FOLDER / "beam@2x.png": lambda: sr.draw(beam(), 36, 84),
    FOLDER / "taken_arrow@2x.png": lambda: sr.draw(lashed_arrow(), 56, 24),
    FOLDER / "weathervane/pole@2x.png": lambda: sr.draw(pole(), 44, 72),
    FOLDER / "weathervane/arrow@2x.png": lambda: sr.draw(arrow(24.0, 9.0), 48, 18),
    FOLDER / "weathervane/taken_beam@2x.png": lambda: sr.draw(slung_beam(), 76, 18),
}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in FILES.items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/door_staff_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
