# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The enemies drawn in loose parts (docs/milestones/enemy-looks.md, "Loose parts"), a file an enemy:
its `PARTS`, each a `LoosePart` in world units on the enemy's 32x32 cell (its middle, (16, 16), is the
body's `Sprite`; (16, 30) its feet), found by folder (a new enemy's file needs no list).

A part's picture is cut to what it draws, so it takes no more of the shared texture page than it shows;
the tool writes the `position` and `offset` its node has in the scene into the enemy's `places.json`,
which tests/content/enemies/test_loose_parts.gd holds the scene to.
"""

from __future__ import annotations

import importlib
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

import sprite_rules as sr
from sprite_rules import Hit, Part
from staff_art import Canvas

# Room round the cell for what reaches past it (world units).
ROOM = 8


@dataclass(eq=False)
class LoosePart:
    """`shapes` (back to front), turning about `pivot` (whole art pixels: halves); hung from the part named `under` (none: the body);
    `room`: how far past the cell it may reach; `outlined`: with the dark line round it (not for light on another part); `like`: its picture is cut just as
    the part of that name is, so that it can take its place (`PhaseLook.parts`); both have the same `room`."""

    shapes: list[Part]
    pivot: tuple[float, float]
    under: str = ""
    room: int = ROOM
    outlined: bool = True
    like: str = ""


def upright(points: list[tuple[float, float]], **kw: object) -> Part:
    """A `poly` whose surface runs up it (the grain of standing wood) instead of across."""
    part = sr.poly(points, **kw)  # type: ignore[arg-type]
    across = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = across(x, y)
        return Hit(hit.normal, hit.v, hit.u) if hit is not None else None

    part.test = test
    return part


@dataclass
class Cut:
    picture: Canvas
    position: tuple[float, float]
    offset: tuple[float, float]


# The parts drawn so far: each is drawn once, however often its picture and its place are asked for.
_cuts: dict[LoosePart, Cut] = {}


def cut(name: str, parts: dict[str, LoosePart]) -> Cut:
    """The part drawn and cut to its picture, with its node's `position` (from the part it hangs from, in
    that part's art pixels, or from the body's sprite, in world units) and its picture's `offset`."""
    part = parts[name]
    if part not in _cuts:
        _cuts[part] = _cut(part, parts)
    return _cuts[part]


def _whole(part: LoosePart) -> Canvas:
    room = part.room
    return sr.draw([sr.moved(shape, room, room) for shape in part.shapes], 32 + 2 * room, 32 + 2 * room, outline=part.outlined)


def _cut(part: LoosePart, parts: dict[str, LoosePart]) -> Cut:
    room = part.room
    drawn = _whole(part)
    # All that take each other's place are cut to one box.
    first = parts[part.like] if part.like else part
    alike = [_whole(one) for one in parts.values() if one is first or (one.like and parts[one.like] is first)]
    rows = [y for y in range(drawn.height) if any(any(one.pixels[y]) for one in alike)]
    columns = [x for x in range(drawn.width) if any(one.pixels[y][x] for one in alike for y in rows)]
    x0, x1, y0, y1 = columns[0], columns[-1] + 1, rows[0], rows[-1] + 1
    # Even sizes: a centred sprite's pixels lie on whole art pixels.
    x1 += (x1 - x0) % 2
    y1 += (y1 - y0) % 2
    picture = Canvas(x1 - x0, y1 - y0)
    for y in range(y0, min(y1, drawn.height)):
        for x in range(x0, min(x1, drawn.width)):
            picture.pixels[y - y0][x - x0] = drawn.pixels[y][x]
    middle = ((x0 + x1) / 2 - room * sr.DETAIL, (y0 + y1) / 2 - room * sr.DETAIL)
    offset = (middle[0] - part.pivot[0] * sr.DETAIL, middle[1] - part.pivot[1] * sr.DETAIL)
    if part.under:
        above = parts[part.under].pivot
        position = ((part.pivot[0] - above[0]) * sr.DETAIL, (part.pivot[1] - above[1]) * sr.DETAIL)
    else:
        position = (part.pivot[0] - 16.0, part.pivot[1] - 16.0)
    return Cut(picture, position, offset)


def composed(parts: dict[str, LoosePart], names: list[str], width: int, height: int) -> Canvas:
    """The parts `names` (back to front) laid over each other at rest, on a picture of `width` by `height`
    world units whose foot is the cell's (a tall one reaches further up)."""
    out = Canvas(width * sr.DETAIL, height * sr.DETAIL)
    for name in names:
        one = cut(name, parts)
        x = round(parts[name].pivot[0] * sr.DETAIL + one.offset[0] - one.picture.width / 2) + (width - 32) // 2 * sr.DETAIL
        y = round(parts[name].pivot[1] * sr.DETAIL + one.offset[1] - one.picture.height / 2) + (height - 32) * sr.DETAIL
        for j, row in enumerate(one.picture.pixels):
            for i, colour in enumerate(row):
                if colour is not None:
                    out.pixels[y + j][x + i] = colour
    return out


def enemies() -> dict[str, dict[str, LoosePart]]:
    """Every enemy drawn in loose parts, by its folder's name."""
    return {name: importlib.import_module(f"enemy_parts.{name}").PARTS for name in _names()}


def sheets() -> dict[str, dict[str, Callable[[], Canvas]]]:
    """What else an enemy's file draws, by its folder's name: its `SHEETS` (a picture's name to what draws it), which are
    no loose parts (the frames of what its totem looks like: gameplay/actor/copy_art.gd)."""
    found = {name: getattr(importlib.import_module(f"enemy_parts.{name}"), "SHEETS", {}) for name in _names()}
    return {name: drawn for name, drawn in found.items() if drawn}


def _names() -> list[str]:
    return sorted(p.stem for p in Path(__file__).parent.glob("*.py") if p.stem != "__init__")
