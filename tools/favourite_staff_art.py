#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Favourite as a staff a player carries (content/wizard/staffs/favourite_staff/): its head sheet, its face and its
still picture, from the boss's own shapes and palette (tools/boss_designs/favourite.py), redrawn at a staff's size: the sprung
gold curl with its pearls and gem, its head in it, the ermine and the torn cloak in the player's colour, the white shaft
wound with gold and the gold foot. Its eyes and brows are a sheet of their own (`FaceArt`), so they stay level on a
turning staff and shut as every face's do.

    tools/favourite_staff_art.py            # writes every file
    tools/favourite_staff_art.py --check    # fails when a file differs from what the rules draw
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
from shapes import ball, band, limb, mass, poly, relit  # noqa: E402
from sprite_rules import OUTLINE, Part  # noqa: E402
from staff_art import Canvas  # noqa: E402

FOLDER = sr.ROOT / "content/wizard/staffs/favourite_staff"
Point = tuple[float, float]

# The staff lies along x, its grip at (0, 0) and its curl's crown at TIP (the .tres' `tip`), its foot at -BUTT
# (`butt`): 33 world units, a third longer than the curl staff's 24.
TIP, BUTT = 20.0, 13.0
# Its head's middle on the shaft's line (the .tres' `face_at`), its radius, and the curl round it.
FACE_AT, HEAD, CURL = 12.2, 3.7, 6.3
# The four players' ramps, among the materials the rules draw with.
PLAYERS = [f"Player {number + 1}" for number in range(len(staff_art.RAMPS))]
sr.PALETTE.update(zip(PLAYERS, staff_art.RAMPS))
# Its powdered face at this size: Bone in its curl's shade, dark enough for its white eyes.
sr.PALETTE["Powder"] = (sr.PALETTE["Stone"][1], sr.PALETTE["Stone"][2], sr.PALETTE["Bone"][0])
# One frame of the eyes' and the brows' sheets (world units), the head's middle in it.
FACE_FRAME, FACE_MIDDLE = (10, 10), (5.0, 5.0)


def _staff(player: str, side: float) -> list[Part]:
    """The staff along x, back to front, its gem on the side `side` (1 or -1) of it."""
    def at(*points: Point) -> list[Point]:
        return [(x, y * side) for x, y in points]

    line = at((-BUTT + 3.0, 0.4), (-5.0, -0.3), (0.0, 0.2), (5.0, 0.0))
    parts = [relit(limb(line, [1.0, 1.1, 1.2, 1.3], material="Bone"), 0.3, 0.7)]
    # Gold wound round the shaft, and its foot.
    parts += [band(line, t, 1.5, 0.55, 0.5, material="Spark", seam=False) for t in (0.12, 0.3, 0.47)]
    parts.append(mass(at((-BUTT + 4.6, -1.8), (-BUTT + 4.6, 1.8), (-BUTT + 1.8, 1.1), (-BUTT, 0.0), (-BUTT + 1.8, -1.1)), rim=0.9, smooth=False, wobble=0.0, material="Spark"))
    # The cloak off its neck, its one half torn short: the player's colour.
    parts.append(mass(at((5.4, 0.6), (5.0, 3.4), (1.2, 4.2), (-3.6, 5.4), (-3.2, 3.6), (-4.6, 2.6), (-2.0, 1.2)), rim=1.2, smooth=False, wobble=0.0, material=player))
    parts.append(mass(at((5.4, -0.6), (5.0, -3.4), (2.4, -3.8), (0.2, -4.6), (1.2, -3.0), (-0.8, -2.0), (1.6, -1.0)), rim=1.2, smooth=False, wobble=0.0, material=player))
    # The great curl, from the neck round the head, open at its end; its pearls and the gem that ends it.
    x = FACE_AT
    spiral = at(*((x + math.cos(t) * r, math.sin(t) * r) for t, r in ((2.55 + i * 0.36, CURL - i * 0.05) for i in range(15))))
    curl = at((6.2, 0.6)) + spiral
    parts.append(relit(limb(curl, [1.3, 1.5, 1.6, 1.55, 1.4, 1.25, 1.05], material="Spark"), 0.36, 0.8))
    parts += [ball(spiral[i], 0.55, 0.55, material="Bone", seam=False) for i in (3, 6, 9)]
    parts.append(ball(spiral[-1], 1.5, 1.5, material="Ice", glint=True))
    # Its ermine collar, under its curl.
    parts += [ball(point, 1.3, 1.45, material="Bone", seam=point[1] == 0.0) for point in at((3.7, -2.9), (3.7, 2.9), (3.3, -1.5), (3.3, 1.5), (3.1, 0.0))]
    # Its head, in the curl.
    parts.append(ball((x, 0.0), HEAD, HEAD, material="Powder", seam=False))
    return parts


