# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Rooms: a hall, a chamber, a crypt or open air, as impulse responses made from a few early
reflections and a dense tail whose high end dies first, heard differently by each ear."""

from __future__ import annotations

import functools
import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.rooms import ROOMS

BANDS = (90.0, 180.0, 360.0, 720.0, 1440.0, 2880.0, 5760.0)


@functools.lru_cache(maxsize=32)
def response(kind: str, seconds: float, channels: int) -> np.ndarray:
    """The room's impulse response, `(m, channels)`, its whole energy 1 a channel."""
    room = ROOMS[kind]
    m = dsp.size_of(seconds * 1.15 + room.gap)
    t = np.arange(m) / RATE
    ears = []
    shared = dsp.dice(kind, "shared").normal(0.0, 1.0, m)
    for ear in range(channels):
        r = dsp.dice(kind, "ear", ear)
        own = r.normal(0.0, 1.0, m)
        tail = np.zeros(m)
        for hz in BANDS:
            # The low end reaches both ears nearly alike, the high end each its own way.
            alike = 0.75 if hz < 200.0 else 0.35 if hz < 500.0 else 0.0
            mixed = shared * alike + own * math.sqrt(1.0 - alike ** 2)
            band = dsp.equalise(mixed, [{"type": "band", "hz": hz, "q": 1.2}])
            dies = seconds * (room.low if hz < 200.0 else 1.0) / (1.0 + (hz / room.dull) ** 1.2)
            band = band * np.exp(-6.907755 * t / max(dies, 0.05))
            tail += band * dsp.db(-room.tilt * max(0.0, math.log2(hz / 360.0)))
        tail *= np.clip((t - room.gap) / (room.gap * 2.0 + 0.004), 0.0, 1.0) ** 1.5
        early = np.zeros(m)
        for k in range(room.reflections):
            at = room.gap * (0.6 + 4.0 * (k + float(r.uniform(0.2, 0.9))) / room.reflections)
            early[min(m - 1, int(at * RATE))] += (1.0 if r.uniform() < 0.6 else -1.0) * 0.85 ** k * float(r.uniform(0.6, 1.0))
        early = dsp.equalise(early, [{"type": "low", "hz": min(9000.0, room.dull * 1.4)}])
        tail *= math.sqrt((1.0 - room.early) / float(np.sum(tail ** 2)))
        energy = float(np.sum(early ** 2))
        if energy > 0.0:
            tail += early * math.sqrt(room.early / energy)
        ears.append(tail)
    return np.stack(ears, axis=1)


def wet(x: Buffer, kind: str, seconds: float, circular: bool = False) -> Buffer:
    """What the room gives back of `x` (no dry sound in it), in as many channels as `x` has."""
    if x.ndim == 1:
        return dsp.convolve(x, response(kind, seconds, 1)[:, 0], circular)
    h = response(kind, seconds, 2)
    return np.stack([dsp.convolve(x[:, c], h[:, c], circular) for c in (0, 1)], axis=1)
