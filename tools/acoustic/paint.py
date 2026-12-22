# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Blocks a violent sound is made of: noise painted on time and pitch, shock fronts, small breaks and
the low push under a blow. Each is a source of its own in a recipe (recipe.py), and blows.py builds
hits, shoves, shots and lightning from them.

Nothing here is a steady noise or a clean falling tone, which is what makes a made sound sound made:
every band of a painted noise wavers by itself, every break has its own size and colour, and a low push
is never quite even.
"""

from __future__ import annotations

import math
from typing import Callable, Sequence

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer

CONTROL = 500  # points a second of a painted noise's levels
LOWEST, HIGHEST, PER_OCTAVE = 32.0, 14000.0, 3  # a painted noise's bands
DB = 8.686  # dB in a natural log unit
Curve = Callable[[float], float]
Surface = Callable[[float, np.ndarray], np.ndarray]  # (Hz, seconds) to dB


def curve(points: Sequence[Sequence[float]], pitch: float = 1.0) -> Curve:
    """A value by frequency, straight on a log scale between [Hz, value] points, flat past the ends."""
    x, y = [math.log2(p[0] * pitch) for p in points], [p[1] for p in points]
    return lambda hz: float(np.interp(math.log2(hz), x, y))


def dying(t: np.ndarray, at: float, attack: float, t60: float) -> np.ndarray:
    """Decibels of a burst: silent before `at`, up within `attack`, 60 dB down `t60` later."""
    since = np.maximum(t - at, 0.0)
    return np.where(t > at, -60.0 * since / t60 + 20.0 * np.log10(1.0 - np.exp(-3.0 * since / attack) + 1e-5), -90.0)


def _flicker(points: int, hz: float, r: np.random.RandomState) -> np.ndarray:
    return sum(dsp.wander(points, hz * 2.0 ** k * RATE / CONTROL, r) * 0.72 ** k for k in range(4)) / 1.6


def painted(n: int, r: np.random.RandomState, surface: Surface, depth: float = 0.4, rate: float = 12.0, share: float = 0.6,
            sparse: float = 0.0, lag: float = 0.0) -> Buffer:
    """Noise in third-octave bands, each as loud as `surface(hz, t)` says and wavering `depth` deep about
    `rate` times a second (faster the higher it is), a `share` of it with all the others. `sparse` makes
    the high bands come in bursts; `lag` has them follow the low ones."""
    count = int(math.log2(HIGHEST / LOWEST) * PER_OCTAVE) + 1
    points = int(n / RATE * CONTROL) + 3
    t = np.arange(points) / CONTROL
    at = np.arange(n) * (CONTROL / RATE)
    size = dsp.fast_size(n + 4096)
    octave = np.log2(np.maximum(np.fft.rfftfreq(size, 1.0 / RATE), 1.0))
    spectrum = np.fft.rfft(r.normal(size=size))
    together = _flicker(points, rate, r)
    settles = np.clip(0.25 + t / 0.09, 0.0, 1.0)  # a blow's first moment is always whole
    out = np.zeros(n)
    for k in range(count):
        hz = LOWEST * 2.0 ** (k / PER_OCTAVE)
        window = np.cos(np.clip((octave - math.log2(hz)) * PER_OCTAVE, -1.0, 1.0) * np.pi / 2.0)
        band = np.fft.irfft(spectrum * window, size)[2048:2048 + n]
        band = band / math.sqrt(float(np.mean(band * band)))
        own = _flicker(points, min(120.0, rate * (hz / 200.0) ** 0.45), r)
        common = np.interp(t - lag * math.log2(hz / LOWEST) / 8.0, t, together) if lag else together
        moves = share * common + math.sqrt(1.0 - share ** 2) * own
        deep = depth * (1.0 + sparse * max(0.0, math.log2(hz / 250.0)) / 5.0) * settles
        level = surface(hz, t) + DB * (deep * moves - 0.5 * (deep * 0.55) ** 2)
        if hz > 700.0:
            level = level - 14.0 * sparse * np.maximum(0.0, 0.35 - moves)
        out += band * np.interp(at, np.arange(points), dsp.db(np.clip(level, -90.0, 30.0)))
    return out


def shock(n: int, at: float, seconds: float, r: np.random.RandomState, edge: float = 0.00008, rough: float = 0.15) -> Buffer:
    """The front of a blast: the air pressed at once (`edge` seconds), falling through nothing to a pull
    as strong, and back: an N on paper, a crack to the ear, deeper the longer it lasts."""
    out = np.zeros(n)
    start, m = dsp.size_of(at) if at > 0.0 else 0, dsp.size_of(seconds)
    k = min(m, n - start)
    if k > 0:
        u = np.arange(m) / m
        ends = np.minimum(np.arange(m) / (edge * RATE), 1.0) * np.minimum(np.arange(m)[::-1] / (edge * 4.0 * RATE), 1.0)
        out[start:start + k] = ((1.0 - 2.0 * u) * ends * (1.0 + rough * dsp.wander(m, 2500.0, r)))[:k]
    return out


def sizes(r: np.random.RandomState, count: int, even: float = 1.1, least: float = 0.04) -> np.ndarray:
    """How big each of many breaks is, 0 to 1: most tiny, a few large, as things do break."""
    return np.minimum(1.0, least * (1.0 - r.uniform(size=count) * 0.9998) ** (-1.0 / (1.4 * even)))


def breaks(n: int, r: np.random.RandomState, times: Sequence[float], big: Sequence[float], low: float = 700.0,
           high: float = 4500.0, sharp: float = 1.0) -> Buffer:
    """Small dry breaks, each a click of its own colour with a splinter's short note in it."""
    out = np.zeros(n)
    for at, size in zip(times, big):
        start = int(at * RATE)
        m = min(n - start, int((0.003 + 0.022 * size) * RATE))
        if m < 30:
            continue
        t = np.arange(m) / RATE
        hz = low * (high / low) ** r.uniform() * (1.0 - 0.6 * size)
        x = r.normal(size=m) * np.exp(-t / (0.00035 + 0.0022 * size)) * sharp
        for k, ratio in enumerate((1.0, 1.58, 2.41)):
            x += r.uniform(0.2, 0.7) * np.sin(2 * np.pi * hz * ratio * r.uniform(0.95, 1.05) * t + r.uniform(0, 6)) \
                * np.exp(-t / (0.0012 + 0.0045 * size) * (1.0 + 0.6 * k))
        out[start:start + m] += dsp.ends(x, 0.00012) * size
    return out


