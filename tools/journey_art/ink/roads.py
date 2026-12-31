# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A place's road over its ground, worn pale."""

from __future__ import annotations

import numpy as np

from .. import plan
from ..paint import X, Y, curve
from .raster import Marks
from .sheet import SEPIA, Sheet, noise, rim


def track(points: list[tuple[float, float]], wide: float, high: float) -> np.ndarray:
    """A band along a line, `wide` to its sides and `high` up and down (it lies flat)."""
    marks = Marks()
    y, x = np.mgrid[-20:21, -20:21]
    marks.stamp(curve(points, 2), np.stack([x[(x / wide) ** 2 + (y / high) ** 2 < 1], y[(x / wide) ** 2 + (y / high) ** 2 < 1]], 1))
    return marks.mask


def road(s: Sheet, place: int, wide: float, colour: str) -> None:
    held = track(plan.ROAD[place], wide * 1.3, wide * 0.8)
    s.bare(held, 0.4)
    s.wash(held, colour, 0.5, 90, 0.3, 0.2, (0, 0))
    s.put(rim(held, ((0, 1), (0, -1))) & (noise(X / 6, Y / 6, 91, 2) > 0.42), SEPIA, 0.9)
