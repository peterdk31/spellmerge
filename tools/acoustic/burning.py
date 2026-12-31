# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fire made of parts that move apart (the owner, 2026-12-31, of the flames before: "they sound like scratching").
Noise whose every colour opens and shuts together is a stroke, a nail or a brush over something, however it is
coloured. So here each colour goes its own way: `burn_catch` is air taking fire, once, its highs gone first and
nothing coming back after; `burn_breath` a flame burning on, a low body that swells and sinks and never shuts, a
thin hiss over it with swells of its own."""

from __future__ import annotations

import numpy as np

from acoustic import dsp, sharp
from acoustic.dsp import RATE, Buffer

HISS = 1200.0  # Hz: over it a flame's colour is its hiss, which swells apart from its body


def _swells(n: int, rate: float, r: np.random.RandomState) -> Buffer:
    """A curve about 0, most of it within -1 to 1, of overlapping swells that come by chance, about `rate` a second,
    each as long as it likes: no pulse to be heard in it."""
    lead = 3.0 / rate
    seconds, at = n / RATE, -lead
    coarse = 200  # points a second: far finer than any swell
    t = np.arange(int(seconds * coarse) + 2) / coarse
    out = np.zeros(len(t))
    while at < seconds:
        at += r.exponential(1.0 / rate)
        up, down = r.uniform(0.25, 0.8) / rate, r.uniform(0.6, 1.8) / rate
        u = np.where(t < at, (t - at) / up, (t - at) / down)
        out += r.uniform(0.3, 1.0) * np.where(np.abs(u) < 1.0, 0.5 + 0.5 * np.cos(np.pi * u), 0.0)
    out = (out - np.mean(out)) / (2.0 * float(np.std(out)) or 1.0)
    return np.interp(np.arange(n) / RATE, t, np.clip(out, -1.3, 1.3))


def catch(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Air taking fire at once: a soft body round `pitch`, `tilt` dB an octave above it, `last` seconds long; a colour
    dies the sooner the higher it is (`sink`: by how many times an octave), so it closes as it goes and is one breath."""
    low, tilt, last = layer["pitch"] * pitch, layer.get("tilt", -4.0), layer.get("last", 0.25) * time
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for hz, band in zip(sharp.BANDS, sharp.bands(n, r)):
        octave = float(np.log2(hz / low))
        level = dsp.db(tilt * octave if octave > 0.0 else 14.0 * octave)
        out += band * level * np.exp(-6.9 * t / (last * layer.get("sink", 1.35) ** -max(octave, 0.0)))
    return out * dsp.rise(n, 0.004)


def breath(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A flame burning on: a body from `pitch` up, `tilt` dB an octave, that swells `rate` times a second or so, never
    shut (most of it within `depth` dB up and down, a big swell up to twice that); and over it a thin hiss, `hiss` dB
    on the same slope, that swells by itself."""
    low, tilt, rate, depth = layer["pitch"] * pitch, layer.get("tilt", -4.0), layer.get("rate", 1.2) / time, layer.get("depth", 6.0)
    body, thin = _swells(n, rate, r), _swells(n, 1.7 * rate, r)
    out = np.zeros(n)
    for hz, band in zip(sharp.BANDS, sharp.bands(n, r)):
        octave = float(np.log2(hz / low))
        level = tilt * octave if octave > 0.0 else 14.0 * octave
        share = float(np.clip(np.log2(hz / HISS) + 0.5, 0.0, 1.0))  # how much of this colour is hiss
        moved = (1.0 - share) * body + 0.6 * share * thin + 0.45 * _swells(n, 2.0 * rate, r)
        out += band * 10.0 ** ((level + share * layer.get("hiss", 0.0) + depth * moved) / 20.0)
    return out
