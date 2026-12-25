# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Those who fell before, watching from holes in the wall: the game's staff enemies (their drawings
from tools/enemy_parts, drawn finer and given the menu's light), the niches they sit in, and their
eyes' glow and slit."""

from __future__ import annotations

import importlib

import numpy as np

import sprite_rules

from .draw import OUTLINE, PALETTE, blur, facing, layered_noise, rgb
from .sprite import Layer, Sprite

# Each watcher's size (layout units a world unit), in the order they are packed.
WATCHERS = dict(bone_husk=2.1, bone_scepter=1.9, crypt_mite=2.3, spitter=2.0, splinter=2.0, storm_fork=1.9,
                tomb_cudgel=2.0, ember_imp=1.9)
# An enemy's drawing is made this many pixels a world unit, on a canvas this many world units wide and
# high, moved this far into it (its own places reach past its 32 x 32 cell).
ENEMY_DETAIL = 8
CANVAS = (56, 68)
SHIFT = (12, 24)
# The world place of an enemy's drawing that its sprite turns about: the middle of its cell.
MIDDLE = (16, 14)


def enemy_drawing(name: str) -> tuple[np.ndarray, np.ndarray]:
    """An enemy's drawing at `ENEMY_DETAIL`: its colours and which pixels it covers."""
    parts = importlib.import_module("enemy_parts." + name).PARTS.values()
    shapes = [shape for part in parts for shape in part.shapes]
    detail = sprite_rules.DETAIL
    sprite_rules.DETAIL = ENEMY_DETAIL
    try:
        canvas = sprite_rules.draw([sprite_rules.moved(s, *SHIFT) for s in shapes], *CANVAS, outline=False)
    finally:
        sprite_rules.DETAIL = detail
    colour = np.zeros((canvas.height, canvas.width, 3))
    cover = np.zeros((canvas.height, canvas.width), bool)
    for y, row in enumerate(canvas.pixels):
        for x, pixel in enumerate(row):
            if pixel:
                cover[y, x] = True
                colour[y, x] = rgb(pixel)
    return colour, cover


def watcher(name: str, size: float) -> Sprite:
    """An enemy, rounded by its own outline so the light can fall on it."""
    colour, cover = enemy_drawing(name)
    layer = Layer(-29 * size, -39 * size, 58 * size, 70 * size)
    left, top = SHIFT[0] + MIDDLE[0], SHIFT[1] + MIDDLE[1]
    row = np.clip(np.floor((layer.y / size + top) * ENEMY_DETAIL).astype(int), 0, cover.shape[0] - 1)
    column = np.clip(np.floor((layer.x / size + left) * ENEMY_DETAIL).astype(int), 0, cover.shape[1] - 1)
    mask = cover[row, column]
    soft = blur(mask.astype(float), 2.4 * size)
    slope_y, slope_x = np.gradient(soft)
    steepness = 5.2 * size
    layer.put(mask, colour[row, column], facing(-slope_x * steepness, -slope_y * steepness, 0.55))
    return layer.finish((0, 0), 1)


def niche(which: int) -> Sprite:
    """A hole where a stone fell out of the wall."""
    layer = Layer(-40, -34, 80, 68)
    x, y = layer.x, layer.y
    rag = (layered_noise(x * 0.11 + which * 9, y * 0.11, 77 + which, 3) - 0.5) * 0.75
    out = np.hypot(x / 27, y / 25) + rag
    layer.put(out < 1.0, PALETTE["stone"][1] * 0.75, facing(-x / 20, -y / 16, 0.5), part=1)
    layer.put(out < 0.84, rgb("0b0913"), part=2, unlit=True)
    return layer.finish((0, 0), 0)


def glow_eye() -> Sprite:
    """A white eye the menu colours."""
    layer = Layer(-6, -6, 12, 12)
    eye = (layer.x / 3.1) ** 2 + (layer.y / 3.0) ** 2 <= 1
    layer.put(eye, np.ones(3), part=1, unlit=True)
    layer.put(eye & (layer.y > 1.4), np.ones(3) * 0.72, part=1, unlit=True)
    return layer.finish((0, 0), 0)


def slit() -> Sprite:
    """The pupil of a glowing eye."""
    layer = Layer(-6, -6, 12, 12)
    layer.put((abs(layer.x) < 0.8) & (abs(layer.y) < 2.5), OUTLINE, part=1, unlit=True)
    return layer.finish((0, 0), 0)


def sprites() -> dict[str, Sprite]:
    """The watchers, their niches and their eyes."""
    out = {f"foe_{name}": watcher(name, size) for name, size in WATCHERS.items()}
    for which in range(2):
        out[f"niche_{which}"] = niche(which)
    out["glow_eye"] = glow_eye()
    out["slit"] = slit()
    return out
