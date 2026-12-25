# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bowed strings simulated: a wave going up and down each player's string, and a bow whose hair grips it
and lets go, once a cycle. A section is every player's own string, side by side.

Nothing here says what a bowed note sounds like; the grip and slip do, so a hard, short bow speaks with a
bite and a light one with air by themselves. That costs time (about a second a player for ten of music).
"""

from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

from acoustic import dsp
from acoustic.dsp import RATE, Buffer
from acoustic.hands import LIFTS, RATE_OF_HAND, Hand, expand, wood
from acoustic.lines import Note
from acoustic.stereo import pan

OVER = 2  # times the rate the string runs at
FAST = RATE * OVER
TOGETHER = 16  # strings simulated at once
SOFT, KEPT = 3.6, 0.95  # how much of the highest tones, and of all, is lost at each end
BOWED_AT = 0.1  # along the string
LONGEST = 5.0  # seconds before a line is cut at the next turn of the bow
BODIES = {
    "cello": (((120, -13), (180, -9), (260, -4), (420, 0), (700, 0), (1000, -3), (1500, -4), (2200, -3), (3000, -9), (4500, -22), (8000, -40)),
              ((98, -7, 8), (178, -6, 10), (206, -7, 12), (62, -20, 6))),
    "bass": (((55, -14), (90, -6), (160, -2), (300, 0), (500, -2), (800, -5), (1300, -9), (2200, -16), (3500, -28), (8000, -50)),
             ((60, -5, 7), (103, -4, 9), (62, -20, 6))),
    "viola": (((130, -20), (200, -9), (280, -5), (450, -1), (800, 0), (1200, -1), (2000, -2), (3000, -5), (4500, -15), (8000, -36)),
              ((220, -5, 10), (370, -4, 12))),
}


def bowed(hz: np.ndarray, speed: np.ndarray, force: np.ndarray, where: np.ndarray, rough: np.ndarray) -> np.ndarray:
    """The wave reaching each string's bridge, `(strings, n)` at `FAST`, for its pitch, its bow's speed and
    force (each `(strings, n)`), where it is bowed `(strings,)` and how unevenly the hair grips."""
    strings, n = hz.shape
    half = int(math.ceil(3 * SOFT))
    kernel = np.exp(-0.5 * (np.arange(-half, half + 1) / SOFT) ** 2)
    kernel *= KEPT / kernel.sum()
    period = FAST / hz - half
    to_bridge = np.maximum(period * where[:, None], half + 6.0)
    to_nut = period - to_bridge
    block = min(64, int(np.floor(to_bridge.min())) - 3)  # as many samples as no wave comes back within
    lead = int(np.ceil(to_nut.max())) + block + 2 * half + 8
    width = n + lead + 4
    raw = np.zeros((strings, width))  # going to the bridge; `bridge` is it as the bridge sends it back
    bridge, nut, out = np.zeros(strings * width), np.zeros(strings * width), np.zeros((strings, n))
    bridge_rows, nut_rows = bridge.reshape(strings, width), nut.reshape(strings, width)
    first = (np.arange(strings) * width)[:, None]
    reflect = np.zeros((block + 2 * half, block))
    for q in range(block):
        reflect[q:q + 2 * half + 1, q] = kernel

    def between(delay: np.ndarray, a: int, b: int) -> tuple[np.ndarray, ...]:
        """Where a wave that left `delay` samples ago lies, and the weights of the four samples round it."""
        at = np.arange(a, b)[None, :] + lead - delay[:, a:b]
        i = np.floor(at).astype(np.int64)
        f = at - i
        return first + i, -f * (f - 1) * (f - 2) / 6, (f + 1) * (f - 1) * (f - 2) / 2, -(f + 1) * f * (f - 2) / 2, (f + 1) * f * (f - 1) / 6

    def read(wave: np.ndarray, at: tuple[np.ndarray, ...], a: int, b: int) -> np.ndarray:
        i = at[0][:, a:b]
        return sum(at[k + 2][:, a:b] * wave[i + k] for k in (-1, 0, 1, 2))
    for c in range(0, n, block * 64):
        end = min(n, c + block * 64)
        at_bridge, at_nut = between(to_bridge, c, end), between(to_nut, c, end)
        for s in range(c, end, block):
            e = min(end, s + block)
            from_bridge, from_nut = -read(bridge, at_bridge, s - c, e - c), -0.995 * read(nut, at_nut, s - c, e - c)
            slip = speed[:, s:e] - from_bridge - from_nut
            grip = (np.abs(slip * force[:, s:e]) + 0.75) ** 2
            given = slip * np.minimum(1.0, 1.0 / (grip * grip)) * (1.0 + rough[:, s:e])
            nut_rows[:, s + lead:e + lead] = from_bridge + given
            raw[:, s + lead:e + lead] = from_nut + given
            bridge_rows[:, s + lead:e + lead] = raw[:, s + lead - 2 * half:e + lead] @ reflect[:e - s + 2 * half, :e - s]
            out[:, s:e] = from_bridge
    return out


def _simulated(hands: list[Hand], seconds: float) -> np.ndarray:
    n = int(seconds * FAST) // OVER * OVER
    every = FAST / RATE_OF_HAND
    t = np.arange(n) / FAST
    hz, speed, force, rough, where = [], [], [], [], []
    for hand in hands:
        r = hand.r
        pitch, level = 2.0 ** (expand(hand.semi, n, every) / 12.0), expand(hand.level, n, every)
        dig = sum(np.exp(-np.maximum(t - at, 0) / 0.05) * (t > at - 0.01) for at in hand.strokes)
        hz.append(pitch)
        speed.append(expand(hand.bow, n, every) * (0.034 + 0.022 * level) * (1 + 0.05 * dsp.wander(n, 30 / OVER, r)))
        force.append((2.9 + 1.6 * level + 0.5 * np.clip(np.log2(pitch / 110), -1, 1.5)) * (1 + 0.35 * dig) * (1 + 0.10 * dsp.wander(n, 9 / OVER, r)))
        rough.append(r.normal(0, 1, n) * (0.22 + 0.3 * dig))
        where.append(BOWED_AT * r.uniform(0.9, 1.15))
    waves = bowed(np.array(hz), np.array(speed), np.array(force), np.array(where), np.array(rough))
    out = np.empty((len(hands), n // OVER))
    for k, hand in enumerate(hands):
        x = np.fft.irfft(np.fft.rfft(waves[k])[:n // OVER // 2 + 1], n // OVER)
        level = expand(hand.level, len(x))
        dark = dsp.equalise(x, [{"type": "low", "hz": 900.0, "q": 0.6}])
        open_ = np.clip((level - 0.2) / 0.8, 0, 1)  # louder is brighter
        out[k] = (dark * (1 - open_) + x * open_) * (0.25 + level ** 1.3)
    return out


def _cuts(notes: list[Note]) -> list[list[Note]]:
    """The line a few seconds at a time, cut where the bow turns or rests."""
    out: list[list[Note]] = [[]]
    for x in notes:
        now = out[-1]
        if now and (x.start - (now[-1].start + now[-1].seconds) > 0.05 or (x.start - now[0].start > LONGEST and x.touch != "legato")):
            out.append([])
        out[-1].append(x)
    return out


def strings(notes: list[Note], name: str, spec: dict) -> list[tuple[float, Buffer]]:
    """The line's parts, each (seconds it starts at, stereo samples)."""
    lead, tail = 0.2, 0.5
    cuts = _cuts(notes)
    length = max(q[-1].start + q[-1].seconds - q[0].start for q in cuts) + lead + tail
    jobs = []
    for i, part in enumerate(cuts):
        begin = part[0].start - lead
        moved = [x.moved(-begin) for x in part]
        jobs += [(begin, p, Hand(moved, length, f"{name}/{p}/{i}", spec["detune"], spec["loose"], spec["vibrato"])) for p in range(spec["players"])]
    out, (points, own) = [], BODIES[spec["body"]]
    for g in range(0, len(jobs), TOGETHER):
        some = jobs[g:g + TOGETHER]
        for (begin, p, _), x in zip(some, _simulated([hand for _, _, hand in some], length)):
            x = dsp.ends(dsp.convolve(x, wood(points, f"{spec['body']} {p % 4}", own=own)), 0.003)
            side = ((p + 0.5) / spec["players"] * 2 - 1) * spec["width"] if spec["players"] > 1 else 0.0
            out.append((begin, pan(x, side) / math.sqrt(spec["players"])))
    return out


