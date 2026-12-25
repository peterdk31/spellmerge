#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Castaway's art (content/bosses/castaway/), drawn at 2x detail by tools/sprite_rules.py: its pole
with the burl that carries its face, the crab that lives on it, the luggage tag it still wears, its eyes and
brows, its towel, a still of its parasol (tools/canopy_art.py; the game draws the moving one over the same
rectangle: gameplay/actor/canopy.gdshader) and its intro portrait.

    tools/castaway_art.py            # writes every file
    tools/castaway_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from dataclasses import replace
from pathlib import Path
from typing import Callable

sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parent / "boss_designs")]
import canopy_art  # noqa: E402
import sprite_rules as sr  # noqa: E402
from canopy_art import Canopy  # noqa: E402
from finish import dressed, knot  # noqa: E402
from shapes import _FACING, limb, mass  # noqa: E402
from sprite_rules import LIGHT, OUTLINE, PALETTE, Hit, Part, ball, box, moved, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

CASTAWAY = sr.ROOT / "content/bosses/castaway"
Point = tuple[float, float]

# --- its pole -----------------------------------------------------------------------------------

# The pole's top (where its parasol hangs from) and its foot, in its own picture.
POLE_SIZE = (56, 120)
POLE_TOP = (28.0, 5.0)
POLE_FOOT = (28.0, 117.0)
BURL = (28.0, 64.0)


def leaf(at: Point, long: float, turn: float, wide: float = 0.36, light: int = 1) -> Part:
    """A pointed leaf from its stalk at `at`, `long`, turned `turn` radians from pointing right: folded along its
    rib, the half that faces the light (its shade `light`) a shade over the other."""
    shape = [(0.0, 0.0), (0.22, -wide * 0.8), (0.5, -wide), (0.8, -wide * 0.55), (1.0, 0.0), (0.8, wide * 0.55), (0.5, wide), (0.22, wide * 0.8)]
    part = moved(poly([(x * long, y * long) for x, y in shape], bevel=0.0, material="Leaf"), at[0], at[1], 1.0, turn)
    inner = part.test
    # Which side of its rib the light comes from.
    faces = 1.0 if math.cos(turn) * LIGHT[1] - math.sin(turn) * LIGHT[0] > 0.0 else -1.0

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        return None if hit is None else Hit(_FACING[light if hit.v * faces > 0.0 else light - 1], hit.u, hit.v)

    part.test = test
    return part


def knots(part: Part, eyes: list[Point]) -> Part:
    """`part` with its grain in rings round the nearest of `eyes`."""
    ringed = [knot(part, eye).test for eye in eyes]
    near = lambda x, y: min(range(len(eyes)), key=lambda n: math.hypot(x - eyes[n][0], y - eyes[n][1]))  # noqa: E731
    return replace(part, test=lambda x, y: ringed[near(x, y)](x, y), surface="wood")


