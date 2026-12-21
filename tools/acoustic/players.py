# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Players: sections of bowed strings, singers and brass that play whole phrases, and the struck
instruments (piano, harp, drums, bells, cymbals) that play notes.

A phrase is played by every player of the section on their own: their own tuning, their own moment to
move, their own vibrato, a hand or breath that is never quite still. A player's string (or throat, or
lips) makes one bright wave whose pitch follows the phrase; the section's bodies (a few desks of cellos,
say, each with resonances of its own) then colour it, and because the wave's pitch moves under a body that
does not, every harmonic swells and fades by itself, which is most of what makes a bowed note sound alive.
How hard they play opens the tone (`soft` to `loud`, two curves of the body), so a crescendo changes
colour and not only level.
"""

from __future__ import annotations

import functools
import math
from dataclasses import dataclass

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer
from acoustic.lines import Note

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
def _wave(harmonics: int, slope: float, point: float) -> np.ndarray:
    """One cycle of a string's (or voice's) wave: every harmonic in step, falling by `slope`, thinned
    where `point` (where along the string it is bowed) sits on a still place."""
    h = np.arange(1, harmonics + 1)
    level = h ** -slope
    if point > 0.0:
        level = level * (0.35 + 0.65 * np.abs(np.sin(np.pi * h * point)) / np.abs(np.sin(np.pi * point)) * 0.6)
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
    """A line played by a section (`spec` a checked `bowed`, `voice` or `brass` instrument) into a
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


def _steps(points: list[tuple[float, float]], t: np.ndarray, width: list[float]) -> np.ndarray:
    """A curve that holds each point's value from its time, moving to it smoothly over its width."""
    out = np.full(len(t), points[0][1])
    for (at, value), (_, before), w in zip(points[1:], points[:-1], width[1:]):
        u = np.clip((t - at) / w + 0.5, 0.0, 1.0)
        out += (value - before) * u * u * (3.0 - 2.0 * u)
    return out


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
    bite = np.zeros(points)  # the bow's first grip, or the tongue's: brighter and rougher for a moment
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
        semis = _steps(list(zip(moves, aims)), t, glides)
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
                begin_curve = low + (1.0 - low) * _s(since / attack)
            else:  # a slurred note: the bow turns or the breath leans, and the tone barely dips
                begin_curve = 1.0 - spec["dip"] * np.exp(-(since / 0.05) ** 2)
            shape = begin_curve
            if note.touch in ("accent", "marcato", "staccato"):
                shape = shape * (1.0 + 0.55 * np.exp(-np.maximum(since, 0.0) / 0.14))
            if note.seconds > 1.2:  # a long note breathes
                shape = shape * (1.0 + spec["swell"] * np.sin(np.pi * np.clip(since / note.seconds, 0, 1)))
            if note.touch == "staccato":
                shape = shape * np.exp(-np.maximum(since - 0.09, 0.0) / 0.07)
            amp = np.where(inside, shape, amp)
            grown = _s((since - spec["vibrato_wait"]) / 0.5)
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
        cycle = _wave(harmonics, spec["slope"], float(np.round(r.uniform(0.09, 0.13), 2)) if spec["source"] == "bowed" else 0.0)
        level = _between(np.maximum(amp, 0.0), n)
        dry[p % groups] += cycle[(phase * TABLE).astype(np.int32)] * level
        # The hair's grip or the breath: noise that comes in time with the wave.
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


def _s(u: np.ndarray) -> np.ndarray:
    u = np.clip(u, 0.0, 1.0)
    return u * u * (3.0 - 2.0 * u)


def pan(x: Buffer, side: float) -> Buffer:
    """Mono into stereo at `side` (-1 left to 1 right): a little louder and a hair sooner on that side."""
    angle = (side + 1.0) * math.pi / 4.0
    late = int(round(abs(side) * 0.0006 * RATE))
    left, right = x * math.cos(angle) * math.sqrt(2.0), x * math.sin(angle) * math.sqrt(2.0)
    if late:  # rolled, so a loop stays round; a part ends in silence, so nothing is heard to come round
        left, right = (np.roll(left, late), right) if side > 0 else (left, np.roll(right, late))
    return np.stack([left, right], axis=1)


# --- Struck instruments ------------------------------------------------------------------------

def piano(note: Note, spec: dict, r: np.random.RandomState) -> Buffer:
    """A felt hammer on two or three strings: stretched partials that beat against each other, die in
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
    strings = 3 if f0 > 90.0 else 2
    fast = t60 * 0.28 * (1.0 + h * 0.22) ** -0.9
    slow = t60 * (1.0 + h * 0.16) ** -0.9
    for s in range(strings):
        cents = (s - (strings - 1) / 2) * 0.7 + float(r.normal(0.0, 0.25))
        first = 0.8 if s == 0 else 0.5
        part = struck.ring(n, freqs * 2 ** (cents / 1200), levels, fast, np.zeros(count)) * first \
            + struck.ring(n, freqs * 2 ** (cents / 1200), levels, slow, np.full(count, 0.1)) * 0.28
        out += pan(part, (s - (strings - 1) / 2) * 0.5)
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


SECTIONS = ("bowed", "voice", "brass")
STRUCK = {"piano": piano, "harp": harp, "drum": drum, "bell": bell, "cymbal": cymbal}


def play(notes: list[Note], n: int, spec: dict, name: str) -> Buffer:
    """One line of an instrument, into a loop of `n` samples."""
    if spec["source"] in SECTIONS:
        return section(notes, n, spec, name)
    out = np.zeros((n, 2))
    for k, note in enumerate(notes):
        r = dsp.dice(name, k)
        note = note.moved(float(r.normal(0.0, spec["loose"])) if spec["source"] != "cymbal" else 0.0)
        place_round(out, STRUCK[spec["source"]](note, spec, r), int(note.start * RATE))
    return out
