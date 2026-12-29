#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The shapes that standing things throw on the ground under a sun or a light high over them: the Lost Shore's noon
(docs/milestones/third-place.md, "White noon, green cave") and the light down the hub's shaft
(docs/milestones/hub-look.md). A prop's is `thrown@2x.png` beside its own picture (content/props/<thing>/), one for each of
its drawings; a scenery sprite's is `<name>_thrown@2x.png`.

    python3 tools/thrown_shades_art.py [things]   # writes every file, or those of the things named (`THINGS`)
    python3 tools/thrown_shades_art.py --check    # fails when a file differs from what the rules draw

A shade is thrown live (`LIGHTS`: the `ShadeLight` files, each with this tool's `WAY` and `LONG`), and what is laid along
the ground is a picture whose foot stands square to the way it falls. A thing's own picture stands on a level line
instead, so a wide one's shade would lie askew under it. This is that picture as the sun lays it: each pixel of the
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
HUB = ROOT / "art/tilesets/hub"
# The lights that throw them.
LIGHTS = ("content/rooms/shore/noon_shades.tres", "content/rooms/shore/jungle_shades.tres", "content/rooms/hub/hub_shades.tres")
# The way the shades fall, and how long they are for each px of height.
WAY = (0.72, 1.0)
LONG = 0.5
COLOUR: RGB = (40, 36, 72)
# Rows of a thrown shape for each px of height.
ROWS = 2
# Half the width of a bush's leaf, of the bush's height.
LEAF = 0.12


@dataclass(frozen=True)
class Thing:
    """What throws one: its pictures (one frame each, of so many in a row, the one it rests in), how far its picture's
    lower edge lies under its feet, and how deep the ground is that it stands on (px). `leaves`: a round bush, whose
    outline laid over all its ground would be a box: it throws a fan of so many leaves instead (`fan`), one at its front
    edge and one at the middle of its ground. `scenery`: a plain sprite of the
    hub's scene, whose feet are its picture's lower edge (`CastShade.CASTS_ART`); its picture `_flipped` is it turned over."""

    pictures: tuple[str, ...]
    under: float
    deep: float
    frames: int = 1
    rests: int = 0
    leaves: int = 0
    scenery: bool = False

    def fronts(self) -> tuple[float, ...]:
        """How far behind its front edge its outlines stand (px): close together over all its ground, or a bush's two."""
        return (0.0, self.deep / 2) if self.leaves else tuple(i / 2 for i in range(int(self.deep * 2) + 1))

    def path(self, thing: str, picture: str) -> Path:
        return HUB / f"{thing}@2x.png" if self.scenery else PROPS / thing / f"{picture}@2x.png"

    def thrown_path(self, thing: str, picture: str) -> Path:
        _, mark, variant = picture.partition("_")
        return HUB / f"{thing}_thrown{mark}{variant}@2x.png" if self.scenery else PROPS / thing / f"thrown{mark}{variant}@2x.png"


THINGS = {
    "palm": Thing(("still", "still_b"), 6, 2),
    "great_trunk": Thing(("still",), 8, 14),
    "fern": Thing(("still",), 4, 0),
    "broad_leaves": Thing(("still",), 3, 0),
    "driftwood": Thing(("still", "still_b"), 2, 9),
    "beach_rock": Thing(("still", "still_b"), 4, 13),
    "sandcastle": Thing(("still",), 5, 11),
    "thicket": Thing(("thick", "thick_b", "thick_c"), 0, 24, 5, 4, leaves=8),
    "armory_stand": Thing(("idle",), 0, 12),
    "run_switch": Thing(("gong",), 0, 2),
    "fire_pit": Thing(("unlit",), 0, 8),
    "lantern": Thing(("", "_flipped"), 0, 2, scenery=True),
    "washing_line": Thing(("",), 0, 1, scenery=True),
    "heap": Thing(("",), 0, 14, scenery=True),
    "tower": Thing(("",), 0, 40, scenery=True),
    "boot": Thing(("",), 0, 16, scenery=True),
    "wardrobe": Thing(("",), 0, 10, 5, scenery=True),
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
    w, h, pixels = read_png(THINGS[thing].path(thing, picture).read_bytes())
    wide = w // of.frames
    left = wide * of.rests
    turned = picture == "_flipped"
    shows = frozenset((wide - 1 - x if turned else x, y) for y in range(h) for x in range(wide) if pixels[(y * w + left + x) * 4 + 3] >= 128)
    drawn = Outline(wide, max(y for _, y in shows) + 1, shows)
    return fan(drawn, of.leaves, of.pictures.index(picture)) if of.leaves else drawn


def fan(of: Outline, leaves: int, variant: int) -> Outline:
    """A bush as high and as wide as `of` that is all pointed leaves with light between their tips: `leaves` of them
    spread from its foot, the outer ones lower, each `variant` its own."""
    left, right = min(x for x, _ in of.shows), max(x for x, _ in of.shows) + 1
    high, half, middle = of.tall - min(y for _, y in of.shows), (right - left) / 2, (left + right) / 2
    shows: set[tuple[int, int]] = set()
    for i in range(leaves):
        side = (i + 0.5) / leaves * 2 - 1
        root = middle + side * half * 0.6
        # Every other leaf is a short one, and none is quite as long as the next of its kind.
        long = (0.98 if i % 2 == variant % 2 else 0.7) - 0.04 * ((i * 5 + variant * 3) % 4)
        tip_x, tip_up = middle + side * half * (0.55 + 0.45 * long), high * long * math.sqrt(1 - 0.72 * side * side)
        reach = math.hypot(tip_x - root, tip_up)
        dx, up = (tip_x - root) / reach, tip_up / reach
        for y in range(of.tall):
            for x in range(left, right):
                ax, ay = x + 0.5 - root, of.tall - y - 0.5
                along = (ax * dx + ay * up) / reach
                # Widest near half way up, and pointed.
                if 0 <= along <= 1 and abs(ax * up - ay * dx) <= LEAF * high * math.sin(math.pi * along ** 0.8):
                    shows.add((x, y))
    return Outline(of.wide, of.tall, frozenset(shows))


@lru_cache
def sunk(thing: str, picture: str) -> float:
    """How far its lowest pixel lies under its feet (px)."""
    of = THINGS[thing]
    _, h, _ = read_png(THINGS[thing].path(thing, picture).read_bytes())
    return of.under - (h - outline(thing, picture).tall) / 2


def way() -> tuple[float, float]:
    far = math.hypot(*WAY)
    return WAY[0] / far, WAY[1] / far


def in_shade(shape: Outline, low: float, fronts: tuple[float, ...], x: float, y: float) -> bool:
    """Whether the ground at (x, y) from its feet lies in its shade, its foot `low` under them."""
    wx, wy = way()
    for back in fronts:
        up = (y - low + back) / (LONG * wy)
        if up >= 0.0 and shape.at(x - up * LONG * wx, up):
            return True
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
                for y in (low, low - THINGS[thing].fronts()[-1]):
                    gx, gy = x + up * LONG * wx, y + up * LONG * wy
                    along.append((gx * wx + gy * wy) / LONG)
                    across.append(abs(gx * wy - gy * wx))
    return math.ceil(max(along) * ROWS) / ROWS, math.ceil(-min(along) * ROWS) / ROWS, math.ceil(max(across))


def thrown(thing: str, picture: str) -> Sheet:
    high, below, half = box(thing)
    wx, wy = way()
    shape, low, fronts = outline(thing, picture), sunk(thing, picture), THINGS[thing].fronts()
    tall = round((high + below) * ROWS)
    sheet = Sheet(half * 2, math.ceil(tall / 2))
    sheet.h = tall
    sheet.pixels = sheet.pixels[: sheet.w * tall]
    for row in range(tall):
        down = (high - (row + 0.5) / ROWS) * LONG
        for column in range(sheet.w):
            over = (column + 0.5) / 2 - half
            if in_shade(shape, low, fronts, wx * down + wy * over, wy * down - wx * over):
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
            found[of.thrown_path(thing, picture)] = lambda thing=thing, picture=picture: thrown(thing, picture)  # type: ignore[misc]
    return found


def light_of(name: str) -> tuple[tuple[float, float], float]:
    """The way and the length of the light in the file `name`."""
    text = (ROOT / name).read_text()
    x, y = re.search(r"^way = Vector2\(([\d.-]+), ([\d.-]+)\)", text, re.M).groups()  # type: ignore[union-attr]
    return (float(x), float(y)), float(re.search(r"^long = ([\d.]+)", text, re.M).group(1))  # type: ignore[union-attr]


def thing_of(path: Path) -> str:
    """The thing whose thrown shape the file `path` is."""
    return path.parent.name if path.is_relative_to(PROPS) else path.name.partition("_thrown")[0]


def main(argv: list[str] | None = None) -> int:
    return run("thrown_shades_art", looks(), __doc__ or "", argv, thing_of)


if __name__ == "__main__":
    sys.exit(main())
