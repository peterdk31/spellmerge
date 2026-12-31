# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The shaft: from the hole in the wizard's carpet straight down through crag, land and all to the hub, the way every
staff fell. It is cut open like the Vaults are; the road crosses it once, on a bridge of planks."""

from __future__ import annotations

import math

import hub_art
import numpy as np
import sprite_rules as sr

from ..paint import INK, X, Y, Canvas, along, curve, edge, hash2, layered_noise, ramp, rgb, shade, small
from ..plan import GRAVEYARD, HUB, HUB_AT, SHAFT, SHAFT_FOOT, SHAFT_HALF, SHAFT_TOP

WELL = ramp("#0e0b1c", "#191430", "#282046", "#3a2f60", "#55467f", "#7a68a6", "#a894cc")
RIM = ramp("#1a1630", "#322c4c", "#50486e", "#7a7198", "#aaa2c4")
SWIRL = ("#e0592f", "#4fd6dc", "#9be04a", "#a44fd0")


def _sides() -> tuple[np.ndarray, np.ndarray]:
    """The well's left and right side at every row: broken stones, wider where it comes out."""
    out = 15 * np.clip((Y - SHAFT_FOOT + 34) / 40, 0, 1) ** 2
    bite = lambda seed: 5 * (hash2(np.floor(Y / 9), Y * 0, seed) - 0.5) + 3 * (layered_noise(Y / 5, Y * 0, seed, 2) - 0.5)  # noqa: E731
    return SHAFT - SHAFT_HALF - out + bite(231), SHAFT + SHAFT_HALF + out + bite(232)


def well() -> np.ndarray:
    left, right = _sides()
    return (X > left) & (X < right) & (Y >= SHAFT_TOP) & (Y < SHAFT_FOOT)


def paint(canvas: Canvas) -> None:
    canvas.place = HUB
    left, right = _sides()
    hole = well()
    solid = canvas.region != 0
    # The broken edge the cut leaves: thick stones in courses, lit on the side the moon is.
    ring = (X > left - 9) & (X < right + 9) & (Y >= SHAFT_TOP) & (Y < SHAFT_FOOT + 6) & ~hole & solid
    row = np.floor(Y / 9)
    canvas.own(ring)
    canvas.lay(ring, shade(0.62 - (X > SHAFT) * 0.26 + (hash2(np.floor((X + np.mod(row, 2) * 6) / 12), row, 233) - 0.5) * 0.4 - (Y - 256) / 1300, RIM))
    canvas.lay(ring & (np.mod(Y, 9) < 1), RIM[0])
    canvas.ink_round(ring | hole)
    canvas.own(hole)
    # Inside it is a well: rings of dressed stone, bent as one looks down on them from above and up from below.
    half = (right - left) / 2
    across = np.clip((X - (left + right) / 2) / half, -1, 1)
    eye = (Y - 430) / 180
    bent = Y + (1 - np.sqrt(np.clip(1 - across**2, 0, 1))) * 13 * eye
    course = np.floor(bent / 11)
    turn = np.arcsin(across) / math.pi * 9 + np.mod(course, 2) * 0.5
    light = 0.42 - np.abs(across + 0.12) ** 2 * 0.30 + (hash2(np.floor(turn), course, 234) - 0.5) * 0.20 + (layered_noise(X / 4, Y / 4, 235, 2) - 0.5) * 0.16
    light += 0.34 * np.clip(1 - (Y - SHAFT_TOP) / 110, 0, 1) + 0.16 * np.clip((Y - 520) / 84, 0, 1)
    canvas.lay(hole, shade(light, WELL, 0.6))
    canvas.lay(hole & ((np.mod(bent, 11) < 1.1) | (np.mod(turn, 1) < 0.13)), WELL[0])
    canvas.lay(hole & ((X < left + 1.5) | (X > right - 1.5)), INK)
    _light(canvas, hole)
    _swirl(canvas, hole)
    _lost(canvas, left, right)
    _draught(canvas)


def _light(canvas: Canvas, hole: np.ndarray) -> None:
    """From the hole over it: warm, and thinner the farther it has to go."""
    down = Y - SHAFT_TOP
    wide = 14 + down * 0.012
    soft = np.clip(1 - np.abs(X - SHAFT) / wide, 0, 1)
    under = (Y >= SHAFT_FOOT) & (Y < HUB_AT[1] - 4) & (canvas.region == 0)
    much = np.floor(soft * 4 + 0.7) / 4 * np.clip(0.42 - down / 1150, 0.10, 1)
    canvas.day += np.where((hole | under)[..., None], much[..., None] * rgb("#ffd9a0"), 0) * 0.62
    canvas.lit(SHAFT, SHAFT_TOP + 2, 74, "#ffb45e", 1.0, 1.0, within=hole, halo=0.10)


def _swirl(canvas: Canvas, hole: np.ndarray) -> None:
    """What carried them down: four ribbons of magic, winding round and round in it, dimmer where they go behind."""
    for i, colour in enumerate(SWIRL):
        at = (Y - SHAFT_TOP) / 27 + i * math.tau / 4
        x = SHAFT + np.sin(at) * (SHAFT_HALF - 6)
        front = np.cos(at) > -0.15
        thick = 1.4 + 2.6 * np.clip(np.cos(at), 0, 1) * (0.35 + 1.1 * layered_noise(Y / 13, Y * 0 + i, 236 + i, 2))
        gap = layered_noise(Y / 40, Y * 0 + i, 240 + i, 2) > 0.27
        ribbon = hole & gap & (np.abs(X - x) < thick) & (Y > SHAFT_TOP + 14)
        canvas.lay(ribbon, rgb(colour), np.where(front, 0.88, 0.32) * (1 - 0.45 * (Y - SHAFT_TOP) / 350))
        core = ribbon & front & (np.abs(X - x + 0.8) < thick - 2.4)
        canvas.lay(core, rgb("#fff3d8"), 0.55)


