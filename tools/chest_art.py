#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The reward chests drawn at 2x detail (the owner, 2026-12-23: "The reward chests are very bad
looking"): one sheet, `art/chests/chests@2x.png`, that gameplay/feel/chest_art.gd reads.

A chest is a body and a lid on a hinge. The lid is a solid: a profile (how deep, how high, how far in
from the sides) run from side to side, turned about its hinge and seen from a little above, so each
frame is the same lid further open and its inside comes into sight as it tips back. What stands on
its front (the crest of what the chest holds) turns with it.

The sheet, in cells of 32 x 40 world units (64 x 80 art pixels), the chest's foot at `FOOT`:

- a block a player ramp, side by side: a row a kind (`KINDS`), a column an opening (`ANGLES`): shut,
  ajar and on to open, the last swung past it;
- a row of what lies over a chest: its tier's fittings (five cells), its player's pips (four cells);
- each kind's silhouettes, white, four kinds a row, for the outline of the chest in reach.

    tools/chest_art.py           # writes the sheet
    tools/chest_art.py --check   # fails when the file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Hit, Part, Point, ball, box, moved, poly, ring, rod  # noqa: E402
from staff_art import OUTLINE, Canvas  # noqa: E402

SHEET = sr.ROOT / "art/chests/chests@2x.png"
WIDE, TALL = 32, 40
CELL_X, CELL_Y = WIDE * sr.DETAIL, TALL * sr.DETAIL
FOOT = (16.0, 38.0)
WHITE = "#ffffff"

ANGLES = (0.0, 7.0, 17.0, 33.0, 53.0, 75.0, 97.0, 108.0)
# The tiers' fittings are metal, silver and then gold, never the tiers' own hues: those are near the
# players' (very rare's purple is player 4's), and whose chest it is must win.
TIERS = ("Bone", "Bone", "Bone", "Spark", "Spark")

# The body: its front, its mouth's back edge (the hinge) and the lid over it.
LEFT, RIGHT, TOP, BASE = 3.0, 29.0, 26.0, 37.0
DEPTH = 10.0
PITCH = math.radians(28.0)
UP, FORWARD = math.cos(PITCH), math.sin(PITCH)
HINGE = TOP - DEPTH * FORWARD
STRAPS = ((6.6, 9.6), (22.4, 25.4))

Profile = tuple[tuple[float, float, float], ...]
# (how far forward of the hinge, how high, how far in from the sides), from the hinge over to the front.
BARREL: Profile = ((0.0, 0.0, 0.0), (0.0, 2.4, 0.0), (2.4, 5.2, 0.4), (5.0, 6.0, 0.8), (7.6, 5.2, 0.4), (10.0, 2.4, 0.0), (10.0, 0.0, 0.0))
FLAT: Profile = ((0.0, 0.0, 0.0), (0.0, 2.4, 0.0), (1.4, 3.6, 1.0), (8.6, 3.6, 1.0), (10.0, 2.4, 0.0), (10.0, 0.0, 0.0))
GABLE: Profile = ((0.0, 0.0, 0.0), (0.0, 1.0, 0.0), (5.0, 8.0, 2.2), (10.0, 1.0, 0.0), (10.0, 0.0, 0.0))
HIPPED: Profile = ((0.0, 0.0, 0.0), (0.0, 1.8, 0.0), (3.0, 5.0, 3.0), (7.0, 5.0, 3.0), (10.0, 1.8, 0.0), (10.0, 0.0, 0.0))


def ramp(name: str) -> tuple[str, str, str]:
    return sr.PALETTE[name]


# The players' ramps are "Player 1" .. "Player 4" in docs/STYLE.md: `_palette` keeps only a name's first
# word, so they are read here by their own rows.
def _players() -> list[tuple[str, str, str]]:
    text = (sr.ROOT / "docs/STYLE.md").read_text(encoding="utf-8")
    return [(a, b, c) for name, a, b, c in sr._ROW.findall(text) if name.startswith("Player ")]


PLAYER_RAMPS = _players()


# --- The lid ------------------------------------------------------------------------------------------