def push(n: int, r: np.random.RandomState, start: float, end: float, fall: float, t60: float, rough: float = 0.35) -> Buffer:
    """The low body of a blow: air shoved, its pitch settling from `start` to `end` Hz, its pressure uneven."""
    t = np.arange(n) / RATE
    hz = (end + (start - end) * np.exp(-t / fall)) * (1.0 + 0.05 * dsp.wander(n, 22.0, r))
    tone = np.sin(2 * np.pi * np.cumsum(hz) / RATE + 0.25) * np.exp(-6.9 * t / t60) * (1.0 + rough * dsp.wander(n, 35.0, r))
    air = dsp.equalise(r.normal(size=n), [{"type": "band", "hz": end * 1.5, "q": 0.8}] * 2)
    air = air / math.sqrt(float(np.mean(air * air)))
    return (tone + rough * air * np.exp(-6.9 * t / (t60 * 0.7))) * np.clip(t / 0.0012, 0.0, 1.0)


def unit(x: Buffer) -> Buffer:
    """`x` with its loudest 30 ms at a level of 1."""
    k = min(len(x), dsp.size_of(0.03))
    total = np.cumsum(np.concatenate([[0.0], x * x]))
    loudest = float((total[k:] - total[:-k]).max()) / k
    return x / math.sqrt(loudest) if loudest > 0.0 else x


def peak(x: Buffer) -> Buffer:
    top = float(np.max(np.abs(x)))
    return x / top if top > 0.0 else x


# --- As sources of a recipe --------------------------------------------------------------------

def painted_source(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    tone = curve(layer["tone"], pitch)
    fall = curve(layer["fall"], pitch) if "fall" in layer else None
    attack = layer.get("attack", 0.003) * time

    def surface(hz: float, t: np.ndarray) -> np.ndarray:
        return tone(hz) + (dying(t, 0.0, attack, max(0.005, fall(hz) * time)) if fall else np.zeros(len(t)))
    return painted(n, r, surface, layer.get("depth", 0.4), layer.get("rate", 12.0) / time, layer.get("share", 0.6),
                   layer.get("sparse", 0.0), layer.get("lag", 0.0))


def shock_source(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    return shock(n, 0.0, layer["last"] / pitch, r, layer.get("edge", 0.00008), layer.get("rough", 0.15))


def breaks_source(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    times = np.sort(r.uniform(size=layer["count"]) ** layer.get("bunch", 1.9) * layer["over"] * time)
    return breaks(n, r, times, sizes(r, len(times), layer.get("even", 1.1)), layer["pitch"]["from"] * pitch,
                  layer["pitch"].get("to", layer["pitch"]["from"]) * pitch, layer.get("sharp", 1.0))


def push_source(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    return push(n, r, layer["from"] * pitch, layer["to"] * pitch, layer.get("fall", 0.015) * time, layer.get("ring", 0.2) * time,
                layer.get("rough", 0.35))


def chatter(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Something that sticks and slips: bouts of small knocks, each bout at a pace that slides, silence
    between. Slow in ice or wood it groans, quick it creaks; with no material each knock is a bare snap, and
    a bout an arc's spit."""
    knocks = np.zeros(n)
    seconds = n / RATE
    paces = layer["rate"]
    for start in np.sort(r.uniform(-layer["last"] * 0.3, seconds, max(1, r.poisson(layer["bouts"] * seconds)))):
        last = layer["last"] * r.uniform(0.4, 1.7) * time
        own, loud, at = r.uniform(0.75, 1.35), float(sizes(r, 1, 0.7, 0.2)[0]), 0.0
        while at < last:
            along = at / last
            pace = paces["from"] * (paces.get("to", paces["from"]) / paces["from"]) ** along * own / time
            k = int((start + at) * RATE)
            if 0 <= k < n:
                knocks[k] += loud * math.sin(math.pi * (0.08 + 0.92 * along)) ** 0.7 * r.uniform(0.4, 1.0)
            at += max(0.0004, (1.0 + layer.get("uneven", 0.2) * r.normal()) / pace)
    if "material" in layer:
        answer = struck.strike(layer["material"], layer["pitch"] * pitch, layer.get("hardness", 0.5), layer.get("ring", 0.2), dsp.size_of(0.6), r)
    else:
        m = dsp.size_of(0.012)
        t = np.arange(m) / RATE
        answer = r.normal(size=m) * np.exp(-t / 0.0009) + 0.8 * np.sin(2 * np.pi * layer["pitch"] * pitch * t) * np.exp(-t / 0.0025)
        answer = dsp.ends(answer, 0.0001)
    return dsp.convolve(knocks, answer)
