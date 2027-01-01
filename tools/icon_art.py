#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The card, sigil, relic and reaction icons drawn at 2x detail from their own shapes (ART2; the owner, 2026-11-26:
real new detail, hand-drawn per sprite, never a 2x upscale).

Each icon below is its parts in world units on its 1x icon's 16 x 16 grid (so it keeps its idea and
its silhouette), drawn by tools/sprite_rules.py at 32 x 32 art pixels as `icon@2x.svg`: lit from the
top-left in three shades a material, with its material's surface, seams between its parts and a
one-art-pixel outline. The 1x `icon.svg` stays beside it for the HUD's small cells (`IconDetail`).

    tools/icon_art.py           # writes every icon
    tools/icon_art.py --check   # fails when a file differs from what the rules draw
    tools/icon_art.py fire bolt # only these (a card's, a sigil's or a relic's folder name, a reaction's id)

A reaction's icon (the codex's Reactions page, content/spells/README.md, "Reactions") is drawn the same
way, at 2x only, as `content/spells/reactions/<id>@2x.svg`: the two elements that meet in it, in their
icons' materials.
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, Part, ball, box, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
SIZE = 16
SPELLS = ROOT / "content/spells"
SIGILS = ROOT / "content/sigils"
RELICS = ROOT / "content/relics"
REACTIONS = ROOT / "content/spells/reactions"
VFX = ROOT / "art/vfx"


def _star(c: tuple[float, float], outer: float, inner: float, points: int, turn: float = 0.0) -> list[tuple[float, float]]:
    out = []
    for i in range(points * 2):
        r = outer if i % 2 == 0 else inner
        a = turn + math.pi * i / points
        out.append((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r))
    return out


def _bolt(ox: float = 0.0, oy: float = 0.0, s: float = 1.0) -> list[tuple[float, float]]:
    """A lightning bolt's zigzag, top right to bottom left."""
    pts = [(9.6, 0.8), (3.4, 9.0), (7.4, 9.0), (5.0, 15.2), (12.8, 6.2), (8.8, 6.2), (12.6, 0.8)]
    return [(ox + 8.0 + (x - 8.0) * s, oy + 8.0 + (y - 8.0) * s) for x, y in pts]


# --- carriers -------------------------------------------------------------------------------------


def atom() -> list[Part]:
    """A tiny bright speck flying up and right, a thin trail of sparks behind it."""
    return [
        rod((2.4, 11.6), (5.0, 10.2), 0.4, material="Spark", seam=False),
        rod((6.0, 9.6), (9.2, 7.8), 0.45, material="Spark", seam=False),
        ball((11.6, 6.6), 2.0, 2.0, material="Spark", glint=True),
    ]


def beam() -> list[Part]:
    """A beam across: a gold band with a white-hot core and flared ends."""
    return [
        poly([(0.8, 6.0), (3.0, 7.0), (13.0, 7.0), (15.2, 6.0), (15.2, 10.0), (13.0, 9.0), (3.0, 9.0), (0.8, 10.0)], bevel=0.7, material="Spark"),
        box(2.6, 7.6, 13.4, 8.4, bevel=0.2, material="Bone", colour=sr.PALETTE["Bone"][2], seam=False),
    ]


def black_hole() -> list[Part]:
    """A dark disc with a rim of light, three spiral arms of motes dragged in toward it (as in play,
    gameplay/feel/hole_looks.gd): white-hot where they reach the rim, smaller and sparser further out,
    each arm's tip trailing."""
    motes: list[Part] = []
    # Each arm's motes from the rim out: how far out, how far its tip trails round, how big.
    steps = ((5.4, 0.0, 0.6), (5.8, 0.4, 0.5), (6.2, 0.75, 0.45), (6.6, 1.05, 0.42), (7.0, 1.3, 0.4))
    for k in range(3):
        turn = 2.0 * math.pi * k / 3.0 - 1.2
        for n, (out, trail, size) in enumerate(steps):
            a = turn + trail
            at = (8.0 + math.cos(a) * out, 8.0 + math.sin(a) * out)
            motes.append(ball(at, size, size, material="Spark" if n == 0 else "Void", seam=False))
    return motes + [
        ring((8.0, 8.0), 4.8, 3.2, material="Void"),
        ball((8.0, 8.0), 3.4, 3.4, colour=OUTLINE),
        ball((6.6, 6.6), 0.5, 0.5, material="Spark", glint=True),
    ]


def bolt() -> list[Part]:
    """A comet flying right: a pale tail tapering behind a gold-tipped head."""
    return [
        poly([(1.0, 7.0), (9.0, 5.6), (9.0, 10.4), (1.0, 9.0)], bevel=0.8, material="Bone", surface="streak"),
        ball((11.0, 8.0), 3.2, 2.6, material="Bone", glint=True),
        poly([(12.4, 6.2), (15.2, 8.0), (12.4, 9.8)], bevel=0.5, material="Spark", seam=True),
    ]


def claws() -> list[Part]:
    """A staff split at its head into three bone talons, splayed up and right, the three rake marks
    they tore traced in light beside them, each a little further out."""
    marks = [rod((8.4 + 1.9 * i, 1.0 + 0.2 * i), (14.8, 7.4 - 1.9 * i + 0.2 * i), 0.4, material="Spark", seam=False) for i in range(3)]
    head = (7.0, 9.0)
    talons = []
    for turn in (-0.55, 0.0, 0.55):
        a = -math.pi / 4.0 + turn
        root = (head[0] + 0.6 * math.cos(a), head[1] + 0.6 * math.sin(a))
        mid = (head[0] + 2.8 * math.cos(a + 0.15 * turn), head[1] + 2.8 * math.sin(a + 0.15 * turn))
        point = (head[0] + 4.6 * math.cos(a - 0.35 * turn), head[1] + 4.6 * math.sin(a - 0.35 * turn))
        side = (math.cos(a + math.pi / 2.0) * 0.8, math.sin(a + math.pi / 2.0) * 0.8)
        talons.append(poly([(root[0] + side[0], root[1] + side[1]), (mid[0] + side[0] * 0.6, mid[1] + side[1] * 0.6), point,
                            (mid[0] - side[0] * 0.6, mid[1] - side[1] * 0.6), (root[0] - side[0], root[1] - side[1])], bevel=0.3, material="Bone", glint=turn == 0.0))
    return [
        *marks,
        rod((1.8, 14.2), head, 0.85, material="Wood", surface="grain"),
        rod((6.2, 9.8), (7.4, 8.6), 1.15, material="Spark", seam=True),
        *talons,
    ]


def dash() -> list[Part]:
    """An arrow leaping right with speed lines behind it."""
    return [
        box(1.0, 5.4, 4.6, 6.4, bevel=0.3, material="Stone", seam=False),
        box(0.6, 9.6, 4.6, 10.6, bevel=0.3, material="Stone", seam=False),
        poly([(5.2, 5.6), (9.2, 5.6), (9.2, 3.0), (15.0, 8.0), (9.2, 13.0), (9.2, 10.4), (5.2, 10.4)], bevel=0.8, material="Bone"),
    ]


def field() -> list[Part]:
    """A trembling ring on the floor, seen at a slant, shots caught in it."""
    return [
        ring((8.0, 8.4), 6.8, 5.2, material="Ice"),
        ball((6.6, 7.6), 1.2, 1.2, material="Spark", glint=True),
        ball((9.8, 9.6), 1.0, 1.0, material="Spark", glint=True),
    ]


def chakram() -> list[Part]:
    """A headless staff low and left, its head thrown as a toothed steel ring up and right, the curve of
    its flight traced in sparks behind it."""
    return [
        ball((4.4, 7.0), 0.7, 0.7, material="Spark"),
        ball((6.0, 4.6), 0.85, 0.85, material="Spark"),
        ball((8.0, 2.6), 0.6, 0.6, material="Spark"),
        rod((1.4, 14.6), (5.4, 10.6), 0.85, material="Wood", surface="grain"),
        rod((5.0, 11.0), (6.1, 9.9), 1.1, material="Spark", seam=True),
        poly(_star((11.4, 6.4), 4.3, 2.9, 7, 0.2), bevel=0.2, material="Bone"),
        ring((11.4, 6.4), 3.2, 1.5, material="Bone", glint=True),
        ring((11.4, 6.4), 1.9, 1.1, material="Spark"),
    ]


def flail() -> list[Part]:
    """A spiked ball on a chain come down from over its staff, the arc of its way overhead traced in light behind it,
    and sparks where it strikes the floor."""
    turn = [math.pi * (1.06 + 0.1 * i) for i in range(9)]
    outer = [(7.0 + 6.0 * math.cos(a), 8.6 + 7.0 * math.sin(a)) for a in turn]
    # (Thin where it began, as wide as a trail by the ball.)
    inner = [(7.0 + (5.9 - 0.2 * i) * math.cos(a), 8.6 + (6.9 - 0.2 * i) * math.sin(a)) for i, a in enumerate(turn)][::-1]
    links = [ring((5.6 + 1.45 * i, 11.3 - 0.15 * i), 0.95, 0.35, material="Bone") for i in range(3)]
    return [
        poly(outer + inner, bevel=0.4, material="Spark", seam=False),
        rod((1.4, 14.4), (4.0, 11.9), 0.85, material="Wood", surface="grain"),
        rod((3.8, 12.1), (4.9, 11.1), 1.1, material="Spark", seam=True),
        *links,
        rod((7.2, 14.6), (8.6, 13.8), 0.45, material="Spark", seam=False),
        rod((14.9, 14.9), (14.2, 14.3), 0.45, material="Spark", seam=False),
        poly(_star((11.3, 10.6), 4.2, 2.0, 6, 0.25), bevel=0.4, material="Bone"),
        ball((11.3, 10.6), 2.5, 2.5, material="Stone", glint=True),
    ]


def hammer() -> list[Part]:
    """A war hammer leaning into its blow: a heavy stone head across the top, bound in light where the
    haft goes in, the haft running down to its pommel, and sparks thrown off the face that strikes."""

    def block(c: tuple[float, float], half_long: float, half_thick: float) -> list[tuple[float, float]]:
        # A block lying across the haft: long from lower left to upper right, the haft's way thick.
        along, across = (math.sqrt(0.5), -math.sqrt(0.5)), (math.sqrt(0.5), math.sqrt(0.5))
        return [
            (c[0] + along[0] * u * half_long + across[0] * v * half_thick, c[1] + along[1] * u * half_long + across[1] * v * half_thick)
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))
        ]

    head = (6.0, 6.0)
    return [
        rod((13.4, 13.4), (6.4, 6.4), 1.0, material="Wood", surface="grain"),
        ball((13.6, 13.6), 1.3, 1.3, material="Stone"),
        poly(block(head, 5.4, 2.6), bevel=1.0, material="Stone", glint=True),
        poly(block(head, 0.9, 2.8), bevel=0.3, material="Spark", seam=True),
        rod((2.0, 13.2), (1.7, 11.4), 0.45, material="Spark", seam=False),
        rod((3.8, 14.1), (5.4, 13.3), 0.45, material="Spark", seam=False),
    ]


def javelin() -> list[Part]:
    """A spear thrust up and right, its leaf blade on a bound collar, the rush of the lunge behind it."""
    return [
        rod((1.6, 9.4), (4.2, 6.8), 0.35, material="Spark", seam=False),
        rod((5.6, 14.4), (8.2, 11.8), 0.35, material="Spark", seam=False),
        rod((1.9, 14.1), (9.6, 6.4), 0.8, material="Wood", surface="grain"),
        rod((8.8, 7.2), (10.2, 5.8), 1.25, material="Spark", seam=True),
        poly([(9.5, 5.1), (10.0, 3.3), (15.0, 1.0), (12.7, 6.0), (10.9, 6.5)], bevel=0.5, material="Bone", glint=True),
    ]


def whip() -> list[Part]:
    """A handle low and left, its lash snaking out in an S to a bright crack at its end."""
    p0, p1, p2, p3 = (5.0, 11.0), (14.2, 13.4), (3.0, 2.8), (11.8, 3.6)
    lash = []
    for i in range(13):
        t = i / 12.0
        u = 1.0 - t
        lash.append((u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
                     u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]))
    parts: list[Part] = []
    for n, (a, b) in enumerate(zip(lash, lash[1:])):
        parts.append(rod(a, b, 0.5 if n < 5 else 0.38, material="Wood", seam=False))
    parts += [
        rod((1.4, 14.6), (5.2, 10.8), 1.0, material="Wood", surface="grain"),
        ball((1.6, 14.4), 1.1, 1.1, material="Stone"),
        poly(_star((13.0, 3.2), 2.3, 0.7, 4, 0.0), bevel=0.3, material="Spark", glint=True),
        rod((10.0, 1.4), (10.8, 2.0), 0.3, material="Spark", seam=False),
        rod((14.4, 5.6), (14.0, 6.4), 0.3, material="Spark", seam=False),
    ]
    return parts


