#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The wizard of the intro (gameplay/flow/intro.gd), drawn at 2x detail by tools/sprite_rules.py: the man of the castle and
the ending (docs/milestones/wizards-castle.md) from head to slipper, his robe and long hat the colour of night, his white
beard to his belt. Two sheets of the same frames: himself, and the fingers that close over what he holds.

    tools/intro_wizard_art.py            # writes both
    tools/intro_wizard_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

STORY = sr.ROOT / "art/story"
# A frame, and where he stands in it: his feet's middle (world units).
SIZE = (44, 44)
X, FEET = 20.0, 42.0
INK, EYE, IRIS = "#14121f", "#f4f1ea", sr.PALETTE["Mana"][2]
# What he holds, from his feet's middle: the old staff in the hand before him, the new one behind.
BEFORE, BEHIND = (17.0, -16.0), (-11.0, -15.0)

# Each frame: how far his step has swung (-1 to 1), where his head is turned (-1 back, 1 ahead), where he looks (x, y), how
# far his brows are up, his mouth ("", "o" whistling), and
# whether his hand is open, the staff falling.
FRAMES: tuple[tuple[float, float, tuple[int, int], float, str, bool], ...] = (
    (1.0, 1.0, (1, 0), 0.0, "", False),
    (-1.0, 1.0, (1, 0), 0.0, "", False),
    (0.0, -1.0, (-1, 0), 0.5, "", False),
    (0.0, 1.0, (0, -1), 1.0, "o", False),
    (0.0, 1.0, (1, 1), 1.5, "o", True),
)


def _dot(x: float, y: float, wide: int, high: int, colour: str) -> Part:
    """A block of art pixels, its top left at (x, y)."""
    return box(x, y, x + wide * 0.5 - 0.01, y + high * 0.5 - 0.01, bevel=0.0, colour=colour, seam=False)