def turned(z: float, y: float, angle: float) -> tuple[float, float]:
    """A point of the lid's side view, the lid turned `angle` (radians) back about its hinge."""
    c, s = math.cos(angle), math.sin(angle)
    return z * c - y * s, z * s + y * c


def down(z: float, y: float) -> float:
    """Where a point of the side view lies on the picture, from its top."""
    return HINGE + z * FORWARD - y * UP


@dataclass
class Face:
    """One flat of the lid as it is seen: its two edges on the picture and its facing."""

    y0: float
    y1: float
    in0: float
    in1: float
    normal: sr.Vec3


def faces(profile: Profile, angle: float) -> list[Face]:
    """The lid's flats that are in sight at `angle`, its outside only."""
    out: list[Face] = []
    for (z0, h0, in0), (z1, h1, in1) in zip(profile, profile[1:]):
        # Outward: to the left of the way over the lid from its back to its front.
        nz, ny = -(h1 - h0), z1 - z0
        nz, ny = turned(nz, ny, angle)
        seen = nz * UP + ny * FORWARD
        if seen <= 0.02:
            continue
        a, b = down(*turned(z0, h0, angle)), down(*turned(z1, h1, angle))
        out.append(Face(min(a, b), max(a, b), in0 if a < b else in1, in1 if a < b else in0, sr.unit(0.0, -(ny * UP - nz * FORWARD), seen)))
    return out


def strip_of(face: Face, x0: float, x1: float, sides: bool, **kw: object) -> Part:
    """A lid's flat between `x0` and `x1`; `sides`: its ends slope in as the lid's do and turn away."""

    def test(x: float, y: float) -> Hit | None:
        if not face.y0 <= y <= face.y1:
            return None
        t = (y - face.y0) / max(face.y1 - face.y0, 1e-6)
        inset = face.in0 + (face.in1 - face.in0) * t if sides else 0.0
        a, b = x0 + inset, x1 - inset
        if not a <= x <= b:
            return None
        nx = -0.8 if x - a < 0.55 else (0.8 if b - x < 0.55 else 0.0)
        return Hit(sr.unit(face.normal[0] + nx, face.normal[1], face.normal[2]), x, t * 2.0 - 1.0)

    return Part(test, **kw)  # type: ignore[arg-type]


def underside(angle: float, wood: str) -> list[Part]:
    """The lid's inside, once it has tipped far enough back to be seen: a rim round a dark hollow."""
    back, front = down(*turned(0.0, 0.0, angle)), down(*turned(DEPTH, 0.0, angle))
    if front >= back - 0.4:
        return []
    rim = min(1.2, (back - front) * 0.25)
    return [
        box(LEFT - 0.6, front, RIGHT + 0.6, back, bevel=0.5, material=wood, raised=True),
        box(LEFT + 1.0, front + rim, RIGHT - 1.0, back, bevel=0.0, colour=ramp("Oil")[0]),
        box(LEFT + 1.0, front + rim, RIGHT - 1.0, front + rim + min(1.2, rim), bevel=0.0, colour=OUTLINE, seam=False),
        *[box(x, front + rim, x + 1.4, back, bevel=0.4, material=wood, raised=True) for x in (8.0, 15.3, 22.6)],
    ]


def standing(parts: list[Part], angle: float, high: float = 0.0) -> list[Part]:
    """`parts` (drawn round (0, 0), up from it) standing on the lid's front edge, turned with the lid."""
    share = math.cos(angle - PITCH) / math.cos(PITCH)
    if share <= 0.05:
        return []
    foot = down(*turned(DEPTH, high, angle))
    out: list[Part] = []
    for part in parts:
        def test(x: float, y: float, inner: Callable[[float, float], Hit | None] = part.test) -> Hit | None:
            return inner(x - FOOT[0], (y - foot) / share)

        out.append(Part(test, part.material, part.surface, part.colour, part.seam, part.glint, [], part.seed, part.raised))
    return out


# --- What a chest holds, told by its crest ------------------------------------------------------------
# A chamber kind's crest is the symbol over its door (content/room_kinds/chamber_*.tres), so a player
# knows the chest by the door they picked.