def leap() -> list[Part]:
    """A figure at the top of its jump over a cracked floor, the arc it flies marked in light."""
    arc = [(2.2 + 11.6 * i / 8.0, 12.2 - 9.4 * math.sin(math.pi * i / 8.0)) for i in range(9)]
    inner = [(x, y + 1.3) for x, y in arc][::-1]
    return [
        box(1.0, 13.4, 15.0, 15.0, bevel=0.5, material="Stone", surface="speckle"),
        poly(arc + inner, bevel=0.4, material="Spark", seam=False),
        ball((8.0, 3.6), 2.6, 2.6, material="Bone", glint=True),
        rod((12.2, 12.6), (14.6, 10.8), 0.45, material="Spark", seam=False),
        rod((11.4, 12.8), (11.0, 10.4), 0.45, material="Spark", seam=False),
    ]


def burrow() -> list[Part]:
    """A staff driven head first into broken floor, earth heaped round the hole and clods thrown up."""
    return [
        box(0.8, 11.2, 15.2, 15.2, bevel=0.5, material="Stone", surface="speckle"),
        ball((8.0, 12.4), 4.4, 1.7, colour=OUTLINE),
        rod((8.0, 2.6), (8.0, 11.6), 1.0, material="Wood", surface="grain"),
        ball((8.0, 2.8), 1.7, 1.4, material="Spark", glint=True),
        poly([(2.0, 12.6), (4.2, 9.4), (6.2, 10.6), (7.2, 13.6), (3.4, 14.2)], bevel=0.7, material="Wood"),
        poly([(14.0, 12.6), (11.8, 9.4), (9.8, 10.6), (8.8, 13.6), (12.6, 14.2)], bevel=0.7, material="Wood"),
        ball((3.0, 6.6), 1.2, 1.1, material="Wood"),
        ball((12.9, 5.6), 1.4, 1.2, material="Wood"),
        ball((11.4, 8.0), 0.8, 0.7, material="Wood"),
    ]


def lob() -> list[Part]:
    """A ball thrown high over a wall, the arc it flies marked in light, coming down on a ring on the floor."""

    def at(t: float) -> tuple[float, float]:
        return (1.6 + 11.6 * t, 12.4 - 11.2 * 4.0 * t * (1.0 - t))

    arc = [at(0.74 * i / 10.0) for i in range(11)]
    inner = [(x, y + 1.1) for x, y in arc][::-1]
    return [
        box(1.0, 13.6, 15.0, 15.0, bevel=0.5, material="Stone", surface="speckle"),
        box(5.6, 6.6, 8.6, 13.6, bevel=0.5, material="Stone", surface="speckle"),
        ring((12.6, 12.8), 2.4, 1.5, material="Spark", seam=False),
        poly(arc + inner, bevel=0.4, material="Spark", seam=False),
        ball(at(0.83), 2.3, 2.3, material="Bone", glint=True),
    ]


def thunderbolt() -> list[Part]:
    """A bolt of lightning coming down from a dark cloud onto a ring on the floor, a fork off its side."""
    bolt = [(9.2, 4.6), (5.6, 9.4), (8.2, 9.4), (6.4, 13.0), (7.6, 13.0), (11.6, 7.8), (9.0, 7.8), (10.8, 4.6)]
    return [
        box(1.0, 13.6, 15.0, 15.0, bevel=0.5, material="Stone", surface="speckle"),
        ring((7.0, 12.6), 2.4, 1.4, material="Spark", seam=False),
        ball((5.2, 3.6), 3.4, 2.2, material="Stone", seam=False),
        ball((10.4, 3.4), 4.0, 2.2, material="Stone"),
        poly(bolt, bevel=0.5, material="Arc", glint=True),
        rod((6.6, 9.6), (3.6, 11.4), 0.4, material="Arc", seam=False),
    ]


def bell() -> list[Part]:
    """An iron bell with a belt of lit runes standing on the floor, two rings of its sound going out from it."""
    iron = dict(material="Stone", raised=True)
    body = [(5.6, 4.8), (6.6, 3.7), (9.4, 3.7), (10.4, 4.8), (11.0, 9.4), (12.8, 12.4), (12.8, 13.6), (3.2, 13.6), (3.2, 12.4), (5.0, 9.4)]
    return [
        ring((8.0, 8.0), 6.9, 6.1, material="Ice", seam=False), ring((8.0, 8.4), 5.4, 4.7, material="Ice", seam=False),
        ring((8.0, 2.7), 1.6, 0.7, **iron),
        poly(body, bevel=1.2, glint=True, **iron),
        box(5.6, 6.0, 6.6, 8.6, bevel=0.1, material="Ice", seam=False), box(7.5, 6.0, 8.5, 8.6, bevel=0.1, material="Ice", seam=False),
        box(9.4, 6.0, 10.4, 8.6, bevel=0.1, material="Ice", seam=False),
        box(2.8, 12.4, 13.2, 14.4, bevel=0.6, corner=0.6, **iron),
    ]


def rocket() -> list[Part]:
    """A rocket flying up and right on a flame, its fins at its back, puffs of smoke behind it."""
    d = (math.sqrt(0.5), -math.sqrt(0.5))
    n = (-d[1], d[0])

    def at(along: float, across: float) -> tuple[float, float]:
        return (7.0 + d[0] * along + n[0] * across, 9.0 + d[1] * along + n[1] * across)

    return [
        ball((2.4, 13.6), 1.7, 1.5, material="Stone", seam=False),
        ball((4.6, 13.9), 1.2, 1.1, material="Stone", seam=False),
        ball((2.2, 11.2), 1.1, 1.0, material="Stone", seam=False),
        poly([at(-1.6, -1.1), at(-5.2, 0.0), at(-1.6, 1.1)], bevel=0.3, material="Fire", seam=False),
        poly([at(-1.2, -1.4), at(1.4, -1.4), at(-0.6, -3.6), at(-2.0, -3.6)], bevel=0.3, material="Fire"),
        poly([at(-1.2, 1.4), at(1.4, 1.4), at(-0.6, 3.6), at(-2.0, 3.6)], bevel=0.3, material="Fire"),
        rod(at(-1.4, 0.0), at(5.4, 0.0), 1.6, material="Bone", surface="grain"),
        poly([at(5.0, -1.7), at(8.8, 0.0), at(5.0, 1.7)], bevel=0.4, material="Fire", glint=True),
    ]


def saw() -> list[Part]:
    """A toothed saw disc rolling right along a wall's foot, sparks thrown back where it grinds."""
    c = (9.4, 7.4)
    teeth = []
    for i in range(8):
        a = 0.3 + math.tau * i / 8.0
        teeth += [(c[0] + math.cos(a) * 4.5, c[1] + math.sin(a) * 4.5),
                  (c[0] + math.cos(a + 0.62) * 6.4, c[1] + math.sin(a + 0.62) * 6.4)]
    return [
        box(1.0, 13.6, 15.0, 15.0, bevel=0.5, material="Stone", surface="speckle"),
        rod((1.4, 12.8), (4.8, 12.0), 0.45, material="Spark", seam=False),
        rod((1.8, 10.0), (4.6, 10.8), 0.4, material="Spark", seam=False),
        rod((3.0, 7.6), (4.8, 9.2), 0.35, material="Spark", seam=False),
        poly(teeth, bevel=0.4, material="Bone"),
        ring(c, 3.4, 2.0, material="Stone", seam=False),
        ball(c, 1.5, 1.5, material="Fire", glint=True),
    ]
def wisps() -> list[Part]:
    """A loose swirl of little glowing wisps curling out from a bright middle, a curl of light behind them."""

    def at(t: float) -> tuple[float, float]:
        a = 0.4 + 5.2 * t
        r = 1.2 + 5.6 * t
        return (8.0 + math.cos(a) * r, 8.0 + math.sin(a) * r)

    def out(t: float, d: float) -> tuple[float, float]:
        x, y = at(t)
        return (x + (x - 8.0) / max(math.hypot(x - 8.0, y - 8.0), 0.1) * d, y + (y - 8.0) / max(math.hypot(x - 8.0, y - 8.0), 0.1) * d)

    ts = [0.05 + 0.85 * i / 14.0 for i in range(15)]
    curl = [out(t, -0.6) for t in ts] + [out(t, 0.6) for t in ts][::-1]
    motes = [(0.3, 1.1, "Bone"), (0.55, 1.4, "Spark"), (0.78, 1.7, "Bone"), (0.97, 2.1, "Spark")]
    return [poly(curl, bevel=0.3, material="Spark", seam=False)] + [
        ball(at(t), r, r, material=m, glint=(i == len(motes) - 1)) for i, (t, r, m) in enumerate(motes)
    ] + [ball((8.0, 8.0), 1.6, 1.6, material="Bone", glint=True)]


def pool() -> list[Part]:
    """A puddle of light on the floor, its rim lifted, a ripple in it."""
    return [
        ball((8.0, 9.0), 7.2, 3.8, lean=0.5, material="Ice", surface="streak"),
        ring((8.0, 9.0), 3.6, 2.6, material="Ice", seam=False),
    ]


def portal() -> list[Part]:
    """Two rings, one each end, linked by a line of light."""
    return [
        rod((5.2, 10.8), (10.8, 5.2), 0.5, material="Void", seam=False),
        ring((4.4, 11.6), 3.4, 1.8, material="Void"),
        ring((11.6, 4.4), 3.4, 1.8, material="Void"),
    ]


def pulse() -> list[Part]:
    """A gold ring going out from a bright middle."""
    return [
        ring((8.0, 8.0), 7.0, 5.0, material="Spark"),
        box(6.4, 6.4, 9.6, 9.6, bevel=0.6, corner=0.6, material="Bone", glint=True),
    ]


def rune() -> list[Part]:
    """A gold rune stone, a diamond with a mark cut in it."""
    return [
        poly([(8.0, 0.8), (15.2, 8.0), (8.0, 15.2), (0.8, 8.0)], bevel=1.2, material="Spark", glint=True),
        poly([(8.0, 5.0), (11.0, 8.0), (8.0, 11.0), (5.0, 8.0)], bevel=0.5, material="Spark", colour=sr.PALETTE["Spark"][0]),
    ]


def scythe() -> list[Part]:
    """A staff spun full round, a crescent blade grown on its head, the ring of its spin round it."""
    turns = [-1.3 - i * 0.25 for i in range(21)]
    spin = [(8.0 + 7.2 * math.cos(t), 8.0 + 7.2 * math.sin(t)) for t in turns]
    inner = [(8.0 + (6.4 - 0.6 * i / 20.0) * math.cos(t), 8.0 + (6.4 - 0.6 * i / 20.0) * math.sin(t)) for i, t in enumerate(turns)][::-1]
    head = (9.6, 6.4)
    d = (math.sqrt(0.5), -math.sqrt(0.5))
    a = (math.sqrt(0.5), math.sqrt(0.5))

    def at(back: float, radius: float, turn: float) -> tuple[float, float]:
        along = -back + radius * math.cos(turn)
        across = radius * math.sin(turn)
        return (head[0] + d[0] * along + a[0] * across, head[1] + d[1] * along + a[1] * across)

    outer = [at(0.8, 3.6, -2.1 + 4.2 * i / 12.0) for i in range(13)]
    hollow = [at(1.7, 3.1, 2.3 - 4.6 * i / 12.0) for i in range(13)]
    return [
        poly(spin + inner, bevel=0.5, material="Spark", seam=False),
        rod((3.8, 12.2), head, 0.85, material="Wood", surface="grain"),
        rod((8.8, 7.2), (9.8, 6.2), 1.1, material="Spark", seam=True),
        poly(outer + hollow, bevel=0.5, material="Bone", glint=True),
    ]


def spray() -> list[Part]:
    """A fan of droplets thrown up and right from a nozzle."""
    return [
        rod((2.0, 14.0), (6.0, 10.0), 1.0, material="Wood", surface="grain"),
        poly([(6.0, 10.6), (14.6, 1.6), (15.0, 6.4), (7.2, 11.6)], bevel=0.9, material="Ice", surface="streak", glint=True),
    ]


def swap() -> list[Part]:
    """Two arrows passing each other, one each way."""
    return [
        poly([(1.2, 4.0), (10.0, 4.0), (10.0, 2.0), (14.8, 5.2), (10.0, 8.4), (10.0, 6.4), (1.2, 6.4)], bevel=0.6, material="Bone"),
        poly([(14.8, 9.6), (6.0, 9.6), (6.0, 7.6), (1.2, 10.8), (6.0, 14.0), (6.0, 12.0), (14.8, 12.0)], bevel=0.6, material="Bone"),
    ]


def polymorph() -> list[Part]:
    """A sheep's face, straight on: a cap of curls, ears out to the sides, wide eyes, a curl of magic on its brow."""
    parts: list[Part] = [
        poly([(4.6, 7.4), (0.8, 7.6), (1.2, 10.2), (4.8, 9.6)], bevel=0.7, material="Night"),
        poly([(11.4, 7.4), (15.2, 7.6), (14.8, 10.2), (11.2, 9.6)], bevel=0.7, material="Night"),
    ]
    for x, y, r in ((3.6, 5.4, 2.3), (12.4, 5.4, 2.3), (5.6, 3.5, 2.3), (10.4, 3.5, 2.3), (8.0, 3.2, 2.3)):
        parts.append(ball((x, y), r, r, material="Bone"))
    parts += [
        poly([(4.4, 6.0), (11.6, 6.0), (11.8, 10.0), (10.0, 14.4), (8.0, 15.0), (6.0, 14.4), (4.2, 10.0)], bevel=1.1, material="Night"),
        ball((8.0, 5.2), 2.3, 2.0, material="Bone"),
        ball((6.2, 9.0), 1.3, 1.5, material="Bone", colour=sr.PALETTE["Bone"][2], seam=False),
        ball((9.8, 9.0), 1.3, 1.5, material="Bone", colour=sr.PALETTE["Bone"][2], seam=False),
        box(6.0, 8.6, 7.0, 9.8, bevel=0.1, colour=OUTLINE),
        box(9.0, 8.6, 10.0, 9.8, bevel=0.1, colour=OUTLINE),
        box(7.0, 13.0, 9.0, 13.6, bevel=0.1, colour=sr.PALETTE["Skin"][0]),
    ]
    return parts


