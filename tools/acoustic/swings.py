# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Things swung through the air, and cloth beating in it: a blade, a lash or a weight on a chain as it
passes you, a cloak as its wearer goes.

A swing is no burst of noise with a filter over it: what is heard is the air shed off the edge, and how
high and how loud that is follows from how fast each part of the edge goes and how thick it is. So the
sound swells, brightens and sinks again with the stroke by itself, and is nothing where the edge is slow.
"""

from __future__ import annotations

import math

import numpy as np

from acoustic import dsp, paint
from acoustic.dsp import RATE, Buffer

SHED = 0.2  # eddies shed a second by a bar, times its thickness over its speed (Strouhal's number)
ALONG = (1.0, 0.84, 0.68, 0.52)  # the parts of an edge heard, from its tip toward the hand, as shares of its reach
LOUDER = 60.0  # dB louder for ten times the speed, as shed air is
STILL = 1e-3


def stroke(t: np.ndarray, last: float, lean: float) -> np.ndarray:
    """How fast it goes, 0 to 1, over a stroke of `last` seconds that is at its fastest `lean` of the way."""
    top = last * lean
    up = np.sin(np.clip(t / top, 0.0, 1.0) * np.pi / 2.0) ** 1.3
    down = np.cos(np.clip((t - top) / (last - top), 0.0, 1.0) * np.pi / 2.0) ** 1.1
    return np.where(t < top, up, down)


def _shed(hz: float, t: np.ndarray, layer: dict, pitch: float, last: float) -> np.ndarray:
    """dB of the air shed at `hz`: every part of the edge at its own note, all of them moving with the stroke."""
    going = np.maximum(stroke(t, last, layer.get("lean", 0.5)), STILL)
    power = np.zeros(len(t))
    for part in ALONG:
        note = SHED * layer["speed"] * part * going / (layer["thick"] * (1.6 - 0.6 * part) / 1000.0) * pitch
        off = np.log2(hz / np.maximum(note, 20.0))
        hump = -np.where(off > 0.0, 10.0, 9.0) * np.abs(off) ** 1.25
        power += 10.0 ** ((hump + LOUDER * np.log10(part * going)) / 10.0)
    return 10.0 * np.log10(power + 1e-9)


def swing(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """An edge `thick` millimetres thick passing at `speed` metres a second, its stroke `last` seconds long;
    `edges` of them, each `apart` seconds after the one before, for talons."""
    last, apart = layer["last"] * time, layer.get("apart", 0.008) * time
    out = np.zeros(n)
    for k in range(layer.get("edges", 1)):
        start = dsp.size_of(k * apart * r.uniform(0.7, 1.3)) if k else 0
        m = min(n - start, dsp.size_of(last))
        if m < 64:
            break
        own = pitch * r.uniform(0.88, 1.14) if k else pitch
        x = paint.painted(m, r, lambda hz, t: _shed(hz, t, layer, own, last), layer.get("depth", 0.5), 45.0, 0.6)
        out[start:start + m] += dsp.ends(x) * (r.uniform(0.6, 1.0) if k else 1.0)
    return out


def flaps(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Cloth beating in the wind of its own going: soft slaps of air about `pitch`, `rate` a second,
    swelling and dying over `over` seconds, no two of a size."""
    out = np.zeros(n)
    over, paces, at = layer["over"] * time, layer["rate"], 0.0
    while at < over:
        along = at / over
        start, m = dsp.size_of(at) if at > 0.0 else 0, dsp.size_of(0.045)
        size = r.uniform(0.35, 1.0)
        hz = layer["pitch"] * pitch * r.uniform(0.75, 1.3) * (1.25 - 0.5 * size)
        t = np.arange(m) / RATE
        slap = dsp.equalise(r.normal(size=m), [{"type": "low", "hz": hz * 1.8, "q": 0.6}, {"type": "high", "hz": hz * 0.45, "q": 0.6}])
        slap = paint.unit(slap) * np.exp(-t / (0.004 + 0.005 * size)) + 0.7 * np.sin(2.0 * np.pi * hz * 0.4 * t) * np.exp(-t / 0.009)
        slap = dsp.ends(slap * dsp.rise(m, 0.0018), 0.001) * size * math.sin(math.pi * (0.12 + 0.83 * along)) ** 0.8
        k = min(m, n - start)
        if k <= 0:
            break
        out[start:start + k] += slap[:k]
        at += time * r.uniform(0.75, 1.3) / (paces["from"] * (paces.get("to", paces["from"]) / paces["from"]) ** along)
    return out