def hasp() -> list[Part]:
    return [box(-2.2, -4.6, 2.2, 0.6, bevel=0.6, corner=0.8, material="Stone", raised=True), ball((0.0, -2.4), 0.8, 0.8, material="Stone", raised=True)]


def cards() -> list[Part]:
    """Three cards fanned, a star on the foremost."""
    def card(turn: float, x: float) -> Part:
        return moved(box(-2.8, -11.4, 2.8, 0.0, bevel=0.5, corner=0.6, material="Bone"), x, 0.0, turn=turn)
    star = [(0.0, -9.4), (0.8, -7.0), (2.2, -6.0), (0.8, -5.0), (0.0, -2.6), (-0.8, -5.0), (-2.2, -6.0), (-0.8, -7.0)]
    return [card(-0.5, -1.8), card(0.5, 1.8), card(0.0, 0.0), poly(star, bevel=0.4, material="Spark")]


def crook() -> list[Part]:
    """A staff's curled head, its jewel held in it."""
    return [
        rod((0.0, 0.0), (0.0, -4.0), 1.1, material="Wood", surface="grain"),
        ring((0.0, -7.6), 4.4, 2.5, material="Wood", surface="grain", glint=True),
        box(-1.7, -3.4, 1.7, -1.9, bevel=0.4, material="Spark"),
        ball((0.0, -7.6), 1.7, 1.7, material="Spark", glint=True),
    ]


def coin() -> list[Part]:
    """Two stacks of coins, a tall one and a short."""
    return [
        box(x - 3.4, -2.2 * at - 2.2, x + 3.4, -2.2 * at + 0.3, bevel=0.6, corner=0.7, material="Spark", glint=at == high - 1)
        for x, high in ((-4.2, 3), (4.0, 6)) for at in range(high)
    ]


def pendant() -> list[Part]:
    """A great jewel in a gold setting, hung on its cord."""
    return [
        rod((-5.6, -14.0), (-2.4, -8.4), 0.8, material="Spark"), rod((5.6, -14.0), (2.4, -8.4), 0.8, material="Spark"),
        ball((0.0, -4.8), 4.6, 4.8, lean=0.7, material="Spark"),
        ball((0.0, -4.8), 3.2, 3.4, material="Mana", glint=True),
    ]


def flame() -> list[Part]:
    outer = [(-3.9, -2.4), (-3.6, -5.2), (-2.0, -6.4), (-1.6, -10.6), (1.0, -8.2), (1.8, -5.8), (2.8, -7.4), (4.0, -4.0), (3.2, -0.6), (0.0, 0.6), (-2.8, -0.4)]
    inner = [(-1.8, -2.0), (-0.6, -5.8), (1.0, -3.8), (1.8, -1.6), (0.0, -0.2)]
    return [poly(outer, bevel=0.7, material="Fire"), poly(inner, bevel=0.3, material="Spark", seam=False)]


def blades() -> list[Part]:
    """One broad sword laid aslant, its point up to the left."""
    def laid(part: Part) -> Part:
        return moved(part, 4.6, -1.6, turn=-0.82)
    return [
        laid(poly([(-1.7, -13.6), (0.0, -16.4), (1.7, -13.6), (1.7, -2.6), (-1.7, -2.6)], bevel=0.8, material="Bone", glint=True)),
        laid(box(-0.8, -1.8, 0.8, 1.8, bevel=0.4, material="Wood", surface="grain")),
        laid(box(-4.0, -3.4, 4.0, -1.6, bevel=0.5, corner=0.5, material="Spark")),
    ]


def fork() -> list[Part]:
    """One spark that sets off three."""
    ways = ((4.8, -11.4), (5.8, -6.2), (4.8, -1.0))
    return [
        *[rod((-4.4, -6.2), way, 0.9, material="Spark") for way in ways],
        *[ball(way, 2.1, 2.1, material="Ice", glint=True) for way in ways],
        ball((-4.8, -6.2), 3.0, 3.0, material="Spark", glint=True),
    ]


