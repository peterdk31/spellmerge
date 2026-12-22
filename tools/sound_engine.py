# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The sound engine (acoustic/) as tools/sound.py uses it: what checks a recipe or a score, what of the
engine its hash has, and what renders it. All but rendering needs only the standard library, so numpy is
asked for when something is rendered (`sound`, `music`) or its samples are handled
(`samples`, `meter`, `analyse`).
"""

from __future__ import annotations

import importlib
from types import ModuleType
from typing import Any

import acoustic
import acoustic.pieces
import acoustic.recipe
import acoustic.score
from acoustic.score import RATE  # noqa: F401  (samples a second, of everything the engine makes)

TOOL = f"tools/sound.py (physical modelling synthesis, engine {acoustic.ENGINE})"  # what a manifest entry names

validate_sound = acoustic.recipe.validate
validate_score = acoustic.score.validate
score_patches = acoustic.score.patches_named


class EngineError(RuntimeError):
    """The engine cannot run here, and what to install."""


def sound_stamp(data: Any, patches: dict[str, dict]) -> dict:
    """What a recipe's hash has of the engine: its version and a stamp of the pieces of it this recipe,
    once checked, is played by."""
    return _stamp(acoustic.pieces.SOUND, validate_sound(data, patches))


def score_stamp(data: Any, patches: dict[str, dict]) -> dict:
    """The same for a score."""
    return _stamp(acoustic.pieces.MUSIC, validate_score(data, patches))


def sound(data: dict, variant: int) -> Any:
    """Variant `variant` (from 1) of a checked recipe."""
    return _with_numpy("acoustic.render").sound(data, variant)


def music(data: dict) -> dict[str, Any]:
    """Every layer of a checked score, by its id."""
    return _with_numpy("acoustic.render").music(data)


def samples() -> ModuleType:
    """What handles rendered samples."""
    return _with_numpy("acoustic.samples")


def meter() -> ModuleType:
    """What says how loud they are."""
    return _with_numpy("acoustic.meter")


def analyse() -> ModuleType:
    """What a baked file measures like."""
    return _with_numpy("acoustic.analyse")


def _stamp(roots: tuple, checked: dict) -> dict:
    return {"engine": acoustic.ENGINE, "pieces": acoustic.pieces.engine().stamp(roots, checked)}


def _with_numpy(module: str) -> ModuleType:
    try:
        return importlib.import_module(module)
    except ImportError as error:
        raise EngineError(f"cannot load {module} ({error}): rendering and measuring sound need numpy "
                          "(pip install numpy, or apt install python3-numpy)") from error
