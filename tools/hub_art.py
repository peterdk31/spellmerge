# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub's things, "the Lost and Found" (the hub's look, docs/milestones/hub-look.md): a camp the
dropped staffs built out of what fell down the shaft after them. Every thing is something the wizard
once dropped, put to a new use, drawn in one hand with the Runekeeper: big, heavy, a little crooked,
few bright spots. Parts in world units (tools/sprite_rules.py); tools/prop_art.py writes them.

Standard library only (tools/README.md).
"""

from __future__ import annotations

import math

import prop_shapes as p
import sprite_rules as sr
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, ring, rod

Point = tuple[float, float]
STONE = dict(material="Stone", raised=True)
BOARD = dict(material="Wood", surface="board")
GRAIN = dict(material="Wood", surface="grain")
# The wizard's robe and hat: Night, the cloth he wears wherever he is drawn, its hems sewn with gold (`stitches`).
ROBE = "Night"


def flat(material: str, shade: int) -> dict:
    return dict(material=material, colour=PALETTE[material][shade], seam=False)


def stitches(points: list[Point], gap: float = 2.2) -> list[Part]:
    """Gold stitches along a hem, a short one every `gap` units."""
    parts: list[Part] = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        long = math.hypot(x1 - x0, y1 - y0)
        for k in range(int(long / gap)):
            a, b = (k * gap + 0.4) / long, (k * gap + 1.4) / long
            parts += p.line([(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a), (x0 + (x1 - x0) * b, y0 + (y1 - y0) * b)], PALETTE["Spark"][1], 0.3)
    return parts


# --- the fire: a cracked cauldron ---------------------------------------------------------------

FIRE_W, FIRE_H = 48, 56
FIRE_FRAMES = 8


def cauldron(lit: bool) -> list[Part]:
    """The wizard's biggest cauldron, cracked by its fall and so thrown after them: on three stubby
    feet among stones, broken chair legs in it for wood; `lit`: its cracks and its mouth glow."""
    parts: list[Part] = []
    for x0, x1 in ((13.0, 10.6), (35.0, 37.4), (24.0, 24.0)):
        parts.append(rod((x0, 45.0), (x1, 52.6), 2.0, 1.6, **STONE))
    # What burns in it: a chair's legs, a table's edge.
    for a, b, r, seed in (((18.0, 32.0), (11.6, 17.6), 1.5, 1), ((30.0, 32.0), (35.8, 19.6), 1.4, 2), ((25.0, 32.0), (27.4, 20.6), 1.2, 3)):
        parts.append(rod(a, b, r, seed=seed, **GRAIN))
    parts.append(ball((11.4, 17.2), 2.1, 1.9, material="Wood"))
    parts.append(ball((24.0, 30.6), 15.0, 4.6, lean=0.4, colour=OUTLINE if not lit else PALETTE["Fire"][0]))
    if lit:
        parts.append(ball((24.0, 30.4), 11.6, 3.0, **flat("Fire", 2)))
    parts.append(p.drum(24.0, 31.0, 50.0, 11.6, 17.4, surface="worn", seed=4, **STONE))
    # Its rim over the front of the mouth, and its two ears.
    parts.append(p.spine([(8.6, 30.6), (12.6, 33.4), (24.0, 34.8), (35.4, 33.4), (39.4, 30.6)], 1.5, 1.5, **STONE))
    for x in (6.6, 41.4):
        parts.append(ring((x, 36.4), 3.0, 1.6, **STONE))
    glow = PALETTE["Fire"][2] if lit else OUTLINE
    hot = PALETTE["Spark"][2] if lit else OUTLINE
    parts += p.line([(20.6, 35.2), (18.8, 38.6), (21.4, 41.0), (19.6, 44.8), (21.0, 48.6)], glow, 0.6)
    parts += p.line([(21.4, 41.0), (25.6, 42.6), (27.0, 45.6)], glow, 0.5)
    parts += p.line([(20.2, 37.0), (19.4, 38.8), (21.2, 40.8)], hot, 0.34)
    # The stones round its foot.
    for i, (x, y, rx, ry) in enumerate(((5.6, 51.4, 3.4, 2.5), (42.6, 51.6, 3.4, 2.4), (13.4, 53.4, 3.0, 2.0), (34.4, 53.4, 3.2, 2.1), (24.0, 53.2, 3.6, 2.0))):
        parts.append(ball((x, y), rx, ry, surface="pores", seed=20 + i, **STONE))
    return parts


def cauldron_flame(frame: int) -> list[Part]:
    """The cauldron's fire, a loop of eight: three big tongues licking in turn round a bright core."""
    ph = math.tau * frame / FIRE_FRAMES
    s, c = math.sin, math.cos
    top = (24.0 + 1.4 * s(ph), 4.4 + 1.6 * c(ph * 2.0))
    left = (14.6 + 1.0 * s(ph + 2.0), 13.4 + 1.8 * s(ph * 2.0 + 1.0))
    right = (33.0 + 1.0 * s(ph + 4.0), 11.8 + 2.0 * c(ph + 0.5))
    fire = dict(material="Fire", surface="flame", seam=False)
    core = dict(material="Spark", surface="flame", seam=False)
    parts: list[Part] = [
        poly([(12.0, 31.6), (11.0, 24.4), (left[0], left[1] + 6.4), left, (18.2, 19.0), (20.4, 12.6), top, (27.2, 12.8), (28.8, 18.4), right, (right[0] + 1.4, right[1] + 8.0), (37.0, 25.0), (36.0, 31.6), (24.0, 34.0)], bevel=1.2, **fire),
        poly([(15.6, 31.6), (15.8, 25.0), (19.6, 22.2), (22.2, 17.4), (top[0], top[1] + 8.6), (26.4, 18.2), (28.6, 22.6), (32.0, 24.6), (32.4, 31.6), (24.0, 33.0)], bevel=0.8, **core),
        ball((24.0, 28.6), 4.6, 4.2, **flat("Spark", 2)),
    ]
    for k, (x0, drift) in enumerate(((15.4, -2.0), (29.0, 2.6), (22.0, 1.0))):
        t = (frame / FIRE_FRAMES + k / 3.0) % 1.0
        if t < 0.85:
            x, y = x0 + drift * t + 0.8 * s(ph + k), 12.0 - 11.0 * t
            parts.append(box(x - 0.6, y - 0.6, x + 0.6, y + 0.6, bevel=0.0, **flat("Fire", 2)))
    return parts


# --- the Armory's stands: a chest of drawers with a tub on it ------------------------------------

STAND_W, STAND_H = 44, 48


def stand() -> list[Part]:
    """An Armory stand: a heavy chest of drawers from the wizard's bedroom, one foot gone and a book in
    its place, its top drawer hanging out (a sock from it: `sock`), on it the umbrella tub the staffs stand in."""
    parts: list[Part] = []
    # The tub's back rim and dark inside (the staffs stand in it, drawn by the game over it).
    parts.append(ball((22.0, 13.6), 12.4, 3.4, lean=0.3, **STONE))
    parts.append(ball((22.0, 13.8), 10.8, 2.4, colour=OUTLINE, seam=False))
    # The chest: its foot on the right a book, its body, its top caught by the light.
    parts.append(box(6.2, 42.0, 11.0, 46.4, **BOARD, seed=6))
    parts.append(box(31.6, 44.4, 39.6, 46.8, material="Fire"))
    parts.append(box(32.0, 42.6, 38.8, 44.4, material="Bone"))
    parts.append(box(4.4, 24.0, 39.6, 43.4, bevel=1.0, **BOARD, seed=7))
    parts.append(p.tilted(box(2.6, 20.6, 41.4, 25.0, bevel=0.7, corner=0.8, **BOARD, seed=8), 0.0, -0.8))
    for y0, y1, x0, x1, seed in ((26.6, 33.4, 6.6, 37.4, 9), (35.0, 41.8, 6.6, 37.4, 10)):
        parts.append(box(x0, y0, x1, y1, bevel=0.8, **BOARD, seed=seed))
    # The tub, over the chest's top: banded stoneware, a chip out of its rim.
    parts.append(p.drum(22.0, 14.4, 24.0, 11.4, 12.2, surface="worn", seed=11, **STONE))
    parts += p.line([(10.6, 20.8), (22.0, 22.0), (33.4, 20.8)], PALETTE["Spark"][0], 0.5)
    for y in (30.0, 38.4):
        for x in (12.0, 28.0) if y > 31.0 else (12.0, 28.0):
            parts.append(ball((x, y), 1.2, 1.2, material="Spark", glint=True))
    return parts


def sock() -> list[Part]:
    """The sock hanging out of the stand's top drawer (12 x 16): it sways."""
    return [rod((5.0, 2.4), (5.4, 9.0), 1.6, material="Bone"), rod((5.4, 10.4), (8.4, 11.4), 1.7, material="Fire"),
            box(3.4, 5.0, 7.0, 6.2, **flat("Fire", 0))]


