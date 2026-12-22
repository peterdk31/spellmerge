# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Rendered samples as tools/sound.py places, checks and writes them: a numpy array, mono `(n,)` or
stereo `(n, 2)`, full scale 1.0. How loud they are is meter.py's."""

from __future__ import annotations

from typing import Sequence

import numpy as np

from acoustic.dsp import Buffer


def of(plain: Sequence[float]) -> Buffer:
    """Plain numbers as samples, mono."""
    return np.asarray(plain, dtype=np.float64)


def channels(x: Buffer) -> int:
    return 1 if x.ndim == 1 else x.shape[1]


def mixed(layers: list[Buffer]) -> Buffer:
    """The layers played together."""
    return sum(layers[1:], layers[0])


def looped(x: Buffer, times: int) -> Buffer:
    return np.concatenate([x] * times)


def edges(x: Buffer) -> float:
    """How far from silence it starts or ends, the louder of the two."""
    return float(max(abs(x[0]).max(), abs(x[-1]).max()))


def pcm16(x: Buffer) -> bytes:
    return np.clip(np.rint(x * 32767.0), -32767, 32767).astype("<i2").tobytes()


def mono(x: Buffer) -> list[float]:
    return (x if x.ndim == 1 else x.mean(axis=1)).tolist()
