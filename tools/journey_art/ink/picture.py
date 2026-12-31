# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The journey as the wizard's own map: pen and ink with washes on old paper, a place only in pencil until the party
comes to it. `draw` gives the files of art/journey/ink/; hud/panels/journey/ink/ draws with them."""

from __future__ import annotations

import numpy as np

from .. import plan
from ..atlas import as_bytes
from ..paint import X, Y
from . import castle, crypt, gardens, graveyard, margins, parts, shaft, shore, waiters
from .sheet import Sheet, on_table, paper

# In the order they are drawn: what lies nearer over what lies behind.
LAYERS = (graveyard.sky, shore.ember, castle.castle, graveyard.graves, graveyard.hill, crypt.earth, crypt.vaults, shore.sea, shore.cliff,
          gardens.gardens, shaft.shaft, shaft.hub, shore.on_beach, margins.margins)
# So many levels a colour keeps: the grain needs no more, and the files are a third of the size.
LEVELS = 42
# How many strokes the quill makes over a place.
STROKES = 13


def draw() -> dict[str, np.ndarray | dict]:
    """Every file by its name: a picture's pixels, or parts.json's content."""
    ground = paper()
    inked, pencilled = Sheet(ground), Sheet(ground, True)
    for layer in LAYERS:
        layer(inked)
        layer(pencilled)
    atlas, places = parts.atlas()
    wakes = {at: _waking(inked.owner == at, at) for at in range(plan.CRYPT, plan.CASTLE + 1)}
    return {
        "sheet.png": _levelled(on_table(inked.look)),
        "pencil.png": _levelled(on_table(pencilled.look)),
        "places.png": np.repeat((np.maximum(inked.owner, plan.HUB) - plan.HUB)[..., None] * np.uint8(32), 3, -1),
        "parts.png": atlas,
        "parts.json": {
            "parts": places, "stars": {name: list(at) for name, (_, at) in waiters.BEATEN.items()},
            "reach": [0.0, *(wake[0] for wake in wakes.values())], "strokes": [[], *(wake[1] for wake in wakes.values())],
        },
    }


def _levelled(look: np.ndarray) -> np.ndarray:
    return as_bytes(np.round(np.clip(look, 0, 1) * LEVELS) / LEVELS)


def _waking(held: np.ndarray, place: int) -> tuple[float, list[list[int]]]:
    """How far a place reaches from its gate, and where the quill's nib goes as the ink runs out over it: from side to
    side of the front."""
    gate_x, gate_y = plan.ROAD[place][0]
    far = np.hypot(X - gate_x, Y - gate_y)
    reach = float(far[held].max())
    strokes = [[round(gate_x), round(gate_y)]]
    for k in range(STROKES):
        rows, columns = np.nonzero(held & (far > reach * (k + 0.2) / STROKES) & (far < reach * (k + 0.9) / STROKES))
        if len(rows):
            order = np.argsort(rows + columns * 0.001, kind="stable")
            pick = order[int(len(order) * (0.12 if k % 2 else 0.88))]
            strokes.append([int(columns[pick]), int(rows[pick])])
    return round(reach, 1), strokes
