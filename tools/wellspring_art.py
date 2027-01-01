#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Wellspring staff (content/wizard/staffs/wellspring/): a round glass of mana held between two horns in the player's
colour, on a crooked Wood shaft. Drawn by tools/head_art.py's shape and light rules.

- `head@2x.png`: the head sheet, the glass empty and dark: the game fills it (`StaffStore`).
- `store@2x.png`: what is in the glass, apart from any staff: a column for each height of the mana's surface, from empty to
  full an art pixel at a time, a row for each step of its ripple.
- `still@2x.png`: the head sheet with the glass full, for pictures of it.

    tools/wellspring_art.py            # writes every file
    tools/wellspring_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import head_art  # noqa: E402
from head_art import DETAIL, M_DARK, M_GOLD, M_HEAD, Frame, Hit  # noqa: E402
from staff_art import BONE, OUTLINE, Canvas  # noqa: E402

FOLDER = head_art.ROOT / "content/wizard/staffs/wellspring"

# The glass: its middle along the staff (the .tres' `store_at`) and its radius, in world units.
GLASS_AT, GLASS = 14.0, 5.0
# How far round the glass from its foot the horns go (radians).
HORNS = 2.3
# The store sheet (gameplay/player/staff_store.gd): FRAME art pixels a side, LEVELS heights, RIPPLES rows.
FRAME, LEVELS, RIPPLES = 24, 21, 4
# docs/STYLE.md: Mana's three shades, the empty glass, and its surface.
MANA = ("#161c55", "#2c3aa8", "#6f86f0")
EMPTY = ("#14121f", "#161c55")
SURFACE = BONE[2]


def _glint(dx: float, dy: float) -> bool:
    """The light on the glass: an arc at its top left."""
    r = math.hypot(dx, dy)
    return GLASS - 1.45 < r < GLASS - 0.85 and -2.8 < math.atan2(dy, dx) < -1.95


def _mana(dx: float, dy: float, level: int, ripple: int) -> str | None:
    """The mana at (dx, dy) from the glass's middle with its surface `level` art pixels up, or None over it."""
    if level <= 0 or math.hypot(dx, dy) > GLASS:
        return None
    fill = level / (LEVELS - 1)
    # A full glass and a nearly empty one lie still.
    swell = 0.5 * min(1.0, 4.0 * fill * (1.0 - fill) * 1.5)
    under = dy - (GLASS - level / DETAIL) - swell * math.sin(dx * 1.1 + ripple * math.tau / RIPPLES)
    if under < 0.0:
        return None
    if under < 0.5 and level < LEVELS - 1:
        return SURFACE
    if _glint(dx, dy):
        return BONE[2]
    # Lit from within, the more of it the brighter.
    core = math.hypot(dx, dy - 0.8)
    if under < 1.0 or core < GLASS * (0.2 + 0.32 * fill):
        return MANA[2]
    return MANA[1] if core < GLASS * (0.55 + 0.4 * fill) else MANA[0]


def _wellspring(full: bool, frame: Frame, wx: float, wy: float) -> Hit | None:
    middle = frame.at(GLASS_AT)
    dx, dy = wx - middle[0], wy - middle[1]
    r = math.hypot(dx, dy)
    along, side = frame.local(wx, wy)
    ahead = along - GLASS_AT
    round_it = abs(math.atan2(side, -ahead))
    # The horns: two thick roots round the glass, thinning to ends that turn out.
    if round_it < HORNS:
        thin = (1.0 - round_it / HORNS) ** 0.5
        inner, outer = GLASS + 0.25, GLASS + 0.95 + 1.5 * thin
        if inner <= r <= outer:
            across = (r - (inner + outer) / 2.0) / ((outer - inner) / 2.0)
            return (M_HEAD, head_art._unit(dx / r * across * 1.1, dy / r * across * 1.1, 0.75), 50, None)
    for way in (1.0, -1.0):
        du = ahead + math.cos(HORNS) * (GLASS + 1.3)
        dv = side - way * math.sin(HORNS) * (GLASS + 1.3)
        if math.hypot(du, dv) <= 1.25:
            return (M_HEAD, frame.to_screen(du, dv, 0.7), 51 if way > 0.0 else 52, None)
    if r <= GLASS + 0.3:
        mana = _mana(dx, dy, LEVELS - 1, 0) if full else None
        dark = EMPTY[1] if dx + dy > GLASS * 0.8 else EMPTY[0]
        seam = r > GLASS
        return (M_DARK, (0.0, 0.0, 1.0), 53, OUTLINE if seam else mana or (BONE[0] if _glint(dx, dy) else dark))
    if 6.0 <= along <= 7.8:
        flare = 1.2 + (along - 6.0) / 1.8 * 0.9
        if abs(side) <= flare:
            return (M_GOLD, head_art._rod(frame, side / flare), 6, None)
    return head_art.shaft(frame, along, side, end=7.0, bend=lambda a: 0.5 * math.sin((a + 10.0) * 0.5), bands=((-1.8, 0.2),), cap=1.6, seed=5)


def _sheet(full: bool) -> Canvas:
    draw = functools.partial(_wellspring, full)
    return head_art.sheet_of(lambda direction, ramp: head_art.drawn(draw, direction, ramp))


def store() -> Canvas:
    sheet = Canvas(FRAME * LEVELS, FRAME * RIPPLES)
    for ripple in range(RIPPLES):
        for level in range(LEVELS):
            for y in range(FRAME):
                for x in range(FRAME):
                    at = tuple((place + 0.5 - FRAME / 2.0) / DETAIL for place in (x, y))
                    colour = _mana(at[0], at[1], level, ripple)
                    if colour is not None:
                        sheet.pixels[ripple * FRAME + y][level * FRAME + x] = colour
    return sheet


def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        FOLDER / "head@2x.png": functools.partial(_sheet, False),
        FOLDER / "still@2x.png": functools.partial(_sheet, True),
        FOLDER / "store@2x.png": store,
    }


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
            print(f"wrote {path.relative_to(head_art.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(head_art.ROOT)} differs from what tools/wellspring_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
