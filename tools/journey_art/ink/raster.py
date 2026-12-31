# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Strokes as pixels: the marks one dip of the pen leaves, kept as a mask over the picture."""

from __future__ import annotations

import math
from functools import lru_cache
from typing import Sequence

import numpy as np

from ..paint import HIGH, WIDE

Box = tuple[slice, slice]


def box_of(mask: np.ndarray, pad: int = 3) -> Box | None:
    """The part of the picture that holds all of `mask`, `pad` pixels wider (None: it holds nothing)."""
    rows, columns = np.flatnonzero(mask.any(1)), np.flatnonzero(mask.any(0))
    if not len(rows):
        return None
    return slice(max(rows[0] - pad, 0), min(rows[-1] + pad + 1, HIGH)), slice(max(columns[0] - pad, 0), min(columns[-1] + pad + 1, WIDE))


@lru_cache(maxsize=None)
def _disc(radius: float) -> np.ndarray:
    """The pixels of a dot, as steps (x, y) from its middle's."""
    reach = math.ceil(radius)
    y, x = np.mgrid[-reach:reach + 1, -reach:reach + 1]
    held = x * x + y * y <= (radius + 0.25) ** 2
    return np.stack([x[held], y[held]], 1)


# The two finest nibs: one pixel, and two by two.
_HAIR = np.array([[0, 0]])
_FINE = np.array([[0, 0], [-1, 0], [0, -1], [-1, -1]])


class Marks:
    """A mask that lines and dots are drawn into."""

    def __init__(self) -> None:
        self.mask = np.zeros((HIGH, WIDE), bool)

    def stamp(self, points: np.ndarray, nib: np.ndarray) -> None:
        at = (np.floor(points).astype(int)[:, None, :] + nib[None]).reshape(-1, 2)
        held = (at[:, 0] >= 0) & (at[:, 0] < WIDE) & (at[:, 1] >= 0) & (at[:, 1] < HIGH)
        self.mask[at[held, 1], at[held, 0]] = True

    def line(self, points: np.ndarray, widths: Sequence[float] | np.ndarray) -> None:
        """Through `points`, `widths` wide from each to the next."""
        points = np.asarray(points, float)
        steps = np.diff(points, axis=0)
        counts = np.maximum(np.ceil(np.abs(steps).max(1) * 1.5).astype(int), 1)
        which = np.repeat(np.arange(len(steps)), counts)
        share = (np.arange(len(which)) - np.repeat(np.cumsum(counts) - counts, counts)) / counts[which]
        dense = np.concatenate([points[which] + steps[which] * share[:, None], points[-1:]])
        wide = np.asarray(widths, float)[np.r_[which, which[-1]]]
        for low, high, nib in ((0.0, 1.25, _HAIR), (1.25, 2.1, _FINE)):
            held = (wide >= low) & (wide < high)
            if held.any():
                self.stamp(dense[held], nib)
        radii = np.round(wide) / 2.0
        for radius in np.unique(radii[wide >= 2.1]):
            self.stamp(dense[(wide >= 2.1) & (radii == radius)], _disc(float(max(radius, 1.0))))

    def dot(self, x: float, y: float, radius: float) -> None:
        self.stamp(np.array([[x, y]]), _disc(round(max(radius, 0.0) * 2) / 2))
