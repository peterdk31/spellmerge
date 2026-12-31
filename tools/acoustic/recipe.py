# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A sound recipe: its keys, checked. Standard library only (render.py plays it).

    {"version": 2, "kind": "sfx", "family": "big", "seconds": 1.2, "variants": 3,
     "vary": {"pitch": 0.04, "time": 0.05, "seed": 7},
     "layers": [{"source": "impact", "weight": 1},
                {"source": "body", "material": "stone", "pitch": 240, "hardness": 0.6, "gain": -6, "send": -4},
                {"source": "strings", "line": "f D2:1", "gain": -10}],
     "room": {"kind": "crypt", "mix": -10}, "master": {"eq": [], "drive": 3, "glue": {"threshold": -2, "ratio": 2}},
     "notes": "..."}

A layer is a source (SOURCES, below, has each one's keys), or an instrument (instruments.py) playing a `line`
(lines.py; a beat is a second). Its `env` is `attack`, `hold` and `decay` (the time to die by 60 dB), or
`points`, [seconds, level] each; its `eq` a list of sections; `send` how much of it the room hears, in
dB off the room's `mix`. A layer at `gain` 0 is as loud as any other at 0 (its loudest twentieth of a
second), so gains are a balance. `each` gives every variant its own changes
(sound_schema.py, `variant_recipe`).
"""

from __future__ import annotations

import copy
from typing import Any

from acoustic import instruments, lines
from acoustic.instruments import points
from acoustic.materials import MATERIALS
from acoustic.rooms import ROOMS
from sound_schema import Check, SoundError, choice, keys, merge, number, objects, text, variant_recipe

VERSION = 2
KINDS = ("sfx", "held", "ui")
UI_SECONDS = 0.3
LAYERS_MOST = 16
FILTERS = ("low", "high", "band", "peak", "low_shelf", "high_shelf")
CHANGED = ("room", "master")  # what a variant's own entry merges over the recipe's, besides its layers


def moving(lo: float, hi: float) -> Check:
    """A number, or {"from", "to", "curve"}: a value that moves over the layer's length."""
    plain = number(lo, hi)
    shape = objects({"from": plain, "to": plain, "curve": choice(("exp", "arch", "fall"))}, ("from",))
    return lambda value, where: shape(value, where) if isinstance(value, dict) else plain(value, where)


def _list(item: Check, most: int, what: str) -> Check:
    def check(value: Any, where: str) -> None:
        if not isinstance(value, list) or len(value) > most:
            raise SoundError(where, f"must be a list of at most {most} {what}")
        for i, one in enumerate(value):
            item(one, f"{where}[{i}]")
    return check


def _moments(value: Any, where: str, level: Check) -> None:
    """[second, level] points, going up in time."""
    if not isinstance(value, list) or not 1 <= len(value) <= 24:
        raise SoundError(where, "must be a list of 1 to 24 [second, level] points")
    last = -1.0
    for i, point in enumerate(value):
        if not isinstance(point, list) or len(point) != 2:
            raise SoundError(f"{where}[{i}]", "must be [second, level]")
        number(0.0, 60.0)(point[0], f"{where}[{i}][0]")
        level(point[1], f"{where}[{i}][1]")
        if point[0] <= last:
            raise SoundError(f"{where}[{i}]", "its points go up in time")
        last = point[0]


def _rate(value: Any, where: str) -> None:
    often = number(0.5, 200.0)
    if isinstance(value, list):
        _moments(value, where, often)
    else:
        often(value, where)


def _point(value: Any, where: str) -> None:
    if not isinstance(value, list) or len(value) != 2:
        raise SoundError(where, "must be [seconds, level]")
    number(0.0, 60.0)(value[0], f"{where}[0]")
    number(0.0, 1.0)(value[1], f"{where}[1]")


EQ = _list(objects({"type": choice(FILTERS), "hz": number(15.0, 20000.0), "gain": number(-40.0, 24.0), "q": number(0.2, 20.0)},
                   ("type", "hz")), 12, "filters")
_env_keys = objects({"attack": number(0.0, 10.0), "hold": number(0.0, 30.0), "decay": number(0.005, 30.0),
                     "points": _list(_point, 24, "points")})