# What a build plays like, as a little scene of kitchen things standing on the ground beside its stand
# (`StarterBuild.emblem`): still until someone comes near, then it plays (gameplay/feel/armory_looks.gd).
EMBLEM_W, EMBLEM_H = 28, 28
EMBLEM_FRAMES = 8


def emblem_melee(frame: int) -> list[Part]:
    """Melee: a pot lid for a shield and a bread knife that swings past it."""
    t = math.tau * frame / EMBLEM_FRAMES
    a = -0.5 - 1.1 * max(0.0, math.sin(t))
    hx, hy = 20.0, 22.0
    ex, ey = hx + 15.0 * math.sin(a), hy - 15.0 * math.cos(a)
    mx, my = hx + 4.4 * math.sin(a), hy - 4.4 * math.cos(a)
    parts = [ball((10.4, 17.6), 7.6, 7.6, material="Stone", raised=True), ball((10.4, 17.6), 5.4, 5.4, material="Stone", raised=True),
             ball((10.4, 17.6), 1.8, 1.8, material="Spark", glint=True)]
    parts.append(rod((mx, my), (ex, ey), 1.9, 0.7, material="Bone"))
    parts.append(rod((hx, hy), (mx, my), 1.4, material="Wood"))
    return parts


def emblem_area(frame: int) -> list[Part]:
    """Area: a kettle on the boil, its lid hopping and its steam spreading out."""
    t = frame / EMBLEM_FRAMES
    hop = 2.4 * abs(math.sin(math.tau * t))
    parts: list[Part] = []
    for k in range(3):
        u = (t + k / 3.0) % 1.0
        if frame and u < 0.9:
            parts.append(ball((14.0 + (k - 1) * 8.0 * u, 10.0 - 7.0 * u), 1.4 + 1.8 * u, 1.2 + 1.4 * u, material="Bone"))
    parts += [rod((21.0, 19.4), (25.0, 14.6), 1.5, 1.0, material="Stone", raised=True), ring((14.0, 13.6), 7.0, 1.2, material="Wood"),
              ball((14.0, 19.0), 8.4, 6.6, material="Stone", raised=True), ball((14.0, 13.4 - hop), 5.0, 1.8, material="Stone", raised=True),
              ball((14.0, 11.4 - hop), 1.2, 1.2, material="Spark", glint=True)]
    return parts


def emblem_ranged(frame: int) -> list[Part]:
    """Ranged: a dinner plate for a target, a fork flying into its middle and shaking there."""
    parts: list[Part] = [rod((8.0, 24.6), (5.6, 26.4), 1.1, material="Wood"), rod((12.0, 24.6), (14.4, 26.4), 1.1, material="Wood")]
    for r, m, sh in ((9.0, "Bone", 1), (6.8, "Fire", 1), (4.4, "Bone", 2), (2.2, "Fire", 1)):
        parts.append(ball((10.0, 16.0), r * 0.86, r, material=m, colour=PALETTE[m][sh], seam=r > 8.0))
    out = {0: 0.0, 1: 3.0, 2: 6.0, 3: 4.5, 4: 2.0}.get(frame, 0.0)
    shake = {5: 0.8, 6: -0.7, 7: 0.4}.get(frame, 0.0)
    tip = (11.0 + out, 16.0 - out * 0.4)
    tail = (22.0 + out * 0.5, 12.0 - out * 0.4 + shake)
    parts.append(rod(tail, tip, 1.0, 0.8, material="Stone", raised=True))
    parts.append(ball(tail, 1.5, 1.3, material="Fire"))
    return parts


def emblem_summons(frame: int) -> list[Part]:
    """Summons: a covered basket. Something in it looks out."""
    lift = (0.0, 1.0, 2.6, 3.6, 3.6, 3.6, 2.2, 0.8)[frame]
    look = (0.0, 0.0, -0.6, -0.8, 0.8, 0.8, 0.0, 0.0)[frame]
    parts: list[Part] = [ring((14.0, 13.0), 8.0, 1.2, **GRAIN)]
    if lift > 0.5:
        parts.append(ball((14.0, 15.6), 8.6, 3.0 + lift * 0.4, colour=OUTLINE))
        for x in (11.2, 16.8):
            parts.append(ball((x, 15.6 - lift * 0.5), 1.6, 1.6, colour=PALETTE["Spark"][2], seam=True))
            parts.append(ball((x + look, 15.6 - lift * 0.5), 0.6, 0.8, colour=OUTLINE, seam=False))
    parts.append(p.drum(14.0, 16.8, 25.6, 9.0, 7.6, material="Wood", surface="strands", seed=33))
    parts.append(ball((14.0, 14.6 - lift), 9.4, 2.6, material="Fire"))
    return parts


# --- the training dummies: the wizard, stuffed ---------------------------------------------------

DUMMY_W, DUMMY_H = 52, 66
# Its frames (gameplay/ai/dummy_look.gd plays them): at rest; hit (a jolt back, his hat hopping, then
# swaying out to rest); and one eye opened for a look round.
DUMMY_FRAMES: tuple[tuple[float, float, float, str], ...] = (
    (0.0, 0.0, 0.0, "xx"),
    (5.0, 2.0, -3.0, "oo"), (7.0, 5.0, -4.0, "oo"), (3.0, 6.0, 1.0, "oo"), (-3.0, 3.0, 4.0, "oo"), (-2.0, 0.0, 2.0, "o-"), (1.0, 0.0, -1.0, "xx"),
    (0.0, 0.0, 0.0, "x-"), (0.0, 0.0, 0.0, "xo"),
)


def dummy_frame(frame: int) -> list[Part]:
    """Frame `frame` of the dummy's strip, his stand's foot in the frame's middle."""
    return [sr.moved(part, 6.0, 10.0) for part in effigy(*DUMMY_FRAMES[frame])]


def effigy(lean: float = 0.0, hat: float = 0.0, beard: float = 0.0, eyes: str = "xx") -> list[Part]:
    """The wizard, as the staffs remember him: his old robe stuffed with straw on a coat stand, a mop
    for a beard, a target sewn on his belly. `lean`: how far his top sways (world units); `hat`: how
    high it hops; `beard`: how far its end swings; `eyes`: each a stitched cross (x), round with fright (o)
    or half open (-)."""
    x = 20.0
    robe = dict(material=ROBE)
    straw = dict(material="Spark", surface="strands")
    parts: list[Part] = []
    for end in ((11.0, 53.6), (29.0, 53.6), (20.0, 54.6)):
        parts.append(p.spine([(x, 48.6), ((x + end[0]) / 2.0, 50.6), end], 1.4, 1.1, **GRAIN, seed=12))
    parts.append(rod((x, 52.0), (x + lean * 0.4, 30.0), 1.4, **GRAIN, seed=13))
    sx = x + lean * 0.7
    # The arms along the crossbar: straw out of each sleeve.
    for side in (-1.0, 1.0):
        parts.append(poly([(sx + side * 14.6, 27.6), (sx + side * 19.2, 26.4), (sx + side * 18.2, 28.8), (sx + side * 19.0, 31.0), (sx + side * 16.4, 30.6), (sx + side * 14.6, 32.6)], **straw, seed=14))
        parts.append(poly([(sx + side * 3.0, 23.4), (sx + side * 14.8, 26.0), (sx + side * 16.4, 33.8), (sx + side * 12.0, 33.0), (sx + side * 5.0, 30.0)], bevel=0.9, **robe))
    parts.append(poly([(x - 8.0, 44.0), (x - 9.8, 48.6), (x - 5.0, 46.6), (x - 2.0, 49.4), (x + 2.6, 46.8), (x + 6.0, 49.0), (x + 9.4, 47.6), (x + 8.0, 43.8)], **straw, seed=15))
    parts.append(poly([(sx - 6.0, 23.0), (sx + 6.0, 23.0), (x + 8.8, 36.0), (x + 10.4, 46.4), (x + 5.0, 45.0), (x, 47.0), (x - 5.4, 45.2), (x - 10.4, 46.6), (x - 8.8, 36.0)], bevel=1.1, **robe))
    parts += stitches([(x - 9.4, 44.8), (x - 5.2, 43.4), (x, 45.2), (x + 5.0, 43.2), (x + 9.4, 44.6)])
    # The target on his belly.
    ty = 38.6
    tx = x + lean * 0.4
    for r, material, shade in ((5.2, "Bone", 1), (3.9, "Fire", 1), (2.6, "Bone", 2), (1.3, "Fire", 1)):
        parts.append(ball((tx, ty), r, r, material=material, colour=PALETTE[material][shade], seam=r > 5.0))
    # The head: a sack, its beard a mop.
    hx = x + lean
    parts.append(ball((hx, 19.0), 6.2, 5.8, material="Skin", surface="pores", seed=16))
    parts.append(poly([(hx - 6.0, 19.6), (hx - 3.0, 21.4), (hx, 20.8), (hx + 3.0, 21.4), (hx + 6.0, 19.6), (hx + 5.0 + beard * 0.5, 27.0), (hx + 1.0 + beard, 33.0), (hx - 1.4 + beard, 30.6), (hx - 5.0 + beard * 0.5, 27.4)], material="Bone", surface="strands", seed=17))
    for ex, eye in zip((hx - 2.6, hx + 2.6), eyes):
        if eye == "x":
            parts += p.line([(ex - 1.1, 16.2), (ex + 1.1, 18.4)], OUTLINE, 0.42) + p.line([(ex + 1.1, 16.2), (ex - 1.1, 18.4)], OUTLINE, 0.42)
        else:
            parts.append(ball((ex, 17.3), 1.7, 1.7 if eye == "o" else 0.8, colour=PALETTE["Bone"][2], seam=True))
            parts.append(ball((ex, 17.3), 0.7, 0.7 if eye == "o" else 0.5, colour=OUTLINE, seam=False))
    parts.append(ball((hx, 20.0), 1.5, 1.3, material="Fire"))
    # The hat, bent, a patch on it.
    hy = 14.0 - hat
    parts.append(poly([(hx - 5.6, hy), (hx - 2.6, hy - 7.0), (hx + 1.6 + lean * 0.5, hy - 12.6), (hx + 6.6 + lean, hy - 11.4), (hx + 3.6, hy - 7.6), (hx + 5.4, hy)], bevel=0.9, **robe))
    parts.append(ball((hx, hy), 9.4, 2.4, lean=0.7, **robe))
    parts += p.line([(hx - 5.0, hy - 1.8), (hx, hy - 1.0), (hx + 5.0, hy - 1.8)], PALETTE["Spark"][1], 0.7)
    return parts


