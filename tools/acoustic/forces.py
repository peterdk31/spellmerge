# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Two things that go on and are still made of events: `thrum`, a force held against something, as thunder
that does not leave off, and `rolling`, boulders going round and round a hole. Neither has a note that stays
nor a noise that runs on; what makes them one sound is that their blows come before the last has died."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer
from acoustic.paint import breaks, peak, push, sizes, unit

ANSWERS = 12  # different blows a thing has in it


def _laid(n: int, events: list[tuple[float, float, int]], answers: list[Buffer]) -> Buffer:
    """Each event, (second, level, which answer), where it comes."""
    out = np.zeros(n)
    for k, answer in enumerate(answers):
        taps = np.zeros(n)
        for at, level, which in events:
            if which == k and at * RATE < n:
                taps[int(at * RATE)] += level
        if taps.any():
            out += dsp.convolve(taps, answer)
    return out


def thrum(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """One soft, low shove after another, `rate` a second and never evenly (an even one is a motor), about
    `pitch` Hz and no two of a pitch (one is a drone). `bite`: how much of what it is held against breaks
    away, a few small breaks under some of the shoves; `ring` how long a shove lasts, in seconds."""
    hz, ring, bite = layer["pitch"] * pitch, layer.get("ring", 0.16) * time, layer.get("bite", 0.3)
    m = dsp.size_of(ring * 1.6 + 0.05)
    answers = []
    for k in range(ANSWERS):
        own = hz * 2.0 ** ((k / (ANSWERS - 1) - 0.5) * 0.95)
        shove = push(m, r, own * 1.35, own, 0.03, ring * (hz / own) ** 0.4, 0.75) * dsp.rise(m, r.uniform(0.006, 0.014))
        slab = struck.strike("stone", own * r.uniform(2.1, 2.9), 0.32, 0.5, m, r)
        answers.append(dsp.ends(unit(shove) + 0.45 * unit(slab) * dsp.rise(m, 0.003), 0.002))
    events, times, big, at = [], [], [], 0.0
    while at < n / RATE:
        size = 0.45 + 0.55 * float(r.uniform()) ** 1.6
        events.append((at, size, int(r.randint(ANSWERS))))
        if r.uniform() < 0.55:
            some = int(1 + r.poisson(2.5))
            times.extend(at + r.exponential(0.012, some))
            big.extend(sizes(r, some, 0.9, 0.1) * size)
        at += r.gamma(4.0, 0.25) * time / layer["rate"]
    out = unit(_laid(n, events, answers))
    here = [k for k, moment in enumerate(times) if moment < n / RATE - 0.03]
    grit = breaks(n, r, [times[k] for k in here], [big[k] for k in here], 420.0 * pitch, 1900.0 * pitch, 0.8)
    return out + peak(grit) * 1.6 * bite


def rolling(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """`stones` boulders rolling round a stone bowl, once round in `turn` seconds: knock on knock, each stone
    louder and clearer as it comes past you and dull behind the hole. `turn` going down is a thing drawn in,
    as a coin in a funnel; `grain` how many knocks a second it rolls over at a turn of one second."""
    turns = layer["turn"]
    first, last = turns["from"] * time, turns.get("to", turns["from"]) * time
    hz, seconds, stones = layer["pitch"] * pitch, n / RATE, layer.get("stones", 2)
    m = dsp.size_of(0.3)
    near, far = [], []
    for k in range(ANSWERS):
        own = hz * 2.0 ** ((k / (ANSWERS - 1) - 0.5) * 0.9)
        weight = unit(push(m, r, own * 0.75, own * 0.5, 0.02, 0.17, 0.6))
        near.append(dsp.ends(0.8 * unit(struck.strike("stone", own, 0.6, 0.9, m, r)) + 0.8 * weight, 0.001))
        far.append(dsp.ends(0.45 * unit(struck.strike("stone", own * 0.8, 0.22, 0.9, m, r)) + 0.8 * weight, 0.002))
    events: list[tuple[float, float, int]] = []
    for stone in range(stones):
        own = r.uniform(0.92, 1.08) if stone else 1.0
        round_, at = stone / stones, 0.0
        while at < seconds:
            turn = first * (last / first) ** min(1.0, at / seconds) * own
            close = (0.5 - 0.5 * math.cos(2.0 * math.pi * (round_ % 1.0))) ** 1.5
            level = (0.1 + 0.9 * close) * float(r.gamma(2.5, 0.4)) * (0.8 ** stone)
            which = int(r.randint(ANSWERS)) + (0 if r.uniform() < close else ANSWERS)
            events.append((at, level, which))
            wait = r.gamma(3.0, 1.0 / 3.0) * turn / layer.get("grain", 26.0)
            at += wait
            round_ += wait / turn
    return _laid(n, events, near + far)
