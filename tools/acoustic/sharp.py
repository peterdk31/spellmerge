# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Sharp and light: the sources of the sounds the owner picked on 2026-12-22 ("sharper and lighter"; docs/STYLE.md,
"Sound"). Each is one clean thing with its front at once and nothing crumbling after it: `crack`, `rush` (air going
by), `tap` (a light body), `disc` (a coin), `flame` (it catches, or burns on in licks) and `spark` (one, or some a
second). A sound is one of them, or two or three that start together.
"""

from __future__ import annotations

from typing import Sequence

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer

LEAD = 0.0003  # seconds of silence before a front, so the start's own fade takes nothing off it
BANDS = 80.0 * 2.0 ** (np.arange(31) * 0.25)  # Hz: quarter octaves, to 14.5 kHz
BAND_WIDE = 0.16  # octaves
DISC = ((1.0, 1.0), (1.73, 0.6), (2.33, 0.75), (3.91, 0.36), (4.11, 0.3), (6.3, 0.12))  # a free disc's partials: ratio, level
TAP = ((1.0, 1.0, 1.0), (1.52, 0.55, 0.8), (2.17, 0.3, 0.6), (2.9, 0.16, 0.45))  # a light body's: ratio, level, ring
SPARK = ((1.0, 0.8, 0.02), (1.7, 0.6, 0.015), (2.6, 0.4, 0.01))  # a spark's: ratio, level, seconds
TOP = 15000.0  # Hz: no partial above it


def _since(n: int, at: float = 0.0) -> np.ndarray:
    return np.arange(n) / RATE - at - LEAD


def _bands(n: int, r: np.random.RandomState) -> np.ndarray:
    """Noise in each of BANDS, a row each, all as loud."""
    size = dsp.fast_size(n + 4096)
    spectrum = np.fft.rfft(r.normal(size=size))
    octave = np.log2(np.maximum(np.fft.rfftfreq(size, 1.0 / RATE), 1.0))
    rows = np.stack([np.fft.irfft(spectrum * np.exp(-((octave - np.log2(hz)) / BAND_WIDE) ** 2), size)[2048:2048 + n] for hz in BANDS])
    return rows / np.sqrt(np.mean(rows * rows, axis=1))[:, None]


def _partials(t: np.ndarray, parts: Sequence[tuple[float, float, float]], r: np.random.RandomState, front: float) -> Buffer:
    """A struck thing's own partials (Hz, level, seconds to die by 60 dB), each dying alone from t = 0."""
    since = np.maximum(t, 0.0)
    out = np.zeros(len(t))
    for hz, level, dies in parts:
        phase = r.uniform(0.0, 0.4)
        if hz < TOP:
            out += level * np.sin(2.0 * np.pi * hz * since + phase) * np.exp(-6.9 * since / dies)
    return out * np.clip(t / front, 0.0, 1.0)


def _crack(t: np.ndarray, low: float, high: float, last: float, r: np.random.RandomState) -> Buffer:
    since = np.maximum(t, 0.0)
    torn = dsp.equalise(r.normal(size=len(t)) * (t > 0.0) * np.exp(-since / (1.8 * last)),
                        [{"type": "high", "hz": low}, {"type": "low", "hz": high}])
    s = since / 0.00009  # the front itself: the air pressed once, and its pull back
    front = s * np.exp(1.0 - s) - 0.45 * (s / 2.4) * np.exp(1.0 - s / 2.4)
    return 0.8 * torn / (np.max(np.abs(torn)) or 1.0) + 0.8 * front


def _tap(t: np.ndarray, hz: float, last: float, r: np.random.RandomState) -> Buffer:
    return _partials(t, [(hz * ratio * r.uniform(0.97, 1.03), level, last * ring) for ratio, level, ring in TAP], r, 0.0006)


