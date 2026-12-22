# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Air and water: sounds that go on, made of chance. Rushing air is noise shaped by gusts; water sings by
its bubbles. For beds and gusts: a sound that should be known by its events (fire, ice, an arc) is made
of events (paint.py), as a steady noise is only ever heard as wind or static."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer


def curve(value: object, n: int, scale: float = 1.0) -> Buffer:
    """A number, or {"from", "to", "curve"}, as a value a sample (exponential; `arch` goes there and back)."""
    if not isinstance(value, dict):
        return np.full(n, float(value) * scale)
    start = float(value["from"])
    end = float(value.get("to", start))
    u = np.linspace(0.0, 1.0, n)
    if value.get("curve") == "arch":
        u = np.sin(np.pi * u)
    elif value.get("curve") == "fall":  # most of the way at once, then slowly
        u = 1.0 - (1.0 - u) ** 3
    return start * (end / start) ** u * scale


def _unit(x: Buffer) -> Buffer:
    """Scaled so its loudest stretches are about full scale, whatever its band."""
    level = math.sqrt(float(np.mean(x * x)))
    return x * (0.3 / level) if level > 0.0 else x


def air(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Moving air: two bands of noise that wander apart about `pitch`, in gusts."""
    centre = curve(layer["pitch"], n, pitch)
    q = layer.get("focus", 0.9)
    gust, rate = layer.get("gust", 0.4), layer.get("rate", 6.0) / time
    out = np.zeros(n)
    for ratio, level in ((1.0, 1.0), (1.9, 0.45), (0.5, 0.7)):
        drift = 2.0 ** (0.35 * gust * dsp.turbulence(n, rate * 0.6, r))
        band = _unit(dsp.sweep(dsp.white(n, r), "band", np.clip(centre * ratio * drift, 25.0, 15000.0), q))
        out += band * level * np.exp(gust * 1.1 * dsp.turbulence(n, rate, r))
    return out


def water(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Bubbles: each rings at its size's note, rising as it nears the surface, over a wash of spray."""
    out = np.zeros(n)
    low, high = layer["pitch"]["from"] * pitch, layer["pitch"].get("to", layer["pitch"]["from"] * 4) * pitch
    count = max(1, int(layer["count"] * r.uniform(0.85, 1.15)))
    span = min(n / RATE, layer.get("over", n / RATE) * time)
    for at in (r.uniform(0.0, 1.0, count) ** layer.get("bunch", 1.0) * span).tolist():
        start = int(at * RATE)
        small = float(r.uniform()) ** 0.7
        f = low * (high / low) ** small
        t60 = min(0.25, 26.0 / f) * float(r.uniform(0.7, 1.6)) * 2.2
        m = min(n - start, dsp.size_of(t60))
        if m < 64:
            continue
        t = np.arange(m) / RATE
        rising = f * (t + float(r.uniform(0.0, 0.35)) * t ** 2 / t60)
        out[start:start + m] += (np.sin(2 * np.pi * rising) * np.exp(-6.9 / t60 * t) * dsp.rise(m, 0.6 / f)
                                 * (1.05 - small) ** 1.2 * float(r.uniform(0.3, 1.0)))
    wash = layer.get("wash", 0.3)
    if wash > 0.0:
        out += wash * _unit(dsp.sweep(dsp.white(n, r), "band", np.full(n, math.sqrt(low * high) * 1.2), 0.6)) \
            * np.exp(0.7 * dsp.turbulence(n, 9.0, r))
    return out
