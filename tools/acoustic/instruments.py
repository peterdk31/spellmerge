# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What an instrument of the engine may be told (players.py plays them): its keys and what each is
when it is left out. Standard library only."""

from __future__ import annotations

from typing import Any

from acoustic.materials import MATERIALS
from sound_schema import Check, SoundError, choice, keys, merge, number, text


def _curve_points(value: Any, where: str) -> None:
    if not isinstance(value, list) or len(value) < 2:
        raise SoundError(where, "must be a list of [Hz, dB] points")
    last = 0.0
    for i, point in enumerate(value):
        if not isinstance(point, list) or len(point) != 2:
            raise SoundError(f"{where}[{i}]", "must be [Hz, dB]")
        number(10.0, 20000.0)(point[0], f"{where}[{i}][0]")
        number(-90.0, 30.0)(point[1], f"{where}[{i}][1]")
        if point[0] <= last:
            raise SoundError(f"{where}[{i}]", "its points go up in Hz")
        last = point[0]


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
    "bell": {"ring": number(0.05, 6.0), "hardness": number(0.0, 1.0), "material": choice(tuple(MATERIALS)),
             "loose": number(0.0, 0.1)},
    "cymbal": {"release": number(0.02, 6.0), "loose": number(0.0, 0.1)},
}
SECTION_DEFAULTS = {"players": 6, "detune": 6.0, "loose": 0.022, "glide": 0.07, "attack": 0.16, "release": 0.28, "dip": 0.28,
                    "swell": 0.14, "vibrato": 14.0, "vibrato_rate": 5.4, "vibrato_wait": 0.18, "unsteady": 3.0, "range": 26.0,
                    "slope": 1.0, "reach": 9000.0, "noise": -30.0, "ripple": 5.0, "stretch": 1.0, "width": 0.5}
DEFAULTS: dict[str, dict] = {
    "bowed": SECTION_DEFAULTS, "brass": {**SECTION_DEFAULTS, "vibrato": 3.0, "slope": 0.8, "ripple": 2.0, "dip": 0.5},
    "voice": {**SECTION_DEFAULTS, "vibrato": 32.0, "slope": 1.5, "glide": 0.12, "attack": 0.3, "release": 0.5, "dip": 0.18},
    "piano": {"ring": 1.0, "release": 0.3, "felt": 1.0, "loose": 0.006},
    "harp": {"ring": 1.0, "release": 0.6, "felt": 1.0, "loose": 0.008},
    "drum": {"ring": 1.0, "hardness": 0.3, "bend": 0.06, "knock": 0.5, "shell": 0.12, "drum": "shell", "players": 1,
             "loose": 0.008, "width": 0.5},
    "bell": {"ring": 1.0, "hardness": 0.4, "material": "metal", "loose": 0.006},
    "cymbal": {"release": 1.5, "loose": 0.0},
}
KINDS = tuple(DEFAULTS)
OWN = {"source": choice(KINDS), "name": text, "pitch": number(15.0, 8000.0)}


def check(layer: dict, where: str) -> None:
    source = layer.get("source")
    choice(KINDS)(source, f"{where}.source")
    sung = source in ("bowed", "brass", "voice")
    keys(layer, where, {**OWN, **(SECTION if sung else STRUCK_KEYS[source])}, ("source",) + (("soft", "loud") if sung else ()))


def complete(layer: dict, name: str) -> dict:
    """The instrument with every key it left out."""
    return {"name": name, "pitch": 110.0, **merge(DEFAULTS[layer["source"]], layer)}