def himself(frame: int) -> list[Part]:
    step, turn, look, brows, mouth, lets_go = FRAMES[frame]
    x, y = X, FEET
    # What his head and shoulders are measured from.
    t = y + 4.0
    parts: list[Part] = []
    # His slippers, red, their toes curled up to a bell.
    for side in (-1.0, 1.0):
        sx, lift = x + side * 3.4 + step * side * 1.6, max(0.0, step * side) * 1.0
        parts += [ball((sx, y - 1.4 - lift), 3.4, 1.7, material="Fire"), rod((sx + 2.6, y - 1.8 - lift), (sx + 4.4, y - 3.6 - lift), 0.9, 0.6, material="Fire", seam=False), ball((sx + 4.6, y - 4.2 - lift), 0.8, 0.8, material="Spark", seam=False)]
    # The arm behind him, then his robe, the hem swinging with his step.
    parts.append(rod((x - 4.0, t - 23.0), (x + BEHIND[0] + 1.0, y + BEHIND[1] + 0.6), 2.6, 3.4, material="Night"))
    sway = step * 1.4
    hem = y - 2.8
    robe = [(x - 4.6, t - 25.5), (x + 4.6, t - 25.5), (x + 6.6, t - 20.0), (x + 6.4, y - 13.0), (x + 9.2 + sway, hem - 0.6), (x + 4.4 + sway, hem + 0.6), (x + sway * 0.6, hem - 0.4), (x - 4.6 + sway, hem + 0.6), (x - 9.4 + sway, hem - 0.6), (x - 6.8, y - 13.0), (x - 6.6, t - 20.0)]
    parts.append(poly(robe, bevel=1.6, material="Night"))
    for fold in (-5.4, -1.8, 2.4, 6.0):
        parts.append(rod((x + fold * 0.6, y - 12.0), (x + fold + sway, hem - 1.4), 0.4, 0.8, material="Night", seam=False))
    for stitch in range(8):
        parts.append(_dot(x - 8.0 + stitch * 2.2 + sway, hem - 2.0, 2, 1, sr.PALETTE["Spark"][1]))
    parts.append(box(x + 3.0 + sway * 0.5, hem - 7.0, x + 6.0 + sway * 0.5, hem - 4.0, bevel=0.5, material="Fire"))
    parts.append(box(x - 6.8, y - 14.0, x + 6.8, y - 12.4, bevel=0.5, material="Spark"))
    hx = x + turn * 1.0
    # His hair, his face, his beard over his belt.
    parts.append(poly([(hx - 5.6, t - 33.0), (hx + 5.6, t - 33.0), (hx + 6.0, t - 24.0), (hx + 4.4, t - 22.0), (hx - 4.4, t - 22.0), (hx - 6.0, t - 24.0)], bevel=1.0, material="Bone"))
    parts.append(ball((hx + turn * 0.6, t - 29.6), 4.4, 4.4, material="Skin"))
    tip = x + turn * 1.4 - step * 0.8
    parts.append(poly([(hx - 4.8, t - 27.6), (hx + 4.8, t - 27.6), (hx + 4.4, t - 21.0), (tip + 1.6, y - 13.6), (tip, y - 10.4), (tip - 1.6, y - 13.6), (hx - 4.4, t - 21.0)], bevel=1.2, material="Bone"))
    for lock in (-2.4, 0.0, 2.4):
        parts.append(rod((hx + lock, t - 25.0), (tip + lock * 0.35, y - 14.0 - abs(lock)), 0.35, 0.3, material="Bone", seam=False, surface="", colour=sr.PALETTE["Bone"][0]))
    fx = hx + turn * 1.4
    if mouth == "o":
        parts.append(_dot(fx - 0.5, t - 25.6, 3, 3, INK))
    # A moustache, and his nose over it.
    for side in (-1.0, 1.0):
        parts.append(rod((fx + side * 0.6, t - 27.2), (fx + side * 4.0, t - 25.8), 1.0, 0.5, material="Bone"))
    parts.append(ball((fx + turn * 0.5, t - 28.4), 1.4, 1.3, material="Skin"))
    for side in (-1.0, 1.0):
        ex = round((fx + side * 2.1 - 1.0) * 2.0) / 2.0
        parts += [_dot(ex, t - 31.5, 4, 4, EYE), _dot(ex + 0.5 + look[0] * 0.5, t - 31.0 + look[1] * 0.5, 2, 2, IRIS), _dot(ex + 0.5 + max(look[0], 0) * 0.5, t - 31.0 + max(look[1], 0) * 0.5, 1, 1, INK)]
        parts.append(rod((fx + side * 0.9, t - 32.0 - brows * 0.5), (fx + side * 3.8, t - 32.6 - brows), 0.7, 0.5, material="Bone", seam=False))
    # The hat: its brim, its brass band, its tall crown that has given up standing straight.
    back = -turn
    crown = [(-5.0, 34.4), (-4.2, 38.0), (-3.0, 41.4), (-0.6, 44.0), (2.6, 45.0), (6.0, 43.8), (8.6, 40.6), (9.0, 38.2), (6.4, 40.0), (4.4, 40.6), (4.4, 38.0), (5.0, 34.4)]
    parts.append(poly([(hx + cx * back, t - cy) for cx, cy in crown], bevel=1.4, material="Night"))
    parts.append(rod((hx - back * 1.6, t - 40.4), (hx + back * 2.0, t - 41.4), 0.4, material="Night", seam=False, colour=sr.PALETTE["Night"][0]))
    parts.append(box(hx - 5.2, t - 38.6, hx + 5.2, t - 36.6, bevel=0.5, material="Spark"))
    parts.append(ball((hx, t - 35.2), 9.6, 1.7, material="Night"))
    for stitch in range(7):
        parts.append(_dot(hx - 7.2 + stitch * 2.2, t - 34.4 - abs(stitch - 3) * 0.12, 2, 1, sr.PALETTE["Spark"][1]))
    # The arm before him, its sleeve wide at the wrist.
    wrist = (x + BEFORE[0] - 2.4, y + BEFORE[1] + 0.4)
    elbow = ((x + 4.4 + wrist[0]) * 0.5, max(wrist[1], t - 21.0) + 1.8)
    parts += [rod((x + 4.4, t - 22.0), elbow, 2.4, 2.8, material="Night"), rod(elbow, wrist, 2.8, 3.6, material="Night", seam=False)]
    if lets_go:
        parts += _open_hand(wrist)
    return parts


def _open_hand(wrist: tuple[float, float]) -> list[Part]:
    """His hand with its fingers spread: let go."""
    x, y = wrist[0] + 2.6, wrist[1] - 0.2
    ways = ((0.4, -2.6), (2.0, -2.2), (2.8, -0.8), (2.4, 1.0))
    return [rod((x, y), (x + dx, y + dy), 0.8, 0.6, material="Skin", seam=False) for dx, dy in ways] + [ball((x, y), 1.8, 1.7, material="Skin")]


def fingers(frame: int) -> list[Part]:
    """The fists over what he holds."""
    parts = _fist(X + BEHIND[0], FEET + BEHIND[1])
    if not FRAMES[frame][5]:
        parts += _fist(X + BEFORE[0], FEET + BEFORE[1])
    return parts


def _fist(x: float, y: float) -> list[Part]:
    return [ball((x, y), 2.4, 2.3, material="Skin")] + [box(x - 1.8, y - 1.0 + row, x + 1.8, y - 0.55 + row, bevel=0.0, colour=sr.PALETTE["Skin"][0], seam=False) for row in (0.0, 1.0)]


def files() -> dict[Path, Callable[[], Canvas]]:
    return {STORY / f"{name}@2x.png": (lambda draw=draw: sr.strip([draw(i) for i in range(len(FRAMES))], *SIZE)) for name, draw in (("wizard", himself), ("wizard_fingers", fingers))}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if not args.check:
            path.write_bytes(data)
            print(f"wrote {path.relative_to(sr.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/intro_wizard_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
