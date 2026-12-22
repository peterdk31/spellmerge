# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Wind and water as things that happen: gusts that come, lean on something and pass; water struck, and water
that heaves and falls back. Between two gusts or two waves there is next to nothing: air or water that
never lets up is heard as static (the owner, 2026-12-22)."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.paint import breaks, curve, dying, painted, peak, push, shock, sizes, unit


def _times(seconds: float, rate: float, last: float, r: np.random.RandomState) -> list[tuple[float, float, float]]:
    """When things come, how long each lasts and how big it is: uneven, and one may tread on another's heels.
    The first is there almost at once."""
    found, at = [], r.uniform(0.0, 0.05) * last
    while at < seconds:
        found.append((at, last * r.uniform(0.7, 1.4), dsp.db(-r.uniform(0.0, 9.0)) if found else 1.0))
        at += r.gamma(3.0, 1.0 / 3.0) / rate
    return found


def gale(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Gusts: `rate` a second, each `last` long. A gust swells, and the faster it blows the higher and
    brighter it is; at its height it sings in whatever stands in its way, at about `pitch` (`howl`)."""
    out = np.zeros(n)
    home, howl = layer["pitch"] * pitch, layer.get("howl", 0.4)
    for at, long, size in _times(n / RATE, layer.get("rate", 0.6) / time, layer.get("last", 1.4) * time, r):
        start = int(at * RATE)
        m = min(n - start, dsp.size_of(long * 1.6))
        if m < 800:
            continue
        rises = r.uniform(0.3, 0.45) * long
        restless = dsp.turbulence(m, 2.5 / long, r)
        t = np.arange(m) / RATE
        speed = np.where(t < rises, np.sin(0.5 * np.pi * np.minimum(t / rises, 1.0)) ** 2, np.exp(-2.6 * (np.maximum(t - rises, 0.0) / long) ** 1.3))
        speed = np.clip(speed * np.exp(0.35 * restless), 0.0, 1.6)
        points = speed[::RATE // 500]

        def blowing(hz: float, when: np.ndarray, points: np.ndarray = points) -> np.ndarray:
            v = np.interp(when * 500.0, np.arange(len(points)), points) + 1e-3
            corner = 260.0 * (home / 400.0) ** 0.5 * v ** 1.2 + 40.0
            over = math.log2(hz) - np.log2(corner)
            return 34.0 * np.log10(v) - np.where(over > 0.0, 6.5 * over, -1.5 * over)
        x = unit(painted(m, r, blowing, 0.8, 7.0, 0.55, 0.4))
        if howl > 0.0:
            for ratio, level in ((1.0, 1.0), (1.51, 0.45), (2.27, 0.2)):  # a few edges and gaps, each its own note
                note = home * ratio * r.uniform(0.94, 1.06) * (0.72 + 0.3 * np.minimum(speed, 1.3)) * (1.0 + 0.012 * dsp.wander(m, 5.0, r))
                whistle = dsp.sweep(dsp.white(m, r), "band", np.clip(note, 30.0, 12000.0), 28.0)
                x += unit(whistle) * 1.8 * howl * level * np.clip(speed - 0.35, 0.0, 1.0) ** 1.5 * (0.7 + 0.5 * dsp.wander(m, 3.0, r))
        out[start:start + m] += dsp.ends(x, 0.01) * dsp.rise(m, 0.02) * size
    return out


def _bubble(hz: float, long: float, rising: float) -> Buffer:
    """Air shut in under water: its note, climbing as it nears the surface."""
    m = dsp.size_of(long)
    t = np.arange(m) / RATE
    return np.sin(2.0 * np.pi * hz * (t + rising * t * t / (2.0 * long))) * np.exp(-5.5 * t / long) * dsp.rise(m, min(0.5 / hz, long / 4.0))


def _bubbles(n: int, times: np.ndarray, low: float, high: float, r: np.random.RandomState) -> Buffer:
    out = np.zeros(n + dsp.size_of(0.4))
    for at in times.tolist():
        start = int(at * RATE)
        if start >= n:
            continue
        small = float(r.uniform()) ** 0.8
        hz = low * (high / low) ** small
        x = _bubble(hz, float(np.clip(24.0 / hz, 0.008, 0.16) * r.uniform(0.7, 1.5)), r.uniform(0.0, 0.9))
        out[start:start + len(x)] += x * (1.1 - small) ** 1.3 * r.uniform(0.3, 1.0)
    return out[:n]


def splash(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Something thrown into water: the slap, the sheet torn up, the hole closing with a gulp, and the drops
    coming down. `size` 1 a stone as big as a head, 0.25 a pebble; `spray` how much is thrown up."""
    spray = layer.get("spray", 0.5)
    q = pitch / math.sqrt(layer.get("size", 1.0))  # smaller is higher, and sooner over
    long = time / math.sqrt(q)
    tone = curve([(32, -14), (120 * q, 0), (350 * q, 3), (900 * q, 0), (2600 * q, -6), (8000 * max(q, 1.0), -18), (15000 * max(q, 1.0), -34)])
    fall = curve([(32, 0.35), (200, 0.3), (900, 0.22), (3000, 0.14), (15000, 0.07)])
    slap = painted(n, r, lambda hz, t: tone(hz) + dying(t, 0.0, 0.002, fall(hz) * long * 0.45), 0.4, 60.0, 0.5, 0.2)
    sheet = painted(n, r, lambda hz, t: tone(hz) + 2.0 * math.log2(max(hz, 200.0) / 200.0) + dying(t, 0.02, 0.05, fall(hz) * long * 2.0), 0.9, 40.0, 0.4, 0.8)
    gulp = np.zeros(n)
    for at, hz, level in ((0.055, 150.0, 1.0), (0.11, 235.0, 0.6), (0.17, 190.0, 0.4)):
        x = _bubble(hz * q * r.uniform(0.85, 1.15), 0.13 * long, 1.1) * level
        start = int(at * long * r.uniform(0.8, 1.2) * RATE)
        if start < n:
            gulp[start:start + len(x)] += x[:n - start]
    count = int(24 + 90 * spray)
    drops = _bubbles(n, 0.12 * long + r.gamma(2.0, 0.13 * long, count), 420.0 * q, 3200.0 * q, r)
    return unit(slap) * 0.9 + unit(sheet) * (0.25 + 0.45 * spray) + peak(gulp) * 1.5 + peak(drops) * (0.35 + 0.5 * spray) \
        + shock(n, 0.0, 0.004 / q, r, 0.0003, 0.2) * 1.2 + unit(push(n, r, 140.0 * q, 60.0 * q, 0.02, 0.2 * long, 0.4)) * 0.6


def surge(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Water heaving: waves, `rate` a second and `last` long, each a low body that leans in, breaks into
    bubbles at its top and runs back; `spray` how much it breaks."""
    out = np.zeros(n)
    spray = layer.get("spray", 0.4)
    q = pitch * layer.get("pitch", 200.0) / 200.0
    for at, long, size in _times(n / RATE, layer.get("rate", 0.7) / time, layer.get("last", 1.1) * time, r):
        start = int(at * RATE)
        m = min(n - start, dsp.size_of(long * 1.8))
        if m < 800:
            continue
        top = 0.38 * long

        def heaving(hz: float, t: np.ndarray, top: float = top, long: float = long) -> np.ndarray:
            u = np.where(t < top, (t - top) / (0.5 * top), (t - top) / (0.42 * long))
            corner = 240.0 * q * np.exp(-0.5 * (np.minimum(u, 0.0) * 1.2) ** 2 - 0.5 * np.maximum(u, 0.0))
            over = math.log2(hz) - np.log2(corner)
            return -9.0 * np.abs(u) ** 1.4 - np.where(over > 0.0, 8.0 * over, -3.0 * over)
        x = unit(painted(m, r, heaving, 0.8, 12.0, 0.5, 0.6))
        count = int((14 + 90 * spray) * math.sqrt(long))
        times = top * r.uniform(0.6, 1.0) + r.gamma(2.2, 0.16 * long, count)
        x += peak(_bubbles(m, times, 170.0 * q, 1900.0 * q, r)) * (0.8 + 0.9 * spray)
        foam = np.sort(times[times < m / RATE])
        if len(foam):
            x += peak(breaks(m, r, foam, sizes(r, len(foam)) * 0.6, 900.0 * q, 3800.0 * q, 0.7)) * 0.25 * spray
        out[start:start + m] += dsp.ends(x, 0.01) * size
    return out