# --- Tremolo -----------------------------------------------------------------------------------

SHORTEST = 0.02  # seconds: what is left of a note under this has no stroke of its own
LEAN = {"accent": 1.2, "marcato": 1.35}  # how much harder a note's first strokes are, for LEANS seconds
LEANS = 0.15


def shivers(notes: list[Note], pace: float, r: np.random.RandomState) -> list[Note]:
    """The line as one player's strokes, about `pace` a second: at least one a note."""
    found = []
    for note in notes:
        at, whole = 0.0, note.seconds * LIFTS.get(note.touch, 1.0)
        while at == 0.0 or whole - at > SHORTEST:
            long = min(float(r.uniform(0.9, 1.1)) / pace, whole - at)
            lean = LEAN.get(note.touch, 1.0) if at < LEANS else 1.0
            a, b = (min(1.0, lean * (note.level + (note.level_end - note.level) * u / note.seconds)) for u in (at, at + long))
            found.append(replace(note, start=note.start + at, seconds=long, level=a, level_end=b, touch="shiver"))
            at += long
    return found


def trembling(notes: list[Note], name: str, spec: dict) -> list[tuple[float, Buffer]]:
    """The line played with every bow shivering on the string, each player at their own pace: held notes that
    cannot rest. Its parts are as `strings` gives them."""
    lead, tail = 0.2, 0.5
    count, parts = spec["players"], []
    for p in range(count):
        r = dsp.dice(name, "shiver", p)
        line = shivers(notes, float(r.uniform(0.88, 1.12)) * spec["shiver"], r)
        parts += [(p, i, part) for i, part in enumerate(_cuts(line))]
    length = max(part[-1].start + part[-1].seconds - part[0].start for _, _, part in parts) + lead + tail
    low = 0.7 * min(note.hz for note in notes)
    points, own = BODIES[spec["body"]]
    out = []
    for g in range(0, len(parts), TOGETHER):
        some = parts[g:g + TOGETHER]
        hands = [Hand([x.moved(lead - part[0].start) for x in part], length, f"{name}/{p}/{i}", spec["detune"], 0.004, spec["vibrato"])
                 for p, i, part in some]
        for (p, _, part), x in zip(some, _simulated(hands, length)):
            # A bow turning so often pushes the string slowly to and fro too: not a sound, and gone here.
            x = dsp.equalise(x, [{"type": "high", "hz": low}] * 2)
            x = dsp.ends(dsp.convolve(x, wood(points, f"{spec['body']} {p % 4}", own=own)), 0.003)
            side = ((p + 0.5) / count * 2.0 - 1.0) * spec["width"] if count > 1 else 0.0
            out.append((part[0].start - lead, pan(x, side) / math.sqrt(count)))
    return out
