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
where the next begins (docs/STYLE.md, "Smooth").

The cage (`content/props/folk_cage/`) is a rune cage of stone bars on a carved base, a dim staff in it
with two eyes alight: `caged@2x.png` (its runes breathing, four frames), `opening@2x.png` (a seat's
spell breaks it: its bars burst out and fall, six frames played once) and `open@2x.png` (the base
and the bars' stumps, empty).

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
# The rescue room's own things (docs/milestones/rescue-room.md): cages nobody is in any more, hung on its wall, and the
# chains the folk's cage is held to the floor by.
GAOL = ROOT / "content/rooms/crypt/crypt_rescue"

W, H = 32, 48
CAGE_W, CAGE_H = 32, 48
FRAMES = 4
# The sway of the shaft's top a frame (world units), and the frame that blinks.
SWAY = (0.0, 0.45, 0.0, -0.45)
BLINK = 3
FOOT = (16.0, 45.6)
TOP_Y = 17.0
EYE_Y = 23.4
EYES = (13.6, 18.4)
WOOD = dict(material="Wood", surface="grain")
STONE = dict(material="Stone", raised=True)


def _x_at(y: float, sway: float) -> float:
    """The shaft's middle at height `y`: its foot still, its top swayed by `sway`."""
    share = max(0.0, min(1.0, (FOOT[1] - y) / (FOOT[1] - TOP_Y)))
    return FOOT[0] + sway * share * share


def _shaft(sway: float) -> list[Point]:
    return [(_x_at(y, sway), y) for y in (FOOT[1] - 1.2, 39.0, 33.0, 27.0, 21.0, TOP_Y)]


Point = tuple[float, float]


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


def body(frame: int, band: str, brow: str = "Bone") -> list[Part]:
    """The staff every folk is: roots, the shaft, its arms, the burl with its eyes and brows, and a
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
        parts.append(pa.spine([(cx + side * 1.4, arm_y), elbow, hand], 0.85, 0.6, seed=13, **WOOD))  # type: ignore[arg-type]
        for twig in (-0.9, 0.0, 0.9):
            parts.append(rod(hand, (hand[0] + side * 0.6 + twig * 0.5, hand[1] + 1.4), 0.38, material="Wood", seam=False))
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


def wright(frame: int) -> list[Part]:
    """The Wright (the blueprint table): a mallet's head across its top, a rolled plan bound to it."""
    parts = body(frame, "Fire")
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


def scribe(frame: int) -> list[Part]:
    """The Scribe (the tome): a long quill rising from its head, an ink bottle hung at its side."""
    parts = body(frame, "Ice")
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


def binder(frame: int) -> list[Part]:
    """The Binder (the pact stone): an iron ring at its head round a red seal, a chain's link under."""
    parts = body(frame, "Void")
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


def archivist(frame: int) -> list[Part]:
    """The Archivist (the codex): a lantern hung at its head, alight, and round spectacles."""
    parts = body(frame, "Spark")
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


def steward(frame: int) -> list[Part]:
    """The Steward (the perk satchel): a satchel slung across it, a key hung from its crook."""
    parts = body(frame, "Leaf")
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


LOOKS: dict[str, Callable[[int], list[Part]]] = {
    "wright": wright,
    "scribe": scribe,
    "binder": binder,
    "archivist": archivist,
    "steward": steward,
}


# --- the cage -----------------------------------------------------------------------------------
# A rune cage: a round base of carved stone, seven bars bent up into a cap, runes round the base; in
# it a dim staff, its two eyes alight. Breaking it, its bars burst out and fall; open, the base and
# the stumps of its bars stay, empty.

CAGE_C = 16.0
BASE_Y = 44.0
CAP_Y = 6.0
BARS = 5
RUNE_BREATH = (1, 2, 2, 1)


def _bar_x(i: int) -> float:
    return CAGE_C - 10.0 + i * 5.0


def _bar(i: int, lift: float = 0.0, lean: float = 0.0, top: float = CAP_Y + 3.0) -> list[Part]:
    """Bar `i` from the base to the cap, bowed out at its middle; moved up `lift` and turned out by
    `lean` (a bursting cage)."""
    x = _bar_x(i)
    bow = (x - CAGE_C) * 0.16
    pts = [(x, BASE_Y - 3.0 - lift), (x + bow + lean * 0.5, 25.0 - lift), (CAGE_C + (x - CAGE_C) * 0.45 + lean, top - lift)]
    return [pa.spine(pts, 0.8, 0.65, surface="pores", seed=60 + i, **STONE)]  # type: ignore[arg-type]


def _base(lit: int) -> list[Part]:
    """The carved base and its runes, lit a step `lit` (0 dark, 1 dim, 2 bright)."""
    parts: list[Part] = [
        ball((CAGE_C, BASE_Y + 0.4), 13.2, 3.6, lean=0.6, surface="pores", seed=70, **STONE),  # type: ignore[arg-type]
        box(CAGE_C - 12.6, BASE_Y - 3.6, CAGE_C + 12.6, BASE_Y + 0.4, bevel=0.6, corner=1.6, surface="pores", seed=71, **STONE),  # type: ignore[arg-type]
    ]
    colour = (PALETTE["Stone"][0], PALETTE["Mana"][1], PALETTE["Mana"][2], PALETTE["Bone"][2])[lit]
    for i, strokes in enumerate(pa.KEEPER_GLYPHS[:5]):
        parts += pa._glyph(strokes, (CAGE_C - 8.0 + i * 4.0, BASE_Y - 1.6), colour, 0.9, 0.3)
    return parts


def _cap(lift: float = 0.0, turn: float = 0.0) -> list[Part]:
    cap = ball((CAGE_C, CAP_Y + 2.6), 6.0, 2.8, lean=0.6, surface="pores", seed=72, **STONE)  # type: ignore[arg-type]
    knob = ball((CAGE_C, CAP_Y - 0.4), 1.6, 1.6, lean=0.6, **STONE)  # type: ignore[arg-type]
    return [pa.shifted(cap, 0.0, -lift, turn), pa.shifted(knob, 0.0, -lift * 1.2, turn)]


def _caged_staff(lit: int, hop: float = 0.0, lean: float = 0.0) -> list[Part]:
    """The dim staff in the cage: its shaft dark, its eyes alight; `hop` up off the base and its head over by `lean`."""
    head = CAGE_C + lean
    parts: list[Part] = [pa.spine([(CAGE_C, BASE_Y - 3.4 - hop), (CAGE_C + 0.3 + lean * 0.4, 30.0 - hop), (head - 0.2, 16.0 - hop)], 2.0, 1.6, colour=PALETTE["Void"][1], seam=False)]
    parts.append(ball((head, 22.0 - hop), 4.0, 3.0, colour=PALETTE["Void"][1], seam=False))
    eye = (PALETTE["Spark"][1], PALETTE["Spark"][1], PALETTE["Spark"][2], PALETTE["Bone"][2])[lit]
    for dx in (-1.8, 1.8):
        parts.append(ball((head + dx, 21.8 - hop), 0.8, 0.7, colour=eye, seam=False))
    return parts


def cage_caged(frame: int) -> list[Part]:
    lit = RUNE_BREATH[frame % len(RUNE_BREATH)]
    parts = _base(lit) + _caged_staff(lit)
    for i in range(BARS):
        parts += _bar(i)
    parts += _cap()
    return parts


# With its guards down (the rescue room): the runes are out and the staff in it throws itself about, the bars shaking with
# it, then stands a while and looks out. Each frame: how high it hops, how far over it leans, how far the bars give.
LOOSE = ((0.0, 0.0, 0.0), (1.4, -1.6, -0.5), (0.4, -2.4, -0.9), (1.4, 0.0, 0.3), (0.4, 2.4, 0.9), (1.2, 1.4, 0.4), (0.0, 0.0, -0.3), (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))


def cage_loose(frame: int) -> list[Part]:
    hop, lean, give = LOOSE[frame % len(LOOSE)]
    parts = _base(0) + _caged_staff(3, hop, lean)
    for i in range(BARS):
        parts += _bar(i, lean=give * (0.6 + 0.2 * (i % 3)))
    return parts + _cap(lift=0.5 * abs(give))


OPENING = 6


def cage_opening(frame: int) -> list[Part]:
    """A seat's spell breaks it: its runes flare, its bars burst out and fall, its cap lifts away;
    the staff in it is gone (risen in its beam: Feel's) from the second frame."""
    t = frame / (OPENING - 1)
    lit = 3 if frame < 2 else (1 if frame < 4 else 0)
    parts = _base(lit)
    if frame == 0:
        parts += _caged_staff(3)
    for i in range(BARS):
        side = (_bar_x(i) - CAGE_C) / 10.0
        if frame >= OPENING - 1:
            parts += _stumps(i)
            continue
        lean = side * 5.0 * t
        top = CAP_Y + 3.0 + 18.0 * t * t
        parts += _bar(i, lift=-2.0 * t * t, lean=lean, top=top)
    if frame < OPENING - 1:
        parts += _cap(lift=6.0 * t - 14.0 * t * t)
    else:
        parts += _rubble()
    return parts


def _stumps(i: int) -> list[Part]:
    x = _bar_x(i)
    return [rod((x, BASE_Y - 3.0), (x, BASE_Y - 5.4 - (i % 3) * 0.8), 0.8, surface="pores", seed=80 + i, **STONE)]  # type: ignore[arg-type]


def _rubble() -> list[Part]:
    return [
        pa.chunk(CAGE_C - 9.0, BASE_Y + 2.6, 3.0, 1.6, 0.4, 91),
        pa.chunk(CAGE_C + 10.0, BASE_Y + 2.2, 2.6, 1.4, -0.3, 92),
        pa.chunk(CAGE_C + 3.0, BASE_Y + 3.4, 3.4, 1.6, 0.1, 93),
    ]


def cage_open() -> list[Part]:
    return cage_opening(OPENING - 1)


HUNG_H = 76


def cage_hung(way: float) -> list[Part]:
    """An empty cage hung from the dark by its chain, pushed open from inside: one bar bent out to the side `way`."""
    parts: list[Part] = []
    for link in range(8):
        y = 1.6 + link * 3.6
        parts.append(ring((CAGE_C, y), 1.7, 0.8, material="Stone", raised=True) if link % 2 == 0 else rod((CAGE_C, y - 1.6), (CAGE_C, y + 1.6), 0.7, **STONE))  # type: ignore[arg-type]
    drop = HUNG_H - CAGE_H
    body = [ball((CAGE_C, 24.0), 9.6, 17.0, colour=PALETTE["Stone"][0], seam=False)]
    for i in range(BARS):
        bent = i == (3 if way > 0.0 else 1)
        body += _bar(i, lean=way * 5.0 if bent else 0.0, top=CAP_Y + (9.0 if bent else 3.0))
    body += _cap() + _base(0)
    return parts + [pa.shifted(part, 0.0, float(drop), 0.0) for part in body]


CHAINS_W, CHAINS_H = 176, 112


def chains() -> list[Part]:
    """Four chains from the cage's foot out to rings let into the floor, lying slack."""
    middle = (CHAINS_W / 2.0, CHAINS_H / 2.0)
    parts: list[Part] = []
    for at, (sx, sy) in enumerate(((-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0))):
        end = (middle[0] + sx * 76.0, middle[1] + sy * 44.0)
        start = (middle[0] + sx * 13.0, middle[1] + sy * 3.0)
        links = 15
        for link in range(links + 1):
            t = link / links
            sag = math.sin(t * math.pi) * (5.0 if at % 2 == 0 else -4.0) + math.sin(t * math.pi * 3.0 + at) * 1.4
            x = start[0] + (end[0] - start[0]) * t
            y = start[1] + (end[1] - start[1]) * t + sag
            if link % 2 == 0:
                parts.append(ring((x, y), 2.0, 1.0, material="Stone", raised=True))
            else:
                turn = math.atan2(end[1] - start[1], end[0] - start[0])
                dx, dy = math.cos(turn) * 2.0, math.sin(turn) * 2.0
                parts.append(rod((x - dx, y - dy), (x + dx, y + dy), 0.8, **STONE))  # type: ignore[arg-type]
        parts.append(ball(end, 4.6, 3.4, lean=0.5, surface="pores", seed=90 + at, **STONE))  # type: ignore[arg-type]
        parts.append(ring((end[0], end[1] - 1.0), 2.8, 1.5, material="Slate"))
    return parts


# --- the files ----------------------------------------------------------------------------------


def _strip(frame: Callable[[int], list[Part]], count: int, w: int, h: int) -> Callable[[], Canvas]:
    return lambda: sr.strip([frame(i) for i in range(count)], w, h)


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Every file and what draws it, each drawn once, however often it is asked for."""
    out: dict[Path, Callable[[], Canvas]] = {FOLK / name / "look@2x.png": _strip(look, FRAMES, W, H) for name, look in LOOKS.items()}
    out[PEDDLER / "look@2x.png"] = _strip(peddler, FRAMES, W, H)
    out[CAGE / "caged@2x.png"] = _strip(cage_caged, len(RUNE_BREATH), CAGE_W, CAGE_H)
    out[CAGE / "loose@2x.png"] = _strip(cage_loose, len(LOOSE), CAGE_W, CAGE_H)
    for name, way in (("hung_a", -1.0), ("hung_b", 1.0)):
        out[GAOL / f"{name}@2x.png"] = lambda way=way: sr.draw(cage_hung(way), CAGE_W, HUNG_H)  # type: ignore[misc]
    out[GAOL / "chains@2x.png"] = lambda: sr.draw(chains(), CHAINS_W, CHAINS_H)
    out[CAGE / "opening@2x.png"] = _strip(cage_opening, OPENING, CAGE_W, CAGE_H)
    out[CAGE / "open@2x.png"] = lambda: sr.draw(cage_open(), CAGE_W, CAGE_H)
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
