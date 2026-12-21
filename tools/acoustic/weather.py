# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Air, fire, water, sparks and thunder: sounds made of chance, each built from what makes it.

Rushing air is noise shaped by gusts; flame is air pushed about by its own heat, with wood cracking in
it; water sings by its bubbles; a spark is a short hard push of air and electricity is many of them; and
thunder is the same push from every part of a crooked channel kilometres long, the near parts heard first
(the crack) and the far ones last (the roll).
"""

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


def fire(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Flame: a low roar torn by its own gusts, a breath of hiss that follows it, and wood cracking."""
    roar_hz = curve(layer.get("pitch", 180.0), n, pitch)
    flutter = layer.get("rate", 9.0) / time
    push = dsp.turbulence(n, flutter, r)
    roar = _unit(dsp.sweep(dsp.white(n, r), "low", np.clip(roar_hz * 2.0 ** (0.5 * push), 30.0, 9000.0), 0.7))
    lick = _unit(dsp.sweep(dsp.white(n, r), "band", np.clip(roar_hz * 4.0 * 2.0 ** (0.6 * push), 60.0, 9000.0), 0.8))
    deep = _unit(dsp.sweep(dsp.white(n, r), "low", np.clip(roar_hz * 0.45, 30.0, 400.0), 0.9))
    loud = np.exp(0.85 * push)
    out = roar * loud + deep * 0.8 * np.exp(0.6 * dsp.turbulence(n, flutter * 0.4, r)) + lick * 0.18 * loud ** 1.6
    crackle = layer.get("crackle", 0.4)
    if crackle > 0.0:
        out += crackles(n, layer.get("cracks", 22.0), layer.get("crack_pitch", 900.0) * pitch, r) * crackle * 2.2
    return out


def crackles(n: int, each_second: float, hz: float, r: np.random.RandomState) -> Buffer:
    """Wood splitting in heat: sharp little cracks in clusters, most small and a few loud and low."""
    out = np.zeros(n)
    busy = np.exp(0.9 * dsp.wander(n, 3.0, r))
    count = r.poisson(each_second * n / RATE)
    for _ in range(count):
        start = int(r.uniform(0.0, n))
        if r.uniform(0.0, 3.0) > busy[start]:
            continue
        size = float(r.uniform()) ** 3  # 1 the biggest: loud, low and longer
        f = hz * 2.0 ** (1.1 - 2.0 * size + 0.5 * float(r.normal()))
        m = min(n - start, dsp.size_of(0.006 + 0.03 * size))
        if m < 16:
            continue
        t = np.arange(m) / RATE
        t60 = 0.004 + 0.022 * size
        grain = (np.sin(2 * np.pi * f * t + r.uniform(0, 6.28)) * 0.7 + 0.5 * np.sin(2 * np.pi * f * 1.83 * t)
                 + 0.8 * dsp.white(m, r) * np.exp(-t / 0.0012))
        out[start:start + m] += dsp.ends(grain * np.exp(-6.9 / t60 * t), 0.0003) * (0.12 + 0.88 * size)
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


def sparks(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Electricity: a current arcing in fits. Each spark is a hard push of air ringing the gap it
    jumps, their beat uneven about `rate` a second, over the hum of the current itself."""
    rate = curve(layer.get("rate", 90.0), n, 1.0 / time)
    hz = curve(layer["pitch"], n, pitch)
    fits = np.clip(0.75 + 1.1 * dsp.wander(n, layer.get("fits", 11.0) / time, r), 0.0, 1.6) if layer.get("fits", 11.0) else np.ones(n)
    out = np.zeros(n)
    at = 0.0
    while at < n - 32:
        i = int(at)
        loud = fits[i] * float(np.exp(0.55 * r.normal()))
        f = hz[i] * 2.0 ** (0.55 * float(r.normal()))
        t60 = float(r.uniform(3.0, 9.0)) / f + 0.002
        m = min(n - i, dsp.size_of(t60))
        t = np.arange(m) / RATE
        snap = np.exp(-t / (0.35 / f)) * (1.0 - t / (0.35 / f))  # the push, then the pull
        grain = 1.2 * snap + (np.sin(2 * np.pi * f * t) + 0.5 * dsp.white(m, r)) * np.exp(-6.9 / t60 * t)
        out[i:i + m] += grain * loud * (1.0 if r.uniform() < 0.85 else 2.0)
        at += RATE / rate[i] * float(np.clip(r.normal(1.0, layer.get("uneven", 0.35)), 0.15, 3.0))
    hum = layer.get("hum", 0.3)
    if hum > 0.0:
        base = np.cumsum(rate * 0.5 * (1.0 + 0.02 * dsp.wander(n, 20.0, r))) / RATE
        out += hum * fits * sum(np.sin(2 * np.pi * base * k) / k ** 0.8 for k in range(1, 7)) * 0.6
    return out


def thunder(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A stroke heard from `distance` metres: every length of a crooked `channel` metres long
    sends one push of air (up, then down), which comes when sound has crossed to here, softened by
    the way. Its near lengths arrive in a heap, its far ones one by one."""
    distance, length = layer.get("distance", 40.0), layer.get("channel", 700.0) * time
    pieces = int(layer.get("pieces", 420))
    step = length / pieces
    lean = np.cumsum(r.normal(0.0, 1.0, (pieces, 2)) * step * layer.get("crooked", 1.3), axis=0)
    # A slow bend besides, which brings whole stretches level with here: the roll's separate claps.
    bends = np.stack([np.interp(np.arange(pieces), np.linspace(0, pieces, 8), r.normal(0, length * 0.16, 8)) for _ in (0, 1)], 1)
    place = np.concatenate([lean + bends - bends[0], (np.arange(pieces) * step)[:, None]], axis=1)
    place[:, 0] += distance
    way = np.linalg.norm(place, axis=1)
    along = np.gradient(place, axis=0)
    square = 1.0 - (np.sum(along * place, axis=1) / (np.linalg.norm(along, axis=1) * way)) ** 2
    near = float(np.min(way))
    out = np.zeros(n + 4096)
    base = layer.get("pitch", 70.0) * pitch  # one over a push's length
    for d, facing in zip(way.tolist(), square.tolist()):
        start = int((d - near) / 343.0 * RATE)
        if start >= n:
            continue
        push = (1.0 / base) * (d / near) ** 0.25 * float(r.uniform(0.6, 1.5))
        m = min(4096, dsp.size_of(push))
        u = np.arange(m) / m
        edge = max(0.0006, 0.0003 * (d / near) ** 0.5) * RATE / m  # the front, dulled by the way
        shape = np.minimum(u / edge, 1.0) * np.minimum((1.0 - u) / edge, 1.0) * (1.0 - 2.0 * u)
        out[start:start + m] += shape * (near / d) ** layer.get("fade", 0.8) * facing * float(r.uniform(0.4, 1.0))
    out = out[:n]
    far = np.linspace(0.0, 1.0, n)
    dull = dsp.equalise(out, [{"type": "low", "hz": 220.0}])
    return out * (1.0 - far) ** 2 + dull * (1.0 - (1.0 - far) ** 2)