def ENV(value: Any, where: str) -> None:
    """Points, or an attack, a hold and a decay; never both."""
    _env_keys(value, where)
    if "points" in value:
        times = [point[0] for point in value["points"]]
        if len(value) > 1:
            raise SoundError(where, "points say the whole shape: no attack, hold or decay beside them")
        if not times or any(b <= a for a, b in zip(times, times[1:])):
            raise SoundError(f"{where}.points", "must be at least one point, going up in time")
    elif "hold" in value and "decay" not in value:
        raise SoundError(f"{where}.hold", "holds until a decay, and there is none")


RANGE = objects({"from": number(20.0, 16000.0), "to": number(20.0, 16000.0)}, ("from",))
MASTER = {"eq": EQ, "drive": number(0.0, 30.0), "limit": number(3.0, 24.0),
          "glue": objects({"threshold": number(-20.0, 20.0), "ratio": number(1.0, 10.0), "attack": number(0.001, 0.5),
                           "release": number(0.02, 2.0)}, ("threshold", "ratio"))}
ROOM = {"kind": choice(tuple(ROOMS)), "seconds": number(0.05, 8.0), "mix": number(-60.0, 12.0)}

_hz = number(15.0, 16000.0)
_share = number(0.0, 1.0)
KNOBS = {"weight": _share, "sharp": _share, "dry": _share, "size": number(0.25, 4.0)}  # blows.py
LAYER: dict[str, Check] = {"source": lambda v, w: None, "name": text, "gain": number(-60.0, 24.0), "start": number(0.0, 60.0),
                           "length": number(0.01, 60.0), "env": ENV, "eq": EQ, "drive": number(0.0, 30.0),
                           "send": number(-60.0, 24.0)}