def katana() -> list[Part]:
    """A katana held point-up across the cell: a wrapped grip, a round guard and a long, gently
    curved single-edged blade, two straight cuts of light flashing across behind it."""
    cuts = [[(1.0, 2.4), (8.6, 5.6), (15.2, 10.4), (7.8, 7.2)], [(8.6, 15.2), (10.8, 8.0), (11.2, 0.8), (9.0, 7.6)]]
    # The blade: from the guard to its point, its middle bending back toward its spine (up-left).
    start, end = (6.0, 10.0), (14.0, 2.2)
    length = math.hypot(end[0] - start[0], end[1] - start[1])
    dx, dy = (end[0] - start[0]) / length, (end[1] - start[1]) / length
    sx, sy = dy, -dx
    sx, sy = (-sx, -sy) if sx > 0.0 else (sx, sy)
    half, curve = 0.95, 1.6
    spine: list[tuple[float, float]] = []
    edge: list[tuple[float, float]] = []
    for i in range(7):
        t = i / 6.0
        cx = start[0] + dx * length * t + sx * curve * t * t
        cy = start[1] + dy * length * t + sy * curve * t * t
        cut = max(0.0, (t - 0.8) / 0.2)
        spine.append((cx + sx * half, cy + sy * half))
        edge.append((cx - sx * half * (1.0 - 2.0 * cut), cy - sy * half * (1.0 - 2.0 * cut)))
    return [
        *[poly(cut, bevel=0.4, material="Spark", seam=False) for cut in cuts],
        rod((1.4, 14.6), (5.0, 11.0), 1.0, material="Fire"),
        box(1.0, 14.0, 2.4, 15.4, bevel=0.3, material="Stone"),
        ball((5.6, 10.4), 1.7, 1.7, material="Stone"),
        poly(spine + edge[::-1], bevel=0.3, material="Bone", glint=True),
    ]


def teleport() -> list[Part]:
    """A tall door of void light, marks at its sides where one steps out."""
    return [
        ball((8.0, 8.0), 4.4, 6.6, material="Void", glint=True),
        ball((8.0, 8.0), 2.0, 4.0, colour=sr.PALETTE["Void"][0]),
        box(1.0, 7.4, 2.4, 8.6, bevel=0.2, material="Void", seam=False),
        box(13.6, 7.4, 15.0, 8.6, bevel=0.2, material="Void", seam=False),
    ]


def wall() -> list[Part]:
    """A stone wall of bricks, each bevelled, the joints dark."""
    parts: list[Part] = []
    for row, y in enumerate((2.0, 6.0, 10.0)):
        shift = 0.0 if row % 2 == 0 else -3.5
        x = 1.0 + shift
        while x < 15.0:
            parts.append(box(max(x, 1.0), y, min(x + 6.6, 15.0), y + 3.6, bevel=0.7, material="Stone", surface="speckle", seed=row))
            x += 7.0
    return parts


# --- elements -------------------------------------------------------------------------------------


def fire() -> list[Part]:
    """A flame: an outer tongue of fire, a hotter one inside it, a white heart at its root."""
    return [
        poly([(8.0, 0.8), (12.6, 7.0), (13.2, 11.0), (11.0, 14.6), (5.0, 14.6), (2.8, 11.0), (3.6, 7.6), (5.6, 9.0), (6.0, 5.0)], bevel=1.0, material="Fire", surface="flame"),
        poly([(8.4, 5.4), (10.8, 10.0), (9.8, 13.6), (6.2, 13.6), (5.4, 11.0), (7.0, 9.6)], bevel=0.6, material="Spark", seam=False),
        ball((8.0, 12.2), 1.4, 1.2, colour=sr.PALETTE["Bone"][2]),
    ]


def frost() -> list[Part]:
    """A cut ice crystal: a long diamond with its facets lit from the top-left."""
    return [
        poly([(8.0, 0.8), (14.4, 8.0), (8.0, 15.2), (1.6, 8.0)], bevel=1.6, material="Ice", surface="streak", glint=True),
        poly([(8.0, 3.6), (10.6, 8.0), (8.0, 12.4), (5.4, 8.0)], bevel=0.4, material="Ice", seam=False, glint=True),
    ]


def lightning() -> list[Part]:
    """A bolt of lightning, its zigzag bevelled and glinting."""
    return [poly(_bolt(), bevel=0.7, material="Arc", glint=True)]


def mend() -> list[Part]:
    """A green cross, bevelled, with a leaf at its heart."""
    return [
        box(5.6, 1.4, 10.4, 14.6, bevel=1.0, corner=0.6, material="Leaf"),
        box(1.4, 5.6, 14.6, 10.4, bevel=1.0, corner=0.6, material="Leaf", seam=False, glint=True),
    ]


def oil() -> list[Part]:
    """A dark drop of oil over the slick it makes, a small flame lit at its edge."""
    return [
        ball((8.0, 13.2), 6.8, 2.2, lean=0.5, material="Oil"),
        poly([(8.0, 1.0), (11.4, 6.8), (12.0, 9.6), (10.6, 12.2), (8.0, 12.8), (5.4, 12.2), (4.0, 9.6), (4.6, 6.8)], bevel=1.4, material="Oil", glint=True),
        poly([(13.4, 9.4), (14.6, 12.2), (13.8, 13.4), (12.4, 13.4), (12.0, 12.2)], bevel=0.4, material="Fire", surface="flame"),
    ]


def storm() -> list[Part]:
    """A gold bolt from a dark cloud."""
    return [
        poly(_bolt(0.6, 1.4, 0.82), bevel=0.6, material="Spark", glint=True),
        ball((7.4, 3.4), 5.4, 2.6, material="Stone", surface="speckle"),
    ]


def void() -> list[Part]:
    """A ring of void round a dark hollow, its rim glowing."""
    return [
        ring((8.0, 8.0), 7.0, 3.4, material="Void"),
        ball((8.0, 8.0), 3.4, 3.4, colour=sr.PALETTE["Void"][0]),
        box(5.6, 7.2, 10.4, 8.8, bevel=0.3, colour=OUTLINE),
    ]


def water() -> list[Part]:
    """A drop of water: round below, pointed above, a shine on its left."""
    return [
        poly([(8.0, 0.8), (12.4, 7.6), (13.2, 10.6), (11.4, 14.2), (8.0, 15.2), (4.6, 14.2), (2.8, 10.6), (3.6, 7.6)], bevel=1.6, material="Water", glint=True),
        rod((5.2, 9.0), (5.6, 12.0), 0.5, colour=sr.PALETTE["Water"][2], seam=False),
    ]


# --- a modifier and the sigils --------------------------------------------------------------------


def spill() -> list[Part]:
    """A splash on the floor: a crown of drops thrown up round where it landed."""
    parts: list[Part] = [ball((8.0, 12.6), 6.8, 2.4, lean=0.5, material="Ice", surface="streak")]
    for x, top in ((3.0, 7.0), (5.6, 4.6), (8.0, 3.6), (10.4, 4.6), (13.0, 7.0)):
        parts.append(rod((x, 11.6), (x, top + 1.2), 0.55, material="Ice", seam=False))
        parts.append(ball((x, top), 0.9, 0.9, material="Ice", glint=True))
    return parts


def cast_when_close() -> list[Part]:
    """A watching face in a ring: something near is seen."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Ice", surface="streak"),
        ball((8.0, 8.4), 4.6, 4.2, material="Bone", glint=True),
        ball((6.4, 7.8), 0.9, 1.2, colour=OUTLINE),
        ball((9.6, 7.8), 0.9, 1.2, colour=OUTLINE),
    ]


def cast_when_hurt() -> list[Part]:
    """A heart in a ring: when its bearer is hurt."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Void"),
        ball((6.2, 6.8), 2.4, 2.4, material="Fire", glint=True),
        ball((9.8, 6.8), 2.4, 2.4, material="Fire", seam=False),
        poly([(3.9, 7.6), (12.1, 7.6), (8.0, 12.6)], bevel=0.8, material="Fire", seam=False),
    ]


def cast_on_kill() -> list[Part]:
    """A skull in a ring: right after its bearer's kill."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Void"),
        ball((8.0, 7.2), 4.2, 3.8, material="Bone", glint=True),
        box(6.2, 9.6, 9.8, 12.2, bevel=0.4, material="Bone", seam=False),
        ball((6.5, 7.4), 1.0, 1.2, colour=OUTLINE),
        ball((9.5, 7.4), 1.0, 1.2, colour=OUTLINE),
    ]


def cast_when_still() -> list[Part]:
    """Two standing stones in a ring: while its bearer stands still."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Leaf"),
        box(4.6, 4.0, 7.0, 12.4, bevel=0.6, material="Stone", glint=True),
        box(9.0, 4.0, 11.4, 12.4, bevel=0.6, material="Stone"),
    ]


def cast_after_move() -> list[Part]:
    """An arrow out of a ring, speed lines behind it: right after its bearer's move."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Ice", surface="streak"),
        box(2.4, 5.8, 5.4, 6.8, bevel=0.3, material="Stone", seam=False),
        box(2.0, 9.2, 5.4, 10.2, bevel=0.3, material="Stone", seam=False),
        poly([(5.6, 6.4), (8.6, 6.4), (8.6, 4.0), (13.4, 8.0), (8.6, 12.0), (8.6, 9.6), (5.6, 9.6)], bevel=0.7, material="Bone", glint=True),
    ]


def cast_when_full() -> list[Part]:
    """A brimming bead of mana in a ring: while its staff's pool is full."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Stone"),
        ball((8.0, 8.0), 5.0, 5.0, material="Mana", glint=True),
        ball((8.0, 2.6), 1.0, 1.0, material="Spark", seam=False),
    ]


def cast_when_drained() -> list[Part]:
    """A hollow bead in a ring, a little mana left at its foot: while its staff's pool runs low."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Stone"),
        ball((8.0, 8.0), 5.0, 5.0, colour=sr.PALETTE["Void"][0]),
        poly([(4.4, 10.2), (11.6, 10.2), (10.0, 12.6), (6.0, 12.6)], bevel=0.6, material="Mana", seam=False),
    ]


def cast_every_beat() -> list[Part]:
    """A ring with a beat struck on it, two sparks either side: once every few seconds."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Wood", surface="streak"),
        ball((8.0, 8.0), 3.0, 3.0, material="Spark", glint=True),
        rod((3.0, 8.0), (4.4, 8.0), 0.6, material="Spark", seam=False),
        rod((11.6, 8.0), (13.0, 8.0), 0.6, material="Spark", seam=False),
        rod((8.0, 3.0), (8.0, 4.4), 0.6, material="Spark", seam=False),
        rod((8.0, 11.6), (8.0, 13.0), 0.6, material="Spark", seam=False),
    ]


def staff_souls() -> list[Part]:
    """A pale ghost with a staff's face in a ring, a small one behind it: its souls cast it."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Void"),
        ball((11.0, 6.0), 2.2, 2.2, material="Ice", seam=False),
        ball((7.4, 7.0), 3.6, 3.6, material="Bone", glint=True),
        poly([(3.8, 7.4), (11.0, 7.4), (11.0, 12.6), (9.6, 11.4), (8.2, 12.8), (6.8, 11.4), (5.2, 12.8), (3.8, 11.6)], bevel=0.5, material="Bone", seam=False),
        ball((6.2, 7.2), 0.8, 1.1, colour=OUTLINE),
        ball((8.8, 7.2), 0.8, 1.1, colour=OUTLINE),
    ]


def copycat() -> list[Part]:
    """A cat's face in a ring, its pale double peeking out behind it: it casts what another cast."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Water"),
        poly([(8.0, 6.6), (8.2, 2.4), (10.4, 4.0), (12.0, 4.0), (13.6, 2.8), (13.6, 7.6), (12.0, 10.0), (9.0, 10.0)], bevel=0.5, material="Ice"),
        poly([(2.8, 8.6), (3.0, 4.4), (5.4, 6.2), (8.0, 6.2), (10.4, 4.4), (10.6, 8.6), (9.4, 12.0), (6.7, 13.2), (4.0, 12.0)], bevel=0.8, material="Fire", glint=True),
        ball((5.0, 9.0), 0.8, 1.1, colour=OUTLINE),
        ball((8.4, 9.0), 0.8, 1.1, colour=OUTLINE),
        ball((6.7, 11.0), 0.7, 0.5, colour=OUTLINE),
    ]


