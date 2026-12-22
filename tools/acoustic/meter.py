# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Loudness, true peak and top of a mono or stereo buffer, as tools/sound_meter.py measures them
(ITU-R BS.1770; test_acoustic.py holds the two together), fast enough for minutes of stereo."""

from __future__ import annotations

import math

import numpy as np

import sound_meter
from acoustic import dsp

SILENCE = sound_meter.SILENCE


def _response(filtered) -> np.ndarray:
    pulse = [1.0] + [0.0] * (dsp.RATE - 1)
    return np.array(filtered(pulse))


_K: list[np.ndarray] = []


def _blocks(x: np.ndarray) -> np.ndarray:
    """The mean square of each 400 ms window, one every 100 ms, the mean of the channels: a mono file
    plays from both speakers, so this is what makes a stereo track as loud as a mono one beside it."""
    if not _K:
        _K.append(_response(lambda p: sound_meter.k_weight(p, dsp.RATE)))
    x = x[:, None] if x.ndim == 1 else x
    power = sum(dsp.convolve(x[:, c], _K[0]) ** 2 for c in range(x.shape[1])) / x.shape[1]
    size, hop = round(0.4 * dsp.RATE), round(0.1 * dsp.RATE)
    hops = max(0, -(-(len(power) - size) // hop))  # the last window runs on into silence
    total = np.concatenate([[0.0], np.cumsum(np.concatenate([power, np.zeros(size + hop)]))])
    starts = np.arange(hops + 1) * hop
    return (total[starts + size] - total[starts]) / size


def _lufs(power: float) -> float:
    return max(SILENCE, -0.691 + 10.0 * math.log10(power)) if power > 0.0 else SILENCE


def momentary_max(x: np.ndarray, rate: int = dsp.RATE) -> float:
    return _lufs(float(np.max(_blocks(x))))


def integrated(x: np.ndarray, rate: int = dsp.RATE) -> float:
    blocks = _blocks(x)
    loud = blocks[blocks > 10.0 ** ((sound_meter.ABSOLUTE_GATE + 0.691) / 10.0)]
    if not len(loud):
        return SILENCE
    loud = loud[loud > np.mean(loud) * 10.0 ** (sound_meter.RELATIVE_GATE / 10.0)]
    return _lufs(float(np.mean(loud)))


def above(x: np.ndarray, rate: int, hz: float) -> np.ndarray:
    return dsp.equalise(x, [{"type": "high", "hz": hz, "q": q} for q in (0.5411961001461969, 1.3065629648763766)])


def true_peak(x: np.ndarray) -> float:
    pad = np.zeros((256,) + x.shape[1:])
    peak = max(float(np.max(np.abs(dsp.resample(np.concatenate([pad, x[i:i + 2 ** 20 + 512], pad]), 4))))
               for i in range(0, len(x), 2 ** 20))
    return 20.0 * math.log10(peak) if peak > 0.0 else SILENCE
