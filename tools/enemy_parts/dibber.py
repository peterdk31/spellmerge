# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Dibber: the head gardener's planting staff. A bulb with a warm heart, held by living roots on a short peg with a
steel point. Its skins open as it winds up, its flower opens a petal at a time, and a bed it shoots across lights its
heart in that bed's element."""

from __future__ import annotations

from boss_designs.shapes import limb, mass
from garden_shapes import GOLD, STEEL, WOOD, bar, dot, star
from sprite_rules import PALETTE, Part, Point, ball, box, poly

from . import LoosePart, upright

# How far past the cell its flower reaches; the middle of its bulb.
_TALL = 24
_Y = 1.0
_FLOWER: Point = (16.0, _Y - 10.0)


def _heart(material: str) -> list[Part]:
    outer = [(8.4, _Y + 2.5), (10.2, _Y - 3.4), (14.4, _Y - 7.6), (17.6, _Y - 7.6), (21.8, _Y - 3.4), (23.6, _Y + 2.5), (20.0, _Y + 7.4), (12.0, _Y + 7.4)]
    inner = [(11.7, _Y + 3.0), (13.0, _Y - 2.4), (16.0, _Y - 5.0), (19.0, _Y - 2.4), (20.3, _Y + 3.0), (16.0, _Y + 5.6)]
    return [mass(outer, rim=2.4, lean=0.5, material=material), mass(inner, rim=2.0, colour=PALETTE[material][1 if material == "Spark" else 2], seam=False)]


def _skin(side: int) -> list[Part]:
    """One of the two papery skins peeled off the bulb."""

    def at(x: float, y: float) -> Point:
        return 16.0 + side * x, _Y + y

    rim = [at(0.6, -8.4), at(4.4, -5.2), at(7.4, -0.6), at(8.6, 3.6), at(5.0, 7.8), at(2.2, 7.6), at(5.0, 3.2), at(4.0, -1.4), at(1.0, -5.6)]
    return [
        mass(rim, rim=1.6, lean=0.5, material="Skin", cracks=[[at(2.6, -6.0), at(6.2, -0.4), at(6.8, 4.6)], [at(4.8, -4.4), at(7.6, 1.0)]]),
        poly([at(7.6, -1.2), at(10.6, -3.2), at(8.8, 1.4)], bevel=0.4, material="Skin"),
    ]


def _roots(side: int) -> list[Part]:
    """The long root behind the bulb, curled over its shoulder, and a hair of it."""

    def at(x: float, y: float) -> Point:
        return 16.0 + side * x, _Y + y

    return [
        limb([at(2.0, 11.6), at(8.6, 9.4), at(11.2, 2.4), at(10.4, -3.6), at(8.0, -5.8), at(7.2, -3.9)], [2.1, 1.9, 1.6, 1.2, 0.9, 0.5], seed=4 + side, **WOOD),  # type: ignore[arg-type]
        limb([at(10.4, 5.6), at(12.6, 6.4), at(13.0, 8.4)], [0.9, 0.6, 0.35], seed=2, **WOOD),  # type: ignore[arg-type]
    ]


def _fingers(side: int) -> list[Part]:
    """The short roots before the bulb: they hold it."""

    def at(x: float, y: float) -> Point:
        return 16.0 + side * x, _Y + y

    return [
        limb([at(1.6, 11.4), at(5.8, 8.6), at(7.4, 4.6), at(5.6, 3.3)], [1.8, 1.6, 1.1, 0.6], seed=9 + side, **WOOD),  # type: ignore[arg-type]
        limb([at(0.8, 11.6), at(2.6, 8.6), at(3.0, 6.4)], [1.6, 1.3, 0.7], seed=7, **WOOD),  # type: ignore[arg-type]
    ]


def _bud() -> list[Part]:
    """Its flower, shut, on its stem between two sword leaves."""
    x, y = _FLOWER
    parts: list[Part] = [limb([(16.0, _Y - 5.0), (16.0, _Y - 8.0), (x, y + 1.0)], [1.1, 1.0, 0.9], material="Leaf")]
    for side in (-1, 1):
        blade = [(16.0 + side * 0.6, _Y - 5.0), (16.0 + side * 3.4, _Y - 9.5), (16.0 + side * 6.6, _Y - 11.5), (16.0 + side * 4.0, _Y - 7.2)]
        parts.append(mass(blade, rim=0.6, material="Leaf", surface="vein"))
    return parts + [
        mass([(x - 2.0, y + 1.4), (x - 1.6, y - 2.0), (x, y - 5.0), (x + 1.6, y - 2.0), (x + 2.0, y + 1.4)], rim=1.2, material="Fire", cracks=[[(x, y + 1.0), (x - 0.2, y - 3.0)]]),
        mass([(x - 2.3, y + 2.2), (x - 1.9, y - 0.6), (x, y + 0.8), (x + 1.9, y - 0.6), (x + 2.3, y + 2.2)], rim=0.8, smooth=False, material="Leaf"),
    ]


