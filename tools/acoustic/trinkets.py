# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Small bright things the player's own sounds, the loot and the carriers that stay are made of: `chime` (a little
bar of metal with a clear note, so that notes can climb), `plop` (a gulp, or a drop) and `passes` (air dragged round
a rim, coming by once a turn). docs/STYLE.md, "Sharper and lighter"."""

from __future__ import annotations

import numpy as np

from acoustic import dsp, sharp, struck
from acoustic.dsp import RATE, Buffer

BAR = ((1.0, 1.0, 1.0), (2.756, 0.42, 0.45), (5.404, 0.16, 0.2))  # a free bar's partials: ratio, level, ring
NEAR_TURN = 0.24  # the share of a turn a pass is heard over, either side of its middle
BEHIND = 0.2  # how much of it is still heard from behind the rim, as a share
BENT = 0.45  # octaves the air's colour falls as it goes by


def chime(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """A little bar struck with something hard: a tick, and one clear note at `pitch`, `ring` seconds long. Its two
    ends are a hair apart, so it shimmers and is no whistle."""
    hz, long = layer["pitch"] * pitch, layer.get("ring", 0.5) * time
    parts = [(hz * ratio * side, level * share, long * dies * r.uniform(0.9, 1.1))
             for ratio, level, dies in BAR for side, share in ((1.0, 1.0), (1.0 + r.uniform(0.0015, 0.004), 0.5))]
    freqs, levels, t60s = (np.array(column) for column in zip(*parts))
    note = struck.ring(n, freqs, levels, t60s, r.uniform(0.0, 0.4, len(parts))) * dsp.rise(n, 0.0004)
    return note + 0.5 * sharp.crack({"pitch": {"from": 2500.0, "to": 9000.0}, "last": 0.0008}, n, 1.0, 1.0, r)


def plop(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Something swallowed: the surface snaps shut and the air caught under it sings once, its note climbing from
    `pitch` as it shrinks, `last` seconds long."""
    hz, long = layer["pitch"] * pitch, layer.get("last", 0.05) * time
    t = np.arange(n) / RATE
    climb = hz * (t + 0.6 * np.minimum(t, long) ** 2 / (2.0 * long) + 0.6 * np.maximum(t - long, 0.0))
    fall = np.exp(-6.9 * t / long)
    note = np.sin(2.0 * np.pi * climb) + 0.3 * np.sin(2.0 * np.pi * 2.3 * climb + 0.5) * fall
    snap = sharp.crack({"pitch": {"from": 1500.0, "to": 7000.0}, "last": 0.0015}, n, pitch, 1.0, r)
    return note * fall * dsp.rise(n, min(0.0015, 0.3 / hz)) + 0.6 * snap


def passes(layer: dict, n: int, pitch: float, time: float, r: np.random.RandomState) -> Buffer:
    """Air dragged round a rim, once round in `turn` seconds: a hush each time it comes past you, its colour falling
    from over `pitch` to under it, and faint, never gone, while it is behind. No two passes are
    as strong."""
    turn = layer["turn"] * time
    count = int(np.ceil(n / RATE / turn))
    path = [[(k + u) * turn, layer["pitch"] * 2.0 ** (BENT * bend)] for k in range(count) for u, bend in ((0.0, 0.0), (0.3, 1.0), (0.7, -1.0))]
    turned = np.arange(n) / RATE / turn
    strong = 10.0 ** (r.uniform(-2.0, 0.0, count) / 20.0)[np.minimum(turned.astype(np.int64), count - 1)]
    air = sharp.rush({"path": path, "wide": layer.get("wide", 0.7)}, n, pitch, 1.0, r)
    near = np.exp(-((turned % 1.0 - 0.5) / NEAR_TURN) ** 2)
    return air * (BEHIND + (strong - BEHIND) * near)