def gems() -> list[Part]:
    """Four stones, one an element, set in a square."""
    def stone(x: float, y: float, material: str) -> Part:
        return poly([(x, y - 3.1), (x + 3.0, y), (x, y + 3.1), (x - 3.0, y)], bevel=0.9, material=material, glint=True)
    return [stone(-3.4, -9.0, "Fire"), stone(3.4, -9.0, "Ice"), stone(-3.4, -2.8, "Arc"), stone(3.4, -2.8, "Water")]


def skull() -> list[Part]:
    return [
        box(-2.4, -3.6, 2.4, 0.4, bevel=0.5, corner=0.8, material="Bone"),
        ball((0.0, -5.6), 4.3, 3.9, material="Bone", surface="pores", glint=True),
        ball((-1.8, -4.9), 1.2, 1.3, colour=OUTLINE), ball((1.8, -4.9), 1.2, 1.3, colour=OUTLINE),
        box(-0.4, -3.4, 0.4, -2.4, colour=OUTLINE, seam=False),
        box(-1.1, -1.4, -0.6, 0.4, colour=OUTLINE, seam=False), box(0.6, -1.4, 1.1, 0.4, colour=OUTLINE, seam=False),
    ]


def rune() -> list[Part]:
    return [
        box(-3.6, -8.4, 3.6, 0.4, bevel=0.7, corner=1.6, material="Stone", surface="worn", raised=True),
        poly([(0.0, -7.4), (2.5, -4.4), (0.0, -1.0), (-2.5, -4.4)], bevel=0.3, colour=ramp("Ice")[1], seam=False),
        poly([(0.0, -5.4), (1.0, -4.4), (0.0, -3.0), (-1.0, -4.4)], bevel=0.0, colour=OUTLINE, seam=False),
    ]


def shards() -> list[Part]:
    """A cluster of void glass."""
    return [
        poly([(-4.6, 0.4), (-5.2, -4.6), (-3.4, -7.0), (-1.4, 0.4)], bevel=0.8, material="Void"),
        poly([(4.4, 0.4), (5.4, -3.4), (3.6, -5.8), (1.2, 0.4)], bevel=0.8, material="Void"),
        poly([(-2.4, 0.6), (-2.8, -6.8), (0.2, -11.0), (2.6, -6.4), (2.2, 0.6)], bevel=1.0, material="Void", glint=True),
    ]


def bow() -> list[Part]:
    """The knot its ribbon is tied in: two loops and two ends, in its player's colour."""
    return [
        rod((0.0, -1.6), (-4.6, 0.8), 1.1, 0.8, material="Player"), rod((0.0, -1.6), (4.6, 0.8), 1.1, 0.8, material="Player"),
        ring((-3.9, -4.0), 3.5, 1.5, material="Player"), ring((3.9, -4.0), 3.5, 1.5, material="Player"),
        ball((0.0, -2.4), 1.8, 1.7, material="Player", glint=True),
    ]


# --- The kinds ----------------------------------------------------------------------------------------


@dataclass
class Kind:
    """A kind of chest: what it is made of, its lid's profile, its crest and what stands on its ends."""

    material: str
    surface: str
    trim: str
    profile: Profile
    crest: Callable[[], list[Part]]
    crest_high: float = 0.0
    ends: Callable[[float], list[Part]] | None = None
    marks: Callable[[], list[Part]] | None = None
    lining: str = "Wood"
    planks: int = 3
    iron: str = "Stone"
    worn: bool = False
    plain: bool = False  # a tin: no irons and no feet, so it promises less than a chest
    size: float = 1.0  # of a chest's, about its foot


def _horn(side: float, tip: Point, thick: float, material: str) -> Callable[[float], list[Part]]:
    def parts(angle: float) -> list[Part]:
        x, y = FOOT[0] + side * 11.4, down(*turned(5.0, 3.6, angle))
        lean = math.cos(angle)
        mid = (x + side * 1.8, y - 2.0 * lean)
        return [rod((x, y), mid, thick, thick * 0.8, material=material), rod(mid, (x + side * tip[0], y - tip[1] * lean), thick * 0.8, 0.4, material=material, seam=False)]
    return parts