def left_behind() -> list[Part]:
    """A staff standing alone in a ring, its bearer's steps leading away: it casts from where the dash began."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Ice"),
        rod((5.4, 13.2), (5.4, 6.4), 0.9, material="Wood"),
        ball((5.4, 4.6), 2.2, 2.2, material="Fire", glint=True),
        ball((9.4, 11.6), 1.1, 0.8, colour=OUTLINE),
        ball((11.4, 9.4), 1.1, 0.8, colour=OUTLINE),
        ball((13.0, 6.8), 1.0, 0.8, colour=OUTLINE),
    ]


def flying_edge() -> list[Part]:
    """A steel blade in a ring, a crescent of light flying off ahead of it: its swing's edge goes on."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Void"),
        rod((3.6, 12.4), (5.4, 10.6), 0.9, material="Wood"),
        poly([(5.0, 9.4), (8.6, 4.6), (9.0, 6.6), (6.6, 11.0)], bevel=0.6, material="Stone"),
        poly([(8.4, 2.4), (12.0, 4.2), (13.4, 8.0), (12.2, 11.4), (9.4, 13.4), (11.0, 10.4), (11.2, 7.2), (10.2, 4.6)], bevel=0.6, material="Fire", glint=True),
    ]


def last_word() -> list[Part]:
    """A speech bubble in a ring, three dark dots in it: its spell has the last word."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Void"),
        poly([(4.6, 9.4), (8.0, 9.4), (4.2, 13.6)], bevel=0.4, material="Bone", seam=False),
        ball((8.0, 7.2), 5.2, 3.8, material="Bone", glint=True),
        ball((5.4, 7.4), 0.9, 0.9, colour=OUTLINE),
        ball((8.0, 7.4), 0.9, 0.9, colour=OUTLINE),
        ball((10.6, 7.4), 0.9, 0.9, colour=OUTLINE),
    ]


def travel_light() -> list[Part]:
    """A feather in a ring: the less it carries, the harder it hits."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Leaf"),
        poly([(12.6, 2.8), (12.9, 6.2), (10.8, 9.4), (7.6, 11.0), (5.2, 10.8), (5.0, 8.4), (6.4, 5.4), (9.4, 3.4)], bevel=0.9, material="Bone", glint=True),
        rod((11.2, 4.6), (3.4, 12.8), 0.45, material="Wood", seam=False),
    ]


# --- relics ---------------------------------------------------------------------------------------


def splitting_seed() -> list[Part]:
    """A seed split open down its middle, two small sprouts leaning apart from the crack."""
    return [
        ball((5.6, 10.0), 3.6, 4.8, material="Wood", surface="grain"),
        ball((10.4, 10.0), 3.6, 4.8, material="Wood", surface="grain"),
        rod((7.0, 5.6), (4.0, 1.8), 0.7, material="Leaf", seam=False),
        rod((9.0, 5.6), (12.0, 1.8), 0.7, material="Leaf", seam=False),
        ball((3.8, 1.8), 1.3, 1.1, material="Leaf", glint=True),
        ball((12.2, 1.8), 1.3, 1.1, material="Leaf", glint=True),
    ]


def echoing_bell() -> list[Part]:
    """A small bell, its clapper below, two rings of its ring going out to one side."""
    return [
        rod((5.4, 1.4), (5.4, 3.0), 0.8, material="Stone", seam=False),
        poly([(2.0, 11.6), (3.4, 4.2), (5.4, 2.8), (7.4, 4.2), (8.8, 11.6)], bevel=0.7, material="Spark", glint=True),
        box(1.2, 11.0, 9.6, 12.6, bevel=0.5, corner=0.6, material="Spark"),
        ball((5.4, 13.8), 1.3, 1.3, material="Stone"),
        ring((8.6, 7.6), 3.8, 2.9, material="Arc"),
        ring((8.6, 7.6), 6.0, 5.1, material="Arc"),
    ]


def big_bang() -> list[Part]:
    """A dark core bursting: a white-hot ring breaking out of it, eight rays and shards flung outward."""
    rays: list[Part] = []
    for k in range(8):
        a = 2.0 * math.pi * k / 8.0 + 0.4
        inner = (8.0 + math.cos(a) * 4.6, 8.0 + math.sin(a) * 4.6)
        outer = (8.0 + math.cos(a) * 7.2, 8.0 + math.sin(a) * 7.2)
        rays.append(rod(inner, outer, 0.55 if k % 2 == 0 else 0.4, material="Spark", seam=False))
    return rays + [
        ring((8.0, 8.0), 4.6, 3.4, material="Spark"),
        ball((8.0, 8.0), 3.0, 3.0, material="Void"),
        ball((8.0, 8.0), 1.6, 1.6, colour=OUTLINE),
        ball((6.8, 6.8), 0.5, 0.5, material="Spark", glint=True),
    ]


def _ward_shield() -> Part:
    """A ward's shield: a stone kite shield, its point down."""
    return poly([(2.0, 1.4), (14.0, 1.4), (14.0, 8.4), (8.0, 15.0), (2.0, 8.4)], bevel=1.0, material="Stone", surface="streak")


def ember_ward() -> list[Part]:
    """A stone shield with a small flame on its face."""
    return [
        _ward_shield(),
        poly([(8.0, 3.4), (11.0, 7.6), (10.6, 10.4), (8.0, 12.2), (5.4, 10.4), (5.0, 7.6), (6.6, 8.4)], bevel=0.7, material="Fire", seam=False),
        ball((8.0, 10.0), 1.2, 1.0, material="Spark", glint=True),
    ]


def rime_ward() -> list[Part]:
    """A stone shield with a small ice crystal on its face."""
    return [
        _ward_shield(),
        poly([(8.0, 3.2), (11.4, 7.6), (8.0, 12.4), (4.6, 7.6)], bevel=0.8, material="Ice", seam=False, glint=True),
    ]


def spark_ward() -> list[Part]:
    """A stone shield with a small bolt of lightning on its face."""
    return [
        _ward_shield(),
        poly(_bolt(0.0, -0.4, 0.62), bevel=0.5, material="Arc", seam=False, glint=True),
    ]


def hollow_mantle() -> list[Part]:
    """A hooded mantle, hollow inside, a spark passing clean through its hollow."""
    return [
        poly([(8.0, 1.2), (12.6, 4.4), (14.2, 14.6), (1.8, 14.6), (3.4, 4.4)], bevel=0.9, material="Mana", surface="streak"),
        ball((8.0, 4.6), 1.8, 1.6, colour=sr.PALETTE["Void"][0]),
        ball((8.0, 10.8), 2.8, 2.2, colour=sr.PALETTE["Void"][0]),
        rod((5.4, 10.8), (10.6, 10.8), 0.5, material="Spark", seam=False),
        ball((11.8, 10.8), 1.2, 1.2, material="Spark", glint=True),
    ]


def glimmer_cape() -> list[Part]:
    """A small cape hung from its bone clasp, its hem gone to glimmers of light that fall away from it."""
    return [
        poly([(5.4, 2.6), (10.6, 2.6), (12.4, 6.0), (13.0, 9.4), (11.2, 8.4), (10.0, 11.0), (8.2, 8.8), (6.4, 11.4), (4.8, 8.6), (3.0, 10.0), (3.6, 6.0)], bevel=1.0, material="Mana"),
        poly([(7.0, 3.6), (9.0, 3.6), (9.2, 7.4), (7.6, 8.0)], bevel=0.4, colour=sr.PALETTE["Void"][0]),
        rod((5.4, 2.6), (10.6, 2.6), 0.9, material="Bone"),
        ball((8.0, 2.8), 1.4, 1.4, material="Spark", glint=True),
        ball((3.4, 12.6), 0.9, 0.9, material="Spark"),
        ball((8.4, 12.4), 1.1, 1.1, material="Spark", glint=True),
        ball((12.4, 11.8), 0.8, 0.8, material="Spark"),
        ball((5.8, 14.2), 0.7, 0.7, material="Spark", seam=False),
        ball((10.8, 14.2), 0.8, 0.8, material="Spark", seam=False),
    ]


def thistledown() -> list[Part]:
    """A thistle's seed adrift: its tuft of down spread like a parasol over the one small seed it carries."""
    stalk = (8.0, 9.6)
    tips = ((2.0, 5.6), (3.8, 3.2), (6.4, 2.0), (9.6, 2.0), (12.2, 3.2), (14.0, 5.6))
    parts: list[Part] = [rod(stalk, tip, 0.45, material="Bone", seam=False) for tip in tips]
    parts += [ball(tip, 1.2, 1.2, material="Bone", glint=at == 2) for at, tip in enumerate(tips)]
    parts.append(rod((8.0, 9.2), (8.0, 12.0), 0.5, material="Bone", seam=False))
    parts.append(ball((8.0, 13.0), 1.5, 2.2, material="Wood", glint=True))
    return parts


def pocket_watch() -> list[Part]:
    """A brass pocket watch, its crown and ring on top, its two hands just before twelve on a pale face."""
    face = (8.0, 9.2)
    parts: list[Part] = [
        ring((8.0, 2.6), 1.8, 0.8, material="Spark", seam=False),
        box(7.0, 3.4, 9.0, 4.6, bevel=0.5, material="Spark"),
        ball(face, 5.6, 5.6, material="Spark", glint=True),
        ball(face, 4.1, 4.1, material="Bone", colour=sr.PALETTE["Bone"][2]),
    ]
    for x, y in ((0.0, -3.2), (3.2, 0.0), (0.0, 3.2), (-3.2, 0.0)):
        parts.append(ball((face[0] + x, face[1] + y), 0.5, 0.5, colour=sr.PALETTE["Stone"][1], seam=False))
    parts.append(rod(face, (8.0, 6.5), 0.4, colour=sr.PALETTE["Stone"][0], seam=False))
    parts.append(rod(face, (6.4, 7.7), 0.45, colour=sr.PALETTE["Stone"][0], seam=False))
    parts.append(ball(face, 0.7, 0.7, colour=sr.PALETTE["Fire"][0], seam=False))
    return parts


def _goblet(cracked: bool, k: float = 1.0) -> list[Part]:
    """A crystal goblet, `k` times its icon's size; `cracked`: a crack runs down its bowl."""
    def at(*points: tuple[float, float]) -> list[tuple[float, float]]:
        return [(x * k, y * k) for x, y in points]

    parts: list[Part] = [
        ball(at((7.6, 14.0))[0], 4.0 * k, 1.2 * k, material="Ice"),
        rod(*at((7.6, 8.6), (7.6, 13.6)), 0.75 * k, material="Ice"),
        poly(at((2.8, 2.2), (12.4, 2.2), (12.0, 5.8), (9.8, 8.8), (7.6, 9.6), (5.4, 8.8), (3.2, 5.8)), bevel=1.3 * k, material="Ice", surface="streak", glint=True),
        ball(at((7.6, 2.4))[0], 4.8 * k, 1.0 * k, colour=sr.PALETTE["Ice"][2]),
    ]
    crack = at((10.0, 2.6), (8.6, 4.6), (10.0, 6.2), (8.4, 8.2)) if cracked else []
    for a, b in zip(crack, crack[1:]):
        parts.append(rod(a, b, 0.32 * k, colour=OUTLINE, seam=False))
    return parts


def singing_glass() -> list[Part]:
    """A crystal goblet that has just rung: a crack down its bowl, two shards flying off."""
    parts = _goblet(True)
    for x, y, size, turn in ((14.0, 3.0, 1.5, 0.4), (14.4, 7.4, 1.2, 2.0)):
        parts.append(poly([(x + math.cos(turn + a) * size * r, y + math.sin(turn + a) * size * r) for a, r in ((0.0, 1.0), (2.2, 0.8), (3.9, 1.1))],
                          bevel=0.3, material="Ice", seam=False))
    return parts


def trailing_hem() -> list[Part]:
    """The torn hem of a mourner's veil on its bone rod, in tatters that end short of the ground: only its shadow lies there."""
    return [
        ball((8.0, 14.4), 4.4, 0.8, colour=sr.PALETTE["Void"][0], seam=False),
        poly([(2.8, 1.8), (6.4, 1.8), (6.8, 9.4), (4.6, 11.8), (3.4, 8.2), (2.0, 9.8)], bevel=0.7, material="Ice"),
        poly([(9.6, 1.8), (13.2, 1.8), (14.0, 9.4), (12.4, 8.0), (11.4, 11.4), (9.2, 9.0)], bevel=0.7, material="Ice"),
        poly([(6.2, 1.8), (9.8, 1.8), (10.0, 9.0), (8.4, 12.6), (6.2, 8.8)], bevel=0.8, material="Ice"),
        rod((1.8, 1.9), (14.2, 1.9), 0.9, material="Bone"),
        ball((8.0, 2.1), 1.4, 1.4, material="Spark", glint=True),
    ]


def void_step() -> list[Part]:
    """A boot stepping onto the last of three stones of light laid across the dark."""
    return [
        ball((3.8, 13.4), 2.8, 1.3, material="Void"),
        ball((7.6, 10.4), 2.6, 1.2, material="Void"),
        ball((11.4, 7.6), 2.6, 1.2, material="Void", glint=True),
        poly([(7.4, 1.0), (11.0, 1.0), (11.0, 3.6), (14.6, 4.6), (14.6, 6.8), (7.4, 6.8)], bevel=0.6, material="Wood", surface="grain"),
        rod((7.6, 2.4), (10.8, 2.4), 0.4, material="Bone", seam=False),
    ]


