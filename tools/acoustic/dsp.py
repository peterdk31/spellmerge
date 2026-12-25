# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The engine's numpy tools: seeded noise, slow random curves, filters, saturation and dynamics.

Every filter runs in the frequency domain, so nothing here loops over samples in Python. Buffers are
float64, `(n,)` for mono and `(n, 2)` for stereo. Chance comes from `dice(...)` only: a legacy
`RandomState`, whose stream numpy keeps the same for ever, seeded by the words it is given.
"""

from __future__ import annotations

import math
import zlib
from typing import Callable, Sequence

import numpy as np

RATE = 44100
Buffer = np.ndarray


def dice(*key: object) -> np.random.RandomState:
    """The random numbers of one thing, named by `key`: the same words, the same numbers."""
    return np.random.RandomState(zlib.crc32("/".join(map(str, key)).encode("utf-8")))


def db(value: float) -> float:
    return 10.0 ** (value / 20.0)


def size_of(seconds: float) -> int:
    return max(1, int(round(seconds * RATE)))


def fast_size(n: int) -> int:
    """The next length numpy's FFT is quick at (2, 3 and 5 only)."""
    best = 1 << max(0, (n - 1).bit_length())
    p5 = 1
    while p5 < best:
        p35 = p5
        while p35 < best:
            quotient = -(-n // p35)
            candidate = p35 << max(0, (quotient - 1).bit_length())
            if n <= candidate < best:
                best = candidate
            p35 *= 3
        p5 *= 5
    return best


# --- Chance over time --------------------------------------------------------------------------

def white(n: int, r: np.random.RandomState) -> Buffer:
    return r.uniform(-1.0, 1.0, n)


def wander(n: int, hz: float, r: np.random.RandomState) -> Buffer:
    """A smooth random curve about 0 (most of it within -1 to 1) that changes about `hz` times a second."""
    points = int(n * hz / RATE) + 4
    knots = r.normal(0.0, 0.5, points)
    at = np.arange(n) * (hz / RATE) + r.uniform()
    i = at.astype(np.int64)
    u = at - i
    u = u * u * (3.0 - 2.0 * u)
    return knots[i] * (1.0 - u) + knots[i + 1] * u


def turbulence(n: int, hz: float, r: np.random.RandomState) -> Buffer:
    """Gusts at every scale from `hz` up, each octave weaker: how air and flame move."""
    out = np.zeros(n)
    for octave in range(5):
        out += wander(n, hz * 2.0 ** octave, r) * 0.68 ** octave
    return out


# --- Filters -----------------------------------------------------------------------------------

def _convolve_response(x: Buffer, response: Callable[[np.ndarray], np.ndarray], tail: int, circular: bool) -> Buffer:
    n = len(x)
    if circular:  # its end is played before its start
        lead = np.concatenate([x[-(tail % n):], x]) if tail < n else np.concatenate([x] * (tail // n + 2))
        return _convolve_response(lead, response, tail, False)[-n:]
    size = fast_size(n + tail)
    spectrum = np.fft.rfft(x, size, axis=0)
    h = response(np.fft.rfftfreq(size, 1.0 / RATE))
    return np.fft.irfft(spectrum * (h if x.ndim == 1 else h[:, None]), size, axis=0)[:n]


def section_response(kind: str, hz: float, gain: float, q: float) -> Callable[[np.ndarray], np.ndarray]:
    """One second-order section (the audio EQ cookbook's) as a complex response."""
    w0 = 2.0 * math.pi * min(hz, RATE * 0.49) / RATE
    cos, alpha = math.cos(w0), math.sin(w0) / (2.0 * q)
    a = 10.0 ** (gain / 40.0)
    if kind == "low":
        b, d = ((1 - cos) / 2, 1 - cos, (1 - cos) / 2), (1 + alpha, -2 * cos, 1 - alpha)
    elif kind == "high":
        b, d = ((1 + cos) / 2, -(1 + cos), (1 + cos) / 2), (1 + alpha, -2 * cos, 1 - alpha)
    elif kind == "band":
        b, d = (alpha, 0.0, -alpha), (1 + alpha, -2 * cos, 1 - alpha)
    elif kind == "peak":
        b, d = (1 + alpha * a, -2 * cos, 1 - alpha * a), (1 + alpha / a, -2 * cos, 1 - alpha / a)
    else:
        s = 2.0 * math.sqrt(a) * alpha
        sign = 1.0 if kind == "low_shelf" else -1.0
        b = (a * ((a + 1) - sign * (a - 1) * cos + s), sign * 2 * a * ((a - 1) - sign * (a + 1) * cos),
             a * ((a + 1) - sign * (a - 1) * cos - s))
        d = ((a + 1) + sign * (a - 1) * cos + s, -sign * 2 * ((a - 1) + sign * (a + 1) * cos),
             (a + 1) + sign * (a - 1) * cos - s)

    def response(f: np.ndarray) -> np.ndarray:
        z = np.exp(-2j * np.pi * f / RATE)
        return (b[0] + z * (b[1] + z * b[2])) / (d[0] + z * (d[1] + z * d[2]))
    return response


def equalise(x: Buffer, sections: Sequence[dict], circular: bool = False) -> Buffer:
    """`x` through a list of {"type", "hz", "gain", "q"} sections, each causal as an analogue one is."""
    if not sections:
        return x
    parts = [section_response(s["type"], s["hz"], s.get("gain", 0.0), s.get("q", 0.707)) for s in sections]

    def response(f: np.ndarray) -> np.ndarray:
        h = np.ones(len(f), dtype=complex)
        for part in parts:
            h = h * part(f)
        return h
    return _convolve_response(x, response, size_of(0.4), circular)


def body_response(points: Sequence[Sequence[float]], ripple: float = 0.0, seed: object = 0,
                  size: int = 16384) -> np.ndarray:
    """A resonating body as an impulse response: the curve through `points` ([Hz, dB], straight on a
    log scale), made uneven by `ripple` dB of narrow resonances that are this body's own, with the
    least phase such a curve can have (it rings after the blow, never before)."""
    f = np.fft.rfftfreq(size, 1.0 / RATE)
    hz = np.log2(np.array([p[0] for p in points], dtype=float))
    at = np.log2(np.maximum(f, 10.0))
    curve = np.interp(at, hz, [p[1] for p in points])
    if ripple > 0.0:
        r = dice("body", seed)
        for spacing, share in ((0.33, 0.6), (0.11, 0.8), (0.04, 0.6)):  # octaves between resonances
            knots = r.normal(0.0, 1.0, int(12 / spacing) + 4)
            curve = curve + ripple * share * np.interp(at - 3.0, np.arange(len(knots)) * spacing, knots)
    log_mag = curve * (math.log(10.0) / 20.0)
    cepstrum = np.fft.irfft(log_mag, size)
    fold = np.zeros(size)
    fold[0] = fold[size // 2] = 1.0
    fold[1:size // 2] = 2.0
    h = np.fft.irfft(np.exp(np.fft.rfft(cepstrum * fold)), size)
    h[size // 2:] *= np.linspace(1.0, 0.0, size - size // 2) ** 2
    return h


def convolve(x: Buffer, h: Buffer, circular: bool = False) -> Buffer:
    """`x` through the impulse response `h`, cut to `x`'s length; round a loop when `circular`."""
    n = len(x)
    if circular:  # its end is played before its start, as often as the response is long
        before = np.tile(x, -(-len(h) // n))[-len(h):]
        return convolve(np.concatenate([before, x]), h)[len(h):]
    m = len(h)
    size = 4 << m.bit_length()
    if n + m <= size:
        size = fast_size(n + m)
        return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(h, size), size)[:n]
    # A long buffer goes a block at a time (overlap and add), which stays in the processor's cache.
    block = size - m
    spectrum = np.fft.rfft(h, size)
    out = np.zeros(n + size)
    for start in range(0, n, block):
        out[start:start + size] += np.fft.irfft(np.fft.rfft(x[start:start + block], size) * spectrum, size)
    return out[:n]


def sweep(x: Buffer, kind: str, hz: Buffer, q: float) -> Buffer:
    """`x` (noise: its phases are not kept exact) through a filter whose cutoff or centre moves along `hz`."""
    window = min(4096, max(256, 1 << int(math.log2(RATE * 4.0 / max(20.0, float(np.min(hz)))))))
    hop = window // 4
    n = len(x)
    padded = np.concatenate([np.zeros(window), x, np.zeros(2 * window)])
    count = (len(padded) - window) // hop
    shape = np.sqrt(0.5 - 0.5 * np.cos(2 * np.pi * np.arange(window) / window))
    frames = np.lib.stride_tricks.sliding_window_view(padded, window)[::hop][:count] * shape
    centres = np.clip(np.arange(count) * hop - window // 2, 0, n - 1)
    f = np.fft.rfftfreq(window, 1.0 / RATE)[None, :]
    ratio = np.maximum(f, 1.0) / hz[centres][:, None]
    if kind == "low":
        gain = 1.0 / np.sqrt((1 - ratio ** 2) ** 2 + (ratio / q) ** 2)
    elif kind == "high":
        gain = ratio ** 2 / np.sqrt((1 - ratio ** 2) ** 2 + (ratio / q) ** 2)
    else:
        gain = (ratio / q) / np.sqrt((1 - ratio ** 2) ** 2 + (ratio / q) ** 2)
    frames = np.fft.irfft(np.fft.rfft(frames, axis=1) * gain, window, axis=1) * shape * 0.5
    out = np.zeros(len(padded))
    for k in range(4):  # the frames that do not overlap are laid down together
        part = frames[k::4].reshape(-1)
        out[k * hop:k * hop + len(part)] += part
    return out[window:window + n]


# --- Envelopes ---------------------------------------------------------------------------------

def rise(n: int, seconds: float) -> Buffer:
    """1 throughout but for a smooth rise over the first `seconds`."""
    out = np.ones(n)
    k = min(n, size_of(seconds))
    out[:k] = 0.5 - 0.5 * np.cos(np.pi * np.arange(k) / k)
    return out


def ends(x: Buffer, seconds: float = 0.002) -> Buffer:
    """`x` faded from and to silence, so it never clicks."""
    k = min(len(x), size_of(seconds))
    ramp = 0.5 - 0.5 * np.cos(np.pi * np.arange(k) / k)
    ramp = ramp if x.ndim == 1 else ramp[:, None]
    x = x.copy()
    x[:k] *= ramp
    x[len(x) - k:] *= ramp[::-1]
    return x


# --- Saturation and dynamics -------------------------------------------------------------------

def resample(x: Buffer, factor: int) -> Buffer:
    """`x` with `factor` times the samples, its band kept."""
    n = len(x)
    return np.fft.irfft(np.fft.rfft(x, axis=0), n * factor, axis=0) * factor


def saturate(x: Buffer, drive: float, circular: bool = False) -> Buffer:
    """Warm overload: about `drive` dB pushed into a soft, slightly lopsided curve (its even
    harmonics are what makes a low blow heard on a small speaker), run at four times the rate so
    nothing folds back, and brought back to the level it came in at."""
    if drive <= 0.0:
        return x
    n, lead = len(x), 1024
    peak = float(np.max(np.abs(x))) or 1.0
    size = fast_size(n + 2 * lead)
    around = np.zeros((size,) + x.shape[1:])
    around[lead:lead + n] = x
    if circular and n >= lead:
        around[:lead], around[lead + n:2 * lead + n] = x[-lead:], x[:lead]
    bent = np.tanh(resample(around / peak * db(drive), 4) + 0.18) - math.tanh(0.18)
    bent = np.fft.irfft(np.fft.rfft(bent, axis=0)[: size // 2 + 1], size, axis=0)[lead:lead + n] / 4.0
    before, after = float(np.sum(x * x)), float(np.sum(bent * bent))
    return bent * math.sqrt(before / after) if after > 0.0 else bent


def _hop_peaks(x: Buffer, hop: int) -> Buffer:
    loud = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    count = -(-len(loud) // hop)
    padded = np.zeros(count * hop)
    padded[: len(loud)] = loud
    return padded.reshape(count, hop)


def compress(x: Buffer, threshold: float, ratio: float, attack: float = 0.02, release: float = 0.25,
             circular: bool = False) -> Buffer:
    """A bus compressor: what is louder than `threshold` (dB from the buffer's own level) is held
    back by `ratio`, both sides together. Round a loop when `circular`."""
    hop = 64
    power = np.mean(_hop_peaks(x, hop) ** 2, axis=1)
    level = 10.0 * np.log10(power + 1e-12)
    reference = 10.0 * math.log10(float(np.mean(power)) + 1e-12)
    over = np.maximum(0.0, level - reference - threshold) * (1.0 - 1.0 / ratio)
    up, down = math.exp(-hop / (attack * RATE)), math.exp(-hop / (release * RATE))
    held, state = np.empty(len(over)), 0.0
    for _ in range(2 if circular else 1):
        for i, want in enumerate(over.tolist()):
            k = up if want > state else down
            state = want + (state - want) * k
            held[i] = state
    gain = np.interp(np.arange(len(x)), (np.arange(len(held)) + 0.5) * hop, 10.0 ** (-held / 20.0))
    return x * (gain if x.ndim == 1 else gain[:, None])


def limit(x: Buffer, ceiling: float, circular: bool = False) -> Buffer:
    """Peaks over `ceiling` (a share of full scale) turned down smoothly just before they come."""
    hop, reach = 32, 6
    peaks = np.max(_hop_peaks(x, hop), axis=1)
    want = np.minimum(1.0, ceiling / np.maximum(peaks, 1e-9))
    mode = "wrap" if circular else "edge"
    padded = np.pad(want, 2 * reach, mode=mode)
    low = np.min(np.lib.stride_tricks.sliding_window_view(padded, 2 * reach + 1), axis=1)
    kernel = np.hanning(2 * reach + 1)  # as wide as the minimum, so it never rises over it
    smooth = np.convolve(low, kernel / kernel.sum(), mode="valid")
    gain = np.interp(np.arange(len(x)), (np.arange(len(smooth)) + 0.5) * hop, smooth)
    return x * (gain if x.ndim == 1 else gain[:, None])
