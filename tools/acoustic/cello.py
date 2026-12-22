# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""One cello, close: every overtone of its string on its own, through a body whose resonances stay put.

The left hand has a vibrato for each note (late and widening on a long one, hardly any on a short one) and
slides on a leap. The right hand's bow bites as it turns: the string has not settled then, so every
overtone is torn together, and hair scratches. While a note is held the hair is all but silent: a hiss
that goes on under every note is heard as static, not as a bow (the owner, 2026-12-22).
"""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp, space
from acoustic.dsp import RATE, Buffer, db
from acoustic.hands import RATE_OF_HAND, Hand, ease, expand, restless, steps, wood
from acoustic.lines import Note

STRINGS = (65.41, 98.0, 146.83, 220.0)
DULL = (1.4, 0.9, 0.2, -0.6)  # the thick strings are darker
BODY = ((60, -18), (95, -7), (130, -12), (180, -8), (260, -4), (420, 0), (700, 0), (1000, -3), (1500, -3), (2200, 0), (3000, -1),
        (4500, -10), (8000, -30), (14000, -46))
KNOWN = ((97, -1, 10), (176, -4, 12), (203, -4, 14), (292, -1, 16), (62, -20, 6))
HAIR, SCRATCH, OTHERS = -29.0, -25.0, -27.0  # dB under the string: hair as it moves, at a bite, and the open strings answering
HIGHEST = 13000.0


def _strings_used(notes: list[Note]) -> list[int]:
    """Which string each note lies on: near the last one's, never higher up it than a hand goes."""
    found: list[int] = []
    for x in notes:
        can = [i for i, hz in enumerate(STRINGS) if hz * 0.995 <= x.hz < hz * 2.1]
        near = found[-1] if found else 1
        found.append(min(can, key=lambda i: (abs(i - near), -i)) if can else (0 if x.hz < STRINGS[0] else 3))
    return found


def _pitch(notes: list[Note], hand: Hand, used: list[int]) -> np.ndarray:
    r, t, m = hand.r, hand.t, len(hand.t)
    starts = [x.start + float(r.normal(0, 0.014)) for x in notes]
    aims = [12 * math.log2(x.hz) + r.normal(0, 0.045) for x in notes]
    widths = [0.03]
    for k in range(1, len(notes)):
        leap = abs(aims[k] - aims[k - 1])
        widths.append(0.035 + 0.004 * leap if used[k] != used[k - 1] else 0.045 + 0.018 * leap * r.uniform(0.7, 1.3))
    depth, rate = np.zeros(m), np.full(m, 5.2)
    for k, x in enumerate(notes):
        a, b = starts[k], starts[k + 1] if k + 1 < len(notes) else hand.end + 0.3
        inside, since, long = (t >= a) & (t < b), t - a, max(b - a, 1e-3)
        if long < 0.42:
            amount = np.full(m, 0.05)
        else:
            wait, most = r.uniform(0.10, 0.24), r.uniform(0.17, 0.27) * (0.6 + 0.6 * x.level)
            amount = most * ease((since - wait) / r.uniform(0.3, 0.6)) * (1.0 + 0.35 * np.sin(np.pi * np.clip(since / long, 0, 1))) \
                * (1.0 - 0.45 * ease((since - long * 0.84) / (long * 0.16)))
        depth[inside] = amount[inside]
        rate[inside] = (r.uniform(4.9, 5.7) + 0.5 * np.clip(since / 2.0, 0, 1))[inside]
    kernel = np.hanning(41) / np.hanning(41).sum()
    depth, rate = (np.convolve(np.pad(c, 20, "edge"), kernel, "valid") for c in (depth, rate))
    phase = np.cumsum(rate * (1.0 + 0.16 * restless(m, r, 0.5, 6))) / RATE_OF_HAND + r.uniform()
    shake = np.sin(2 * np.pi * phase) + 0.18 * np.sin(4 * np.pi * phase + 0.9)
    return steps(list(zip(starts, aims)), t, widths) + depth * (1.0 + 0.35 * restless(m, r, 0.6, 4)) * (shake * 0.95 - 0.25) \
        + 0.030 * restless(m, r, 0.5, 8) + 0.010 * restless(m, r, 8, 120)


def _bow_noise(hand: Hand, phase: np.ndarray, bites: np.ndarray, level: np.ndarray, period: int) -> tuple[Buffer, Buffer]:
    """Hair on string, let through once a cycle as the string slips, and the scratch of a bite."""
    r, m, n = hand.r, len(hand.t), len(phase)
    working = np.maximum(np.convolve(bites, np.ones(45) / 45, "same"), bites)
    moving = hand.grip ** 1.5 * level ** 2 * (0.10 + 0.9 * working) * np.maximum(0.1, 1.0 + 0.6 * restless(m, r, 1.5, 12))
    hair = r.normal(size=n) * (0.35 + 1.7 * np.exp(-7.0 * (phase % 1.0))) * expand(moving, n) * (1.0 + 0.5 * dsp.wander(n, 45, r))
    hair = dsp.equalise(hair, [{"type": "high", "hz": 300.0}, {"type": "low", "hz": 2400.0, "q": 0.5}] * 2)
    for times, share in ((1, 0.75), (2, 0.5)):  # the string itself colours it with the note
        late = min(n, times * period)
        hair = hair + share * np.concatenate([np.zeros(late), hair])[:n]
    scratch = r.normal(size=n) * expand(bites * hand.grip ** 0.3, n) * (1.0 + 0.8 * dsp.wander(n, 220, r))
    return hair, dsp.equalise(scratch, [{"type": "high", "hz": 240.0}, {"type": "low", "hz": 2600.0, "q": 0.5}])