WIND = {"rate": number(0.05, 6.0), "last": number(0.1, 12.0), "calm": number(0.1, 1.0)}
SOURCES: dict[str, tuple[dict[str, Check], tuple[str, ...]]] = {
    "body": ({"material": choice(tuple(MATERIALS)), "pitch": _hz, "hardness": _share, "ring": number(0.02, 10.0),
              "modes": number(1, 40, whole=True)}, ("material", "pitch")),
    "skin": ({"pitch": _hz, "hardness": _share, "velocity": _share, "ring": number(0.02, 10.0), "bend": number(0.0, 1.0),
              "knock": number(0.0, 3.0), "shell": number(0.0, 1.0), "drum": choice(("shell", "kettle"))}, ("pitch",)),
    "painted": ({"tone": points(-90.0, 30.0), "fall": points(0.005, 30.0), "attack": number(0.0002, 2.0), "depth": number(0.0, 2.0),
                 "rate": number(0.5, 300.0), "share": _share, "sparse": _share, "lag": number(0.0, 0.5)}, ("tone",)),
    "shock": ({"last": number(0.0005, 0.05), "edge": number(0.00002, 0.005), "rough": _share}, ("last",)),
    "breaks": ({"pitch": RANGE, "count": number(1, 400, whole=True), "over": number(0.002, 30.0), "bunch": number(0.2, 6.0),
                "even": number(0.3, 4.0), "sharp": number(0.0, 3.0)}, ("pitch", "count", "over")),
    "push": ({"from": _hz, "to": _hz, "fall": number(0.002, 2.0), "ring": number(0.02, 10.0), "rough": _share}, ("from", "to")),
    "chatter": ({"pitch": _hz, "rate": objects({"from": number(1.0, 2000.0), "to": number(1.0, 2000.0)}, ("from",)),
                 "bouts": number(0.05, 40.0), "last": number(0.01, 10.0), "uneven": _share, "material": choice(tuple(MATERIALS)),
                 "hardness": _share, "ring": number(0.02, 10.0)}, ("pitch", "rate", "bouts", "last")),
    "crackle": ({"rate": _rate, "snaps": lambda v, w: _moments(v, w, number(0.05, 1.0)), "deep": number(0.5, 3.0)}, ("rate",)),
    "flame": ({"rate": number(0.2, 3.0)}, ()),
    "wind_gaps": ({**WIND, "pitch": number(30.0, 240.0), "sing": _share}, ()),
    "wind_open": (WIND, ()),
    "splash": ({"size": number(0.1, 6.0), "spray": _share}, ()),
    "surge": ({"pitch": number(60.0, 1200.0), "rate": number(0.05, 6.0), "last": number(0.1, 12.0), "spray": _share}, ()),
    "hollow": ({"pitch": number(20.0, 800.0), "rate": number(0.05, 8.0), "last": number(0.05, 12.0), "sink": number(-24.0, 24.0),
                "cold": _share}, ("pitch",)),
    "throat": ({"pitch": moving(15.0, 1200.0), "size": number(0.3, 6.0), "rough": _share, "gape": _share}, ("pitch",)),
    "drip": ({"pitch": number(60.0, 2000.0), "pool": _share}, ("pitch",)),
    "stirring": ({"pitch": number(20.0, 400.0), "rate": number(0.01, 1.0), "last": number(0.5, 12.0), "ring": number(0.02, 4.0),
                  "material": choice(tuple(MATERIALS))}, ("pitch",)),
    "impact": (KNOBS, ()), "shove": (KNOBS, ()), "shot": (KNOBS, ()), "lightning": (KNOBS, ()),
    "swing": ({"speed": number(2.0, 150.0), "thick": number(1.0, 200.0), "last": number(0.03, 3.0), "lean": number(0.1, 0.9),
               "edges": number(1, 6, whole=True), "apart": number(0.001, 0.1), "depth": number(0.0, 2.0)}, ("speed", "thick", "last")),
    "flaps": ({"pitch": _hz, "rate": objects({"from": number(2.0, 120.0), "to": number(2.0, 120.0)}, ("from",)),
               "over": number(0.02, 10.0)}, ("pitch", "rate", "over")),
    "debris": ({"material": choice(tuple(MATERIALS)), "pitch": RANGE, "count": number(1, 400, whole=True),
                "over": number(0.01, 10.0), "bunch": number(0.2, 6.0), "hardness": _share, "ring": number(0.02, 4.0),
                "modes": number(1, 20, whole=True)}, ("material", "pitch", "count")),
    "bounces": ({"material": choice(tuple(MATERIALS)), "pitch": RANGE, "count": number(1, 60, whole=True), "gap": number(0.004, 2.0),
                 "keep": number(0.3, 1.5), "lose": number(-6.0, 24.0), "uneven": number(0.0, 0.5), "hardness": _share,
                 "ring": number(0.02, 4.0), "modes": number(1, 40, whole=True)}, ("material", "pitch", "count", "gap")),  # bounces.py
    "air": ({"pitch": moving(25.0, 12000.0), "focus": number(0.3, 12.0), "gust": number(0.0, 2.0), "rate": number(0.2, 60.0)},
            ("pitch",)),
    "water": ({"pitch": RANGE, "count": number(1, 600, whole=True), "over": number(0.02, 60.0), "bunch": number(0.2, 6.0),
               "wash": number(0.0, 3.0)}, ("pitch", "count")),
    "dragged": ({"pitch": _hz, "speed": objects({"from": number(0.05, 2.0), "to": number(0.05, 2.0)}, ("from",)), "catches": number(1.0, 200.0),
                 "joints": number(0.2, 40.0), "shudder": number(4.0, 120.0), "stroke": number(0.1, 30.0), "begins": number(0.0, 30.0),
                 "pull": number(0.05, 1.0), "straw": _share, "weight": _share}, ("pitch", "speed", "catches")),
    "thrum": ({"pitch": number(30.0, 400.0), "rate": number(4.0, 60.0), "ring": number(0.03, 1.0), "bite": _share}, ("pitch", "rate")),  # forces.py
    "sharp_crack": ({"pitch": RANGE, "last": number(0.0002, 0.05)}, ("pitch",)),  # sharp.py
    "sharp_tap": ({"pitch": _hz, "ring": number(0.02, 1.0)}, ("pitch",)),
    "sharp_rush": ({"path": lambda v, w: _moments(v, w, _hz), "wide": number(0.2, 3.0)}, ("path",)),
    "sharp_disc": ({"pitch": _hz, "ring": number(0.02, 4.0)}, ("pitch",)),
    "sharp_flame": ({"pitch": _hz, "tilt": number(-12.0, 3.0), "rate": number(1.0, 60.0), "licks": number(0.5, 20.0)}, ("pitch",)),
    "sharp_spark": ({"pitch": _hz, "rate": number(0.2, 40.0)}, ()),
    "burn_catch": ({"pitch": _hz, "tilt": number(-12.0, 3.0), "last": number(0.03, 5.0), "sink": number(1.0, 3.0)}, ("pitch",)),  # burning.py
    "burn_breath": ({"pitch": _hz, "tilt": number(-12.0, 3.0), "rate": number(0.2, 6.0), "depth": number(0.0, 15.0), "hiss": number(-24.0, 24.0)},
                    ("pitch",)),
    "burn_pops": ({"pitch": _hz, "ring": number(0.005, 0.2), "rate": number(0.1, 20.0),
                   "snaps": lambda v, w: _moments(v, w, number(0.02, 1.0))}, ("pitch",)),
    "element_arc": ({"pitch": _hz, "rate": objects({"from": number(5.0, 2000.0), "to": number(5.0, 2000.0)}, ("from",)), "bouts": number(0.2, 20.0)},
            ("pitch", "rate")),  # elements.py
    "element_gusts": ({"pitch": _hz, "rate": number(0.1, 10.0), "wide": number(0.2, 2.0)}, ("pitch",)),
    "element_drops": ({"pitch": objects({"from": number(20.0, 16000.0), "to": number(20.0, 16000.0)}, ("from", "to")), "count": number(1, 60, whole=True), "over": number(0.01, 5.0), "rate": number(0.5, 60.0)}, ("pitch",)),
    "element_chime": ({"pitch": number(15.0, 8000.0), "ring": number(0.02, 4.0), "rate": number(0.2, 20.0)}, ("pitch",)),
    "fly_beats": ({"pitch": RANGE, "rate": objects({"from": number(1.0, 80.0), "to": number(1.0, 80.0)}, ("from",)), "wide": number(0.2, 3.0),
                   "last": number(0.05, 2.0), "uneven": number(0.0, 0.6), "lose": number(0.0, 12.0)}, ("pitch", "rate")),  # flying.py
    "fly_snaps": ({"pitch": RANGE, "count": number(1, 24, whole=True), "gap": number(0.002, 0.3), "keep": number(0.3, 1.5), "lose": number(0.0, 24.0),
                   "last": number(0.0002, 0.05), "uneven": number(0.0, 0.5), "steel": _share, "note": _hz}, ("pitch", "count")),
    "fly_hoop": ({"pitch": _hz, "ring": number(0.02, 1.0)}, ("pitch",)),
    "fly_drops": ({"pitch": RANGE, "count": number(1, 40, whole=True), "over": number(0.005, 1.0)}, ("pitch", "count")),
    "chime": ({"pitch": _hz, "ring": number(0.02, 4.0)}, ("pitch",)),  # trinkets.py
    "plop": ({"pitch": _hz, "last": number(0.005, 0.5)}, ("pitch",)),
    "passes": ({"pitch": _hz, "turn": number(0.1, 10.0), "wide": number(0.2, 3.0)}, ("pitch", "turn")),
    "knocks": ({"pitch": _hz, "snaps": lambda v, w: _moments(v, w, number(0.02, 1.0)), "rate": number(0.2, 40.0), "ring": number(0.02, 0.5),
                "edge": number(-40.0, 12.0), "round": number(0.02, 120.0)}, ("pitch",)),  # staged.py
    "creaks": ({"pitch": _hz, "rate": objects({"from": number(2.0, 120.0), "to": number(2.0, 120.0)}, ("from",)), "stroke": number(0.1, 30.0),
                "ring": number(0.02, 0.1), "edge": number(-40.0, 12.0), "round": number(0.02, 120.0)}, ("pitch", "rate")),
    "sweeps": ({"pitch": _hz, "rate": number(0.2, 20.0), "last": number(0.02, 2.0), "wide": number(0.2, 3.0), "round": number(0.02, 120.0)},
               ("pitch", "rate", "last")),
}
# What goes on, by its source: the key that makes it (None: it always does). A held sound needs it, as what comes once
# is over before the loop starts; a one-shot may not have it, as it could wait past the sound's end.
GOES_ON: dict[str, str | None] = {"element_arc": "bouts", "element_drops": "rate", "element_chime": "rate", "element_gusts": None}
SOUND = {"version": number(VERSION, VERSION, whole=True), "kind": choice(KINDS), "family": text, "seconds": number(0.02, 120.0),
         "variants": number(1, 16, whole=True),
         "vary": objects({"pitch": number(0.0, 0.5), "time": number(0.0, 0.5), "seed": number(0, 2 ** 31, whole=True)}),
         "layers": lambda v, w: None, "room": objects(ROOM, ("kind", "mix")), "master": objects(MASTER),
         "gain": number(-24.0, 24.0), "notes": text, "each": lambda v, w: None}
