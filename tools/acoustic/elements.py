# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What the elements are made of, sharp and light (docs/STYLE.md, "Sound"), beside `sharp.py`'s flame: `arc`
(lightning), `gusts` (a storm's wind), `drops` (water) and `chime` (mending). Frost is `glass` struck
small and thin `ice` (`struck.py`), the Void a narrow `sharp_rush` cut off dead."""

from __future__ import annotations

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.sharp import BANDS, LEAD, bands, partials

SCALE = (1.0, 1.125, 1.25, 1.5, 1.667, 2.0)  # the bars that hang beside each other: a scale with no sour pair in it
BAR = ((1.0, 1.0, 1.0), (2.76, 0.65, 0.45), (5.4, 0.4, 0.22), (8.93, 0.12, 0.12))  # a struck bar: ratio, level, ring


def _spit(hz: float, r: np.random.RandomState) -> Buffer:
    """One spit of an arc: the air torn once, a fraction of a millisecond."""
    width = 1.0 / (2.0 * np.pi * hz)  # which puts most of it about `hz`
    t = np.arange(int(16.0 * width * RATE) + 2) / RATE / width
    return r.choice((-1.0, 1.0)) * (t * np.exp(1.0 - t) - 0.5 * (t / 2.2) * np.exp(1.0 - t / 2.2))


def arc(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Electricity jumping a gap: spits about `pitch` Hz bright, `rate` a second going `from` one `to` another and
    never even. With `bouts` it holds on: that many short runs a second, and silence between them."""
    rate = layer["rate"]
    first, last = rate["from"], rate.get("to", rate["from"])
    held = max(1, n)
    out = np.zeros(n)
    bouts = layer.get("bouts")
    open_until, next_bout, at, size = (0.0 if bouts else np.inf), r.exponential(0.3) if bouts else np.inf, 0.0, 1.0
    while at * RATE < n:
        if bouts and at >= open_until:
            at = max(at, next_bout)
            open_until = at + r.uniform(0.02, 0.11) * time
            next_bout = open_until + r.gamma(2.0, 0.5) * time / bouts
            size = r.uniform(0.35, 1.0)
        begin = int(at * RATE)
        if begin >= n:
            break
        spit = _spit(layer["pitch"] * pitch * r.uniform(0.6, 1.6), r) * size * r.gamma(2.0, 0.5)
        out[begin:begin + len(spit)] += spit[:n - begin]
        at += time * r.gamma(1.6, 1.0 / 1.6) / (first * (last / first) ** (begin / held))
    return out


def gusts(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A storm's wind close by: thin air whistling past, `rate` gusts a second, each climbing to `pitch` Hz and
    falling back as it goes, nearly still between them. Its colour goes with its strength, or it is static."""
    rate = layer.get("rate", 1.0) / time
    blow = np.maximum(dsp.wander(n, rate, r) + 0.25, 0.0) ** 1.5 * np.exp(0.35 * dsp.wander(n, 7.0 * rate, r))
    strength = blow / (float(np.max(blow)) or 1.0)
    centre = np.maximum(np.log2(layer["pitch"] * pitch) - 2.2 * (1.0 - strength), np.log2(BANDS[0]))
    level = np.exp(-((np.log2(BANDS)[:, None] - centre[None]) / layer.get("wide", 0.45)) ** 2)
    return np.sum(bands(n, r) * level, axis=0) / np.sqrt(np.sum(level * level, axis=0)) * (0.02 + strength)


def drops(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Drops of water: each a tiny tick and its bubble's note, rising. `count` of them between `pitch`'s `from` and
    `to`, the first at once and the rest within `over` seconds; without `count`, `rate` a second, going on."""
    low, high = layer["pitch"]["from"] * pitch, layer["pitch"]["to"] * pitch
    if "count" in layer:
        whens = np.concatenate([[0.0], np.sort(r.uniform(0.0, 1.0, layer["count"] - 1) ** 1.6) * layer.get("over", 0.2) * time])
    else:
        whens = np.cumsum(r.exponential(time / layer.get("rate", 6.0), int(4 + 3 * layer.get("rate", 6.0) * n / RATE / time)))
    out = np.zeros(n)
    for k, when in enumerate(whens):
        begin = int(when * RATE)
        if begin >= n:
            break
        hz = low * (high / low) ** r.uniform()
        t = np.arange(min(n - begin, dsp.size_of(120.0 / hz))) / RATE - LEAD
        since = np.maximum(t, 0.0)
        note = np.sin(2.0 * np.pi * hz * since * (1.0 + 6.0 * since)) * np.exp(-since * hz / 14.0) * np.clip(t / 0.0002, 0.0, 1.0)
        out[begin:begin + len(t)] += note * (1.0 if k == 0 and "count" in layer else r.uniform(0.2, 0.8))
    return out


def chime(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A small bar touched: a clear note at `pitch`, its bright partials gone at once, `ring` seconds long. With
    `rate`, about that many a second go on being touched, softer and harder, on the bars of a scale up from `pitch`."""
    hz, ring = layer["pitch"] * pitch, layer.get("ring", 0.4) * time

    def bar(t: np.ndarray, note: float) -> Buffer:
        return partials(t, [(note * ratio * r.uniform(0.998, 1.002), level, ring * last) for ratio, level, last in BAR], r, 0.0004)
    if "rate" not in layer:
        return bar(np.arange(n) / RATE - LEAD, hz)
    out, long, at = np.zeros(n), dsp.size_of(1.2 * ring), 0.0
    while True:
        at += time * r.gamma(4.0, 0.25) / layer["rate"]
        begin = int(at * RATE)
        if begin >= n:
            return out
        out[begin:begin + long] += (bar(np.arange(long) / RATE - LEAD, hz * r.choice(SCALE)) * r.uniform(0.35, 1.0))[:n - begin]
