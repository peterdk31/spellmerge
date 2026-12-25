# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Blown instruments, each player on their own: trombones, horns, a bassoon, a clarinet, a flute.

What makes one sound blown is that its colour is never still: the harder the breath the more of the high
harmonics there are, moment by moment, so an attack opens, a swell opens and a tail closes. A cycle of the
pipe's wave is made for each of `SHADES` breaths, and the player moves through them.
"""

from __future__ import annotations

import functools
import math

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.hands import RATE_OF_HAND, ease, expand, restless, steps
from acoustic.lines import Note
from acoustic.stereo import pan

TABLE, SHADES = 4096, 24
CROSSES = 0.015  # seconds either side of a note's start its colour gives way to the next's
TOP = 9000.0  # Hz: no harmonic over this
TOUCH = {"legato": 0.0, "accent": 0.6, "marcato": 0.9, "staccato": 0.45}  # how hard the tongue lets go
# `corner`: Hz the pipe passes well to, softest and loudest; `slope`: dB an octave over it, the same; `even`: dB its
# even harmonics are down; `own`: tones it is known by (Hz, dB, how narrow); `speaks`: seconds it takes to;
# `breath`: dB of air under the tone, only as it speaks for the brass; `vibrato`: cents.
PIPES: dict[str, dict] = {
    "trombone": {"corner": (330.0, 900.0), "slope": (-21.0, -7.5), "even": 0.0, "own": ((520.0, 3.0, 1.2),), "speaks": 0.045, "breath": -46.0, "vibrato": 3.0},
    "horn": {"corner": (300.0, 560.0), "slope": (-24.0, -11.0), "even": 0.0, "own": ((350.0, 4.0, 1.4), (750.0, 1.5, 2.0)), "speaks": 0.06, "breath": -48.0, "vibrato": 3.0},
    "bassoon": {"corner": (460.0, 950.0), "slope": (-19.0, -9.5), "even": 0.0, "own": ((470.0, 9.0, 2.4), (1150.0, 5.0, 3.0), (180.0, -5.0, 1.0)), "speaks": 0.03, "breath": -44.0, "vibrato": 9.0},
    "clarinet": {"corner": (380.0, 1100.0), "slope": (-19.0, -11.0), "even": -26.0, "own": ((1500.0, 3.0, 1.5),), "speaks": 0.045, "breath": -43.0, "vibrato": 1.5},
    "flute": {"corner": (420.0, 800.0), "slope": (-20.0, -13.0), "even": 0.0, "own": ((600.0, 2.0, 1.0),), "speaks": 0.07, "breath": -31.0, "vibrato": 14.0},
}


@functools.lru_cache(maxsize=256)
def _shades(kind: str, hz: float) -> np.ndarray:
    """One cycle a breath from the softest to the hardest, `(SHADES, TABLE)`, each as loud as any other."""
    pipe = PIPES[kind]
    h = np.arange(1, max(2, min(TABLE // 4, int(TOP / hz))) + 1)
    lean = dsp.dice("pipe", kind).uniform(-0.5, 0.5, len(h)) * math.pi * 0.5  # its harmonics are not in step, so no buzz
    out = np.zeros((SHADES, TABLE))
    for s in range(SHADES):
        hard = s / (SHADES - 1)
        corner = pipe["corner"][0] * (pipe["corner"][1] / pipe["corner"][0]) ** hard
        slope = pipe["slope"][0] + (pipe["slope"][1] - pipe["slope"][0]) * hard
        over = 0.5 * np.log2(1.0 + (h * hz / corner) ** 2)
        level = slope * over - 2.0 * np.log2(h)
        level = level + np.where(h % 2 == 0, pipe["even"] * np.clip(1.1 - h * hz / 3500.0, 0.25, 1.0), 0.0)
        for home, gain, narrow in pipe["own"]:
            level = level + gain / (1.0 + (narrow * 2.0 * np.log2(h * hz / home)) ** 2)
        spectrum = np.zeros(TABLE // 2 + 1, dtype=complex)
        spectrum[h] = 10.0 ** (level / 20.0) * np.exp(1j * (lean - 0.5 * math.pi))
        cycle = np.fft.irfft(spectrum, TABLE)
        out[s] = cycle / math.sqrt(float(np.mean(cycle * cycle)))
    return out


def _breaths(notes: list[Note]) -> list[list[Note]]:
    """The line cut where the player breathes: at every rest, however short."""
    out: list[list[Note]] = []
    for x in notes:
        if out and x.start - (out[-1][-1].start + out[-1][-1].seconds) < 0.005:
            out[-1].append(x)
        else:
            out.append([x])
    return out


def _player(notes: list[Note], seconds: float, spec: dict, r: np.random.RandomState) -> Buffer:
    """One breath of one player, mono; `notes` from the buffer's own start."""
    pipe = PIPES[spec["pipe"]]
    m, n = int(seconds * RATE_OF_HAND) + 2, int(seconds * RATE)
    t = np.arange(m) / RATE_OF_HAND
    starts = [x.start + float(r.normal(0.0, spec["loose"])) for x in notes]
    aims = [12.0 * math.log2(x.hz) + float(r.normal(0.0, spec["detune"])) / 100.0 for x in notes]
    pitch = steps(list(zip(starts, aims)), t, [0.02] + [0.03 + 0.004 * abs(b - a) + abs(float(r.normal(0, 0.01))) for a, b in zip(aims, aims[1:])])
    level, speaking, depth, spit = np.zeros(m), np.zeros(m), np.zeros(m), np.zeros(m)
    for k, x in enumerate(notes):
        since = t - starts[k]
        inside = (since >= 0.0) & (t < (starts[k + 1] if k + 1 < len(notes) else np.inf))
        along = np.clip(since / x.seconds, 0.0, 1.0)
        loud = x.level + (x.level_end - x.level) * along
        long = np.sin(np.pi * along) * 0.09 if x.seconds > 0.8 else 0.0
        hard = TOUCH[x.touch]
        level[inside] = (loud * (1.0 + long + 0.35 * hard * np.exp(-since / 0.12)))[inside]
        tongued = k == 0 or x.touch != "legato"
        takes = pipe["speaks"] * (1.5 - 0.6 * x.level) * (1.0 - 0.45 * hard) * float(r.uniform(0.8, 1.3))
        opens = ease(since / takes) if k == 0 else 1.0 - (0.75 if tongued else 0.16) * np.exp(-(since / (0.022 if tongued else 0.03)) ** 2)
        stop = starts[k] + x.seconds * (0.5 if x.touch == "staccato" else 0.8 if x.touch == "marcato" else 1.0)
        closes = np.exp(-np.maximum(t - stop, 0.0) / (0.05 + 0.05 * (k + 1 == len(notes))))
        speaking[inside] = (opens * closes)[inside]
        depth[inside] = (ease((since - 0.35) / 0.8) * (0.6 + 0.6 * loud))[inside]
        if tongued:  # the note is found from just under, with a cough of air
            pitch = pitch - float(r.uniform(0.15, 0.6)) * np.exp(-np.maximum(since, 0.0) / 0.022) * inside
            spit = np.maximum(spit, np.where(inside, np.exp(-since / 0.03) * (0.4 + 0.6 * hard), 0.0))
    level *= 1.0 + 0.05 * restless(m, r, 0.8, 12.0)
    rate = float(r.uniform(4.6, 5.6))
    shake = np.sin(2.0 * np.pi * (np.cumsum(rate * (1.0 + 0.08 * restless(m, r, 0.5, 4.0))) / RATE_OF_HAND + r.uniform()))
    pitch += spec["vibrato"] * pipe["vibrato"] / 100.0 * depth * shake + 0.03 * restless(m, r, 0.4, 8.0) + 0.012 * restless(m, r, 10.0, 80.0)
    if spec["pipe"] == "flute":  # its vibrato is in the breath
        level *= 1.0 + 0.10 * spec["vibrato"] * depth * np.roll(shake, 10)
    breath = np.clip(level * (0.35 + 0.65 * speaking), 0.0, 1.0)
    phase = np.cumsum(expand(2.0 ** (pitch / 12.0), n)) / RATE + r.uniform()
    phase -= np.floor(phase)
    where = np.minimum((phase * TABLE).astype(np.int32), TABLE - 1)
    shade = np.clip(expand(breath, n) * (SHADES - 1), 0.0, SHADES - 1.001)
    low = shade.astype(np.int32)
    share = shade - low
    tone = np.zeros(n)
    for k, x in enumerate(notes):  # each note in the pipe's colour at its own pitch, one giving way to the next
        a = max(0, int((starts[k] - CROSSES) * RATE)) if k else 0
        b = min(n, int((starts[k + 1] + CROSSES) * RATE)) if k + 1 < len(notes) else n
        if b <= a:
            continue
        at, shades, i = np.arange(a, b) / RATE, _shades(spec["pipe"], 440.0 * 2.0 ** (round(12.0 * math.log2(x.hz / 440.0)) / 12.0)), low[a:b]
        here = shades[i, where[a:b]] * (1.0 - share[a:b]) + shades[i + 1, where[a:b]] * share[a:b]
        comes = ease((at - starts[k]) / (2.0 * CROSSES) + 0.5) if k else 1.0
        goes = 1.0 - ease((at - starts[k + 1]) / (2.0 * CROSSES) + 0.5) if k + 1 < len(notes) else 1.0
        tone[a:b] += here * comes * goes
    amount = expand(speaking * (0.06 + level ** 1.5), n)
    air = dsp.equalise(dsp.white(n, r), [{"type": "band", "hz": 1400.0 if spec["pipe"] == "flute" else 900.0, "q": 0.5}, {"type": "low", "hz": 4500.0}])
    air *= amount * (0.4 + 1.2 * (1.0 - phase) ** 2) * (dsp.db(pipe["breath"]) + expand(spit, n) * 0.10) * 4.0
    return dsp.ends(tone * amount + air, 0.003)


def blown(notes: list[Note], name: str, spec: dict) -> list[tuple[float, Buffer]]:
    """The line's breaths, each (seconds it starts at, stereo samples): every player each breath, never quite together."""
    out, count = [], spec["players"]
    for i, breath in enumerate(_breaths(notes)):
        lead = breath[0].start - 0.15
        moved = [x.moved(-lead) for x in breath]
        seconds = moved[-1].start + moved[-1].seconds + 0.7
        for p in range(count):
            side = ((p + 0.5) / count * 2.0 - 1.0) * spec["width"] if count > 1 else 0.0
            out.append((lead, pan(_player(moved, seconds, spec, dsp.dice(name, i, p)), side) / math.sqrt(count)))
    return out
