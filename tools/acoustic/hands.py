# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A string player's hands through a line, and the wood their string is on: what cello.py and strings.py
share. A hand is curves at `RATE_OF_HAND` points a second: pitch, loudness, the bow.
"""

from __future__ import annotations

import functools
import math
from typing import Sequence

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.lines import Note

RATE_OF_HAND = 500
LIFTS = {"staccato": 0.5, "marcato": 0.75, "accent": 0.85}  # the share of a short note the bow stays down


def ease(u: np.ndarray) -> np.ndarray:
    u = np.clip(u, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def wander(n: int, hz: float, r: np.random.RandomState) -> np.ndarray:
    return dsp.wander(n, hz * RATE / RATE_OF_HAND, r)


def restless(n: int, r: np.random.RandomState, low: float, high: float) -> np.ndarray:
    """How a living thing is never still: slow drifts large, quick ones small, at every speed between."""
    out, hz, share = np.zeros(n), low, 1.0
    while hz < high:
        out += wander(n, hz, r) * share
        hz, share = hz * 2.0, share * 2.0 ** -0.5
    return out / 1.6


def steps(points: Sequence[tuple[float, float]], t: np.ndarray, width: Sequence[float]) -> np.ndarray:
    """A curve that goes from one value to the next around each one's time, over its width."""
    out = np.full(len(t), float(points[0][1]))
    for (at, value), (_, before), w in zip(points[1:], points[:-1], width[1:]):
        out += (value - before) * ease((t - at) / w + 0.5)
    return out


def expand(x: np.ndarray, n: int, every: float = RATE / RATE_OF_HAND) -> np.ndarray:
    return np.interp(np.arange(n) / every, np.arange(len(x)), x)


def smoothed(x: np.ndarray, points: int) -> np.ndarray:
    kernel = np.hanning(points + 2)[1:-1]
    return np.convolve(np.pad(x, points, "edge"), kernel / kernel.sum(), "same")[points:-points]


