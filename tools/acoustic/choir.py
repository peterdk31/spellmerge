# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A choir of single singers. Each closing of a singer's cords rings their throat once: a short grain of
six dying tones, the vowel's. A hundred to a few hundred of those a second are the voice, so its vowel
stays where the mouth is while the pitch moves, and every singer has their own size, moment, vibrato and
drift. They breathe before a phrase and hardly under it: many breaths that never stop add up to a hiss.
"""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer, db
from acoustic.hands import RATE_OF_HAND, ease, expand, restless, steps
from acoustic.lines import Note
from acoustic.stereo import pan

# (Hz, how wide, dB) of a man's throat; a woman's is shorter.
VOWELS: dict[str, tuple[tuple[float, float, float], ...]] = {
    "ah": ((640, 85, 0), (1080, 105, -4), (2450, 190, -9), (2850, 200, -10), (3350, 240, -15), (4500, 300, -34)),
    "oh": ((450, 75, 0), (800, 85, -8), (2450, 140, -24), (2800, 150, -23), (3250, 190, -29), (4400, 300, -42)),
    "oo": ((330, 65, 0), (680, 85, -13), (2300, 140, -32), (2700, 150, -31), (3200, 190, -37), (4400, 300, -50))}
OPENS = (0.0026, 0.0014, 0.0007, 0.0006, 0.0005, 0.0004)  # seconds each tone of a grain takes to rise
SOFTER = (0.0, 3.5, 9.0, 9.0, 10.0, 12.0)  # dB each loses in the softest voice
GRAIN = 0.026
BREATH = -35.0  # dB under the voice
WOMAN = 205.0  # Hz: a part that lies higher is sung by women


def sing(notes: list[Note], vowels: list[str], seconds: float, woman: bool, side: float, back: float,
         r: np.random.RandomState) -> Buffer:
    """One singer through a line, standing at `side` and `back` (0 to 1). `vowels`: one a note."""
    m, n = int(seconds * RATE_OF_HAND), int(seconds * RATE)
    t = np.arange(m) / RATE_OF_HAND
    size = (1.17 if woman else 1.0) * r.uniform(0.93, 1.08)
    late = r.normal(0.0, 0.05)
    starts = [x.start + late + r.normal(0, 0.04) for x in notes]
    aims = [12 * math.log2(x.hz) + r.normal(0, 0.11) for x in notes]
    pitch = steps(list(zip(starts, aims)), t, [0.05] + [r.uniform(0.07, 0.15) + 0.006 * abs(b - a) for a, b in zip(aims, aims[1:])])
    fresh = [k == 0 or x.start - (notes[k - 1].start + notes[k - 1].seconds) > 0.05 for k, x in enumerate(notes)]
    depth, level, open_ = np.zeros(m), np.zeros(m), np.zeros(m)
    most, rate = r.uniform(0.22, 0.5) * (1.15 if woman else 1.0), r.uniform(4.9, 6.3)
    for k, x in enumerate(notes):
        stop, since = starts[k] + x.seconds + r.normal(0, 0.05), t - starts[k]
        inside = (since >= 0) & (t < (starts[k + 1] if k + 1 < len(notes) else np.inf))
        along = np.clip(since / x.seconds, 0, 1)
        depth[inside] = (most * ease((since - r.uniform(0.15, 0.5)) / 0.6))[inside] if x.seconds > 0.5 else most * 0.25
        level[inside] = (x.level + (x.level_end - x.level) * along + 0.05 * np.sin(np.pi * along))[inside]
        begins = ease(since / r.uniform(0.10, 0.26)) if fresh[k] else 1.0 - r.uniform(0.05, 0.28) * np.exp(-(since / 0.05) ** 2)
        ends = ease((stop - t) / r.uniform(0.12, 0.3) + 0.5) if k + 1 == len(notes) or fresh[k + 1] else 1.0
        open_[inside] = (begins * ends)[inside]
        if fresh[k]:  # they scoop up to a first note, each their own way
            near = (t >= starts[k] - 0.1) & (t < starts[k] + 0.6)
            pitch = pitch - r.uniform(0.1, 1.1) * np.exp(-np.maximum(since, 0) / r.uniform(0.03, 0.08)) * near
    level[t < starts[0]] = notes[0].level
    kernel = np.hanning(31) / np.hanning(31).sum()
    depth, level = np.convolve(depth, kernel, "same"), np.convolve(np.pad(level, 15, "edge"), kernel, "valid")
    shake = np.sin(2 * np.pi * (np.cumsum(rate * (1 + 0.12 * restless(m, r, 0.5, 5))) / RATE_OF_HAND + r.uniform()))
    pitch = pitch + depth * (1 + 0.4 * restless(m, r, 0.5, 4)) * shake + 0.13 * restless(m, r, 0.25, 6) + 0.03 * restless(m, r, 8, 120)
    hz = expand(2.0 ** (pitch / 12.0), n)
    phase = np.cumsum(hz) / RATE
    out = _grains(notes, vowels, starts, t, hz, phase, open_, level, shake, size, r)
    loud = math.sqrt(float(np.mean(out * out))) or 1.0
    taken = sum(np.exp(-((t - a + 0.10) / 0.06) ** 2) for a, new in zip(starts, fresh) if new)
    breath = expand(np.clip(open_ * 0.10 + 0.9 * r.uniform(0.3, 1.0) * taken, 0, 1.3) * (0.35 + 0.5 * level), n) \
        * r.normal(size=n) * (0.3 + np.maximum(0, np.sin(2 * np.pi * phase)) ** 1.5)
    whisper = np.zeros(n)
    for i in range(6):
        home, gain = (float(np.mean([VOWELS[v][i][c] for v in vowels])) for c in (0, 2))
        whisper += dsp.equalise(breath, [{"type": "band", "hz": home * size, "q": 4.0 if i < 2 else 5.0}]) * db(gain * 0.8) * (1.0 if i < 4 else 0.5)
    out += whisper / (math.sqrt(float(np.mean(whisper ** 2))) + 1e-12) * loud * db(BREATH)
    out = dsp.equalise(out, [{"type": "high", "hz": 75.0}, {"type": "low_shelf", "hz": 260.0, "gain": 4.0 if woman else 8.0, "q": 0.7},
                             {"type": "low", "hz": 9000.0 - 3800.0 * back, "q": 0.6}])
    far = int((0.004 * back + 0.0015 * r.uniform()) * RATE)
    return np.concatenate([np.zeros((far, 2)), pan(out, side)])[:n] * (1.0 - 0.3 * back)


def _grains(notes: list[Note], vowels: list[str], starts: list[float], t: np.ndarray, hz: Buffer, phase: Buffer, open_: np.ndarray,
            level: np.ndarray, shake: np.ndarray, size: float, r: np.random.RandomState) -> Buffer:
    n, m = len(hz), len(t)
    count = np.arange(1, int(phase[-1]))
    at = np.interp(count, phase, np.arange(n))
    uneven = np.convolve(r.normal(size=len(count) + 8), np.ones(3) / 3, "same")[:len(count)]  # no two closings are quite alike
    at = np.clip(at + uneven * 0.005 * RATE / np.interp(at, np.arange(n), hz), 0, n - 1)

    def now(curve: np.ndarray, when: np.ndarray) -> np.ndarray:
        return np.interp(when / RATE * RATE_OF_HAND, np.arange(m), curve)
    amount = now(open_, at) * (0.10 + now(level, at) ** 1.5) * (1 + 0.07 * r.normal(size=len(at))) * (1 + 0.16 * now(restless(m, r, 0.8, 20), at))
    alive = amount > 1e-4
    at, amount = at[alive], amount[alive]
    long = int(GRAIN * RATE)
    first = np.floor(at).astype(int)
    since = np.maximum(np.arange(long)[None] / RATE - ((at - first) / RATE)[:, None], 0)
    where = (first[:, None] + np.arange(long)[None]).ravel()
    loud, sung, moved = now(level, at), np.interp(at, np.arange(n), hz), now(shake, at)
    ends = np.linspace(1, 0, long) ** 0.7
    out = np.zeros(n + long + 8)
    said = [VOWELS[v] for v in vowels]
    for i in range(6):
        homes = steps([(a, v[i][0]) for a, v in zip(starts, said)], t, [0.1] + [r.uniform(0.12, 0.26) for _ in notes[1:]])
        homes = homes * size ** (1.0 if i < 3 else 0.8) * (1 + (0.035 if i < 2 else 0.02) * restless(m, r, 0.6, 10)) * r.uniform(0.93, 1.07)
        home = now(homes, at)
        if i == 0:
            home = np.maximum(home, sung * 1.02)  # the mouth opens as the note climbs over the throat's lowest tone
        gain = now(steps([(a, v[i][2]) for a, v in zip(starts, said)], t, [0.1] + [0.2] * (len(notes) - 1)), at) \
            + r.normal(0, 2.0) * (i > 1) - (1 - loud) * SOFTER[i]
        wide = VOWELS["ah"][i][1] * r.uniform(0.85, 1.2) * (1 + 0.2 * moved)
        rises = (OPENS[i] * (1.5 - 0.7 * loud))[:, None]
        ring = (db(gain) * amount)[:, None] * np.exp(-np.pi * wide[:, None] * since) * np.sin(2 * np.pi * home[:, None] * since)
        ring = ring * np.where(since < rises, 0.5 - 0.5 * np.cos(np.pi * since / rises), 1.0) * ends
        out += np.bincount(where, ring.ravel(), n + long + 8)[:n + long + 8]
    return out[:n]


def choir(notes: list[Note], vowels: list[str], seconds: float, name: str, spec: dict) -> Buffer:
    """One part, sung by all its singers, in no room yet."""
    count = spec["players"]
    woman = float(np.mean([x.hz for x in notes])) > WOMAN
    out = np.zeros((int(seconds * RATE), 2))
    for k in range(count):
        r = dsp.dice(name, k)
        side = ((k + 0.5) / count * 2 - 1) * spec["width"] + r.normal(0, 0.06)
        out += sing(notes, vowels, seconds, woman, float(np.clip(side, -1, 1)), (k % 3) / 2, r)
    return out / math.sqrt(count)
