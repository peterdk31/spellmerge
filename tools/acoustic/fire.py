# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Fire, as the owner knows it (2026-12-22): wood breaking, in runs, with silence between, and only a little
flame under it. `crackle` is the breaking; `flame` the low, soft laps of the flame itself, which stay well
under the crackle (`gain` -10 for a fire that burns on, -16 to -22 for one that catches or strikes): more of
it, a gust or a burst of air is no longer heard as fire."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer

BIG = 0.19  # the share of breaks that are big by themselves
NEAR = ((0.0031, 0.30, 5200.0), (0.0083, 0.17, 3000.0), (0.021, 0.09, 1900.0))  # the ground gives it back: seconds, level, Hz
LOUD = 0.16  # a break over this is a pop, under it a tick


def _ring(m: int, hz: float, t60: float, r: np.random.RandomState) -> Buffer:
    t = np.arange(m) / RATE
    return np.sin(2 * np.pi * hz * t + r.uniform(0.0, 0.6)) * np.exp(-6.9 * t / t60)


def _snap(t: np.ndarray, width: float) -> Buffer:
    """Something letting go: up and down again within a few `width`s."""
    return t / width * np.exp(1.0 - t / width)


def _tick(r: np.random.RandomState) -> Buffer:
    """The smallest breaks: a grain of wood letting go, a fraction of a millisecond, each its own colour."""
    m = dsp.size_of(r.uniform(0.0025, 0.006))
    t = np.arange(m) / RATE
    width = r.uniform(0.00006, 0.00022)
    x = np.where(t < width * 9, _snap(t, width), 0.0) - 0.42 * _snap(t, width * 2.6)
    x += 0.35 * _ring(m, r.uniform(1800.0, 5200.0), r.uniform(0.0015, 0.004), r) * np.exp(-t / 0.001)
    return x / np.abs(x).max()


def _pop(r: np.random.RandomState, size: float, deep: float) -> Buffer:
    """A pocket of steam bursting its cell: a few snaps inside some milliseconds, the splinter and the log answering, short."""
    m = dsp.size_of(0.06)
    x, at = np.zeros(m), 0.0
    long = r.choice((0.45, 0.8, 1.3, 2.0), p=(0.35, 0.35, 0.2, 0.1))
    for k in range(r.randint(2, 6)):
        start = int(at * RATE)
        if start >= m:
            break
        width = r.uniform(0.00012, 0.0004) * (1.0 + 0.5 * size)
        t = np.arange(m - start) / RATE
        x[start:] += (1.0 if k == 0 else r.uniform(0.2, 0.9)) * (_snap(t, width) - 0.5 * _snap(t, width * 2.4))
        at += r.exponential(0.0014)
    torn = r.normal(size=m) * np.exp(-np.arange(m) / RATE / (r.uniform(0.0008, 0.0025) * long * 1.3))
    torn = dsp.equalise(torn, [{"type": "band", "hz": r.uniform(1500.0, 4500.0), "q": 0.7}])
    x += torn / np.abs(torn).max() * 0.55
    knock = r.uniform() < 0.13  # now and then the whole log answers
    wood = np.zeros(m)
    for hz, level, t60 in ((r.uniform(260.0, 520.0) / deep, (0.75 if knock else 0.16) * size, 0.034 if knock else 0.016),
                           (r.uniform(700.0, 1200.0), 0.6, 0.018), (r.uniform(1300.0, 2300.0), 0.45, 0.011), (r.uniform(2400.0, 3600.0), 0.25, 0.006)):
        wood += level * _ring(m, hz * r.uniform(0.95, 1.05), t60 * long * r.uniform(0.7, 1.3), r)
    x = dsp.ends(x / np.abs(x).max() + 0.6 * wood, 0.0001)
    return x / np.abs(x).max()