def kindred_braid() -> list[Part]:
    """A braided cord tied in a loop, three beads strung on it."""
    return [
        ring((8.0, 8.4), 6.6, 4.6, material="Wood", surface="grain"),
        rod((3.0, 5.0), (5.4, 3.0), 0.5, material="Bone", seam=False),
        rod((10.6, 3.0), (13.0, 5.0), 0.5, material="Bone", seam=False),
        rod((5.4, 13.8), (10.6, 13.8), 0.5, material="Bone", seam=False),
        ball((2.6, 9.8), 1.6, 1.6, material="Mana", glint=True),
        ball((13.4, 9.8), 1.6, 1.6, material="Mana", glint=True),
        ball((8.0, 2.8), 1.6, 1.6, material="Mana", glint=True),
    ]


# --- modifiers ------------------------------------------------------------------------------------
# A shot is a pale bead (`_shot`) unless the card is about something else; Spark marks power.


def _shot(c: tuple[float, float], r: float = 2.0, material: str = "Bone") -> Part:
    return ball(c, r, r, material=material, glint=True)


def _arrow(points: list[tuple[float, float]], material: str = "Bone", bevel: float = 0.6) -> Part:
    return poly(points, bevel=bevel, material=material)


def barrier() -> list[Part]:
    """A ring of ice round a shot: a ward that holds."""
    return [ring((8.0, 8.0), 7.0, 5.0, material="Ice"), _shot((8.0, 8.0), 2.0)]


def bigger() -> list[Part]:
    """A great round shot, swollen, its glow a ring round it."""
    return [ball((8.0, 8.0), 7.0, 7.0, material="Spark", glint=True), ball((6.0, 6.0), 2.4, 2.4, colour=sr.PALETTE["Spark"][2], seam=False)]


def blast() -> list[Part]:
    """A round bomb with its fuse lit."""
    return [
        ball((7.4, 9.6), 5.2, 5.2, material="Stone", glint=True),
        box(6.2, 3.4, 8.6, 5.0, bevel=0.3, material="Stone"),
        rod((8.0, 3.8), (10.2, 2.6), 0.45, material="Wood"),
        ball((11.0, 2.4), 1.1, 1.1, material="Spark", glint=True),
    ]


def bounce() -> list[Part]:
    """A shot leaving a wall it struck: its path bent at the wall."""
    return [
        box(1.0, 1.0, 3.4, 15.0, bevel=0.6, material="Stone", surface="speckle"),
        rod((13.0, 14.0), (4.4, 8.4), 0.5, material="Spark", seam=False),
        rod((4.4, 8.4), (10.4, 3.4), 0.5, material="Spark", seam=False),
        _shot((12.0, 2.8), 2.2),
    ]


def chain() -> list[Part]:
    """Two oval links of a chain, one through the other, turned to the light."""
    return [
        ring((5.4, 9.6), 4.0, 2.2, material="Bone"),
        ring((10.6, 6.4), 4.0, 2.2, material="Bone", glint=True),
        rod((7.6, 11.2), (8.6, 10.6), 0.7, material="Bone", seam=True),
    ]


def charge() -> list[Part]:
    """A gold shot swelling with gathered sparks round it."""
    return [
        _shot((8.0, 9.4), 4.0, "Spark"),
        ball((3.4, 3.6), 0.9, 0.9, material="Spark", glint=True),
        ball((8.0, 1.8), 0.9, 0.9, material="Spark", glint=True),
        ball((12.6, 3.6), 0.9, 0.9, material="Spark", glint=True),
    ]


def deflect() -> list[Part]:
    """A blade turning a dark shot aside."""
    return [
        ball((5.4, 11.0), 3.4, 3.4, material="Stone", glint=True),
        rod((7.0, 9.4), (14.4, 1.6), 1.0, material="Spark", glint=True),
        rod((5.6, 6.0), (10.4, 10.8), 0.7, material="Wood", surface="grain"),
    ]


def echo() -> list[Part]:
    """A shot and its echo beside it, fainter."""
    return [box(1.6, 5.2, 7.2, 10.8, bevel=0.9, corner=1.4, material="Stone"), box(8.8, 5.2, 14.4, 10.8, bevel=0.9, corner=1.4, material="Bone", glint=True)]


def faster() -> list[Part]:
    """Two chevrons pressing right."""
    return [
        _arrow([(2.0, 3.0), (5.0, 3.0), (9.0, 8.0), (5.0, 13.0), (2.0, 13.0), (6.0, 8.0)], "Spark"),
        _arrow([(7.4, 3.0), (10.4, 3.0), (14.4, 8.0), (10.4, 13.0), (7.4, 13.0), (11.4, 8.0)], "Spark"),
    ]


def faster_casting() -> list[Part]:
    """Three chevrons pressing right, one after another, quicker still."""
    return [
        _arrow([(0.8, 2.6), (3.4, 2.6), (6.6, 8.0), (3.4, 13.4), (0.8, 13.4), (4.0, 8.0)], "Spark"),
        _arrow([(5.2, 2.6), (7.8, 2.6), (11.0, 8.0), (7.8, 13.4), (5.2, 13.4), (8.4, 8.0)], "Spark"),
        _arrow([(9.6, 2.6), (12.2, 2.6), (15.2, 8.0), (12.2, 13.4), (9.6, 13.4), (12.8, 8.0)], "Spark"),
    ]


def ghost() -> list[Part]:
    """A shot passing through a wall as if it were not there."""
    return [
        box(7.0, 1.0, 9.0, 15.0, bevel=0.4, material="Stone", surface="speckle"),
        rod((1.6, 8.0), (13.0, 8.0), 0.7, material="Ice", seam=False),
        _shot((12.6, 8.0), 2.4, "Ice"),
    ]


def growth() -> list[Part]:
    """A small shot, then a bigger one: it grows as it flies."""
    return [_shot((3.2, 8.0), 1.3, "Spark"), _shot((10.4, 8.0), 4.2, "Spark")]


def heavy() -> list[Part]:
    """An iron weight with a handle."""
    return [
        poly([(2.6, 14.6), (3.8, 6.4), (12.2, 6.4), (13.4, 14.6)], bevel=1.0, material="Stone", surface="speckle", glint=True),
        ring((8.0, 5.0), 2.8, 1.5, material="Stone"),
    ]


def hold() -> list[Part]:
    """A shot held in a cage of light, waiting."""
    return [
        ball((8.0, 8.0), 5.0, 5.6, material="Ice", glint=True),
        box(1.2, 3.0, 3.0, 13.0, bevel=0.5, material="Spark"),
        box(13.0, 3.0, 14.8, 13.0, bevel=0.5, material="Spark"),
    ]


def homing() -> list[Part]:
    """A shot curving round to its mark."""
    arc = [(8.0 + 5.4 * math.cos(a), 8.0 + 5.4 * math.sin(a)) for a in [math.pi * (0.9 + i * 0.12) for i in range(11)]]
    inner = [(8.0 + 3.8 * math.cos(a), 8.0 + 3.8 * math.sin(a)) for a in [math.pi * (0.9 + i * 0.12) for i in range(11)]][::-1]
    return [
        poly(arc + inner, bevel=0.4, material="Ice", seam=False),
        _shot((3.2, 11.2), 1.8, "Ice"),
        box(10.2, 10.2, 14.0, 14.0, bevel=0.6, material="Fire", glint=True),
    ]


def linger() -> list[Part]:
    """A shot slowing to a stop, its pauses left behind it."""
    return [
        box(1.2, 6.6, 2.6, 9.4, bevel=0.3, material="Stone"),
        box(4.0, 6.0, 5.6, 10.0, bevel=0.3, material="Stone"),
        _shot((10.6, 8.0), 4.0),
    ]


def jolt() -> list[Part]:
    """A shot striking with a jagged spark, a dazed star knocked off the hit."""
    return [
        _shot((4.6, 11.4), 3.2, "Ice"),
        poly(_star((10.2, 5.8), 5.4, 1.5, 4, -math.pi / 2 + 0.25), bevel=0.4, material="Spark", glint=True),
        poly(_star((13.4, 12.6), 2.2, 0.9, 5, -math.pi / 2), bevel=0.2, material="Fire"),
    ]


def lumber() -> list[Part]:
    """A heavy log, its end rings showing, rolling slow."""
    return [
        box(3.6, 4.6, 14.6, 11.4, bevel=1.0, corner=1.6, material="Wood", surface="board"),
        ball((3.6, 8.0), 2.4, 3.4, lean=0.6, material="Wood"),
        ring((3.6, 8.0), 1.6, 0.8, material="Wood", seam=False),
    ]


def magnet() -> list[Part]:
    """A horseshoe magnet, its ends bright."""
    arc = [(8.0 + 6.0 * math.cos(a), 8.6 - 6.0 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]]
    inner = [(8.0 + 2.8 * math.cos(a), 8.6 - 2.8 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]][::-1]
    return [
        poly(arc + [(5.2, 14.6), (2.0, 14.6)][::-1] + inner + [(10.8, 14.6), (14.0, 14.6)], bevel=0.8, material="Fire"),
        box(2.0, 12.0, 5.2, 14.6, bevel=0.4, material="Bone", seam=True),
        box(10.8, 12.0, 14.0, 14.6, bevel=0.4, material="Bone", seam=True),
    ]


def mirror() -> list[Part]:
    """A shot and its mirror image either side of a glass."""
    return [
        box(7.0, 1.0, 9.0, 15.0, bevel=0.5, material="Ice", surface="streak", glint=True),
        box(2.0, 6.2, 5.2, 9.8, bevel=0.6, corner=0.6, material="Bone"),
        box(10.8, 6.2, 14.0, 9.8, bevel=0.6, corner=0.6, material="Stone"),
    ]


def nova() -> list[Part]:
    """A ring bursting out round a bright middle."""
    return [ring((8.0, 8.0), 7.2, 5.4, material="Bone"), ring((8.0, 8.0), 3.8, 2.4, material="Stone"), _shot((8.0, 8.0), 1.4, "Spark")]


def orbit() -> list[Part]:
    """Shots circling a middle."""
    parts: list[Part] = [_shot((8.0, 8.0), 1.6, "Spark")]
    for i in range(6):
        a = math.pi * i / 3.0
        parts.append(_shot((8.0 + 5.6 * math.cos(a), 8.0 + 5.6 * math.sin(a)), 1.2))
    return parts


def overcharge() -> list[Part]:
    """A bolt of power, its spill crackling off it."""
    return [poly(_bolt(-1.0, -0.6, 0.86), bevel=0.6, material="Spark", glint=True), box(11.6, 11.6, 13.4, 13.4, bevel=0.3, material="Fire"), box(13.4, 13.4, 15.0, 15.0, bevel=0.3, material="Fire")]


def penta() -> list[Part]:
    """Five shots round a star."""
    parts: list[Part] = [poly(_star((8.0, 8.0), 3.4, 1.4, 5, -math.pi / 2), bevel=0.4, material="Void", glint=True)]
    for i in range(5):
        a = -math.pi / 2 + 2 * math.pi * i / 5
        parts.append(_shot((8.0 + 6.0 * math.cos(a), 8.0 + 6.0 * math.sin(a)), 1.4, "Void"))
    return parts


def pierce() -> list[Part]:
    """A spear head through a plate."""
    return [
        box(6.4, 2.0, 9.6, 14.0, bevel=0.7, material="Stone", surface="speckle"),
        rod((1.6, 8.0), (11.0, 8.0), 0.9, material="Bone", seam=True),
        _arrow([(10.6, 5.2), (15.2, 8.0), (10.6, 10.8)], "Bone"),
    ]


def plow() -> list[Part]:
    """A plough's blade on its pole, driven through the floor."""
    return [
        rod((1.6, 2.0), (8.0, 8.4), 0.8, material="Wood", surface="grain"),
        poly([(7.0, 6.4), (13.6, 5.0), (14.4, 12.4), (8.4, 14.2)], bevel=1.0, material="Stone", glint=True),
        box(1.0, 13.6, 7.0, 14.6, bevel=0.3, material="Stone", seam=False),
    ]


def point_blank() -> list[Part]:
    """A staff's end bursting at the touch."""
    return [
        rod((1.6, 14.4), (8.6, 7.4), 0.9, material="Wood", surface="grain"),
        poly(_star((10.6, 5.4), 4.6, 1.8, 6), bevel=0.5, material="Spark", glint=True),
    ]