def _lost(canvas: Canvas, left: np.ndarray, right: np.ndarray) -> None:
    """Ledges where a stone stands out, and what was caught on them on its way down."""
    slipper = [sr.poly([(1, 11), (3, 5), (8, 4), (12, 8), (20, 8), (23, 12), (21, 15), (2, 15)], material="Fire"), sr.ball((7, 6.4), 3.6, 1.8, colour="#14121f"), sr.ball((21, 9), 2.2, 2.2, material="Bone")]
    cup = [sr.ring((16, 9), 3.4, 1.4, material="Bone"), sr.poly([(2, 4), (15, 4), (13, 14), (4, 14)], material="Bone"), sr.ball((8.5, 4), 6.4, 1.8, colour="#6a3a2a")]
    things = ((330, -1, small(slipper, 24, 17, 0.66)), (372, 1, small(cup, 20, 16, 0.66)), (424, -1, small(hub_art.book("Water", 20.0, 14.0), 24, 18, 0.66, 0.2)),
              (520, 1, small(hub_art.lost(0), 24, 24, 0.70)), (556, -1, small(hub_art.lost(3), 24, 24, 0.56)))
    for y, side, body in things:
        wall = float((left if side < 0 else right)[y, 0])
        ledge = (np.abs(Y - y) < 3.4 - np.abs(X - wall) * 0.12) & (np.abs(X - wall) < 15)
        ledge &= (X > wall - 3) if side < 0 else (X < wall + 3)
        canvas.own(ledge)
        canvas.ink_round(ledge)
        canvas.lay(ledge, shade(0.75 - (Y - y + 3) / 9, RIM))
        canvas.stand(body, wall - side * 8, y - 2, flip=side > 0, tint=(0.94, 0.90, 1.0))
    # A root that grew into it.
    far, way = along(curve([(SHAFT + 26, 456), (SHAFT + 12, 462), (SHAFT + 2, 472), (SHAFT - 6, 470)]), 5)
    root = far < 2.4 - way / 30
    canvas.lay(root, rgb("#6a4a44"))
    canvas.lay(edge(root, 0, 1), rgb("#3a2530"))


def _draught(canvas: Canvas) -> None:
    """Under it: something is always on its way down."""
    chair = small(hub_art.lost(2), 24, 24, 0.62, 0.6)
    canvas.stand(chair, SHAFT + 2, 638)
    for x, y, long in ((SHAFT - 12, 612, 12), (SHAFT - 2, 606, 16), (SHAFT + 11, 618, 14)):
        canvas.lay((np.abs(X - x) < 0.6) & (Y > y) & (Y < y + long), rgb("#ffe6c0"), 0.5)


def bridge(canvas: Canvas) -> None:
    """Planks and two ropes over it, where the road goes by."""
    canvas.place = GRAVEYARD
    x0, x1 = SHAFT - 42.0, SHAFT + 42.0
    t = np.clip((X - x0) / (x1 - x0), 0, 1)
    y = 466 + t * 8 + 9 * np.sin(t * math.pi)
    span = (X > x0) & (X < x1)
    deck = span & (np.abs(Y - y) < 5)
    canvas.own(deck)
    plank = np.floor((X - x0) / 7)
    canvas.lay(deck, shade(0.62 - (Y - y) / 26 + (hash2(plank, plank * 0, 244) - 0.5) * 0.35, ramp("#3a2530", "#5c3c3c", "#83584a", "#b27a5a", "#dca878")))
    canvas.lay(deck & (np.mod(X - x0, 7) < 1), INK)
    canvas.lay(deck & (Y > y + 3.4), rgb("#3a2530"))
    canvas.ink_round(deck)
    canvas.dim(well() & (Y > y + 6) & (Y < y + 24), 0.5, "#0b0915")
    for lift, off in ((17, -5), (15, 5)):
        rope = span & (np.abs(Y - (y + off - lift + 5 * np.sin(t * math.pi))) < 0.9)
        canvas.own(rope)
        canvas.lay(rope, rgb("#c49a72") if off > 0 else rgb("#8a6654"))
        for k in range(1, 6):
            px = x0 + (x1 - x0) * k / 6
            py = 466 + k / 6 * 8 + 9 * math.sin(k / 6 * math.pi) + off
            canvas.lay((np.abs(X - px) < 0.6) & (Y > py - lift + 5 * math.sin(k / 6 * math.pi)) & (Y < py - 1), rgb("#8a6654"))
    for px, py in ((x0, 466), (x1, 474)):
        for off in (-5, 5):
            post = (np.abs(X - px) < 2) & (Y > py + off - 20) & (Y < py + off + 2)
            canvas.own(post)
            canvas.lay(post, shade(0.8 - (X - px + 2) / 6, ramp("#3a2530", "#6a4640", "#a8745a", "#dca878")))
            canvas.ink_round(post)