# --- the altar: a rug laid for four --------------------------------------------------------------

RUG = 96


def rug() -> list[Part]:
    """The place of the party: a round hearth rug, moth-eaten, four cushions round a low tea tray."""
    c = (48.0, 48.0)
    parts: list[Part] = []
    for i in range(72):
        a = math.tau * i / 72
        parts.append(rod((48 + 42 * math.cos(a), 48 + 42 * math.sin(a)), (48 + 46.4 * math.cos(a), 48 + 46.4 * math.sin(a)), 0.5, **flat("Bone", 0)))
    for r, material, shade in ((43.4, "Wood", 0), (42.4, "Fire", 0), (37.0, "Spark", 0), (35.8, "Wood", 0), (24.0, "Spark", 0), (23.0, "Fire", 0)):
        parts.append(ball(c, r, r, **flat(material, shade)))
    for i in range(16):
        a = math.tau * (i + 0.5) / 16
        x, y = 48 + 30.0 * math.cos(a), 48 + 30.0 * math.sin(a)
        parts.append(poly([(x + 3.4 * math.cos(a + k * math.tau / 4), y + 3.4 * math.sin(a + k * math.tau / 4)) for k in range(4)], **flat("Fire" if i % 2 else "Spark", 0)))
    star = [(48 + (21.0 if k % 2 == 0 else 10.0) * math.cos(math.tau * k / 16 - math.pi / 2), 48 + (21.0 if k % 2 == 0 else 10.0) * math.sin(math.tau * k / 16 - math.pi / 2)) for k in range(16)]
    parts.append(poly(star, **flat("Wood", 0)))
    for dx, dy in ((-27, -21), (27, -21), (-27, 23), (27, 23)):
        x, y = 48.0 + dx, 48.0 + dy
        parts.append(box(x - 8.0, y - 5.4, x + 8.0, y + 6.4, bevel=1.6, corner=3.4, material="Skin", surface="pores", seed=30))
        # Its seat's lamp stands in this saucer (gameplay/feel/altar_seats.gd draws it, in the seat's colour).
        parts.append(ball((x, y + 1.0), 4.4, 2.4, material="Stone", raised=True))
    # The tray the teapot hovers over.
    parts.append(ball(c, 11.0, 11.0, material="Stone", raised=True))
    parts.append(ball(c, 8.6, 8.6, **flat("Stone", 0)))
    return parts


TEAPOT_W, TEAPOT_H = 36, 32


def teapot() -> list[Part]:
    """The party's teapot, big enough for four, and in no need of a hand to hold it (36 x 32)."""
    pot = dict(material="Water")
    return [ring((27.4, 17.0), 5.6, 2.0, **pot), rod((10.0, 20.0), (3.4, 11.4), 2.4, 1.5, **pot),
            ball((18.0, 19.0), 10.6, 8.8, **pot), ball((18.0, 10.8), 6.0, 2.2, **pot), ball((18.0, 7.6), 1.7, 1.7, material="Spark", glint=True),
            *[ball((18.0 + 5.0 * math.cos(math.tau * k / 5), 19.6 + 4.4 * math.sin(math.tau * k / 5)), 1.5, 1.5, **flat("Bone", 2)) for k in range(5)],
            ball((18.0, 19.6), 1.7, 1.7, **flat("Spark", 1))]


# --- lanterns, doors and other fallen things ------------------------------------------------------


def lantern(turned: bool = False) -> list[Part]:
    """A broken staff stuck in the ground with a lantern hung from its crook (24 x 52)."""
    parts: list[Part] = [ball((9.0, 49.0), 4.6, 2.0, surface="pores", seed=40, **STONE)]
    parts.append(p.spine([(8.6, 49.0), (9.4, 36.0), (8.2, 22.0), (8.8, 12.0), (11.6, 6.4), (16.0, 6.6), (17.8, 10.4)], 1.9, 1.1, **GRAIN, seed=41))
    parts += p.line([(17.6, 11.0), (17.6, 14.0)], OUTLINE, 0.5)
    parts.append(poly([(13.4, 17.0), (17.6, 13.0), (21.8, 17.0)], **STONE))
    parts.append(box(13.8, 17.0, 21.4, 26.0, bevel=0.6, material="Spark", colour=PALETTE["Spark"][1]))
    parts.append(ball((17.6, 22.0), 2.2, 3.2, **flat("Spark", 2)))
    for x in (13.8, 21.4):
        parts.append(rod((x, 17.0), (x, 26.0), 0.6, **STONE))
    parts.append(box(12.8, 26.0, 22.4, 28.0, **STONE))
    return parts


def door() -> list[Part]:
    """A door lying flat, walked on for years (24 x 44)."""
    parts: list[Part] = [box(1.0, 1.0, 23.0, 43.0, bevel=0.8, corner=1.0, **BOARD, seed=50)]
    for y0, y1 in ((4.0, 18.0), (22.0, 40.0)):
        for x0, x1 in ((3.6, 11.0), (13.0, 20.4)):
            parts.append(box(x0, y0, x1, y1, bevel=1.0, **BOARD, seed=int(y0 + x0)))
    parts.append(ball((20.8, 20.2), 1.2, 1.2, material="Spark", glint=True))
    return parts


def book(material: str, w: float = 20.0, h: float = 14.0) -> list[Part]:
    """A big book lying flat, a stepping stone (24 x 18)."""
    return [box(2.0, 2.6, 2.0 + w, 2.6 + h, bevel=0.7, corner=0.8, material="Bone"),
            box(1.6, 1.2, 1.6 + w, 0.6 + h, bevel=0.9, corner=1.0, material=material),
            box(4.4, 1.6, 5.4, 0.4 + h, **flat("Spark", 0)),
            ball((13.0, 7.8), 2.4, 2.4, **flat("Spark", 0))]


