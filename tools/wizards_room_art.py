#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What stands in the wizard's room (docs/milestones/wizards-castle.md, "The wizard's room"), drawn at 2x detail by
tools/sprite_rules.py: his desk (content/props/wizards_desk/) with the wizard at it, his back to the room, his bed,
full bookshelves and one of jars, windows with the night and the rain in them, the stand of new staffs, the heap of
those he threw aside, a heap of rolled papers and a cat in its basket.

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
QUILL_SIZE = (16, 14)
BED_SIZE = (52, 84)
SHELF_SIZE = (68, 80)
STAND_SIZE = (60, 64)
WINDOW_SIZE = (64, 80)
RAIN_FRAMES = 6
OLD_STAFFS_SIZE = (92, 52)
PAPERS_SIZE = (56, 38)
CAT_SIZE = (46, 32)
INK = "#14121f"
# How much taller than the desk's picture the wizard's is: his hat needs it.
HAT_ROOM = 24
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


def shelf(seed: int = 3) -> list[Part]:
    parts = [box(2.0, 3.0, 66.0, 77.0, bevel=1.4, corner=1.0, material="Wood"), box(6.0, 8.0, 62.0, 72.0, bevel=0.0, colour="#211a1e")]
    for row in range(3):
        foot = 27.0 + row * 21.5
        parts += _books(7.0, 61.5, foot, 16.5, row + seed)
        parts.append(box(5.0, foot, 63.0, foot + 2.8, bevel=0.8, material="Wood"))
    parts.append(box(0.8, 1.0, 67.2, 6.0, bevel=1.2, corner=1.0, material="Wood"))
    # Too many books: a heap on top, and one on the floor.
    parts += [box(12.0, -1.0, 26.0, 1.6, bevel=0.5, material="Void")]
    return parts