def possess() -> list[Part]:
    """A spirit's face in a ring of void."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Void"),
        ball((8.0, 8.4), 4.0, 4.6, material="Void", glint=True),
        ball((6.6, 7.6), 0.8, 1.1, colour=OUTLINE),
        ball((9.4, 7.6), 0.8, 1.1, colour=OUTLINE),
    ]


def taunt() -> list[Part]:
    """A glowing lure-mark on a short stake, three arrows drawn in to it."""
    return [
        box(7.2, 9.0, 8.8, 15.2, bevel=0.4, material="Wood", surface="board"),
        ring((8.0, 6.6), 4.6, 2.8, material="Fire"),
        _shot((8.0, 6.6), 1.6, "Spark"),
        _arrow([(0.6, 2.0), (3.4, 3.0), (2.4, 3.8), (4.4, 5.6), (3.6, 6.4), (1.6, 4.6), (0.8, 5.6)], "Bone", 0.3),
        _arrow([(15.4, 2.0), (12.6, 3.0), (13.6, 3.8), (11.6, 5.6), (12.4, 6.4), (14.4, 4.6), (15.2, 5.6)], "Bone", 0.3),
        _arrow([(1.2, 13.6), (3.0, 11.4), (3.4, 12.6), (5.8, 11.8), (5.8, 13.0), (3.6, 13.8), (4.4, 14.8)], "Bone", 0.3),
    ]


def totem() -> list[Part]:
    """A carved post, its rune grooves glowing, holding a staff's bright head on top."""
    return [
        box(4.6, 6.4, 11.4, 15.4, bevel=0.9, corner=0.6, material="Wood", surface="board"),
        box(4.0, 5.2, 12.0, 7.0, bevel=0.5, material="Wood"),
        box(6.8, 9.0, 7.6, 11.0, bevel=0.1, material="Spark", seam=False),
        box(8.6, 12.2, 9.4, 14.2, bevel=0.1, material="Spark", seam=False),
        rod((8.0, 5.6), (8.0, 3.4), 0.7, material="Wood"),
        _shot((8.0, 3.4), 2.0, "Spark"),
    ]


def pull() -> list[Part]:
    """An anchor's hook, drawing things in."""
    return [
        ring((8.0, 3.0), 2.2, 1.0, material="Stone"),
        rod((8.0, 5.0), (8.0, 13.0), 0.9, material="Stone"),
        poly([(1.6, 9.6), (3.4, 9.6), (8.0, 13.2), (12.6, 9.6), (14.4, 9.6), (8.0, 15.0)], bevel=0.6, material="Stone", glint=True),
    ]


def reel() -> list[Part]:
    """A spool on its crank, its line out to a hook."""
    return [
        rod((10.6, 3.4), (10.6, 9.6), 0.4, material="Bone", seam=False),
        ring((5.6, 5.4), 3.2, 1.3, material="Wood"),
        rod((5.6, 5.4), (1.8, 9.6), 0.7, material="Stone"),
        rod((8.0, 3.4), (10.6, 3.4), 0.4, material="Bone", seam=False),
        rod((10.6, 9.6), (10.6, 12.4), 0.8, material="Stone"),
        poly([(5.8, 10.4), (7.4, 10.4), (8.2, 12.6), (11.4, 11.6), (11.4, 13.4), (8.4, 14.6), (6.4, 13.4)], bevel=0.5, material="Stone", glint=True),
    ]


def reach() -> list[Part]:
    """A long arrow, far further than a shot goes."""
    return [rod((1.6, 8.0), (11.6, 8.0), 1.0, material="Ice", seam=False), _arrow([(10.6, 4.0), (15.2, 8.0), (10.6, 12.0)], "Ice")]


def recoil() -> list[Part]:
    """A shot leaving one way, a kick back the other."""
    return [_arrow([(1.0, 8.0), (5.4, 4.0), (5.4, 6.6), (9.0, 6.6), (9.0, 9.4), (5.4, 9.4), (5.4, 12.0)], "Spark"), _shot((12.4, 8.0), 2.6, "Ice")]


def return_() -> list[Part]:
    """An arc turning back on itself: it comes home."""
    arc = [(8.0 + 6.2 * math.cos(a), 8.0 + 6.2 * math.sin(a)) for a in [math.pi * (0.75 + i * 0.15) for i in range(11)]]
    inner = [(8.0 + 4.2 * math.cos(a), 8.0 + 4.2 * math.sin(a)) for a in [math.pi * (0.75 + i * 0.15) for i in range(11)]][::-1]
    return [poly(arc + inner, bevel=0.6, material="Bone"), _arrow([(1.8, 9.0), (5.6, 13.6), (7.4, 9.6)], "Bone")]


def shield() -> list[Part]:
    """A heater shield, rimmed, its face lit."""
    return [
        poly([(2.0, 2.0), (14.0, 2.0), (14.0, 8.4), (8.0, 15.0), (2.0, 8.4)], bevel=1.2, material="Ice", glint=True),
        poly([(4.6, 4.4), (11.4, 4.4), (11.4, 8.0), (8.0, 11.8), (4.6, 8.0)], bevel=0.4, material="Ice", seam=True),
    ]


def siphon() -> list[Part]:
    """A flask drawing mana up out of a body."""
    return [
        ball((8.0, 11.2), 4.6, 3.8, material="Mana", glint=True),
        box(6.8, 4.6, 9.2, 7.6, bevel=0.4, material="Bone", surface="streak"),
        _arrow([(8.0, 0.8), (11.0, 3.8), (5.0, 3.8)], "Spark"),
    ]


def skyfall() -> list[Part]:
    """A pillar falling from above onto the floor."""
    return [
        box(1.6, 1.0, 14.4, 3.6, bevel=0.6, material="Spark"),
        box(6.4, 3.6, 9.6, 13.0, bevel=0.8, material="Spark", glint=True),
        box(3.0, 13.0, 13.0, 15.0, bevel=0.4, material="Stone", seam=False),
    ]


def second_look() -> list[Part]:
    """A shot stopped at the corner of its way, looking, its way on turned to a mark."""
    return [
        box(0.8, 10.4, 2.4, 12.0, bevel=0.3, material="Stone"),
        box(3.2, 10.4, 5.2, 12.0, bevel=0.3, material="Stone"),
        _arrow([(9.4, 9.6), (12.0, 5.6), (10.2, 4.6), (15.2, 0.8), (15.4, 7.0), (13.6, 6.2), (11.2, 10.4)], "Fire", 0.5),
        ring((8.6, 11.2), 3.9, 2.3, material="Bone"),
        _shot((8.6, 11.2), 1.5, "Ice"),
    ]


def second_chance() -> list[Part]:
    """A pale ghost getting up out of the two broken halves of a staff."""
    return [
        poly([(5.0, 14.6), (4.2, 10.6), (4.0, 5.6), (5.4, 2.4), (8.0, 1.2), (10.6, 2.4), (12.0, 5.6), (11.6, 9.6), (9.6, 12.2), (7.4, 12.6)], bevel=1.0, material="Ice", glint=True),
        ball((6.6, 5.6), 0.8, 1.2, colour=OUTLINE),
        ball((9.6, 5.6), 0.8, 1.2, colour=OUTLINE),
        rod((1.4, 11.2), (6.2, 14.4), 0.9, material="Wood"),
        rod((14.6, 11.2), (9.8, 14.4), 0.9, material="Wood"),
    ]


def outbreak() -> list[Part]:
    """A gold burst, drops of fire and frost thrown out of it to three sides."""
    c = (8.0, 8.6)
    parts: list[Part] = []
    for turn, material in ((-math.pi / 2, "Fire"), (math.pi * 0.14, "Ice"), (math.pi * 0.86, "Ice")):
        out = (c[0] + 5.6 * math.cos(turn), c[1] + 5.6 * math.sin(turn))
        parts += [rod(c, out, 0.9, 0.5, material=material, seam=False), ball(out, 2.0, 2.0, material=material, glint=True)]
    return parts + [poly(_star(c, 4.6, 2.5, 8, 0.2), bevel=0.8, material="Spark"), ball(c, 1.6, 1.6, material="Fire", glint=True)]


def snip() -> list[Part]:
    """A pair of shears closing on the last thread of a heart."""
    return [
        ring((3.4, 12.6), 2.5, 1.3, material="Fire"),
        ring((12.6, 12.6), 2.5, 1.3, material="Fire"),
        poly([(4.2, 10.6), (5.6, 10.2), (11.8, 1.0), (11.4, 0.8), (9.6, 1.6)], bevel=0.5, material="Stone"),
        poly([(11.8, 10.6), (10.4, 10.2), (4.2, 1.0), (4.6, 0.8), (6.4, 1.6)], bevel=0.5, material="Bone", glint=True),
        ball((8.0, 7.0), 0.9, 0.9, material="Spark"),
    ]


def broadside() -> list[Part]:
    """Three shots abreast, each on a straight way of its own, as far apart at its end as at its start."""
    parts: list[Part] = []
    for y in (3.0, 8.0, 13.0):
        parts += [rod((1.4, y), (10.0, y), 0.45, 0.8, material="Bone", seam=False), _shot((12.2, y), 2.1, "Spark")]
    return parts


def curl() -> list[Part]:
    """A shot's way curling in on itself, thin where it began."""
    pts = []
    for i in range(23):
        a = math.pi * (0.75 + 0.092 * i)
        r = 7.0 - 0.17 * i
        pts.append((7.6 + r * math.cos(a), 8.6 + r * math.sin(a)))
    n = len(pts) - 1
    parts = [rod(pts[i], pts[i + 1], 0.5 + 0.03 * i, 0.5 + 0.03 * (i + 1), material="Bone", seam=False) for i in range(n)]
    return parts + [_shot(pts[n], 2.3, "Spark")]


def slow() -> list[Part]:
    """A snail creeping, its shell a spiral, its trail of slime behind."""
    return [
        poly([(1.2, 14.6), (13.4, 14.6), (15.0, 12.0), (13.4, 11.4), (11.4, 12.8), (2.4, 12.8)], bevel=0.6, material="Ice"),
        rod((13.6, 11.6), (14.6, 8.6), 0.45, material="Ice", seam=False),
        ball((7.2, 8.6), 5.2, 4.8, material="Ice", surface="streak", glint=True),
        ring((7.2, 8.6), 2.6, 1.6, material="Ice", seam=False),
    ]


def sniper() -> list[Part]:
    """A sight's cross on its mark."""
    return [
        ring((8.0, 8.0), 6.8, 5.6, material="Stone"),
        box(7.4, 0.6, 8.6, 15.4, bevel=0.2, material="Stone", seam=False),
        box(0.6, 7.4, 15.4, 8.6, bevel=0.2, material="Stone", seam=False),
        ball((8.0, 8.0), 1.4, 1.4, material="Fire", glint=True),
    ]


def spiral() -> list[Part]:
    """A shot's wavy path."""
    pts = [(1.8 + i * 0.62, 8.0 - 3.0 * math.sin(i * 0.62 * 1.0)) for i in range(21)]
    return [rod(pts[i], pts[i + 1], 0.7, material="Bone", seam=False) for i in range(20)]


def _plus() -> list[Part]:
    """The plus of a card that adds shots, on the left."""
    return [box(1.4, 7.0, 7.6, 9.0, bevel=0.4, material="Spark", seam=False), box(3.5, 4.9, 5.5, 11.1, bevel=0.4, material="Spark", glint=True, seam=False)]


def plus_two() -> list[Part]:
    """A plus and a 2: two more shots."""
    return _plus() + [
        box(9.0, 2.6, 14.6, 4.4, bevel=0.3, material="Bone", seam=False),
        box(12.8, 2.6, 14.6, 8.9, bevel=0.3, material="Bone", seam=False),
        box(9.0, 7.1, 14.6, 8.9, bevel=0.3, material="Bone", seam=False),
        box(9.0, 7.1, 10.8, 13.4, bevel=0.3, material="Bone", seam=False),
        box(9.0, 11.6, 14.6, 13.4, bevel=0.3, material="Bone", glint=True, seam=False),
    ]


def plus_three() -> list[Part]:
    """A plus and a 3: three more shots."""
    return _plus() + [
        box(9.0, 2.6, 14.6, 4.4, bevel=0.3, material="Bone", seam=False),
        box(10.0, 7.1, 14.6, 8.9, bevel=0.3, material="Bone", seam=False),
        box(9.0, 11.6, 14.6, 13.4, bevel=0.3, material="Bone", seam=False),
        box(12.8, 2.6, 14.6, 13.4, bevel=0.3, material="Bone", glint=True, seam=False),
    ]


def sticky() -> list[Part]:
    """A shot stuck to a wall, the wall's face round it."""
    return [
        box(9.4, 1.0, 14.6, 15.0, bevel=0.8, material="Stone", surface="speckle"),
        box(2.0, 6.0, 9.6, 10.0, bevel=0.6, corner=0.8, material="Bone", glint=True),
    ]


def zap() -> list[Part]:
    """A small arc of lightning, crackling."""
    return [poly(_bolt(0.0, 0.0, 0.92), bevel=0.6, material="Arc", glint=True), box(12.6, 11.4, 14.0, 12.8, bevel=0.2, material="Arc")]


def fence() -> list[Part]:
    """A picket fence: three pale stakes on two glowing rails, of no element."""
    parts = [box(0.8, 6.0, 15.2, 7.3, bevel=0.3, material="Spark"), box(0.8, 10.6, 15.2, 11.9, bevel=0.3, material="Spark")]
    for x in (3.2, 8.0, 12.8):
        parts.append(poly([(x - 1.4, 4.2), (x, 1.4), (x + 1.4, 4.2), (x + 1.4, 14.6), (x - 1.4, 14.6)], bevel=0.5, material="Bone", glint=x == 3.2))
    return parts


# --- multicasts -----------------------------------------------------------------------------------


def burst() -> list[Part]:
    """Three shots in a row, cast at once."""
    return [_shot((3.0, 8.0), 1.8), _shot((8.0, 8.0), 1.8), _shot((13.0, 8.0), 1.8)]


