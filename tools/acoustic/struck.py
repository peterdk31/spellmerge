# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Things that are struck: bars, plates, stones, glass and ice as sets of ringing modes, drum skins,
heavy blows, and debris (many small pieces landing).

A body rings at its modes, each dying at its own pace (the high ones first); a blow wakes them by how
hard and how long it touches: a soft, long touch never wakes the high modes, so velocity and
`hardness` change the tone and not only the level. Every strike moves the modes' balance a little
(another spot was hit), so no two are the same.
"""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp, materials
from acoustic.dsp import RATE, Buffer

SKIN_MODES = ((1.0, 1.0), (1.594, 0.85), (2.136, 0.6), (2.296, 0.55), (2.653, 0.42), (2.918, 0.4), (3.156, 0.28),
              (3.501, 0.26), (3.6, 0.2), (4.06, 0.15), (4.6, 0.12), (5.13, 0.09))
KETTLE_MODES = ((1.0, 1.0), (1.504, 0.8), (1.742, 0.25), (2.0, 0.55), (2.245, 0.2), (2.494, 0.4), (2.98, 0.27),
                (3.46, 0.17), (3.93, 0.1))


def ring(n: int, freqs: np.ndarray, levels: np.ndarray, t60s: np.ndarray, phases: np.ndarray,
         bend: float = 0.0, bend_time: float = 0.04) -> Buffer:
    """A sum of modes dying away; `bend` is how much sharp (a share) they start, falling back in
    about `bend_time` seconds, as a skin struck hard does."""
    out = np.zeros(n)
    t = np.arange(n) / RATE if bend else None
    warped = t + bend * bend_time * (1.0 - np.exp(-t / bend_time)) if bend else None
    for f, level, t60, phase in zip(freqs, levels, t60s, phases):
        if f >= RATE * 0.45 or level < 1e-5:
            continue
        m = min(n, dsp.size_of(t60 * 1.25))
        if bend:
            part = np.sin(2.0 * np.pi * f * warped[:m] + phase) * np.exp(-6.907755 / t60 * t[:m])
        else:
            part = _turning(2j * np.pi * f / RATE - 6.907755 / (t60 * RATE), phase, m)
        tail = min(m, 256)
        part[m - tail:] *= np.linspace(1.0, 0.0, tail)
        out[:m] += level * part
    return out


def _turning(turn: complex, phase: float, m: int) -> Buffer:
    """The imaginary part of exp(turn * i + phase), `m` samples of it: a block of turns, turned on a
    block at a time (many times quicker than a sine and a decay a sample)."""
    block = 512
    near = np.exp(turn * np.arange(block))
    far = np.exp(turn * block * np.arange(-(-m // block)) + 1j * phase)[:, None]
    return (far.real * near.imag + far.imag * near.real).reshape(-1)[:m]


def touch(f: np.ndarray, contact: float) -> np.ndarray:
    """How much a touch of `contact` seconds (a raised cosine) wakes a mode at `f`: whole at the
    bottom, falling fast past one over its length."""
    u = f * contact
    base = np.abs(np.sinc(u)) / np.maximum(1e-3, np.abs(1.0 - u ** 2))
    return np.minimum(1.0, np.maximum(base, 0.12 / (1.0 + u ** 1.5)))


def contact_of(hardness: float) -> float:
    """Seconds of contact: 7 ms for a soft mallet (0) to 0.1 ms for a hard edge (1)."""
    return 0.007 * (0.0001 / 0.007) ** hardness


def strike(material: str, pitch: float, hardness: float, decay: float, n: int, r: np.random.RandomState,
           count: int | None = None) -> Buffer:
    """One blow on a body of `material` whose lowest mode is at `pitch` Hz."""
    m = materials.MATERIALS[material]
    total = count or m.modes
    k = np.arange(total)
    ratios = np.array([m.ratios[i] if i < len(m.ratios) else m.ratios[-1] * (1.0 + m.spread * (i - len(m.ratios) + 1))
                       for i in k])
    ratios = ratios * (1.0 + m.uneven * r.uniform(-1.0, 1.0, total) * (k > 0))
    freqs = pitch * ratios
    t60s = m.t60 * decay * (np.maximum(freqs, 40.0) / 400.0) ** -m.damping * r.uniform(0.8, 1.25, total)
    levels = ratios ** -m.tilt * r.uniform(0.4, 1.0, total) * touch(freqs, contact_of(hardness))
    phases = r.uniform(-0.4, 0.4, total)
    if m.doublet:  # a real round body has each mode twice, a hair apart: the slow beat in a bell
        apart = m.doublet * r.uniform(0.4, 1.0, total)
        freqs = np.concatenate([freqs, freqs + apart])
        levels = np.concatenate([levels, levels * r.uniform(0.4, 0.8, total)])
        t60s, phases = np.tile(t60s, 2), np.concatenate([phases, r.uniform(-0.4, 0.4, total)])
    out = ring(n, freqs, levels, t60s, phases, m.bend, 0.012)
    k_noise = min(n, dsp.size_of(m.noise_time))
    if m.noise > 0.0 and k_noise > 8:  # the scrape and crumble of the touch itself
        crumb = dsp.white(k_noise, r) * np.exp(-np.arange(k_noise) * (5.0 / k_noise))
        top = min(16000.0, 0.7 / contact_of(hardness) + pitch)
        crumb = dsp.equalise(crumb, [{"type": "low", "hz": top}, {"type": "high", "hz": max(40.0, pitch * 0.7)}])
        out[:k_noise] += crumb * m.noise * (float(np.max(np.abs(out))) or 1.0) * 1.6
    return out * dsp.rise(n, contact_of(hardness))


def body(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    return strike(layer["material"], layer["pitch"] * pitch, layer.get("hardness", 0.5), layer.get("ring", 1.0) * time,
                  n, r, layer.get("modes"))


def skin(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A drum: a skin over a shell (or a kettle's tuned one), struck with a mallet."""
    f0 = layer["pitch"] * pitch
    hardness = layer.get("hardness", 0.3)
    velocity = layer.get("velocity", 1.0)
    kettle = layer.get("drum", "shell") == "kettle"
    modes = KETTLE_MODES if kettle else SKIN_MODES
    freqs = f0 * np.array([m[0] for m in modes]) * (1.0 + 0.004 * r.uniform(-1, 1, len(modes)))
    levels = np.array([m[1] for m in modes]) * r.uniform(0.7, 1.0, len(modes))
    levels[1:] *= 0.5 if kettle else 0.8
    bright = min(1.0, hardness + 0.25 * (velocity - 0.7))
    levels = levels * touch(freqs, contact_of(max(0.0, bright)) * 0.8)
    t60 = layer.get("ring", 1.0) * time
    t60s = t60 * (freqs / f0) ** (-0.55 if kettle else -1.1) * r.uniform(0.85, 1.15, len(modes))
    bend = layer.get("bend", 0.06) * velocity ** 2
    phases = r.uniform(-1.9, 1.9, len(modes))  # the skin is never struck at one point, so they do not start as one
    phases[0] = 0.0
    out = ring(n, freqs, levels, t60s, phases, bend, 0.035)
    # The mallet's knock and the air it throws: a short dull noise, brighter for a harder blow.
    k = min(n, dsp.size_of(0.09))
    knock = dsp.white(k, r) * np.exp(-np.arange(k) / (RATE * (0.006 + 0.012 * (1.0 - hardness))))
    knock = dsp.equalise(knock, [{"type": "low", "hz": 350.0 + 3800.0 * bright ** 1.5}, {"type": "high", "hz": f0}])
    out[:k] += knock * layer.get("knock", 0.5) * velocity * 0.8
    shell = strike("wood", f0 * 3.7, bright, 0.8, n, r)
    out += shell * layer.get("shell", 0.12)
    return out * dsp.rise(n, 0.001 + 0.004 * (1.0 - bright))


