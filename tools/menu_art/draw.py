# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The drawing primitives of the menu's picture: its colours, noise, and shapes as numpy masks and
distances over a grid of points. Places are in layout units (the menu lays out in 640x360), drawn at
`SCALE` art pixels a unit."""

from __future__ import annotations

from typing import Sequence

import numpy as np

import sprite_rules
import staff_art

SCALE = 2

Point = tuple[float, float]


def rgb(colour: str) -> np.ndarray:
    """A `#rrggbb` colour as three numbers 0..1."""
    digits = colour.lstrip("#")
    return np.array([int(digits[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


OUTLINE = rgb(staff_art.OUTLINE)
# Each material's (docs/STYLE.md) shadow, base and light, and the four players' ramps.
PALETTE = {name.lower(): [rgb(c) for c in shades] for name, shades in sprite_rules.PALETTE.items()}
PLAYERS = [[rgb(c) for c in ramp] for ramp in staff_art.RAMPS]


def grid(x0: float, y0: float, width: float, height: float) -> tuple[np.ndarray, np.ndarray]:
    """The places of the art pixels' middles in a box, as X and Y."""
    columns, rows = int(round(width * SCALE)), int(round(height * SCALE))
    return np.meshgrid(x0 + (np.arange(columns) + 0.5) / SCALE, y0 + (np.arange(rows) + 0.5) / SCALE)


# --- noise --------------------------------------------------------------------------------------


def hash2(a: np.ndarray, b: np.ndarray, seed: int = 0) -> np.ndarray:
    """A number 0..1 told by two whole numbers and a seed, the same on every run."""
    a = np.asarray(a).astype(np.int64)
    b = np.asarray(b).astype(np.int64)
    mixed = (a * 374761393 + b * 668265263 + seed * 982451653) & 0x7FFFFFFFFFFF
    mixed = ((mixed ^ (mixed >> 13)) * 1274126177) & 0x7FFFFFFFFFFF
    return ((mixed ^ (mixed >> 16)) & 0xFFFFFF) / 0xFFFFFF


def value_noise(x: np.ndarray, y: np.ndarray, seed: int = 0) -> np.ndarray:
    """Smooth noise 0..1 over a lattice one unit wide."""
    xi, yi = np.floor(x), np.floor(y)
    fx, fy = x - xi, y - yi
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    a, b = hash2(xi, yi, seed), hash2(xi + 1, yi, seed)
    c, d = hash2(xi, yi + 1, seed), hash2(xi + 1, yi + 1, seed)
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def layered_noise(x: np.ndarray, y: np.ndarray, seed: int = 0, octaves: int = 4) -> np.ndarray:
    """`value_noise` with finer layers of half the weight each over it, 0..1."""
    total, weight, weights = 0, 0.5, 0
    for i in range(octaves):
        total = total + weight * value_noise(x * 2**i, y * 2**i, seed + i * 17)
        weights += weight
        weight *= 0.5
    return total / weights


def blur(values: np.ndarray, radius: float) -> np.ndarray:
    """Three box blurs along both axes (near enough a soft round blur)."""
    radius = max(1, int(round(radius)))
    for axis in (0, 1):
        for _ in range(3):
            pad = [(0, 0)] * values.ndim
            pad[axis] = (radius + 1, radius)
            sums = np.cumsum(np.pad(values, pad, mode="edge"), axis=axis)
            n = values.shape[axis]
            upper = np.take(sums, np.arange(2 * radius + 1, 2 * radius + 1 + n), axis=axis)
            lower = np.take(sums, np.arange(0, n), axis=axis)
            values = (upper - lower) / (2 * radius + 1)
    return values


_BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47


def dither(height: int, width: int) -> np.ndarray:
    """The ordered dither's offsets, about -0.5..0.5, tiled over a picture."""
    return np.tile(_BAYER, (height // 4 + 1, width // 4 + 1))[:height, :width]


def banded(values: np.ndarray, steps: int, strength: float = 0.35) -> np.ndarray:
    """`values` (0..1) cut into flat steps, their borders lightly dithered."""
    return np.clip(np.floor(values * steps + 0.5 + dither(*values.shape) * strength) / steps, 0, None)


# --- shapes -------------------------------------------------------------------------------------


def segment(x: np.ndarray, y: np.ndarray, a: Point, b: Point) -> tuple[np.ndarray, np.ndarray]:
    """Each point's distance to the line piece a-b, and how far along it (0..1) its nearest point is."""
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length_squared = dx * dx + dy * dy + 1e-9
    along = np.clip(((x - ax) * dx + (y - ay) * dy) / length_squared, 0, 1)
    return np.hypot(x - ax - along * dx, y - ay - along * dy), along


def in_polygon(x: np.ndarray, y: np.ndarray, corners: Sequence[Point]) -> np.ndarray:
    """The points inside a polygon."""
    inside = np.zeros(x.shape, bool)
    for i, (x1, y1) in enumerate(corners):
        x2, y2 = corners[(i + 1) % len(corners)]
        if y1 == y2:
            continue
        inside ^= ((y1 > y) != (y2 > y)) & (x < (x2 - x1) * (y - y1) / (y2 - y1) + x1)
    return inside


def grown(mask: np.ndarray) -> np.ndarray:
    """A mask grown by one pixel up, down, left and right."""
    out = mask.copy()
    out[1:] |= mask[:-1]
    out[:-1] |= mask[1:]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def facing(x: np.ndarray, y: np.ndarray, z: np.ndarray | float) -> np.ndarray:
    """Surface directions of length one (x right, y down, z toward the viewer), one a point."""
    stacked = np.stack(np.broadcast_arrays(x, y, z), -1).astype(float)
    return stacked / np.linalg.norm(stacked, axis=-1, keepdims=True)
