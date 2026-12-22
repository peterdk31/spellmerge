# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Hits, shoves of air, shots and lightning: whole violent sounds as one source each.

All four take the same knobs, so one method makes a family of sounds: `weight` (0 to 1, deeper and
longer), `sharp` (0 to 1, more broken and brighter), `dry` (0 to 1, shorter and closer) and `size` (every
pitch and length by one number: 2 is a thing half as big). The room and the overload are the recipe's.
"""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp, struck
from acoustic.dsp import RATE, Buffer, db
from acoustic.paint import breaks, curve, dying, painted, peak, push, shock, sizes, unit


def _knobs(layer: dict) -> tuple[float, float, float]:
    return layer.get("weight", 0.0), layer.get("sharp", 0.0), layer.get("dry", 0.0)


def impact(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A blow that lands: a run of tiny breaks in its first hundredths, and those breaks are what wakes the
    wood and the bone, so no two blows ring alike; flesh under it, grit settling after."""
    w, s, d = _knobs(layer)
    z = pitch * layer.get("size", 1.0)
    q = 2.0 ** (-0.5 * w + 0.12 * d) * z
    short = (1.0 - 0.38 * d) * time * layer.get("size", 1.0) ** -0.4
    count = int(9 + 14 * s + 4 * w)
    times = np.sort(r.uniform(0, 1, count) ** 1.9 * (0.034 + 0.03 * w + 0.022 * s) * short)
    big = sizes(r, count, 1.0, 0.08) * np.exp(-times / 0.03)
    big[0] = 1.0
    broken = breaks(n, r, times, big, 620.0 * q, 3000.0 * (1.0 + 0.4 * s) * pitch, 1.0)
    waking = np.zeros(n)
    for at, size in zip(times, big):
        start, m = int(at * RATE), int(0.0014 * (1.0 + 0.6 * w) * RATE)
        m = min(m, n - start)
        if m > 2:
            waking[start:start + m] += size * np.hanning(m) * (1.0 + 0.5 * r.normal(size=m))
    wood = dsp.convolve(waking, struck.strike("wood", r.uniform(97, 132) * q, 0.8, 0.26 * short * (1.0 + 0.3 * w), n, r))
    bone = dsp.convolve(waking, struck.strike("bone", r.uniform(235, 325) * q, 0.9, 0.3 * short, n, r))
    tone = curve([(32, -12), (70 * q, 1), (115 * q, 3), (220 * q, 1), (450 * z, 0), (1000 * z, 1 + 3 * s),
                  (2500 * z, -3 + 5 * s), (6000 * z, -9 + 7 * s), (14000 * max(z, 1.0), -22 + 7 * s)])
    fall = curve([(32, 0.26), (100, 0.2), (300, 0.12), (1000, 0.07), (5000, 0.03), (14000, 0.02)])
    flesh = painted(n, r, lambda hz, t: tone(hz) + dying(t, 0.0, 0.0022, short * (1.0 + 0.4 * w) * fall(hz)), 0.45, 60.0, 0.35)
    after = 0.05 + r.exponential(0.07, int(10 + 16 * s))
    after = after[after < n / RATE * 0.85]
    grit = breaks(n, r, after, sizes(r, len(after), 1.2, 0.05) * 0.2 * np.exp(-after / 0.12), 700.0 * pitch, 3600.0 * pitch, 0.7)
    notes = np.zeros(n)
    m = min(n, dsp.size_of(0.3))
    t = np.arange(m) / RATE
    for hz, gain, ring in ((330, -2, 0.15), (560, 0, 0.14), (910, -1, 0.115), (1390, -3, 0.095), (2050, -6, 0.08), (2900, -10, 0.06)):
        ring *= r.uniform(0.8, 1.2) * (1.0 + 0.15 * w - 0.25 * d) * time
        note = np.sin(2 * np.pi * hz * q * r.uniform(0.93, 1.07) * t) * np.exp(-6.9 * t / ring) * db(gain + r.uniform(-3, 3))
        notes += dsp.convolve(waking, np.pad(note, (0, n - m)))
    out = unit(notes) * (0.6 + 0.12 * s) + unit(flesh) * (0.95 + 0.15 * w) + unit(wood) * 0.8 \
        + unit(bone) * (0.5 + 0.1 * s - 0.15 * w) + peak(broken) * (2.3 + s - 0.2 * w) + peak(grit) * 0.22 * (1.0 - d) \
        + shock(n, 0.0, (0.0034 + 0.0021 * w) * (1.0 - 0.2 * s) / math.sqrt(layer.get("size", 1.0)), r) * (1.5 + 0.4 * w + 0.4 * s)
    if w > 0.0:
        out += unit(push(n, r, 125.0 * q * 1.414, 62.0 * q * 1.414, 0.010, 0.17 * time, 0.15)) * 0.95 * w
    return out


