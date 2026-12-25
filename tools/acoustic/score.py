# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A version 2 music score: its keys, checked, and its notes in time. Standard library only
(render.py plays it).

    {"version": 2, "tempo": 60, "beats": 4, "breath": 0.04, "phrase": 4,
     "instruments": {"cellos": {"patch": "cellos", "gain": -2, "pan": 0.3, "send": 0}},
     "sections": {"opening": {"bars": 8, "tempo": 58, "parts": {"cellos": "p D3:4 F3:2 E3:2 ..."}}},
     "form": ["opening", "opening"],
     "layers": [{"id": "crypt_halls", "instruments": ["cellos"], "notes": "..."}],
     "room": {"kind": "hall", "mix": -6}, "master": {}, "ride": [[0, 0], [8, 3]], "gain": 0, "notes": "..."}

A section is as many bars as it says, and every line in it (lines.py) lasts exactly that. A part is a
line, or a list of lines played at once. The form plays the sections in order and comes round: every layer
is that long to the sample, and what rings past the end is heard at the start. A layer is some of the
instruments, so the layers of a stacked track (MusicTrack) are parts of one piece. Every instrument is as
loud as any other before its `gain` (its loudest half second); `ride` is the level through the piece,
[bar, dB] points that go round with it.
"""

from __future__ import annotations

import copy
import re
from typing import Any

from acoustic import instruments, lines
from acoustic.lines import Clock, Note
from acoustic.recipe import EQ, MASTER, ROOM, VERSION, patched
from sound_schema import SoundError, keys, number, objects, text

LAYERS_MOST = 4  # MusicTrack.LAYERS_MOST (core/base/music_track.gd; test_acoustic.py holds them together)
SECONDS_MOST = 240.0
RATE = 44100
ID = re.compile(r"^[a-z][a-z0-9_]*$")
PLACED = {"gain": number(-60.0, 24.0), "pan": number(-1.0, 1.0), "send": number(-60.0, 24.0), "eq": EQ, "drive": number(0.0, 24.0)}


def _id(value: Any, where: str) -> None:
    if not isinstance(value, str) or not ID.match(value):
        raise SoundError(where, f"{value!r} is not a name (lower case, digits and _)")


def _names(value: Any, where: str) -> None:
    if not isinstance(value, list) or not value or not all(isinstance(v, str) for v in value):
        raise SoundError(where, "must be a list of names")


SECTION = {"bars": number(1, 64, whole=True), "tempo": number(30.0, 220.0), "parts": lambda v, w: None, "notes": text}
LAYER = {"id": _id, "instruments": _names, "gain": number(-24.0, 12.0), "notes": text}
SCORE = {"version": number(VERSION, VERSION, whole=True), "tempo": number(30.0, 220.0), "beats": number(1, 12, whole=True),
         "breath": number(0.0, 0.3), "phrase": number(1, 16, whole=True), "key": text, "instruments": lambda v, w: None,
         "sections": lambda v, w: None, "form": _names, "layers": lambda v, w: None, "room": objects(ROOM, ("kind", "mix")),
         "master": objects(MASTER), "gain": number(-24.0, 24.0), "ride": lambda v, w: None, "notes": text}


def patches_named(score: dict) -> list[str]:
    """The patches the score's instruments name, in order, once each."""
    found = score.get("instruments")
    named = [i.get("patch") for i in found.values() if isinstance(i, dict)] if isinstance(found, dict) else []
    return list(dict.fromkeys(n for n in named if isinstance(n, str)))


