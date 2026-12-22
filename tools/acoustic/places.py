# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What a place does by itself, heard under the music for hours: a drop falls into a pool, and something
vast stirs far off. Single events with quiet between them, never a bed of noise."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer
from acoustic.paint import breaks, peak

SPACES = 0.35  # the least of a stirring's own length that lies between it and the next
RINGS = 3.0  # seconds, the most that is heard of its answer
LAST_QUIET = 1.6  # seconds at the end where none stirs: a held sound comes round there (render.py folds its last one)


def drip(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """One drop: a tick as it lands, hardly heard; then the hole it made shuts on a little air, and that
    bubble's note, `pitch`, is the drip. `pool` is how deep the water is: 0 wet stone (a tap, no note), 1 a
    cistern (a rounder note, longer, and a second bubble under it)."""
    pool, hz = layer.get("pool", 0.6), layer["pitch"] * pitch
    out = np.zeros(n)
    lands = breaks(n, r, [0.0], [0.25], 2.2 * hz, 4.0 * hz, 0.4) * (0.5 - 0.35 * pool)
    tap = struck.strike("stone", 1.3 * hz, 0.35, 0.5, n, r, 8)
    out += lands + peak(tap) * 0.5 * (1.0 - pool) ** 2
    shuts = r.uniform(0.012, 0.022) * time
    for late, ratio, level in ((0.0, 1.0, 1.0), (r.uniform(0.05, 0.085), r.uniform(0.55, 0.7), 0.45 * pool), (r.uniform(0.11, 0.2), r.uniform(1.3, 1.7), 0.16)):
        note = hz * ratio
        long = float(np.clip(34.0 / note, 0.03, 0.16)) * (0.7 + 0.8 * pool) * time
        start, m = dsp.size_of(shuts + late * time), dsp.size_of(long * 1.4)
        m = min(m, n - start)
        if m < 64:
            continue
        t = np.arange(m) / RATE
        # It climbs a little as the air rises to the top; it swells in two of its own waves, so it has no edge.
        phase = note * (t + 0.10 * t * t / long)
        x = np.sin(2.0 * np.pi * phase) * np.exp(-6.9 * t / long) * dsp.rise(m, 2.0 / note)
        out[start:start + m] += dsp.ends(x, 0.0008) * level * pool ** 0.5
    return out


def stirring(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Something vast and far off, turning: its edges rub, in many small slips that crowd and thin, and the
    whole of it answers at its own low notes. `pitch` is its lowest, now and then a fifth up; it stirs `rate`
    times a second at most, each about `last` long, swelling and sinking away, and its answer (`ring`) dying in
    the quiet after. The first is there soon, however short the sound; no other starts that could not end."""
    out = np.zeros(n)
    last = layer.get("last", 5.0) * time
    wait = time / layer.get("rate", 0.1)
    seconds = n / RATE
    at, first = min(0.6, 0.1 * seconds), True
    while True:
        long = last * r.uniform(0.75, 1.15)
        if not first and at + long > seconds - LAST_QUIET:
            return out
        first = False
        start = int(at * RATE)
        m = min(n - start, dsp.size_of(long + RINGS))
        slips = np.zeros(m)
        t = 0.0
        while t < long:
            u = t / long
            swell = math.sin(math.pi * u ** 0.8) ** 2
            k = int(t * RATE)
            if k < m:
                slips[k] += swell * r.gamma(1.5, 0.6) * r.choice((-1.0, 1.0))
            t += r.exponential(1.0) / (7.0 + 26.0 * swell)
        body = struck.strike(layer.get("material", "iron"), layer["pitch"] * pitch * r.choice((1.0, 1.0, 1.5)), 0.04,
                             layer.get("ring", 0.4), dsp.size_of(RINGS), r, 9)
        x = dsp.convolve(slips, body)
        out[start:start + m] += dsp.ends(x / (float(np.abs(x).max()) or 1.0), 0.05) * dsp.db(-r.uniform(0.0, 5.0))
        at += max(wait, (1.0 + SPACES) * long) * r.uniform(1.0, 1.4)