def _spark(t: np.ndarray, hz: float, r: np.random.RandomState) -> Buffer:
    parts = [(hz * ratio * r.uniform(0.8, 1.25), level, last) for ratio, level, last in SPARK]
    return _crack(t, 1500.0, 9000.0, 0.0018, r) + 0.55 * _partials(t, parts, r, 0.00015) + 0.25 * _tap(t, 420.0, 0.044, r)


def crack(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """One clean break, its colour between `pitch`'s `from` and `to`, gone after about `last` seconds."""
    band = layer["pitch"]
    return _crack(_since(n), band["from"] * pitch, band.get("to", 8000.0) * pitch, layer.get("last", 0.003) * time, r)


def tap(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """The light body of a blow: a few close notes from `pitch` up, `ring` seconds long. It weighs, and never booms."""
    return _tap(_since(n), layer["pitch"] * pitch, layer.get("ring", 0.08) * time, r)


def rush(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Air going by: one hump of it, `wide` octaves, whose colour goes along `path` ([second, Hz] points). Its layer's
    `env` is how it comes and goes: at once, or it is heard late."""
    path = layer["path"]
    centre = np.interp(np.arange(n) / RATE, [p[0] * time for p in path], [np.log2(p[1] * pitch) for p in path])
    wide = layer.get("wide", 0.7)
    away = np.log2(BANDS)[:, None] - centre[None]
    level = np.exp(-(away / (wide * np.where(away < 0.0, 1.5, 1.15))) ** 2)
    return np.sum(_bands(n, r) * level, axis=0) / np.sqrt(np.sum(level * level, axis=0))


def disc(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A coin struck and free to ring: a thin disc's partials, each a close pair that beats, `ring` seconds long."""
    low, ring = layer["pitch"] * pitch, layer.get("ring", 0.4) * time
    t = _since(n)
    out = 0.5 * _crack(t, 3500.0, 12000.0, 0.0006, r)
    for ratio, level in DISC:
        hz = low * ratio * r.uniform(0.985, 1.015)
        for beside in (1.0, 1.0 + r.uniform(0.002, 0.006)):
            out += _partials(t, [(hz * beside, level * r.uniform(0.6, 1.1), ring * ratio ** -0.55 * r.uniform(0.8, 1.15))], r, 0.00008)
    return out


def flame(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Burning gas, from `pitch` up, `tilt` dB an octave: every colour of it flickers partly by itself, `rate` times a
    second. With `licks` it burns on: a tongue comes that often a second, tears off and is nearly gone before the next.
    A flame that does not flicker or lick is static."""
    low, tilt, rate = layer["pitch"] * pitch, layer.get("tilt", -1.6), layer.get("rate", 15.0)
    together = dsp.wander(n, rate, r)
    out = np.zeros(n)
    for hz, band in zip(BANDS, _bands(n, r)):
        octave = float(np.log2(hz / 500.0))
        own = dsp.wander(n, rate * (1.0 + 0.35 * max(octave, 0.0)), r)
        level = dsp.db(tilt * max(octave, -1.5) - 18.0 * max(float(np.log2(low / hz)), 0.0))
        out += band * np.exp(1.15 * (0.75 * together + 0.65 * own)) * level
    if "licks" in layer:
        licks = layer["licks"] / time
        out *= 0.05 + 1.6 * np.maximum(dsp.wander(n, licks, r) + 0.12, 0.0) ** 1.2 * np.exp(0.5 * dsp.wander(n, 3.0 * licks, r))
    return out


def spark(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A clean snap of a spark, one at the start; with `rate`, about that many a second, by chance, big and small."""
    hz = layer.get("pitch", 1900.0) * pitch
    if "rate" not in layer:
        return _spark(_since(n), hz, r)
    out, size, at = np.zeros(n), dsp.size_of(0.06), 0.0
    while True:
        at += r.exponential(time / layer["rate"])
        first = int(at * RATE)
        if first >= n:
            return out
        one = _spark(_since(size), hz * r.uniform(0.7, 1.45), r) * dsp.db(-r.exponential(6.0))
        out[first:first + size] += one[:n - first]


bands, partials = _bands, _partials  # what other modules build their own light sounds of
