# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Wind, two ways, both picked by the owner (2026-12-22): `gaps`, past posts, edges and gaps, for rooms with
walls and ruins; `open_ground`, for wide places. Neither is noise put through a filter, which is heard as
static however it is shaped, and neither stops dead between its gusts, or it is puffs and no wind."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.paint import unit

RISES = 0.55  # the share of a gust it takes to build
EDGES, SPAN = 20, 9.0  # how many posts and edges, and how many times the lowest one's note the highest's is
GAPS = ((1.58, 1.0), (2.5, 0.8), (4.23, 0.4))  # the gaps that sing: times the lowest note, how loud
SMALL, BIG = 0.0004, 0.004  # seconds: the whirls of open ground, from the first swing's width
CROWD = 130.0  # whirls a second


def _speed(layer: dict, n: int, time: float, r: np.random.RandomState) -> np.ndarray:
    """How fast it blows, about 1 at a gust's height and never nothing: a slow wander at `calm`, gusts `rate` a
    second and `last` long (the first at once), and eddies in it all."""
    rate, last = layer.get("rate", 0.35) / time, layer.get("last", 1.6) * time
    t = np.arange(n) / RATE
    speed = layer.get("calm", 0.45) * (1.0 + 0.35 * dsp.wander(n, 0.35, r))
    at, size = 0.03 * last, 1.0
    while at < n / RATE:
        rises, falls = (share * last * r.uniform(0.7, 1.4) for share in (RISES, 1.0 - RISES))
        here = slice(int(at * RATE), int((at + rises + 9.0 * falls) * RATE) + 1)  # past that nothing of it is left
        since = t[here] - at
        up = np.clip(since / rises, 0.0, 1.0)
        speed[here] += size * np.where(since < rises, up * up * (3.0 - 2.0 * up), np.exp(-np.maximum(since - rises, 0.0) / falls))
        at += r.gamma(4.0, 0.25) / rate
        size = r.uniform(0.45, 1.0)
    eddies = sum(dsp.wander(n, 1.2 * 2.0 ** k, r) * 2.0 ** (-k / 3.0) for k in range(5))
    return np.clip(speed * np.exp(0.16 * eddies), 0.12, 2.0)


def _edge(speed: np.ndarray, note: float, loose: float, power: float, late: float, r: np.random.RandomState) -> Buffer:
    """What one thing in the wind sings: whirls come off it as often as the air is fast, in trains with quiet
    between them. `loose` is how unsteady its note is, `power` how much louder it gets with the wind."""
    n = len(speed)
    here = np.interp(np.arange(n) - late * RATE, np.arange(n), speed) * (1.0 + 0.10 * dsp.wander(n, 1.7, r) + 0.05 * dsp.wander(n, 6.0, r))
    here = np.maximum(here, 0.05)
    hz = note * here ** 0.8 * (1.0 + loose * (dsp.wander(n, note * 0.10, r) + 0.6 * dsp.wander(n, note * 0.03, r)))
    phase = 2.0 * np.pi * (np.cumsum(hz) / RATE + r.uniform())
    trains = np.maximum(0.0, 0.40 + 0.55 * dsp.wander(n, max(2.0, note * 0.035), r) + 0.95 * dsp.wander(n, 1.6, r))
    return (np.sin(phase) + 0.18 * np.sin(2.0 * phase + 1.0)) * here ** power * trains


def gaps(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Past posts, edges and gaps: each has its own low note, and all of them climb and sink together as the
    wind does. `pitch` is the lowest; `sing` how much the gaps stand out."""
    speed, low = _speed(layer, n, time, r), layer.get("pitch", 62.0) * pitch
    edges = np.zeros(n)
    for k in range(EDGES):
        ratio = SPAN ** ((k + r.uniform()) / EDGES)
        edges += _edge(speed, low * ratio, 0.075, 2.4, r.uniform(0.0, 0.35), r) * ratio ** -0.62 * r.uniform(0.4, 1.0)
    singing = sum(_level(_edge(speed, low * ratio, 0.016, 3.4, r.uniform(0.05, 0.25), r)) * loud for ratio, loud in GAPS)
    return unit(_level(edges) + singing * layer.get("sing", 0.8))


def open_ground(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Over open ground: single whirls going by, each one push and pull of air, the big slow and the small
    quick, more and harder as it blows, in uneven crowds. Much room blurs them into static: keep it dry."""
    speed = _speed(layer, n, time, r)
    crowd = speed ** 1.6 * np.exp(0.6 * sum(dsp.wander(n, 1.5 * 2.0 ** k, r) * 0.8 ** k for k in range(5)))
    passed = np.cumsum(crowd / np.mean(crowd)) * CROWD / RATE
    out = np.zeros(n)
    for at in np.interp(r.uniform(0.0, passed[-1], max(1, int(n * CROWD / RATE))), passed, np.arange(n)):
        fast = speed[int(at)]
        size = SMALL * (BIG / SMALL) ** (r.uniform() ** 0.9)
        wide = size / pitch / fast ** 0.7 * RATE
        first, end = max(0, int(at - 4.0 * wide)), min(n, int(at + 4.0 * wide) + 2)
        u = (np.arange(first, end) - at) / wide
        out[first:end] -= u * np.exp(0.5 - 0.5 * u * u) * fast ** 2 * (size / SMALL) ** 0.3 * r.choice((-1.0, 1.0)) * r.gamma(2.0, 0.5)
    return unit(dsp.equalise(out, [{"type": "high", "hz": 28.0}]))


def _level(x: Buffer) -> Buffer:
    """`x` at an average level of 1."""
    return x / (math.sqrt(float(np.mean(x * x))) or 1.0)
