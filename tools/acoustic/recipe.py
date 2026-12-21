# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A version 2 sound recipe: its keys, checked. Standard library only (render.py plays it).

    {"version": 2, "kind": "sfx", "family": "big", "seconds": 1.2, "variants": 3,
     "vary": {"pitch": 0.04, "time": 0.05, "seed": 7},
     "layers": [{"patch": "blow_deep"},
                {"source": "body", "material": "stone", "pitch": 240, "hardness": 0.6, "gain": -6, "send": -4},
                {"source": "bowed", "patch": "cellos", "line": "f D2:1", "gain": -10}],
     "room": {"kind": "crypt", "mix": -10}, "master": {"eq": [], "drive": 3, "glue": {"threshold": -2, "ratio": 2}},
     "notes": "..."}

A layer is a source of struck.py or weather.py, or an instrument (instruments.py) playing a `line`
(lines.py; a beat is a second). Its `env` is `attack`, `hold` and `decay` (the time to die by 60 dB), or
`points`, [seconds, level] each; its `eq` a list of sections; `send` how much of it the room hears, in
dB off the room's `mix`. A layer at `gain` 0 is as loud as any other at 0 (its loudest twentieth of a
second), so gains are a balance. `each` gives every variant its own changes, as in version 1.
"""

from __future__ import annotations

import copy
from typing import Any

from acoustic import instruments, lines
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


def _point(value: Any, where: str) -> None:
    if not isinstance(value, list) or len(value) != 2:
        raise SoundError(where, "must be [seconds, level]")
    number(0.0, 60.0)(value[0], f"{where}[0]")
    number(0.0, 1.0)(value[1], f"{where}[1]")


EQ = _list(objects({"type": choice(FILTERS), "hz": number(15.0, 20000.0), "gain": number(-40.0, 24.0), "q": number(0.2, 20.0)},
                   ("type", "hz")), 12, "filters")
ENV = objects({"attack": number(0.0, 10.0), "hold": number(0.0, 30.0), "decay": number(0.005, 30.0),
               "points": _list(_point, 24, "points")})
RANGE = objects({"from": number(20.0, 16000.0), "to": number(20.0, 16000.0)}, ("from",))
MASTER = {"eq": EQ, "drive": number(0.0, 30.0), "limit": number(3.0, 24.0),
          "glue": objects({"threshold": number(-20.0, 20.0), "ratio": number(1.0, 10.0), "attack": number(0.001, 0.5),
                           "release": number(0.02, 2.0)}, ("threshold", "ratio"))}
ROOM = {"kind": choice(tuple(ROOMS)), "seconds": number(0.05, 8.0), "mix": number(-60.0, 12.0)}

_hz = number(15.0, 16000.0)
_share = number(0.0, 1.0)
LAYER: dict[str, Check] = {"source": lambda v, w: None, "name": text, "gain": number(-60.0, 24.0), "start": number(0.0, 60.0),
                           "length": number(0.01, 60.0), "env": ENV, "eq": EQ, "drive": number(0.0, 30.0),
                           "send": number(-60.0, 24.0)}
SOURCES: dict[str, tuple[dict[str, Check], tuple[str, ...]]] = {
    "body": ({"material": choice(tuple(MATERIALS)), "pitch": _hz, "hardness": _share, "ring": number(0.02, 10.0),
              "modes": number(1, 40, whole=True)}, ("material", "pitch")),
    "skin": ({"pitch": _hz, "hardness": _share, "velocity": _share, "ring": number(0.02, 10.0), "bend": number(0.0, 1.0),
              "knock": number(0.0, 3.0), "shell": number(0.0, 1.0), "drum": choice(("shell", "kettle"))}, ("pitch",)),
    "thump": ({"from": _hz, "to": _hz, "fall": number(0.005, 2.0), "ring": number(0.02, 10.0), "rough": number(0.0, 3.0),
               "soften": number(0.0005, 0.5)}, ("from", "to")),
    "debris": ({"material": choice(tuple(MATERIALS)), "pitch": RANGE, "count": number(1, 400, whole=True),
                "over": number(0.01, 10.0), "bunch": number(0.2, 6.0), "hardness": _share, "ring": number(0.02, 4.0),
                "modes": number(1, 20, whole=True)}, ("material", "pitch", "count")),
    "air": ({"pitch": moving(25.0, 12000.0), "focus": number(0.3, 12.0), "gust": number(0.0, 2.0), "rate": number(0.2, 60.0)},
            ("pitch",)),
    "fire": ({"pitch": moving(30.0, 4000.0), "rate": number(0.5, 60.0), "crackle": number(0.0, 3.0), "cracks": number(0.0, 200.0),
              "crack_pitch": number(100.0, 6000.0)}, ()),
    "water": ({"pitch": RANGE, "count": number(1, 600, whole=True), "over": number(0.02, 60.0), "bunch": number(0.2, 6.0),
               "wash": number(0.0, 3.0)}, ("pitch", "count")),
    "sparks": ({"pitch": moving(40.0, 6000.0), "rate": moving(4.0, 600.0), "fits": number(0.0, 60.0), "uneven": number(0.0, 1.0),
                "hum": number(0.0, 3.0)}, ("pitch",)),
    "thunder": ({"distance": number(2.0, 3000.0), "channel": number(20.0, 6000.0), "pieces": number(20, 2000, whole=True),
                 "crooked": number(0.0, 6.0), "pitch": number(15.0, 1000.0), "fade": number(0.0, 3.0)}, ()),
}
SOUND = {"version": number(VERSION, VERSION, whole=True), "kind": choice(KINDS), "family": text, "seconds": number(0.02, 120.0),
         "variants": number(1, 16, whole=True),
         "vary": objects({"pitch": number(0.0, 0.5), "time": number(0.0, 0.5), "seed": number(0, 2 ** 31, whole=True)}),
         "layers": lambda v, w: None, "room": objects(ROOM, ("kind", "mix")), "master": objects(MASTER),
         "gain": number(-24.0, 24.0), "top": number(-60.0, 0.0), "notes": text, "each": lambda v, w: None}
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
    if patch.get("version") != VERSION:
        raise SoundError(f"{where}.patch", f"{name} is the old engine's patch; a version {VERSION} recipe takes version {VERSION} ones")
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
    return {**instruments.complete(played, source), **placed, "line": line}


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
    if "each" in recipe:
        out["each"] = _check_each(recipe, out, patches)
    return out


def _check_each(recipe: dict, out: dict, patches: dict[str, dict]) -> list[dict]:
    each = recipe["each"]
    if not isinstance(each, list) or not 1 <= len(each) <= 16 or recipe.get("variants") != len(each):
        raise SoundError("each", "must be a list, one entry a variant, and variants say how many")
    named = [layer["name"] for layer in recipe["layers"] if "name" in layer]
    if len(named) != len(set(named)):
        raise SoundError("layers", "two layers have one name")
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
