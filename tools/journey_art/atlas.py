# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Small pictures packed into one: `packed(sprites, wide)` gives the sheet and where each lies in it."""

from __future__ import annotations

import numpy as np

GAP = 2


def packed(sprites: dict[str, np.ndarray], wide: int = 512) -> tuple[np.ndarray, dict[str, list[int]]]:
    """`sprites` (rows, columns, RGBA from 0 to 1) in rows of falling height; each one's [x, y, wide, high]."""
    at, x, y, row = {}, GAP, GAP, 0
    for name in sorted(sprites, key=lambda n: (-sprites[n].shape[0], n)):
        high, broad = sprites[name].shape[:2]
        if x + broad + GAP > wide:
            x, y, row = GAP, y + row + GAP, 0
        at[name] = [x, y, broad, high]
        x, row = x + broad + GAP, max(row, high)
    sheet = np.zeros((y + row + GAP, wide, 4))
    for name, (left, top, broad, high) in at.items():
        sheet[top:top + high, left:left + broad] = sprites[name]
    return as_bytes(sheet), dict(sorted(at.items()))


def as_bytes(pixels: np.ndarray) -> np.ndarray:
    return (np.clip(pixels, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
