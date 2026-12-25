#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What stands in the wizard's room (docs/milestones/wizards-castle.md, "The wizard's room"), drawn at 2x detail by
tools/sprite_rules.py: his desk (content/props/wizards_desk/) with the wizard at it, his back to the room, his bed,
a full bookshelf and the stand of new staffs.

    tools/wizards_room_art.py            # writes every file
    tools/wizards_room_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

PROPS = sr.ROOT / "content/props"
DESK_SIZE = (104, 72)
BED_SIZE = (52, 84)
SHELF_SIZE = (68, 80)
STAND_SIZE = (60, 64)
INK = "#14121f"
# The books' materials, in the order they stand.
BOOKS = ("Fire", "Water", "Void", "Bone", "Leaf", "Fire", "Mana", "Wood", "Water", "Spark", "Void", "Leaf")


def _books(x0: float, x1: float, foot: float, tall: float, seed: int) -> list[Part]:
    """A row of books from `x0` to `x1` standing on `foot`, no two alike, one leaning now and then."""
    parts: list[Part] = []
    x, n = x0, 0
    while x < x1 - 2.0:
        roll = sr._hash(n, seed, 17)
        wide = 2.6 + (roll % 5) * 0.5
        high = tall * (0.7 + (roll // 7 % 7) * 0.05)
        material = BOOKS[(roll // 11) % len(BOOKS)]
        if x + wide > x1:
            break
        if roll % 9 == 0 and x + wide + 3.0 < x1:
            parts.append(poly([(x + 2.2, foot - high), (x + 2.2 + wide, foot - high + 0.8), (x + wide, foot), (x, foot)], bevel=0.6, material=material))
            x += wide + 2.8
        else:
            parts.append(box(x, foot - high, x + wide, foot, bevel=0.6, material=material))
            parts.append(box(x + 0.5, foot - high * 0.78, x + wide - 0.5, foot - high * 0.78 + 0.8, bevel=0.0, material="Spark" if n % 3 else "Bone", seam=False))
            x += wide + (3.0 if roll % 13 == 0 else 0.15)
        n += 1
    return parts


def shelf() -> list[Part]:
    parts = [box(2.0, 3.0, 66.0, 77.0, bevel=1.4, corner=1.0, material="Wood"), box(6.0, 8.0, 62.0, 72.0, bevel=0.0, colour="#211a1e")]
    for row in range(3):
        foot = 27.0 + row * 21.5
        parts += _books(7.0, 61.5, foot, 16.5, row + 3)
        parts.append(box(5.0, foot, 63.0, foot + 2.8, bevel=0.8, material="Wood"))
    parts.append(box(0.8, 1.0, 67.2, 6.0, bevel=1.2, corner=1.0, material="Wood"))
    # Too many books: a heap on top, and one on the floor.
    parts += [box(12.0, -1.0, 26.0, 1.6, bevel=0.5, material="Void")]
    return parts


def bed() -> list[Part]:
    parts = [box(4.0, 6.0, 48.0, 80.0, bevel=1.4, corner=2.0, material="Wood"), box(2.0, 2.0, 50.0, 14.0, bevel=1.6, corner=2.0, material="Wood")]
    parts += [box(7.0, 12.0, 45.0, 74.0, bevel=1.0, corner=1.5, material="Bone")]
    parts += [box(10.0, 14.0, 42.0, 27.0, bevel=2.2, corner=4.0, material="Bone")]
    # The blanket, turned down once, in folds: he slept badly, or not at all.
    parts += [box(6.0, 33.0, 46.0, 76.0, bevel=1.6, corner=1.5, material="Fire")]
    for x, top, to in ((14.0, 44.0, 70.0), (25.0, 48.0, 75.0), (36.0, 42.0, 66.0)):
        parts.append(rod((x, top), (x + 2.0, to), 1.5, 0.6, material="Fire", seam=False))
    parts += [box(5.5, 31.0, 46.5, 38.0, bevel=1.2, corner=1.0, material="Spark")]
    parts += [box(2.0, 75.0, 50.0, 82.0, bevel=1.4, corner=1.5, material="Wood")]
    return parts


def stand() -> list[Part]:
    """Four new staffs in their stand, one place empty."""
    parts: list[Part] = [box(3.0, 53.0, 57.0, 62.0, bevel=1.4, corner=1.0, material="Wood")]
    heads = ("Fire", "Ice", "", "Arc", "Void")
    for n, head in enumerate(heads):
        x = 9.0 + n * 10.5
        parts.append(ball((x, 54.5), 2.6, 1.2, colour=INK, seam=False))
        if head == "":
            continue
        parts.append(rod((x, 54.0), (x, 17.0), 1.7, 1.4, material="Wood", surface="grain"))
        parts += [box(x - 2.6, 15.0, x + 2.6, 18.0, bevel=0.8, corner=0.8, material="Spark"), ball((x, 10.5), 4.6, 5.4, material=head, glint=True)]
    for x in (4.5, 55.5):
        parts.append(rod((x, 55.0), (x, 28.0), 2.0, material="Wood"))
    parts.append(box(3.0, 29.0, 57.0, 33.5, bevel=1.2, corner=1.0, material="Wood"))
    return parts


def desk() -> list[Part]:
    parts: list[Part] = []
    for x in (6.0, 88.0):
        parts.append(box(x, 34.0, x + 10.0, 62.0, bevel=1.4, material="Wood"))
    parts += [box(3.0, 24.0, 101.0, 44.0, bevel=1.4, corner=1.0, material="Wood"), box(3.0, 38.0, 101.0, 46.0, bevel=1.4, material="Wood")]
    # Papers, an ink pot with a quill, books in a heap, and a candle.
    for x, y, lean in ((12.0, 27.0, 2.0), (17.0, 30.0, -1.5), (66.0, 28.0, 1.0)):
        parts.append(poly([(x, y), (x + 13.0, y + lean * 0.4), (x + 12.0 + lean, y + 8.0), (x - 1.0 + lean, y + 7.6)], bevel=0.4, material="Bone"))
        for line in range(3):
            parts.append(rod((x + 2.0 + lean * 0.4, y + 2.0 + line * 1.8), (x + 9.0 + lean * 0.4, y + 2.2 + line * 1.8), 0.28, material="Stone", seam=False))
    parts += [box(82.0, 24.0, 97.0, 28.0, bevel=0.8, material="Fire"), box(83.0, 20.5, 96.0, 24.0, bevel=0.8, material="Water"), box(84.5, 17.0, 97.0, 20.5, bevel=0.8, material="Void")]
    parts += [ball((34.0, 28.5), 3.0, 2.8, material="Mana"), rod((34.5, 26.0), (39.0, 15.0), 0.5, 1.3, material="Bone")]
    parts += [ball((7.5, 25.0), 4.0, 1.7, material="Spark"), rod((7.5, 24.0), (7.5, 15.0), 2.0, material="Bone"), ball((7.5, 11.0), 1.6, 3.4, material="Fire", glint=True)]
    return parts


def wizard() -> list[Part]:
    """The wizard on his stool, seen from behind: robe, white hair, hat. He is writing; he does not turn round."""
    x = 52.0
    parts: list[Part] = [rod((x - 9.0, 58.0), (x - 11.0, 70.0), 1.6, material="Wood"), rod((x + 9.0, 58.0), (x + 11.0, 70.0), 1.6, material="Wood")]
    robe = [(x - 9.0, 27.0), (x + 9.0, 27.0), (x + 13.0, 36.0), (x + 14.0, 52.0), (x + 18.0, 68.5), (x + 9.0, 70.5), (x, 69.4), (x - 9.0, 70.5), (x - 18.0, 68.5), (x - 14.0, 52.0), (x - 13.0, 36.0)]
    parts.append(poly(robe, bevel=2.4, material="Water"))
    for fold, sway in ((-9.0, -4.0), (-3.0, -1.0), (4.0, 1.5), (10.0, 4.0)):
        parts.append(rod((x + fold * 0.7, 46.0), (x + fold + sway, 68.0), 0.7, 1.5, material="Water", seam=False))
    # Arms on the desk, elbows out; the right hand writes.
    for side in (-1.0, 1.0):
        parts += [rod((x + side * 9.0, 32.0), (x + side * 19.0, 40.0), 4.4, 4.8, material="Water"), rod((x + side * 19.0, 40.0), (x + side * 15.0, 32.0), 4.4, 3.4, material="Water"), ball((x + side * 14.5, 30.5), 2.4, 2.2, material="Skin")]
    parts += [box(x - 14.0, 52.0, x + 14.0, 55.6, bevel=1.0, corner=1.0, material="Spark")]
    # Hair down his back, in strands.
    parts.append(poly([(x - 8.0, 17.0), (x + 8.0, 17.0), (x + 9.0, 32.0), (x + 5.0, 42.0), (x, 46.0), (x - 5.0, 42.0), (x - 9.0, 32.0)], bevel=1.8, material="Bone"))
    for lock in (-5.0, -1.8, 1.8, 5.0):
        parts.append(rod((x + lock, 20.0), (x + lock * 0.7, 41.0 - abs(lock) * 0.5), 0.9, 0.5, material="Bone", seam=False))
    # The hat: a brim seen from behind and above, a tall crown that has given up standing straight.
    parts += [ball((x, 17.0), 17.0, 5.4, material="Spark"), poly([(x - 9.0, 16.0), (x - 6.5, 7.0), (x - 1.0, 0.6), (x + 6.0, -1.5), (x + 11.0, 2.0), (x + 7.0, 3.4), (x + 7.5, 9.0), (x + 9.0, 16.0), (x, 18.6)], bevel=1.8, material="Spark")]
    parts.append(poly([(x - 9.2, 13.0), (x + 8.6, 13.0), (x + 9.4, 16.4), (x, 19.0), (x - 9.6, 16.4)], bevel=0.8, material="Fire"))
    parts.append(rod((x - 4.0, 8.0), (x + 3.0, 6.8), 0.7, material="Oil", seam=False))
    return [sr.moved(part, 0.0, 1.5) for part in parts]


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {
        "wizards_desk/desk": (desk, DESK_SIZE),
        "wizards_desk/wizard": (wizard, DESK_SIZE),
        "wizards_bed/bed": (bed, BED_SIZE),
        "wizards_shelf/shelf": (shelf, SHELF_SIZE),
        "wizards_stand/stand": (stand, STAND_SIZE),
    }
    return {PROPS / f"{name}@2x.png": functools.cache(lambda parts=parts, size=size: sr.draw(parts(), *size)) for name, (parts, size) in drawn.items()}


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
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/wizards_room_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