def thump(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """The weight of a blow: air and ground pushed once. A low tone falling to `to` as it dies, with
    the uneven pressure of something real in it."""
    high, low = layer["from"] * pitch, layer["to"] * pitch
    fall, t60 = layer.get("fall", 0.06) * time, layer.get("ring", 0.4) * time
    t = np.arange(n) / RATE
    f = low + (high - low) * np.exp(-t / fall)
    f = f * (1.0 + 0.03 * dsp.wander(n, 14.0, r))
    tone = np.sin(2.0 * np.pi * np.cumsum(f) / RATE) * np.exp(-6.907755 / t60 * t)
    rough = dsp.sweep(dsp.white(n, r), "low", np.maximum(40.0, f * 1.6), 0.8) * np.exp(-6.907755 / (t60 * 0.8) * t)
    out = tone + rough * layer.get("rough", 0.4) * 3.0
    return out * dsp.rise(n, layer.get("soften", 0.004))


def debris(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Pieces landing: `count` small strikes, most of them soon and small, thinning out over `over` seconds."""
    out = np.zeros(n)
    over = layer.get("over", 0.4) * time
    low, high = layer["pitch"]["from"] * pitch, layer["pitch"].get("to", layer["pitch"]["from"]) * pitch
    count = max(1, int(round(layer["count"] * r.uniform(0.85, 1.15))))
    times = np.sort(r.uniform(0.0, 1.0, count) ** layer.get("bunch", 1.8)) * over
    for at in times.tolist():
        start = int(at * RATE)
        size = float(r.uniform(0.0, 1.0)) ** 0.5  # 1 the smallest piece: high and quiet
        f = low * (high / low) ** size
        m = min(n - start, dsp.size_of(0.6 * layer.get("ring", 1.0) + 0.05))
        if m < 64:
            continue
        level = (1.15 - size) ** 1.3 * (1.0 - 0.7 * at / over) * float(r.uniform(0.35, 1.0))
        out[start:start + m] += dsp.ends(strike(layer["material"], f, layer.get("hardness", 0.55),
                                                layer.get("ring", 1.0), m, r, layer.get("modes", 7)), 0.0008) * level
    return out