def _turned(player: str, direction: int) -> list[Part]:
    """The staff pointing `direction` of the sheet's sixteen, mirrored where it points left, so the gem hangs down."""
    way = direction * math.tau / staff_art.DIRECTIONS
    side = -1.0 if math.cos(way) < -0.01 else 1.0
    return shapes.turned(_staff(player, side), (0.0, 0.0), way, staff_art.GRIP)


@functools.cache
def _head() -> Canvas:
    side = staff_art.FRAME * sr.DETAIL
    sheet = Canvas(side * staff_art.DIRECTIONS, side * len(PLAYERS))
    for row, player in enumerate(PLAYERS):
        for direction in range(staff_art.DIRECTIONS):
            sheet.blit(sr.draw(_turned(player, direction), staff_art.FRAME, staff_art.FRAME), direction * side, row * side)
    return sheet


# --- its face -----------------------------------------------------------------------------------------

# An eye, five art pixels wide and six high (o: white, a corner left out), and a shut one's lid. In the frame's art pixels.
EYE = (".ooo.", "ooooo", "ooooo", "ooooo", "ooooo", ".ooo.")
SHUT = ("#...#", ".###.")
EYES_LEFT, EYES_TOP = (4, 11), 8
# Each mood's brows (Face.Mood: neutral, raised, angry, furious, worried): the left one's row by column, the right one's mirrored.
BROWS = ((6, 5, 5, 5, 6), (5, 4, 4, 4, 5), (5, 5, 6, 6, 7), (6, 6, 7, 7, 8), (7, 6, 6, 5, 5))


def _look(canvas: Canvas, left: int, look: Point) -> None:
    for y, row in enumerate(EYE):
        for x, mark in enumerate(row):
            if mark == "o":
                canvas.pixels[EYES_TOP + y][left + x] = staff_art.BONE[2]
    at = (round(1.5 + look[0] * 1.5), round(2 + look[1] * 2))
    for y in range(2):
        for x in range(2):
            canvas.pixels[EYES_TOP + at[1] + y][left + at[0] + x] = OUTLINE


def _lid(canvas: Canvas, left: int) -> None:
    for y, row in enumerate(SHUT):
        for x, mark in enumerate(row):
            if mark == "#":
                canvas.pixels[EYES_TOP + 3 + y][left + x] = OUTLINE


def _strip(frames: list[Callable[[Canvas], None]]) -> Canvas:
    wide, high = (side * sr.DETAIL for side in FACE_FRAME)
    out = Canvas(wide * len(frames), high)
    for at, draw in enumerate(frames):
        frame = Canvas(wide, high)
        draw(frame)
        out.blit(frame, at * wide, 0)
    return out


def _eyes_frame(at: int) -> Callable[[Canvas], None]:
    def draw(canvas: Canvas) -> None:
        for left in EYES_LEFT:
            if at == 9:
                _lid(canvas, left)
            else:
                _look(canvas, left, (at % 3 - 1.0, at // 3 - 1.0))
    return draw


def eyes() -> Canvas:
    """Nine looks, then shut."""
    return _strip([_eyes_frame(at) for at in range(staff_art.EYE_COLUMNS)])


def brows() -> Canvas:
    def mood(rows: tuple[int, ...]) -> Callable[[Canvas], None]:
        def draw(canvas: Canvas) -> None:
            for x, y in enumerate(rows):
                canvas.pixels[y][EYES_LEFT[0] + x] = OUTLINE
                canvas.pixels[y][EYES_LEFT[1] + 4 - x] = OUTLINE
        return draw
    return _strip([mood(rows) for rows in BROWS])


def still() -> Canvas:
    """The head sheet with its eyes on it, looking ahead: for a picture of it over which no face is drawn."""
    sheet = Canvas(0, 0)
    drawn = _head()
    sheet.width, sheet.height, sheet.pixels = drawn.width, drawn.height, [list(row) for row in drawn.pixels]
    face = Canvas(*(side * sr.DETAIL for side in FACE_FRAME))
    _eyes_frame(4)(face)
    for row in range(len(PLAYERS)):
        for direction in range(staff_art.DIRECTIONS):
            way = direction * math.tau / staff_art.DIRECTIONS
            middle = (staff_art.GRIP[0] + math.cos(way) * FACE_AT, staff_art.GRIP[1] + math.sin(way) * FACE_AT)
            left, top = (round((middle[axis] - FACE_MIDDLE[axis]) * sr.DETAIL) for axis in (0, 1))
            sheet.blit(face, direction * staff_art.FRAME * sr.DETAIL + left, row * staff_art.FRAME * sr.DETAIL + top)
    return sheet


# --- files --------------------------------------------------------------------------------------------


def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {"head": _head, "eyes": eyes, "brows": brows, "still": still}
    return {FOLDER / f"{name}@2x.png": functools.cache(draw) for name, draw in drawn.items()}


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
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/favourite_staff_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