def shove(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Air thrown away from you: a push at the hand, then its hump sliding down and its top lost as it gets
    far, eddies tearing at it; `sharp` has it carry grit."""
    w, s, d = _knobs(layer)
    z = pitch * layer.get("size", 1.0)
    q = 2.0 ** (-0.5 * w) * z
    fast = (1.0 - 0.25 * w + 0.9 * d) / time * layer.get("size", 1.0) ** 0.5
    short = (1.0 - 0.38 * d) * time

    def far(t: np.ndarray) -> np.ndarray:
        return 1.0 + 22.0 * fast * np.maximum(t - 0.008, 0.0)
    tone = curve([(32, -7), (68 * q, 2), (130 * q, 3 + 2 * s), (280 * q, -1), (600 * z, -3), (1500 * z, -7 + 3 * s),
                  (5000 * z, -11 + 4 * s), (14000 * max(z, 1.0), -25 + 6 * s)])
    fall = curve([(32, 0.3), (120, 0.2), (400, 0.1), (1500, 0.05), (14000, 0.025)])
    hand = painted(n, r, lambda hz, t: tone(hz) + dying(t, 0.0, 0.0035 - 0.0021 * s, short * (1.0 + 0.3 * w) * fall(hz)), 0.35, 40.0, 0.4)

    def going(hz: float, t: np.ndarray) -> np.ndarray:
        away = far(t)
        x = np.log2(hz / np.maximum(95.0 * q, 700.0 * q ** 0.6 * (1.0 + 0.35 * s) * away ** -0.62))
        hump = -np.where(x > 0.0, 3.6 - 0.4 * s, 4.2) * np.abs(x) ** 1.15
        lost = (29.0 - 3.0 * w + 3.8 * max(0.0, math.log2(hz / 900.0))) * np.log10(away)
        return hump - lost - t * max(0.0, math.log2(hz / 300.0)) * (9.0 + 7.0 * d) \
            + 20.0 * np.log10(np.clip(t / (0.022 + 0.008 * w), 1e-4, 1.0))
    air = painted(n, r, going, 0.85, 24.0 * math.sqrt(fast), 0.6, 0.5, 0.02)
    out = unit(hand) * (1.05 + 0.2 * w + 0.3 * s) + unit(air) * (0.85 + 0.1 * s) \
        + shock(n, 0.0, 0.0046 + 0.0024 * w, r, 0.00025 - 0.00015 * s) * (1.0 + 0.6 * s + 0.4 * d)
    if s > 0.0:
        times = np.sort(0.004 + r.exponential(0.055, 34))
        times = times[times < n / RATE * 0.67]
        grit = breaks(n, r, times, sizes(r, len(times), 1.2, 0.05) * 0.5 / far(times) ** 0.7, 900.0 * pitch, 4200.0 * pitch, 1.0)
        out += peak(grit) * 0.75 * s
    if w > 0.0:
        out += unit(push(n, r, 134.0 * q, 65.0 * q, 0.03, 0.3 * time, 0.5)) * 0.6 * w
    return out


def shot(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """It goes off like a gun: a shock and its bounces off floor and wall, hot gas after it and a rough
    breath tearing off, the wood kicking in the hand. `weight` is a cannon, `sharp` a whip."""
    w, s, d = _knobs(layer)
    z = pitch * layer.get("size", 1.0)
    q = 2.0 ** (-0.55 * w) * z
    short = (1.0 - 0.38 * d) * time
    out = shock(n, 0.0, (0.0036 + 0.0054 * w) * r.uniform(0.9, 1.1), r, 0.00008 - 0.00004 * s, 0.25) * (2.7 + 0.5 * s)
    for at, gain, cut in ((0.0018, 0.4, 9000.0), (0.0062, -0.55, 6000.0), (0.0135, 0.36, 3800.0), (0.025, -0.26, 2500.0), (0.047, 0.17, 1500.0)):
        bounce = shock(n, at * r.uniform(0.8, 1.25), (0.005 + 0.005 * w) * r.uniform(0.9, 1.4), r, 0.0001, 0.4)
        out += dsp.equalise(bounce, [{"type": "low", "hz": cut, "q": 0.6}]) * gain * 2.4
    tone = curve([(32, -9), (75 * q, 2), (150 * q, 4), (320 * q, 4), (800 * z, 5 + w), (2000 * z, 4 + 2 * s + w),
                  (5000 * z, 1 + 4 * s + w), (14000 * max(z, 1.0), -10 + 6 * s)])
    fall = curve([(32, 0.3), (120, 0.2), (400, 0.12), (1500, 0.07), (5000, 0.04), (14000, 0.022)])
    gas = painted(n, r, lambda hz, t: tone(hz) + dying(t, 0.0, 0.0008, short * (1.0 + 0.45 * w) * fall(hz)), 0.45, 90.0, 0.4, 0.3)

    def tearing(hz: float, t: np.ndarray) -> np.ndarray:
        centre = np.clip((1500.0 * np.exp(-t / 0.07) + 190.0) * q, 60.0, 5000.0)
        return -4.2 * np.abs(np.log2(hz / centre)) ** 1.2 + dying(t, 0.004, 0.012, (0.26 + 0.16 * w) * short)
    tear = painted(n, r, tearing, 0.9, 70.0, 0.6, 0.5)
    kick = np.zeros(n)
    m = dsp.size_of(0.0009)
    kick[:m] = np.hanning(m)
    staff = dsp.convolve(kick, struck.strike("wood", r.uniform(165, 195) * q, 0.85, 0.3, n, r))
    torn = curve([(32, -40), (500, -10), (1800, 0), (5000, 2), (14000, -2)])
    crack = painted(n, r, lambda hz, t: torn(hz) + dying(t, 0.0, 0.0002, 0.07 - 0.02 * s), 0.4, 300.0, 0.5)
    out += peak(crack) * (2.6 + 2.0 * s) + unit(gas) * 1.5 + unit(tear) * (0.5 + 0.15 * s) + unit(staff) * (0.5 - 0.1 * w) \
        + unit(push(n, r, 150.0 * q, 58.0 * q, 0.012, (0.2 + 0.14 * w) * short, 0.2)) * (0.5 + 0.2 * w - 0.2 * s)
    for at, gain in zip(np.sort(r.uniform(0.002, 0.03, 6)), r.uniform(0.4, 1.1, 6)):
        out += shock(n, at, 0.0012, r, 0.00004, 0.6) * gain * 1.3 * s
    return out


def lightning(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A bolt that strikes where you stand: shock fronts from many places at once, more cracks as it tears
    on, a low blow that overloads, stones thrown, and the land giving it back later, darker, smeared."""
    w, s, d = _knobs(layer)
    seconds = n / RATE
    z = pitch * layer.get("size", 1.0)
    q = 2.0 ** (-0.4 * w) * z
    short = (1.0 - 0.3 * d) * time
    fronts = np.zeros(n)
    for i, at in enumerate(np.concatenate([[0.0], np.sort(r.exponential(0.006 + 0.003 * s, int(5 + 5 * s)))])):
        fronts += shock(n, at, r.uniform(0.0016, 0.0055), r, 0.00005, 0.4) * (1.0 if i == 0 else r.uniform(0.3, 0.85) * r.choice((1, 1, -1)))
    tears, at = np.zeros(n), 0.0
    tear_fall = curve([(32, 0.12), (1000, 0.07), (14000, 0.025)])
    for _ in range(int(round(3 + 2 * s - d))):
        at += r.uniform(0.018, 0.055)
        gain, home = db(-r.uniform(3, 9)), r.uniform(500, 2600) * pitch
        start = int(at * RATE)
        m = min(n - start, dsp.size_of(0.09))
        if m < 400:
            break
        part = painted(m, r, lambda hz, t: -abs(math.log2(hz / home)) * 3.2 + dying(t, 0.0, 0.0004, tear_fall(hz)), 0.5, 160.0, 0.5)
        tears[start:start + m] += peak(part) * gain
        fronts += shock(n, at, r.uniform(0.0015, 0.004), r, 0.00005, 0.4) * gain * 0.8
    high_tone = curve([(32, -16), (200, -4), (500, 0), (1200, 0), (3000, 2 + s), (7000, 2 * s), (14000, -5 + 3 * s)], pitch)
    high_fall = curve([(32, 0.4), (300, 0.3), (1000, 0.19), (4000, 0.1), (14000, 0.05)])
    high = painted(n, r, lambda hz, t: high_tone(hz) + dying(t, 0.0, 0.0004, short * (1.0 + 0.25 * s) * high_fall(hz)), 0.6, 120.0, 0.55, 0.35)
    blow_tone = curve([(20, 1 + 3 * w), (48 * q, 6), (80 * q, 6), (150 * q, 3), (300 * z, 0), (800, -8), (3000, -30), (14000, -60)])
    blow_fall = curve([(32, 1.5), (60, 1.2), (150, 0.75), (500, 0.4), (14000, 0.15)])
    blow = painted(n, r, lambda hz, t: blow_tone(hz) + dying(t, 0.0, 0.0035, short * (1.0 + 0.4 * w) * blow_fall(hz)), 0.38, 9.0, 0.5)
    under = push(n, r, 132.0 * q, 41.0 * q, 0.035, (1.0 - 0.58 * d) * (1.0 + 0.4 * w) * time, 0.45)
    fist = push(n, r, 105.0 * q, 52.0 * q, 0.016, 0.22, 0.1)
    core = dsp.saturate((unit(fist) + unit(under)) * (1.5 + 0.3 * w) + unit(blow), 13.0)
    back = _land(peak(high) + 0.45 * peak(blow), n, seconds * 0.62, r) * (1.0 - d)
    clap_tone = curve([(32, -14), (200, 0), (900, 0), (2500, -8), (14000, -30)], pitch)
    clap_fall = curve([(32, 0.5), (300, 0.3), (2000, 0.12), (14000, 0.05)])
    for at, gain in ((r.uniform(0.16, 0.26), -7.0), (r.uniform(0.32, 0.48), -11.0)):
        m = n - dsp.size_of(at)
        if m > 4000:
            clap = painted(m, r, lambda hz, t: clap_tone(hz) + dying(t, 0.0, 0.004, clap_fall(hz)), 0.6, 60.0, 0.5)
            back[n - m:] += unit(clap) * db(gain) * (2.6 + 0.6 * d)
    back = dsp.equalise(back, [{"type": "high", "hz": 120.0, "q": 0.6}] * 2)
    first = back[:dsp.size_of(0.6)]
    stones = struck.debris({"material": "stone", "pitch": {"from": 150.0 * q, "to": 1100.0}, "count": int(26 + 30 * s + 10 * w),
                            "over": seconds * 0.42, "hardness": 0.6, "bunch": 1.5}, n, 1.0, 1.0, r)
    times = np.sort(0.03 + r.exponential(0.16 - 0.1 * d, int(30 + 50 * s)))
    times = times[times < seconds * 0.8]
    dirt = breaks(n, r, times, sizes(r, len(times), 1.1, 0.05) * np.exp(-times / 0.3), 500.0, 5000.0, 0.9)
    return peak(fronts) * (3.2 + 1.3 * s + 0.2 * d) + tears * (3.2 + 0.8 * s) + unit(high) * (1.25 + 0.3 * s - 0.1 * w + 0.35 * d) \
        + unit(core) * (1.45 + 0.45 * w) + back / (math.sqrt(float(np.mean(first * first))) + 1e-9) * (0.30 + 0.06 * w) \
        + unit(stones) * 0.3 + peak(dirt) * (0.35 + 0.5 * s)


def _land(source: Buffer, n: int, until: float, r: np.random.RandomState) -> Buffer:
    """What hills and walls give back of a blast, each answer later, darker and more smeared."""
    out, at, gain = np.zeros(n), 0.09, 0.55
    source = dsp.saturate(source, 6.0)
    while at < until:
        m = dsp.size_of(0.05 + at * 0.35)
        smear = r.normal(size=m) * np.exp(-np.arange(m) / RATE / (0.02 + at * 0.13))
        answer = dsp.equalise(dsp.convolve(source, smear), [{"type": "low", "hz": max(130.0, 1500.0 * math.exp(-at * 3.6)), "q": 0.6}])
        head = answer[:dsp.size_of(0.3)]
        start = dsp.size_of(at)
        out[start:] += answer[:n - start] / math.sqrt(float(np.mean(head * head))) * gain
        gain *= r.uniform(0.6, 0.95)
        at += r.uniform(0.07, 0.2)
    return out
