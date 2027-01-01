#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The unique staffs bosses leave (docs/milestones/kept-staffs.md, "Unique staffs"), each made of what its boss was, in the
player's colour: head sheets and, for one whose face rides its head, its eyes, brows and still picture.

- `broomstick` (Old Broom's): a bundle of gold straw bound on a knobbly shaft with the player's cord.
- `last_word` (the Last Mourner's): her cracked halo round the dark she looked out of, a torn hood of the player's colour
  behind it, on a pale shaft; two pale eyes in the dark.
- `beach_parasol` (the Castaway's): his parasol, open.
- `garden_shears` (the Shears'): the pair of them a little open.
- `weathercock` (the Lightning Rod's): its head from the side, its mane swept back along the rod.
- `crown` (the Favourite's): a king's crown on a white rod, velvet in it.
- `old_hat` (the Wizard's): his hooked hat over his beard, on a black shaft.
- `good_leg` (the Crutch's): a turned wooden leg with a foot of brass, a garter of the player's colour round its calf.

    tools/boss_staff_art.py            # writes every file
    tools/boss_staff_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import shapes  # noqa: E402
import sprite_rules as sr  # noqa: E402
import staff_art  # noqa: E402
from shapes import ball, band, limb, mass, relit  # noqa: E402
from sprite_rules import Part  # noqa: E402
from staff_art import BONE, Canvas  # noqa: E402

STAFFS = sr.ROOT / "content/wizard/staffs"
Point = tuple[float, float]
# A staff along x, its grip at (0, 0), for the player colour named and the side (1 or -1) its loose parts hang to.
Design = Callable[[str, float], list[Part]]

# The four players' ramps, among the materials the rules draw with.
PLAYERS = [f"Player {number + 1}" for number in range(len(staff_art.RAMPS))]
sr.PALETTE.update(zip(PLAYERS, staff_art.RAMPS))
# The Mourner's light: her eyes and the rim of her dark.
SPIRIT = ("#1c6e7c", "#4fd6dc", "#c8f4ee")
DARK = "#14121f"


def _mirrored(side: float, *points: Point) -> list[Point]:
    return [(x, y * side) for x, y in points]


# --- Old Broom's -----------------------------------------------------------------------------------------

BROOM_BUTT = 12.0


def broomstick(player: str, side: float) -> list[Part]:
    at = functools.partial(_mirrored, side)
    line = at((-BROOM_BUTT + 0.5, 0.5), (-7.0, -0.5), (-2.0, 0.4), (3.0, -0.2), (8.0, 0.0))
    parts = [relit(limb(line, [1.15, 1.0, 1.1, 1.05, 1.2], material="Wood"), 0.3, 0.72)]
    parts += [ball(at((-5.6, 0.9))[0], 0.95, 0.8, material="Wood", seam=False), ball(at((3.9, -1.0))[0], 0.9, 0.75, material="Wood", seam=False)]
    # The straw: strands fanning from the binding, the outer ones longer bent, three shades of gold among them.
    strands = 11
    for order in sorted(range(strands), key=lambda n: -abs(n - (strands - 1) / 2)):
        out = (order - (strands - 1) / 2) / ((strands - 1) / 2)
        reach = 20.0 - 2.1 * out * out - (0.9 if order % 3 == 1 else 0.0) + (0.4 if order % 4 == 2 else 0.0)
        points = at((7.0, out * 1.1), (10.5, out * 2.3), (14.5, out * 4.1), (reach, out * 5.4 + (0.35 if order % 2 else -0.3)))
        shade = (0.2, 0.62) if order % 3 == 0 else ((0.62, 0.95) if order % 3 == 1 else (0.42, 0.8))
        parts.append(relit(limb(points, [0.85, 0.95, 0.85, 0.35], material="Spark", seam=order % 2 == 0), *shade))
    # Bound twice: a broad cord in the player's colour at its neck, a thin one where it opens; the knot's two ends hang.
    parts.append(limb(at((7.9, 2.0), (8.2, 0.0), (7.9, -2.0)), [1.55, 1.75, 1.55], material=player))
    parts.append(limb(at((11.5, 3.05), (11.8, 0.0), (11.5, -3.05)), [0.75, 0.9, 0.75], material=player))
    parts.append(limb(at((7.8, 1.6), (6.0, 3.3), (3.4, 3.6), (1.6, 4.8)), [0.95, 0.85, 0.75, 0.6], material=player))
    parts.append(limb(at((7.8, 1.6), (6.9, 4.1), (5.1, 5.6)), [0.95, 0.8, 0.6], material=player))
    parts.append(ball(at((7.7, 1.8))[0], 1.15, 1.15, material=player))
    return parts


# --- the Last Mourner's ----------------------------------------------------------------------------------

WORD_BUTT, FACE_AT, HALO = 12.0, 12.4, 5.5


def last_word(player: str, side: float) -> list[Part]:
    at = functools.partial(_mirrored, side)
    x = FACE_AT
    line = at((-WORD_BUTT + 0.5, 0.0), (-4.0, 0.25), (2.0, -0.2), (7.0, 0.0))
    parts = [relit(limb(line, [0.9, 1.05, 1.1, 1.25], material="Bone"), 0.34, 0.78)]
    parts += [band(line, t, 1.45, 0.55, 0.3, material="Ice", seam=False) for t in (0.06, 0.42, 0.62)]
    # The hood behind the halo: pointed past it, its two torn ends trailing back along the shaft.
    hood = at((20.0, 0.6), (17.4, 4.9), (12.6, 7.3), (8.0, 6.7), (3.4, 7.2), (-2.4, 6.0), (0.9, 4.9), (-0.4, 3.3), (3.3, 3.1), (5.2, 1.4),
              (5.2, -1.4), (2.6, -2.6), (3.7, -3.8), (0.2, -4.9), (4.8, -5.9), (8.4, -6.6), (12.6, -7.2), (17.2, -4.7))
    parts.append(mass(hood, rim=1.5, smooth=False, wobble=0.1, material=player))
    # Its folds.
    parts.append(limb(at((6.4, 5.0), (3.2, 5.6), (0.4, 5.3)), [0.25, 0.4, 0.2], colour=staff_art.RAMPS[PLAYERS.index(player)][0], seam=False))
    parts.append(limb(at((6.6, -4.9), (4.4, -4.9), (2.4, -4.6)), [0.25, 0.4, 0.2], colour=staff_art.RAMPS[PLAYERS.index(player)][0], seam=False))
    # The dark, a thin light round it, and the halo with a piece broken out of it.
    parts.append(ball((x, 0.0), HALO - 0.3, HALO - 0.3, colour=DARK, seam=False))
    parts.append(shapes.clip(ball((x, 0.0), HALO - 0.9, HALO - 0.9, colour=SPIRIT[0], seam=False), lambda px, py: math.hypot(px - x, py) > HALO - 1.45))
    first, last, steps = 0.62, math.tau + 0.1, 20
    ring = at(*((x + math.cos(first + (last - first) * n / steps) * HALO, math.sin(first + (last - first) * n / steps) * HALO) for n in range(steps + 1)))
    parts.append(relit(limb(ring, [0.75, 1.1, 1.15, 1.1, 0.7], material="Bone"), 0.34, 0.8))
    # The clasp that holds it to the shaft.
    parts.append(limb(at((6.2, 1.9), (6.5, 0.0), (6.2, -1.9)), [0.95, 1.15, 0.95], material="Ice"))
    return parts


# --- the Castaway's ------------------------------------------------------------------------------------------


def parasol(player: str, side: float) -> list[Part]:
    """His parasol, open: a dome of the player's colour and white over a bleached pole, a crab-orange knob at its top."""
    at = functools.partial(_mirrored, side)
    line = at((-11.5, 0.2), (-3.0, -0.2), (6.0, 0.1), (19.0, 0.0))
    parts = [relit(limb(line, [1.0, 1.05, 1.0, 0.9], material="Bone"), 0.3, 0.78)]
    parts += [band(line, t, 1.35, 0.7, 0.2, material="Wood", seam=False) for t in (0.03, 0.34)]
    # The struts under it.
    for out in (-1.0, 1.0):
        parts.append(limb(at((6.2, 0.0), (10.4, 6.0 * out)), [0.45, 0.4], smooth=False, material="Wood", seam=False))
    parts.append(ball((6.0, 0.0), 1.1, 1.35, material="Wood"))
    # The cloth: five panels from the top, its hem scalloped.
    top = (19.0, 0.0)
    dome = [(7.4, -11.4), (11.6, -11.0), (15.4, -8.2), (18.0, -4.2), top, (18.0, 4.2), (15.4, 8.2), (11.6, 11.0), (7.4, 11.4)]
    scallops = [(7.4, 11.4), (9.9, 9.0), (9.3, 6.6), (11.1, 3.4), (10.0, 0.0), (11.1, -3.4), (9.3, -6.6), (9.9, -9.0)]
    cloth = mass(at(*(dome + scallops[1:])), rim=2.2, smooth=False, wobble=0.05, material="Bone")
    parts.append(cloth)
    for low, high in (((-12.0, -6.6)), ((-2.3, 2.3)), ((6.6, 12.0))):
        # A panel of the player's colour: what of the cloth lies between two seams that meet at its top.
        def within(px: float, py: float, low: float = low, high: float = high) -> bool:
            over = max(0.0, (top[0] - px) / (top[0] - 8.6)) ** 0.62
            return low * over <= py * side <= high * over
        parts.append(shapes.clip(mass(at(*(dome + scallops[1:])), rim=2.2, smooth=False, wobble=0.05, material=player), within))
    parts.append(ball((19.6, 0.0), 1.2, 1.0, material="Fire"))
    return parts


# --- the Lightning Rod's -----------------------------------------------------------------------------------


def rooster(player: str, side: float) -> list[Part]:
    """The weathercock off its rod, seen from the side: a hooked gold beak, one eye shut tight, spikes of copper over its brow and
    its mane of feathers in the player's colour swept back along the rod."""
    at = functools.partial(_mirrored, side)
    line = at((-11.5, 0.6), (-3.0, 0.8), (4.0, 0.9), (9.0, 0.0))
    parts = [relit(limb(line, [0.9, 1.0, 1.3, 2.9], material="Stone"), 0.25, 0.72)]
    parts += [band(line, t, 1.5, 0.6, 0.25, material="Spark", seam=False) for t in (0.05, 0.16, 0.27)]
    # The mane, over its back: long feathers, the farthest out drawn first.
    for root, mid, tip in (((12.4, -3.6), (8.2, -9.6), (1.6, -10.4)), ((11.0, -3.0), (6.0, -7.6), (-1.0, -7.4)), ((9.6, -2.0), (4.4, -5.0), (-2.6, -4.2)),
                           ((10.0, 2.6), (6.4, 4.8), (1.8, 5.0))):
        parts.append(limb(at(root, mid, tip), [2.0, 1.75, 0.3], material=player))
    # The crest: four spikes over the brow, the tallest in the middle.
    for foot, tip in (((10.4, -3.0), (9.4, -8.2)), ((11.8, -3.6), (12.2, -10.0)), ((13.4, -3.4), (15.2, -9.2)), ((14.6, -2.6), (17.6, -6.8))):
        parts.append(limb(at(foot, tip), [1.15, 0.2], smooth=False, material="Spark"))
    # The head and its throat.
    parts.append(mass(at((7.4, -1.6), (9.4, -4.2), (13.0, -4.7), (16.0, -3.0), (16.6, 0.2), (14.4, 2.9), (10.6, 3.5), (7.6, 2.4)), rim=2.2, wobble=0.12, material="Fire"))
    # The beak, hooked down, a line where it opens.
    parts.append(mass(at((15.4, -2.4), (18.4, -1.9), (20.6, 0.2), (20.9, 3.0), (19.0, 1.7), (15.6, 2.0)), rim=1.1, smooth=False, wobble=0.0, material="Spark"))
    parts.append(limb(at((15.8, 0.6), (19.0, 0.8)), [0.25, 0.2], smooth=False, colour=DARK, seam=False))
    # The wattle, and the shut eye under its brow.
    parts.append(ball(at((14.6, 3.9))[0], 1.2, 1.5, material="Blood" if "Blood" in sr.PALETTE else "Fire"))
    parts.append(limb(at((11.4, -1.6), (12.8, -0.4), (14.6, -0.7)), [0.45, 0.5, 0.4], colour=DARK, seam=False))
    parts.append(limb(at((11.0, -3.2), (14.9, -2.1)), [0.4, 0.4], smooth=False, colour=DARK, seam=False))
    return parts


# --- the Favourite's ---------------------------------------------------------------------------------------


def crown(player: str, side: float) -> list[Part]:
    """His crown on a white rod: five gold points with a pearl each, a cap of the player's velvet in it, a ruff under it."""
    at = functools.partial(_mirrored, side)
    line = at((-11.5, 0.0), (-3.0, 0.15), (4.0, -0.1), (8.0, 0.0))
    parts = [relit(limb(line, [0.9, 1.05, 1.1, 1.3], material="Bone"), 0.32, 0.78)]
    parts += [band(line, t, 1.5, 0.6, 0.0, material="Spark", seam=False) for t in (0.04, 0.3, 0.38)]
    parts.append(ball((-11.8, 0.0), 1.4, 1.4, material="Spark"))
    # A sash of the player's colour under the ruff, its two ends hanging.
    parts.append(limb(at((5.2, 2.0), (5.4, 0.0), (5.2, -2.0)), [1.15, 1.3, 1.15], material=player))
    parts.append(limb(at((5.2, 1.8), (3.0, 3.6), (0.2, 3.7), (-1.8, 5.2)), [1.0, 0.95, 0.85, 0.6], material=player))
    parts.append(limb(at((5.2, 1.8), (4.2, 4.6), (2.0, 6.2)), [1.0, 0.85, 0.6], material=player))
    # The ruff: a row of white folds.
    for n in range(7):
        across = (n - 3) * 1.55
        parts.append(ball(at((8.3 - 0.06 * across * across, across))[0], 1.35, 1.2, material="Bone"))
    # The velvet behind the points, and the points.
    parts.append(mass(at((10.0, -5.4), (15.8, -6.6), (18.2, -3.6), (18.8, 0.0), (18.2, 3.6), (15.8, 6.6), (10.0, 5.4)), rim=2.0, wobble=0.08, material=player))
    band_line = [(9.6, -5.5), (12.4, -6.1), (18.6, -9.6), (13.6, -4.7), (19.8, -5.2), (13.4, -2.2), (20.4, 0.0), (13.4, 2.2), (19.8, 5.2), (13.6, 4.7), (18.6, 9.6), (12.4, 6.1), (9.6, 5.5)]
    parts.append(mass(at(*band_line), rim=1.2, smooth=False, wobble=0.04, material="Spark"))
    for x, y in ((18.6, -9.6), (19.8, -5.2), (20.4, 0.0), (19.8, 5.2), (18.6, 9.6)):
        parts.append(ball(at((x, y))[0], 0.95, 0.95, material="Bone"))
    parts.append(ball((11.7, 0.0), 1.35, 1.35, material="Ice"))
    for out in (-1.0, 1.0):
        parts.append(ball(at((11.4, 3.7 * out))[0], 0.85, 0.85, material="Void"))
    return parts


# --- the Shears' -------------------------------------------------------------------------------------------


def shears(player: str, side: float) -> list[Part]:
    """The pair of them a little open: two pale blades on a gold pin, the wooden bows behind it, bound in the player's cloth."""
    at = functools.partial(_mirrored, side)
    line = at((-11.5, 0.0), (-4.0, 0.2), (3.0, 0.0))
    parts = [relit(limb(line, [1.0, 1.1, 1.3], material="Wood"), 0.28, 0.72)]
    for out in (-1.0, 1.0):
        # A bow: a ring of wood beside the shaft.
        ring = at(*((3.6 + 2.9 * math.cos(math.tau * n / 12), (3.5 + 2.5 * math.sin(math.tau * n / 12)) * out) for n in range(13)))
        parts.append(relit(limb(ring, [0.95, 0.95], material="Wood"), 0.25, 0.7))
        parts.append(limb(at((6.3, 2.4 * out), (9.6, 0.2 * out)), [1.1, 1.0], smooth=False, material="Wood"))
    # The far blade is darker, the near one lit, each with its cutting edge toward the other.
    for out, light in ((-1.0, (0.2, 0.6)), (1.0, (0.45, 0.92))):
        blade = at((8.2, -1.6 * out), (10.4, 2.6 * out), (13.8, 6.0 * out), (20.8, 7.4 * out), (17.6, 3.6 * out), (13.4, 0.9 * out), (10.4, -2.0 * out))
        parts.append(relit(mass(blade, rim=1.3, smooth=False, wobble=0.03, material="Bone"), *light))
    parts.append(ball((10.0, 0.0), 1.45, 1.45, material="Spark"))
    # The cloth: wound under the bows, two ends hanging.
    parts.append(limb(at((-0.2, 1.7), (0.1, 0.0), (-0.2, -1.7)), [1.2, 1.35, 1.2], material=player))
    parts.append(limb(at((1.7, 1.6), (1.9, 0.0), (1.7, -1.6)), [0.9, 1.0, 0.9], material=player))
    parts.append(limb(at((-0.2, 1.6), (-2.2, 3.4), (-5.0, 3.5), (-7.0, 4.8)), [1.0, 0.95, 0.85, 0.6], material=player))
    parts.append(limb(at((-0.2, 1.6), (-1.2, 4.2), (-3.2, 5.8)), [1.0, 0.85, 0.6], material=player))
    return parts


# --- the Wizard's ------------------------------------------------------------------------------------------

NIGHT = "Night"
sr.PALETTE[NIGHT] = ("#14121f", "#2c2547", "#54487e")


def wizard_staff(player: str, side: float) -> list[Part]:
    """His hat on a black shaft: tall, its point hooked over and back, the player's band on it, his white beard under the brim."""
    at = functools.partial(_mirrored, side)
    line = at((-11.5, 0.0), (-4.0, 0.2), (2.0, -0.1), (8.0, 0.0))
    parts = [limb(line, [0.95, 1.05, 1.1, 1.2], material=NIGHT)]
    # Eyes awake along it, as in his robe.
    for x, y in ((-9.4, 0.3), (-6.2, -0.2), (-3.0, 0.3)):
        parts.append(ball(at((x, y))[0], 0.42, 0.42, colour=staff_art.BONE[2], seam=False))
    # The beard, parted over the shaft, longest in the middle.
    parts.append(mass(at((8.4, 2.9), (4.6, 3.3), (0.6, 2.2), (-3.4, 0.6), (-0.4, -0.4), (-1.0, -1.5), (3.2, -2.5), (8.4, -2.9)), rim=1.5, wobble=0.1, material="Bone"))
    for out in (-1.1, 0.6, 1.7):
        parts.append(limb(at((7.4, out), (4.4, out * 1.1), (1.4, out * 0.6)), [0.3, 0.35, 0.15], colour=staff_art.BONE[0], seam=False))
    # The hat: the cone bending over to its hook, then the brim, wider than all of it.
    parts.append(limb(at((8.6, 0.0), (13.0, -0.3), (17.0, -1.4), (19.0, 1.2), (17.6, 4.8), (14.4, 7.2)), [4.4, 3.5, 2.5, 1.9, 1.3, 0.4], material=NIGHT))
    parts.append(limb(at((9.9, 4.2), (10.4, 0.0), (9.9, -4.2)), [1.3, 1.45, 1.3], material=player))
    parts.append(mass(at((7.2, -8.0), (8.8, -4.0), (9.4, 0.0), (8.8, 4.0), (7.2, 8.0), (6.4, 4.2), (7.0, 0.0), (6.4, -4.2)), rim=0.9, wobble=0.06, material=NIGHT))
    return parts


# --- the Crutch's ------------------------------------------------------------------------------------------


def good_leg(player: str, side: float) -> list[Part]:
    """A turned wooden leg, held by its knee: rings and a swelling calf down to an ankle, and a foot of brass at its end, its
    toe to one side; a garter of the player's colour tied round the calf."""
    at = functools.partial(_mirrored, side)
    # The shaft over the knee, and the knob it ends in.
    parts: list[Part] = [relit(limb(at((-11.0, 0.0), (-3.0, 0.0)), [1.15, 1.25], material="Wood"), 0.25, 0.7)]
    parts.append(ball((-11.6, 0.0), 1.7, 1.7, material="Wood"))
    # The knee, a collar to either side of it; the calf, fuller behind than before, and the ankle.
    parts.append(relit(mass(at((3.0, -1.5), (5.6, -3.4), (9.0, -3.5), (12.6, -1.9), (16.0, -1.3), (16.0, 1.3), (12.0, 1.7), (8.0, 2.3), (5.0, 2.2), (3.0, 1.5)), rim=1.6, wobble=0.0, material="Wood"), 0.3, 0.8))
    parts.append(ball((0.6, 0.0), 2.3, 2.3, material="Wood"))
    for x, wide in ((-2.0, 2.0), (3.0, 2.1)):
        parts.append(limb(at((x, -wide), (x, wide)), [0.8, 0.8], smooth=False, material="Wood"))
    # The garter: a band round the calf, its knot behind and two ends that hang.
    parts.append(limb(at((6.4, 4.6 * -1.0 - 0.2), (4.0, -6.6), (1.6, -6.9)), [0.9, 0.8, 0.55], material=player))
    parts.append(limb(at((6.8, -4.6), (5.6, -7.2), (3.9, -8.6)), [0.9, 0.75, 0.5], material=player))
    parts.append(limb(at((7.0, -3.7), (7.4, 0.0), (7.0, 2.7)), [1.5, 1.6, 1.5], material=player))
    parts.append(ball(at((7.0, -4.2))[0], 1.4, 1.4, material=player))
    # The foot of brass: a collar at the ankle, the heel behind, the sole flat across the end, the toe long and rounded.
    foot = at((14.6, -1.9), (17.4, -2.9), (20.0, -3.6), (20.4, -1.0), (20.2, 3.0), (20.4, 8.0), (19.6, 11.6), (17.6, 12.5), (16.5, 11.0), (16.9, 7.5), (16.4, 4.4), (14.6, 2.1))
    parts.append(mass(foot, rim=1.7, wobble=0.0, material="Spark"))
    # Its heel, a dark sole's step under it, and the two collars of the ankle.
    parts.append(mass(at((20.2, -3.7), (22.4, -3.5), (22.3, 0.2), (20.2, 0.6)), rim=0.8, smooth=False, wobble=0.0, material="Wood"))
    parts.append(limb(at((20.9, 4.2), (20.9, 8.2), (20.0, 11.4)), [0.75, 0.8, 0.6], material="Wood"))
    for x, wide in ((12.9, 1.7), (14.9, 2.3)):
        parts.append(limb(at((x, -wide), (x, wide)), [0.85, 0.85], smooth=False, material="Spark"))
    return parts


# --- sheets ------------------------------------------------------------------------------------------------

DESIGNS: dict[str, Design] = {
    "broomstick": broomstick, "last_word": last_word, "beach_parasol": parasol, "weathercock": rooster, "crown": crown,
    "garden_shears": shears, "old_hat": wizard_staff, "good_leg": good_leg,
}


@functools.cache
def head(name: str) -> Canvas:
    side = staff_art.FRAME * sr.DETAIL
    sheet = Canvas(side * staff_art.DIRECTIONS, side * len(PLAYERS))
    for row, player in enumerate(PLAYERS):
        for direction in range(staff_art.DIRECTIONS):
            way = direction * math.tau / staff_art.DIRECTIONS
            # Mirrored where it points left, so what hangs off it hangs down.
            hangs = -1.0 if math.cos(way) < -0.01 else 1.0
            parts = shapes.turned(DESIGNS[name](player, hangs), (0.0, 0.0), way, staff_art.GRIP)
            sheet.blit(sr.draw(parts, staff_art.FRAME, staff_art.FRAME), direction * side, row * side)
    return sheet


# The Last Word's face, in art pixels: an eye slanting down and out, the left one (the right one mirrored), its shut line.
FACE_FRAME, FACE_MIDDLE = (10, 10), (5.0, 5.0)
EYE = ("..oo", ".ooo", "oooo", "ooo.")
SHUT = ("...-", ".--.", "-...")
EYES_LEFT, EYES_RIGHT, EYES_TOP = 4, 12, 9
# Each mood's brows (Face.Mood: neutral, raised, angry, furious, worried): the left one's row by column.
BROWS = ((6, 6, 5, 5), (5, 5, 4, 4), (5, 5, 6, 7), (5, 6, 7, 7), (7, 6, 5, 4))


def _stamp(canvas: Canvas, rows: tuple[str, ...], left: int, top: int, colour: str, mirrored: bool) -> None:
    for y, row in enumerate(rows):
        for x, mark in enumerate(reversed(row) if mirrored else row):
            if mark != ".":
                canvas.pixels[top + y][left + x] = colour


def _eyes(canvas: Canvas, at: int) -> None:
    for left, mirrored in ((EYES_LEFT, False), (EYES_RIGHT, True)):
        if at == staff_art.EYE_COLUMNS - 1:
            _stamp(canvas, SHUT, left, EYES_TOP + 1, SPIRIT[1], mirrored)
            continue
        over, down = at % 3 - 1, at // 3 - 1
        _stamp(canvas, EYE, left + over, EYES_TOP + down, SPIRIT[2], mirrored)


def _brows(canvas: Canvas, mood: int) -> None:
    for x, y in enumerate(BROWS[mood]):
        canvas.pixels[y][EYES_LEFT + x] = SPIRIT[1]
        canvas.pixels[y][EYES_RIGHT + 3 - x] = SPIRIT[1]


def _strip(count: int, draw: Callable[[Canvas, int], None]) -> Canvas:
    wide, high = (side * sr.DETAIL for side in FACE_FRAME)
    out = Canvas(wide * count, high)
    for at in range(count):
        frame = Canvas(wide, high)
        draw(frame, at)
        out.blit(frame, at * wide, 0)
    return out


def still() -> Canvas:
    """The Last Word's head sheet with its face on it, looking ahead: for a picture over which no face is drawn."""
    drawn = head("last_word")
    sheet = Canvas(0, 0)
    sheet.width, sheet.height, sheet.pixels = drawn.width, drawn.height, [list(row) for row in drawn.pixels]
    face = Canvas(*(side * sr.DETAIL for side in FACE_FRAME))
    _eyes(face, 4)
    _brows(face, 4)
    for row in range(len(PLAYERS)):
        for direction in range(staff_art.DIRECTIONS):
            way = direction * math.tau / staff_art.DIRECTIONS
            middle = (staff_art.GRIP[0] + math.cos(way) * FACE_AT, staff_art.GRIP[1] + math.sin(way) * FACE_AT)
            left, top = (round((middle[axis] - FACE_MIDDLE[axis]) * sr.DETAIL) for axis in (0, 1))
            sheet.blit(face, direction * staff_art.FRAME * sr.DETAIL + left, row * staff_art.FRAME * sr.DETAIL + top)
    return sheet


def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        **{STAFFS / name / "head@2x.png": functools.partial(head, name) for name in DESIGNS},
        STAFFS / "last_word/still@2x.png": still,
        STAFFS / "last_word/eyes@2x.png": functools.partial(_strip, staff_art.EYE_COLUMNS, _eyes),
        STAFFS / "last_word/brows@2x.png": functools.partial(_strip, len(BROWS), _brows),
    }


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
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/boss_staff_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