class Hand:
    """One player's hands. `vibrato` in cents, `detune` in cents, `loose` in seconds. Attributes: `t`
    (seconds), `semi` (semitones over 1 Hz), `level` (0 to 1), `bow` (its speed, down or up), `grip` (0 to 1),
    `strokes` (when a new bow begins) and `r`, the player's own dice."""

    def __init__(self, notes: Sequence[Note], seconds: float, name: str, detune: float, loose: float, vibrato: float) -> None:
        r = self.r = dsp.dice(name)
        n = int(seconds * RATE_OF_HAND)
        t = self.t = np.arange(n) / RATE_OF_HAND
        starts = [x.start + float(r.normal(0, loose)) for x in notes]
        aims = [12 * math.log2(x.hz) + r.normal(0, detune) / 100 for x in notes]
        pitch = steps(list(zip(starts, aims)), t,
                      [0.03] + [0.028 + 0.008 * abs(b - a) + abs(r.normal(0, 0.012)) for a, b in zip(aims, aims[1:])])
        self.first, self.end = starts[0], notes[-1].start + notes[-1].seconds
        self.strokes = self._strokes(notes, starts)
        depth, rate, level = np.zeros(n), np.full(n, 5.2), np.zeros(n)
        for k, x in enumerate(notes):
            a, b = starts[k], starts[k + 1] if k + 1 < len(notes) else self.end
            inside, since, long = (t >= a) & (t < b), t - a, max(b - a, 1e-3)
            wait = float(r.uniform(0.12, 0.3)) if x.seconds > 0.7 else 0.08
            most = float(r.uniform(0.75, 1.2)) * (0.55 + 0.7 * x.level) * (1.0 if x.seconds > 0.5 else 0.45)
            arch = ease((since - wait) / float(r.uniform(0.35, 0.7))) * (1.0 - 0.35 * ease((since - long * 0.8) / (long * 0.2)))
            depth[inside] = (most * arch)[inside]
            rate[inside] = (5.0 + 0.35 * r.normal() + 0.7 * np.clip(since / 2.5, 0, 1) * r.uniform(0.4, 1.3))[inside]
            along = np.clip(since / long, 0, 1)
            swell = 1.0 + 0.13 * np.sin(np.pi * along ** r.uniform(0.6, 1.5))  # no note is held flat
            level[inside] = ((x.level + (x.level_end - x.level) * along) * swell)[inside]
        level[t < self.first] = notes[0].level
        depth, level, rate = (smoothed(c, max(3, int(0.05 * RATE_OF_HAND))) for c in (depth, level, rate))
        phase = np.cumsum(rate * (1.0 + 0.10 * wander(n, 1.1, r))) / RATE_OF_HAND + r.uniform()
        shake = np.sin(2 * np.pi * phase) + 0.13 * np.sin(4 * np.pi * phase + 0.7)
        pitch += vibrato / 100 * depth * (1.0 + 0.3 * wander(n, 0.9, r)) * (shake - 0.25)
        pitch += 0.03 * wander(n, 2.2, r) + 0.012 * wander(n, 17, r)
        self.semi = pitch - 0.35 * np.exp(-np.maximum(t - self.first, 0) / 0.035) * (t > self.first - 0.02) * r.uniform(0.2, 1)
        self.level = level * (1.0 + 0.06 * wander(n, 2.5, r))
        way, grip, side = 1, ease((t - self.first) / r.uniform(0.05, 0.09)), np.ones(n)
        for at in self.strokes[1:]:  # the bow slows to nothing and turns
            way = -way
            grip = grip * np.clip(np.abs(t - at) / float(r.uniform(0.028, 0.05)), 0, 1) ** 0.8
            side = np.where(t >= at, way, side)
        for x in notes:  # a short note stops short: the bow is lifted, or held still
            if x.touch in LIFTS:
                stop = x.start + x.seconds * LIFTS[x.touch]
                after = (t > stop) & (t < x.start + x.seconds - 0.012)
                grip[after] *= np.exp(-(t[after] - stop) / 0.03)
        self.grip = grip * np.where(t > self.end - 0.02, np.exp(-np.maximum(t - self.end + 0.02, 0) * 22.0), 1.0)
        self.bow = self.grip * side

    def _strokes(self, notes: Sequence[Note], starts: list[float]) -> list[float]:
        """A new bow at each note not slurred, and every couple of seconds inside a slur."""
        found, last = [starts[0]], starts[0]
        for k in range(1, len(notes)):
            apart = notes[k].touch != "legato" or notes[k].start - (notes[k - 1].start + notes[k - 1].seconds) > 0.01
            if apart or starts[k] - last > 1.6 + self.r.uniform(0, 0.8):
                found.append(starts[k])
                last = starts[k]
        return found


@functools.lru_cache(maxsize=32)
def wood(points: tuple[tuple[float, float], ...], seed: str, density: float = 38.0, narrow: tuple[float, float] = (12.0, 30.0),
         size: int = 8192, own: tuple[tuple[float, float, float], ...] = ()) -> Buffer:
    """A wooden body as an impulse response: its own ringing modes about `density` Hz apart under a curve
    ([Hz, dB]), so its peaks and dips stay put while a note's pitch moves under them. `own`: modes it is
    known by, (Hz, dB, how narrow)."""
    r = dsp.dice("wood", seed)
    t = np.arange(size) / RATE
    x, y = [math.log2(p[0]) for p in points], [p[1] for p in points]
    modes, hz = list(own), points[0][0]
    while hz < points[-1][0]:
        hz += density * (1.0 + hz / 2500.0) * r.uniform(0.4, 1.6)
        modes.append((hz, float(np.interp(math.log2(hz), x, y)) + r.normal(0, 2.5), r.uniform(*narrow)))
    out = np.zeros(size)
    for hz, gain, q in modes:
        fall = np.pi * hz / q
        out += dsp.db(gain) * fall / np.pi / 60.0 * np.sin(2 * np.pi * hz * t + r.uniform(0, 2 * np.pi)) * np.exp(-fall * t)
    return out