def double() -> list[Part]:
    """Two shots side by side, flying down."""
    return [
        rod((4.6, 1.6), (4.6, 10.0), 0.9, material="Bone", seam=False), _arrow([(2.4, 10.0), (6.8, 10.0), (4.6, 14.8)], "Bone"),
        rod((11.4, 1.6), (11.4, 10.0), 0.9, material="Bone", seam=False), _arrow([(9.2, 10.0), (13.6, 10.0), (11.4, 14.8)], "Bone"),
    ]


def triple() -> list[Part]:
    """Three shots side by side."""
    parts: list[Part] = []
    for x in (3.0, 8.0, 13.0):
        parts.append(rod((x, 1.6), (x, 11.0), 0.8, material="Bone", seam=False))
        parts.append(_arrow([(x - 1.8, 11.0), (x + 1.8, 11.0), (x, 14.8)], "Bone"))
    return parts


# --- copies: cards that stand for other cards ------------------------------------------------------


def encore() -> list[Part]:
    """A row of shots, the last one big, an arrow bending from it back over the row to where it is cast again."""
    parts: list[Part] = [_shot((2.6, 12.0), 1.5, "Stone"), _shot((6.6, 12.0), 1.5, "Stone"), _shot((12.2, 11.4), 3.2, "Spark")]
    way = [(12.4, 6.6), (11.2, 4.2), (8.6, 2.8), (6.0, 3.2), (4.2, 5.0)]
    for a, b in zip(way, way[1:]):
        parts.append(rod(a, b, 0.9, material="Bone", seam=False))
    parts.append(_arrow([(1.0, 4.8), (6.4, 5.8), (2.8, 9.4)], "Bone", 0.4))
    return parts


def likewise() -> list[Part]:
    """A card and, in front of it, the same card again."""
    parts: list[Part] = []
    for x, y, lit in ((0.8, 0.8, False), (6.0, 4.0, True)):
        parts.append(box(x, y, x + 9.0, y + 11.2, bevel=0.6, corner=0.8, material="Bone", glint=lit))
        parts.append(poly([(x + 4.5, y + 2.4), (x + 7.0, y + 5.6), (x + 4.5, y + 8.8), (x + 2.0, y + 5.6)], bevel=0.6, material="Spark" if lit else "Stone", seam=True))
    return parts


# --- triggers: a shot (white) and the moment it fires on ------------------------------------------


def on_any_cast() -> list[Part]:
    """A spark among shots in every way: any cast."""
    parts: list[Part] = [_shot((8.0, 8.0), 2.0, "Spark")]
    for i in range(8):
        a = math.pi * i / 4.0
        parts.append(_shot((8.0 + 5.8 * math.cos(a), 8.0 + 5.8 * math.sin(a)), 0.9, "Spark"))
    return parts


def on_block() -> list[Part]:
    """A shot meeting a raised shield."""
    return [
        _shot((3.4, 8.0), 2.2),
        poly([(8.2, 2.0), (15.0, 2.0), (15.0, 8.6), (11.6, 14.6), (8.2, 8.6)], bevel=1.0, material="Stone", glint=True),
        poly([(10.2, 4.0), (13.0, 4.0), (13.0, 8.0), (11.6, 11.0), (10.2, 8.0)], bevel=0.3, material="Stone", seam=True),
    ]


def on_cast() -> list[Part]:
    """A shot leaving the staff."""
    return [box(10.2, 5.0, 15.0, 11.0, bevel=0.6, material="Wood", surface="grain"), ball((5.6, 8.0), 4.0, 3.6, material="Bone", glint=True)]


def on_expire() -> list[Part]:
    """A shot at the end of its way, a box drawn round where it stops."""
    return [_shot((3.6, 8.0), 1.4), box(8.2, 4.4, 15.0, 11.6, bevel=0.8, material="Bone"), box(10.2, 6.4, 13.0, 9.6, bevel=0.3, colour=OUTLINE)]


def on_hit() -> list[Part]:
    """A shot striking its mark: a burst where it lands."""
    return [
        rod((1.6, 8.0), (5.6, 8.0), 0.9, material="Bone", seam=False),
        _shot((6.4, 8.0), 2.2),
        poly(_star((11.6, 8.0), 4.0, 1.4, 4, -math.pi / 2), bevel=0.5, material="Spark", glint=True),
    ]


def on_hurt() -> list[Part]:
    """A heart: when its bearer is hurt."""
    return [
        ball((5.2, 6.4), 3.6, 3.6, material="Fire", glint=True),
        ball((10.8, 6.4), 3.6, 3.6, material="Fire", seam=False),
        poly([(1.6, 7.4), (14.4, 7.4), (8.0, 14.6)], bevel=1.0, material="Fire", seam=False),
    ]


def on_kill() -> list[Part]:
    """A skull: when a foe falls."""
    return [
        ball((8.0, 7.0), 5.4, 4.8, material="Bone", surface="pores", glint=True),
        box(5.6, 10.0, 10.4, 13.2, bevel=0.5, material="Bone"),
        ball((5.8, 7.4), 1.2, 1.4, colour=OUTLINE),
        ball((10.2, 7.4), 1.2, 1.4, colour=OUTLINE),
    ]


def on_near() -> list[Part]:
    """A watching face with sense rings out to one side: when something comes near."""
    return [
        ring((8.0, 8.0), 7.4, 6.4, material="Stone"),
        ring((8.0, 8.0), 5.4, 4.6, material="Stone", seam=False),
        ball((6.6, 8.0), 4.0, 4.0, material="Bone", glint=True),
        ball((5.4, 7.4), 0.7, 1.0, colour=OUTLINE),
        ball((7.8, 7.4), 0.7, 1.0, colour=OUTLINE),
    ]


def on_reaction() -> list[Part]:
    """A four-point flare where two elements meet."""
    return [poly(_star((8.0, 8.0), 7.0, 1.8, 4, -math.pi / 2), bevel=0.8, material="Spark", glint=True)]


def on_recast() -> list[Part]:
    """A flame on a stone block: cast again."""
    return [
        box(3.0, 10.0, 13.0, 15.0, bevel=0.8, material="Stone", surface="speckle"),
        poly([(8.0, 2.0), (11.2, 6.8), (10.4, 10.0), (5.6, 10.0), (4.8, 6.8), (6.6, 7.6)], bevel=0.6, material="Fire", surface="flame", seam=False),
    ]


def on_wall() -> list[Part]:
    """A shot about to meet a wall of bricks."""
    parts: list[Part] = [_shot((3.4, 8.0), 2.2)]
    for row, y in enumerate((1.0, 5.0, 9.0, 13.0)):
        x0 = 9.0 if row % 2 == 0 else 10.8
        parts.append(box(x0, y, 15.0, y + 3.0 if y < 13.0 else 15.0, bevel=0.6, material="Stone", surface="speckle", seed=row))
        if row % 2 == 1:
            parts.append(box(9.0, y, 10.6, min(y + 3.0, 15.0), bevel=0.5, material="Stone", seed=row + 4))
    return parts


def timer() -> list[Part]:
    """A clock face, its hands at a quarter."""
    return [
        ball((8.0, 8.0), 7.2, 7.2, material="Bone", glint=True),
        box(7.4, 3.0, 8.6, 8.6, bevel=0.1, colour=OUTLINE),
        box(7.4, 7.4, 12.0, 8.6, bevel=0.1, colour=OUTLINE),
    ]


ICONS: dict[str, tuple[Path, Callable[[], list[Part]]]] = {
    "atom": (SPELLS / "carriers/atom", atom), "beam": (SPELLS / "carriers/beam", beam),
    "black_hole": (SPELLS / "carriers/black_hole", black_hole),
    "claws": (SPELLS / "carriers/claws", claws),
    "bolt": (SPELLS / "carriers/bolt", bolt), "dash": (SPELLS / "carriers/dash", dash),
    "chakram": (SPELLS / "carriers/chakram", chakram),
    "field": (SPELLS / "carriers/field", field), "flail": (SPELLS / "carriers/flail", flail),
    "javelin": (SPELLS / "carriers/javelin", javelin),
    "burrow": (SPELLS / "carriers/burrow", burrow),
    "leap": (SPELLS / "carriers/leap", leap), "lob": (SPELLS / "carriers/lob", lob),
    "thunderbolt": (SPELLS / "carriers/thunderbolt", thunderbolt),
    "wisps": (SPELLS / "carriers/wisps", wisps),
    "whip": (SPELLS / "carriers/whip", whip),
    "pool": (SPELLS / "carriers/pool", pool), "saw": (SPELLS / "carriers/saw", saw),
    "bell": (SPELLS / "carriers/bell", bell), "rocket": (SPELLS / "carriers/rocket", rocket),
    "portal": (SPELLS / "carriers/portal", portal), "pulse": (SPELLS / "carriers/pulse", pulse),
    "rune": (SPELLS / "carriers/rune", rune), "scythe": (SPELLS / "carriers/scythe", scythe),
    "hammer": (SPELLS / "carriers/hammer", hammer),
    "spray": (SPELLS / "carriers/spray", spray), "swap": (SPELLS / "carriers/swap", swap),
    "polymorph": (SPELLS / "carriers/polymorph", polymorph),
    "katana": (SPELLS / "carriers/katana", katana), "teleport": (SPELLS / "carriers/teleport", teleport),
    "wall": (SPELLS / "carriers/wall", wall),
    "fire": (SPELLS / "elements/fire", fire), "frost": (SPELLS / "elements/frost", frost),
    "lightning": (SPELLS / "elements/lightning", lightning), "mend": (SPELLS / "elements/mend", mend),
    "oil": (SPELLS / "elements/oil", oil), "storm": (SPELLS / "elements/storm", storm),
    "void": (SPELLS / "elements/void", void), "water": (SPELLS / "elements/water", water),
    "spill": (SPELLS / "modifiers/spill", spill),
    "barrier": (SPELLS / "modifiers/barrier", barrier),
    "bigger": (SPELLS / "modifiers/bigger", bigger),
    "blast": (SPELLS / "modifiers/blast", blast),
    "bounce": (SPELLS / "modifiers/bounce", bounce),
    "chain": (SPELLS / "modifiers/chain", chain),
    "charge": (SPELLS / "modifiers/charge", charge),
    "deflect": (SPELLS / "modifiers/deflect", deflect),
    "echo": (SPELLS / "modifiers/echo", echo),
    "faster": (SPELLS / "modifiers/faster", faster),
    "faster_casting": (SPELLS / "modifiers/faster_casting", faster_casting),
    "ghost": (SPELLS / "modifiers/ghost", ghost),
    "growth": (SPELLS / "modifiers/growth", growth),
    "heavy": (SPELLS / "modifiers/heavy", heavy),
    "hold": (SPELLS / "modifiers/hold", hold),
    "homing": (SPELLS / "modifiers/homing", homing),
    "linger": (SPELLS / "modifiers/linger", linger),
    "jolt": (SPELLS / "modifiers/jolt", jolt),
    "lumber": (SPELLS / "modifiers/lumber", lumber),
    "magnet": (SPELLS / "modifiers/magnet", magnet),
    "mirror": (SPELLS / "modifiers/mirror", mirror),
    "nova": (SPELLS / "modifiers/nova", nova),
    "orbit": (SPELLS / "modifiers/orbit", orbit),
    "overcharge": (SPELLS / "modifiers/overcharge", overcharge),
    "penta": (SPELLS / "modifiers/penta", penta),
    "pierce": (SPELLS / "modifiers/pierce", pierce),
    "plow": (SPELLS / "modifiers/plow", plow),
    "point_blank": (SPELLS / "modifiers/point_blank", point_blank),
    "possess": (SPELLS / "modifiers/possess", possess),
    "pull": (SPELLS / "modifiers/pull", pull),
    "reel": (SPELLS / "modifiers/reel", reel),
    "taunt": (SPELLS / "modifiers/taunt", taunt),
    "totem": (SPELLS / "modifiers/totem", totem),
    "reach": (SPELLS / "modifiers/reach", reach),
    "recoil": (SPELLS / "modifiers/recoil", recoil),
    "return": (SPELLS / "modifiers/return", return_),
    "shield": (SPELLS / "modifiers/shield", shield),
    "siphon": (SPELLS / "modifiers/siphon", siphon),
    "skyfall": (SPELLS / "modifiers/skyfall", skyfall),
    "slow": (SPELLS / "modifiers/slow", slow),
    "sniper": (SPELLS / "modifiers/sniper", sniper),
    "spiral": (SPELLS / "modifiers/spiral", spiral),
    "broadside": (SPELLS / "modifiers/broadside", broadside),
    "second_look": (SPELLS / "modifiers/second_look", second_look),
    "outbreak": (SPELLS / "modifiers/outbreak", outbreak),
    "snip": (SPELLS / "modifiers/snip", snip),
    "second_chance": (SPELLS / "modifiers/second_chance", second_chance),
    "curl": (SPELLS / "modifiers/curl", curl),
    "plus_two": (SPELLS / "modifiers/plus_two", plus_two),
    "plus_three": (SPELLS / "modifiers/plus_three", plus_three),
    "sticky": (SPELLS / "modifiers/sticky", sticky),
    "zap": (SPELLS / "modifiers/zap", zap),
    "fence": (SPELLS / "modifiers/fence", fence),
    "burst": (SPELLS / "multicasts/burst", burst),
    "double": (SPELLS / "multicasts/double", double),
    "triple": (SPELLS / "multicasts/triple", triple),
    "encore": (SPELLS / "copies/encore", encore),
    "likewise": (SPELLS / "copies/likewise", likewise),
    "on_any_cast": (SPELLS / "triggers/on_any_cast", on_any_cast),
    "on_block": (SPELLS / "triggers/on_block", on_block),
    "on_cast": (SPELLS / "triggers/on_cast", on_cast),
    "on_expire": (SPELLS / "triggers/on_expire", on_expire),
    "on_hit": (SPELLS / "triggers/on_hit", on_hit),
    "on_hurt": (SPELLS / "triggers/on_hurt", on_hurt),
    "on_kill": (SPELLS / "triggers/on_kill", on_kill),
    "on_near": (SPELLS / "triggers/on_near", on_near),
    "on_reaction": (SPELLS / "triggers/on_reaction", on_reaction),
    "on_recast": (SPELLS / "triggers/on_recast", on_recast),
    "on_wall": (SPELLS / "triggers/on_wall", on_wall),
    "timer": (SPELLS / "triggers/timer", timer),
    "cast_when_close": (SIGILS / "cast_when_close", cast_when_close), "cast_when_hurt": (SIGILS / "cast_when_hurt", cast_when_hurt),
    "cast_on_kill": (SIGILS / "cast_on_kill", cast_on_kill),
    "cast_when_still": (SIGILS / "cast_when_still", cast_when_still),
    "cast_after_move": (SIGILS / "cast_after_move", cast_after_move),
    "cast_when_full": (SIGILS / "cast_when_full", cast_when_full),
    "cast_when_drained": (SIGILS / "cast_when_drained", cast_when_drained),
    "cast_every_beat": (SIGILS / "cast_every_beat", cast_every_beat),
    "copycat": (SIGILS / "copycat", copycat),
    "left_behind": (SIGILS / "left_behind", left_behind),
    "flying_edge": (SIGILS / "flying_edge", flying_edge),
    "last_word": (SIGILS / "last_word", last_word),
    "travel_light": (SIGILS / "travel_light", travel_light),
    "staff_souls": (SIGILS / "staff_souls", staff_souls),
    "splitting_seed": (RELICS / "splitting_seed", splitting_seed),
    "echoing_bell": (RELICS / "echoing_bell", echoing_bell),
    "big_bang": (RELICS / "big_bang", big_bang),
    "ember_ward": (RELICS / "ember_ward", ember_ward),
    "rime_ward": (RELICS / "rime_ward", rime_ward),
    "spark_ward": (RELICS / "spark_ward", spark_ward),
    "hollow_mantle": (RELICS / "hollow_mantle", hollow_mantle),
    "kindred_braid": (RELICS / "kindred_braid", kindred_braid),
    "void_step": (RELICS / "void_step", void_step),
    "glimmer_cape": (RELICS / "glimmer_cape", glimmer_cape),
    "thistledown": (RELICS / "thistledown", thistledown),
    "pocket_watch": (RELICS / "pocket_watch", pocket_watch),
    "trailing_hem": (RELICS / "trailing_hem", trailing_hem),
    "singing_glass": (RELICS / "singing_glass", singing_glass),
}

