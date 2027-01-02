#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub folk and their cage, drawn at 2x detail from their own shapes (meta progression MP8,
docs/milestones/meta-progression.md, "Hub folk and islets"; docs/STYLE.md: every character is a
living staff).

Each folk is a small living staff, 32 by 48 world units on its feet: a shaft of wood that sways a
little, two twig arms, two eyes in a burl under its brows, a band of its own colour and the thing it
is known by at its head (the Wright's mallet and a rolled plan, the Scribe's quill and ink, the
Binder's iron ring and seal, the Archivist's lantern and spectacles, the Steward's satchel and key).
Its look is a strip of four idle frames (`<id>/look@2x.png`), the last a blink, each frame ending
where the next begins (docs/STYLE.md, "Smooth"). In its strip `<id>/wave@2x.png` it waves somebody over: a hand comes up,
then goes to and fro.

The cage (`content/props/folk_cage/`) is a rune cage of stone bars on a carved base, chained to the floor, with the folk
itself in it: `caged_<id>@2x.png` (its hands on the bars, starting at something now and then), `loose_<id>@2x.png` (its
guards down: it throws itself at the bars), `chains@2x.png` (the four chains behind it), `opening@2x.png` (a seat's spell
breaks it: played once) and `open@2x.png` (what is left). The rescue room's own things are empty cages hung on its wall
and the round floor the cage stands on.

Drawn by tools/sprite_rules.py, as tools/prop_art.py draws the props: lit from the top-left in three
shades a material, a seam where a part lies over another, a one-art-pixel outline.

    tools/folk_art.py           # writes every file
    tools/folk_art.py --check   # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402
import prop_art as pa  # noqa: E402

ROOT = sr.ROOT
FOLK = ROOT / "content/folk"
CAGE = ROOT / "content/props/folk_cage"
PEDDLER = ROOT / "content/isles/shop"
# The rescue room's own things (docs/milestones/rescue-room.md).
GAOL = ROOT / "content/rooms/crypt/crypt_rescue"

W, H = 32, 48
CAGE_W, CAGE_H = 60, 82
FRAMES = 4
# The sway of the shaft's top a frame (world units), and the frame that blinks.
SWAY = (0.0, 0.45, 0.0, -0.45)
BLINK = 3
FOOT = (16.0, 45.6)
TOP_Y = 17.0
EYE_Y = 23.4
EYES = (13.6, 18.4)
Point = tuple[float, float]
WOOD = dict(material="Wood", surface="grain")
STONE = dict(material="Stone", raised=True)


def _x_at(y: float, sway: float) -> float:
    """The shaft's middle at height `y`: its foot still, its top swayed by `sway`."""
    share = max(0.0, min(1.0, (FOOT[1] - y) / (FOOT[1] - TOP_Y)))
    return FOOT[0] + sway * share * share


def _shaft(sway: float) -> list[Point]:
    return [(_x_at(y, sway), y) for y in (FOOT[1] - 1.2, 39.0, 33.0, 27.0, 21.0, TOP_Y)]



def _eye(x: float, shut: bool) -> list[Part]:
    """One eye: dark round, a Bone white and a pupil looking ahead; shut: a lid's line."""
    parts: list[Part] = [ball((x, EYE_Y), 1.6, 1.4, colour=OUTLINE, seam=False)]
    if shut:
        parts.append(rod((x - 1.2, EYE_Y + 0.2), (x + 1.2, EYE_Y + 0.2), 0.32, colour=PALETTE["Wood"][0], seam=False))
        return parts
    parts.append(ball((x, EYE_Y), 1.2, 1.0, colour=PALETTE["Bone"][2], seam=False))
    parts.append(ball((x + 0.1, EYE_Y + 0.2), 0.62, 0.62, colour=OUTLINE, seam=False))
    parts.append(box(x - 0.45, EYE_Y - 0.35, x - 0.05, EYE_Y + 0.05, bevel=0.0, colour=PALETTE["Bone"][2], seam=False))
    return parts


# What its two hands hold on to (left, right), or None: they hang.
Hands = tuple[Point, Point]


def body(frame: int, band: str, hands: Hands | None = None, brow: str = "Bone") -> list[Part]:
    """The staff every folk is: roots, the shaft, its arms (out to `hands`), the burl with its eyes and brows, and a
    band of its colour `band` (a palette material) round the shaft under its head."""
    sway = SWAY[frame % FRAMES]
    parts: list[Part] = []
    # Two root-feet on the ground.
    for end, mid in (((10.8, 46.6), (13.4, 45.6)), ((21.2, 46.6), (18.6, 45.6))):
        parts.append(pa.spine([(16.0, 44.2), mid, end], 1.2, 0.6, seed=11, **WOOD))  # type: ignore[arg-type]
    shaft = _shaft(sway)
    parts.append(pa.spine(shaft, 2.4, 1.9, seed=12, **WOOD))  # type: ignore[arg-type]
    # Twig arms: out from the shaft and down, a three-twig hand each.
    arm_y = 31.0
    cx = _x_at(arm_y, sway)
    for side in (-1.0, 1.0):
        elbow = (cx + side * 4.6, arm_y + 1.6 + abs(sway) * 0.4)
        hand = (cx + side * 6.0, arm_y + 5.6)
        if hands is not None:
            hand = hands[0 if side < 0.0 else 1]
            elbow = ((cx + hand[0]) / 2.0, max(arm_y, hand[1]) + 1.4)
        up = hand[1] < EYE_Y
        parts.append(pa.spine([(cx + side * 1.4, arm_y), elbow, hand], 0.85, 0.6, seed=13, **WOOD))  # type: ignore[arg-type]
        for twig in (-0.9, 0.0, 0.9):
            # (Raised, an open hand: seen waving.)
            end = (hand[0] + twig * 2.0, hand[1] - 2.6 + abs(twig) * 0.6) if up else (hand[0] + side * 0.6 + twig * 0.5, hand[1] + 1.4)
            parts.append(rod(hand, end, 0.5 if up else 0.38, material="Wood", seam=False))
    # The face: a burl on the shaft, the eyes in it, the brows over them.
    burl = (_x_at(EYE_Y, sway), EYE_Y + 0.4)
    parts.append(ball(burl, 5.2, 4.0, lean=0.85, seed=14, **WOOD))  # type: ignore[arg-type]
    for x in EYES:
        parts += _eye(x + sway * 0.6, frame % FRAMES == BLINK)
    for x, side in zip(EYES, (-1.0, 1.0)):
        x += sway * 0.6
        inner = (x - side * 1.0, EYE_Y - 2.2)
        outer = (x + side * 1.8, EYE_Y - 1.7)
        parts.append(rod(inner, outer, 0.55, material=brow, seam=True))
    # Its band, under the head.
    by = 19.0
    bx = _x_at(by, sway)
    parts.append(box(bx - 2.7, by - 1.0, bx + 2.7, by + 1.0, bevel=0.4, material=band))
    return parts


def _head_x(frame: int) -> float:
    return _x_at(TOP_Y, SWAY[frame % FRAMES])


def wright(frame: int, hands: Hands | None = None) -> list[Part]:
    """The Wright (the blueprint table): a mallet's head across its top, a rolled plan bound to it."""
    parts = body(frame, "Fire", hands)
    x = _head_x(frame)
    parts.append(rod((x, 18.0), (x, 10.6), 1.5, material="Wood", surface="grain"))
    parts.append(box(x - 7.4, 5.6, x + 7.4, 11.2, bevel=0.7, corner=0.8, surface="pores", seed=21, **STONE))  # type: ignore[arg-type]
    for dx in (-4.6, 4.6):
        parts.append(ball((x + dx, 8.4), 0.6, 0.6, material="Spark", seam=False))
    # A rolled plan bound across the shaft, its end curled.
    y = 36.0
    cx = _x_at(y, SWAY[frame % FRAMES])
    parts.append(rod((cx - 7.2, y + 1.4), (cx + 6.4, y - 0.8), 1.5, material="Ice"))
    parts.append(ring((cx + 6.6, y - 0.8), 1.6, 0.6, material="Ice", seam=False))
    parts.append(rod((cx - 0.8, y - 1.8), (cx + 0.8, y + 2.0), 0.4, colour=PALETTE["Fire"][1], seam=False))
    return parts


def scribe(frame: int, hands: Hands | None = None) -> list[Part]:
    """The Scribe (the tome): a long quill rising from its head, an ink bottle hung at its side."""
    parts = body(frame, "Ice", hands)
    x = _head_x(frame)
    sway = SWAY[frame % FRAMES]
    tip = (x + 6.2 + sway, 1.6)
    parts.append(pa.spine([(x, 17.6), (x + 2.0, 10.0), tip], 0.5, 0.3, material="Bone"))
    for i in range(6):
        t = 0.25 + i * 0.12
        px, py = x + 2.0 * t * 2.0 + (tip[0] - x) * t * 0.4, 17.6 - (17.6 - tip[1]) * t
        parts.append(pa.spine([(px, py), (px - 2.4, py - 1.2), (px - 3.6, py - 2.6)], 0.95, 0.4, material="Bone", seam=False))
        parts.append(pa.spine([(px, py), (px + 1.6, py - 1.8), (px + 2.2, py - 3.2)], 0.8, 0.35, material="Bone", seam=False))
    # The ink, hung by a cord from its arm.
    hand_x = _x_at(31.0, sway) + 6.0
    parts.append(rod((hand_x, 37.0), (hand_x, 38.6), 0.3, colour=PALETTE["Wood"][0], seam=False))
    parts.append(ball((hand_x, 40.8), 2.0, 2.2, lean=0.7, material="Void"))
    parts.append(box(hand_x - 0.9, 37.8, hand_x + 0.9, 39.0, bevel=0.2, material="Stone"))
    return parts


def binder(frame: int, hands: Hands | None = None) -> list[Part]:
    """The Binder (the pact stone): an iron ring at its head round a red seal, a chain's link under."""
    parts = body(frame, "Void", hands)
    x = _head_x(frame)
    c = (x, 9.4)
    parts.append(rod((x, 18.0), (x, 14.4), 1.4, material="Wood", surface="grain"))
    parts.append(ring(c, 6.2, 4.2, surface="pores", seed=31, **STONE))  # type: ignore[arg-type]
    parts.append(ball(c, 2.8, 2.8, lean=0.6, material="Fire"))
    parts += pa._glyph([[(0.0, -1.4), (0.0, 1.4)], [(-1.1, -0.4), (0.0, 0.6), (1.1, -0.4)]], c, PALETTE["Spark"][2], 1.0, 0.3)
    for i, angle in enumerate((0.0, 90.0, 180.0, 270.0)):
        a = math.radians(angle + 45.0)
        parts.append(ball((c[0] + math.cos(a) * 5.2, c[1] + math.sin(a) * 5.2), 0.55, 0.55, material="Spark", seam=False))
    # A chain's links down the shaft, at its side.
    sway = SWAY[frame % FRAMES]
    for i in range(3):
        y = 25.5 + i * 3.2
        lx = _x_at(y, sway) - 4.2
        parts.append(ring((lx, y), 1.6, 0.8, material="Stone", raised=True, seam=False))
    return parts


def archivist(frame: int, hands: Hands | None = None) -> list[Part]:
    """The Archivist (the codex): a lantern hung at its head, alight, and round spectacles."""
    parts = body(frame, "Spark", hands)
    x = _head_x(frame)
    sway = SWAY[frame % FRAMES]
    # The lantern's hook and its body: a wooden frame round a light.
    parts.append(pa.spine([(x, 18.0), (x, 8.6), (x + 1.6, 5.6), (x + 4.0, 5.4)], 1.1, 0.8, **WOOD))  # type: ignore[arg-type]
    lx = x + 4.4 + sway * 0.6
    parts.append(rod((lx, 5.6), (lx, 7.2), 0.3, colour=PALETTE["Stone"][0], seam=False))
    parts.append(box(lx - 3.0, 7.0, lx + 3.0, 15.4, bevel=0.5, corner=0.6, material="Wood"))
    parts.append(box(lx - 2.0, 8.2, lx + 2.0, 14.2, bevel=0.0, colour=PALETTE["Spark"][2], seam=True))
    parts.append(ball((lx, 11.6), 1.0, 1.6, colour=PALETTE["Bone"][2], seam=False))
    parts.append(rod((lx, 8.2), (lx, 14.2), 0.35, colour=PALETTE["Wood"][0], seam=False))
    parts.append(box(lx - 3.4, 6.4, lx + 3.4, 7.6, bevel=0.3, material="Stone", raised=True))
    # Spectacles: a ring round each eye and a bridge between.
    for ex in EYES:
        parts.append(ring((ex + sway * 0.6, EYE_Y), 2.4, 1.7, material="Stone", raised=True, seam=False))
    parts.append(rod((EYES[0] + 1.9 + sway * 0.6, EYE_Y - 0.4), (EYES[1] - 1.9 + sway * 0.6, EYE_Y - 0.4), 0.35, colour=PALETTE["Stone"][1], seam=False))
    return parts


def steward(frame: int, hands: Hands | None = None) -> list[Part]:
    """The Steward (the perk satchel): a satchel slung across it, a key hung from its crook."""
    parts = body(frame, "Leaf", hands)
    x = _head_x(frame)
    sway = SWAY[frame % FRAMES]
    # A short crook, a key hung from its tip.
    parts.append(pa.spine([(x, 18.0), (x - 0.4, 9.0), (x + 1.6, 5.2), (x + 5.0, 5.4), (x + 6.0, 8.2)], 1.5, 1.1, **WOOD))  # type: ignore[arg-type]
    kx = x + 6.0 + sway * 0.5
    parts.append(ring((kx, 10.6), 1.4, 0.6, material="Spark", seam=False))
    parts.append(rod((kx, 11.8), (kx, 16.0), 0.45, material="Spark", seam=False))
    parts.append(box(kx, 14.2, kx + 1.6, 14.9, bevel=0.0, material="Spark", seam=False))
    parts.append(box(kx, 15.4, kx + 1.2, 16.1, bevel=0.0, material="Spark", seam=False))
    # The satchel's strap across the shaft, and the satchel at its hip.
    parts.append(rod((_x_at(27.0, sway) - 3.0, 26.4), (_x_at(36.0, sway) + 4.2, 35.8), 0.7, material="Wood", seam=True))
    sx = _x_at(38.0, sway) + 5.2
    parts.append(box(sx - 3.6, 35.0, sx + 3.6, 41.8, bevel=0.8, corner=1.2, material="Wood", surface="grain", seed=51))
    parts.append(poly([(sx - 3.8, 34.6), (sx + 3.8, 34.6), (sx + 3.4, 38.2), (sx - 3.4, 38.2)], bevel=0.5, material="Leaf"))
    parts.append(ball((sx, 38.0), 0.7, 0.7, material="Spark", seam=False))
    return parts


def peddler(frame: int) -> list[Part]:
    """The Peddler (content/isles/shop, an island's secret shop, no hub folk): a sack as big as itself on
    its back, patched and tied with rope, a small lantern hung off its bent top."""
    sway = SWAY[frame % FRAMES]
    x = _head_x(frame)
    # The sack behind it, its neck tied over its shoulder.
    parts: list[Part] = [
        ball((_x_at(33.0, sway) + 1.6, 34.0), 9.4, 9.0, lean=0.9, material="Void", seed=61),
        ball((_x_at(25.0, sway) + 5.6, 25.2), 3.4, 2.6, lean=0.9, material="Void", seed=62),
        rod((_x_at(27.0, sway) + 3.0, 27.0), (_x_at(27.0, sway) + 8.4, 27.6), 0.6, material="Bone", seam=True),
        poly([(x + 6.4, 33.0), (x + 10.0, 32.4), (x + 10.4, 36.4), (x + 6.8, 36.8)], bevel=0.3, material="Fire"),
    ]
    parts += body(frame, "Fire")
    parts.append(pa.spine([(x, 18.0), (x - 0.6, 11.0), (x - 2.6, 7.4), (x - 6.4, 7.6)], 1.4, 0.9, **WOOD))  # type: ignore[arg-type]
    lx = x - 6.6 + sway * 0.6
    parts.append(rod((lx, 7.8), (lx, 9.6), 0.3, colour=PALETTE["Stone"][0], seam=False))
    parts.append(box(lx - 2.0, 9.6, lx + 2.0, 15.0, bevel=0.4, corner=0.5, material="Stone", raised=True))
    parts.append(box(lx - 1.1, 10.6, lx + 1.1, 14.0, bevel=0.0, colour=PALETTE["Spark"][2], seam=True))
    return parts


LOOKS: dict[str, Callable[..., list[Part]]] = {
    "wright": wright,
    "scribe": scribe,
    "binder": binder,
    "archivist": archivist,
    "steward": steward,
}


# --- waving -------------------------------------------------------------------------------------

# The hand that waves, a frame: up from its side, then to and fro.
WAVE: tuple[Point, ...] = ((7.6, 35.0), (5.0, 29.0), (4.8, 21.4), (3.2, 21.4), (4.6, 18.6), (7.6, 17.0), (6.2, 17.6))


def waving(folk: str, frame: int) -> list[Part]:
    """The folk `folk` (a name of LOOKS) with one hand up, waving somebody over."""
    return LOOKS[folk](0, (WAVE[frame], (_x_at(31.0, 0.0) + 6.0, 36.6)))


# --- what they give -----------------------------------------------------------------------------

GIFT_W, GIFT_H = 16, 16


def scribe_gift() -> list[Part]:
    """A page written full, its corner sealed."""
    parts = [poly([(3.4, 2.2), (12.6, 1.4), (13.4, 13.6), (4.2, 14.4)], bevel=0.5, material="Bone")]
    for i, far in enumerate((11.0, 10.2, 11.2, 8.0)):
        parts.append(rod((5.4 + i * 0.14, 4.6 + i * 2.1), (far + i * 0.14, 4.1 + i * 2.1), 0.34, colour=PALETTE["Stone"][0], seam=False))
    return parts + [ball((11.0, 11.8), 1.7, 1.7, material="Ice")]


def archivist_gift() -> list[Part]:
    """A little chest, light out of a drawer under its bottom."""
    return [
        box(2.0, 10.4, 14.0, 14.4, bevel=0.5, corner=0.6, material="Wood", surface="grain"),
        box(3.4, 11.4, 12.6, 13.2, bevel=0.0, colour=PALETTE["Spark"][2]),
        box(2.6, 3.0, 13.4, 10.2, bevel=0.7, corner=1.6, material="Wood", surface="grain", seed=7),
        box(2.6, 6.0, 13.4, 7.0, bevel=0.2, material="Spark"),
        box(7.0, 5.4, 9.0, 8.2, bevel=0.4, material="Spark"),
    ]


# --- the cage -----------------------------------------------------------------------------------
# A rune cage twice a wizard's height: a round base of carved stone with runes round it, bars bent up into a cap, and the
# folk itself in it, its hands on the bars. Four chains hold its cap to the floor. Breaking, the cap jumps off, the bars
# fly out one after another, bounce and lie, and the chains fall slack.

CAGE_C = 30.0
BASE_Y = 74.0
TOP = 17.0
# Each bar: how far from the middle it stands, and whether it is one of those behind who is in it.
BACK_BARS = (-14.0, 0.0, 14.0)
FRONT_BARS = (-19.0, -9.5, 9.5, 19.0)
# A folk in it: its picture's corner in the cage's, and where its hands hold the bars (in its own picture).
INSIDE = (CAGE_C - 16.0, BASE_Y - 3.0 - 46.6)
GRIP: Hands = ((6.6, 30.0), (25.4, 30.0))
RUNES = (PALETTE["Stone"][0], PALETTE["Mana"][1], PALETTE["Mana"][2], PALETTE["Bone"][2])


def _bar(off: float, give: float = 0.0, bent: float = 0.0, back: bool = False) -> Part:
    """The bar standing `off` from the middle, its top moved by `give` and its middle pushed out by `bent`."""
    points = [(CAGE_C + off, BASE_Y - 4.0), (CAGE_C + off * 1.1 + give * 0.4 + bent, 51.0), (CAGE_C + off * 1.04 + give * 0.7 + bent * 0.7, 33.0), (CAGE_C + off * 0.5 + give, TOP + 3.0)]
    if back:
        return pa.spine(points, 0.9, 0.8, colour=PALETTE["Stone"][0], seam=False)
    return pa.spine(points, 1.35, 1.1, surface="pores", seed=60 + int(off), **STONE)  # type: ignore[arg-type]


def _base(lit: int) -> list[Part]:
    """The carved base and its runes, lit a step `lit` (0 dark, 1 dim, 2 bright, 3 white)."""
    parts: list[Part] = [
        ball((CAGE_C, BASE_Y + 1.0), 25.0, 6.0, lean=0.6, surface="pores", seed=70, **STONE),  # type: ignore[arg-type]
        ball((CAGE_C, BASE_Y - 3.6), 22.6, 4.4, lean=0.35, surface="pores", seed=71, **STONE),  # type: ignore[arg-type]
    ]
    for i, strokes in enumerate(pa.KEEPER_GLYPHS[:5]):
        off = (i - 2) * 8.0
        parts += pa._glyph(strokes, (CAGE_C + off, BASE_Y + 3.6 - off * off * 0.006), RUNES[lit], 1.3, 0.4)
    return parts


def _cap() -> list[Part]:
    """The cap its bars meet in, and the ring it hangs or is chained by."""
    return [
        ring((CAGE_C, TOP - 7.6), 3.6, 2.0, surface="pores", seed=73, **STONE),  # type: ignore[arg-type]
        ball((CAGE_C, TOP), 14.0, 5.6, lean=0.7, surface="pores", seed=72, **STONE),  # type: ignore[arg-type]
        ball((CAGE_C, TOP - 3.6), 6.0, 3.0, lean=0.7, **STONE),  # type: ignore[arg-type]
    ]


def _shift(parts: list[Part], dx: float, dy: float) -> list[Part]:
    return [sr.moved(part, dx, dy) for part in parts]


def _cage(lit: int, inside: list[Part], give: float = 0.0, bent: tuple[int, float] | None = None, backing: bool = False) -> list[Part]:
    """The whole cage round `inside`, its cap thrown `give` to the side; `bent`: one front bar pushed out from within, and
    how far; `backing`: the dark behind its bars is filled (nothing else shows through)."""
    parts = [pa.shifted(part, give, 0.0, 0.0) for part in _cap()[:1]] + _base(lit)
    if backing:
        parts.append(poly([(CAGE_C - 19.0, BASE_Y - 4.0), (CAGE_C - 20.0, 46.0), (CAGE_C - 10.0, TOP), (CAGE_C + 10.0, TOP), (CAGE_C + 20.0, 46.0), (CAGE_C + 19.0, BASE_Y - 4.0)], colour=OUTLINE, seam=False))
    parts += [_bar(off, give, back=True) for off in BACK_BARS]
    parts += inside
    for i, off in enumerate(FRONT_BARS):
        parts.append(_bar(off, give, bent[1] if bent is not None and bent[0] == i else 0.0))
    return parts + [pa.shifted(part, give, 0.0, 0.0) for part in _cap()[1:]]


# While it is guarded, a frame a row: which frame of its idle it stands in (its sway, its blink), how far it has shrunk
# back to the side, and whether its hands are on the bars. It holds them and looks out, then starts at something.
CAGED = ((0, 0.0, True), (1, 0.0, True), (2, 0.0, True), (3, 0.0, True), (1, 0.6, True), (2, -2.6, False), (3, -3.4, False), (2, -1.4, False))
CAGED_RUNES = (1, 1, 2, 2, 2, 2, 1, 1)
# Its guards down, the runes out: it throws itself at the bars, one side and the other, then stands and looks out. Each
# frame: how high it hops, how far to the side it is, how far the cap is thrown.
LOOSE = ((0.0, 0.0, 0.0), (2.6, -3.0, -0.8), (0.6, -5.4, -3.0), (0.0, -3.4, -1.6), (2.8, 1.0, 0.8), (0.6, 5.4, 3.0), (0.0, 3.0, 1.2), (0.0, 0.0, 0.0))


def cage_caged(folk: str, frame: int) -> list[Part]:
    pose, aside, holds = CAGED[frame % len(CAGED)]
    grip = ((GRIP[0][0] - aside, GRIP[0][1]), (GRIP[1][0] - aside, GRIP[1][1]))
    return _cage(CAGED_RUNES[frame % len(CAGED)], _shift(LOOKS[folk](pose, grip if holds else None), INSIDE[0] + aside, INSIDE[1]))


def cage_loose(folk: str, frame: int) -> list[Part]:
    hop, aside, give = LOOSE[frame % len(LOOSE)]
    grip = ((GRIP[0][0] - aside + give * 0.4, GRIP[0][1] + hop), (GRIP[1][0] - aside + give * 0.4, GRIP[1][1] + hop))
    return _cage(0, _shift(LOOKS[folk](3 if frame == 7 else 0, grip), INSIDE[0] + aside, INSIDE[1] - hop), give)


def cage_hung(way: float) -> list[Part]:
    """An empty cage hung from the dark by its chain, pushed open from inside: one bar bent out to the side `way`."""
    return _shift(_cage(0, [], bent=(2 if way > 0.0 else 1, way * 7.0), backing=True), 0.0, float(HUNG_H - CAGE_H)) + _chain((CAGE_C, 0.0), (CAGE_C, HUNG_H - CAGE_H + TOP - 9.0), 0.0)


# The cage breaking, on a picture wide enough for what flies: its middle and floor, and a step of one frame.
BREAK_W, BREAK_H = 128, 102
BREAK_C = BREAK_W / 2.0
BREAK_BASE = 88.0
OPENING = 14
# Each bar that flies: where it stood from the middle, the frame it leaves and the one it lands at, where it comes to lie
# from the cage's foot, and how far it has turned by then.
FLYING = ((-14.0, 1, 7, (-38.0, -8.0), -1.95), (14.0, 1, 8, (39.0, -7.0), 1.8), (-19.0, 1, 6, (-42.0, 5.0), -1.25), (19.0, 2, 7, (43.0, 7.0), 1.2), (-9.5, 2, 9, (-20.0, 9.0), -1.8), (9.5, 2, 10, (8.0, 10.0), 1.66))
CAP_LANDS = 9
CAP_AT = (35.0, 0.0)
ANCHORS = ((-44.0, -9.0), (44.0, -9.0), (-50.0, 9.0), (50.0, 9.0))


def _chain(start: Point, end: Point, sag: float, wave: float = 0.0) -> list[Part]:
    """A chain of links from `start` to `end`, hanging `sag` at its middle, lying in a `wave`."""
    length = math.hypot(end[0] - start[0], end[1] - start[1]) + abs(sag)
    links = max(4, round(length / 3.6))
    parts: list[Part] = []
    for link in range(links + 1):
        t = link / links
        x = start[0] + (end[0] - start[0]) * t
        y = start[1] + (end[1] - start[1]) * t + sag * math.sin(t * math.pi) + wave * math.sin(t * math.pi * 3.0)
        if link % 2 == 0:
            parts.append(ring((x, y), 1.8, 0.9, material="Slate", raised=True))
        else:
            turn = math.atan2(end[1] - start[1], end[0] - start[0])
            dx, dy = math.cos(turn) * 1.9, math.sin(turn) * 1.9
            parts.append(rod((x - dx, y - dy), (x + dx, y + dy), 0.75, material="Slate"))
    return parts


def _anchor(at: Point, seed: int) -> list[Part]:
    """A stone let into the floor with a ring in it."""
    return [ball(at, 4.4, 2.8, lean=0.5, surface="pores", seed=seed, **STONE), ring((at[0], at[1] - 1.4), 2.4, 1.3, material="Slate")]  # type: ignore[arg-type]


def chains(slack: float = 0.0) -> list[Part]:
    """The four chains from the cap to the floor; `slack` (0 to 1): let go of up there, fallen and lying."""
    parts: list[Part] = []
    for i, (ax, ay) in enumerate(ANCHORS):
        side = -1.0 if ax < 0.0 else 1.0
        end = (BREAK_C + ax, BREAK_BASE + ay)
        taut = (BREAK_C + side * 9.0, BREAK_BASE - BASE_Y + TOP)
        lies = (BREAK_C + side * (22.0 + (i % 2) * 3.0), BREAK_BASE + ay * 0.9)
        fell = slack * slack
        start = (pa.lerp(taut[0], lies[0], slack), pa.lerp(taut[1], lies[1], fell))
        parts += _anchor(end, 90 + i)
        parts += _chain(start, (end[0], end[1] - 1.8), 7.0 * math.sin(slack * math.pi), (2.2 if i % 2 == 0 else -2.0) * slack)
    return parts


def cage_opening(frame: int) -> list[Part]:
    """A seat's spell breaks it: its runes flare, the cap jumps off, the bars fly out one after another, bounce and lie,
    and the chains fall. Who was in it is not in the picture any more (Feel's, from the first frame)."""
    left, down = BREAK_C - CAGE_C, BREAK_BASE - BASE_Y
    parts = chains(pa.ease_out(max(0.0, min(1.0, (frame - 2) / 6.0))))
    parts += _shift(_base(3 if frame < 2 else 2 if frame < 4 else 1 if frame < 7 else 0), left, down)
    for off in BACK_BARS + FRONT_BARS:
        # What is left of each in the base.
        x = BREAK_C + off
        parts.append(rod((x, BREAK_BASE - 4.0), (x + off * 0.04, BREAK_BASE - 7.0 - abs(off) % 4.0), 1.2, surface="pores", seed=80 + int(off), **STONE))  # type: ignore[arg-type]
    for i, (off, leaves, lands, lies, turn) in enumerate(FLYING):
        middle = (BREAK_C + off * 1.05, BREAK_BASE - 34.0)
        bar = [pa.spine([(0.0, 19.0), (off * 0.1, 0.0), (-off * 0.3, -18.0)], 1.35, 1.1, surface="pores", seed=60 + i, **STONE)]  # type: ignore[arg-type]
        t = max(0.0, min(1.0, (frame - leaves) / (lands - leaves)))
        at = (pa.lerp(middle[0], BREAK_C + lies[0], t), pa.lerp(middle[1], BREAK_BASE + lies[1], t * t) - 10.0 * math.sin(t * math.pi))
        # Down, it springs up once more and lies.
        bounce = 3.0 if frame == lands + 1 else 1.0 if frame == lands + 2 else 0.0
        parts += [sr.moved(part, at[0], at[1] - bounce, turn=turn * t + bounce * 0.05) for part in bar]
    t = min(1.0, frame / CAP_LANDS)
    at = (BREAK_C + CAP_AT[0] * t, pa.lerp(BREAK_BASE - BASE_Y + TOP, BREAK_BASE + CAP_AT[1], t * t) - 26.0 * math.sin(t * math.pi))
    hop = 4.0 if frame == CAP_LANDS + 1 else 1.0 if frame == CAP_LANDS + 2 else 0.0
    parts += [sr.moved(sr.moved(part, -CAGE_C, -TOP), at[0], at[1] - hop, turn=2.6 * t) for part in _cap()]
    return parts


# --- the room round it --------------------------------------------------------------------------

HUNG_H = 114
DAIS_W, DAIS_H = 176, 176


def dais() -> list[Part]:
    """The round floor the cage stands on, seen from above: two steps of stone slabs, runes cut round its rim."""
    c = (DAIS_W / 2.0, DAIS_H / 2.0 - 3.0)
    parts: list[Part] = []
    for reach, drop, seed in ((82.0, 5.0, 110), (66.0, 4.0, 120)):
        parts.append(ball((c[0], c[1] + drop), reach, reach, lean=0.0, colour=PALETTE["Tomb"][0], seam=False))
        parts.append(ball(c, reach, reach, lean=0.1, surface="pores", seed=seed, material="Tomb"))
        parts.append(ring(c, reach, reach - 1.6, material="Tomb", raised=True))
    for i in range(16):
        # The slabs' joints, from step to step.
        a = math.tau * (i + 0.5) / 16.0
        for near, far in ((67.5, 80.0), (30.0, 64.0)):
            if near < 40.0 and i % 2 == 1:
                near = 46.0
            parts.append(rod((c[0] + math.cos(a) * near, c[1] + math.sin(a) * near), (c[0] + math.cos(a) * far, c[1] + math.sin(a) * far), 0.45, colour=PALETTE["Tomb"][0], seam=False))
    for reach in (30.0, 46.0):
        parts.append(ring(c, reach + 0.45, reach - 0.45, colour=PALETTE["Tomb"][0], seam=False))
    for i in range(16):
        a = math.tau * i / 16.0
        parts += pa._glyph(pa.KEEPER_GLYPHS[i % 5], (c[0] + math.cos(a) * 55.0, c[1] + math.sin(a) * 55.0), PALETTE["Tomb"][0], 2.0, 0.5)
    return parts


# --- the files ----------------------------------------------------------------------------------


def _strip(frame: Callable[[int], list[Part]], count: int, w: int, h: int) -> Callable[[], Canvas]:
    return lambda: sr.strip([frame(i) for i in range(count)], w, h)


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Every file and what draws it, each drawn once, however often it is asked for."""
    out: dict[Path, Callable[[], Canvas]] = {FOLK / name / "look@2x.png": _strip(look, FRAMES, W, H) for name, look in LOOKS.items()}
    out[PEDDLER / "look@2x.png"] = _strip(peddler, FRAMES, W, H)
    for name in LOOKS:
        out[FOLK / name / "wave@2x.png"] = _strip(functools.partial(waving, name), len(WAVE), W, H)
    for name, gift in (("scribe", scribe_gift), ("archivist", archivist_gift)):
        out[FOLK / name / "gift@2x.png"] = lambda gift=gift: sr.draw(gift(), GIFT_W, GIFT_H)  # type: ignore[misc]
    for name in LOOKS:
        out[CAGE / f"caged_{name}@2x.png"] = _strip(functools.partial(cage_caged, name), len(CAGED), CAGE_W, CAGE_H)
        out[CAGE / f"loose_{name}@2x.png"] = _strip(functools.partial(cage_loose, name), len(LOOSE), CAGE_W, CAGE_H)
    out[CAGE / "chains@2x.png"] = lambda: sr.draw(chains(), BREAK_W, BREAK_H)
    out[CAGE / "opening@2x.png"] = _strip(cage_opening, OPENING, BREAK_W, BREAK_H)
    out[CAGE / "open@2x.png"] = lambda: sr.draw(cage_opening(OPENING - 1), BREAK_W, BREAK_H)
    for name, way in (("hung_a", -1.0), ("hung_b", 1.0)):
        out[GAOL / f"{name}@2x.png"] = lambda way=way: sr.draw(cage_hung(way), CAGE_W, HUNG_H)  # type: ignore[misc]
    out[GAOL / "dais@2x.png"] = lambda: sr.draw(dais(), DAIS_W, DAIS_H)
    return {path: functools.cache(draw) for path, draw in out.items()}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/folk_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
