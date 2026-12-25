# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What an instrument of the engine may be told (players.py plays them): its keys and what each is
when it is left out. Standard library only."""

from __future__ import annotations

from typing import Any

from acoustic.lines import Written
from acoustic.materials import MATERIALS
from sound_schema import Check, SoundError, choice, keys, merge, number, text


def points(lo: float, hi: float) -> Check:
    """A curve by frequency: a list of [Hz, value] going up in Hz."""
    level = number(lo, hi)

    def check(value: Any, where: str) -> None:
        if not isinstance(value, list) or len(value) < 2:
            raise SoundError(where, "must be a list of at least two [Hz, value] points")
        last = 0.0
        for i, point in enumerate(value):
            if not isinstance(point, list) or len(point) != 2:
                raise SoundError(f"{where}[{i}]", "must be [Hz, value]")
            number(10.0, 20000.0)(point[0], f"{where}[{i}][0]")
            level(point[1], f"{where}[{i}][1]")
            if point[0] <= last:
                raise SoundError(f"{where}[{i}]", "its points go up in Hz")
            last = point[0]
    return check


_curve_points = points(-90.0, 30.0)
VOWELS = ("ah", "oh", "oo")  # choir.py's
PIPES = ("trombone", "horn", "bassoon", "clarinet", "flute")  # blown.py's
BODIES = ("cello", "bass", "viola")  # strings.py's


def _vowels(value: Any, where: str) -> None:
    text(value, where)
    if not value.split() or any(v not in VOWELS for v in value.split()):
        raise SoundError(where, f"must be vowels, one a note and round again ({', '.join(VOWELS)})")


_seconds = number(0.0, 8.0)
SECTION: dict[str, Check] = {
    "players": number(1, 24, whole=True), "detune": number(0.0, 40.0), "loose": number(0.0, 0.2),
    "glide": number(0.005, 1.0), "attack": number(0.005, 3.0), "release": number(0.02, 6.0), "dip": number(0.0, 0.95),
    "swell": number(0.0, 1.0), "vibrato": number(0.0, 120.0), "vibrato_rate": number(1.0, 9.0), "vibrato_wait": _seconds,
    "unsteady": number(0.0, 20.0), "range": number(0.0, 60.0), "slope": number(0.3, 3.0), "reach": number(500.0, 18000.0),
    "noise": number(-90.0, 6.0), "ripple": number(0.0, 12.0), "stretch": number(0.0, 3.0), "width": number(0.0, 1.0),
    "soft": _curve_points, "loud": _curve_points}
STRUCK_KEYS: dict[str, dict[str, Check]] = {
    "piano": {"ring": number(0.05, 3.0), "release": number(0.02, 6.0), "felt": number(0.3, 6.0), "loose": number(0.0, 0.1)},
    "harp": {"ring": number(0.05, 3.0), "release": number(0.02, 6.0), "felt": number(0.3, 6.0), "loose": number(0.0, 0.1)},
    "drum": {"ring": number(0.05, 6.0), "hardness": number(0.0, 1.0), "bend": number(0.0, 0.6), "knock": number(0.0, 3.0),
             "shell": number(0.0, 1.0), "drum": choice(("shell", "kettle")), "players": number(1, 12, whole=True),
             "loose": number(0.0, 0.1), "width": number(0.0, 1.0)},
    "hide": {"big": number(0.2, 3.0), "players": number(1, 12, whole=True), "loose": number(0.0, 0.1), "width": number(0.0, 1.0)},
    "crowd": {"crowd": choice(("strings", *VOWELS)), "apart": number(2.0, 60.0), "attack": number(0.02, 4.0)},
    "strings": {"players": number(1, 24, whole=True), "detune": number(0.0, 40.0), "loose": number(0.0, 0.1), "vibrato": number(0.0, 80.0),
                "width": number(0.0, 1.0), "body": choice(("cello", "bass", "viola"))},
    "trembling": {"players": number(1, 24, whole=True), "detune": number(0.0, 40.0), "shiver": number(4.0, 16.0), "vibrato": number(0.0, 80.0),
                  "width": number(0.0, 1.0), "body": choice(BODIES)},
    "pluck": {"players": number(1, 24, whole=True), "detune": number(0.0, 40.0), "ring": number(0.1, 3.0), "loose": number(0.0, 0.1),
              "width": number(0.0, 1.0), "body": choice(BODIES)},
    "blown": {"pipe": choice(PIPES), "players": number(1, 12, whole=True), "detune": number(0.0, 40.0), "loose": number(0.0, 0.1),
              "vibrato": number(0.0, 4.0), "width": number(0.0, 1.0)},
    "cello": {"bite": number(-24.0, 12.0)},
    "choir": {"players": number(1, 24, whole=True), "width": number(0.0, 1.0), "vowels": _vowels},
    "bell": {"ring": number(0.05, 6.0), "hardness": number(0.0, 1.0), "material": choice(tuple(MATERIALS)),
             "loose": number(0.0, 0.1)},
    "cymbal": {"release": number(0.02, 6.0)},
}
SECTION_DEFAULTS = {"players": 6, "detune": 6.0, "loose": 0.022, "glide": 0.07, "attack": 0.16, "release": 0.28, "dip": 0.28,
                    "swell": 0.14, "vibrato": 14.0, "vibrato_rate": 5.4, "vibrato_wait": 0.18, "unsteady": 3.0, "range": 26.0,
                    "slope": 1.0, "reach": 9000.0, "noise": -30.0, "ripple": 5.0, "stretch": 1.0, "width": 0.5}
DEFAULTS: dict[str, dict] = {
    "brass": {**SECTION_DEFAULTS, "vibrato": 3.0, "slope": 0.8, "ripple": 2.0, "dip": 0.5},
    "trembling": {"players": 6, "detune": 5.0, "shiver": 11.0, "vibrato": 4.0, "width": 0.5, "body": "cello"},
    "pluck": {"players": 4, "detune": 4.0, "ring": 1.0, "loose": 0.006, "width": 0.4, "body": "cello"},
    "blown": {"pipe": "trombone", "players": 3, "detune": 5.0, "loose": 0.012, "vibrato": 1.0, "width": 0.4},
    "cello": {"bite": 0.0},
    "strings": {"players": 6, "detune": 4.0, "loose": 0.01, "vibrato": 10.0, "width": 0.4, "body": "cello"},
    "choir": {"players": 6, "width": 0.6},
    "crowd": {"crowd": "strings", "apart": 10.0, "attack": 0.7},
    "hide": {"big": 1.0, "players": 2, "loose": 0.0, "width": 0.4},
    "piano": {"ring": 1.0, "release": 0.3, "felt": 1.0, "loose": 0.006},
    "harp": {"ring": 1.0, "release": 0.6, "felt": 1.0, "loose": 0.008},
    "drum": {"ring": 1.0, "hardness": 0.3, "bend": 0.06, "knock": 0.5, "shell": 0.12, "drum": "shell", "players": 1,
             "loose": 0.008, "width": 0.5},
    "bell": {"ring": 1.0, "hardness": 0.4, "material": "metal", "loose": 0.006},
    "cymbal": {"release": 1.5},
}
KINDS = tuple(DEFAULTS)
ROLLED = ("drum", "hide", "bell")  # who can play a roll (`t`)
# The Hz each can play: past them a model has no harmonic left to sound, or a string too short to bow.
REACH = {"trembling": (25.0, 2100.0), "pluck": (25.0, 1600.0), "blown": (25.0, 2100.0), "brass": (25.0, 1600.0), "cello": (60.0, 1100.0), "strings": (25.0, 2100.0), "choir": (60.0, 1100.0), "crowd": (25.0, 2100.0),
         "hide": (15.0, 400.0), "piano": (25.0, 4200.0), "harp": (25.0, 3600.0), "drum": (15.0, 1000.0), "bell": (25.0, 6000.0),
         "cymbal": (15.0, 8000.0)}
OWN = {"source": choice(KINDS), "name": text, "pitch": number(15.0, 8000.0)}


def check(layer: dict, where: str) -> None:
    source = layer.get("source")
    choice(KINDS)(source, f"{where}.source")
    sung = source == "brass"
    keys(layer, where, {**OWN, **(SECTION if sung else STRUCK_KEYS[source])}, ("source",) + (("soft", "loud") if sung else ()))


def check_written(spec: dict, written: list[Written], where: str) -> None:
    """A line's notes are ones this instrument (a completed `spec`) can play."""
    low, high = REACH[spec["source"]]
    for note in written:
        if note.touch == "roll" and spec["source"] not in ROLLED:
            raise SoundError(where, f"a {spec['source']} cannot roll (t is for {', '.join(ROLLED)})")
        for hz in note.pitches or (spec["pitch"],):
            if not low <= hz <= high:
                raise SoundError(where, f"a note of {hz:.0f} Hz; a {spec['source']} plays {low:.0f} to {high:.0f} Hz")


def complete(layer: dict, name: str) -> dict:
    """The instrument with every key it left out."""
    return {"name": name, "pitch": 110.0, **merge(DEFAULTS[layer["source"]], layer)}
