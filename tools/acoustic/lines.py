# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A line of music as words, and the time it is played in. Standard library only.

    "p D3:2 F3:1 E3 < A3:3 r:1 | f [D2:1a D2:0.5s]x2 >  G2:4 pp"

- A note is `<pitch>:<beats>` (`F#3:1.5`); beats left out are the last note's. A chord is
  `D3+F3+A3:2` (its lowest notes one player, or section, and so on up). `x` is the instrument's own
  pitch (a drum's), `r` a rest.
- A letter after the beats is the touch: `s` staccato, `a` accent, `m` marcato, `t` a roll (drums, hides
  and bells). With none, notes with no rest between them are slurred.
- `ppp pp p mp mf f ff` set how loud what follows is; `<` or `>` moves there smoothly instead, from
  where it stands to the next mark.
- `[ ... ]x3` plays what is inside three times. `|` must fall on a bar's line (a check for the writer).
"""

from __future__ import annotations

import bisect
import math
import re
from dataclasses import dataclass, replace

from sound_schema import SoundError

LEVELS = {"ppp": 0.12, "pp": 0.22, "p": 0.35, "mp": 0.48, "mf": 0.62, "f": 0.8, "ff": 1.0}
TOUCHES = {"": "legato", "s": "staccato", "a": "accent", "m": "marcato", "t": "roll"}
SEMITONES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
PITCH = re.compile(r"^([A-G])([#b]?)(-?\d)$")
TOKEN = re.compile(r"^([A-G][#b]?-?\d(?:\+[A-G][#b]?-?\d)*|x|r)(?::(\d+(?:\.\d+)?|\d+/\d+))?([samt]?)$")
REPEAT = re.compile(r"\[([^\[\]]*)\]x(\d+)")
GRID = 8  # points a beat the tempo is added up on


@dataclass(frozen=True)
class Note:
    """One note as it is played: seconds and Hz."""
    start: float
    seconds: float
    hz: float
    level: float  # how hard, 0 to 1
    level_end: float
    touch: str = "legato"

    def moved(self, by: float) -> "Note":
        return replace(self, start=self.start + by)


@dataclass(frozen=True)
class Written:
    """One note as it is written: beats from the line's start, and its pitches (empty for x)."""
    beat: float
    beats: float
    pitches: tuple[float, ...]
    level: float
    level_end: float
    touch: str


def hz(name: str) -> float:
    """A note's frequency, equal tempered from A4 at 440 Hz. Raises ValueError."""
    m = PITCH.match(name)
    if not m:
        raise ValueError(name)
    midi = 12 * (int(m.group(3)) + 1) + SEMITONES[m.group(1)] + {"#": 1, "b": -1, "": 0}[m.group(2)]
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def _beats(text: str) -> float:
    if "/" in text:
        over, under = text.split("/")
        return int(over) / int(under) if int(under) else 0.0
    return float(text)


def parse(line: str, bar: float, where: str) -> tuple[list[Written], float]:
    """The notes of a line and how many beats it lasts. Raises SoundError naming the word."""
    while REPEAT.search(line):
        line = REPEAT.sub(lambda m: " ".join([m.group(1)] * int(m.group(2))), line)
    at, beats, touched = 0.0, 1.0, []
    marks: list[tuple[float, float, bool]] = [(0.0, LEVELS["mf"], False)]  # beat, level, moved to smoothly
    moving = False
    for word in line.split():
        if word in LEVELS:
            marks.append((at, LEVELS[word], moving))
            moving = False
            continue
        if word in ("<", ">"):
            marks.append((at, marks[-1][1], False))
            moving = True
            continue
        if word == "|":
            if abs(at / bar - round(at / bar)) > 1e-6:
                raise SoundError(where, f"a bar line at beat {at:g}, inside a bar of {bar:g}")
            continue
        m = TOKEN.match(word)
        if not m:
            raise SoundError(where, f"{word!r} is not a note (D3:2, F#3+A3:1.5, x:1, r:2, a touch after the beats: "
                                    f"{', '.join(k for k in TOUCHES if k)}), a loudness ({' '.join(LEVELS)}), < or >, | or [ ]xN")
        beats = _beats(m.group(2)) if m.group(2) else beats
        if beats <= 0.0:
            raise SoundError(where, f"{word!r} lasts no time")
        if m.group(1) != "r":
            pitches = () if m.group(1) == "x" else tuple(sorted(hz(p) for p in m.group(1).split("+")))
            touched.append((at, beats, pitches, TOUCHES[m.group(3)]))
        at += beats
    if moving:
        raise SoundError(where, "< or > with no loudness after it to move to")

    def level(beat: float) -> float:
        value = marks[0][1]
        for (b0, v0, _), (b1, v1, smooth) in zip(marks, marks[1:]):
            if beat >= b1 - 1e-9:
                value = v1
            elif smooth and beat >= b0:
                return v0 + (v1 - v0) * (beat - b0) / (b1 - b0)
        return value
    return [Written(b, n, p, level(b), level(b + n - 1e-6), t) for b, n, p, t in touched], at


class Clock:
    """Beats into seconds, through every section's tempo and the breath of its phrases (each a
    little quicker in the middle and slower as it closes)."""

    def __init__(self, sections: list[tuple[float, float]], breath: float, phrase: float) -> None:
        """`sections`: (beats, tempo) each, in order; `phrase` in beats."""
        self._beats, self._seconds = [0.0], [0.0]
        start = 0.0
        for k, (beats, tempo) in enumerate(sections):
            after = sections[(k + 1) % len(sections)][1]
            for i in range(round(beats * GRID)):
                at = (i + 0.5) / GRID
                u = (at % phrase) / phrase
                now = tempo * (1.0 + breath * (math.sin(math.pi * u) - 2.0 / math.pi))
                left = beats - at
                if left < 2.0:  # it leans into the next section's tempo over its last two beats
                    now += (after - tempo) * 0.5 * (1.0 - left / 2.0)
                self._beats.append(start + (i + 1) / GRID)
                self._seconds.append(self._seconds[-1] + 60.0 / now / GRID)
            start += beats

    @property
    def beats(self) -> float:
        return self._beats[-1]

    @property
    def seconds(self) -> float:
        return self._seconds[-1]

    def at(self, beat: float) -> float:
        i = min(max(bisect.bisect_right(self._beats, beat) - 1, 0), len(self._beats) - 2)
        b0, b1 = self._beats[i], self._beats[i + 1]
        return self._seconds[i] + (self._seconds[i + 1] - self._seconds[i]) * (beat - b0) / (b1 - b0)


def voices(written: list[Written]) -> list[list[Written]]:
    """A line with chords as the lines of its players: the lowest notes to the first, and so on."""
    count = max((max(1, len(w.pitches)) for w in written), default=0)
    return [[replace(w, pitches=w.pitches[v:v + 1]) for w in written if len(w.pitches) > v or (v == 0 and not w.pitches)]
            for v in range(count)]


def timed(written: list[Written], clock: Clock, own_pitch: float, start: float = 0.0) -> list[Note]:
    """A one-voice line as it is played, from beat `start`."""
    out = []
    for w in written:
        a, b = clock.at(start + w.beat), clock.at(start + w.beat + w.beats)
        out.append(Note(a, b - a, w.pitches[0] if w.pitches else own_pitch, w.level, w.level_end, w.touch))
    return out
