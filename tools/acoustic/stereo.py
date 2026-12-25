# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Where a sound stands between the two ears."""

from __future__ import annotations

import math

import numpy as np

from acoustic.dsp import RATE, Buffer


def pan(x: Buffer, side: float) -> Buffer:
    """Mono into stereo at `side` (-1 left to 1 right): a little louder and a hair sooner on that side."""
    angle = (side + 1.0) * math.pi / 4.0
    late = int(round(abs(side) * 0.0006 * RATE))
    left, right = x * math.cos(angle) * math.sqrt(2.0), x * math.sin(angle) * math.sqrt(2.0)
    if late:  # rolled, so a loop stays round; a part ends in silence, so nothing is heard to come round
        left, right = (np.roll(left, late), right) if side > 0 else (left, np.roll(right, late))
    return np.stack([left, right], axis=1)
