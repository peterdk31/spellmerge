# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A great many strings or voices, far away: nobody to be heard alone, each harmonic a narrow band of
noise as wide as they are apart in pitch. A soft bed under what is played near."""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp
from acoustic.choir import VOWELS, WOMAN
from acoustic.dsp import RATE, Buffer, db
from acoustic.hands import ease
from acoustic.lines import Note
from acoustic.paint import curve

STRINGS = curve([(60, -6), (98, 0), (180, 1), (300, 0), (500, -2), (800, -7), (1200, -14), (2000, -24), (3500, -40), (8000, -70)])


def _strength(kind: str, note: float, hz: float, k: int) -> float:
    if kind == "strings":
        return db(STRINGS(hz)) * k ** -0.8
    size = 1.0 if note < WOMAN else 1.13
    return math.sqrt(sum(10 ** (gain / 10) / (1 + ((hz - home * size) / (wide * 1.7)) ** 2) for home, wide, gain in VOWELS[kind])) * k ** -1.1


def crowd(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """One note, swelling in and dying away, both ears hearing others of the crowd."""
    kind, cents = spec["crowd"], spec["apart"]
    held = note.seconds
    n = dsp.fast_size(int((held + 1.6) * RATE))
    f = np.arange(n // 2 + 1) * RATE / n
    spectrum = np.zeros(n // 2 + 1)
    for k in range(1, int((9000 if kind == "strings" else 4200) / note.hz) + 1):
        centre = note.hz * k
        wide = (2 ** (cents / 1200) - 1) * centre + 0.6
        lo, hi = max(0, int((centre - 5 * wide) * n / RATE)), int((centre + 5 * wide) * n / RATE) + 2
        spectrum[lo:hi] += np.exp(-0.5 * ((f[lo:hi] - centre) / wide) ** 2) / math.sqrt(wide) * _strength(kind, note.hz, centre, k)
    out = np.stack([np.fft.irfft(spectrum * np.exp(2j * np.pi * r.uniform(size=n // 2 + 1)), n) for _ in (0, 1)], axis=1)
    out /= math.sqrt(float(np.mean(out ** 2)))
    t = np.arange(n) / RATE
    level = note.level + (note.level_end - note.level) * np.clip(t / held, 0, 1)
    shape = ease(t / spec["attack"]) * np.exp(-np.maximum(t - held, 0) / 0.35) * level * (1 + 0.1 * dsp.wander(n, 3.0, r))
    return dsp.ends(out * shape[:, None], 0.01)