def _petal(material: str) -> list[Part]:
    """A petal as broad as the bloom is to be read from afar, in the shades of `material`."""
    x, y = _FLOWER
    rim = [(x, y + 1.8), (x - 2.6, y - 2.0), (x - 3.7, y - 6.2), (x - 2.0, y - 10.0), (x, y - 12.0), (x + 2.0, y - 10.0), (x + 3.7, y - 6.2), (x + 2.6, y - 2.0)]
    return [mass(rim, rim=1.4, lean=0.5, material=material, cracks=[[(x, y), (x, y - 7.6)]])]


def _middle() -> list[Part]:
    """The open flower's middle, bright, its threads up."""
    x, y = _FLOWER
    threads = [limb([(x, y), (x + dx, y - 4.6)], [0.4, 0.6], colour=PALETTE["Spark"][2], seam=False) for dx in (-2.2, 0.0, 2.2)]
    return [ball((x, y + 0.6), 3.0, 2.4, **GOLD), *threads]  # type: ignore[arg-type]


def _tag() -> list[Part]:
    """The packet its seeds came in, on a string."""
    red, gold, green = PALETTE["Fire"][1], PALETTE["Spark"][2], PALETTE["Leaf"][1]
    return [
        limb([(18.6, 12.8), (20.6, 13.2), (22.4, 15.0)], [0.45, 0.4, 0.45], colour=PALETTE["Bone"][1], seam=False),
        box(20.0, 15.0, 25.0, 21.4, corner=0.3, material="Bone"), box(20.0, 15.0, 25.0, 16.6, colour=red, seam=False),
        dot(22.5, 18.4, 1.1, red), dot(22.5, 18.4, 0.45, gold), box(22.2, 19.4, 22.8, 20.9, colour=green, seam=False),
    ]


PARTS = {
    "peg": LoosePart(
        [
            *_roots(-1), *_roots(1),
            upright([(12.6, 14.0), (19.4, 14.0), (18.4, 17.0), (19.6, 20.0), (18.2, 24.6), (13.8, 24.6), (12.4, 20.0), (13.6, 17.0)], bevel=1.4, seed=6, **WOOD),
            bar(12.6, 18.4, 19.4, 19.9, 0.5), bar(12.6, 21.2, 19.4, 22.7, 0.5),
            poly([(13.0, 24.4), (19.0, 24.4), (18.2, 27.6), (16.0, 31.6), (13.8, 27.6)], bevel=0.9, cracks=[[(16.0, 25.0), (16.0, 30.4)]], **STEEL),  # type: ignore[arg-type]
            bar(12.2, 23.4, 19.8, 25.6, 0.7),
        ],
        (16.0, 26.0),
    ),
    **{
        f"petal{name}": LoosePart(_petal(material), (_FLOWER[0], _FLOWER[1] + 1.0), room=_TALL)
        for name, material in (("", "Spark"), ("_fire", "Fire"), ("_frost", "Ice"), ("_lightning", "Blight"))
    },
    "bud": LoosePart(_bud(), (16.0, _Y - 5.0), room=_TALL),
    "middle": LoosePart(_middle(), (_FLOWER[0], _FLOWER[1] + 0.5), room=_TALL),
    "heart": LoosePart(_heart("Spark"), (16.0, _Y + 5.0), room=_TALL),
    "heart_fire": LoosePart(_heart("Fire"), (16.0, _Y + 5.0), room=_TALL),
    "heart_frost": LoosePart(_heart("Ice"), (16.0, _Y + 5.0), room=_TALL),
    "heart_lightning": LoosePart(_heart("Blight"), (16.0, _Y + 5.0), room=_TALL),
    "skin_left": LoosePart(_skin(-1), (13.0, _Y + 7.5), room=_TALL),
    "skin_right": LoosePart(_skin(1), (19.0, _Y + 7.5), room=_TALL),
    "tag": LoosePart(_tag(), (18.5, 13.0)),
    "collar": LoosePart([*_fingers(-1), *_fingers(1), bar(10.8, 11.0, 21.2, 14.4, 1.3), star((16.0, 12.7), 2.3, material="Bone")], (16.0, 12.5)),
}