## What a relic shows in play as it is used, at 2x only: the Singing Glass over its user's head (gameplay/feel/glass_look.gd).
SHOWN_SIZE = 24
SHOWN: dict[str, Callable[[], list[Part]]] = {
    "singing_glass_whole": lambda: _goblet(False, 1.5), "singing_glass_cracked": lambda: _goblet(True, 1.5),
}


# --- reactions (2x only: content/spells/reactions/<id>@2x.svg) -----------------------------------


def _drop(c: tuple[float, float], h: float, w: float, material: str = "Water", **kw: object) -> Part:
    """A drop `h` tall and `w` wide, its tip up, its middle at `c`."""
    x, y = c
    return poly([(x, y - h / 2), (x + w * 0.42, y), (x + w / 2, y + h * 0.22), (x + w * 0.3, y + h / 2),
                 (x - w * 0.3, y + h / 2), (x - w / 2, y + h * 0.22), (x - w * 0.42, y)], bevel=0.9, material=material, **kw)


def shatter() -> list[Part]:
    """Cracked ice: a crystal split by a dark crack, two shards flying off."""
    crack = ((7.0, 2.6), (8.4, 5.4), (6.0, 8.0), (8.2, 10.6), (7.2, 13.2))
    parts: list[Part] = [poly([(7.4, 1.4), (12.8, 7.6), (7.4, 14.6), (2.0, 7.6)], bevel=1.4, material="Ice", surface="streak", glint=True)]
    for a, b in zip(crack, crack[1:]):
        parts.append(rod(a, b, 0.4, colour=OUTLINE, seam=False))
    parts.append(rod((6.0, 8.0), (3.8, 7.6), 0.35, colour=OUTLINE, seam=False))
    parts.append(poly([(13.0, 1.2), (15.2, 2.6), (13.8, 4.6)], bevel=0.4, material="Ice", seam=False))
    parts.append(poly([(13.6, 10.4), (15.4, 12.2), (13.4, 13.4)], bevel=0.4, material="Ice", seam=False))
    return parts


def thaw() -> list[Part]:
    """Melting ice: a block of ice dripping into a pool, a flame licking its side."""
    return [
        ball((7.4, 13.6), 6.4, 1.8, lean=0.5, material="Water"),
        box(2.4, 1.6, 11.0, 9.0, bevel=1.0, corner=0.8, material="Ice", surface="streak", glint=True),
        _drop((4.6, 10.8), 2.4, 1.8, seam=False),
        _drop((8.6, 11.2), 2.0, 1.6, seam=False),
        poly([(13.2, 4.6), (15.2, 9.4), (14.2, 12.2), (11.8, 12.2), (11.2, 9.6), (12.4, 8.4)], bevel=0.5, material="Fire", surface="flame"),
    ]


def flare() -> list[Part]:
    """A burst: an eight-point flash of fire round a white-hot heart."""
    return [
        poly(_star((8.0, 8.0), 7.4, 3.2, 8, -math.pi / 2), bevel=0.9, material="Fire", surface="flame"),
        poly(_star((8.0, 8.0), 4.2, 1.8, 4, -math.pi / 4), bevel=0.5, material="Spark", seam=False, glint=True),
    ]


def kindle() -> list[Part]:
    """A dark flame: void fire with a hot core."""
    return [
        poly([(8.0, 0.8), (12.6, 7.0), (13.2, 11.0), (11.0, 14.6), (5.0, 14.6), (2.8, 11.0), (3.6, 7.6), (5.6, 9.0), (6.0, 5.0)], bevel=1.0, material="Void"),
        poly([(8.4, 6.0), (10.6, 10.2), (9.6, 13.4), (6.4, 13.4), (5.6, 11.0), (7.0, 9.8)], bevel=0.6, material="Fire", surface="flame", seam=False),
    ]


def stillness() -> list[Part]:
    """Time held: an hourglass of ice in a frame of void."""
    return [
        box(2.4, 0.8, 13.6, 2.8, bevel=0.5, material="Void"),
        box(2.4, 13.2, 13.6, 15.2, bevel=0.5, material="Void"),
        poly([(3.6, 2.8), (12.4, 2.8), (8.8, 8.0), (12.4, 13.2), (3.6, 13.2), (7.2, 8.0)], bevel=0.9, material="Ice", glint=True),
    ]


def rift() -> list[Part]:
    """A tear in the air: a jagged slit of void, sparks at its lips."""
    return [
        poly([(9.6, 0.8), (12.4, 4.6), (10.4, 7.6), (12.8, 11.0), (7.0, 15.2), (4.0, 11.4), (6.2, 8.4), (3.6, 5.0)], bevel=1.2, material="Void", glint=True),
        rod((9.0, 3.2), (7.4, 7.2), 0.65, colour=OUTLINE, seam=False),
        rod((7.4, 7.2), (9.0, 9.8), 0.65, colour=OUTLINE, seam=False),
        rod((9.0, 9.8), (6.8, 12.6), 0.65, colour=OUTLINE, seam=False),
        ball((13.8, 2.0), 1.2, 1.2, material="Spark", seam=False),
        ball((2.4, 13.4), 1.1, 1.1, material="Spark", seam=False),
    ]


def overload() -> list[Part]:
    """A bolt bursting into fire: lightning over a flash of flame."""
    return [
        poly(_star((8.0, 8.4), 7.4, 3.4, 6, -math.pi / 2), bevel=0.9, material="Fire", surface="flame"),
        poly(_bolt(0.0, 0.0, 0.78), bevel=0.6, material="Arc", glint=True),
    ]


def superconduct() -> list[Part]:
    """Lightning through ice: a bolt over a crystal."""
    return [
        poly([(8.0, 0.8), (14.4, 8.0), (8.0, 15.2), (1.6, 8.0)], bevel=1.4, material="Ice", surface="streak"),
        poly(_bolt(0.0, 0.0, 0.8), bevel=0.6, material="Arc", glint=True),
    ]


def douse() -> list[Part]:
    """A flame put out: a drop of water over the smoke it leaves."""
    return [
        ball((4.2, 12.6), 2.6, 2.2, material="Stone", surface="speckle"),
        ball((11.6, 12.4), 2.8, 2.4, material="Stone", surface="speckle", seed=1),
        ball((8.0, 13.2), 3.0, 2.2, material="Stone", surface="speckle", seed=2),
        _drop((8.0, 6.0), 10.4, 8.4, glint=True),
    ]


def rime() -> list[Part]:
    """A frozen drop: a drop of water turned to ice."""
    return [
        _drop((8.0, 8.0), 14.4, 11.2, material="Ice", surface="streak", glint=True,
              cracks=[[(5.6, 9.0), (8.0, 10.8), (10.4, 9.0)], [(8.0, 10.8), (8.0, 13.4)]]),
    ]


def current() -> list[Part]:
    """Lightning through water: a bolt striking a pool."""
    return [
        ball((8.0, 12.4), 7.2, 2.8, lean=0.5, material="Water", glint=True),
        poly(_bolt(0.4, -1.2, 0.74), bevel=0.6, material="Arc", glint=True),
    ]


def squall() -> list[Part]:
    """A storm of rain: a dark cloud, rain slanting from it."""
    parts: list[Part] = []
    for x in (4.0, 7.6, 11.2):
        parts.append(rod((x, 9.6), (x - 1.4, 14.4), 0.55, material="Water", seam=False))
    parts.append(ball((8.0, 5.6), 6.8, 3.8, material="Stone", surface="speckle"))
    parts.append(ball((10.4, 3.6), 3.4, 2.6, material="Stone", surface="speckle", seed=1))
    return parts


def drown() -> list[Part]:
    """A whirlpool: water swirling round a void below."""
    return [
        ring((8.0, 8.0), 7.4, 4.6, material="Water", glint=True),
        ring((8.0, 8.0), 4.6, 2.4, material="Water", seam=True),
        ball((8.0, 8.0), 2.4, 2.4, colour=sr.PALETTE["Void"][0]),
    ]


## One a reaction id of content/spells/reactions.tres (tests/core/test_reaction_icons.gd names a
## reaction with none).
REACTION_ICONS: dict[str, Callable[[], list[Part]]] = {
    "shatter": shatter, "thaw": thaw, "flare": flare, "kindle": kindle, "stillness": stillness,
    "rift": rift, "overload": overload, "superconduct": superconduct, "douse": douse, "rime": rime,
    "current": current, "squall": squall, "drown": drown,
}


## Every icon's 1x `icon.svg` (the HUD's small one, `icon_small`) is drawn here too, from the same parts
## at one art pixel a world unit (`sprite_rules.draw_1x`), so a card looks the same in a small cell and
## a big one (the owner, 2026-11-26: "redraw the small 1x icons from the same parts").


def files() -> dict[Path, Callable[[], Canvas]]:
    out: dict[Path, Callable[[], Canvas]] = {folder / "icon@2x.svg": (lambda p=parts: sr.draw(p(), SIZE, SIZE)) for folder, parts in ICONS.values()}
    for folder, parts in ICONS.values():
        out[folder / "icon.svg"] = lambda p=parts: sr.draw_1x(p(), SIZE, SIZE)
    for name, parts in REACTION_ICONS.items():
        out[REACTIONS / f"{name}@2x.svg"] = lambda p=parts: sr.draw(p(), SIZE, SIZE)
    for name, parts in SHOWN.items():
        out[VFX / f"{name}@2x.svg"] = lambda p=parts: sr.draw(p(), SHOWN_SIZE, SHOWN_SIZE)
    return out


def _name_of(path: Path) -> str:
    """The name `main` picks a file by: a reaction's id, a shown thing's, else its folder's name."""
    return path.name.removesuffix("@2x.svg") if path.parent in (REACTIONS, VFX) else path.parent.name


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("names", nargs="*", help="only these (a card's, a sigil's or a relic's folder name, a reaction's id)")
    args = parser.parse_args(argv)
    every = files()
    unknown = [n for n in args.names if n not in ICONS and n not in REACTION_ICONS and n not in SHOWN]
    if unknown:
        parser.error(f"no such icon: {', '.join(unknown)}")
    status = 0
    for path, draw in every.items():
        if args.names and _name_of(path) not in args.names:
            continue
        data = draw().svg().encode("utf-8")
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/icon_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.write_bytes(data)
    return status


if __name__ == "__main__":
    sys.exit(main())
