# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Something heavy dragged over stone: wood and stiff straw that catch, hold and let go.

There is no scraping noise in it. The thing moves at a speed, and everything heard happens where it has
come to: a catch each so many of its lengths (a longer hold lets go harder), the straw of that catch
springing free after it, the joints between the slabs knocking the whole weight, and, when it is heavy
enough, the wood shuddering as it sticks and slips. So it all quickens and slows together, as the ear
knows a dragged thing. A held sound is a whole number of strokes long, or its end and its start are at two speeds.
"""

from __future__ import annotations

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer
from acoustic.paint import breaks, peak, push, sizes, unit

ANSWERS = 5  # places it may catch at, each waking the wood and the slab its own way


def speed(n: int, stroke: float, begins: float, slow: float, fast: float, pull: float) -> np.ndarray:
    """How fast it goes at each sample (1: its full speed): strokes `stroke` seconds apart, one of them
    starting at `begins`, each going from `slow` to `fast` over its `pull` (a share), then lying still."""
    along = np.mod(np.arange(n) / RATE - begins, stroke) / (stroke * pull)
    moving = slow + (fast - slow) * np.minimum(along, 1.0) ** 0.8
    stops = np.clip((1.0 - along) / 0.08, 0.0, 1.0)
    starts = np.clip(along / 0.01, 0.0, 1.0)
    return moving * stops * starts


def _met(way: np.ndarray, apart: float, even: float, r: np.random.RandomState) -> tuple[np.ndarray, np.ndarray]:
    """The samples where it has come to each of the things on its way, about `apart` from each other
    (`even`: how alike the gaps are), and each gap over the usual one."""
    count = int(way[-1] / apart * 1.5) + 8
    gaps = r.gamma(even, 1.0 / even, count)
    at = np.searchsorted(way, np.cumsum(gaps) * apart)
    here = at < len(way)
    return at[here], gaps[here]


def _woken(n: int, at: np.ndarray, hard: np.ndarray, answers: list[Buffer], touch: float, r: np.random.RandomState) -> Buffer:
    """Each catch wakes one of the `answers`, by a touch of `touch` seconds."""
    out = np.zeros(n)
    m = dsp.size_of(touch)
    which = r.randint(0, len(answers), len(at))
    for k, answer in enumerate(answers):
        taps = np.zeros(n)
        np.add.at(taps, at[which == k], hard[which == k])
        out += dsp.convolve(dsp.convolve(taps, np.hanning(m + 2)), answer)
    return out


def dragged(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    pace, heavy, straw = layer["speed"], layer.get("weight", 0.5), layer.get("straw", 0.5)
    v = speed(n, layer.get("stroke", 2.0) * time, layer.get("begins", 0.0) * time, pace["from"], pace.get("to", pace["from"]),
              layer.get("pull", 0.9))
    way = np.cumsum(v) / RATE * (1.0 / time)
    wood_hz = layer["pitch"] * pitch

    at, held = _met(way, 1.0 / layer["catches"], 1.0, r)
    hard = held ** 1.7 * v[at] ** 0.6 * r.uniform(0.35, 1.0, len(at))
    long = dsp.size_of(0.4)
    wood = [struck.strike("wood", wood_hz * r.uniform(0.85, 1.25), 0.65, 0.22, long, r) for _ in range(ANSWERS)]
    slab = [struck.strike("stone", wood_hz * r.uniform(1.9, 2.9), 0.6, 0.4, long, r) for _ in range(ANSWERS)]
    out = unit(_woken(n, at, hard, wood, 0.0022, r)) + unit(_woken(n, at, hard, slab, 0.0009, r)) * 0.95

    # The straw of a catch springs free after it: a flurry of dry ticks, most of them at once.
    times, big = [], []
    for start, size in zip((at / RATE).tolist(), hard.tolist()):
        some = int(r.poisson(2.0 + 9.0 * straw * min(size, 1.5)))
        times.extend(start + r.exponential(0.009, some))
        big.extend(sizes(r, some, 1.0, 0.08) * min(size, 1.5))
    here = [k for k, moment in enumerate(times) if moment < n / RATE - 0.03]
    ticks = breaks(n, r, [times[k] for k in here], [big[k] for k in here], 480.0 * pitch, 2900.0 * pitch, 0.8)
    out += unit(ticks) * (0.4 + 1.0 * straw)

    joints, _ = _met(way, 1.0 / layer.get("joints", 3.0), 12.0, r)
    knock = struck.strike("wood", wood_hz * 0.55, 0.45, 0.5, long, r)
    drop = push(long, r, wood_hz * 0.95, wood_hz * 0.45, 0.02, 0.2, 0.4)
    whole = peak(knock) * 0.8 + peak(drop) * (0.4 + 0.9 * heavy)
    out += unit(_woken(n, joints, v[joints] ** 0.5 * r.uniform(0.6, 1.0, len(joints)), [whole], 0.003, r)) * (0.55 + 0.55 * heavy)

    if heavy > 0.0:  # it sticks and slips as one, in runs: a shudder, not a note, since no two slips are as far apart
        slips, gaps = _met(way, 1.0 / layer.get("shudder", 34.0), 40.0, r)
        runs = np.clip(0.35 + 3.0 * dsp.wander(n, 5.0, r), 0.0, 1.0)
        shaft = [struck.strike("wood", wood_hz * r.uniform(0.95, 1.05), 0.7, 0.22, long, r) for _ in range(3)]
        out += unit(_woken(n, slips, gaps * runs[slips] * r.uniform(0.6, 1.0, len(slips)), shaft, 0.0012, r)) * 0.95 * heavy
    return out
