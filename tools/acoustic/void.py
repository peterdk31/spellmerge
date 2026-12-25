# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Void: something that is not there, drawing in what is. Everything about it is the wrong way round: a
sound swells out of nothing and stops dead, where a real blow starts at once and dies away. `hollow` is
those breaths, low tones that belong to no chord and lean on each other, with silence after each."""

from __future__ import annotations

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.paint import painted, unit

TONES = ((1.0, 0.0), (1.059, -3.0), (1.414, -5.0), (1.498, -9.0), (2.12, -10.0), (2.83, -15.0), (4.24, -22.0))  # ratio, dB


def _breath(m: int, hz: float, sink: float, cold: float, r: np.random.RandomState) -> Buffer:
    """One: swelling for most of its length as its tones sink, then gone within a hundredth of a second."""
    t = np.arange(m) / m
    out = np.zeros(m)
    down = 2.0 ** (-sink * t ** 2 / 12.0)
    for ratio, level in TONES:
        for side in (-1, 1):  # each tone against another almost its own: a slow beat that never settles
            drift = 1.0 + side * r.uniform(0.002, 0.007) + 0.004 * dsp.wander(m, 3.0, r)
            phase = np.cumsum(hz * ratio * down * drift) / RATE + r.uniform()
            swell = t ** (1.2 + 0.5 * ratio) * (1.0 + 0.35 * dsp.wander(m, 7.0, r))  # the higher, the later
            out += np.sin(2.0 * np.pi * phase) * swell * dsp.db(level)
    if cold > 0.0:  # air going the wrong way, its top opening as it nears
        def drawn(f: float, when: np.ndarray) -> np.ndarray:
            u = np.clip(when * RATE / m, 0.0, 1.0)
            over = np.log2(f / (hz * 3.0 * 2.0 ** (2.6 * u)))
            return -(5.0 * np.abs(over)) - 38.0 * (1.0 - u)
        out = unit(out) + unit(painted(m, r, drawn, 1.0, 14.0, 0.5, 0.5)) * 0.55 * cold
    shut = min(m, dsp.size_of(0.012))
    out[m - shut:] *= 0.5 + 0.5 * np.cos(np.pi * np.arange(1, shut + 1) / shut)
    return out / (float(np.abs(out).max()) or 1.0)


def hollow(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """`rate` breaths a second, each `last` long and followed by its silence; `sink` semitones it is dragged
    down by, `cold` how much air goes with it. In a one-shot the first ends `last` after the start, so a
    blow belongs there (a layer with that `start`)."""
    out = np.zeros(n)
    last, rate = layer.get("last", 0.5) * time, layer.get("rate", 0.5) / time
    at, first = 0.0, True
    while at < n / RATE:
        start, long = int(at * RATE), last if first else last * r.uniform(0.75, 1.3)
        m = dsp.size_of(long)
        x = _breath(m, layer["pitch"] * pitch * (1.0 if first else r.choice((0.89, 1.0, 1.0, 1.122))), layer.get("sink", 3.0),
                    layer.get("cold", 0.5), r) * (1.0 if first else dsp.db(-r.uniform(0.0, 7.0)))
        out[start:start + m] += x[:n - start]
        at += long + max(0.15 * long, (1.0 / rate - last) * r.uniform(0.5, 1.5))
        first = False
    return out