def pole() -> list[Part]:
    """Its pole (56x120): turned and painted white once, a brass runner its ribs slid on, an iron point in an iron
    ferrule, a creeper wound up it; and half way up the burl that is its head, where the wood swelled round
    whatever the jungle did to it. The paint is gone in two places: where the runner scraped it and where the
    sand did."""
    x = POLE_TOP[0]
    lower, upper = rod((x, 76.0), (x + 0.3, 101.0), 3.7, 3.5, material="Bone"), rod((x, 5.0), (x, 56.0), 2.9, 3.6, material="Bone")
    parts = [
        # The iron point it stands on: two flat planes to a ridge.
        poly([(x - 3.6, 100.0), (x + 3.6, 100.0), (x + 0.6, 117.0), (x - 0.6, 117.0)], bevel=0.0, material="Stone", raised=True, surface="ridge"),
        lower,
        upper,
        # Where the paint is gone: under the runner, and as deep as it stands in the sand.
        _bare(upper, [(x - 5.0, 32.0), (x + 5.0, 32.0), (x + 5.0, 34.0), (x + 1.6, 36.0), (x + 0.6, 39.4), (x - 0.8, 36.4), (x - 2.0, 42.6), (x - 5.0, 44.6)]),
        _bare(lower, [(x - 5.0, 94.0), (x - 1.8, 91.6), (x - 0.4, 94.4), (x + 1.4, 89.8), (x + 5.0, 87.6), (x + 5.0, 98.0), (x - 5.0, 98.0)]),
        box(x - 4.6, 97.4, x + 4.6, 101.6, corner=1.0, material="Stone", raised=True, surface="calm"),
        # The runner its ribs slid on.
        box(x - 5.2, 27.0, x + 5.2, 32.0, corner=1.4, material="Spark", surface="calm"),
        # A branch that broke off, and the burl.
        rod((x - 13.0, 58.0), (x - 20.6, 51.0), 2.2, 1.5, material="Wood", surface="calm"),
        ball((x - 20.8, 50.8), 1.6, 1.3, material="Skin", surface="calm"),
        ball((x + 11.0, 73.0), 7.0, 5.4, material="Wood", surface="calm"),
        knots(mass(_burl(), rim=6.0, lean=0.5, smooth=False, wobble=0.1, material="Wood", seed=21), [(BURL[0] + at - FACE_SIZE[0] / 2.0, BURL[1] + 1.0) for at in EYES_AT]),
    ]
    # The creeper wound up its foot, and leaves on its head.
    parts.append(limb([(x - 4.4, 92.6), (x, 90.6), (x + 4.6, 84.6)], [1.1, 1.3, 1.0], material="Leaf", surface="calm"))
    parts += [leaf((x - 4.0, 92.4), 7.6, math.pi + 0.45), leaf((x + 4.2, 85.0), 8.6, -0.45)]
    parts += [leaf((x + 14.0, 57.4), 11.0, 0.05), leaf((x + 11.0, 54.6), 13.0, -0.85)]
    return [dressed(_ridged(part)) for part in parts]


def _bare(pole_: Part, edge: list[Point]) -> Part:
    """The wood of `pole_` where its paint is gone, inside `edge`."""
    worn = poly(edge).test
    return replace(pole_, test=lambda x, y: pole_.test(x, y) if worn(x, y) else None, material="Wood", surface="calm", seam=False)


def _ridged(part: Part) -> Part:
    """The iron point's two planes: lit left of its ridge, in shadow right of it."""
    if part.surface != "ridge":
        return part
    inner = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        return None if hit is None else Hit(_FACING[2 if x < POLE_TOP[0] - 0.4 else 1], hit.u, hit.v)

    return replace(part, test=test, surface="")


def _burl() -> list[Point]:
    x, y = BURL
    return [(x - 18.0, y + 1.0), (x - 17.0, y - 6.0), (x - 12.0, y - 11.6), (x - 4.0, y - 14.0), (x + 5.0, y - 14.4), (x + 13.0, y - 11.0), (x + 17.4, y - 5.0), (x + 18.0, y + 2.0), (x + 15.0, y + 8.6), (x + 7.0, y + 12.4), (x - 1.0, y + 14.0), (x - 9.0, y + 12.6), (x - 15.4, y + 8.0)]


# --- the crab -----------------------------------------------------------------------------------

CRAB_SIZE = (28, 24)
# How its claws and eyes are held in each frame: how high (the left, the right), how open, how high its eyes
# stand, how low it crouches: sitting, clacking, both claws up, ducked, holding on, waving.
CRAB = ((0.0, 0.0, 0.4, 3.0, 0.0), (0.3, 0.0, 1.0, 3.0, 0.0), (1.0, 1.0, 1.0, 3.6, -1.0), (-0.3, -0.3, 0.0, 0.8, 2.0), (0.6, 0.6, 0.0, 1.6, 1.0), (0.1, 1.0, 0.7, 3.2, 0.0))


