# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Players: a section of brass that plays whole phrases, the struck instruments (piano, harp, drums,
bells, cymbals), which play notes, and `play`, which gives a line to whichever instrument it is for
(the strings and singers have modules of their own: cello.py, strings.py, choir.py, crowd.py).

A phrase is played by every player of the section on their own: their own tuning, their own moment to
move, a breath that is never quite still. A player's lips make one bright wave whose pitch follows the
phrase; the section's bodies then colour it, and because the wave's pitch moves under a body that does
not, every harmonic swells and fades by itself. How hard they play opens the tone (`soft` to `loud`, two
curves of the body), so a crescendo changes colour and not only level.
"""

from __future__ import annotations

import functools
import math
from dataclasses import dataclass, replace
from typing import Iterator

import numpy as np

from acoustic import blown, cello, choir, crowd, dsp, hands, paint, strings, struck
from acoustic.dsp import RATE, Buffer
from acoustic.hands import ease, steps
from acoustic.lines import Note
from acoustic.stereo import pan

CONTROL = 64  # samples between a player's control points
TABLE = 32768  # so fine a table needs no interpolation
LEAD = 0.12  # seconds before a phrase's first beat its buffer starts, for players who come in early


@dataclass(frozen=True)
class Phrase:
    """Notes of one line with no rest between them."""
    notes: tuple[Note, ...]

    @property
    def start(self) -> float:
        return self.notes[0].start

    @property
    def end(self) -> float:
        return self.notes[-1].start + self.notes[-1].seconds


def phrases(notes: list[Note]) -> list[Phrase]:
    found: list[list[Note]] = []
    for note in notes:
        if found and note.start - (found[-1][-1].start + found[-1][-1].seconds) < 0.005 and note.touch != "staccato" \
                and found[-1][-1].touch != "staccato":
            found[-1].append(note)
        else:
            found.append([note])
    return [Phrase(tuple(p)) for p in found]


@functools.lru_cache(maxsize=256)
def _wave(harmonics: int, slope: float) -> np.ndarray:
    """One cycle of the lips' wave: every harmonic in step, falling by `slope`."""
    h = np.arange(1, harmonics + 1)
    level = h ** -slope
    taper = np.cos(0.5 * np.pi * h / (harmonics + 1)) ** 0.5
    spectrum = np.zeros(TABLE // 2 + 1, dtype=complex)
    spectrum[1:harmonics + 1] = -0.5j * level * taper * TABLE
    cycle = np.fft.irfft(spectrum, TABLE)
    cycle /= math.sqrt(float(np.mean(cycle ** 2)))
    return cycle


@functools.lru_cache(maxsize=128)
def _bodies(spec_key: tuple, group: int) -> tuple[np.ndarray, np.ndarray]:
    soft, loud, ripple, name, stretch = spec_key
    shift = 1.0 + stretch * (group - 1) * 0.05
    return tuple(dsp.body_response([(hz * shift, g) for hz, g in points], ripple, f"{name}/{group}")
                 for points in (soft, loud))


def section(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    """A line played by a section (`spec` a checked `brass` instrument) into a
    stereo buffer of `n` samples; what sounds past its end comes round to its start."""
    out = np.zeros((n, 2))
    for index, phrase in enumerate(phrases(notes)):
        first = int((phrase.start - LEAD) * RATE)
        part = _phrase(phrase, spec, f"{name}/{index}")
        place_round(out, part, first)
    return out


def place_round(out: Buffer, part: Buffer, start: int) -> None:
    """`part` added into the loop `out` from `start`, going round its end as often as it needs."""
    n, at = len(out), 0
    start %= n
    while at < len(part):
        m = min(n - start, len(part) - at)
        out[start:start + m] += part[at:at + m]
        at, start = at + m, 0


def _phrase(phrase: Phrase, spec: dict, name: str) -> Buffer:
    release = spec["release"]
    length = phrase.end - phrase.start + LEAD + release * 1.6 + 0.1
    n = dsp.size_of(length)
    points = -(-n // CONTROL) + 1
    t = np.arange(points) * CONTROL / RATE - LEAD
    count, groups = spec["players"], min(3, spec["players"])
    notes = phrase.notes
    starts = [note.start - phrase.start for note in notes]
    loud = np.array([note.level for note in notes])
    ends_loud = np.array([note.level_end for note in notes])
    # The dynamic of the whole phrase, 0 to 1, moving through each note from its level to its last.
    bite = np.zeros(points)  # the tongue's first blow: brighter and rougher for a moment
    for s, note in zip(starts, notes):
        hard = {"legato": 0.1, "accent": 0.7, "marcato": 1.0, "staccato": 0.6}[note.touch]
        bite = np.maximum(bite, np.where(t >= s - 0.01, hard * np.exp(-np.maximum(t - s, 0.0) / 0.06), 0.0))
    knots_t = [v for s, note in zip(starts, notes) for v in (s, s + note.seconds * 0.98)]
    knots = [v for a, b in zip(loud, ends_loud) for v in (a, b)]
    dynamic = np.interp(t, knots_t, knots)
    top = max(note.hz for note in notes)
    harmonics = max(2, min(400, int(min(spec["reach"], RATE * 0.44) / (top * 1.04))))
    dry = np.zeros((groups, n))
    grip = np.zeros((groups, n))
    for p in range(count):
        r = dsp.dice(name, p)
        moves = [s + float(r.normal(0.0, spec["loose"])) * (1.0 if k else 0.8) for k, s in enumerate(starts)]
        tune = float(r.normal(0.0, spec["detune"])) / 100.0
        aims = [12.0 * math.log2(note.hz) + tune + float(r.normal(0.0, spec["detune"] * 0.5)) / 100.0 for note in notes]
        glides = [spec["glide"] * float(r.uniform(0.7, 1.4)) * (1.0 + 0.04 * abs(b - a))
                  for a, b in zip([aims[0]] + aims[:-1], aims)]
        semis = steps(list(zip(moves, aims)), t, glides)
        amp, depth = np.zeros(points), np.zeros(points)
        for k, note in enumerate(notes):
            begin = moves[k]
            over = begin + note.seconds if k + 1 == len(notes) else moves[k + 1]
            since = t - begin
            inside = (since >= -0.03) & (t < over)
            attack = spec["attack"] * {"legato": 1.0, "accent": 0.35, "marcato": 0.28, "staccato": 0.3}[note.touch] \
                * (1.35 - 0.6 * loud[k])
            if k == 0 or note.touch != "legato":
                low = 0.0 if k == 0 else 0.45
                begin_curve = low + (1.0 - low) * ease(since / attack)
            else:  # a slurred note: the breath leans, and the tone barely dips
                begin_curve = 1.0 - spec["dip"] * np.exp(-(since / 0.05) ** 2)
            shape = begin_curve
            if note.touch in ("accent", "marcato", "staccato"):
                shape = shape * (1.0 + 0.55 * np.exp(-np.maximum(since, 0.0) / 0.14))
            if note.seconds > 1.2:  # a long note breathes
                shape = shape * (1.0 + spec["swell"] * np.sin(np.pi * np.clip(since / note.seconds, 0, 1)))
            if note.touch == "staccato":
                shape = shape * np.exp(-np.maximum(since - 0.09, 0.0) / 0.07)
            amp = np.where(inside, shape, amp)
            grown = ease((since - spec["vibrato_wait"]) / 0.5)
            depth = np.where(inside, grown * (0.6 + 0.5 * loud[k]), depth)
        stop = moves[-1] + notes[-1].seconds
        held = float(np.interp(stop - 0.01, t, amp))
        amp = np.where(t >= stop, held * np.exp(-4.6 * np.maximum(t - stop, 0.0) / release), amp)
        rate = spec["vibrato_rate"] * float(r.uniform(0.92, 1.08)) * (1.0 + 0.09 * dsp.wander(points, 1.2 * CONTROL, r))
        shake = np.sin(2.0 * np.pi * (np.cumsum(rate) * CONTROL / RATE + r.uniform()))
        semis = semis + spec["vibrato"] / 100.0 * depth * shake * (1.0 + 0.4 * dsp.wander(points, 0.7 * CONTROL, r))
        semis = semis + spec["unsteady"] / 100.0 * (dsp.wander(points, 3.0 * CONTROL, r) + 0.6 * dsp.wander(points, 24.0 * CONTROL, r))
        amp = amp * (1.0 + spec["unsteady"] * 0.03 * dsp.wander(points, 5.0 * CONTROL, r)
                     + spec["unsteady"] * 0.012 * dsp.wander(points, 40.0 * CONTROL, r)
                     + spec["vibrato"] * 0.004 * depth * np.roll(shake, 2))
        phase = np.cumsum(_between(2.0 ** (semis / 12.0) / RATE, n)) + r.uniform()
        phase -= np.floor(phase)
        cycle = _wave(harmonics, spec["slope"])
        level = _between(np.maximum(amp, 0.0), n)
        dry[p % groups] += cycle[(phase * TABLE).astype(np.int32)] * level
        # The breath: noise that comes in time with the wave.
        open_ = 1.0 - phase
        grip[p % groups] += level * (0.45 + 0.9 * open_ * open_ * open_)
    level = dsp.db(-spec["range"]) ** (1.0 - np.interp(np.arange(n) / RATE - LEAD, t, dynamic))
    opened = np.clip(np.interp(np.arange(n) / RATE - LEAD - 0.02, t, dynamic) + 0.3 * _between(bite, n), 0.0, 1.0)
    key = (tuple(map(tuple, spec["soft"])), tuple(map(tuple, spec["loud"])), spec["ripple"], spec["name"], spec["stretch"])
    out = np.zeros((n, 2))
    for g in range(groups):
        soft, bright = _bodies(key, g)
        breath = dsp.white(n, dsp.dice(name, "noise", g)) * grip[g] * (1.0 + 3.0 * _between(bite, n)) / math.sqrt(math.ceil(count / groups))
        x = dry[g] + breath * dsp.db(spec["noise"]) * 1.7
        mixed = dsp.convolve(x, soft) * (1.0 - opened) + dsp.convolve(x, bright) * opened
        side = (g - (groups - 1) / 2) / max(1, groups - 1) * spec["width"] if groups > 1 else 0.0
        out += pan(mixed, side)
    out *= (level / math.sqrt(count))[:, None]
    return dsp.ends(out, 0.004)


def _between(points: np.ndarray, n: int) -> np.ndarray:
    """Control points as a value a sample, straight from one to the next."""
    along = np.arange(CONTROL) / CONTROL
    return (points[:-1, None] + np.diff(points)[:, None] * along).reshape(-1)[:n]


# --- Struck instruments ------------------------------------------------------------------------

def piano(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """A felt hammer on two or three wires: stretched partials that beat against each other, die in
    two stages (fast into the soundboard, then slowly), over the knock of the key and the board."""
    velocity, f0 = note.level, note.hz
    t60 = float(np.clip(15.0 * (110.0 / f0) ** 0.6, 1.2, 16.0)) * spec["ring"]
    n = dsp.size_of(min(note.seconds + spec["release"] * 2.5, t60))
    t = np.arange(n) / RATE
    stiff = 0.00012 * (f0 / 110.0) ** 1.3 + 0.00006
    count = int(min(60, 9000.0 / f0))
    h = np.arange(1, count + 1)
    freqs = f0 * h * np.sqrt(1.0 + stiff * h ** 2)
    contact = (0.0016 - 0.0010 * velocity) * (110.0 / f0) ** 0.25 * spec["felt"]
    levels = np.abs(np.sin(np.pi * h / 8.2)) / h ** 0.75 * struck.touch(freqs, contact) * r.uniform(0.75, 1.1, count)
    out = np.zeros((n, 2))
    wires = 3 if f0 > 90.0 else 2
    fast = t60 * 0.28 * (1.0 + h * 0.22) ** -0.9
    slow = t60 * (1.0 + h * 0.16) ** -0.9
    for s in range(wires):
        cents = (s - (wires - 1) / 2) * 0.7 + float(r.normal(0.0, 0.25))
        first = 0.8 if s == 0 else 0.5
        part = struck.ring(n, freqs * 2 ** (cents / 1200), levels, fast, np.zeros(count)) * first \
            + struck.ring(n, freqs * 2 ** (cents / 1200), levels, slow, np.full(count, 0.1)) * 0.28
        out += pan(part, (s - (wires - 1) / 2) * 0.5)
    k = min(n, dsp.size_of(0.12))
    knock = dsp.white(k, r) * np.exp(-np.arange(k) / (0.012 * RATE))
    knock = dsp.equalise(knock, [{"type": "low", "hz": 420.0}, {"type": "high", "hz": 70.0}])
    out[:k] += (knock * 0.35 * (0.4 + velocity))[:, None]
    lifted = np.where(t > note.seconds, np.exp(-6.9 * np.maximum(t - note.seconds, 0.0) / (spec["release"] * 2.0)), 1.0)
    return dsp.ends(out * (lifted * dsp.rise(n, contact * 0.6))[:, None], 0.0006) * velocity ** 1.4


def harp(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """A plucked gut string (a harp's, or a bowed string's plucked): bright for a moment, then round."""
    f0 = note.hz
    t60 = float(np.clip(3.2 * (150.0 / f0) ** 0.55, 0.3, 5.0)) * spec["ring"]
    n = dsp.size_of(min(t60, note.seconds + spec["release"] * 3.0))
    count = int(min(40, 7000.0 / f0))
    h = np.arange(1, count + 1)
    levels = np.abs(np.sin(np.pi * h * float(r.uniform(0.28, 0.36)))) / h ** 1.1 * struck.touch(f0 * h, 0.0007 * spec["felt"])
    decay = t60 * (1.0 + 0.32 * (h - 1)) ** -1.15
    x = struck.ring(n, f0 * h * np.sqrt(1 + 0.00004 * h * h), levels, decay, np.zeros(count))
    x += struck.ring(n, f0 * h * 1.0006, levels * 0.4, decay * 1.4, np.full(count, 0.4))
    k = min(n, dsp.size_of(0.03))
    x[:k] += dsp.equalise(dsp.white(k, r) * np.exp(-np.arange(k) / (0.003 * RATE)), [{"type": "low", "hz": 1400.0}]) * 0.12
    held = np.exp(-6.9 * np.maximum(np.arange(n) / RATE - note.seconds, 0.0) / (spec["release"] * 2.0))
    return dsp.ends(pan(x * held, float(r.uniform(-0.15, 0.15))), 0.0008) * note.level ** 1.3


def drum(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """A drum of the orchestra struck once (struck.skin), one or more players at once on it."""
    n = dsp.size_of(spec["ring"] * 1.3 + 0.2)
    out = np.zeros((n, 2))
    count = spec["players"]
    for p in range(count):
        layer = {**spec, "pitch": note.hz * 2.0 ** (float(r.normal(0.0, 0.25 if count > 1 else 0.03)) / 12.0), "velocity": note.level}
        hit = struck.skin(layer, n, 1.0, 1.0, r)
        late = int(abs(float(r.normal(0.0, spec["loose"]))) * RATE) if count > 1 else 0
        hit = np.concatenate([np.zeros(late), hit[: n - late]])
        out += pan(hit, (p - (count - 1) / 2) / max(1, count - 1) * spec["width"] if count > 1 else 0.0)
    return dsp.ends(out, 0.0004) * note.level ** 1.5 / math.sqrt(count)


def bell(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    n = dsp.size_of(4.0 * spec["ring"])
    out = np.stack([struck.strike(spec["material"], note.hz, spec["hardness"] * (0.6 + 0.4 * note.level), spec["ring"], n, r)
                    for _ in (0, 1)], axis=1)
    return dsp.ends(out, 0.0008) * note.level ** 1.3


def cymbal(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """Bronze rolled with soft sticks over the whole note, swelling to its end, then left to ring."""
    n = dsp.size_of(note.seconds + spec["release"] * 2.0)
    t = np.arange(n) / RATE
    swell = np.where(t < note.seconds, (t / note.seconds) ** 2.2, np.exp(-6.9 * (t - note.seconds) / (spec["release"] * 2.0)))
    out = np.zeros((n, 2))
    for side in (0, 1):
        x = dsp.white(n, r)
        dark = dsp.equalise(x, [{"type": "band", "hz": 420.0, "q": 0.5}])
        bright = dsp.equalise(x, [{"type": "band", "hz": 3000.0, "q": 0.5}, {"type": "low", "hz": 6500.0}])
        grain = 1.0 + 0.35 * dsp.wander(n, 26.0, r)
        out[:, side] = (dark * 0.9 * swell + bright * 0.7 * swell ** 2.2) * grain
    return dsp.ends(out, 0.01) * note.level ** 1.3


def hide(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """A great hide drum: the slap, the skin sagging as it sounds, its shell, and the air it moves; `big`
    is how long it takes to die. Its players never land quite together."""
    count, big = spec["players"], spec["big"]
    n = dsp.size_of(1.5 * big + 0.1)
    out = np.zeros((n, 2))
    for p in range(count):
        hz = note.hz * r.uniform(0.95, 1.06)
        level = float(np.clip(note.level * r.uniform(0.88, 1.05) * (1.0 if note.touch == "legato" else 1.12), 0.05, 1.0))
        m = dsp.size_of(1.5 * big)
        skin = struck.skin({"pitch": hz, "hardness": 0.35 + 0.3 * level, "velocity": level, "ring": 0.7 * big, "bend": 0.10,
                            "knock": 0.3, "shell": 0.2}, m, 1.0, 1.0, r)
        tone = paint.curve([(hz * 1.2, -20), (hz * 2.4, 3), (hz * 5, 1), (hz * 11, -4 + 4 * level), (2600, -13 + 8 * level), (9000, -40)])
        fall = paint.curve([(hz * 2.4, 0.2 * big), (hz * 5, 0.12), (hz * 11, 0.06), (2600, 0.025)])
        slap = paint.painted(m, r, lambda f, t: tone(f) + paint.dying(t, 0.0, 0.0008, fall(f)), 0.35, 60.0)
        x = paint.unit(skin) + paint.unit(slap) * (0.45 + 0.35 * level) \
            + paint.unit(paint.push(m, r, hz * 1.7, hz * 0.95, 0.02, 0.45 * big, 0.3)) * 0.6
        x = dsp.ends(dsp.saturate(x, 5.0), 0.0008) * level ** 1.5
        late = int(abs(r.normal(0, 0.009)) * RATE) if p else 0
        x = np.concatenate([np.zeros(late), x])[:n]
        out[:len(x)] += pan(x, spec["width"] * (p * 2 / (count - 1) - 1) if count > 1 else 0.0) / math.sqrt(count)
    return dsp.ends(out, 0.0004)


def pluck(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """A section plucking its strings with a fingertip: a soft round start, the wood answering, and soon gone."""
    count, f0 = spec["players"], note.hz
    points, own = strings.BODIES[spec["body"]]
    t60 = float(np.clip(1.5 * (110.0 / f0) ** 0.6, 0.25, 2.2)) * spec["ring"]
    n = dsp.size_of(t60 + 0.15)
    out = np.zeros((n, 2))
    for p in range(count):
        hz = f0 * 2.0 ** (float(r.normal(0.0, spec["detune"])) / 1200.0)
        h = np.arange(1, int(min(36, 6500.0 / hz)) + 1)
        flesh = 0.0014 * (1.25 - 0.5 * note.level)
        levels = np.abs(np.sin(np.pi * h * float(r.uniform(0.17, 0.24)))) / h * struck.touch(hz * h, flesh)
        falls = t60 * (1.0 + 0.45 * (h - 1)) ** -1.1 * r.uniform(0.85, 1.15, len(h))
        x = struck.ring(n, hz * h * np.sqrt(1.0 + 0.00006 * h * h), levels, falls, np.zeros(len(h)), 0.012 * note.level, 0.05)
        k = min(n, dsp.size_of(0.04))
        x[:k] += dsp.equalise(dsp.white(k, r) * np.exp(-np.arange(k) / (0.004 * RATE)), [{"type": "low", "hz": 900.0}]) * 0.18 * float(np.abs(x).max())
        x = dsp.convolve(x, hands.wood(points, f"{spec['body']} {p % 4}", own=own))
        late = int(abs(float(r.normal(0.0, 0.009))) * RATE) if p else 0
        x = np.concatenate([np.zeros(late), x])[:n]
        out += pan(x, ((p + 0.5) / count * 2.0 - 1.0) * spec["width"] if count > 1 else 0.0) / math.sqrt(count)
    return dsp.ends(out, 0.001) * note.level ** 1.3


STRUCK = {"pluck": pluck, "piano": piano, "harp": harp, "drum": drum, "hide": hide, "bell": bell, "cymbal": cymbal, "crowd": crowd.crowd}
STEADY = ("cymbal", "crowd")  # these do not strike, so they are never early or late
REST = 1.5  # seconds of rest a line is cut at, for the players who play a whole stretch at once


def _stretches(notes: list[Note]) -> list[tuple[int, list[Note]]]:
    """The line cut at its long rests, each with its first note's place in the line."""
    out: list[tuple[int, list[Note]]] = []
    for k, note in enumerate(notes):
        if not out or note.start - (out[-1][1][-1].start + out[-1][1][-1].seconds) > REST:
            out.append((k, []))
        out[-1][1].append(note)
    return out


def _vowels(notes: list[Note], first: int, spec: dict) -> list[str]:
    """What each note is sung on: the instrument's own vowels in turn, or, when it names none, the mouth
    opening as they sing louder."""
    said = spec.get("vowels", "").split()
    if said:
        return [said[(first + k) % len(said)] for k in range(len(notes))]
    levels = [max(note.level, note.level_end) for note in notes]
    return ["oo" if level < 0.36 else "oh" if level < 0.5 else "ah" for level in levels]


def _rolled(note: Note, r: np.random.RandomState) -> list[Note]:
    """A roll: hand after hand, one a little the stronger and neither quite even, faster as it grows."""
    strokes, at = [], 0.0
    while at < note.seconds - 0.03:
        level = note.level + (note.level_end - note.level) * at / note.seconds
        hard = level * (1.0 if len(strokes) % 2 == 0 else 0.9) * float(r.uniform(0.86, 1.0))
        strokes.append(replace(note, start=note.start + at, seconds=0.1, level=hard, level_end=hard, touch="legato"))
        at += float(r.uniform(0.92, 1.08)) / (10.5 + 4.0 * level)
    return strokes


def _bowed(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    out = np.zeros((n, 2))
    for start, part in strings.strings(notes, name, spec):
        place_round(out, part, int(start * RATE))
    return out


def _trembling(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    """A section whose every bow shivers on the string, each at its own pace: held notes that cannot rest."""
    out, count = np.zeros((n, 2)), spec["players"]
    for p in range(count):
        r = dsp.dice(name, "shiver", p)
        pace, strokes = float(r.uniform(0.88, 1.12)) * spec["shiver"], []
        for note in notes:
            at = 0.0
            while note.seconds - at > 0.02:
                long = min(float(r.uniform(0.9, 1.1)) / pace, note.seconds - at)
                a, b = (note.level + (note.level_end - note.level) * u / note.seconds for u in (at, at + long))
                strokes.append(replace(note, start=note.start + at, seconds=long, level=a, level_end=b, touch="shiver"))
                at += long
        side = ((p + 0.5) / count * 2.0 - 1.0) * spec["width"] if count > 1 else 0.0
        for start, part in strings.strings(strokes, f"{name}/{p}", {**spec, "players": 1, "loose": 0.004}):
            # A bow turning so often pushes the string slowly to and fro too: not a sound, and gone here.
            x = dsp.equalise(np.mean(part, axis=1), [{"type": "high", "hz": 0.7 * min(note.hz for note in notes)}] * 2)
            place_round(out, pan(x, side) / math.sqrt(count), int(start * RATE))
    return out


def _winded(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    out = np.zeros((n, 2))
    for start, part in blown.blown(notes, name, spec):
        place_round(out, part, int(start * RATE))
    return out


def _solo(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    out = np.zeros((n, 2))
    for first, moved, seconds, lead in _at_once(notes):
        place_round(out, dsp.ends(cello.cello(moved, seconds, f"{name}/{first}", spec), 0.01), int(lead * RATE))
    return out


def _sung(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    out = np.zeros((n, 2))
    for first, moved, seconds, lead in _at_once(notes):
        part = choir.choir(moved, _vowels(moved, first, spec), seconds, f"{name}/{first}", spec)
        place_round(out, dsp.ends(part, 0.01), int(lead * RATE))
    return out


def _at_once(notes: list[Note]) -> Iterator[tuple[int, list[Note], float, float]]:
    """The line's stretches: the first note's place, the notes from the stretch's own start, its length,
    and when it starts."""
    for first, some in _stretches(notes):
        lead = some[0].start - 0.4
        moved = [note.moved(-lead) for note in some]
        yield first, moved, moved[-1].start + moved[-1].seconds + 1.6, lead


def _struck(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    out = np.zeros((n, 2))
    source = spec["source"]
    for k, note in enumerate(notes):
        r = dsp.dice(name, k)
        if note.touch == "roll":
            for stroke in _rolled(note, r):
                place_round(out, STRUCK[source](stroke, spec, r), int(stroke.start * RATE))
            continue
        note = note if source in STEADY else note.moved(float(r.normal(0.0, spec["loose"])))
        place_round(out, STRUCK[source](note, spec, r), int(note.start * RATE))
    return out


# How each instrument plays a line (pieces.py follows a recipe's own rows only, here and in STRUCK).
PLAYERS = {"blown": _winded, "trembling": _trembling, "pluck": _struck, "brass": section, "strings": _bowed, "cello": _solo, "choir": _sung, "piano": _struck, "harp": _struck, "drum": _struck,
           "hide": _struck, "bell": _struck, "cymbal": _struck, "crowd": _struck}


def play(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    """One line of an instrument, into a loop of `n` samples."""
    return PLAYERS[spec["source"]](notes, n, spec, name)