def turret() -> list[Part]:
    """The top of a small tower that came down whole, crooked, lived in: a lit window, a door for a
    bridge, its roof half its tiles (104 x 120)."""
    parts: list[Part] = []
    parts.append(p.column(24.0, 78.0, 50.0, 112.0, surface="worn", seed=70, **STONE))
    # Courses of stone, broken now and then.
    for k, y in enumerate(range(58, 110, 8)):
        parts += p.line([(24.4, y), (38, y + 1.2), (51, y + 1.6), (64, y + 1.2), (77.6, y)], PALETTE["Stone"][0], 0.45)
        for i in range(4):
            x = 30 + i * 13 + (k % 2) * 6
            if x < 76:
                parts += p.line([(x, y + 1), (x, y - 7)], PALETTE["Stone"][0], 0.4)
    parts.append(p.column(20.0, 82.0, 44.0, 52.0, surface="worn", seed=71, **STONE))
    parts.append(poly([(14.0, 46.0), (40.0, 14.0), (47.0, 2.0), (54.0, 12.0), (88.0, 46.0), (70.0, 48.0), (51.0, 49.0), (32.0, 48.0)], bevel=2.4, material="Wood", surface="grain", seed=72))
    for y0, x0, x1 in ((20.0, 36.0, 61.0), (28.0, 30.0, 69.0), (36.0, 23.0, 77.0), (42.0, 18.0, 83.0)):
        n = int((x1 - x0) / 6.5)
        for i in range(n):
            x = x0 + (x1 - x0) * (i + 0.5) / n
            parts += p.line([(x - 3.0, y0), (x, y0 + 1.8), (x + 3.0, y0)], PALETTE["Wood"][0], 0.5)
    parts.append(ball((50.0, 70.0), 7.6, 9.6, colour=OUTLINE))
    parts.append(ball((50.0, 70.4), 6.2, 8.2, **flat("Fire", 2)))
    parts.append(ball((50.0, 72.6), 4.6, 5.4, **flat("Spark", 1)))
    parts += p.line([(50.0, 62.0), (50.0, 79.0)], OUTLINE, 0.6) + p.line([(43.8, 70.6), (56.2, 70.6)], OUTLINE, 0.6)
    parts.append(box(41.0, 79.0, 59.0, 82.0, **BOARD, seed=73))
    for i, (x, y, w, h, t) in enumerate(((22, 110, 14, 9, .2), (36, 114, 15, 8, -.1), (52, 115, 16, 8, .1), (68, 113, 15, 9, -.2), (80, 108, 11, 8, .3), (15, 103, 9, 7, .5))):
        parts.append(p.chunk(x, y, w, h, t, 74 + i))
    return parts


# --- the big wreckage along the north coast ------------------------------------------------------

TOWER_W, TOWER_H = 188, 120
# How it lies: along the coast there, its broken end up.
TOWER_TURN = math.radians(-9.0)


def fallen_tower() -> list[Part]:
    """The lower half of the wizard's tower, lying as it fell: its roof off its left end, its right end
    broken open and dark, moss on its back and its lamp still burning in a window gone sideways."""
    joint = PALETTE["Stone"][0]
    parts: list[Part] = []
    # The roof, tipped forward off its end.
    parts.append(poly([(46.0, 16.0), (52.0, 34.0), (53.0, 58.0), (47.0, 80.0), (26.0, 66.0), (3.0, 55.0), (1.6, 50.0), (22.0, 34.0)], bevel=3.0, material="Wood", surface="grain", seed=201))
    for x, y0, y1 in ((14.0, 43.0, 59.0), (24.0, 35.0, 65.0), (34.0, 27.0, 71.0), (43.0, 20.0, 77.0)):
        n = max(2, int((y1 - y0) / 7.0))
        for i in range(n):
            y = y0 + (y1 - y0) * (i + 0.5) / n
            parts += p.line([(x, y - 3.2), (x - 2.0, y), (x, y + 3.2)], PALETTE["Wood"][0], 0.55)
    # Its body, lit along its back.
    parts.append(poly([(50.0, 22.0), (90.0, 20.0), (128.0, 19.0), (150.0, 21.0), (157.0, 30.0), (154.0, 38.0), (161.0, 47.0), (155.0, 56.0), (160.0, 66.0), (152.0, 78.0), (100.0, 80.0), (50.0, 78.0), (47.0, 64.0), (46.0, 50.0), (47.0, 34.0)], bevel=8.0, surface="worn", seed=202, **STONE))
    parts.append(ball((152.0, 50.0), 9.0, 25.0, colour=OUTLINE))
    for k, x in enumerate(range(60, 142, 10)):
        parts += p.line([(x, 21.6), (x - 2.2, 36.0), (x - 2.8, 50.0), (x - 2.2, 64.0), (x, 78.4)], joint, 0.5)
        for i in range(5):
            y = 27.0 + i * 11.0 + (k % 2) * 5.0
            if y < 77.0:
                parts += p.line([(x - 2.6, y), (x + 7.4, y)], joint, 0.45)
    # The band where the roof sat.
    parts.append(poly([(47.0, 18.0), (54.0, 17.6), (52.0, 34.0), (51.4, 50.0), (52.0, 66.0), (54.6, 81.6), (47.0, 82.0), (44.4, 66.0), (43.8, 50.0), (44.6, 34.0)], bevel=1.6, surface="worn", seed=203, **STONE))
    # Moss on its back and the crack it got.
    for i, (x, y, rx, ry) in enumerate(((74.0, 21.4, 11.0, 3.4), (90.0, 20.4, 8.0, 2.8), (126.0, 20.2, 10.0, 3.0), (60.0, 23.0, 5.0, 2.2))):
        parts.append(ball((x, y), rx, ry, material="Leaf", colour=PALETTE["Leaf"][0], seam=False))
        parts.append(ball((x - 1.0, y - 0.9), rx * 0.7, ry * 0.5, **flat("Leaf", 1)))
    parts += p.line([(130.0, 21.0), (124.0, 32.0), (128.0, 41.0), (120.0, 53.0), (123.0, 62.0)], OUTLINE, 0.8)
    parts += p.line([(128.0, 41.0), (136.0, 46.0)], OUTLINE, 0.6)
    # The window, on its side, its lamp hanging the wrong way.
    parts.append(ball((92.0, 51.0), 12.6, 10.0, surface="worn", seed=204, **STONE))
    parts.append(ball((92.0, 51.0), 10.4, 7.8, colour=OUTLINE))
    parts.append(ball((92.0, 51.2), 9.0, 6.4, **flat("Fire", 2)))
    parts.append(ball((92.0, 52.2), 5.8, 4.4, **flat("Spark", 1)))
    parts += p.line([(82.0, 51.0), (102.0, 51.0)], OUTLINE, 0.7) + p.line([(92.0, 43.0), (92.0, 59.0)], OUTLINE, 0.7)
    parts.append(box(79.0, 60.0, 105.0, 63.4, **BOARD, seed=205))
    for x, m in ((84.0, "Fire"), (92.0, "Spark"), (100.0, "Fire")):
        parts += p.line([(x, 60.0), (x, 57.0)], PALETTE["Leaf"][1], 0.5)
        parts.append(ball((x, 56.4), 1.9, 1.7, material=m))
    for i, (x, y, w, h, t) in enumerate(((60, 80, 13, 9, .2), (78, 83, 15, 9, -.1), (112, 82, 14, 9, .15), (140, 81, 17, 11, -.2), (160, 80, 12, 9, .4), (169, 84, 9, 6, .1), (164, 70, 9, 8, .7), (34, 78, 10, 7, .4))):
        parts.append(p.chunk(x, y, w, h, t, 206 + i))
    return [sr.moved(part, 0.0, 28.0, 1.0, TOWER_TURN) for part in parts]


BOOT_W, BOOT_H = 88, 92


def giant_boot() -> list[Part]:
    """The other boot (whose, nobody asks): as tall as a house, patched, someone's door in its heel and
    a chimney pipe in its top."""
    leather = dict(material="Wood", surface="pores")
    parts: list[Part] = []
    parts.append(rod((26.0, 20.0), (24.0, 4.0), 2.6, **STONE))
    parts.append(ball((24.0, 4.0), 4.4, 1.8, **STONE))
    parts.append(poly([(10.0, 82.0), (10.0, 88.0), (84.0, 88.0), (85.0, 82.0)], bevel=1.6, material="Stone", raised=True, seed=221))
    parts.append(poly([(8.0, 78.0), (8.0, 90.0), (34.0, 90.0), (34.0, 80.0)], bevel=1.6, material="Stone", raised=True, seed=222))
    parts.append(poly([(12.0, 16.0), (44.0, 13.0), (48.0, 40.0), (56.0, 52.0), (74.0, 58.0), (84.0, 68.0), (85.0, 82.0), (9.0, 83.0), (10.0, 60.0), (14.0, 40.0)], bevel=6.0, seed=223, **leather))
    # Its mouth and turned-down top.
    parts.append(ball((28.4, 15.4), 17.4, 5.0, lean=0.4, colour=OUTLINE))
    parts.append(p.spine([(10.6, 15.6), (17.0, 20.6), (30.0, 21.4), (41.0, 19.0), (46.0, 14.4)], 2.6, 2.6, material="Skin"))
    # Laces, loose and long.
    for i, (x, y) in enumerate(((44.0, 28.0), (45.4, 35.4), (48.4, 42.4), (53.6, 48.6), (61.0, 53.0))):
        parts += p.line([(x - 9.0, y + 3.6), (x + 0.6, y)], PALETTE["Bone"][1], 1.0)
        parts.append(ball((x - 9.4, y + 3.8), 1.3, 1.3, material="Spark"))
    parts += p.line([(44.6, 28.0), (53.0, 24.0), (58.0, 30.0), (55.0, 38.0), (61.0, 44.0)], PALETTE["Bone"][1], 0.9)
    # The toe's cap and the patch.
    parts += p.line([(66.0, 55.8), (63.0, 66.0), (65.0, 82.0)], OUTLINE, 0.6)
    parts.append(poly([(70.0, 66.0), (80.0, 68.0), (79.0, 77.0), (69.0, 76.0)], bevel=0.8, material="Leaf"))
    for a, b in (((71.0, 64.8), (71.4, 67.4)), ((75.4, 65.8), (75.2, 68.4)), ((81.4, 70.4), (78.6, 70.4)), ((81.0, 74.6), (78.2, 74.2)), ((74.0, 78.2), (74.4, 75.4)), ((67.8, 72.0), (70.6, 72.2))):
        parts += p.line([a, b], PALETTE["Bone"][1], 0.4)
    # The door and window of whoever lives there.
    parts.append(poly([(16.0, 82.0), (16.0, 66.0), (18.4, 61.6), (23.0, 60.0), (27.6, 61.6), (30.0, 66.0), (30.0, 82.0)], bevel=0.8, colour=OUTLINE, material="Wood"))
    parts.append(poly([(17.4, 82.0), (17.4, 66.4), (19.6, 62.8), (23.0, 61.6), (26.4, 62.8), (28.6, 66.4), (28.6, 82.0)], bevel=0.8, material="Fire", seed=224))
    parts.append(ball((26.2, 73.0), 1.0, 1.0, material="Spark"))
    parts.append(ball((29.0, 42.0), 6.4, 6.4, material="Wood"))
    parts.append(ball((29.0, 42.0), 4.8, 4.8, **flat("Spark", 1)))
    parts += p.line([(24.0, 42.0), (34.0, 42.0)], OUTLINE, 0.6) + p.line([(29.0, 37.0), (29.0, 47.0)], OUTLINE, 0.6)
    return parts


