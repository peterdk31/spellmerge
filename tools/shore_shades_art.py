#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The shapes that the shore's standing things throw on the ground under its noon sun (docs/milestones/third-place.md,
"White noon, green cave"): `thrown@2x.png` beside each thing's own picture (content/props/<thing>/), one for each of its
drawings.

    python3 tools/shore_shades_art.py [names]    # writes every file, or those named
    python3 tools/shore_shades_art.py --check    # fails when a file differs from what the rules draw

A shade is thrown live (content/rooms/shore/noon_shades.tres and jungle_shades.tres, one sun: `WAY`, `LONG`), and what is
laid along the ground is a picture whose foot stands square to the way it falls. A thing's own picture stands on a level
line instead, so a wide one's shade would lie askew under it. This is that picture as the sun lays it: each pixel of the
thing, as high as it stands, over the whole of its ground's depth. It is never drawn itself. Python 3.10 and the
standard library only.
"""

from __future__ import annotations

import math
import re
import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ground_shape import read_png  # noqa: E402
from shore_paint import RGB, ROOT, Looks, Sheet, run  # noqa: E402

PROPS = ROOT / "content/props"
# The sun: the way its shades fall, and how long they are for each px of height (both `ShadeLight` files have them).
WAY = (0.72, 1.0)
LONG = 0.5
COLOUR: RGB = (40, 36, 72)
# Rows of a thrown shape for each px of height.
ROWS = 2


@dataclass(frozen=True)
class Thing:
    """What throws one: its pictures (one frame each, of so many in a row, the one it rests in), how far its picture's
    lower edge lies under its feet, and how deep the ground is that it stands on (px)."""

    pictures: tuple[str, ...]
    under: float
    deep: float
    frames: int = 1
    rests: int = 0


THINGS = {
    "palm": Thing(("still", "still_b"), 6, 2),
    "great_trunk": Thing(("still",), 8, 14),
    "fern": Thing(("still",), 4, 2),
    "broad_leaves": Thing(("still",), 3, 2),
    "driftwood": Thing(("still", "still_b"), 2, 9),
    "beach_rock": Thing(("still", "still_b"), 4, 13),
    "sandcastle": Thing(("still",), 5, 11),
    "thicket": Thing(("thick", "thick_b", "thick_c"), 0, 24, 5, 4),
}


@dataclass(frozen=True)
class Outline:
    """A thing's picture as a front of `wide` px, its foot in the middle: whether it shows at a place."""

    wide: int
    tall: int
    shows: frozenset[tuple[int, int]]

    def at(self, x: float, up: float) -> bool:
        return (math.floor(x * 2 + self.wide / 2), math.floor(self.tall - up * 2)) in self.shows


@lru_cache
def outline(thing: str, picture: str) -> Outline:
    of = THINGS[thing]
    w, h, pixels = read_png((PROPS / thing / f"{picture}@2x.png").read_bytes())
    wide = w // of.frames
    left = wide * of.rests
    shows = frozenset((x, y) for y in range(h) for x in range(wide) if pixels[(y * w + left + x) * 4 + 3] >= 128)
    return Outline(wide, max(y for _, y in shows) + 1, shows)


@lru_cache
def sunk(thing: str, picture: str) -> float:
    """How far its lowest pixel lies under its feet (px)."""
    of = THINGS[thing]
    _, h, _ = read_png((PROPS / thing / f"{picture}@2x.png").read_bytes())
    return of.under - (h - outline(thing, picture).tall) / 2


def way() -> tuple[float, float]:
    far = math.hypot(*WAY)
    return WAY[0] / far, WAY[1] / far


def in_shade(shape: Outline, low: float, deep: float, x: float, y: float) -> bool:
    """Whether the ground at (x, y) from its feet lies in its shade, its foot `low` under them."""
    wx, wy = way()
    back = 0.0
    while back <= deep:
        up = (y - low + back) / (LONG * wy)
        if up >= 0.0 and shape.at(x - up * LONG * wx, up):
            return True
        back += 0.5
    return False


@lru_cache
def box(thing: str) -> tuple[float, float, int]:
    """How high the thing stands for its shade (`PropStateLook.casts`), how much of the shape lies before its feet
    (`casts_below`), both as heights in px, and how far to either side it reaches (whole px): of all its drawings, for
    they share the numbers."""
    wx, wy = way()
    along: list[float] = []
    across: list[float] = []
    for picture in THINGS[thing].pictures:
        shape, low = outline(thing, picture), sunk(thing, picture)
        for px, py in shape.shows:
            up = (shape.tall - py) / 2
            for x in ((px - shape.wide / 2) / 2, (px + 1 - shape.wide / 2) / 2):
                for y in (low, low - THINGS[thing].deep):
                    gx, gy = x + up * LONG * wx, y + up * LONG * wy
                    along.append((gx * wx + gy * wy) / LONG)
                    across.append(abs(gx * wy - gy * wx))
    return math.ceil(max(along) * ROWS) / ROWS, math.ceil(-min(along) * ROWS) / ROWS, math.ceil(max(across))


def thrown(thing: str, picture: str) -> Sheet:
    high, below, half = box(thing)
    wx, wy = way()
    shape, low = outline(thing, picture), sunk(thing, picture)
    tall = round((high + below) * ROWS)
    sheet = Sheet(half * 2, math.ceil(tall / 2))
    sheet.h = tall
    sheet.pixels = sheet.pixels[: sheet.w * tall]
    for row in range(tall):
        down = (high - (row + 0.5) / ROWS) * LONG
        for column in range(sheet.w):
            over = (column + 0.5) / 2 - half
            if in_shade(shape, low, THINGS[thing].deep, wx * down + wy * over, wy * down - wx * over):
                sheet.put(column, row, COLOUR)
    return whole(sheet)


def whole(sheet: Sheet) -> Sheet:
    """`sheet` with its first and last rows shown: the game cuts a shape to what shows and lays it as high as its thing
    says, so a clear row would stretch it. Such a row takes the nearest one that shows."""
    rows = [sheet.pixels[y * sheet.w:(y + 1) * sheet.w] for y in range(sheet.h)]
    shown = [y for y, row in enumerate(rows) if any(pixel[3] for pixel in row)]
    for y in (*range(shown[0]), *range(shown[-1] + 1, sheet.h)):
        rows[y] = rows[shown[0] if y < shown[0] else shown[-1]]
    sheet.pixels = [pixel for row in rows for pixel in row]
    return sheet


def looks() -> Looks:
    found: Looks = {}
    for thing, of in THINGS.items():
        for picture in of.pictures:
            _, mark, variant = picture.partition("_")
            found[PROPS / thing / f"thrown{mark}{variant}@2x.png"] = lambda thing=thing, picture=picture: thrown(thing, picture)  # type: ignore[misc]
    return found


def light_of(name: str) -> tuple[tuple[float, float], float]:
    """The way and the length of the light in content/rooms/shore/`name`."""
    text = (ROOT / "content/rooms/shore" / name).read_text()
    x, y = re.search(r"^way = Vector2\(([\d.-]+), ([\d.-]+)\)", text, re.M).groups()  # type: ignore[union-attr]
    return (float(x), float(y)), float(re.search(r"^long = ([\d.]+)", text, re.M).group(1))  # type: ignore[union-attr]


def main(argv: list[str] | None = None) -> int:
    return run("shore_shades_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
