# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A large fire of wood and straw, near: single breaks and pops with silence between them, and the flame
under them only as slow, soft laps of air.

Grown from the one fire the owner knew as fire (2026-12-22): every other was heard as wind or static.
So nothing here runs on: things break seldom by themselves and mostly because one beside them just did,
and what makes the fire large is how deep its pops are and how low its laps, never a roar.
`pitch` moves its body, the log's knock and the laps, and `time` when things break; a splinter's own colour
and a flame's own pace stay, as they do in a larger fire.
"""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer, db
from acoustic.paint import peak

POCKETS, POCKET_SHARE = (0.45, 0.8, 1.3, 2.0), (0.35, 0.35, 0.2, 0.1)  # how large a pocket of steam bursts, and how often
# What a pop wakes: the log it is in, then its splinters: [lowest Hz, highest Hz, level, seconds].
WAKES = ((700.0, 1200.0, 0.6, 0.018), (1300.0, 2300.0, 0.4, 0.011), (2400.0, 3400.0, 0.2, 0.006))
FLARE = ((0.0, 1.0), (0.009, 0.8), (0.03, 0.6), (0.075, 0.5))  # the first breaks of a fire that flares: [seconds, size]
SUDDEN = 60.0  # the flare, in breaks a second, that is as sudden as a fire can catch


def _ring(t: np.ndarray, hz: float, t60: float, r: np.random.RandomState) -> Buffer:
    return np.sin(2.0 * np.pi * hz * t + r.uniform(0.0, 0.6)) * np.exp(-6.9 * t / t60)


def _snap(t: np.ndarray, width: float, back: float) -> Buffer:
    """Air pressed for `width` seconds, and let back slower."""
    return t / width * np.exp(1.0 - t / width) - back * t / (width * 2.5) * np.exp(1.0 - t / (width * 2.5))


def tick(size: float, r: np.random.RandomState) -> Buffer:
    """A grain of wood letting go."""
    t = np.arange(dsp.size_of(r.uniform(0.0025, 0.006))) / RATE
    x = _snap(t, r.uniform(0.00008, 0.00026), 0.42) + 0.3 * _ring(t, r.uniform(1300, 3900), r.uniform(0.0015, 0.004), r) * np.exp(-t / 0.001)
    return dsp.ends(peak(x), 0.0001) * size


def pop(size: float, deep: float, r: np.random.RandomState) -> Buffer:
    """A pocket of steam bursting its cell: a few snaps inside some milliseconds, the splinter and the log answering."""
    t = np.arange(dsp.size_of(0.09)) / RATE
    pocket = float(r.choice(POCKETS, p=POCKET_SHARE))
    x, at = np.zeros(len(t)), 0.0
    for k in range(r.randint(2, 6)):
        start = dsp.size_of(at) if at else 0
        x[start:] += (1.0 if k == 0 else r.uniform(0.2, 0.9)) * _snap(t[:len(t) - start], r.uniform(0.00014, 0.00045) * (1.0 + 0.5 * size), 0.5)
        at = min(at + r.exponential(0.0014), 0.03)
    torn = dsp.equalise(r.normal(size=len(t)) * np.exp(-t / (r.uniform(0.001, 0.0032) * pocket)), [{"type": "band", "hz": r.uniform(1100, 3300), "q": 0.7}])
    whole = r.uniform() < 0.13 * deep  # now and then the whole log knocks
    log = (0.8 if whole else 0.25 * deep) * size * _ring(t, r.uniform(260, 520) / deep, (0.045 if whole else 0.02) * deep, r)
    for low, high, level, t60 in WAKES:
        log = log + level * _ring(t, r.uniform(low, high), t60 * pocket * r.uniform(0.7, 1.3), r)
    return dsp.ends(peak(x + peak(torn) * 0.5 + log * 0.6), 0.0001) * size


def lap(hz: float, seconds: float, size: float, r: np.random.RandomState) -> Buffer:
    """A tongue of flame folding over once: a soft, round push of air, quick in and slower out."""
    m, before = dsp.size_of(seconds * 4.5), 800
    x = dsp.equalise(r.normal(size=m + before), [{"type": "low", "hz": hz * 1.7, "q": 0.6}, {"type": "low", "hz": hz * 2.6, "q": 0.6},
                                                {"type": "high", "hz": hz * 0.5, "q": 0.6}])[before:]
    t = np.arange(m) / RATE
    shape = (1.0 - np.exp(-t / (seconds * 0.2))) ** 1.5 * np.exp(-t / (seconds * 0.6))
    return dsp.ends(x / math.sqrt(float(np.mean(x * x))) / 2.6 * shape, 0.004) * size


def _fallen(r: np.random.RandomState, seconds: float, dense: float, flare: float, settle: float, sudden: float) -> list[tuple[float, float]]:
    """When things break and how large each is: `dense` a second by themselves (and `flare` more at the
    start, dying over `settle` seconds), each setting off more beside it."""
    # What catches goes at once: its first breaks are placed, the rest are chance's.
    out: list[tuple[float, float]] = [(at, size * sudden) for at, size in FLARE] if sudden > 0.0 else []
    at = 0.0
    while True:
        lull = 2.2 if r.uniform() < 0.25 else 1.0
        at += lull * r.exponential(1.0) / (dense + flare * math.exp(-at / settle))
        if at >= seconds:
            return sorted(event for event in out if event[0] < seconds)
        size = db(-r.uniform(0, 7)) if r.uniform() < 0.19 else db(-r.exponential(7.0) - 3.0)
        out.append((at, size))
        for _ in range(r.poisson(2.4 * (0.4 + 2.2 * size))):
            out.append((at + r.exponential(0.012) + r.exponential(0.05) * r.uniform(), size * db(-r.uniform(5, 24))))


def bonfire(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    deep, flame = layer.get("deep", 1.0) / pitch, layer.get("flame", 1.0)
    flare, settle = layer.get("flare", 0.0), layer.get("settle", 0.3) * time
    sudden = min(1.0, layer.get("flare", 0.0) / SUDDEN)
    seconds = n / RATE
    out = np.zeros(n + RATE)
    for at, size in _fallen(r, seconds, layer["dense"] / time, flare / time, settle, sudden):
        x = pop(size, deep, r) if size > 0.16 or r.uniform() < 0.12 else tick(size, r)
        start = int(at * RATE)
        out[start:start + len(x)] += x
    mood, at = dsp.wander(n, 0.5, r), 0.0
    while True:  # the laps come at uneven times, as flames do
        at += r.gamma(2.2, 1.0 / 2.2) / (9.0 + 7.0 * sudden * math.exp(-at / settle))
        if at >= seconds:
            return out[:n]
        level = 0.045 * flame * (1.0 + 0.45 * float(mood[int(at * RATE)])) * math.exp(0.5 * r.normal())
        x = lap(r.uniform(50, 120) / math.sqrt(deep), 0.085 * math.sqrt(deep) * r.uniform(0.6, 1.5),
                level * (1.0 + 1.6 * sudden * math.exp(-at / settle)), r)
        start = int(at * RATE)
        x = x[:len(out) - start]
        out[start:start + len(x)] += x
