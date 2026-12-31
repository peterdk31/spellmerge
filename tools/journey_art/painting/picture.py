# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The journey as a painting under the moon: the world by moonlight, what its lamps add to it, whose each part is, and an
atlas of what moves. What is asleep is worked out by the shader (hud/panels/journey/painting/)."""

from __future__ import annotations

import numpy as np

from ..atlas import as_bytes, packed
from ..paint import HIGH, WIDE, Canvas, blur
from ..plan import CASTLE, CRYPT
from . import castle, crypt, gardens, graveyard, hub, land, parts, shaft, shore, sky

# The size `places.png` is drawn smaller by: it holds only soft edges.
COARSE = 4


def world() -> Canvas:
    """The whole of it, back to front (without the bridge over the shaft: things fall behind that)."""
    canvas = Canvas()
    for paint in (sky.paint, land.paint, crypt.paint, shore.paint, gardens.paint, castle.paint, graveyard.paint, land.roots, shore.falls,
                  shaft.paint, hub.paint, hub.bridge):
        paint(canvas)
    return canvas


def _places(canvas: Canvas) -> np.ndarray:
    """How much each point is each place's, softly: red, green and blue are the Vaults, the graveyard and the shore above,
    the gardens, the castle and the open water below."""
    region = np.stack([blur((canvas.region == place).astype(float), 5) for place in range(CASTLE + 1)], -1)
    region /= region.sum(-1, keepdims=True)
    halves = np.concatenate([region[..., CRYPT:CRYPT + 3], np.stack([region[..., CRYPT + 3], region[..., CASTLE], canvas.water.astype(float)], -1)])
    small = halves.reshape(HIGH * 2 // COARSE, COARSE, WIDE // COARSE, COARSE, 3).mean((1, 3))
    return as_bytes(small)


def draw() -> dict:
    canvas = world()
    sheet, regions = packed(parts.sprites())
    return {"world.png": as_bytes(canvas.day), "lamps.png": as_bytes(canvas.lamps()), "places.png": _places(canvas), "parts.png": sheet, "parts.json": regions}
