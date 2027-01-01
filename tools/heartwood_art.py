#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2027 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Heartwood, drawn at 2x detail from its own shapes (kept staffs KS5, docs/milestones/kept-staffs.md,
"Heartwood, the currency"): a knot of living wood with a warm heart and one leaf. One picture for the
world, the hub's counter and the lines that tell of it (`art/meta/heartwood@2x.png`).

    tools/heartwood_art.py           # writes the file
    tools/heartwood_art.py --check   # fails when it differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

FILE = sr.ROOT / "art/meta/heartwood@2x.png"
# Its size in world units: as tall as the Runedust's heap in the hub's counter beside it.
SIZE = 18


def heartwood() -> list[Part]:
    knot = [(8.6, 2.2), (12.6, 3.6), (15.4, 7.4), (14.4, 12.8), (10.6, 16.2), (6.2, 15.8), (2.8, 11.8), (2.8, 7.0), (5.4, 3.2)]
    return [
        poly(knot, bevel=1.7, material="Wood", surface="bark"),
        ball((8.8, 9.4), 4.3, 4.6, material="Fire", seam=True),
        ball((8.8, 9.6), 2.6, 3.0, material="Spark", glint=True),
        rod((12.4, 3.8), (14.4, 2.2), 0.9, 0.7, material="Wood"),
        ball((15.2, 2.4), 1.7, 1.2, material="Leaf"),
    ]


@functools.cache
def picture() -> Canvas:
    return sr.draw(heartwood(), SIZE, SIZE)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when the file differs")
    args = parser.parse_args(argv)
    data = picture().png()
    if not args.check:
        FILE.write_bytes(data)
        print(f"wrote {FILE.relative_to(sr.ROOT)}")
    elif not FILE.exists() or FILE.read_bytes() != data:
        print(f"{FILE.relative_to(sr.ROOT)} differs from what tools/heartwood_art.py draws", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
