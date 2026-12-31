# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Who waits on the road, small: each place's boss as it is known, waiting and beaten, and the stray that stands for a
place's mini boss (which one a run rolls is not told ahead). Drawn at half a unit a pixel, as every sprite."""

from __future__ import annotations

import math

import numpy as np
import sprite_rules as sr
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, ring, rod

from .paint import as_array, rgb

BONE = PALETTE["Bone"]
WOOD = dict(material="Wood", surface="grain")
# The whites of their eyes, a hair off the palette's Bone, Ice and Spark: `dark` knows them by it.
WHITE, COLD, GLOW = "#f4f1eb", "#c4f6f3", "#fff3a7"
# One not yet met: the darkest it is, and the light of its eyes.
DARK = (0.07, 0.06, 0.15)
EYE_LIGHT = (1.0, 0.87, 0.45)


def eyes(at: list[tuple[float, float]], r: float, lid: float, shut: bool, white: str = "", brow: str = "") -> list[Part]:
    """Big eyes looking left down the road, a sour lid over each; shut: two crossed strokes each."""
    parts: list[Part] = []
    for i, (x, y) in enumerate(at):
        if shut:
            parts += [rod((x - r * 0.6, y - r * 0.6), (x + r * 0.6, y + r * 0.6), 0.42, colour=OUTLINE, seam=False),
                      rod((x - r * 0.6, y + r * 0.6), (x + r * 0.6, y - r * 0.6), 0.42, colour=OUTLINE, seam=False)]
            continue
        side = 1 if i == 0 else -1
        parts += [ball((x, y), r, r, colour=white or WHITE), ball((x - r * 0.3, y + r * 0.2), r * 0.42, r * 0.46, colour=OUTLINE, seam=False)]
        parts.append(rod((x - r * 1.2, y - r * (0.9 + lid * side)), (x + r * 1.2, y - r * (0.9 - lid * side)), 0.75, colour=brow or BONE[0]))
    return parts


def plaster(x: float, y: float) -> list[Part]:
    return [rod((x - 2.2, y - 1.4), (x + 2.2, y + 1.4), 1.0, material="Skin"), rod((x - 2.2, y + 1.4), (x + 2.2, y - 1.4), 1.0, material="Skin")]


def broom(beaten: bool) -> list[Part]:
    straw = [(9, 20), (25, 20), (29, 32), (26, 31), (24.6, 33), (22, 31.4), (20, 33), (17.4, 31.4), (15, 33), (12.4, 31.2), (10, 33), (5.4, 31.6)]
    parts = [rod((17, 12), (15.4, 2), 1.5, 1.3, seed=1, **WOOD), ring((15.2, 1.9), 1.9, 0.8, material="Stone"),
             poly(straw, material="Spark", surface="strands"), *[rod((11 + k * 3, 21), (8.6 + k * 4.2, 31), 0.35, colour=PALETTE["Wood"][1], seam=False) for k in range(5)],
             box(7, 10.6, 27, 18.4, corner=1.8, seed=3, material="Wood", surface="board"), box(6.6, 18, 27.4, 20.6, corner=1, material="Bone", surface="wrap")]
    return parts + eyes([(13, 14.4), (21, 14.4)], 2.9, 0.3, beaten) + (plaster(24, 11.8) if beaten else [])


def mourner(beaten: bool) -> list[Part]:
    veil = [(17, 2), (24, 5), (26.4, 12), (26, 20), (30, 32), (26, 30.6), (23, 33), (19, 30.8), (15, 33), (11, 30.8), (8, 33), (4, 32), (8, 20), (7.6, 12), (10, 5)]
    parts = [poly(veil, bevel=1.4, material="Ice"), rod((12, 20), (10, 31), 0.6, colour=PALETTE["Ice"][0], seam=False), rod((21, 20), (24, 31), 0.6, colour=PALETTE["Ice"][0], seam=False),
             rod((17, 17), (17, 32), 1.3, material="Bone"), ring((17, 11.6), 7.2, 5, material="Bone"), ball((17, 11.6), 5.2, 5.2, colour=OUTLINE)]
    if beaten:
        return parts + [rod((x - 1.4, 11.4), (x + 1.4, 12.4), 0.5, colour=PALETTE["Ice"][2], seam=False) for x in (14.8, 19.2)] + plaster(23, 7)
    return parts + [ball((x, 12), 1.5, 2.0, colour=COLD, seam=False) for x in (14.6, 19.4)] + [rod((13, 8.6), (15.6, 7.6), 0.5, colour=PALETTE["Ice"][2], seam=False), rod((21, 8.6), (18.4, 7.6), 0.5, colour=PALETTE["Ice"][2], seam=False)]


