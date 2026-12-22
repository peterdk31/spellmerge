# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A bowed section whose every bow shivers on the string, each at its own pace: held notes that cannot rest.
The strings, bows and wood are strings.py's; here is only how each player turns a note into many small strokes."""

from __future__ import annotations

import math
from dataclasses import replace

import numpy as np

from acoustic import dsp, strings
from acoustic.dsp import Buffer
from acoustic.hands import LIFTS, Hand, wood
from acoustic.lines import Note
from acoustic.stereo import pan

LEAD, TAIL = 0.2, 0.5  # seconds round a part
SHORTEST = 0.02  # seconds: what is left of a note under this has no stroke of its own
LEAN = {"accent": 1.2, "marcato": 1.35}  # how much harder a note's first strokes are, for LEANS seconds
LEANS = 0.15


def strokes(notes: list[Note], pace: float, r: np.random.RandomState) -> list[Note]:
    """The line as one player's strokes, about `pace` a second: at least one a note."""
    found = []
    for note in notes:
        at, whole = 0.0, note.seconds * LIFTS.get(note.touch, 1.0)
        while at == 0.0 or whole - at > SHORTEST:
            long = min(float(r.uniform(0.9, 1.1)) / pace, whole - at)
            lean = LEAN.get(note.touch, 1.0) if at < LEANS else 1.0
            a, b = (min(1.0, lean * (note.level + (note.level_end - note.level) * u / note.seconds)) for u in (at, at + long))
            found.append(replace(note, start=note.start + at, seconds=long, level=a, level_end=b, touch="shiver"))
            at += long
    return found


def trembling(notes: list[Note], name: str, spec: dict) -> list[tuple[float, Buffer]]:
    """The line's parts, each (seconds it starts at, stereo samples)."""
    count, parts = spec["players"], []
    for p in range(count):
        r = dsp.dice(name, "shiver", p)
        line = strokes(notes, float(r.uniform(0.88, 1.12)) * spec["shiver"], r)
        parts += [(p, i, part) for i, part in enumerate(strings._cuts(line))]
    length = max(part[-1].start + part[-1].seconds - part[0].start for _, _, part in parts) + LEAD + TAIL
    low = 0.7 * min(note.hz for note in notes)
    points, own = strings.BODIES[spec["body"]]
    out = []
    for g in range(0, len(parts), strings.TOGETHER):
        some = parts[g:g + strings.TOGETHER]
        hands = [Hand([x.moved(LEAD - part[0].start) for x in part], length, f"{name}/{p}/{i}", spec["detune"], 0.004, spec["vibrato"])
                 for p, i, part in some]
        for (p, _, part), x in zip(some, strings._simulated(hands, length)):
            # A bow turning so often pushes the string slowly to and fro too: not a sound, and gone here.
            x = dsp.equalise(x, [{"type": "high", "hz": low}] * 2)
            x = dsp.ends(dsp.convolve(x, wood(points, f"{spec['body']} {p % 4}", own=own)), 0.003)
            side = ((p + 0.5) / count * 2.0 - 1.0) * spec["width"] if count > 1 else 0.0
            out.append((part[0].start - LEAD, pan(x, side) / math.sqrt(count)))
    return out