def crab(left: float, right: float, opened: float, eyes: float, low: float) -> list[Part]:
    """The crab that lives on it (28x24, its feet at the bottom's middle)."""
    x, y = 14.0, 17.6 + low
    parts: list[Part] = []
    for side in (-1.0, 1.0):
        for n, (out, down) in enumerate(((7.4, 4.6), (9.0, 3.2))):
            parts.append(rod((x + side * 4.0, y + 1.6), (x + side * out, y + 1.0 - 0.6 * n), 0.8, 0.7, material="Fire"))
            parts.append(rod((x + side * out, y + 1.0 - 0.6 * n), (x + side * (out + 0.8), min(23.0, y + down + 1.0)), 0.7, 0.4, seam=False, material="Fire"))
        parts.append(rod((x + side * 2.0, y - 2.6), (x + side * 2.4, y - 3.4 - eyes), 0.55, 0.5, material="Fire"))
    parts.append(ball((x, y), 6.4, 4.4, material="Fire"))
    for side in (-1.0, 1.0):
        parts.append(ball((x + side * 2.4, y - 4.2 - eyes), 1.7, 1.7, colour=PALETTE["Bone"][2]))
        parts.append(ball((x + side * 2.4 + 0.4, y - 3.9 - eyes), 0.7, 0.8, colour=OUTLINE, seam=False))
    for side, up in ((-1.0, left), (1.0, right)):
        hand = (x + side * (9.4 - 1.4 * max(up, 0.0)), y - 1.0 - 7.4 * up)
        parts.append(rod((x + side * 5.4, y - 0.6), hand, 0.9, 1.0, material="Fire"))
        turn = -math.pi / 2.0 + side * (0.5 - 0.3 * up)
        for jaw, wide, long in ((-1.0, 1.9, 5.0), (1.0, 1.3, 4.2)):
            way = turn + jaw * side * (0.12 + 0.42 * opened)
            tip = (hand[0] + math.cos(way) * long, hand[1] + math.sin(way) * long)
            parts.append(rod(hand, tip, wide, 0.5, material="Fire", seam=jaw < 0.0))
    return parts


# --- what it kept -------------------------------------------------------------------------------

TAG_SIZE = (12, 20)
TOWEL_SIZE = (76, 44)


def hat(at: Point, size: float, colour: str) -> list[Part]:
    """The wizard's mark, a pointed hat."""
    x, y = at
    return [
        poly([(x - size * 0.62, y + size * 0.3), (x + size * 0.62, y + size * 0.3), (x + size * 0.25, y - size * 0.3), (x + size * 0.45, y - size * 0.8), (x - size * 0.1, y - size * 0.5)], bevel=0.0, seam=False, colour=colour),
        box(x - size, y + size * 0.3, x + size, y + size * 0.62, bevel=0.0, seam=False, colour=colour),
    ]


def tag() -> list[Part]:
    """The luggage tag still tied to it (12x20, hanging from its top middle), with the wizard's mark."""
    card = [(6.0, 6.4), (9.0, 8.4), (9.6, 17.6), (2.6, 18.0), (2.8, 8.6)]
    return [rod((6.0, 1.0), (6.0, 8.0), 0.45, 0.45, material="Bone"), poly(card, bevel=0.6, material="Skin"), ball((6.0, 8.6), 0.8, 0.8, colour=OUTLINE, seam=False), *hat((6.1, 13.4), 2.3, PALETTE["Wood"][0])]


def towel() -> list[Part]:
    """Its towel (76x44, flat on the floor), put down with care: faded stripes, a fringe at both ends, the
    wizard's mark sewn in a corner, a shell on two others."""
    parts: list[Part] = []
    for n in range(17):
        y = 4.6 + n * 2.18
        for x0, x1 in ((2.4, 6.0), (70.0, 73.6)):
            parts.append(rod((x0, y), (x1, y), 0.7, 0.7, material="Bone", seam=False))
    # Where it lay folded in the suitcase.
    folds = [[(5.6, 22.0), (70.4, 22.0)], [(38.0, 3.6), (38.0, 40.4)]]
    parts.append(box(5.0, 3.0, 71.0, 41.0, corner=1.0, material="Bone", cracks=folds))
    for x0 in (11.0, 27.0, 43.0, 59.0):
        parts.append(box(x0, 3.0, x0 + 7.0, 41.0, bevel=0.0, seam=False, material="Fire" if x0 in (11.0, 43.0) else "Skin", cracks=folds[:1]))
    parts += hat((22.6, 12.0), 3.6, PALETTE["Wood"][0])
    for at in ((8.0, 37.0), (68.0, 7.0)):
        parts += [ball(at, 4.0, 3.4, material="Skin", cracks=[[(at[0], at[1] + 3.0), (at[0] - 2.4, at[1] - 2.2)], [(at[0], at[1] + 3.0), (at[0] + 0.2, at[1] - 3.0)], [(at[0], at[1] + 3.0), (at[0] + 2.6, at[1] - 1.8)]])]
    return parts


# --- its parasol's still ------------------------------------------------------------------------