def horns(tip: Point, thick: float, material: str) -> Callable[[float], list[Part]]:
    def parts(angle: float) -> list[Part]:
        if angle > math.radians(60.0):
            return []
        return _horn(-1.0, tip, thick, material)(angle) + _horn(1.0, tip, thick, material)(angle)
    return parts


def knobs(high: float, inward: float, material: str) -> Callable[[float], list[Part]]:
    def parts(angle: float) -> list[Part]:
        if angle > math.radians(60.0):
            return []
        y = down(*turned(5.0, high, angle))
        return [ball((x, y - 0.6), 1.5, 1.5, material=material, glint=True) for x in (LEFT + inward, RIGHT - inward)]
    return parts


def lines(paths: list[list[Point]], colour: str, r: float = 0.36) -> list[Part]:
    return [rod(a, b, r, colour=colour, seam=False) for path in paths for a, b in zip(path, path[1:])]


def embers() -> list[Part]:
    """Fire seen through the cracks of a charred box."""
    paths = [[(4.0, 34.2), (5.2, 32.0), (4.8, 30.0), (6.0, 28.6)], [(10.4, 35.6), (11.0, 33.4), (12.6, 32.6)], [(19.6, 28.4), (21.0, 30.0), (20.8, 32.4), (21.8, 35.0)], [(27.8, 34.0), (26.4, 32.0), (27.4, 29.4)]]
    return lines(paths, ramp("Fire")[1], 0.5) + lines(paths, ramp("Fire")[2], 0.22)


def moss() -> list[Part]:
    return [ball((4.6, 35.8), 2.6, 1.4, material="Leaf", surface="speckle"), ball((21.6, 36.2), 3.4, 1.3, material="Leaf", surface="speckle"), ball((11.4, 28.0), 1.9, 0.9, material="Leaf", surface="speckle")]


def studs() -> list[Part]:
    return [ball((x, y), 0.75, 0.75, material="Bone", seam=True) for x in (11.0, 21.0) for y in (28.6, 35.2)]


KINDS: dict[str, Kind] = {
    "wood": Kind("Wood", "board", "Stone", BARREL, hasp, worn=True),
    "cards": Kind("Wood", "board", "Spark", BARREL, cards, worn=True),
    "staff": Kind("Wood", "grain", "Bone", FLAT, crook, worn=True),
    "coins": Kind("Stone", "worn", "Spark", FLAT, coin, marks=studs, planks=1, iron="Spark"),
    "relic": Kind("Bone", "", "Spark", GABLE, pendant, ends=knobs(8.0, 2.6, "Spark"), planks=1, iron="Spark"),
    "fire": Kind("Oil", "board", "Fire", HIPPED, flame, ends=horns((1.6, 6.6), 1.3, "Fire"), marks=embers),
    "melee": Kind("Stone", "", "Bone", BARREL, blades, marks=studs, planks=2),
    "triggers": Kind("Wood", "board", "Spark", FLAT, fork, planks=2),
    "elements": Kind("Stone", "worn", "Water", HIPPED, gems, planks=1),
    "trophy": Kind("Oil", "board", "Bone", BARREL, skull, ends=horns((1.4, 7.4), 1.6, "Bone")),
    "stone": Kind("Stone", "worn", "Stone", GABLE, rune, marks=moss, planks=2, lining="Stone"),
    "void": Kind("Stone", "", "Stone", HIPPED, shards, ends=knobs(5.0, 3.6, "Stone"), planks=1),
    # Somebody small's gift (content/lodgers): a biscuit tin, a ribbon round it.
    "parcel": Kind("Stone", "", "Bone", FLAT, bow, planks=1, plain=True, size=0.7),
}


# --- A chest ------------------------------------------------------------------------------------------


# Splits in a wooden box's planks, by plank: it has been about.
WEAR: list[list[list[Point]]] = [[[(10.0, 28.9), (12.4, 28.5), (13.2, 29.0)]], [[(19.8, 31.6), (21.8, 32.2)], [(4.0, 31.4), (6.2, 31.8)]], [[(10.2, 35.0), (11.6, 35.6), (13.4, 35.3)]]]