EACH = {"notes": text, "layers": lambda v, w: None, "add": lambda v, w: None, "seconds": number(0.02, 120.0),
        "room": objects(ROOM), "master": objects(MASTER)}


def patched(layer: Any, where: str, patches: dict[str, dict]) -> dict:
    """The layer with its patch, if it names one, under its own keys."""
    if not isinstance(layer, dict):
        raise SoundError(where, "must be an object")
    if "patch" not in layer:
        return layer
    name = layer["patch"]
    if not isinstance(name, str) or name not in patches:
        raise SoundError(f"{where}.patch", f"no patch {name!r} (audio/patches/{name}.patch.json)")
    patch = patches[name]
    keys(patch, f"patch {name}", {"version": number(VERSION, VERSION, whole=True), "layer": lambda v, w: None, "notes": text},
         ("version", "layer", "notes"))
    if not isinstance(patch["layer"], dict) or "patch" in patch["layer"]:
        raise SoundError(f"patch {name}.layer", "must be a layer object that names no patch")
    return merge({"name": name, **patch["layer"]} if patch["layer"].get("source") in instruments.KINDS else patch["layer"],
                 {k: v for k, v in layer.items() if k != "patch"})


def check_layer(layer: Any, where: str, patches: dict[str, dict]) -> dict:
    layer = patched(layer, where, patches)
    source = layer.get("source")
    choice((*SOURCES, *instruments.KINDS))(source, f"{where}.source")
    if source not in instruments.KINDS:
        own, needed = SOURCES[source]
        keys(layer, where, {**LAYER, **own}, ("source", *needed))
        return layer
    placed = {k: v for k, v in layer.items() if k in LAYER and k not in ("source", "name")}
    keys(placed, where, LAYER)
    line = layer.get("line")
    if not isinstance(line, str):
        raise SoundError(f"{where}.line", "an instrument plays a line (lines.py)")
    written, _ = lines.parse(line, 1.0, f"{where}.line")
    if not written:
        raise SoundError(f"{where}.line", "plays no note")
    played = {k: v for k, v in layer.items() if k not in placed and k != "line"}
    instruments.check(played, where)
    whole = instruments.complete(played, source)
    instruments.check_written(whole, written, f"{where}.line")
    return {**whole, **placed, "line": line}


