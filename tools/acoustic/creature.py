# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A creature's voice: heavy folds slapping shut, too big to do it evenly, in a long throat. `throat` is one
breath of it: a growl, a roar, a groan or a small thing's yelp, by how low, how big and how rough it is."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.paint import unit
from acoustic.weather import curve

# (Hz, how wide, dB) for a throat as long as a man's, the mouth shut and wide open.
SHUT = ((260.0, 70.0, 0.0), (700.0, 110.0, -14.0), (2100.0, 200.0, -30.0), (3000.0, 280.0, -36.0))
WIDE = ((720.0, 130.0, 0.0), (1150.0, 160.0, -3.0), (2500.0, 260.0, -11.0), (3500.0, 380.0, -17.0))


def throat(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """`pitch` may move over the breath. `size`: how many times a man's its throat is long. `rough`: how
    unevenly the folds shut (a purr of double and triple beats, torn at the top). `gape`: how wide the
    mouth opens at the breath's height, 0 a growl behind teeth, 1 a roar."""
    size, rough, gape = layer.get("size", 1.6), layer.get("rough", 0.5), layer.get("gape", 0.6)
    t = np.arange(n) / RATE
    long = n / RATE
    rises = min(0.25 * long, 0.18 * time)
    shape = np.sin(0.5 * np.pi * np.clip(t / rises, 0.0, 1.0)) ** 1.3 * np.clip((long - t) / (0.45 * long), 0.0, 1.0) ** 0.8
    press = np.clip(shape * (1.0 + 0.16 * dsp.wander(n, 4.0, r) + 0.22 * rough * dsp.wander(n, 17.0, r)), 0.0, 1.3)
    hz = curve(layer["pitch"], n, pitch) * (0.82 + 0.22 * np.minimum(press, 1.1)) * (1.0 + 0.02 * dsp.wander(n, 6.0, r) + 0.03 * rough * dsp.wander(n, 28.0, r))
    phase = np.cumsum(hz) / RATE
    count = np.arange(1, int(phase[-1]) + 1)
    at = np.interp(count, phase, np.arange(n))
    at = np.clip(at + r.normal(0.0, 1.0, len(count)) * (0.012 + 0.07 * rough) * RATE / np.interp(at, np.arange(n), hz), 0, n - 1)
    # Folds this heavy fall into beats of two and three, and slip between them.
    beat = np.where(dsp.wander(n, 2.5, r)[at.astype(int)] > 0.0, count % 2 == 0, count % 3 == 0)
    hard = np.interp(at, np.arange(n), press) * (1.0 - 0.62 * rough * beat) * (1.0 + 0.3 * rough * r.normal(size=len(count)))
    pulses = np.zeros(n + 1)
    first = at.astype(int)
    np.add.at(pulses, first, np.maximum(hard, 0.0) * (1.0 - (at - first)))
    np.add.at(pulses, first + 1, np.maximum(hard, 0.0) * (at - first))
    flap = dsp.size_of(0.0022 * math.sqrt(size))
    pulses = dsp.convolve(pulses[:n], np.hanning(flap + 2)[1:-1] * np.linspace(0.3, 1.0, flap))
    pulses -= np.concatenate([[0.0], pulses[:-1]]) * 0.96
    # The breath between the folds: it only comes in their beat, so it is part of the voice, never a hiss under it.
    open_ = np.convolve(np.maximum(0.0, np.sin(2.0 * np.pi * phase)) ** 2, np.ones(8) / 8)[3:3 + n]
    air = dsp.white(n, r) * open_ * press ** 1.6
    voice = unit(pulses) + unit(air) * (0.10 + 0.38 * rough)
    mouth = gape * np.clip(press, 0.0, 1.0) ** 1.4
    out = np.zeros(n)
    for (low_hz, low_wide, low_db), (high_hz, high_wide, high_db) in zip(SHUT, WIDE):
        shut = dsp.equalise(voice, [{"type": "band", "hz": low_hz / size, "q": low_hz / low_wide}]) * dsp.db(low_db)
        half = dsp.equalise(voice, [{"type": "band", "hz": math.sqrt(low_hz * high_hz) / size, "q": 0.8 * high_hz / high_wide}]) * dsp.db(0.5 * (low_db + high_db))
        wide = dsp.equalise(voice, [{"type": "band", "hz": high_hz / size, "q": high_hz / high_wide}]) * dsp.db(high_db)
        out += shut * np.clip(1.0 - 2.0 * mouth, 0.0, 1.0) + half * (1.0 - np.abs(2.0 * mouth - 1.0)) + wide * np.clip(2.0 * mouth - 1.0, 0.0, 1.0)
    chest = dsp.equalise(pulses, [{"type": "low", "hz": 190.0 / size ** 0.5, "q": 0.8}] * 2)
    return dsp.saturate(unit(out) + unit(chest) * 0.55, 5.0 + 7.0 * rough) * dsp.rise(n, 0.012)