def validate(score: Any, patches: dict[str, dict]) -> dict:
    """The score checked, its patches merged in and its lines read. Raises SoundError."""
    keys(score, "", SCORE, ("version", "tempo", "beats", "instruments", "sections", "form", "layers", "notes"))
    out = copy.deepcopy(score)
    for key in ("instruments", "sections"):
        if not isinstance(score[key], dict) or not score[key]:
            raise SoundError(key, "must be an object of at least one")
    for name, value in score["instruments"].items():
        where = f"instruments.{name}"
        _id(name, where)
        whole = patched(value, where, patches)
        placed = {k: v for k, v in whole.items() if k in PLACED}
        keys(placed, where, PLACED)
        spec = {k: v for k, v in whole.items() if k not in PLACED}
        instruments.check(spec, where)
        out["instruments"][name] = {**instruments.complete(spec, name), **placed}
    for name, section in score["sections"].items():
        where = f"sections.{name}"
        keys(section, where, SECTION, ("bars", "parts"))
        if not isinstance(section["parts"], dict):
            raise SoundError(f"{where}.parts", "must be an object: an instrument's name to its line")
        want = section["bars"] * score["beats"]
        read: dict[str, list[list[lines.Written]]] = {}
        for inst, part in section["parts"].items():
            at = f"{where}.parts.{inst}"
            if inst not in out["instruments"]:
                raise SoundError(at, f"no instrument {inst!r} ({', '.join(out['instruments'])})")
            read[inst] = []
            for line in part if isinstance(part, list) else [part]:
                if not isinstance(line, str):
                    raise SoundError(at, "must be a line, or a list of lines")
                written, beats = lines.parse(line, score["beats"], at)
                if abs(beats - want) > 1e-6:
                    raise SoundError(at, f"lasts {beats:g} beats; the section is {want:g} ({section['bars']} bars of {score['beats']})")
                instruments.check_written(out["instruments"][inst], written, at)
                read[inst] += lines.voices(written)
        out["sections"][name] = {**section, "parts": read}
    for i, name in enumerate(score["form"]):
        if name not in out["sections"]:
            raise SoundError(f"form[{i}]", f"no section {name!r}")
    if clock(out).seconds > SECONDS_MOST:
        raise SoundError("form", f"lasts {clock(out).seconds:.0f} s, more than {SECONDS_MOST:.0f}")
    if "ride" in score:
        _check_ride(score["ride"], clock(out).beats / score["beats"])
    layers = score["layers"]
    if not isinstance(layers, list) or not 1 <= len(layers) <= LAYERS_MOST:
        raise SoundError("layers", f"must be a list of 1 to {LAYERS_MOST} layers")
    ids: list[str] = []
    for i, layer in enumerate(layers):
        keys(layer, f"layers[{i}]", LAYER, ("id", "instruments"))
        if layer["id"] in ids:
            raise SoundError(f"layers[{i}].id", f"{layer['id']} is another layer's id too")
        ids.append(layer["id"])
        for name in layer["instruments"]:
            if name not in out["instruments"]:
                raise SoundError(f"layers[{i}].instruments", f"no instrument {name!r}")
            if not played(out, name):
                raise SoundError(f"layers[{i}].instruments", f"{name} plays no note")
    heard = {name for layer in layers for name in layer["instruments"]}
    for name in out["instruments"]:
        if name not in heard:
            raise SoundError(f"instruments.{name}", "is in no layer, so it is never heard")
    return out


def _check_ride(ride: Any, bars: float) -> None:
    if not isinstance(ride, list) or not ride:
        raise SoundError("ride", "must be a list of [bar, dB] points")
    last = -1.0
    for i, point in enumerate(ride):
        if not isinstance(point, list) or len(point) != 2:
            raise SoundError(f"ride[{i}]", "must be [bar, dB]")
        number(0.0, bars)(point[0], f"ride[{i}][0]")
        number(-24.0, 24.0)(point[1], f"ride[{i}][1]")
        if point[0] <= last:
            raise SoundError(f"ride[{i}]", "its points go up in bars")
        last = point[0]


def clock(score: dict) -> Clock:
    """The time of the whole form."""
    beats = score["beats"]
    return Clock([(score["sections"][s]["bars"] * beats, score["sections"][s].get("tempo", score["tempo"])) for s in score["form"]],
                 score.get("breath", 0.0), score.get("phrase", 4) * beats)


def loop_samples(score: dict) -> int:
    return round(clock(score).seconds * RATE)


def played(score: dict, instrument: str) -> list[list[Note]]:
    """The instrument's lines through the whole form: a list of notes a voice (a section's second
    line goes on from the last section's second line)."""
    time, spec = clock(score), score["instruments"][instrument]
    out: list[list[Note]] = []
    beat = 0.0
    for name in score["form"]:
        section = score["sections"][name]
        for v, voice in enumerate(section["parts"].get(instrument, [])):
            if v == len(out):
                out.append([])
            out[v] += lines.timed(voice, time, spec["pitch"], beat)
        beat += section["bars"] * score["beats"]
    return [voice for voice in out if voice]