def validate(recipe: Any, patches: dict[str, dict]) -> dict:
    """The recipe checked, its patches merged in. Raises SoundError."""
    keys(recipe, "", SOUND, ("version", "kind", "family", "seconds", "layers", "notes"))
    layers = recipe["layers"]
    if not isinstance(layers, list) or not 1 <= len(layers) <= LAYERS_MOST:
        raise SoundError("layers", f"must be a list of 1 to {LAYERS_MOST} layers")
    out = copy.deepcopy(recipe)
    out["layers"] = [check_layer(layer, f"layers[{i}]", patches) for i, layer in enumerate(layers)]
    kind = recipe["kind"]
    if kind == "held" and (recipe.get("variants", 1) != 1 or recipe.get("vary") or "each" in recipe):
        raise SoundError("variants", "a held sound has one variant (a loop that changes file mid-loop clicks)")
    if kind == "ui" and recipe["seconds"] * (1.0 + recipe.get("vary", {}).get("time", 0.0)) > UI_SECONDS:
        raise SoundError("seconds", f"a ui sound is under {UI_SECONDS} s, its longest variant too")
    for i, layer in enumerate(out["layers"]):
        if layer.get("start", 0.0) >= recipe["seconds"]:
            raise SoundError(f"layers[{i}].start", "starts after the sound ends")
        if kind == "held" and (off := [key for key in ("start", "length", "env") if key in layer]):
            raise SoundError(f"layers[{i}].{off[0]}", "a held sound's layers go on all the way round: they have no start, length or env")
        if kind == "held" and (timed := [key for key in ("rate", "snaps") if isinstance(layer.get(key), list)]):
            raise SoundError(f"layers[{i}].{timed[0]}", "a held sound goes round and round: nothing in it comes at a second of its own")
        if kind == "held" and len(layer.get("path", [])) > 1:
            raise SoundError(f"layers[{i}].path", "a held sound goes round and round: its air keeps one colour")
        if kind == "held" and layer["source"] == "sharp_spark" and "rate" not in layer:
            raise SoundError(f"layers[{i}].rate", "a held sound's sparks come some a second: one alone is over before the loop starts")
        if layer["source"] in GOES_ON:
            key = GOES_ON[layer["source"]]
            if (kind == "held") != (key is None or key in layer):
                raise SoundError(f"layers[{i}].{key or 'source'}", f"{layer['source']} goes on" + (f" with `{key}`" if key else "")
                                 + ": that is for a held sound, and a held sound's must")
            if layer["source"] == "element_drops" and (kind == "held") == ("count" in layer):
                raise SoundError(f"layers[{i}].count", "drops are a `count` of them in a one-shot, a `rate` in a held sound")
        if kind == "held" and layer["source"] == "fly_beats" and ("to" in layer["rate"] or layer.get("lose")):
            raise SoundError(f"layers[{i}].rate", "a held sound goes round and round: its beats keep one rate and lose nothing")
        if kind == "held" and layer["source"] in ("fly_snaps", "fly_hoop", "fly_drops"):
            raise SoundError(f"layers[{i}].source", "a held sound goes round and round: what comes once is over before the loop starts")
        if layer["source"] == "knocks" and ("snaps" in layer) == ("rate" in layer):
            raise SoundError(f"layers[{i}].rate", "knocks come at their snaps, or some a second: one of the two")
        if kind == "held" and layer["source"] == "creaks" and "stroke" not in layer:
            raise SoundError(f"layers[{i}].stroke", "a held sound's groans come round: say how long one is")
        if layer["source"] in ("knocks", "creaks", "sweeps") and layer.get("round") != (recipe["seconds"] if kind == "held" else None):
            raise SoundError(f"layers[{i}].round", "a held sound's row comes round with it: its round is the sound's seconds; any other sound has none")
        if "snaps" in layer and layer.get("start", 0.0) + layer["snaps"][-1][0] >= recipe["seconds"]:
            raise SoundError(f"layers[{i}].snaps", "its last one is after the sound ends")
        if "line" in layer:
            last = max(note.beat for note in lines.parse(layer["line"], 1.0, "")[0])
            if layer.get("start", 0.0) + last >= recipe["seconds"]:
                raise SoundError(f"layers[{i}].line", f"its last note is at {last:g} s, after the sound ends")
    if "each" in recipe:
        out["each"] = _check_each(recipe, out, patches)
    return out


