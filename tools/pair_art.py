#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stand-in bodies for a boss fight against two (content/bosses/pair/; docs/milestones/boss-duo.md),
drawn at 2x detail by tools/sprite_rules.py: two plain staffs, a thick one with a square head and a thin
one with a round head, and each lying across, as the one left holds it. They say which is which and how
big it is, and nothing about who they are: the owner picks that first.

    tools/pair_art.py            # writes every file
    tools/pair_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, box, rod  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
FOLDER = ROOT / "content/bosses/pair"


def heavy() -> list[Part]:
    """The heavy one (36x84, its foot at the bottom in the middle)."""
    return [
        rod((18.0, 28.0), (18.0, 78.0), 5.0, 4.6, material="Wood", surface="grain", seed=21),
        box(12.4, 75.0, 23.6, 82.6, bevel=1.0, corner=1.0, material="Stone"),
        box(5.0, 4.0, 31.0, 32.0, bevel=1.4, corner=3.0, material="Stone"),
    ]


def quick() -> list[Part]:
    """The quick one (24x84)."""
    return [
        rod((12.0, 24.0), (12.0, 79.0), 2.0, 1.8, material="Wood", surface="grain", seed=31),
        box(9.0, 77.6, 15.0, 82.6, bevel=0.8, corner=0.8, material="Bone"),
        ball((12.0, 17.0), 8.6, 8.6, material="Bone"),
    ]


def held_quick() -> list[Part]:
    """The quick one as the heavy one holds it, across (76x18)."""
    return [
        rod((5.0, 9.0), (62.0, 9.0), 1.8, 2.0, material="Wood", surface="grain", seed=31),
        ball((67.0, 9.0), 7.4, 7.4, material="Bone"),
        box(33.0, 5.0, 43.0, 13.0, bevel=0.8, corner=0.8, material="Oil", surface="wrap"),
    ]


def held_heavy() -> list[Part]:
    """The heavy one as the quick one holds it, across (76x20)."""
    return [
        rod((6.0, 10.0), (58.0, 10.0), 3.4, 3.6, material="Wood", surface="grain", seed=21),
        box(56.0, 1.6, 74.0, 18.4, bevel=1.0, corner=2.0, material="Stone"),
        box(33.0, 4.6, 43.0, 15.4, bevel=0.8, corner=0.8, material="Oil", surface="wrap"),
    ]


FILES = {
    FOLDER / "heavy@2x.png": lambda: sr.draw(heavy(), 36, 84),
    FOLDER / "held_quick@2x.png": lambda: sr.draw(held_quick(), 76, 18),
    FOLDER / "pair_quick/quick@2x.png": lambda: sr.draw(quick(), 24, 84),
    FOLDER / "pair_quick/held_heavy@2x.png": lambda: sr.draw(held_heavy(), 76, 20),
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
            print(f"{path.relative_to(ROOT)} differs from what tools/pair_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