def body(kind: Kind) -> list[Part]:
    """The box, back to front: its mouth, its front of planks, its irons, its feet."""
    raised = {"raised": True}
    parts = [
        # The mouth: its sides, and its dark.
        box(LEFT, HINGE, RIGHT, TOP + 1.0, bevel=0.6, material=kind.trim, **raised),
        box(LEFT + 1.4, HINGE + 0.8, RIGHT - 1.4, TOP + 1.0, bevel=0.0, colour=OUTLINE),
    ]
    # The feet, then the front.
    if not kind.plain:
        for x in (LEFT - 0.6, RIGHT - 3.4):
            parts.append(box(x, BASE - 2.4, x + 4.0, FOOT[1], bevel=0.6, corner=0.6, material=kind.iron, **raised))
    tall = (BASE - TOP) / kind.planks
    for plank in range(kind.planks):
        parts.append(box(LEFT, TOP + tall * plank, RIGHT, TOP + tall * (plank + 1), bevel=0.55, material=kind.material, surface=kind.surface, seed=plank, cracks=WEAR[plank] if kind.worn else [], **raised))
    if kind.marks is not None:
        parts += kind.marks()
    for side in () if kind.plain else (-1.0, 1.0):
        # Its corners' irons, short, so what the box is made of shows between them.
        x = FOOT[0] + side * 13.4
        for y0, y1 in ((TOP, TOP + 3.6), (BASE - 4.6, BASE)):
            parts.append(box(min(x, x - side * 2.4), y0, max(x, x - side * 2.4), y1, bevel=0.6, material=kind.iron, **raised))
    parts.append(box(LEFT - 0.4, TOP - 0.2, RIGHT + 0.4, TOP + 1.2, bevel=0.45, material=kind.trim, **raised))
    for x0, x1 in STRAPS:
        parts.append(box(x0, TOP + 1.0, x1, BASE - 0.2, bevel=0.7, material="Player"))
    # The lock: a plate with the player's jewel in it.
    jewel = [(16.0, 27.6), (19.0, 30.8), (16.0, 34.0), (13.0, 30.8)]
    parts += [
        poly([(16.0, 26.2), (20.6, 30.8), (16.0, 35.4), (11.4, 30.8)], bevel=0.7, material=kind.trim, **raised),
        poly(jewel, bevel=1.1, material="Player", glint=True),
    ]
    return parts


def lid(kind: Kind, angle: float) -> list[Part]:
    parts: list[Part] = []
    if kind.ends is not None:
        parts += kind.ends(angle)
    seen = faces(kind.profile, angle)
    for at, face in enumerate(seen):
        parts.append(strip_of(face, LEFT - 0.6, RIGHT + 0.6, True, material=kind.material, surface=kind.surface, seed=at + 5, seam=at == 0, raised=True))
    for face in seen:
        for x0, x1 in () if kind.plain else ((LEFT - 0.6, LEFT + 1.2), (RIGHT - 1.2, RIGHT + 0.6)):
            slope = (face.in0 + face.in1) / 2.0
            at = slope if x0 < 16.0 else -slope
            parts.append(strip_of(face, x0 + at, x1 + at, False, material=kind.iron, seam=True, raised=True))
        for x0, x1 in STRAPS:
            parts.append(strip_of(face, x0, x1, False, material="Player"))
    # The rim along the lid's front, then its crest, then its inside once that has come round to us.
    edge = down(*turned(DEPTH, 0.0, angle))
    if angle < math.radians(60.0):
        parts.append(box(LEFT - 0.8, edge - 1.4, RIGHT + 0.8, edge, bevel=0.45, material=kind.trim, raised=True))
    parts += standing(kind.crest(), angle, kind.crest_high)
    return parts + underside(angle, kind.lining)


def chest(name: str, column: int) -> list[Part]:
    kind = KINDS[name]
    parts = body(kind) + lid(kind, math.radians(ANGLES[column]))
    return parts if kind.size == 1.0 else [moved(part, FOOT[0] * (1.0 - kind.size), FOOT[1] * (1.0 - kind.size), scale=kind.size) for part in parts]


# --- What lies over it --------------------------------------------------------------------------------


