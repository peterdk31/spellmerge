# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What both sound engines' recipes share: the checks a recipe's keys go through, naming the key and
what is wrong with it, and how a patch or a variant's changes are laid over a layer. Standard library
only (a check runs where there is no numpy: tools/README.md, "Sound").
"""

from __future__ import annotations

import copy
from typing import Any, Callable


class SoundError(ValueError):
    """A recipe that cannot be rendered: `where` is the key's path, `message` what is wrong."""

    def __init__(self, where: str, message: str) -> None:
        super().__init__(f"{where}: {message}" if where else message)
        self.where = where
        self.message = message

    def __reduce__(self) -> tuple:
        return SoundError, (self.where, self.message)  # it comes back whole from another process


# A check is a function (value, where) -> None that raises SoundError.

Check = Callable[[Any, str], None]


def number(lo: float, hi: float, whole: bool = False) -> Check:
    def check(value: Any, where: str) -> None:
        if isinstance(value, bool) or not isinstance(value, (int, float)) or (whole and not isinstance(value, int)):
            raise SoundError(where, f"must be {'a whole number' if whole else 'a number'}, not {value!r}")
        if not lo <= value <= hi:
            raise SoundError(where, f"{value} is out of range ({lo} to {hi})")
    return check


def choice(options: tuple[str, ...]) -> Check:
    def check(value: Any, where: str) -> None:
        if value not in options:
            raise SoundError(where, f"{value!r} is not one of {', '.join(options)}")
    return check


def text(value: Any, where: str) -> None:
    if not isinstance(value, str) or not value.strip():
        raise SoundError(where, "must be words")


def keys(value: Any, where: str, known: dict[str, Check], required: tuple[str, ...] = ()) -> None:
    if not isinstance(value, dict):
        raise SoundError(where, "must be an object")
    for key, item in value.items():
        if key not in known:
            raise SoundError(f"{where}.{key}" if where else key,
                             f"unknown key (known here: {', '.join(sorted(known))})")
        known[key](item, f"{where}.{key}" if where else key)
    for key in required:
        if key not in value:
            raise SoundError(f"{where}.{key}" if where else key, "is missing")


def objects(known: dict[str, Check], required: tuple[str, ...] = ()) -> Check:
    return lambda value, where: keys(value, where, known, required)


def merge(base: dict, top: dict) -> dict:
    """`top`'s keys over `base`'s, objects merged key by key."""
    out = copy.deepcopy(base)
    for key, value in top.items():
        out[key] = merge(out[key], value) if isinstance(value, dict) and isinstance(out.get(key), dict) else copy.deepcopy(value)
    return out


def patches_named(recipe: dict) -> list[str]:
    """The names of the patches the recipe's layers name, in order, once each."""
    found: list[str] = []
    layers = list(recipe.get("layers", [])) if isinstance(recipe.get("layers"), list) else []
    for entry in recipe.get("each", []) if isinstance(recipe.get("each"), list) else []:
        if isinstance(entry, dict) and isinstance(entry.get("add"), list):
            layers += entry["add"]  # a variant's added layers may name patches too
    for layer in layers:
        name = layer.get("patch") if isinstance(layer, dict) else None
        if isinstance(name, str) and name not in found:
            found.append(name)
    return found


def variant_recipe(recipe: dict, variant: int, merged: tuple[str, ...] = ("fx",)) -> dict:
    """Variant `variant`'s (from 1) recipe: the recipe with its `each` entry applied (named layers
    changed or left out, layers added, `seconds` in place of the recipe's and the keys `merged` over
    its), without `each`. A recipe with no `each` is itself."""
    if "each" not in recipe:
        return recipe
    entry = recipe["each"][variant - 1]
    out = {k: copy.deepcopy(v) for k, v in recipe.items() if k != "each"}
    changed = entry.get("layers", {})
    layers = []
    for layer in out["layers"]:
        name = layer.get("name")
        if name in changed:
            if changed[name] is None:
                continue
            layer = merge(layer, changed[name])
        layers.append(layer)
    out["layers"] = layers + copy.deepcopy(entry.get("add", []))
    if "seconds" in entry:
        out["seconds"] = entry["seconds"]
    for key in merged:
        if key in entry:
            out[key] = merge(out.get(key, {}), entry[key])
    return out
