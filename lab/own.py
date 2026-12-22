# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Two instruments of these sketches' own, registered beside the engine's while the lab runs:
`toll`, a cast bell far off, and `box`, an old low music box."""
import numpy as np

from acoustic import dsp, instruments, players, struck
from acoustic.dsp import RATE
from acoustic.stereo import pan
from sound_schema import choice, number


def toll(note, spec, r):
    """A cast bell: its partials always the same (it is one bell), each a beating pair; `note.hz` is its strike
    note, its hum an octave under, its third a minor one."""
    f = note.hz * np.array([0.5, 1.0, 1.2, 1.5, 2.0, 2.52, 3.01, 4.1])
    level = np.array([0.55, 0.8, 0.6, 0.22, 0.5, 0.14, 0.12, 0.05]) * r.uniform(0.9, 1.0, 8)
    t60 = np.array([11.0, 6.5, 5.5, 3.0, 2.8, 1.4, 1.1, 0.6]) * spec["ring"]
    n = dsp.size_of(9.0 * spec["ring"])
    apart = np.array([0.35, 0.6, 0.8, 1.0, 1.3, 1.6, 1.9, 2.2])
    sides = [struck.ring(n, np.concatenate([f, f + apart]), np.concatenate([level, level * 0.5]), np.tile(t60, 2),
                         np.concatenate([np.zeros(8), np.full(8, 0.5 + ear)])) for ear in (0.0, 0.9)]
    out = np.stack(sides, axis=1) * dsp.rise(n, 0.006)[:, None]
    return dsp.ends(out, 0.05) * note.level ** 1.3


def box(note, spec, r):
    """A steel tine plucked by a pin, its comb screwed to a wooden box: almost all of it the lowest tone, the
    comb's other tines answering a little, a short clamped-bar ping, and the box's soft knock."""
    f = note.hz
    n = dsp.size_of(3.4 * spec["ring"])
    t60 = 3.0 * (300.0 / f) ** 0.5 * spec["ring"]
    freqs = f * np.array([1.0, 1.0024, 2.003, 3.01, 4.02, 6.27])
    level = np.array([1.0, 0.5, 0.24, 0.13, 0.05, 0.10]) * r.uniform(0.8, 1.1, 6)
    fall = np.array([1.0, 1.1, 0.5, 0.3, 0.2, 0.05]) * t60
    x = struck.ring(n, freqs, level, fall, r.uniform(0.0, 0.5, 6))
    knock = struck.strike("wood", 210.0, 0.35, 0.8, dsp.size_of(0.25), r)
    x[:len(knock)] += knock * 0.16 * np.abs(x).max() / (np.abs(knock).max() + 1e-9)
    return dsp.ends(pan(x * dsp.rise(n, 0.0012), float(r.uniform(-0.12, 0.12))), 0.03) * note.level ** 1.3


def register():
    for name, play, ring in (("toll", toll, 1.0), ("box", box, 1.0)):
        instruments.STRUCK_KEYS[name] = {"ring": number(0.05, 6.0), "loose": number(0.0, 0.1)}
        instruments.DEFAULTS[name] = {"ring": ring, "loose": 0.012}
        instruments.REACH[name] = (60.0, 1400.0)
        players.STRUCK[name] = play
        players.PLAYERS[name] = players._struck
    instruments.KINDS = tuple(instruments.DEFAULTS)
    instruments.OWN["source"] = choice(instruments.KINDS)
