# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What flies and streams: the sources that tell the carriers apart, beside sharp.py's, and as sharp and light.
`beats` (air in beats: a wing, a thing turning as it flies, a beam held), `snaps` (a run of clean snaps: a spark
jumping again, a saw's teeth), `hoop` (a steel ring struck) and `drops` (water flung). The first of each is the loudest.
"""

from __future__ import annotations

import numpy as np

from acoustic import dsp, sharp
from acoustic.dsp import RATE, Buffer
from acoustic.struck import strike

# A ring bending in its own plane: n(n^2 - 1) / sqrt(n^2 + 1), n from 2, by the first. No coin's, and no chord.
HOOP = ((1.0, 1.0), (2.83, 0.8), (5.42, 0.5), (8.77, 0.2))
SNAP_SECONDS = 0.06
DROP_SECONDS = 0.08


def beats(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Air in beats, the first at once: `rate` a second (`from`, `to`), each beat's colour going over `pitch`, `wide`
    octaves, dying within `last` of the way to the next, `uneven` in when, how loud and how high. Each is `lose` dB
    under the one before."""
    rate, colour = layer["rate"], layer["pitch"]
    uneven, last, lose = layer.get("uneven", 0.2), layer.get("last", 0.5), layer.get("lose", 0.0)
    seconds = n / RATE
    level, path, at, k = np.zeros(n), [], 0.0, 0
    while at < seconds:
        along = at / seconds
        gap = time / (rate["from"] * (rate.get("to", rate["from"]) / rate["from"]) ** along)
        gap *= 1.0 + uneven * float(r.uniform(-1.0, 1.0))
        first, end = int(at * RATE), min(n, int((at + gap) * RATE))
        t = np.arange(end - first) / RATE
        size = dsp.db(-lose * k - (8.0 * uneven * float(r.uniform(0.0, 1.0)) if k else 0.0))
        front = min(0.003, 0.1 * gap)
        level[first:end] = size * np.minimum(t / front, 1.0) * np.exp(-3.0 * t / (last * gap)) * np.minimum((gap - t) / (0.1 * gap), 1.0).clip(0.0)
        high = 2.0 ** (uneven * float(r.uniform(-1.0, 1.0)))
        path += [[at, colour["from"] * high], [at + 0.95 * gap, colour.get("to", colour["from"]) * high]]
        at, k = at + gap, k + 1
    return sharp.rush({"path": path, "wide": layer.get("wide", 0.7)}, n, pitch, 1.0, r) * level


def snaps(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """`count` clean snaps, each `last` long and coloured by `pitch`, the first at once and the loudest. The next comes after
    `gap` seconds, each gap `keep` of the one before (under 1 they quicken), each snap `lose` dB weaker. `steel` (0 to 1)
    is how much a thin steel edge, `note` Hz, answers each: 0 a spark, 1 a saw's tooth."""
    out, size = np.zeros(n), dsp.size_of(SNAP_SECONDS)
    uneven, steel = layer.get("uneven", 0.15), layer.get("steel", 0.0)
    away = np.minimum(4.0 * (1.0 - np.arange(size) / size), 1.0)  # each is silent by its end, however long its `last`
    at, gap = 0.0, layer.get("gap", 0.02) * time
    for k in range(layer["count"]):
        first = int(at * RATE)
        if first >= n:
            break
        high = pitch * 2.0 ** (0.8 * uneven * float(r.uniform(-1.0, 1.0)))
        one = sharp.crack({"pitch": layer["pitch"], "last": layer.get("last", 0.002)}, size, high, 1.0, r)
        if steel > 0.0:
            one = one + 1.2 * steel * dsp.ends(strike("thin_steel", layer.get("note", 1400.0) * high, 0.8, 0.5, size, r), sharp.LEAD)
        out[first:first + size] += (one * away * dsp.db(-layer.get("lose", 3.0) * k))[:n - first]
        at += gap * (1.0 + uneven * float(r.uniform(-1.0, 1.0)))
        gap *= layer.get("keep", 1.0)
    return out


def hoop(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A steel ring struck, its lowest note `pitch`, dead after `ring` seconds, its high notes long before: an edge, not a bell."""
    low, ring = layer["pitch"] * pitch, layer.get("ring", 0.15) * time
    t = np.arange(n) / RATE - sharp.LEAD
    since = np.maximum(t, 0.0)
    out = np.zeros(n)
    for ratio, level in HOOP:
        hz = low * ratio * r.uniform(0.98, 1.02)
        if hz * 1.01 < sharp.TOP:
            for beside in (1.0, 1.0 + r.uniform(0.003, 0.009)):  # no ring is quite round: each note is two
                out += level * r.uniform(0.6, 1.1) * np.sin(2.0 * np.pi * hz * beside * since) * np.exp(-6.9 * since / (ring * ratio ** -0.5))
    return out * np.clip(t / 0.0002, 0.0, 1.0)


def drops(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Water flung: `count` drops inside `over` seconds, the first at once and the biggest. Each is a tick and its bubble,
    between `pitch`'s `from` and `to`, whose note runs up as it closes."""
    out, size = np.zeros(n), dsp.size_of(DROP_SECONDS)
    low, high = layer["pitch"]["from"] * pitch, layer["pitch"].get("to", layer["pitch"]["from"]) * pitch
    count, t = layer["count"], np.arange(size) / RATE - sharp.LEAD
    since = np.maximum(t, 0.0)
    rest = np.sort(r.uniform(0.0, 1.0, count - 1)) * layer.get("over", 0.05) * time
    for k, at in enumerate([0.0, *rest.tolist()]):
        first = int(at * RATE)
        if first >= n:
            break
        small = float(r.uniform(0.2, 1.0)) if k else 0.0
        hz, dies = low * (high / low) ** small, 0.045 * (1.0 - 0.6 * small)
        bubble = np.sin(2.0 * np.pi * hz * (since + 6.0 * since * since)) * np.exp(-6.9 * since / dies) * np.clip(t / 0.0008, 0.0, 1.0)
        tick = sharp.crack({"pitch": {"from": 1500.0, "to": 6000.0}, "last": 0.0012}, size, pitch, 1.0, r)
        out[first:first + size] += ((bubble + 0.5 * tick) * dsp.db(-9.0 * small))[:n - first]
    return out