WARDROBE_W, WARDROBE_H = 72, 84
WARDROBE_FRAMES = 5


def wardrobe(frame: int) -> list[Part]:
    """The wardrobe that came down shut: 0 its doors a crack open and two eyes in the dark, 1 and 2 the
    doors swinging, 3 wide open: his other robes, all the same, and who lives between them; 4 the
    same, blinking."""
    swing = (0.12, 0.45, 0.8, 1.0, 1.0)[frame]
    parts: list[Part] = []
    for x in (17.0, 55.0):
        parts.append(ball((x, 79.0), 3.6, 3.0, material="Wood"))
    parts.append(box(13.0, 14.0, 59.0, 78.0, bevel=1.6, corner=1.4, **BOARD, seed=241))
    parts.append(box(17.0, 20.0, 55.0, 73.0, colour=OUTLINE))
    if frame > 0:
        parts.append(rod((17.0, 24.0), (55.0, 24.0), 0.8, material="Spark"))
        for i, x in enumerate((23.0, 32.0, 41.0, 50.0)):
            hem = 60.0 + (i % 2) * 4.0
            if abs(x - 36.0) < 6.0 and frame >= 3:
                x += -2.4 if x < 36.0 else 2.4
            parts.append(poly([(x - 3.0, 26.0), (x + 3.0, 26.0), (x + 4.8, hem), (x, hem - 1.6), (x - 4.8, hem)], bevel=0.9, material=ROBE))
            parts += p.line([(x - 1.0, 28.0), (x - 1.8, hem - 5.0)], PALETTE[ROBE][2], 0.45)
            parts += stitches([(x - 4.2, hem - 2.0), (x, hem - 3.6), (x + 4.2, hem - 2.0)])
        parts.append(poly([(24.0, 72.4), (25.0, 66.0), (31.0, 65.0), (32.0, 69.0), (37.0, 70.0), (37.0, 72.4)], bevel=0.7, material="Skin"))
    y = 44.0
    for x in (33.6, 38.6):
        if frame == 4:
            parts += p.line([(x - 1.8, y), (x + 1.8, y)], PALETTE["Bone"][1], 0.6)
        else:
            parts.append(ball((x, y), 2.3, 2.5, colour=PALETTE["Bone"][2], seam=False))
            parts.append(ball((x + 0.2, y + 0.5), 1.0, 1.1, colour=OUTLINE, seam=False))
    # The doors: narrower as they swing, then out past the sides.
    for side in (-1.0, 1.0):
        hinge = 36.0 + side * 20.0
        reach = 19.4 * (1.0 - 1.62 * swing)
        inner = hinge - side * reach
        drop = 5.0 * swing
        if abs(reach) < 2.0:
            inner = hinge - side * 2.0
        parts.append(poly([(hinge, 18.6), (inner, 18.6 + drop), (inner, 74.4 + drop), (hinge, 74.4)], bevel=1.0, **BOARD, seed=243))
        if abs(reach) > 8.0:
            mid = (hinge + inner) / 2.0
            half = abs(reach) * 0.28
            for y0, y1 in ((25.0, 44.0), (50.0, 69.0)):
                parts += p.line([(mid - half, y0 + drop / 2), (mid + half, y0 + drop / 2), (mid + half, y1 + drop / 2), (mid - half, y1 + drop / 2), (mid - half, y0 + drop / 2)], PALETTE["Wood"][0], 0.5)
            parts.append(ball((inner + side * 2.0, 47.0 + drop), 1.2, 1.2, material="Spark"))
    parts.append(poly([(9.0, 15.6), (11.0, 10.6), (26.0, 9.4), (36.0, 4.0), (46.0, 9.4), (61.0, 10.6), (63.0, 15.6)], bevel=1.4, **BOARD, seed=242))
    parts.append(ball((36.0, 10.0), 2.8, 2.4, material="Spark", glint=True))
    # What was thrown on its top.
    parts.append(box(14.0, 4.0, 27.0, 10.6, bevel=0.8, material="Fire"))
    parts += p.line([(20.5, 4.0), (20.5, 10.4)], PALETTE["Spark"][1], 0.7)
    return parts


ARCH_W, ARCH_H = 104, 104


def arch() -> list[Part]:
    """The Runekeeper's place: the tower's great window, standing where it landed, its glass gone but
    for a few panes, moss at its feet, and the eldest under it."""
    parts: list[Part] = []
    # The panes left, high in its point.
    for pts, m in (([(33.0, 40.0), (40.0, 27.0), (50.6, 34.0), (46.0, 45.0)], "Ice"), ([(41.4, 25.6), (51.4, 14.6), (51.4, 32.6)], "Spark"),
                   ([(53.4, 15.0), (61.0, 23.6), (53.4, 32.0)], "Fire"), ([(30.6, 45.0), (32.6, 41.6), (45.0, 46.6), (38.0, 57.0), (31.0, 53.0)], "Leaf")):
        parts.append(poly(pts, bevel=0.6, material=m))
    # Its tracery, broken off on the right.
    parts += [rod((52.4, 11.0), (52.4, 44.0), 1.5, **STONE), rod((31.0, 40.0), (52.4, 32.6), 1.2, **STONE), rod((52.4, 32.6), (62.0, 24.0), 1.2, **STONE), rod((52.4, 33.0), (44.0, 50.0), 1.1, **STONE)]
    # The two sides of its point, in blocks, one missing.
    left = [(22.0, 58.0), (24.0, 45.0), (29.6, 32.6), (38.0, 21.6), (49.0, 11.0)]
    right = [(82.0, 58.0), (80.0, 45.0), (74.4, 32.6), (66.0, 21.6), (55.0, 11.0)]
    for side in (left, right):
        parts.append(p.spine(side, 6.0, 5.4, surface="worn", seed=261, **STONE))
        for (x0, y0), (x1, y1) in zip(side, side[1:]):
            mx, my = (x0 + x1) / 2.0, (y0 + y1) / 2.0
            nx, ny = (y1 - y0), -(x1 - x0)
            n = math.hypot(nx, ny)
            parts += p.line([(mx - nx / n * 5.2, my - ny / n * 5.2), (mx + nx / n * 5.2, my + ny / n * 5.2)], PALETTE["Stone"][0], 0.6)
    parts.append(poly([(46.0, 4.0), (58.0, 4.0), (57.0, 18.0), (47.0, 18.0)], bevel=1.4, surface="worn", seed=262, **STONE))
    parts += p.line([(52.0, 7.0), (52.0, 14.6)], PALETTE["Spark"][1], 0.7) + p.line([(49.4, 9.8), (52.0, 7.0), (54.6, 9.8)], PALETTE["Spark"][1], 0.7)
    # Its two posts.
    for x in (22.0, 82.0):
        parts.append(p.column(x - 6.4, x + 6.4, 56.0, 96.0, surface="worn", seed=263 + int(x), **STONE))
        for y in (66.0, 76.0, 86.0):
            parts += p.line([(x - 6.0, y), (x, y + 1.0), (x + 6.0, y)], PALETTE["Stone"][0], 0.5)
        parts.append(box(x - 8.4, 53.6, x + 8.4, 58.6, bevel=1.2, corner=1.0, **STONE, seed=265))
        parts.append(box(x - 9.0, 94.0, x + 9.0, 101.0, bevel=1.4, corner=1.2, **STONE, seed=266))
        parts.append(ball((x + (5.0 if x < 50 else -5.0), 100.4), 5.0, 2.4, **flat("Leaf", 0)))
        parts.append(ball((x + (4.4 if x < 50 else -4.4), 99.6), 3.2, 1.4, **flat("Leaf", 1)))
    # Ivy up the left post.
    parts += p.line([(16.0, 100.0), (20.0, 88.0), (16.6, 78.0), (21.0, 68.0), (18.0, 58.0)], PALETTE["Leaf"][0], 0.8)
    for x, y in ((20.0, 88.0), (16.6, 78.0), (21.0, 68.0), (18.0, 58.0), (17.0, 94.0)):
        parts.append(ball((x, y), 2.2, 1.8, material="Leaf"))
    return parts


