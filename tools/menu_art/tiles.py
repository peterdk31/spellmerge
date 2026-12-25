# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The tiles the menu's shaders draw with: the stones of the shaft's wall (10 stones round by 8
courses along; R its shade, G how it faces along the shaft, B round it) and two smooth noises (R and
G). Both repeat without a seam."""

from __future__ import annotations

import numpy as np

from .draw import hash2

STONE_SIZE = 1024
STONES_ROUND = 10
COURSES = 8
NOISE_SIZE = 256


def periodic_noise(x: np.ndarray, y: np.ndarray, period_x: int, period_y: int, seed: int,
                   octaves: int = 4) -> np.ndarray:
    """Layered value noise 0..1 that repeats every `period_x` by `period_y` units."""
    total, weight, weights = 0, 0.5, 0
    for i in range(octaves):
        f = 2**i
        xi, yi = np.floor(x * f), np.floor(y * f)
        fx, fy = x * f - xi, y * f - yi
        fx = fx * fx * (3 - 2 * fx)
        fy = fy * fy * (3 - 2 * fy)

        def corner(a: np.ndarray, b: np.ndarray) -> np.ndarray:
            return hash2(a % (period_x * f), b % (period_y * f), seed + i * 17)

        upper = corner(xi, yi) * (1 - fx) + corner(xi + 1, yi) * fx
        lower = corner(xi, yi + 1) * (1 - fx) + corner(xi + 1, yi + 1) * fx
        total = total + weight * (upper * (1 - fy) + lower * fy)
        weights += weight
        weight *= 0.5
    return total / weights


def _places(size: int, width: int, height: int) -> tuple[np.ndarray, np.ndarray]:
    return np.meshgrid((np.arange(size) + 0.5) / size * width, (np.arange(size) + 0.5) / size * height)


def stones() -> np.ndarray:
    """The stone wall's tile (rows, columns, 3)."""
    n, k = STONES_ROUND, COURSES
    u, v = _places(STONE_SIZE, n, k)
    # Courses and joints wander a little.
    course = v + 0.14 * (periodic_noise(u * 0.8, v, 8, k, 1, 3) - 0.5)
    row = np.floor(course) % k
    in_row = course - np.floor(course)
    shifted = u + hash2(row, row * 0, 2) + 0.16 * (periodic_noise(u, v * 2, n, 2 * k, 3, 3) - 0.5)
    column = np.floor(shifted) % n
    in_column = shifted - np.floor(shifted)
    to_bed = np.minimum(in_row, 1 - in_row) * 1.0
    to_head = np.minimum(in_column, 1 - in_column) * 1.35
    to_joint = np.minimum(to_bed, to_head)

    stone = hash2(row * 131 + column, row, 4)
    rough = periodic_noise(u * 3, v * 4, 3 * n, 4 * k, 5, 4)
    fine = periodic_noise(u * 9, v * 12, 9 * n, 12 * k, 6, 3)
    crack = abs(periodic_noise(u * 3, v * 4, 3 * n, 4 * k, 9, 3) - 0.5) < 0.011

    shade = 0.62 + 0.42 * stone
    shade = np.where(stone > 0.86, shade * 1.12, shade)
    shade = shade * np.where(fine > 0.62, 1.16, np.where(fine < 0.4, 0.82, 1))
    shade = np.where(crack & (stone > 0.7), shade * 0.5, shade)
    shade = np.where(to_joint < 0.022, 0.16, np.where(to_joint < 0.034, 0.42, shade))
    shade = np.clip(shade * 0.9, 0, 1)

    bevel_bed = np.clip(1 - to_bed / 0.10, 0, 1) * np.where(in_row > 0.5, 1, -1)
    bevel_head = np.clip(1 - to_head / 0.12, 0, 1) * np.where(in_column > 0.5, 1, -1)
    along = np.clip(0.45 + bevel_bed * 0.55 + (rough - 0.5) * 1.6, -1, 1)
    around = np.clip(bevel_head * 0.55 + (fine - 0.5) * 0.9, -1, 1)
    picture = np.stack([np.round(shade * 31) / 31,
                        np.round((along * 0.5 + 0.5) * 15) / 15,
                        np.round((around * 0.5 + 0.5) * 15) / 15], -1)
    return (np.clip(picture, 0, 1) * 255 + 0.5).astype("u1")


def noise() -> np.ndarray:
    """The noise tile (rows, columns, 3): two noises stretched to the full range; B empty."""
    u, v = _places(NOISE_SIZE, 1, 1)
    first = periodic_noise(u * 8, v * 8, 8, 8, 31, 5)
    second = periodic_noise(u * 5, v * 5, 5, 5, 47, 5)
    first = (first - first.min()) / np.ptp(first)
    second = (second - second.min()) / np.ptp(second)
    return (np.stack([first, second, first * 0], -1) * 255).astype("u1")
