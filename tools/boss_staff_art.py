#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The unique staffs bosses leave (docs/milestones/kept-staffs.md, "Unique staffs"), each made of what its boss was, in the
player's colour: head sheets and, for one whose face rides its head, its eyes, brows and still picture.

- `broomstick` (Old Broom's): a bundle of gold straw bound on a knobbly shaft with the player's cord.
- `last_word` (the Last Mourner's): her cracked halo round the dark she looked out of, a torn hood of the player's colour
  behind it, on a pale shaft; two pale eyes in the dark.

    tools/boss_staff_art.py            # writes every file
    tools/boss_staff_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import shapes  # noqa: E402
import sprite_rules as sr  # noqa: E402
import staff_art  # noqa: E402
from shapes import ball, band, limb, mass, relit  # noqa: E402
from sprite_rules import Part  # noqa: E402
from staff_art import BONE, Canvas  # noqa: E402

STAFFS = sr.ROOT / "content/wizard/staffs"
Point = tuple[float, float]
# A staff along x, its grip at (0, 0), for the player colour named and the side (1 or -1) its loose parts hang to.
Design = Callable[[str, float], list[Part]]

# The four players' ramps, among the materials the rules draw with.
PLAYERS = [f"Player {number + 1}" for number in range(len(staff_art.RAMPS))]
sr.PALETTE.update(zip(PLAYERS, staff_art.RAMPS))
# The Mourner's light: her eyes and the rim of her dark.
SPIRIT = ("#1c6e7c", "#4fd6dc", "#c8f4ee")
DARK = "#14121f"


def _mirrored(side: float, *points: Point) -> list[Point]:
    return [(x, y * side) for x, y in points]


# --- Old Broom's -----------------------------------------------------------------------------------------

BROOM_BUTT = 12.0


def broomstick(player: str, side: float) -> list[Part]:
    at = functools.partial(_mirrored, side)
    line = at((-BROOM_BUTT + 0.5, 0.5), (-7.0, -0.5), (-2.0, 0.4), (3.0, -0.2), (8.0, 0.0))
    parts = [relit(limb(line, [1.15, 1.0, 1.1, 1.05, 1.2], material="Wood"), 0.3, 0.72)]
    parts += [ball(at((-5.6, 0.9))[0], 0.95, 0.8, material="Wood", seam=False), ball(at((3.9, -1.0))[0], 0.9, 0.75, material="Wood", seam=False)]
    # The straw: strands fanning from the binding, the outer ones longer bent, three shades of gold among them.
    strands = 11
    for order in sorted(range(strands), key=lambda n: -abs(n - (strands - 1) / 2)):
        out = (order - (strands - 1) / 2) / ((strands - 1) / 2)
        reach = 20.0 - 2.1 * out * out - (0.9 if order % 3 == 1 else 0.0) + (0.4 if order % 4 == 2 else 0.0)
        points = at((7.0, out * 1.1), (10.5, out * 2.3), (14.5, out * 4.1), (reach, out * 5.4 + (0.35 if order % 2 else -0.3)))
        shade = (0.2, 0.62) if order % 3 == 0 else ((0.62, 0.95) if order % 3 == 1 else (0.42, 0.8))
        parts.append(relit(limb(points, [0.85, 0.95, 0.85, 0.35], material="Spark", seam=order % 2 == 0), *shade))
    # Bound twice: a broad cord in the player's colour at its neck, a thin one where it opens; the knot's two ends hang.
    parts.append(limb(at((7.9, 2.0), (8.2, 0.0), (7.9, -2.0)), [1.55, 1.75, 1.55], material=player))
    parts.append(limb(at((11.5, 3.05), (11.8, 0.0), (11.5, -3.05)), [0.75, 0.9, 0.75], material=player))
    parts.append(limb(at((7.8, 1.6), (6.0, 3.3), (3.4, 3.6), (1.6, 4.8)), [0.95, 0.85, 0.75, 0.6], material=player))
    parts.append(limb(at((7.8, 1.6), (6.9, 4.1), (5.1, 5.6)), [0.95, 0.8, 0.6], material=player))
    parts.append(ball(at((7.7, 1.8))[0], 1.15, 1.15, material=player))
    return parts


# --- the Last Mourner's ----------------------------------------------------------------------------------

WORD_BUTT, FACE_AT, HALO = 12.0, 12.4, 5.5


def last_word(player: str, side: float) -> list[Part]:
    at = functools.partial(_mirrored, side)
    x = FACE_AT
    line = at((-WORD_BUTT + 0.5, 0.0), (-4.0, 0.25), (2.0, -0.2), (7.0, 0.0))
    parts = [relit(limb(line, [0.9, 1.05, 1.1, 1.25], material="Bone"), 0.34, 0.78)]
    parts += [band(line, t, 1.45, 0.55, 0.3, material="Ice", seam=False) for t in (0.06, 0.42, 0.62)]
    # The hood behind the halo: pointed past it, its two torn ends trailing back along the shaft.
    hood = at((20.0, 0.6), (17.4, 4.9), (12.6, 7.3), (8.0, 6.7), (3.4, 7.2), (-2.4, 6.0), (0.9, 4.9), (-0.4, 3.3), (3.3, 3.1), (5.2, 1.4),
              (5.2, -1.4), (2.6, -2.6), (3.7, -3.8), (0.2, -4.9), (4.8, -5.9), (8.4, -6.6), (12.6, -7.2), (17.2, -4.7))
    parts.append(mass(hood, rim=1.5, smooth=False, wobble=0.1, material=player))
    # Its folds.
    parts.append(limb(at((6.4, 5.0), (3.2, 5.6), (0.4, 5.3)), [0.25, 0.4, 0.2], colour=staff_art.RAMPS[PLAYERS.index(player)][0], seam=False))
    parts.append(limb(at((6.6, -4.9), (4.4, -4.9), (2.4, -4.6)), [0.25, 0.4, 0.2], colour=staff_art.RAMPS[PLAYERS.index(player)][0], seam=False))
    # The dark, a thin light round it, and the halo with a piece broken out of it.
    parts.append(ball((x, 0.0), HALO - 0.3, HALO - 0.3, colour=DARK, seam=False))
    parts.append(shapes.clip(ball((x, 0.0), HALO - 0.9, HALO - 0.9, colour=SPIRIT[0], seam=False), lambda px, py: math.hypot(px - x, py) > HALO - 1.45))
    first, last, steps = 0.62, math.tau + 0.1, 20
    ring = at(*((x + math.cos(first + (last - first) * n / steps) * HALO, math.sin(first + (last - first) * n / steps) * HALO) for n in range(steps + 1)))
    parts.append(relit(limb(ring, [0.75, 1.1, 1.15, 1.1, 0.7], material="Bone"), 0.34, 0.8))
    # The clasp that holds it to the shaft.
    parts.append(limb(at((6.2, 1.9), (6.5, 0.0), (6.2, -1.9)), [0.95, 1.15, 0.95], material="Ice"))
    return parts


# --- sheets ------------------------------------------------------------------------------------------------

DESIGNS: dict[str, Design] = {"broomstick": broomstick, "last_word": last_word}


@functools.cache
def head(name: str) -> Canvas:
    side = staff_art.FRAME * sr.DETAIL
    sheet = Canvas(side * staff_art.DIRECTIONS, side * len(PLAYERS))
    for row, player in enumerate(PLAYERS):
        for direction in range(staff_art.DIRECTIONS):
            way = direction * math.tau / staff_art.DIRECTIONS
            # Mirrored where it points left, so what hangs off it hangs down.
            hangs = -1.0 if math.cos(way) < -0.01 else 1.0
            parts = shapes.turned(DESIGNS[name](player, hangs), (0.0, 0.0), way, staff_art.GRIP)
            sheet.blit(sr.draw(parts, staff_art.FRAME, staff_art.FRAME), direction * side, row * side)
    return sheet


# The Last Word's face, in art pixels: an eye slanting down and out, the left one (the right one mirrored), its shut line.
FACE_FRAME, FACE_MIDDLE = (10, 10), (5.0, 5.0)
EYE = ("..oo", ".ooo", "oooo", "ooo.")
SHUT = ("...-", ".--.", "-...")
EYES_LEFT, EYES_RIGHT, EYES_TOP = 4, 12, 9
# Each mood's brows (Face.Mood: neutral, raised, angry, furious, worried): the left one's row by column.
BROWS = ((6, 6, 5, 5), (5, 5, 4, 4), (5, 5, 6, 7), (5, 6, 7, 7), (7, 6, 5, 4))


def _stamp(canvas: Canvas, rows: tuple[str, ...], left: int, top: int, colour: str, mirrored: bool) -> None:
    for y, row in enumerate(rows):
        for x, mark in enumerate(reversed(row) if mirrored else row):
            if mark != ".":
                canvas.pixels[top + y][left + x] = colour


def _eyes(canvas: Canvas, at: int) -> None:
    for left, mirrored in ((EYES_LEFT, False), (EYES_RIGHT, True)):
        if at == staff_art.EYE_COLUMNS - 1:
            _stamp(canvas, SHUT, left, EYES_TOP + 1, SPIRIT[1], mirrored)
            continue
        over, down = at % 3 - 1, at // 3 - 1
        _stamp(canvas, EYE, left + over, EYES_TOP + down, SPIRIT[2], mirrored)


def _brows(canvas: Canvas, mood: int) -> None:
    for x, y in enumerate(BROWS[mood]):
        canvas.pixels[y][EYES_LEFT + x] = SPIRIT[1]
        canvas.pixels[y][EYES_RIGHT + 3 - x] = SPIRIT[1]


def _strip(count: int, draw: Callable[[Canvas, int], None]) -> Canvas:
    wide, high = (side * sr.DETAIL for side in FACE_FRAME)
    out = Canvas(wide * count, high)
    for at in range(count):
        frame = Canvas(wide, high)
        draw(frame, at)
        out.blit(frame, at * wide, 0)
    return out


def still() -> Canvas:
    """The Last Word's head sheet with its face on it, looking ahead: for a picture over which no face is drawn."""
    drawn = head("last_word")
    sheet = Canvas(0, 0)
    sheet.width, sheet.height, sheet.pixels = drawn.width, drawn.height, [list(row) for row in drawn.pixels]
    face = Canvas(*(side * sr.DETAIL for side in FACE_FRAME))
    _eyes(face, 4)
    _brows(face, 4)
    for row in range(len(PLAYERS)):
        for direction in range(staff_art.DIRECTIONS):
            way = direction * math.tau / staff_art.DIRECTIONS
            middle = (staff_art.GRIP[0] + math.cos(way) * FACE_AT, staff_art.GRIP[1] + math.sin(way) * FACE_AT)
            left, top = (round((middle[axis] - FACE_MIDDLE[axis]) * sr.DETAIL) for axis in (0, 1))
            sheet.blit(face, direction * staff_art.FRAME * sr.DETAIL + left, row * staff_art.FRAME * sr.DETAIL + top)
    return sheet


def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        STAFFS / "broomstick/head@2x.png": functools.partial(head, "broomstick"),
        STAFFS / "last_word/head@2x.png": functools.partial(head, "last_word"),
        STAFFS / "last_word/still@2x.png": still,
        STAFFS / "last_word/eyes@2x.png": functools.partial(_strip, staff_art.EYE_COLUMNS, _eyes),
        STAFFS / "last_word/brows@2x.png": functools.partial(_strip, len(BROWS), _brows),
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
            print(f"wrote {path.relative_to(sr.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/boss_staff_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