# --- the run's gong ------------------------------------------------------------------------------

GONG_W, GONG_H = 44, 48
GONG_AT: Point = (22.0, 23.0)


def gong() -> list[Part]:
    """What chooses the next run: a great dented tray hung in a frame of two broken staffs as a gong,
    a wooden spoon tied to it: hit me."""
    parts: list[Part] = []
    for x in (4.6, 39.4):
        parts.append(rod((x, 45.0), (x + (0.8 if x < 20 else -0.8), 6.0), 1.7, 1.4, **GRAIN, seed=281 + int(x)))
        parts.append(rod((x - 2.2, 45.4), (x + 2.2, 45.4), 1.5, material="Wood"))
    parts.append(p.spine([(3.0, 7.4), (12.0, 5.0), (22.0, 4.4), (32.0, 5.0), (41.0, 7.4)], 1.8, 1.8, **GRAIN, seed=283))
    parts += p.line([(14.4, 6.0), (15.4, 11.4)], PALETTE["Bone"][1], 0.7) + p.line([(29.6, 6.0), (28.6, 11.4)], PALETTE["Bone"][1], 0.7)
    parts.append(ball(GONG_AT, 14.4, 14.4, material="Spark", lean=0.4))
    parts.append(ball(GONG_AT, 11.8, 11.8, material="Spark", colour=PALETTE["Spark"][0], seam=False))
    parts.append(ball(GONG_AT, 9.4, 9.4, material="Oil", colour=OUTLINE, seam=False))
    # Its dents and the shine left on it.
    parts += p.line([(10.6, 18.0), (13.0, 14.0), (16.6, 11.4)], PALETTE["Spark"][2], 0.7)
    parts.append(ball((33.0, 30.0), 1.4, 1.1, **flat("Spark", 0)))
    # The spoon, on its string.
    parts += p.line([(38.6, 12.0), (37.0, 24.0)], PALETTE["Bone"][1], 0.5)
    parts.append(rod((37.0, 24.0), (35.0, 37.0), 1.2, **GRAIN, seed=284))
    parts.append(ball((34.6, 39.0), 3.0, 3.6, lean=0.3, material="Wood"))
    return parts


def _shifted_light(points: list[Point], shade: str, half: float) -> list[Part]:
    return p.line([(GONG_AT[0] + x, GONG_AT[1] + y) for x, y in points], shade, half)


def gong_world() -> list[Part]:
    """The world run's rune on the gong: one open world, a ring crossed by its ways."""
    light = PALETTE["Ice"][1]
    r = 6.4
    parts = _shifted_light([(r * math.cos(math.tau * i / 20), r * math.sin(math.tau * i / 20)) for i in range(21)], light, 0.7)
    parts += _shifted_light([(0.0, -r), (0.0, r)], light, 0.6) + _shifted_light([(-r, 0.0), (r, 0.0)], light, 0.6)
    parts.append(ball(GONG_AT, 2.0, 2.0, material="Ice", colour=PALETTE["Ice"][2], seam=False))
    return parts


def gong_other() -> list[Part]:
    """Any other run's rune: rooms one after another, three squares up a stair."""
    light = PALETTE["Spark"][2]
    parts: list[Part] = []
    for d in (-4.4, 0.0, 4.4):
        h = 2.0
        parts += _shifted_light([(d - h, -d - h), (d + h, -d - h), (d + h, -d + h), (d - h, -d + h), (d - h, -d - h)], light, 0.6)
    return parts


def files() -> dict:
    """The hub's things, by file: what tools/prop_art.py writes with every prop's."""
    c, art = sr.ROOT / "content", sr.ROOT / "art/tilesets/hub"
    emblems = (("brawler", emblem_melee), ("stormcaller", emblem_area), ("marksman", emblem_ranged), ("warden", emblem_summons))
    return {
        c / "props/fire_pit/unlit@2x.png": p.one(lambda: cauldron(False), FIRE_W, FIRE_H),
        c / "props/fire_pit/lit@2x.png": p.one(lambda: cauldron(True), FIRE_W, FIRE_H),
        c / "props/fire_pit/flames@2x.png": p.strip(cauldron_flame, FIRE_FRAMES, FIRE_W, FIRE_H),
        c / "props/armory_stand/idle@2x.png": p.one(stand, STAND_W, STAND_H),
        c / "props/armory_stand/sock@2x.png": p.one(sock, 12, 16),
        c / "props/hub_altar/rug@2x.png": p.one(rug, RUG, RUG),
        c / "props/hub_altar/teapot@2x.png": p.one(teapot, TEAPOT_W, TEAPOT_H),
        c / "props/tome/lectern@2x.png": p.one(lectern, 36, 48),
        c / "props/blueprint_table/table@2x.png": p.one(drawing_table, 72, 52),
        c / "enemies/training_dummy/dummy@2x.png": p.strip(dummy_frame, len(DUMMY_FRAMES), DUMMY_W, DUMMY_H),
        **{c / f"starter_builds/{build}/emblem@2x.png": p.strip(draw, EMBLEM_FRAMES, EMBLEM_W, EMBLEM_H) for build, draw in emblems},
        art / "lantern@2x.png": p.one(lantern, 24, 52),
        art / "washing_line@2x.png": p.one(line_posts, 112, 48),
        art / "washing@2x.png": p.strip(garments, 4, 24, 36),
        art / "heap@2x.png": p.one(heap, HEAP_W, HEAP_H),
        art / "turret@2x.png": p.one(turret, 104, 120),
        art / "tower@2x.png": p.one(fallen_tower, TOWER_W, TOWER_H),
        art / "boot@2x.png": p.one(giant_boot, BOOT_W, BOOT_H),
        art / "wardrobe@2x.png": p.strip(wardrobe, WARDROBE_FRAMES, WARDROBE_W, WARDROBE_H),
        art / "arch@2x.png": p.one(arch, ARCH_W, ARCH_H),
        c / "props/run_switch/gong@2x.png": p.one(gong, GONG_W, GONG_H),
        c / "props/run_switch/world@2x.png": p.light_strip(lambda _frame: gong_world(), 1, GONG_W, GONG_H),
        c / "props/run_switch/other@2x.png": p.light_strip(lambda _frame: gong_other(), 1, GONG_W, GONG_H),
        art / "mouse@2x.png": p.strip(mouse, MOUSE_FRAMES, MOUSE_W, MOUSE_H),
        art / "lost@2x.png": p.strip(lost, LOST, LOST_W, LOST_H),
    }


# --- what lies flat on the ground (tools/ground_dressing.py paints it into the floor) -------------


def plank() -> list[Part]:
    """A shelf board, stepped on (30 x 10)."""
    return [box(1.0, 1.6, 29.0, 8.4, bevel=0.7, corner=0.8, **BOARD, seed=80), ball((3.6, 5.0), 0.7, 0.7, **flat("Wood", 0)), ball((26.4, 5.0), 0.7, 0.7, **flat("Wood", 0))]


def page() -> list[Part]:
    """A page torn out of a book, three lines of it still there (12 x 14)."""
    lines = [box(3.0, y, 3.0 + w, y + 0.6, bevel=0.0, **flat("Stone", 1)) for y, w in ((4.0, 6.0), (6.4, 5.0), (8.8, 3.4))]
    return [poly([(1.6, 1.4), (10.2, 1.4), (10.2, 9.8), (7.8, 12.4), (1.6, 12.4)], bevel=0.4, material="Bone"), *lines]


def hopscotch() -> list[Part]:
    """Hopscotch, scratched into the stones by staffs, who have only the one foot (26 x 62)."""
    chalk = PALETTE["Bone"][0]
    parts: list[Part] = []
    for x, y in ((8, 50), (8, 40), (3, 30), (13, 30), (8, 20), (3, 10), (13, 10)):
        parts += p.line([(x, y), (x + 10, y), (x + 10, y + 10), (x, y + 10), (x, y)], chalk, 0.4)
    parts += p.line([(11, 58), (13, 52.6), (15, 58)], chalk, 0.4)
    return parts


