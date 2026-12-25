# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""One thing that knocks again and again: a staff dropped on stone, a dented helm rocking to rest, a
blade's teeth going by. Unlike struck.py's debris (many pieces, each landing once) the knocks are in order,
each a share of the last one's wait after it."""

from __future__ import annotations

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer


def bounces(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """`count` knocks, the second `gap` seconds after the first and each wait `keep` of the last (1 is teeth
    going by, 0.7 a fall coming to rest), each knock `lose` dB under the one before. A thing with two ends
    lands on them in turn: `pitch` `from` and `to`."""
    out = np.zeros(n)
    ends = (layer["pitch"]["from"] * pitch, layer["pitch"].get("to", layer["pitch"]["from"]) * pitch)
    uneven, ring = layer.get("uneven", 0.12), layer.get("ring", 1.0) * time
    at, wait = 0.0, layer["gap"] * time
    for k in range(layer["count"]):
        start = int(at * RATE)
        m = min(n - start, dsp.size_of(0.9 * ring + 0.05))
        if m < 64:
            break
        level = dsp.db(-layer.get("lose", 3.0) * k) * (1.0 - 2.0 * uneven * float(r.uniform()))
        # It never lands on quite the same spot.
        knock = struck.strike(layer["material"], ends[k % 2] * (1.0 + 0.3 * uneven * float(r.uniform(-1.0, 1.0))),
                              layer.get("hardness", 0.55), ring, m, r, layer.get("modes"))
        out[start:start + m] += dsp.ends(knock, 0.0004) * level
        at += wait * (1.0 + uneven * float(r.uniform(-1.0, 1.0)))
        wait *= layer.get("keep", 0.75)
    return out