# The room its shader has, and the pole's top in it.
CANOPY_SIZE = (160, 180)
CANOPY_TOP = (80.0, 76.0)


def hollow() -> list[Part]:
    """What its parasol's inside is seen behind: the pole and the head, from the pole's top."""
    return [moved(part, -POLE_TOP[0], -POLE_TOP[1]) for part in pole()]


# Its parasol's own cloth, as its scene's material has it (castaway.tscn, `ShaderMaterial_canopy`): plain stripes with no
# blotches, mended with a piece of its towel, and leaves of two shades.
FLAT_FIRE = (PALETTE["Fire"][0], PALETTE["Fire"][1], PALETTE["Fire"][1])
DYES = {**canopy_art.DYES, "cloth": FLAT_FIRE, "worn": FLAT_FIRE, "patch": PALETTE["Skin"], "leaf": (PALETTE["Leaf"][0], PALETTE["Leaf"][1], PALETTE["Leaf"][1])}


def canopy() -> Canvas:
    return canopy_art.draw(Canopy(dyes=DYES), *CANOPY_SIZE, CANOPY_TOP)


# --- its face -----------------------------------------------------------------------------------

# An eye frame, and its two eyes' middles, in world units: one wide open, one screwed up against the sun.
FACE_SIZE = (40, 18)
EYES_AT = (11.0, 29.0)
WARY, ANGRY, WILD, DAZED, PLEASED = range(5)


def _within(parts: list[Part], cx: float, cy: float, wide: float, high: float) -> list[Part]:
    """`parts` where the eye's oval is."""

    def cut(part: Part) -> Part:
        test = part.test
        part.test = lambda x, y: test(x, y) if ((x - cx) / wide) ** 2 + ((y - cy) / high) ** 2 <= 1.0 else None
        return part

    return [cut(part) for part in parts]


def _eye(look: tuple[int, int], cx: float, inner: float, mood: int, shut: bool) -> list[Part]:
    """One eye round `cx` (`inner`: +1 its inner side is right; that one, the left, is its big one)."""
    big = inner > 0.0
    white, shade, lid = PALETTE["Bone"][2], PALETTE["Bone"][0], PALETTE["Wood"][1]
    cy = 9.0
    wide, high = (7.4, 7.0) if big else (6.4, 5.8)
    if mood == WILD:
        wide, high = (8.0, 7.8) if big else (7.2, 7.2)
    parts: list[Part] = [ball((cx, cy), wide, high, colour=shade), ball((cx - 0.5, cy - 0.5), wide - 0.8, high - 0.8, colour=white, seam=False)]
    if mood == PLEASED:
        # Shut, and curved up: nobody was ever so pleased.
        arc = [(cx - wide + 1.4 + i * (2.0 * wide - 2.8) / 8.0, cy + 2.4 - 4.6 * math.sin(i * math.pi / 8.0)) for i in range(9)]
        skin = [ball((cx, cy), wide, high, colour=lid, seam=False)]
        return _within(parts + skin + [rod(a, b, 0.7, 0.7, colour=OUTLINE, seam=False) for a, b in zip(arc, arc[1:])], cx, cy, wide, high)
    if shut:
        parts.append(ball((cx, cy), wide, high, colour=lid, seam=False))
        parts.append(rod((cx - wide + 1.2, cy + 1.6), (cx + wide - 1.2, cy + 1.6), 0.6, colour=OUTLINE, seam=False))
        return _within(parts, cx, cy, wide, high)
    if mood == DAZED:
        # A swirl in the big one, a cross in the small one.
        if big:
            parts += [ring((cx, cy), 4.6, 3.6, colour=OUTLINE, seam=False), ball((cx + 0.8, cy + 0.2), 1.6, 1.6, colour=OUTLINE, seam=False)]
        else:
            parts += [rod((cx - 2.6, cy - 2.4), (cx + 2.6, cy + 2.4), 0.8, colour=OUTLINE, seam=False), rod((cx - 2.6, cy + 2.4), (cx + 2.6, cy - 2.4), 0.8, colour=OUTLINE, seam=False)]
        parts.append(poly([(cx - 9.0, 0.0), (cx + 9.0, 0.0), (cx + 9.0, cy - 3.0), (cx - 9.0, cy - 4.4)], colour=lid, seam=False))
        return _within(parts, cx, cy, wide, high)
    size = (1.5 if mood == WILD else 2.6) * (1.0 if big else 0.85)
    px, py = cx + look[0] * (wide - size - 1.6), cy + 0.4 + look[1] * (high - size - 2.0)
    parts.append(ball((px, py), size, size * 1.1, colour=OUTLINE, seam=False))
    parts.append(box(px - size * 0.75, py - size * 0.85, px - size * 0.75 + 1.0, py - size * 0.85 + 1.0, colour=white, seam=False))
    # A heavy lid over each, lower at the nose; the small one is screwed up from below as well.
    drop, slant = (3.4, 1.2) if big else (4.2, 0.5)
    if mood == WILD:
        # Both as wide as its lids will go.
        drop, slant = 2.8, 1.2
    elif mood == ANGRY:
        drop, slant = (3.0, 3.0) if big else (3.8, 2.6)
    left, right = (drop - slant, drop + slant) if big else (drop + slant, drop - slant)
    top = cy - high
    parts.append(poly([(cx - 9.0, -1.0), (cx + 9.0, -1.0), (cx + 9.0, top + right), (cx - 9.0, top + left)], colour=lid, seam=False))
    parts.append(rod((cx - 9.0, top + left), (cx + 9.0, top + right), 0.45, colour=OUTLINE, seam=False))
    if not big and mood != WILD:
        parts.append(poly([(cx - 9.0, 20.0), (cx + 9.0, 20.0), (cx + 9.0, cy + high - 2.2), (cx - 9.0, cy + high - 3.0)], colour=lid, seam=False))
        parts.append(rod((cx - 9.0, cy + high - 3.0), (cx + 9.0, cy + high - 2.2), 0.4, colour=OUTLINE, seam=False))
    return _within(parts, cx, cy, wide, high)


