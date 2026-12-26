# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Shapes the castle's foes share (tools/enemy_parts/: candelabra, feather_duster, door_knocker, latchkey,
snow_globe): the wizard's own household, turned brass, iron and dark wood. On top of tools/sprite_rules.py and
tools/boss_designs/shapes.py.

They are drawn from the picture the owner chose them from (docs/milestones/wizards-castle.md, "Enemies"), in its own
measures: `at` brings a point of that picture (200 wide, the foot at 214 down) onto a foe's 32x32 cell, its foot
at (16, 31), and `far` a length of it. About 70 world units tall, so a part has ROOM past the cell."""

from __future__ import annotations

from boss_designs.shapes import limb, mass
from sprite_rules import PALETTE, Part, Point, ball, box, poly

# How far past its cell a foe this tall reaches.
ROOM = 48
_SCALE = 0.32

# Metals and woods of the palette's own colours (docs/STYLE.md), mixed across its ramps: base the most, as any.
PALETTE.setdefault("Brass", (PALETTE["Wood"][1], PALETTE["Spark"][0], PALETTE["Spark"][1]))
PALETTE.setdefault("Mahogany", (PALETTE["Oil"][0], PALETTE["Wood"][0], PALETTE["Wood"][1]))
PALETTE.setdefault("Wax", (PALETTE["Skin"][1], PALETTE["Skin"][2], PALETTE["Bone"][2]))
PALETTE.setdefault("Plume", (PALETTE["Void"][0], PALETTE["Stone"][1], PALETTE["Bone"][0]))
PALETTE.setdefault("Claret", (PALETTE["Wood"][0], PALETTE["Fire"][0], PALETTE["Wood"][1]))

BRASS = dict(material="Brass")
IRON = dict(material="Slate")
DARK_WOOD = dict(material="Mahogany", surface="grain")
RUST = PALETTE["Wood"][1]


def at(x: float, y: float) -> Point:
    """A point of the owner's picture on the cell."""
    return 16.0 + (x - 100.0) * _SCALE, 31.0 + (y - 214.0) * _SCALE


def far(length: float) -> float:
    return length * _SCALE


def half(point: Point) -> Point:
    """The nearest whole art pixel, for a part's pivot."""
    return round(point[0] * 2.0) / 2.0, round(point[1] * 2.0) / 2.0


def blob(x: float, y: float, rx: float, ry: float, lean: float = 0.8, **kw: object) -> Part:
    return ball(at(x, y), far(rx), far(ry), lean=lean, **kw)  # type: ignore[arg-type]


def slab(x: float, y: float, wide: float, high: float, corner: float = 0.6, **kw: object) -> Part:
    """An upright box about its middle."""
    (x0, y0), (x1, y1) = at(x - wide / 2, y - high / 2), at(x + wide / 2, y + high / 2)
    return box(x0, y0, x1, y1, corner=corner, **kw)  # type: ignore[arg-type]


def bent(points: list[Point], radii: list[float], **kw: object) -> Part:
    return limb([at(*p) for p in points], [far(r) for r in radii], **kw)


def form(points: list[Point], rim: float = 2.4, **kw: object) -> Part:
    return mass([at(*p) for p in points], rim=rim, **kw)  # type: ignore[arg-type]


def cut(points: list[Point], bevel: float = 0.5, **kw: object) -> Part:
    return poly([at(*p) for p in points], bevel=bevel, **kw)  # type: ignore[arg-type]


def shaft(top: float, thick: float, bands: tuple[float, ...], seed: int = 1, foot: str = "Brass", bound: str = "Brass", **kw: object) -> list[Part]:
    """A straight shaft from `top` down with turned rings at `bands` and a pointed ferrule."""
    parts = [bent([(100.0, 200.0), (100.0, (top + 200.0) / 2.0), (100.0, top)], [thick * 0.88, thick, thick], seed=seed, **kw)]
    parts.append(cut([(100.0 - thick * 1.1, 194.0), (100.0 + thick * 1.1, 194.0), (100.0 + thick * 0.6, 205.0), (100.0, 216.0), (100.0 - thick * 0.6, 205.0)], bevel=0.8, material=foot))
    for y in (*bands, 192.0):
        parts.append(slab(100.0, y, thick * 2.0 + 9.0, 9.5, 0.9, material=foot if y == 192.0 else bound))
    return parts