def fittings(tier: int) -> list[Part]:
    """A tier's fittings, richer by shape as well as by colour: none; toe caps; corner irons; irons and
    claws with a boss on each strap; all that and a beaded rail. Silver, then gold from very rare."""
    metal = TIERS[tier]
    parts: list[Part] = []
    for side in (-1.0, 1.0):
        def at(x: float) -> float:
            return FOOT[0] + side * x
        if tier >= 1:
            parts.append(poly([(at(13.6), 33.4), (at(13.6), 38.0), (at(8.6), 38.0), (at(10.6), 35.8)], bevel=0.6, material=metal))
        if tier >= 2:
            parts.append(poly([(at(13.4), 26.0), (at(13.4), 30.8), (at(11.6), 28.6), (at(9.4), 27.9), (at(8.6), 26.0)], bevel=0.6, material=metal))
        if tier >= 3:
            parts.append(ball((at(7.9), 31.8), 1.4, 1.7, material=metal, glint=True))
    if tier >= 4:
        parts += [ball((x, 36.6), 0.95, 0.95, material=metal, glint=True) for x in (10.6, 12.8, 15.0, 17.0, 19.2, 21.4)]
    return parts


def pips(seat: int) -> list[Part]:
    """The seat's pips (one to four), pale on the jewel's plate foot: whose it is without its colour."""
    step = 2.9
    first = FOOT[0] - step * seat / 2.0
    return [ball((first + step * at, 36.4), 1.0, 1.0, lean=0.4, material="Bone") for at in range(seat + 1)]


# --- The sheet ----------------------------------------------------------------------------------------


def _with_player(draw: Callable[[], Canvas]) -> Canvas:
    sr.PALETTE["Player"] = PLAYER_RAMPS[0]
    return draw()


def _cell(job: tuple[str, int]) -> Canvas:
    name, column = job
    return _with_player(lambda: sr.draw(chest(name, column), WIDE, TALL))


def recoloured(cell: Canvas, seat: int) -> Canvas:
    """`cell` with player 1's shades turned into `seat`'s (nothing else on a chest has them)."""
    swap = dict(zip(PLAYER_RAMPS[0], PLAYER_RAMPS[seat]))
    out = Canvas(cell.width, cell.height)
    out.pixels = [[swap.get(c, c) if c is not None else None for c in row] for row in cell.pixels]
    return out


def silhouette(cell: Canvas) -> Canvas:
    out = Canvas(cell.width, cell.height)
    out.pixels = [[WHITE if c is not None else None for c in row] for row in cell.pixels]
    return out


def sheet() -> Canvas:
    names = list(KINDS)
    across = len(ANGLES)
    jobs = [(name, column) for name in names for column in range(across)]
    with ProcessPoolExecutor() as pool:
        cells = dict(zip(jobs, pool.map(_cell, jobs, chunksize=4)))
    over = len(names)
    out = Canvas(CELL_X * across * 4, CELL_Y * (over + 1 + (len(names) + 3) // 4))
    for (name, column), cell in cells.items():
        row = names.index(name)
        for seat in range(4):
            out.blit(recoloured(cell, seat), CELL_X * (column + across * seat), CELL_Y * row)
        out.blit(silhouette(cell), CELL_X * (column + across * (row % 4)), CELL_Y * (over + 1 + row // 4))
    for tier in range(1, len(TIERS)):
        out.blit(sr.draw(fittings(tier), WIDE, TALL), CELL_X * tier, CELL_Y * over)
    for seat in range(4):
        out.blit(sr.draw(pips(seat), WIDE, TALL), CELL_X * (len(TIERS) + seat), CELL_Y * over)
    return out


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when the file differs")
    args = parser.parse_args(argv)
    data = sheet().png()
    if args.check:
        if not SHEET.exists() or SHEET.read_bytes() != data:
            print(f"{SHEET.relative_to(sr.ROOT)} differs from what tools/chest_art.py draws", file=sys.stderr)
            return 1
        return 0
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    SHEET.write_bytes(data)
    print(f"wrote {SHEET.relative_to(sr.ROOT)} ({len(data)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