def eyes() -> Canvas:
    """Its eyes (a FaceArt sheet): ten columns (nine looks, then the blink) and five rows (wary, angry, wild
    as the tide comes, dazed, pleased)."""
    width, height = FACE_SIZE[0] * sr.DETAIL, FACE_SIZE[1] * sr.DETAIL
    sheet = Canvas(width * 10, height * 5)
    for mood in range(5):
        for column in range(10):
            look = (column % 3 - 1, column // 3 - 1)
            parts = _eye(look, EYES_AT[0], 1.0, mood, column == 9) + _eye(look, EYES_AT[1], -1.0, mood, column == 9)
            sheet.blit(sr.draw(parts, *FACE_SIZE), column * width, mood * height)
    return sheet


# A brow's height at its outer and its inner end, a mood each (Face.Mood): neutral, raised, angry, furious,
# worried.
BROWS = ((6.6, 7.0), (4.0, 3.4), (5.0, 9.4), (3.4, 11.6), (9.4, 4.0))


def _brow(outer: Point, inner: Point, wild: bool) -> list[Part]:
    """A brow: a long leaf laid from its inner end out, with a second one sprouting as it grows wild."""
    long = math.hypot(outer[0] - inner[0], outer[1] - inner[1])
    turn = math.atan2(outer[1] - inner[1], outer[0] - inner[0])
    parts = [leaf(inner, long, turn, 0.2, 2)]
    if wild:
        side = 1.0 if outer[0] > inner[0] else -1.0
        parts.insert(0, leaf((inner[0] + 0.45 * (outer[0] - inner[0]), inner[1] + 0.45 * (outer[1] - inner[1])), long * 0.62, turn + 0.55 * side * -1.0, 0.26, 2))
    return parts


def brows() -> Canvas:
    """Its brows, two leaves: a column a mood, and the eyes' rows (they sprout from the second on)."""
    width, height = FACE_SIZE[0] * sr.DETAIL, FACE_SIZE[1] * sr.DETAIL
    sheet = Canvas(width * 5, height * 5)
    for row in range(5):
        for mood, (outer, inner) in enumerate(BROWS):
            parts = _brow((2.0, outer), (18.6, inner), row in (ANGRY, WILD)) + _brow((37.0, outer + 0.8), (22.0, inner + 0.8), row in (ANGRY, WILD))
            sheet.blit(sr.draw(parts, *FACE_SIZE), mood * width, row * height)
    return sheet


# --- its portrait -------------------------------------------------------------------------------

PORTRAIT = 96
# How much bigger than its body the portrait shows it.
CLOSE = 1.7


def _head(at: Point) -> list[Part]:
    """Its head and its pole as the portrait shows them, the head's middle at `at`."""
    return [moved(part, at[0] - BURL[0] * CLOSE, at[1] - BURL[1] * CLOSE, CLOSE) for part in pole()]


def _looks(at: Point, mood: int, brow: int, look: tuple[int, int]) -> tuple[list[Part], list[Part]]:
    """Its eyes and its brows over a head at `at`."""
    outer, inner = BROWS[brow]
    seen = _eye(look, EYES_AT[0], 1.0, mood, False) + _eye(look, EYES_AT[1], -1.0, mood, False)
    leaves = _brow((2.0, outer), (18.6, inner), mood != WARY) + _brow((37.0, outer + 0.8), (22.0, inner + 0.8), mood != WARY)
    corner = (at[0] - FACE_SIZE[0] * CLOSE / 2.0, at[1] - FACE_SIZE[1] * CLOSE / 2.0)
    return [moved(part, *corner, CLOSE) for part in seen], [moved(part, corner[0], corner[1] - 7.0 * CLOSE, CLOSE) for part in leaves]


def _portrait(at: Point, mood: int, brow: int, hood: Canopy, sits: int) -> Canvas:
    out = Canvas(PORTRAIT * sr.DETAIL, PORTRAIT * sr.DETAIL)
    out.blit(sr.draw(_head(at), PORTRAIT, PORTRAIT), 0, 0)
    top = (at[0], at[1] - (BURL[1] - POLE_TOP[1]) * CLOSE * 0.82)
    out.blit(canopy_art.draw(hood, PORTRAIT, PORTRAIT, top), 0, 0)
    eyes_, brows_ = _looks(at, mood, brow, (0, 0))
    out.blit(sr.draw(eyes_, PORTRAIT, PORTRAIT), 0, 0)
    out.blit(sr.draw(brows_, PORTRAIT, PORTRAIT), 0, 0)
    out.blit(sr.draw([moved(part, 1.0, 0.0, 1.1) for part in crab(*CRAB[sits])], PORTRAIT, PORTRAIT), 0, 0)
    return out


def portrait() -> Canvas:
    """Its intro portrait (three 96x96 frames, BossIntro): its parasol pulled down over its eyes, thrown back
    and furious, and the eyes that light in the dark."""
    size = PORTRAIT * sr.DETAIL
    rest = (48.0, 72.0)
    sheet = Canvas(size * 3, size)
    sheet.blit(_portrait(rest, WARY, 0, Canopy(dyes=DYES, long=66.0, high=0.55, grown=0.45), 0), 0, 0)
    sheet.blit(_portrait((48.0, 76.0), ANGRY, 3, Canopy(dyes=DYES, ribs=(1.55, 0.95), long=62.0, high=0.3, grown=0.45), 2), size, 0)
    lit = sr.draw(_looks(rest, WARY, 0, (0, 0))[0], PORTRAIT, PORTRAIT, outline=False)
    glow = {PALETTE["Bone"][2]: PALETTE["Spark"][2], PALETTE["Bone"][0]: PALETTE["Spark"][1]}
    brows_ = sr.draw(_looks(rest, WARY, 0, (0, 0))[1], PORTRAIT, PORTRAIT)
    for y in range(size):
        for x in range(size):
            if brows_.pixels[y][x] is None and lit.pixels[y][x] in glow:
                sheet.pixels[y][x + size * 2] = glow[lit.pixels[y][x]]
    return sheet


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {
        CASTAWAY / "pole@2x.png": lambda: sr.draw(pole(), *POLE_SIZE),
        CASTAWAY / "canopy@2x.png": canopy,
        CASTAWAY / "crab@2x.png": lambda: sr.strip([crab(*held) for held in CRAB], *CRAB_SIZE),
        CASTAWAY / "tag@2x.png": lambda: sr.draw(tag(), *TAG_SIZE),
        CASTAWAY / "towel@2x.png": lambda: sr.draw(towel(), *TOWEL_SIZE),
        CASTAWAY / "eyes@2x.png": eyes,
        CASTAWAY / "brows@2x.png": brows,
        CASTAWAY / "portrait@2x.png": portrait,
    }
    return {path: functools.cache(draw) for path, draw in drawn.items()}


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
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/castaway_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
