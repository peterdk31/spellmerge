# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Big things at work, sharp and light (docs/STYLE.md, "Sharper and lighter"): the bosses', the spawns' and the hub's
sources. Each is a row of clean events with nothing between them: `knocks` (wood or stone struck, each a crack over a
light body), `creaks` (timber or rope giving way catch by catch) and `sweeps` (a broom's straw over stone, stroke by
stroke). One blow of them is sharp.py's `crack` and `tap`.
"""

from __future__ import annotations

import numpy as np

from acoustic import dsp, sharp
from acoustic.dsp import RATE, Buffer

KNOCK = 0.5  # seconds one knock is given to die in
CATCH = 0.06  # and one catch of a creak
FRONT = 220  # samples of a stroke's front: 5 ms, about what the ear takes a level from


def _struck(size: int, hz: float, ring: float, edge: float, time: float, r: np.random.RandomState) -> Buffer:
    """One blow: a body from `hz` up under a crack, `edge` dB beside it by their peaks."""
    low = sharp.tap({"pitch": hz, "ring": ring}, size, 1.0, time, r)
    front = sharp.crack({"pitch": {"from": 1300.0, "to": 8000.0}, "last": 0.004}, size, 1.0, time, r)
    return low / (np.max(np.abs(low)) or 1.0) + dsp.db(edge) * front / (np.max(np.abs(front)) or 1.0)


def _lay(out: Buffer, at: float, one: Buffer) -> None:
    first = int(at * RATE)
    if 0 <= first < len(out):
        out[first:first + len(one)] += one[:len(out) - first]


def _every(seconds: float, gap: float, begins: float, uneven: float, r: np.random.RandomState) -> list[float]:
    """Moments about `gap` apart, one of them exactly at `begins`, before and after it to both ends."""
    after, before = [begins], [begins]
    while after[-1] < seconds:
        after.append(after[-1] + gap * (1.0 + uneven * r.uniform(-1.0, 1.0)))
    while before[-1] > 0.0:
        before.append(before[-1] - gap * (1.0 + uneven * r.uniform(-1.0, 1.0)))
    return sorted(before[1:]) + after


def knocks(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Something hard knocking: at `snaps` ([second, level] points), or about `rate` times a second, unevenly, each at a
    pitch a little its own. `edge` is the crack beside the body, in dB; `begins` is when a held one's first is heard."""
    hz, ring, edge = layer["pitch"] * pitch, layer.get("ring", 0.1), layer.get("edge", -3.0)
    if "snaps" in layer:
        row = [(at * time, level) for at, level in layer["snaps"]]
    else:
        begins = layer.get("begins", 0.0) * time
        row = [(at, 1.0 if at == begins else float(r.uniform(0.35, 1.0)))
               for at in _every(n / RATE, time / layer["rate"], begins, 0.45, r)]
    out = np.zeros(n)
    for at, level in row:
        _lay(out, at, _struck(dsp.size_of(KNOCK * time), hz * r.uniform(0.86, 1.18), ring, edge, time, r) * level)
    return out


def creaks(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Timber or rope under a load: it holds and slips, a small clean catch each time, `rate` a second from `from` to `to`
    over a groan `stroke` seconds long (all of it when left out), the first catch the hardest. A groan is followed by a
    fifth of its length of silence, and by the next."""
    length = layer["stroke"] * time if "stroke" in layer else n / RATE
    low, high = layer["rate"]["from"] / time, layer["rate"].get("to", layer["rate"]["from"]) / time
    hz, ring, edge = layer["pitch"] * pitch, layer.get("ring", 0.03), layer.get("edge", -2.0)
    out = np.zeros(n)
    for start in _every(n / RATE, length * 1.2, layer.get("begins", 0.0) * time, 0.0, r):
        at, level = 0.0, 1.0
        while at < length:
            along = at / length
            _lay(out, start + at, _struck(dsp.size_of(CATCH * time), hz * (1.0 + 0.12 * along) * r.uniform(0.96, 1.04), ring, edge, time, r) * level)
            level = float(r.uniform(0.45, 0.85))
            at += r.uniform(0.75, 1.25) / (low * (high / low) ** along)
    return out


def sweeps(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A broom's straw over stone: `rate` strokes a second, each there at once and gone in about `last` seconds, its straws
    catching and springing free inside it, its colour about `pitch` Hz and falling as it slows."""
    last = layer["last"] * time
    size = dsp.size_of(last * 1.6)
    since = np.arange(size) / RATE
    begins = layer.get("begins", 0.0) * time
    out = np.zeros(n)
    for at in _every(n / RATE, time / layer["rate"], begins, 0.12, r):
        hz = layer["pitch"] * r.uniform(0.88, 1.14)
        air = sharp.rush({"path": [[0.0, hz], [last, hz * 0.6]], "wide": layer.get("wide", 0.7)}, size, pitch, 1.0, r)
        straws = np.exp(1.1 * dsp.wander(size, 160.0, r))
        shape = np.minimum(since / 0.002, 1.0) * np.exp(-5.0 * since / last)
        stroke = dsp.ends(air * straws * shape, 0.0005)
        # Its front, not its luckiest moment, says how loud it is: no stroke outdoes the one that is heard first.
        loud = np.sqrt(np.convolve(stroke ** 2, np.ones(FRONT) / FRONT)[:size])
        stroke = stroke * np.minimum(1.0, loud[FRONT] / np.maximum(loud, 1e-12)) / (loud[FRONT] or 1.0)
        _lay(out, at, stroke * (1.0 if at == begins else float(r.uniform(0.6, 1.0))))
    return out
