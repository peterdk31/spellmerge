# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The road as the game reads it (hud/panels/journey/road.json, `JourneyRoad`): the plan's own numbers, every few pixels."""

from __future__ import annotations

import numpy as np

from . import plan
from .paint import curve

STEP = 6.0


def _points(place: int) -> list[list[float]]:
    """The road through `place`, a point every STEP pixels, its ends kept."""
    line = curve(plan.ROAD[place], 1.0)
    along = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    at = np.linspace(0.0, along[-1], max(int(along[-1] / STEP), 1) + 1)
    return [[round(float(np.interp(d, along, line[:, k])), 1) for k in (0, 1)] for d in at]


def data() -> dict:
    places = []
    for place, (name, title) in plan.NAMES.items():
        mini, boss, figure = plan.WAITING.get(place, (0.0, 0.0, ""))
        places.append({"id": name, "name": title, "road": _points(place), "mini_at": mini, "boss_at": boss, "boss": figure,
                       "label": list(plan.LABELS[place]), "reach": plan.REACH[place]})
    return {"hub_spots": [list(spot) for spot in plan.HUB_SPOTS], "places": places}