def cello(notes: list[Note], seconds: float, name: str, spec: dict) -> Buffer:
    """The line in stereo, `seconds` long, in the chamber it is played in."""
    hand = Hand(notes, seconds, name, 5.0, 0.02, 1.0)
    r, t, m, n = hand.r, hand.t, len(hand.t), int(seconds * RATE)
    used = _strings_used(notes)
    semi = _pitch(notes, hand, used)
    string = np.zeros(m)
    for x, s in zip(notes, used):
        string[t >= x.start] = s
    level = np.clip(hand.level * (1.0 + 0.07 * restless(m, r, 0.8, 10)), 0, 1.15)
    bites = np.zeros(m)
    for at in hand.strokes:
        since = t - at
        bites = np.maximum(bites, np.where(since > -0.012, np.exp(-np.maximum(since, 0) / r.uniform(0.028, 0.05)) * r.uniform(0.6, 1.0), 0))
    where = 0.095 + 0.02 * restless(m, r, 0.3, 3) - 0.018 * level  # along the string the bow lies
    hz = 2.0 ** (semi / 12.0)
    phase = np.cumsum(expand(hz, n)) / RATE
    unsettled = expand(bites, n) * (0.16 * dsp.wander(n, 150, r) + 0.09 * dsp.wander(n, 320, r)) + 0.010 * dsp.wander(n, 9, r)
    torn = phase + unsettled
    ears = [wood(BODY, f"cello {ear}", 30.0, (14.0, 34.0), 9000, KNOWN) for ear in ("left", "right")]
    answers = [np.abs(np.fft.rfft(ear, 65536)) for ear in ears]
    bins = np.fft.rfftfreq(65536, 1.0 / RATE)
    dull = np.interp(string, range(4), DULL)
    together = restless(m, r, 1.5, 60)
    sides = [np.zeros(n), np.zeros(n)]
    for k in range(1, 64):
        over = hz * k
        if over.min() > HIGHEST:
            break
        source = -20 * math.log10(k) - ((1 - np.minimum(level, 1)) * 2.6 + 0.8 * dull) * math.log2(k) \
            - 0.42 * max(k - 18, 0) * (1.25 - 0.6 * level)
        still = np.abs(np.sin(np.pi * np.minimum(k, 0.5 / where) * where)) + 0.35
        placed = 20 * np.log10(0.16 + np.abs(np.sin(np.pi * k * where)) / still)
        alive = 1.5 * together * (1 + 0.05 * k) + (1.3 + 0.10 * k ** 0.9) * restless(m, r, 1.0, 90)
        slow = np.hanning(int((0.010 + 0.006 * k ** 0.6 * r.uniform(0.6, 1.5)) * RATE_OF_HAND) * 2 + 3)
        grip = np.convolve(hand.grip ** (1 + 0.06 * k), slow / slow.sum(), "same") * (0.08 + level ** 1.75)
        grip = grip * (1 + bites * (0.9 if k > 6 else 0.1) * r.uniform(0.3, 1.2))
        strength = 10 ** ((source + placed + alive) / 20) * (over < HIGHEST) * grip
        tone = np.sin(2 * np.pi * k * torn + r.uniform(0, 6.28) + expand(0.20 * k ** 0.45 * restless(m, r, 2, 14), n))
        for side, answer in zip(sides, answers):
            side += expand(strength * np.interp(over, bins, answer), n) * tone
    hair, scratch = _bow_noise(hand, torn, bites, level, int(RATE / float(np.median(hz))))
    loud = math.sqrt(float(np.mean(sides[0] ** 2)))
    heard = []
    for side, ear in zip(sides, ears):
        noise = sum(_at(dsp.convolve(x, ear), db(g + spec["bite"])) for x, g in ((hair, HAIR), (scratch, SCRATCH)))
        heard.append(side / loud + noise)
    near = dsp.equalise(np.stack(heard, axis=1), [{"type": "high", "hz": 58.0}] * 2)
    middle, wide = np.mean(near, axis=1), (near[:, 0] - near[:, 1]) * 0.45
    middle = middle + _at(dsp.convolve(middle, _open_strings(r)), db(OTHERS))
    near = np.stack([middle + wide, middle - wide], axis=1)
    return (near * 0.9 + space.wet(near, "chamber", 1.1) * db(-13.0)) * loud


def _at(x: Buffer, level: float) -> Buffer:
    power = float(np.mean(x * x))
    return x * (level / math.sqrt(power)) if power > 0.0 else x


def _open_strings(r: np.random.RandomState) -> Buffer:
    """The strings not played, ringing on a little with what is."""
    t = np.arange(int(1.6 * RATE)) / RATE
    return sum(np.sin(2 * np.pi * hz * k * t + r.uniform(0, 6)) * np.exp(-t * (2.2 + 0.9 * k)) / k ** 1.1 for hz in STRINGS for k in range(1, 9))
