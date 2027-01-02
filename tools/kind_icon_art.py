#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The icons of the kinds of room (`RoomKind.icon`), drawn at 2x detail from their own shapes: what a
chamber run's door or a world run's bridge leads to, and what a room on either's map is, told by the
picture alone (the owner, 2026-12-29: "The icons for the doors in the chamber run needs to be easier to
decode"; "No words. The icons have to do it alone."; of the world run: "Yes, the same icons").

Each shows the thing itself as a player meets it in the room: a chest's crest (tools/chest_art.py), a
card's picture (tools/icon_art.py), the Spellmerger's anvil, the hollow's shrine, the shop's stall.
The fights for one sort of card are a family: one card, and over it one great mark that breaks its edge,
so every two differ in outline as well as colour.

One sheet, a column a kind (`ICONS`, in order), drawn whole at each size of `SIDES`, one under the other,
so a map shows it small without a pixel of it lost; one too full for the smallest is drawn otherwise there
(`SMALL`). After them the tick over a room that is done (`check`), and the mark of a fight behind a door,
two strays' staffs crossed (`fight_mark`), MARK art pixels a side.

The kinds find their column by the region of their `icon` (content/room_kinds/), so a new kind goes last,
and `gameplay/feel/kind_icon.gd` knows the sizes, the tick and the mark.

    tools/kind_icon_art.py           # writes the sheet
    tools/kind_icon_art.py --check   # fails when the file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icon_art  # noqa: E402
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, Point, ball, box, moved, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

SHEET = sr.ROOT / "art/room_kinds/icons@2x.png"
SIZE = 32
SIDES = (64, 48, 32, 24)
MARK = 30


def placed(parts: list[Part], x: float, y: float, scale: float = 1.0, turn: float = 0.0) -> list[Part]:
    return [moved(part, x, y, scale, turn) for part in parts]


def _star(points: int, outer: float, inner: float) -> list[Point]:
    return icon_art._star((0.0, 0.0), outer, inner, points, -math.pi / 2.0)


# --- Cards ---------------------------------------------------------------------------------------------


def card(wide: float = 8.0, tall: float = 11.0) -> list[Part]:
    """A card round (0, 0): a pale edge round a dark face, so whatever colour lies on it stands out."""
    return [
        box(-wide, -tall, wide, tall, bevel=0.7, corner=1.6, material="Bone"),
        box(-wide + 2.0, -tall + 2.0, wide - 2.0, tall - 2.0, bevel=0.6, corner=0.6, material="Slate", colour=PALETTE["Slate"][0], seam=False),
    ]


def cards() -> list[Part]:
    """Three cards in a fan, a gold star on the foremost."""
    return [
        *placed(card(5.6, 9.6), 8.6, 18.0, turn=-0.42),
        *placed(card(5.6, 9.6), 23.4, 18.0, turn=0.42),
        *placed(card(6.8, 11.4), 16.0, 17.2),
        moved(poly(_star(4, 7.4, 2.5), bevel=0.8, material="Spark", glint=True), 16.0, 17.2),
    ]


def _marked(mark: list[Part], wide: float = 8.0, tall: float = 11.0) -> list[Part]:
    return [*placed(card(wide, tall), 16.0, 17.6), *mark]


def fire() -> list[Part]:
    """A card burning: a flame as tall as the picture."""
    return _marked(placed(icon_art.fire(), 1.2, 0.2, 1.9), 9.0, 12.0)


def melee() -> list[Part]:
    """A card and the katana as its own card shows it, cutting past the card's edges."""
    return _marked(placed(icon_art.katana(), 0.0, 1.0, 1.94), 7.4, 10.4)


def triggers() -> list[Part]:
    """A card going off as its clock runs out: a shot's burst breaking out of it, a clock before it."""
    return [
        *placed(card(8.6, 12.0), 18.6, 15.0),
        moved(poly(_star(8, 12.6, 6.2), bevel=1.2, material="Fire", glint=True), 18.8, 12.8),
        moved(poly(_star(8, 7.6, 4.0), bevel=0.8, material="Spark", seam=False), 18.8, 12.8),
        ball((9.4, 22.0), 8.6, 8.6, lean=0.4, material="Spark", glint=True),
        ball((9.4, 22.0), 6.2, 6.2, colour=PALETTE["Bone"][2]),
        rod((9.4, 22.0), (9.4, 17.6), 0.9, colour=OUTLINE, seam=False), rod((9.4, 22.0), (12.8, 22.0), 0.9, colour=OUTLINE, seam=False),
    ]


def elements() -> list[Part]:
    """The four elements a chest may give, each as its own card shows it: flame, ice, bolt and drop, round a card."""
    return _marked([
        *placed(icon_art.lightning(), 0.0, 10.4, 0.9),
        *placed(icon_art.frost(), 17.2, 10.2, 0.9),
        *placed(icon_art.water(), 8.8, 17.0, 0.9),
        *placed(icon_art.fire(), 8.4, 0.0, 0.98),
    ], 6.4, 9.4)


def few_elements() -> list[Part]:
    """The four elements with no card behind them, larger: for a picture too small for five things."""
    return [
        *placed(icon_art.lightning(), -1.4, 7.4, 1.06),
        *placed(icon_art.frost(), 16.4, 7.6, 1.0),
        *placed(icon_art.water(), 7.6, 15.6, 1.04),
        *placed(icon_art.fire(), 7.2, -1.0, 1.1),
    ]


# --- Other rewards -------------------------------------------------------------------------------------


def coins() -> list[Part]:
    """Two stacks of gold, and one coin on edge before them."""
    def stack(x: float, foot: float, high: int) -> list[Part]:
        return [box(x - 6.0, foot - 3.4 * (at + 1), x + 6.0, foot - 3.4 * at + 0.4, bevel=0.9, corner=1.2, material="Spark", glint=at == high - 1) for at in range(high)]
    return [
        *stack(22.6, 29.0, 8), *stack(9.0, 29.0, 5),
        ball((14.6, 23.0), 7.2, 7.2, lean=0.45, material="Spark", glint=True),
        ring((14.6, 23.0), 5.0, 3.8, colour=PALETTE["Spark"][0], seam=False),
        moved(poly(_star(4, 3.2, 1.2), bevel=0.4, material="Spark", colour=PALETTE["Spark"][2], seam=False), 14.6, 23.0),
    ]


def staff() -> list[Part]:
    """A staff aslant, as a player holds it: its head curled round a jewel, its grip wound in gold."""
    middle = (21.4, 10.6)
    curl: list[Point] = [(2.4, 29.6), (8.6, 23.4), (13.2, 19.8), (17.6, 18.8)]
    for at in range(17):
        turn = math.radians(100.0 - at * 27.0)
        reach = 8.4 - at * 0.19
        curl.append((middle[0] + math.cos(turn) * reach, middle[1] + math.sin(turn) * reach))
    return [
        *[rod(a, b, 1.7, material="Wood", seam=at == 0) for at, (a, b) in enumerate(zip(curl, curl[1:]))],
        rod((6.4, 25.6), (10.4, 21.8), 2.2, material="Spark", surface="wrap"),
        ball(middle, 3.8, 3.8, material="Ice", glint=True),
    ]


def relic() -> list[Part]:
    """A great blue jewel in gold on its cushion."""
    return [
        ball((3.4, 28.0), 2.2, 2.2, material="Spark", glint=True), ball((28.6, 28.0), 2.2, 2.2, material="Spark", glint=True),
        poly([(4.0, 21.6), (9.0, 20.0), (23.0, 20.0), (28.0, 21.6), (29.0, 28.6), (24.0, 30.4), (8.0, 30.4), (3.0, 28.6)], bevel=1.4, material="Void"),
        rod((5.0, 25.8), (27.0, 25.8), 0.5, colour=PALETTE["Void"][0], seam=False),
        ring((16.0, 5.4), 4.2, 2.6, material="Spark"),
        ball((16.0, 15.4), 8.4, 8.2, lean=0.7, material="Spark"),
        ball((16.0, 15.4), 5.8, 5.8, material="Mana", glint=True),
        poly([(12.6, 14.4), (14.6, 11.6), (15.8, 12.6), (13.8, 15.2)], bevel=0.3, colour=PALETTE["Bone"][2], seam=False),
    ]


# --- Foes ----------------------------------------------------------------------------------------------


def _skull(eyes: str) -> list[Part]:
    """A skull round (0, 0), its eyes lit in `eyes`."""
    parts: list[Part] = [
        box(-5.0, 4.0, 5.0, 11.4, bevel=0.8, corner=1.4, material="Bone"),
        ball((0.0, 0.0), 9.4, 8.2, material="Bone", glint=True),
    ]
    for side in (-1.0, 1.0):
        parts += [
            poly([(side * 1.2, 2.0), (side * 6.6, -1.4), (side * 6.8, 2.6), (side * 4.4, 4.6), (side * 1.8, 4.2)], bevel=0.0, colour=OUTLINE),
            ball((side * 4.4, 2.0), 1.4, 1.4, colour=PALETTE[eyes][1], seam=False),
            box(side * 1.6 - 0.5, 8.4, side * 1.6 + 0.5, 11.6, bevel=0.0, colour=OUTLINE, seam=False),
        ]
    parts.append(poly([(0.0, 4.4), (1.1, 6.8), (-1.1, 6.8)], bevel=0.0, colour=OUTLINE, seam=False))
    return parts


def mini_boss() -> list[Part]:
    """A horned skull: two great horns out to its sides and up."""
    parts: list[Part] = []
    for side in (-1.0, 1.0):
        parts += [
            rod((16.0 + side * 6.0, 15.0), (16.0 + side * 11.4, 13.0), 3.0, 2.6, material="Wood", surface="wrap"),
            rod((16.0 + side * 11.4, 13.0), (16.0 + side * 13.0, 8.0), 2.6, 1.8, material="Wood", surface="wrap", seam=False),
            rod((16.0 + side * 13.0, 8.0), (16.0 + side * 11.6, 2.4), 1.8, 0.5, material="Bone", seam=False),
        ]
    return parts + placed(_skull("Spark"), 16.0, 18.4, 0.92)


def boss() -> list[Part]:
    """The crowned skull, fire in its eyes and round it."""
    crown = [(-9.6, -5.0), (-11.0, -15.0), (-5.6, -10.4), (0.0, -17.4), (5.6, -10.4), (11.0, -15.0), (9.6, -5.0)]
    fire_round = [(3.0, 30.4), (0.8, 23.0), (3.0, 18.4), (3.8, 21.0), (5.2, 15.0), (26.8, 15.0), (28.2, 21.0), (29.0, 18.4), (31.2, 23.0), (29.0, 30.4)]
    return [
        poly(fire_round, bevel=1.4, material="Fire", surface="flame"),
        *placed(_skull("Fire"), 16.0, 19.4),
        *placed([
            poly(crown, bevel=1.0, material="Spark", glint=True),
            ball((0.0, -8.4), 1.9, 1.9, material="Fire", glint=True),
            ball((-6.6, -7.6), 1.2, 1.2, material="Ice", glint=True), ball((6.6, -7.6), 1.2, 1.2, material="Ice", glint=True),
        ], 16.0, 19.0),
    ]


def _stray(turn: float, x: float, y: float) -> list[Part]:
    """A stray's staff, an ember on its head in a gold collar."""
    return placed([
        rod((0.0, 18.0), (0.0, -9.0), 1.6, material="Wood", surface="grain"),
        box(-2.4, -10.6, 2.4, -8.0, bevel=0.6, material="Spark"),
        ball((0.0, -13.6), 4.0, 4.0, material="Fire", glint=True),
    ], x, y, turn=turn)


def start() -> list[Part]:
    """Where a run begins: an open stone arch with the morning in it."""
    return [
        box(3.4, 2.0, 28.6, 30.4, bevel=1.2, corner=11.0, material="Slate"),
        box(9.0, 7.6, 23.0, 30.4, bevel=0.0, corner=7.0, colour=PALETTE["Spark"][1]),
        ball((16.0, 24.0), 6.0, 6.0, colour=PALETTE["Spark"][2], seam=False),
        box(1.6, 28.0, 30.4, 31.0, bevel=0.7, corner=0.5, material="Slate"), box(3.4, 14.0, 9.0, 28.0, bevel=0.9, material="Slate"), box(23.0, 14.0, 28.6, 28.0, bevel=0.9, material="Slate"),
        poly([(12.8, 1.0), (19.2, 1.0), (18.0, 8.6), (14.0, 8.6)], bevel=0.9, material="Bone"),
    ]


def challenge() -> list[Part]:
    """Two strays' staffs crossed behind a shield, a foe's angry eyes on it: the hard fight."""
    shield = [(7.0, 10.8), (16.0, 8.0), (25.0, 10.8), (24.6, 20.6), (21.4, 26.4), (16.0, 30.6), (10.6, 26.4), (7.4, 20.6)]
    inner = [(16.0 + (x - 16.0) * 0.76, 19.0 + (y - 19.0) * 0.78) for x, y in shield]
    parts = [*_stray(-0.78, 15.0, 15.4), *_stray(0.78, 17.0, 15.4), poly(shield, bevel=1.2, material="Spark"), poly(inner, bevel=0.8, colour=PALETTE["Fire"][0])]
    for side in (-1.0, 1.0):
        parts.append(poly([(16.0 + side * 0.8, 19.6), (16.0 + side * 6.0, 14.8), (16.0 + side * 5.8, 19.8), (16.0 + side * 3.0, 21.8)], bevel=0.0, colour=PALETTE["Spark"][2]))
    return parts


# --- Rooms with no fight, and what stands in them --------------------------------------------------------


def rune_hollow() -> list[Part]:
    """A great heap of runedust, as it lies where it drops, the hollow's shrine with its crystal behind it."""
    ice = PALETTE["Ice"]
    heap = [(0.8, 31.0), (1.4, 27.6), (4.0, 22.6), (7.6, 19.4), (11.6, 18.2), (15.6, 19.4), (19.2, 22.6), (22.0, 27.6), (22.8, 31.0)]
    specks = ((7.0, 24.0), (11.0, 21.0), (12.6, 25.6), (16.4, 23.6), (18.6, 27.6), (4.4, 28.4), (14.6, 28.8), (8.8, 28.4))
    return [
        box(13.0, 26.8, 31.0, 31.0, bevel=0.8, corner=0.6, material="Stone", raised=True),
        poly([(15.8, 27.0), (17.0, 13.0), (27.0, 13.0), (28.2, 27.0)], bevel=1.2, material="Stone", raised=True),
        box(14.6, 10.8, 29.4, 14.2, bevel=0.8, corner=0.6, material="Stone", raised=True),
        *[rod(a, b, 0.75, colour=ice[1], seam=False) for a, b in (((22.0, 16.0), (22.0, 24.6)), ((19.4, 16.2), (22.0, 19.6)), ((24.6, 16.2), (22.0, 19.6)))],
        poly([(22.0, 0.8), (26.4, 5.8), (22.0, 11.2), (17.6, 5.8)], bevel=1.4, material="Ice", glint=True),
        poly(heap, bevel=2.6, material="Mana"),
        *[box(x, y, x + 1.0, y + 1.0, bevel=0.0, colour=PALETTE["Bone"][2] if n % 3 == 0 else ice[2], seam=False) for n, (x, y) in enumerate(specks)],
    ]


def spellmerger() -> list[Part]:
    """The Spellmerger's anvil, two cards struck into one over it."""
    return [
        *placed(card(3.8, 5.6), 8.0, 8.0, turn=-0.35), *placed(card(3.8, 5.6), 24.0, 8.0, turn=0.35),
        moved(poly(_star(4, 7.4, 2.6), bevel=0.8, material="Spark", glint=True), 16.0, 8.6),
        poly([(1.0, 16.6), (8.4, 15.4), (30.0, 15.4), (30.0, 21.4), (9.8, 21.4), (5.0, 20.0)], bevel=1.0, material="Slate"),
        rod((11.0, 18.6), (27.6, 18.6), 0.8, colour=PALETTE["Mana"][2], seam=False),
        box(13.0, 21.0, 25.0, 26.0, bevel=1.0, material="Slate"),
        box(8.6, 25.4, 29.0, 30.8, bevel=1.0, corner=0.6, material="Slate"),
    ]


def shop() -> list[Part]:
    """The shop's stall: a striped awning, and under it on the counter a potion, a card and a coin."""
    parts: list[Part] = [
        box(4.0, 10.0, 6.4, 30.4, bevel=0.6, material="Wood"), box(25.6, 10.0, 28.0, 30.4, bevel=0.6, material="Wood"),
        *placed(card(2.7, 3.9), 16.0, 18.2),
        ball((10.0, 19.0), 2.8, 3.0, material="Fire", glint=True), box(9.0, 14.0, 11.0, 16.6, bevel=0.4, material="Bone"),
        ball((22.0, 19.0), 2.9, 2.9, lean=0.45, material="Spark", glint=True),
        box(2.0, 21.8, 30.0, 25.0, bevel=0.7, corner=0.4, material="Wood"),
        box(4.0, 24.6, 28.0, 30.6, bevel=0.6, material="Wood", surface="board"),
    ]
    for at in range(6):
        x = 1.0 + at * 5.0
        material = "Fire" if at % 2 == 0 else "Bone"
        inward = lambda v: 16.0 + (v - 16.0) * 0.8  # noqa: E731
        parts += [
            ball((x + 2.5, 11.0), 2.5, 2.6, material=material),
            poly([(inward(x), 1.6), (inward(x + 5.0), 1.6), (x + 5.0, 11.0), (x, 11.0)], bevel=0.5, material=material),
        ]
    return parts


def fountain() -> list[Part]:
    """The healing fountain: a full stone basin, drops springing from it, and the heart it mends."""
    def drop(x: float, y: float, scale: float) -> Part:
        return moved(icon_art.water()[0], x - 8.0 * scale, y - 8.0 * scale, scale)
    return [
        box(10.4, 25.6, 21.6, 31.0, bevel=0.9, material="Moonlight"),
        ball((16.0, 22.0), 14.6, 7.0, material="Moonlight"),
        ball((16.0, 20.4), 14.8, 4.6, material="Moonlight"),
        ball((16.0, 20.2), 12.2, 3.2, colour=PALETTE["Water"][1]),
        *[rod((x, 20.4), (x + 3.4, 20.4), 0.4, colour=PALETTE["Water"][2], seam=False) for x in (6.4, 20.6)],
        *[drop(16.0 + side * 12.2, 11.6, 0.42) for side in (-1.0, 1.0)],
        poly([(16.0, 17.6), (7.6, 9.0), (7.2, 5.0), (10.0, 1.4), (14.0, 1.6), (16.0, 4.2), (18.0, 1.6), (22.0, 1.4), (24.8, 5.0), (24.4, 9.0)], bevel=1.6, material="Fire", glint=True),
    ]


def magician() -> list[Part]:
    """The Magician's black hat, mouth up, the rabbit looking out of it."""
    parts: list[Part] = [ball((16.0, 18.4), 13.4, 3.4, material="Slate"), ball((16.0, 18.0), 10.4, 2.0, colour=OUTLINE)]
    for side in (-1.0, 1.0):
        parts += [
            moved(ball((0.0, 0.0), 2.5, 6.2, material="Bone"), 16.0 + side * 3.4, 6.6, turn=side * 0.16),
            moved(ball((0.0, 0.0), 1.0, 4.2, colour=PALETTE["Skin"][1], seam=False), 16.0 + side * 3.4, 7.0, turn=side * 0.16),
        ]
    parts += [
        ball((16.0, 14.6), 6.4, 5.4, material="Bone", glint=True),
        ball((13.4, 13.6), 1.0, 1.4, colour=OUTLINE), ball((18.6, 13.6), 1.0, 1.4, colour=OUTLINE),
        ball((16.0, 16.0), 1.1, 0.8, colour=PALETTE["Skin"][1], seam=False),
        poly([(5.4, 19.6), (10.0, 21.2), (22.0, 21.2), (26.6, 19.6), (24.2, 31.0), (7.8, 31.0)], bevel=1.4, material="Slate"),
        poly([(6.0, 21.0), (10.0, 22.2), (22.0, 22.2), (26.0, 21.0), (25.4, 25.0), (6.6, 25.0)], bevel=0.6, material="Spark"),
    ]
    return parts


def stairs() -> list[Part]:
    """The castle's great stair seen from its foot, a red runner up it to a lit door."""
    parts: list[Part] = [
        box(9.4, 1.0, 22.6, 14.0, bevel=1.0, corner=4.0, material="Slate"),
        box(11.6, 3.4, 20.4, 14.0, bevel=0.0, corner=3.0, colour=PALETTE["Spark"][1]),
    ]
    for at in range(5):
        half, y = 7.2 + at * 1.9, 11.4 + at * 3.9
        red = 3.0 + at * 0.9
        parts += [
            box(16.0 - half, y, 16.0 + half, y + 4.4, bevel=0.5, material="Slate"),
            box(16.0 - half, y, 16.0 + half, y + 1.5, bevel=0.4, material="Bone", seam=False),
            box(16.0 - red, y, 16.0 + red, y + 4.4, bevel=0.0, colour=PALETTE["Fire"][0], seam=False),
            box(16.0 - red, y, 16.0 + red, y + 1.5, bevel=0.0, colour=PALETTE["Fire"][1], seam=False),
        ]
    return parts


# --- Rooms only a world run has ---------------------------------------------------------------------------


def fight() -> list[Part]:
    """Two strays' staffs crossed: a fight, and nothing but it (the mark of a fight, large)."""
    return [*_stray(-0.72, 16.2, 14.6), *_stray(0.72, 15.8, 14.6)]


def _coin(x: float, y: float, r: float = 3.4) -> Part:
    return ball((x, y), r, r, lean=0.5, material="Spark", glint=True)


def treasure() -> list[Part]:
    """An iron-bound chest thrown open, gold heaped over its brim and spilling to the floor."""
    lid = [(6.4, 15.0), (3.0, 8.4), (5.4, 3.4), (10.4, 1.2), (21.6, 1.2), (26.6, 3.4), (29.0, 8.4), (25.6, 15.0)]
    inner = [(16.0 + (x - 16.0) * 0.76, 9.4 + (y - 8.4) * 0.74) for x, y in lid]
    return [
        poly(lid, bevel=1.4, material="Wood", surface="board"),
        poly(inner, bevel=0.0, colour=OUTLINE),
        *[_coin(x, y) for x, y in ((9.6, 14.6), (22.4, 14.6), (13.0, 10.8), (19.4, 11.0), (16.0, 14.2))],
        box(6.0, 16.6, 26.0, 28.6, bevel=0.9, corner=0.8, material="Wood", surface="board"),
        *[box(x, 16.4, x + 3.2, 29.0, bevel=0.6, material="Slate") for x in (5.2, 23.6)],
        box(4.8, 15.8, 27.2, 18.8, bevel=0.7, material="Spark"),
        box(12.6, 16.8, 19.4, 24.8, bevel=0.9, corner=1.4, material="Spark", glint=True),
        ball((16.0, 20.0), 1.2, 1.2, colour=OUTLINE, seam=False), box(15.4, 20.2, 16.6, 23.0, bevel=0.0, colour=OUTLINE, seam=False),
        *[_coin(x, y, r) for x, y, r in ((3.6, 27.6, 3.0), (28.4, 27.6, 3.0), (7.6, 28.8, 2.4), (24.0, 28.8, 2.4))],
    ]


def pocket_chest() -> list[Part]:
    """A shut chest in a rift torn open, its edge all points: the vault in a pocket of the void."""
    return [
        moved(poly(_star(9, 16.0, 11.4), bevel=1.6, material="Void", glint=True), 16.0, 16.0),
        ball((16.0, 16.0), 9.8, 9.8, colour=OUTLINE),
        box(7.6, 9.8, 24.4, 17.4, bevel=1.4, corner=3.6, material="Wood", surface="board"),
        box(7.6, 15.6, 24.4, 24.4, bevel=0.8, corner=0.7, material="Wood", surface="board"),
        *[box(x, 9.6, x + 2.4, 24.6, bevel=0.5, corner=0.8, material="Slate") for x in (7.0, 22.6)],
        box(7.0, 15.2, 25.0, 17.8, bevel=0.6, material="Spark"),
        poly([(16.0, 11.8), (19.8, 16.6), (16.0, 21.4), (12.2, 16.6)], bevel=1.0, material="Void", glint=True),
    ]


def small_treasure() -> list[Part]:
    """The open chest with one heap of gold in it, and nothing finer than the smallest size shows."""
    heap = [(7.0, 17.0), (8.6, 12.4), (12.0, 9.4), (16.0, 8.4), (20.0, 9.4), (23.4, 12.4), (25.0, 17.0)]
    return [
        poly([(4.4, 14.0), (2.0, 8.0), (5.0, 3.0), (9.0, 1.0), (23.0, 1.0), (27.0, 3.0), (30.0, 8.0), (27.6, 14.0)], bevel=1.4, material="Wood"),
        poly([(6.8, 16.0), (5.4, 8.2), (8.4, 5.2), (23.6, 5.2), (26.6, 8.2), (25.2, 16.0)], bevel=0.0, colour=OUTLINE),
        poly(heap, bevel=2.2, material="Spark", glint=True),
        box(6.2, 17.0, 25.8, 29.6, bevel=1.2, corner=0.8, material="Wood"),
        box(4.6, 15.8, 27.4, 19.4, bevel=0.9, material="Spark"),
        box(12.8, 17.0, 19.2, 25.4, bevel=0.9, corner=0.8, material="Spark", glint=True),
        box(15.0, 20.0, 17.0, 23.0, bevel=0.0, colour=OUTLINE, seam=False),
    ]


def small_pocket_chest() -> list[Part]:
    """The chest in its rift, larger in it and without its irons."""
    return [
        moved(poly(_star(9, 16.0, 12.4), bevel=1.6, material="Void"), 16.0, 16.0),
        box(6.8, 8.6, 25.2, 17.0, bevel=1.4, corner=3.6, material="Wood"),
        box(6.8, 16.0, 25.2, 25.4, bevel=1.0, corner=0.7, material="Wood"),
        box(6.8, 14.8, 25.2, 18.0, bevel=0.7, material="Spark"),
        poly([(16.0, 11.4), (20.8, 16.4), (16.0, 21.4), (11.2, 16.4)], bevel=1.2, material="Void", glint=True),
    ]


def puzzle() -> list[Part]:
    """A beam of light from the crystal, bent by a mirror onto its mark, as the beam puzzle's board stands."""
    ice = PALETTE["Ice"]
    beam = [rod((6.0, 9.4), (23.0, 9.4), 1.9, colour=ice[1]), rod((23.0, 9.4), (23.0, 25.0), 1.9, colour=ice[1], seam=False)]
    core = [rod((6.0, 9.4), (23.0, 9.4), 0.8, colour=ice[2], seam=False), rod((23.0, 9.4), (23.0, 25.0), 0.8, colour=ice[2], seam=False)]
    return [
        *beam, *core,
        box(1.4, 16.4, 11.4, 23.0, bevel=0.8, corner=0.6, material="Stone", raised=True),
        poly([(6.4, 1.0), (10.0, 6.4), (9.4, 17.4), (3.4, 17.4), (2.8, 6.4)], bevel=1.6, material="Ice", glint=True),
        rod((17.6, 4.0), (28.4, 14.8), 2.5, material="Wood"),
        rod((18.4, 4.8), (27.6, 14.0), 1.1, colour=PALETTE["Bone"][2], seam=False),
        ball((23.0, 9.4), 1.9, 1.9, material="Spark", glint=True),
        ball((23.0, 25.4), 6.4, 5.8, lean=0.6, material="Stone", raised=True),
        ball((23.0, 25.0), 4.2, 3.8, material="Ice", glint=True),
    ]


def secret() -> list[Part]:
    """A rock broken in two, and out of it in the void's light the one thing it says: what is this?"""
    void = PALETTE["Void"]
    hook = [(9.4, 8.0), (11.4, 4.2), (16.0, 2.8), (20.6, 4.4), (22.2, 8.4), (20.2, 12.4), (16.6, 14.8), (16.0, 18.4)]
    return [
        poly([(1.0, 31.0), (1.6, 24.0), (5.4, 18.6), (10.0, 19.8), (13.0, 25.0), (12.0, 31.0)], bevel=1.8, material="Stone", raised=True),
        poly([(31.0, 31.0), (30.6, 22.6), (26.0, 17.4), (21.4, 20.4), (19.4, 25.6), (20.6, 31.0)], bevel=1.8, material="Stone", raised=True),
        *[rod(a, b, 0.8, colour=void[2], seam=False) for a, b in (((6.0, 19.6), (7.4, 23.6)), ((7.4, 23.6), (4.6, 27.6)), ((26.0, 18.6), (24.4, 23.0)), ((24.4, 23.0), (27.4, 27.0)))],
        *[rod(a, b, 2.5, colour=void[1], seam=at == 0) for at, (a, b) in enumerate(zip(hook, hook[1:]))],
        *[rod(a, b, 1.2, colour=void[2], seam=False) for a, b in zip(hook, hook[1:])],
        ball((16.0, 26.0), 3.3, 3.3, colour=void[1]), ball((16.0, 26.0), 1.9, 1.9, colour=void[2], seam=False),
    ]


def send_home() -> list[Part]:
    """A slingshot with a staff in its pouch."""
    parts = [rod((16.0, 31.0), (16.0, 22.0), 2.9, 2.6, material="Wood")]
    for side in (-1.0, 1.0):
        way = [(16.0, 22.0), (16.0 + side * 6.5, 18.0), (16.0 + side * 10.5, 11.0), (16.0 + side * 11.0, 4.5)]
        thick = [2.6, 2.4, 2.1, 1.9]
        parts += [
            rod(a, b, ra, rb, material="Wood", seam=at == 0)
            for at, (a, b, ra, rb) in enumerate(zip(way, way[1:], thick, thick[1:]))
        ]
    parts.append(box(12.6, 22.4, 19.4, 25.6, bevel=0.5, material="Spark"))
    parts += [rod((16.0 + side * 11.0, 5.0), (16.0 + side * 2.5, 19.6), 0.95, material="Fire") for side in (-1.0, 1.0)]
    return [
        *parts,
        rod((16.0, 20.5), (16.0, 9.5), 1.5, material="Wood"),
        ball((16.0, 6.2), 4.4, 4.4, material="Ice", glint=True),
        rod((11.8, 20.0), (20.2, 20.0), 1.8, material="Fire"),
    ]


def rescue() -> list[Part]:
    """Somebody caged: a round cage with a ring on top, a living staff in it looking out, its hands on the bars."""
    bone, void = PALETTE["Bone"], PALETTE["Void"]
    parts: list[Part] = [
        poly([(9.0, 26.0), (4.0, 17.0), (7.0, 9.0), (12.0, 4.4), (20.0, 4.4), (25.0, 9.0), (28.0, 17.0), (23.0, 26.0)], bevel=0.0, colour=void[0]),
        ball((16.0, 17.0), 9.6, 9.4, colour=void[1], seam=False),
        rod((16.0, 27.0), (16.0, 13.0), 2.1, material="Wood", surface="grain"),
        ball((16.0, 9.4), 3.6, 3.6, material="Ice", glint=True),
        box(12.6, 12.0, 19.4, 14.2, bevel=0.6, material="Spark"),
        ball((16.0, 18.4), 6.6, 4.4, material="Wood"),
    ]
    for side in (-1.0, 1.0):
        parts += [
            ball((16.0 + side * 2.9, 18.2), 2.4, 2.5, colour=bone[2]),
            ball((16.0 + side * 2.5, 18.8), 1.15, 1.35, colour=OUTLINE, seam=False),
        ]
    # The bars, each from the base up into the cap, bowed as the cage is round.
    for side in (-1.0, 1.0):
        for low, mid, top in ((7.4, 12.4, 5.0), (4.4, 7.4, 2.4)):
            parts += [
                rod((16.0 + side * low, 26.4), (16.0 + side * mid, 16.0), 1.0, material="Bone"),
                rod((16.0 + side * mid, 16.0), (16.0 + side * top, 4.8), 1.0, material="Bone", seam=False),
            ]
        parts.append(ball((16.0 + side * 6.3, 22.6), 2.1, 1.8, material="Wood"))
        parts.append(rod((16.0 + side * 2.0, 24.4), (16.0 + side * 5.4, 22.8), 0.9, material="Wood", seam=False))
    return [
        *parts,
        ring((16.0, 2.0), 2.6, 1.2, material="Bone"),
        ball((16.0, 5.0), 5.6, 1.8, material="Bone"),
        # Hung, not stood: it narrows to a small foot, so its outline is no door's.
        box(7.4, 25.4, 24.6, 28.2, bevel=0.8, corner=1.0, material="Slate"),
        ball((16.0, 29.4), 2.6, 1.9, material="Slate"),
    ]


ICONS: dict[str, Callable[[], list[Part]]] = {
    "chamber_cards": cards,
    "chamber_fire": fire,
    "chamber_melee": melee,
    "chamber_triggers": triggers,
    "chamber_elements": elements,
    "chamber_coins": coins,
    "chamber_relic": relic,
    "chamber_staff": staff,
    "challenge": challenge,
    "chamber_mini_boss": mini_boss,
    "boss": boss,
    "rune_hollow": rune_hollow,
    "shop": shop,
    "spellmerger": spellmerger,
    "rest": fountain,
    "magician": magician,
    "stairs": stairs,
    "start": start,
    "fight": fight,
    "treasure": treasure,
    "pocket_chest": pocket_chest,
    "puzzle": puzzle,
    "secret": secret,
    "send_home": send_home,
    "rescue": rescue,
}


def fight_mark() -> list[Part]:
    """Two strays' staffs crossed on a dark plate, so they read over whatever is under them: there is a fight first."""
    return [
        box(0.4, 0.4, 14.6, 14.6, bevel=0.0, corner=3.0, colour=OUTLINE),
        *placed(_staffs(), 0.6, 0.8, 1.06),
    ]


def _staffs() -> list[Part]:
    return [
        part for side in (-1.0, 1.0) for part in (
            rod((6.5 - side * 4.4, 11.2), (6.5 + side * 3.0, 3.8), 1.15, material="Bone"),
            ball((6.5 + side * 3.5, 3.3), 2.3, 2.3, material="Fire", glint=True))
    ]


def check() -> list[Part]:
    """The tick over a room that is done: its stroke runs left to right, as it is drawn in."""
    return [rod((12.4, 21.6), (18.0, 27.0), 2.3, 2.6, material="Leaf"), rod((18.0, 27.0), (28.6, 14.0), 2.6, 2.1, material="Leaf", seam=False)]


# The pictures drawn otherwise at the smallest size, where all they show would be a blur.
SMALL: dict[str, Callable[[], list[Part]]] = {"chamber_elements": few_elements, "treasure": small_treasure, "pocket_chest": small_pocket_chest}


def parts_of(name: str, side: int) -> list[Part]:
    return (SMALL.get(name, ICONS[name]) if side == SIDES[-1] else ICONS[name])()


def drawn(parts: list[Part], side: int) -> Canvas:
    """A picture of SIZE world units drawn at `side` art pixels a side."""
    scale = side / (SIZE * sr.DETAIL)
    return sr.draw(placed(parts, 0.0, 0.0, scale), side // sr.DETAIL, side // sr.DETAIL)


def sheet() -> Canvas:
    out = Canvas(SIDES[0] * (len(ICONS) + 1) + MARK, sum(SIDES))
    for at, name in enumerate([*ICONS, "check"]):
        top = 0
        for side in SIDES:
            out.blit(drawn(check() if name == "check" else parts_of(name, side), side), at * SIDES[0], top)
            top += side
    out.blit(sr.draw(fight_mark(), MARK // sr.DETAIL, MARK // sr.DETAIL), SIDES[0] * (len(ICONS) + 1), 0)
    return out


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when the file differs")
    args = parser.parse_args(argv)
    data = sheet().png()
    if args.check:
        if SHEET.exists() and SHEET.read_bytes() == data:
            return 0
        print(f"{SHEET.relative_to(sr.ROOT)} differs from what tools/kind_icon_art.py draws", file=sys.stderr)
        return 1
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    SHEET.write_bytes(data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
