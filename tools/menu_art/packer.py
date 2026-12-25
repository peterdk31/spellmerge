# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Packs the sprites into the two atlases (their colours, and their normals) in rows, the tallest
first, with where each lies."""

from __future__ import annotations

import numpy as np

from .sprite import Sprite

WIDTH = 1024
# Clear pixels left round each sprite (one before the first of a row, two between two).
MARGIN = 1
GAP = 2
# Colours are kept to steps of 1/51 and normals to 1/15: what the eye sees of them, a fraction of the
# download.
COLOUR_STEPS = 51
NORMAL_STEPS = 15


def _places(sprites: dict[str, Sprite]) -> tuple[list[tuple[str, int, int]], int]:
    """Where each sprite goes, and the atlas' height (a multiple of 4)."""
    x = y = MARGIN
    row_height = 0
    places = []
    for name in sorted(sprites, key=lambda n: -sprites[n].cover.shape[0]):
        height, width = sprites[name].cover.shape
        if x + width + GAP > WIDTH:
            x = MARGIN
            y += row_height + GAP
            row_height = 0
        places.append((name, x, y))
        row_height = max(row_height, height)
        x += width + GAP
    return places, (y + row_height + GAP + 3) // 4 * 4


def pack(sprites: dict[str, Sprite]) -> tuple[np.ndarray, np.ndarray, dict[str, list[float]]]:
    """The colour atlas (rows, columns, RGBA), the normal atlas (RGB), and each sprite's
    [x, y, width, height, origin x, origin y]."""
    places, atlas_height = _places(sprites)
    colours = np.zeros((atlas_height, WIDTH, 4))
    normals = np.zeros((atlas_height, WIDTH, 3))
    normals[:] = (0.5, 0.5, 0)
    regions: dict[str, list[float]] = {}
    for name, x, y in places:
        sprite = sprites[name]
        height, width = sprite.cover.shape
        box = (slice(y, y + height), slice(x, x + width))
        covered = sprite.cover[..., None]
        colours[box][..., :3] = np.where(covered, sprite.colour, 0)
        colours[box][..., 3] = sprite.cover
        normals[box] = np.where(covered, sprite.normal, (0.5, 0.5, 0))
        regions[name] = [x, y, width, height, round(sprite.origin[0], 1), round(sprite.origin[1], 1)]
    colours[..., :3] = np.round(colours[..., :3] * COLOUR_STEPS) / COLOUR_STEPS
    lit = normals[..., 2:] > 0
    normals = np.where(lit, np.round(normals * NORMAL_STEPS) / NORMAL_STEPS, normals)
    # A lit pixel stays lit however little it faces the viewer.
    normals[..., 2] = np.where(normals[..., 2] > 0, np.maximum(normals[..., 2], 1 / NORMAL_STEPS), 0)
    return (colours * 255 + 0.5).astype("u1"), (normals * 255 + 0.5).astype("u1"), regions