def _spit(r: np.random.RandomState) -> Buffer:
    """Sap boiling out of a crack: a brief hiss that sputters out."""
    m = dsp.size_of(r.uniform(0.05, 0.22))
    u = np.arange(m) / m
    x = dsp.equalise(r.normal(size=m), [{"type": "band", "hz": r.uniform(3000.0, 5500.0), "q": 1.4}])
    x = x * np.maximum(0.0, dsp.wander(m, 55.0, r) + 0.35) ** 1.5 * np.minimum(u / 0.12, 1.0) * (1.0 - u) ** 1.6
    top = float(np.abs(x).max())
    return x / top if top > 0.0 else x


def _runs(r: np.random.RandomState, at: float, size: float, count: int, close: float) -> list[tuple[float, float]]:
    """What one break sets off beside it, soon after and smaller."""
    return [(at + r.exponential(close) + r.exponential(0.05) * r.uniform(), size * dsp.db(-r.uniform(5.0, 24.0))) for _ in range(count)]


def _moment(value: object, t: float) -> float:
    """A number, or [second, value] points, at `t`."""
    return float(np.interp(t, [p[0] for p in value], [p[1] for p in value])) if isinstance(value, list) else float(value)


def crackle(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Wood breaking: `rate` breaks a second that come by themselves, each setting off a run of small ones,
    and silence between. `snaps` are breaks that come when told, as [second, size]. `deep`: a bigger log."""
    seconds = n / RATE
    events: list[tuple[float, float]] = []
    t = 0.0
    while True:
        t += r.exponential(1.0) / max(0.5, _moment(layer["rate"], t / time))
        if t >= seconds:
            break
        size = dsp.db(-r.uniform(0.0, 7.0)) if r.uniform() < BIG else dsp.db(-r.exponential(7.0) - 3.0)
        events += [(t, size), *_runs(r, t, size, r.poisson(2.4 * (0.4 + 2.2 * size)), 0.012)]
    for at, size in layer.get("snaps", []):
        events += [(at * time, size), *_runs(r, at * time, size, r.poisson(9.0 * size), 0.035)]
    out = np.zeros(n + dsp.size_of(0.4))
    for at, size in sorted(events):
        start = int(at * RATE)
        if start >= n:
            continue
        x = (_pop(r, size, layer.get("deep", 1.0) / pitch) if size > LOUD or r.uniform() < 0.12 else _tick(r)) * size
        out[start:start + len(x)] += x
        if size > 0.3 and r.uniform() < 0.16:
            start += dsp.size_of(r.uniform(0.004, 0.03))
            x = _spit(r)[:len(out) - start] * size * 0.1
            out[start:start + len(x)] += x
    out = out[:n]
    near = out.copy()
    for late, level, hz in NEAR:
        by = dsp.size_of(late)
        if by < n:
            near[by:] += dsp.equalise(out, [{"type": "low", "hz": hz}])[:-by] * level
    return near


def flame(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """The flame's tongues folding over, one by one, each a soft low push of the air it held: no steady roar."""
    out = np.zeros(n + dsp.size_of(1.0))
    mood = 0.55 + 0.45 * dsp.wander(n, 0.5, r)
    t = 0.0
    while True:
        lively = float(mood[min(n - 1, int(t * RATE))])
        t += r.gamma(2.2, 1.0 / 2.2) / max(0.5, (8.0 + 4.0 * lively) * layer.get("rate", 1.0) / time)
        start = int(t * RATE)
        if start >= n:
            return out[:n]
        long = 0.085 * r.uniform(0.6, 1.5)
        m = dsp.size_of(long * 4.5)
        hz = r.uniform(50.0, 120.0) * pitch
        x = dsp.equalise(r.normal(size=m + 800), [{"type": "low", "hz": hz * 1.7, "q": 0.6}, {"type": "low", "hz": hz * 2.6, "q": 0.6},
                                                  {"type": "high", "hz": hz * 0.5, "q": 0.6}])[800:]
        u = np.arange(m) / RATE / long
        x = dsp.ends(x / math.sqrt(float(np.mean(x * x))) * (1.0 - np.exp(-u / 0.2)) ** 1.5 * np.exp(-u / 0.6), 0.004)
        out[start:start + m] += x * max(0.0, 0.5 + lively) * math.exp(0.5 * r.normal())