def jars() -> list[Part]:
    """The same shelf with jars in it: what is in them is his own business."""
    parts = [box(2.0, 3.0, 66.0, 77.0, bevel=1.4, corner=1.0, material="Wood"), box(6.0, 8.0, 62.0, 72.0, bevel=0.0, colour="#211a1e")]
    kinds = ("Mana", "Leaf", "Void", "Ice", "Fire", "Water", "Spark")
    for row in range(3):
        foot = 27.0 + row * 21.5
        x = 8.0
        n = 0
        while x < 57.0:
            roll = sr._hash(n, row, 41)
            wide, high = 5.0 + roll % 4, 9.0 + roll // 5 % 6
            if x + wide > 61.0:
                break
            material = kinds[roll // 11 % len(kinds)]
            parts += [box(x, foot - high, x + wide, foot, bevel=1.4, corner=1.6, material="Bone"), box(x + 0.8, foot - high * 0.72, x + wide - 0.8, foot - 0.8, bevel=1.0, corner=1.0, material=material, seam=False)]
            parts.append(box(x + 0.9, foot - high - 1.8, x + wide - 0.9, foot - high + 0.4, bevel=0.5, material="Wood"))
            if roll % 3 == 0:
                # Something in it looks back.
                parts += [ball((x + wide * 0.5, foot - high * 0.38), 1.5, 1.5, material="Bone", seam=False), ball((x + wide * 0.5 + 0.3, foot - high * 0.38), 0.6, 0.7, colour=INK, seam=False)]
            x += wide + 1.3 + roll // 31 % 3 * 0.6
            n += 1
        parts.append(box(5.0, foot, 63.0, foot + 2.8, bevel=0.8, material="Wood"))
    parts.append(box(0.8, 1.0, 67.2, 6.0, bevel=1.2, corner=1.0, material="Wood"))
    return parts


def window() -> list[Part]:
    """A tall window in its panelled wall, a curtain to each side; its panes are night (`rain` falls over them)."""
    parts = [box(0.8, 1.0, 63.2, 78.0, bevel=1.4, corner=1.0, material="Wood")]
    for x in (4.0, 34.0):
        parts.append(box(x, 62.0, x + 26.0, 74.0, bevel=1.2, material="Wood"))
    parts += [box(12.0, 6.0, 52.0, 57.0, bevel=1.6, corner=2.0, material="Wood"), box(15.0, 9.0, 49.0, 54.0, bevel=0.0, colour="#161c55")]
    # A hill, a roof, and one window lit in it: somebody else is up.
    parts += [poly([(15.0, 54.0), (15.0, 44.0), (24.0, 40.0), (34.0, 45.0), (49.0, 41.0), (49.0, 54.0)], bevel=0.0, colour="#14121f", seam=False)]
    parts += [poly([(37.0, 45.0), (37.0, 37.0), (41.0, 32.5), (45.0, 37.0), (45.0, 45.0)], bevel=0.0, colour="#14121f", seam=False), box(40.0, 38.5, 42.0, 41.0, bevel=0.0, material="Spark", seam=False)]
    parts += [ball((23.0, 19.0), 4.6, 4.6, material="Bone", seam=False), ball((25.4, 17.8), 4.2, 4.2, colour="#161c55", seam=False)]
    parts += [box(30.8, 9.0, 33.2, 54.0, bevel=0.5, material="Wood"), box(15.0, 29.0, 49.0, 31.2, bevel=0.5, material="Wood")]
    for side in (-1.0, 1.0):
        edge = 32.0 + side * 22.0
        parts.append(poly([(edge - side * 11.0, 5.0), (edge + side * 6.0, 5.0), (edge + side * 6.0, 63.0), (edge - side * 2.0, 63.0), (edge - side * 4.0, 36.0)], bevel=1.6, material="Fire"))
        for fold in (0.0, 3.4):
            parts.append(rod((edge + side * fold - side * 2.0, 8.0), (edge + side * fold, 61.0), 0.8, 1.2, material="Fire", seam=False))
        parts.append(box(edge - side * 1.0 - 4.0, 36.0, edge - side * 1.0 + 6.0, 38.6, bevel=0.6, material="Spark"))
    parts += [rod((6.0, 4.6), (58.0, 4.6), 1.5, material="Spark"), ball((5.0, 4.6), 2.2, 2.2, material="Spark"), ball((59.0, 4.6), 2.2, 2.2, material="Spark")]
    parts.append(box(10.0, 56.0, 54.0, 60.0, bevel=1.0, material="Wood"))
    return parts


def rain() -> list[Part]:
    """Rain down the window's panes: `RAIN_FRAMES` frames side by side, the last leading into the first."""
    parts: list[Part] = []
    for frame in range(RAIN_FRAMES):
        for drop in range(15):
            roll = sr._hash(drop, 7, 23)
            x = 16.0 + (roll % 321) / 10.0
            # Each falls the panes' height (44) in a round, from a place of its own.
            y = 9.5 + (roll // 337 % 44 + 44.0 * frame / RAIN_FRAMES * (1 + roll % 2)) % 44.0
            long = min(3.2, 53.5 - y)
            if 30.0 < x < 34.0 or 28.0 - long < y < 31.4 or long < 0.8:
                continue
            parts.append(rod((frame * WINDOW_SIZE[0] + x, y), (frame * WINDOW_SIZE[0] + x - 0.5, y + long), 0.32, material="Mana" if roll % 3 else "Ice", seam=False))
    return parts


def old_staffs() -> list[Part]:
    """The staffs he was done with, in a heap: each was the favourite once, for a week."""
    parts: list[Part] = [ball((46.0, 46.0), 42.0, 5.0, colour=INK, seam=False)]
    heads = ("Ice", "Fire", "Arc", "Void", "Leaf", "Mana", "Spark", "Bone", "Water")
    lies = ((8.0, 44.0, 74.0, 34.0), (84.0, 45.0, 22.0, 32.0), (14.0, 38.0, 80.0, 25.0), (70.0, 42.0, 12.0, 24.0), (30.0, 46.0, 88.0, 38.0), (62.0, 40.0, 36.0, 12.0), (24.0, 40.0, 56.0, 14.0), (52.0, 45.0, 4.0, 36.0), (40.0, 44.0, 70.0, 16.0))
    for n, (x0, y0, x1, y1) in enumerate(lies):
        parts.append(rod((x0, y0), (x1, y1), 1.9, 1.5, material="Wood", surface="grain"))
        long = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5
        ux, uy = (x1 - x0) / long, (y1 - y0) / long
        parts.append(rod((x1 - ux * 4.0, y1 - uy * 4.0), (x1 - ux * 2.0, y1 - uy * 2.0), 2.5, material="Spark"))
        if n % 3 == 0:
            parts.append(ball((x1 + ux * 3.0, y1 + uy * 3.0), 4.6, 4.6, material=heads[n], glint=True))
        elif n % 3 == 1:
            # A crook, cracked open.
            for a, b in (((0.0, 0.0), (5.0, -4.0)), ((5.0, -4.0), (3.0, -9.0)), ((3.0, -9.0), (-3.0, -8.5))):
                parts.append(rod((x1 + a[0], y1 + a[1]), (x1 + b[0], y1 + b[1]), 1.9, 1.5, material=heads[n]))
        else:
            parts.append(poly([(x1, y1 - 7.0), (x1 + 2.2, y1 - 2.2), (x1 + 6.5, y1), (x1 + 2.2, y1 + 2.0), (x1, y1 + 5.0), (x1 - 2.2, y1 + 2.0), (x1 - 6.5, y1), (x1 - 2.2, y1 - 2.2)], bevel=1.0, material=heads[n]))
        if n in (0, 3, 4, 7):
            # It still has its eyes, shut.
            for side in (-1.8, 1.8):
                parts.append(rod((x1 + ux * 3.0 + side - 0.9, y1 + uy * 3.0 + 0.3), (x1 + ux * 3.0 + side + 0.9, y1 + uy * 3.0 + 0.3), 0.4, colour=INK, seam=False))
    return parts


def papers() -> list[Part]:
    """Rolled papers in a heap, tied and untied, and one read halfway."""
    parts: list[Part] = []
    rolls = ((6.0, 32.0, 28.0, 29.0), (24.0, 33.0, 48.0, 31.0), (12.0, 26.0, 36.0, 24.0), (28.0, 25.0, 50.0, 27.0), (18.0, 19.0, 40.0, 18.0), (24.0, 13.0, 36.0, 10.0))
    for n, (x0, y0, x1, y1) in enumerate(rolls):
        parts += [rod((x0, y0), (x1, y1), 3.4, material="Bone"), ball((x1 + 0.4, y1), 1.9, 2.8, material="Bone"), ball((x1 + 0.6, y1), 0.8, 1.4, colour="#4a4663", seam=False)]
        if n % 2 == 0:
            mid = ((x0 + x1) * 0.5, (y0 + y1) * 0.5)
            parts.append(box(mid[0] - 1.2, mid[1] - 3.6, mid[0] + 1.2, mid[1] + 3.6, bevel=0.6, material="Fire"))
    parts.append(poly([(38.0, 33.0), (52.0, 31.0), (54.0, 36.0), (41.0, 37.4)], bevel=0.4, material="Bone"))
    for line in range(2):
        parts.append(rod((42.0, 34.0 + line * 1.4), (50.0, 32.8 + line * 1.4), 0.28, material="Stone", seam=False))
    return parts


def basket() -> list[Part]:
    parts: list[Part] = [ball((23.0, 22.0), 20.0, 8.0, material="Wood"), ball((23.0, 20.5), 16.5, 5.6, material="Fire")]
    return parts


def cat() -> list[Part]:
    """The cat, asleep, curled up: a layer of its own, for it breathes."""
    parts: list[Part] = [ball((23.0, 16.5), 13.0, 7.2, material="Oil"), ball((13.5, 14.5), 6.0, 5.2, material="Oil")]
    for x in (9.8, 15.4):
        parts.append(poly([(x - 1.9, 11.8), (x + 0.2, 6.8), (x + 2.2, 11.4)], bevel=0.7, material="Oil"))
    parts += [rod((34.0, 18.0), (28.0, 22.5), 2.4, material="Oil"), rod((28.0, 22.5), (16.0, 21.5), 2.4, 1.6, material="Oil")]
    for x in (11.2, 15.6):
        parts.append(rod((x - 1.1, 15.0), (x + 1.1, 15.2), 0.4, colour=INK, seam=False))
    parts.append(ball((13.2, 17.2), 0.8, 0.6, material="Skin", seam=False))
    return parts


def rim() -> list[Part]:
    """The basket's front edge, over the cat."""
    parts: list[Part] = []
    for n in range(9):
        x = 5.0 + n * 4.5
        y = 22.5 + 5.2 * (1.0 - ((n - 4.0) / 4.0) ** 2) ** 0.5
        parts.append(ball((x, y), 3.0, 2.6, material="Wood"))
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
    # Papers, an ink pot (`quill` stands in it), books in a heap, and a candle.
    for x, y, lean in ((12.0, 27.0, 2.0), (17.0, 30.0, -1.5), (66.0, 28.0, 1.0)):
        parts.append(poly([(x, y), (x + 13.0, y + lean * 0.4), (x + 12.0 + lean, y + 8.0), (x - 1.0 + lean, y + 7.6)], bevel=0.4, material="Bone"))
        for line in range(3):
            parts.append(rod((x + 2.0 + lean * 0.4, y + 2.0 + line * 1.8), (x + 9.0 + lean * 0.4, y + 2.2 + line * 1.8), 0.28, material="Stone", seam=False))
    parts += [box(82.0, 24.0, 97.0, 28.0, bevel=0.8, material="Fire"), box(83.0, 20.5, 96.0, 24.0, bevel=0.8, material="Water"), box(84.5, 17.0, 97.0, 20.5, bevel=0.8, material="Void")]
    parts += [ball((34.0, 28.5), 3.0, 2.8, material="Mana")]
    parts += [ball((7.5, 25.0), 4.0, 1.7, material="Spark"), rod((7.5, 24.0), (7.5, 15.0), 2.0, material="Bone"), ball((7.5, 11.0), 1.6, 3.4, material="Fire", glint=True)]
    return parts


def quill() -> list[Part]:
    """The quill in the ink pot, by itself: it rocks on its nib, the picture's bottom middle."""
    return [rod((QUILL_SIZE[0] * 0.5, 13.0), (QUILL_SIZE[0] * 0.5 + 4.5, 2.0), 0.5, 1.3, material="Bone")]


def stool() -> list[Part]:
    """What he sits on, for when he does not: three legs, a round seat, a cushion of his robe's cloth, sat flat."""
    x = 52.0
    return [
        rod((x, 56.0), (x, 66.0), 1.5, material="Wood"),
        rod((x - 9.0, 56.0), (x - 11.0, 70.0), 1.6, material="Wood"),
        rod((x + 9.0, 56.0), (x + 11.0, 70.0), 1.6, material="Wood"),
        ball((x, 55.0), 13.0, 4.6, material="Wood"),
        ball((x, 53.2), 11.6, 3.6, material="Night"),
        ball((x - 0.5, 52.6), 5.0, 1.2, colour=sr.PALETTE["Night"][0], seam=False),
    ]


def wizard() -> list[Part]:
    """The wizard on his stool, seen from behind: robe, white hair, his long hat hooked over. He is writing; he does not
    turn round. One man with the one who walks past behind the arches (tools/castle_art/walker.py)."""
    x = 52.0
    parts: list[Part] = [rod((x - 9.0, 58.0), (x - 11.0, 70.0), 1.6, material="Wood"), rod((x + 9.0, 58.0), (x + 11.0, 70.0), 1.6, material="Wood")]
    robe = [(x - 9.0, 27.0), (x + 9.0, 27.0), (x + 13.0, 36.0), (x + 14.0, 52.0), (x + 18.0, 68.5), (x + 9.0, 70.5), (x, 69.4), (x - 9.0, 70.5), (x - 18.0, 68.5), (x - 14.0, 52.0), (x - 13.0, 36.0)]
    parts.append(poly(robe, bevel=2.4, material="Night"))
    for fold, sway in ((-9.0, -4.0), (-3.0, -1.0), (4.0, 1.5), (10.0, 4.0)):
        parts.append(rod((x + fold * 0.7, 46.0), (x + fold + sway, 68.0), 0.7, 1.5, material="Night", seam=False))
    # Arms on the desk, elbows out; the right hand writes.
    for side in (-1.0, 1.0):
        parts += [rod((x + side * 9.0, 32.0), (x + side * 19.0, 40.0), 4.4, 4.8, material="Night"), rod((x + side * 19.0, 40.0), (x + side * 15.0, 32.0), 4.4, 3.4, material="Night"), ball((x + side * 14.5, 30.5), 2.4, 2.2, material="Skin")]
    # Hair down his back, in strands.
    parts.append(poly([(x - 8.0, 17.0), (x + 8.0, 17.0), (x + 9.0, 32.0), (x + 5.0, 42.0), (x, 46.0), (x - 5.0, 42.0), (x - 9.0, 32.0)], bevel=1.8, material="Bone"))
    for lock in (-5.0, -1.8, 1.8, 5.0):
        parts.append(rod((x + lock, 20.0), (x + lock * 0.7, 41.0 - abs(lock) * 0.5), 0.9, 0.5, material="Bone", seam=False))
    # The hat: a brim seen from behind and above, its crown as long as an arm, up and over in a hook.
    parts.append(ball((x, 17.0), 17.5, 5.2, material="Night"))
    parts.append(poly([(x - 9.4, 16.4), (x - 7.4, 4.0), (x - 4.6, -8.0), (x - 0.4, -17.0), (x + 5.4, -21.4), (x + 12.0, -20.6), (x + 16.6, -15.0), (x + 18.2, -6.0), (x + 17.0, 1.6), (x + 14.4, -5.0), (x + 11.4, -10.6), (x + 8.0, -11.0), (x + 6.8, -5.0), (x + 7.8, 5.0), (x + 9.4, 16.4), (x, 18.8)], bevel=2.2, material="Night"))
    parts.append(poly([(x - 9.2, 12.6), (x + 8.8, 12.6), (x + 9.4, 16.2), (x, 18.8), (x - 9.6, 16.2)], bevel=0.8, colour=sr.PALETTE["Night"][0]))
    parts += [rod((x - 5.0, 3.0), (x + 4.0, 0.6), 0.55, colour=sr.PALETTE["Night"][0], seam=False), rod((x - 2.6, -8.4), (x + 6.0, -9.6), 0.55, colour=sr.PALETTE["Night"][0], seam=False)]
    return [sr.moved(part, 0.0, 1.5 + HAT_ROOM) for part in parts]


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {
        "wizards_desk/desk": (desk, DESK_SIZE),
        "wizards_desk/quill": (quill, QUILL_SIZE),
        "wizards_desk/stool": (stool, DESK_SIZE),
        "wizards_bed/bed": (bed, BED_SIZE),
        "wizards_shelf/shelf": (shelf, SHELF_SIZE),
        "wizards_shelf/shelf_b": (functools.partial(shelf, 12), SHELF_SIZE),
        "wizards_shelf/shelf_c": (functools.partial(shelf, 27), SHELF_SIZE),
        "wizards_shelf/jars": (jars, SHELF_SIZE),
        "wizards_window/window": (window, WINDOW_SIZE),
        "wizards_window/rain": (rain, (WINDOW_SIZE[0] * RAIN_FRAMES, WINDOW_SIZE[1])),
        "wizards_stand/stand": (stand, STAND_SIZE),
        "wizards_old_staffs/heap": (old_staffs, OLD_STAFFS_SIZE),
        "wizards_papers/heap": (papers, PAPERS_SIZE),
        "wizards_cat/basket": (basket, CAT_SIZE),
        "wizards_cat/cat": (cat, CAT_SIZE),
        "wizards_cat/rim": (rim, CAT_SIZE),
    }
    files = {PROPS / f"{name}@2x.png": functools.cache(lambda parts=parts, size=size: sr.draw(parts(), *size)) for name, (parts, size) in drawn.items()}
    files[PROPS / "wizards_desk/wizard@2x.png"] = functools.cache(lambda: sr.draw(wizard(), DESK_SIZE[0], DESK_SIZE[1] + HAT_ROOM))
    return files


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