def tally() -> list[Part]:
    """Somebody has been counting hits on the wizard (34 x 14)."""
    parts: list[Part] = []
    for k in range(3):
        x = 2.0 + k * 11.0
        for i in range(4 if k < 2 else 3):
            parts += p.line([(x + i * 2.0, 3.0), (x + i * 2.0 + 0.5, 11.0)], PALETTE["Bone"][0], 0.4)
        if k < 2:
            parts += p.line([(x - 1.2, 9.6), (x + 7.4, 4.2)], PALETTE["Bone"][0], 0.4)
    return parts


def tuft() -> list[Part]:
    """A tuft of the Landing's grass (14 x 10)."""
    parts: list[Part] = []
    for x, dx, h in ((3.0, -1.6, 4.4), (5.4, -0.6, 6.6), (7.6, 0.8, 7.4), (9.6, 1.4, 5.6), (11.4, 2.0, 3.6)):
        parts.append(rod((x, 9.0), (x + dx, 9.0 - h), 0.8, 0.3, **flat("Leaf", 1 if h > 5 else 0)))
    return parts


def tile_ring() -> list[Part]:
    """A dinner plate, broken in three, set in the ground for a flower (16 x 16)."""
    parts = [ball((8.0, 8.0), 6.6, 6.6, material="Bone"), ball((8.0, 8.0), 4.4, 4.4, **flat("Bone", 1)), ring((8.0, 8.0), 5.6, 0.6, material="Water")]
    return parts + p.line([(2.0, 6.0), (7.0, 8.4), (9.0, 14.4)], OUTLINE, 0.5) + p.line([(7.0, 8.4), (13.6, 4.4)], OUTLINE, 0.5)


def dais() -> list[Part]:
    """The Runekeeper's dais: two round steps of old stone, runes worn into the upper one (104 x 104)."""
    c = (52.0, 52.0)
    parts: list[Part] = []
    for r, seed in ((50.0, 301), (38.0, 302)):
        parts.append(ball(c, r, r, colour=OUTLINE, material="Stone", seam=False))
        parts.append(ball(c, r - 1.0, r - 1.0, **flat("Stone", 2)))
        parts.append(ball((c[0] + 0.7, c[1] + 0.9), r - 1.9, r - 1.9, **flat("Stone", 1)))
    for i in range(16):
        a = math.tau * i / 16
        parts += p.line([(52 + 39.4 * math.cos(a), 52 + 39.4 * math.sin(a)), (52 + 48.6 * math.cos(a), 52 + 48.6 * math.sin(a))], PALETTE["Stone"][0], 0.5)
    for i in range(12):
        a = math.tau * (i + 0.5) / 12
        x, y = 52 + 30.0 * math.cos(a), 52 + 30.0 * math.sin(a)
        tx, ty = -math.sin(a), math.cos(a)
        nx, ny = math.cos(a), math.sin(a)
        rune = ([(-2, -3), (-2, 3), (2, 0), (-2, -3)], [(0, -3), (0, 3)], [(-2, 3), (0, -3), (2, 3)], [(-2, -3), (2, 0), (-2, 3)])[i % 4]
        parts += p.line([(x + tx * u + nx * v, y + ty * u + ny * v) for u, v in rune], PALETTE["Spark"][0], 0.55)
    parts += p.line([(52 + 21.0 * math.cos(math.tau * i / 32), 52 + 21.0 * math.sin(math.tau * i / 32)) for i in range(33)], PALETTE["Stone"][0], 0.5)
    return parts


def crumbs() -> list[Part]:
    """Rubble, half sunk (22 x 14)."""
    return [p.chunk(7.0, 8.0, 7.0, 5.0, 0.3, 311), p.chunk(14.6, 6.4, 5.0, 4.0, -0.4, 312), p.chunk(13.0, 10.6, 4.0, 3.0, 0.8, 313)]


def flowers() -> list[Part]:
    """A few pale flowers in the moss (16 x 12)."""
    parts: list[Part] = []
    for x, y, m in ((4.0, 5.0, "Bone"), (8.6, 3.4, "Spark"), (12.0, 7.0, "Bone"), (6.6, 8.8, "Ice")):
        parts += p.line([(x, y), (x + 0.4, y + 2.6)], PALETTE["Leaf"][1], 0.4)
        parts.append(ball((x, y), 1.3, 1.2, material=m, colour=PALETTE[m][2]))
    return parts


# Each flat thing by name: its parts, width and height (world units).
FLAT = {
    "door": lambda: (door(), 24, 44),
    "book_red": lambda: (book("Fire"), 24, 18),
    "book_green": lambda: (book("Leaf"), 24, 18),
    "book_blue": lambda: (book("Mana"), 24, 18),
    "plank": lambda: (plank(), 30, 10),
    "page": lambda: (page(), 12, 14),
    "plate": lambda: (tile_ring(), 16, 16),
    "hopscotch": lambda: (hopscotch(), 26, 62),
    "tally": lambda: (tally(), 34, 14),
    "tuft": lambda: (tuft(), 14, 10),
    "dais": lambda: (dais(), 104, 104),
    "crumbs": lambda: (crumbs(), 22, 14),
    "flowers": lambda: (flowers(), 16, 12),
}


# --- the islets' places ---------------------------------------------------------------------------


def lectern() -> list[Part]:
    """The tome: the wizard's biggest book open on the top of a step ladder (36 x 48)."""
    parts: list[Part] = []
    for a, b, seed in (((12.0, 18.0), (5.0, 45.0), 90), ((24.0, 18.0), (31.0, 45.0), 91)):
        parts.append(rod(a, b, 1.6, **GRAIN, seed=seed))
    for y, w in ((26.0, 9.6), (33.0, 11.4), (40.0, 13.2)):
        parts.append(box(18.0 - w, y - 1.2, 18.0 + w, y + 1.4, bevel=0.6, **BOARD, seed=int(y)))
    parts.append(box(6.0, 16.4, 30.0, 19.4, bevel=0.7, **BOARD, seed=94))
    parts.append(poly([(2.0, 8.0), (18.0, 11.0), (34.0, 8.0), (34.0, 15.4), (18.0, 18.4), (2.0, 15.4)], bevel=0.8, material="Mana"))
    for side in (-1.0, 1.0):
        parts.append(poly([(18.0, 9.6), (18.0 + side * 6.0, 6.0), (18.0 + side * 14.6, 6.8), (18.0 + side * 14.6, 13.6), (18.0 + side * 6.0, 13.0), (18.0, 16.6)], bevel=0.5, material="Bone"))
        for y in (8.4, 10.2, 12.0):
            parts += p.line([(18.0 + side * 4.0, y), (18.0 + side * 12.4, y)], PALETTE["Stone"][2], 0.35)
    parts.append(rod((21.0, 14.0), (22.4, 24.0), 0.9, material="Fire"))
    return parts


def drawing_table() -> list[Part]:
    """The blueprint table: a door laid over two chairs, a plan pinned on it under a boot (72 x 52)."""
    parts: list[Part] = []
    for x, seed in ((14.0, 100), (58.0, 101)):
        for dx in (-6.0, 6.0):
            parts.append(rod((x + dx, 26.0), (x + dx * 1.3, 48.0), 1.7, **GRAIN, seed=seed))
        parts.append(box(x - 8.0, 35.0, x + 8.0, 38.0, bevel=0.6, **BOARD, seed=seed + 2))
    parts.append(box(2.0, 28.0, 70.0, 32.4, bevel=0.8, **BOARD, seed=104))
    parts.append(poly([(7.0, 9.0), (65.0, 9.0), (70.0, 28.6), (2.0, 28.6)], bevel=1.0, **BOARD, seed=105))
    parts.append(poly([(17.0, 11.6), (52.0, 10.8), (55.0, 25.6), (15.0, 26.4)], bevel=0.4, material="Mana"))
    chalk = PALETTE["Ice"][2]
    for pts in ([(24, 14.6), (30, 23.4)], [(27.6, 14.6), (33.6, 23.4)], [(22, 19), (38, 18.4)], [(42, 15), (48, 15), (49, 22), (42, 22), (42, 15)]):
        parts += p.line(pts, chalk, 0.4)
    parts.append(rod((60.0, 6.0), (60.0, 15.0), 2.6, material="Wood"))
    parts.append(rod((59.0, 17.0), (52.4, 17.6), 2.6, material="Wood"))
    parts.append(ball((60.0, 4.6), 3.2, 1.3, colour=OUTLINE))
    parts.append(ball((66.0, 22.0), 1.4, 1.4, material="Spark", glint=True))
    return parts