def _check_each(recipe: dict, out: dict, patches: dict[str, dict]) -> list[dict]:
    each = recipe["each"]
    if not isinstance(each, list) or not 1 <= len(each) <= 16 or recipe.get("variants") != len(each):
        raise SoundError("each", "must be a list, one entry a variant, and variants say how many")
    named = [layer["name"] for layer in recipe["layers"] if "name" in layer]
    every = [layer["name"] for layer in out["layers"] if "name" in layer]  # an unnamed instrument has its source's or patch's
    if len(every) != len(set(every)):
        raise SoundError("layers", "two layers have one name (an instrument left unnamed has its source's or its patch's)")
    checked = []
    for i, entry in enumerate(each):
        where = f"each[{i}]"
        keys(entry, where, EACH, ("notes",))
        changes, added = entry.get("layers", {}), entry.get("add", [])
        if not isinstance(changes, dict) or not isinstance(added, list):
            raise SoundError(where, "its layers is an object of changes by name, its add a list of layers")
        for name, change in changes.items():
            if name not in named:
                raise SoundError(f"{where}.layers.{name}", "no layer has this name")
            if change is not None and (not isinstance(change, dict) or "patch" in change):
                raise SoundError(f"{where}.layers.{name}", "must be an object of changes (no patch), or null to leave it out")
        entry = {**entry, "add": [check_layer(layer, f"{where}.add[{k}]", patches) for k, layer in enumerate(added)]}
        checked.append(entry)
        whole = variant({**recipe, "each": each}, i + 1)
        try:
            validate(whole, patches)
        except SoundError as error:
            raise SoundError(f"{where} as a whole: {error.where}", error.message) from error
    return checked


def variant(recipe: dict, index: int) -> dict:
    """Variant `index`'s (from 1) recipe, its own changes applied."""
    return variant_recipe(recipe, index, CHANGED)