def castaway(beaten: bool) -> list[Part]:
    top = [(1, 13), (4, 7), (10, 3), (17, 1.6), (24, 3), (30, 7), (33, 13), (28, 14), (25, 12.6), (21, 14.2), (17, 12.8), (13, 14.2), (9, 12.6), (6, 14)]
    parts = [rod((17, 10), (17, 32), 1.3, seed=2, material="Bone"), ball((17, 20), 7, 5.4, material="Wood", surface="grain"),
             poly([(24, 16), (29, 12.6), (28, 18)], material="Leaf"), poly([(9.6, 24), (5, 27), (10.4, 27.6)], material="Leaf"),
             poly(top, bevel=1.2, material="Bone")]
    for a, b, c, d in (((4, 7), (10, 3), (13, 14.2), (6, 14)), ((17, 1.6), (24, 3), (25, 12.6), (17, 12.8))):
        parts.append(poly([a, b, c, d], bevel=0.8, material="Fire", seam=False))
    parts.append(ball((17, 1.7), 1.2, 1.2, material="Spark"))
    return parts + eyes([(14, 19.4), (20.6, 19.4)], 2.7, 0.35, beaten, brow=PALETTE["Leaf"][2]) + (plaster(25, 8) if beaten else [])


def shears(beaten: bool) -> list[Part]:
    parts = [poly([(16, 19), (10.6, 4), (13, 1), (18, 15)], bevel=1.1, material="Bone"), poly([(18, 19), (23.4, 4), (21, 1), (16, 15)], bevel=1.1, material="Bone"),
             ring((10.6, 28), 4.6, 2.4, material="Wood"), ring((23.4, 28), 4.6, 2.4, material="Wood"), rod((16.4, 20), (12.4, 24.4), 1.5, **WOOD), rod((17.6, 20), (21.6, 24.4), 1.5, **WOOD),
             ball((12.6, 18), 4.3, 4.3, material="Wood"), ball((21.4, 18), 4.3, 4.3, material="Wood")]
    parts += eyes([(12.6, 18), (21.4, 18)], 3.1, 0.35, beaten, brow=PALETTE["Leaf"][0])
    return parts + [ball((17, 21.6), 1.7, 1.7, material="Spark")] + (plaster(22, 7) if beaten else [])


def stray(beaten: bool) -> list[Part]:
    """A mini boss: a thick crooked staff with a cracked lantern of a head; beaten, it is snapped in the middle."""
    head = [poly([(10, 9), (6.4, 3), (12, 6.4), (17, 1.4), (22, 6.4), (27.6, 3), (24, 9), (25, 15), (21, 19), (13, 19), (9, 15)], bevel=1.4, seed=4, **WOOD),
            *eyes([(13.4, 12), (20.8, 12)], 2.7, 0.45, beaten, white=GLOW, brow=PALETTE["Wood"][0])]
    if beaten:
        return [rod((17, 33), (16.6, 27), 2.0, 1.8, seed=5, **WOOD), poly([(15, 28), (14.6, 24.6), (16, 26.4), (17, 23.8), (18, 26.2), (18.6, 25), (18.6, 28)], material="Wood"),
                *[sr.moved(p, 32.0, 6.5, 0.92, 0.95) for p in [rod((17, 23), (17, 18), 1.9, seed=6, **WOOD), *head, *plaster(21, 6)]]]
    return [rod((16.4, 33), (17, 18), 2.0, 1.9, seed=5, **WOOD), box(14.6, 21, 19.4, 24, corner=0.8, material="Fire"), *head]


FIGURES = {"broom": broom, "mourner": mourner, "castaway": castaway, "shears": shears, "stray": stray}


def figure(name: str, beaten: bool = False) -> np.ndarray:
    """One of them, its foot the picture's bottom middle; a beaten boss has tipped over on its side."""
    parts = FIGURES[name](beaten)
    if beaten and name != "stray":
        turn = 1.25
        c, s = math.cos(turn), math.sin(turn)
        # Turned about its middle and laid with its lower side on the ground.
        cx, cy = 17.0, 18.0
        parts = [sr.moved(p, 20 - cx * c + cy * s, 22 - cx * s - cy * c, 1.0, turn) for p in parts]
        return _cropped(as_array(sr.draw(parts, 42, 40).pixels))
    return _cropped(as_array(sr.draw([sr.moved(p, 4, 4) for p in parts], 58, 40).pixels))


def _cropped(sprite: np.ndarray) -> np.ndarray:
    held = sprite[..., 3] > 0
    rows, columns = np.flatnonzero(held.any(1)), np.flatnonzero(held.any(0))
    return sprite[rows[0]:rows[-1] + 1, columns[0]:columns[-1] + 1]


def dark(sprite: np.ndarray) -> np.ndarray:
    """Not yet met: one cold dark with a pale edge, only its eyes alight."""
    out = sprite.copy()
    bright = np.any([np.all(np.abs(sprite[..., :3] - rgb(c)) < 0.001, -1) for c in (WHITE, COLD, GLOW)], axis=0)
    grey = sprite[..., :3].mean(-1, keepdims=True)
    out[..., :3] = np.array(DARK) + grey * np.array([0.16, 0.16, 0.30])
    out[..., :3][bright] = np.array(EYE_LIGHT)
    return out