# --- the small life (gameplay/feel/hub_life.gd) ---------------------------------------------------

MOUSE_W, MOUSE_H = 16, 12
MOUSE_FRAMES = 6


def mouse(frame: int) -> list[Part]:
    """A mouse in a thimble hat: 0 sitting, 1 sniffing, 2 to 5 running (to the right)."""
    run = frame >= 2
    k = math.tau * (frame - 2) / 4.0
    bob = 0.7 * abs(math.sin(k)) if run else 0.0
    y = 8.0 - bob
    parts: list[Part] = p.line([(4.4, y + 1.0), (2.4, y + 0.4 - bob), (1.4, y - 1.6)], PALETTE["Skin"][1], 0.5)
    for i, x in enumerate((5.6, 9.2)):
        dx = 1.4 * math.sin(k + i * math.pi) if run else 0.0
        parts.append(rod((x, y + 1.4), (x + dx, 10.6), 0.6, material="Skin"))
    parts.append(ball((7.2, y), 3.6, 2.5, material="Bone"))
    hy = y - 1.0 - (0.6 if frame == 1 else 0.0)
    parts.append(ball((10.8, hy), 2.2, 1.9, material="Bone"))
    parts.append(ball((9.6, hy - 1.8), 1.3, 1.3, material="Skin"))
    parts.append(ball((11.6, hy - 0.4), 0.5, 0.5, colour=OUTLINE, seam=False))
    parts.append(ball((13.0, hy + 0.3), 0.6, 0.6, material="Fire"))
    parts.append(box(9.8, hy - 4.0, 12.4, hy - 1.7, bevel=0.4, material="Spark"))
    return parts


HEAP_W, HEAP_H = 64, 44


def heap() -> list[Part]:
    """What has not been claimed yet: hats, a boot, books, a clock, a birdcage, a wheel, an umbrella."""
    parts: list[Part] = [ring((50.0, 25.0), 13.0, 2.0, **GRAIN, seed=110)]
    for k in range(4):
        a = math.pi * k / 4
        parts.append(rod((50 + 11 * math.cos(a), 25 + 11 * math.sin(a)), (50 - 11 * math.cos(a), 25 - 11 * math.sin(a)), 0.8, material="Wood"))
    parts.append(rod((8.0, 6.0), (16.0, 30.0), 1.0, **GRAIN))
    parts.append(poly([(8.6, 8.6), (13.0, 9.6), (18.0, 30.0), (12.4, 31.6)], bevel=0.8, material="Fire"))
    parts.append(box(20.0, 7.0, 36.0, 34.0, bevel=1.0, corner=1.6, **BOARD, seed=111))
    parts.append(ball((28.0, 14.6), 6.0, 6.0, material="Bone"))
    parts += p.line([(28.0, 14.6), (28.0, 10.6)], OUTLINE, 0.5) + p.line([(28.0, 14.6), (31.0, 16.4)], OUTLINE, 0.5)
    parts.append(box(24.4, 23.0, 31.6, 32.0, colour=OUTLINE))
    parts.append(ball((28.0, 29.0), 1.8, 1.8, material="Spark", glint=True))
    for x0, y0, x1, m in ((34.0, 34.0, 54.0, "Leaf"), (36.0, 29.6, 52.0, "Fire"), (35.0, 25.4, 50.0, "Mana")):
        parts.append(box(x0, y0, x1, y0 + 4.2, bevel=0.6, material=m))
        parts.append(box(x1 - 2.0, y0 + 0.9, x1 + 0.6, y0 + 3.4, material="Bone"))
    parts.append(ball((14.0, 36.0), 9.0, 5.0, material="Skin", surface="pores", seed=112))
    parts.append(rod((8.0, 29.0), (8.4, 37.0), 2.6, material="Wood"))
    parts.append(rod((8.6, 39.0), (3.6, 39.4), 2.4, material="Wood"))
    parts.append(ball((42.0, 23.6), 8.0, 2.0, lean=0.5, material=ROBE))
    parts.append(poly([(37.0, 23.0), (40.0, 14.6), (46.4, 13.0), (44.0, 17.6), (47.0, 23.0)], bevel=0.8, material=ROBE))
    parts += p.line([(37.4, 21.6), (46.6, 21.6)], PALETTE["Spark"][1], 0.7)
    parts.append(ball((26.0, 38.4), 5.4, 3.0, material="Stone", raised=True))
    parts.append(ball((58.0, 39.0), 3.6, 2.6, material="Water"))
    return parts


# The things that fall down the shaft, one now and then, past the island and on down.
LOST_W, LOST_H = 24, 24
LOST = 4


def lost(which: int) -> list[Part]:
    """0 a hat, 1 a boot, 2 a chair, 3 a rubber duck."""
    if which == 0:
        return [ball((12.0, 17.0), 9.0, 2.6, lean=0.6, material=ROBE), poly([(7.0, 16.0), (10.0, 6.6), (17.4, 4.6), (14.6, 9.6), (17.0, 16.0)], bevel=0.9, material=ROBE), *p.line([(7.6, 14.6), (16.6, 14.6)], PALETTE["Spark"][1], 0.7), *stitches([(4.0, 17.6), (12.0, 18.6), (20.0, 17.0)])]
    if which == 1:
        return [rod((9.0, 4.6), (9.4, 15.0), 3.2, material="Wood"), rod((9.6, 17.6), (17.4, 18.2), 3.0, material="Wood"), ball((9.0, 3.6), 3.4, 1.2, colour=OUTLINE)]
    if which == 2:
        legs = [rod((x, 13.0), (x + dx, 21.6), 1.1, **GRAIN) for x, dx in ((7.0, -1.0), (17.0, 1.0))]
        return [*legs, rod((7.0, 2.6), (7.0, 13.0), 1.2, **GRAIN), rod((17.0, 2.6), (17.0, 13.0), 1.2, **GRAIN), box(6.0, 4.0, 18.0, 8.4, **BOARD, seed=120), box(5.0, 12.0, 19.0, 15.0, **BOARD, seed=121)]
    return [ball((11.0, 16.0), 7.6, 5.0, material="Spark"), ball((15.0, 8.6), 4.4, 4.2, material="Spark"), rod((18.6, 9.4), (21.0, 9.8), 1.2, material="Fire"), ball((16.0, 7.8), 0.8, 0.9, colour=OUTLINE, seam=False), ball((8.6, 15.4), 3.4, 2.4, material="Spark")]


def garments(which: int) -> list[Part]:
    """The washing, a piece at a time, each hung from its top middle (24 x 36): 0 a robe, 1 long
    drawers, 2 a pair of socks, 3 a hat drying point down."""
    if which == 0:
        return [poly([(3, 3), (21, 3), (23, 18), (18.6, 17), (20, 31), (4, 31), (5.4, 17), (1, 18)], bevel=1.0, material=ROBE), *stitches([(4.6, 28.8), (19.4, 28.8)]), box(13.6, 20.0, 17.0, 23.4, bevel=0.4, material="Fire")]
    if which == 1:
        return [poly([(5, 3), (19, 3), (20.4, 29), (14, 29), (12, 15), (10, 29), (3.6, 29)], bevel=0.9, material="Bone"), *[ball((x, 7.0), 1.0, 1.0, **flat("Fire", 1)) for x in (9.0, 15.0)]]
    if which == 2:
        parts: list[Part] = []
        for x in (6.0, 15.0):
            parts += [rod((x, 3.4), (x, 14.0), 1.9, material="Bone"), rod((x, 15.6), (x + 3.4, 17.0), 1.9, material="Fire"), box(x - 1.8, 6.0, x + 1.8, 7.4, **flat("Fire", 0))]
        return parts
    return [poly([(4, 4), (20, 4), (15, 16), (15.6, 23), (12.0, 18)], bevel=0.9, material=ROBE), box(2.0, 2.4, 22.0, 5.2, material=ROBE), *p.line([(5.0, 6.8), (19.2, 6.8)], PALETTE["Spark"][1], 0.7)]


def line_posts() -> list[Part]:
    """The washing line: two broken staffs and the cord between them (112 x 48); the washing itself hangs on
    it a piece at a time (`garments`)."""
    parts: list[Part] = []
    for x, lean, seed in ((8.0, -2.0, 60), (104.0, 2.4, 61)):
        parts.append(ball((x, 45.4), 4.4, 1.9, surface="pores", seed=seed, **STONE))
        parts.append(p.spine([(x, 45.0), (x + lean * 0.4, 26.0), (x + lean, 6.0)], 1.8, 1.3, **GRAIN, seed=seed))
        parts.append(ring((x + lean, 5.0), 4.0, 2.2, **GRAIN))
    return parts + p.line([(8.0 + 96.0 * i / 12.0, 8.0 + 6.0 * math.sin(math.pi * i / 12.0)) for i in range(13)], PALETTE["Bone"][0], 0.4)
