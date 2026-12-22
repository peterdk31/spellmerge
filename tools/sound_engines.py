# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The two sound engines behind one face, so tools/sound.py bakes and checks either the same way.

A recipe's or score's `version` picks its engine (`of`): 1 is the first synth (sound_synth.py,
sound_score.py: standard library, mono lists of floats), 2 the physical one (acoustic/: numpy arrays,
music in stereo). Checking either needs only the standard library; numpy is asked for when a version
2 recipe is rendered. Rendered samples are handled by `buffers(samples)`, whichever engine made them.

When the last version 1 recipe has moved, version 1 goes: `First`, `Lists`, sound_synth.py,
sound_score.py, their tests and the version 1 patches (tools/README.md, "Sound", "Moving off version 1").
"""

from __future__ import annotations

import struct
from typing import Any, Sequence

import acoustic
import acoustic.pieces
import acoustic.recipe
import acoustic.score
import sound_meter
import sound_score
import sound_synth
from sound_schema import patches_named  # noqa: F401  (a recipe names its patches one way in both engines)
from sound_synth import RATE


class EngineError(RuntimeError):
    """An engine that cannot run here, and what to install."""


class First:
    """Version 1."""
    version = 1

    @property
    def tool(self) -> str:
        return f"tools/sound.py (procedural synthesis, generator {sound_synth.GENERATOR})"

    def sound_stamp(self, data: Any, patches: dict[str, dict]) -> dict:
        """What the hash of a recipe has of the engine: here, its version."""
        return {"generator": sound_synth.GENERATOR}

    def score_stamp(self, data: Any, patches: dict[str, dict]) -> dict:
        return {"generator": sound_synth.GENERATOR, "sequencer": sound_score.VERSION}

    def validate_sound(self, data: Any, patches: dict[str, dict]) -> dict:
        return sound_synth.validate(data, patches)

    def validate_score(self, data: Any, patches: dict[str, dict]) -> dict:
        return sound_score.validate(data, patches)

    def score_patches(self, data: dict) -> list[str]:
        return sound_score.patches_named(data)

    def sound(self, data: dict, variant: int) -> list[float]:
        return sound_synth.render(data, variant)

    def music(self, data: dict) -> dict[str, list[float]]:
        return sound_score.render(data)


class Second:
    """Version 2."""
    version = 2
    tool = f"tools/sound.py (physical modelling synthesis, engine {acoustic.ENGINE})"

    def sound_stamp(self, data: Any, patches: dict[str, dict]) -> dict:
        """The engine's version and a stamp of the pieces of it this recipe, once checked, is played by."""
        return {"engine": acoustic.ENGINE, "pieces": acoustic.pieces.engine().stamp(acoustic.pieces.SOUND, self.validate_sound(data, patches))}

    def score_stamp(self, data: Any, patches: dict[str, dict]) -> dict:
        return {"engine": acoustic.ENGINE, "pieces": acoustic.pieces.engine().stamp(acoustic.pieces.MUSIC, self.validate_score(data, patches))}

    def validate_sound(self, data: Any, patches: dict[str, dict]) -> dict:
        return acoustic.recipe.validate(data, patches)

    def validate_score(self, data: Any, patches: dict[str, dict]) -> dict:
        return acoustic.score.validate(data, patches)

    def score_patches(self, data: dict) -> list[str]:
        return acoustic.score.patches_named(data)

    def sound(self, data: dict, variant: int) -> Any:
        return self._render().sound(data, variant)

    def music(self, data: dict) -> dict[str, Any]:
        return self._render().music(data)

    @staticmethod
    def _render() -> Any:
        try:
            import acoustic.render
        except ImportError as error:
            raise EngineError(f"numpy is not installed ({error}): baking a version 2 recipe needs it "
                              "(pip install numpy, or apt install python3-numpy)") from error
        return acoustic.render


FIRST, SECOND = First(), Second()


def of(data: Any) -> First | Second:
    """The engine a recipe, score or patch is for. One with no version, or one that is no engine's,
    goes to the first, whose check says what is wrong with it."""
    return SECOND if isinstance(data, dict) and data.get("version") == acoustic.recipe.VERSION else FIRST


# --- Rendered samples --------------------------------------------------------------------------

class Lists:
    """The first engine's samples: a list of floats, mono."""

    channels = staticmethod(lambda x: 1)
    momentary_max = staticmethod(lambda x: sound_meter.momentary_max(x, RATE))
    integrated = staticmethod(lambda x: sound_meter.integrated(x, RATE))
    true_peak = staticmethod(lambda x: sound_meter.true_peak(x))
    above = staticmethod(lambda x, hz: sound_meter.above(x, RATE, hz))
    mixed = staticmethod(sound_score.mixed)

    @staticmethod
    def round(x: Sequence[float], times: int) -> list[float]:
        return list(x) * times

    @staticmethod
    def scaled(x: Sequence[float], by: float) -> list[float]:
        return [v * by for v in x]

    @staticmethod
    def edges(x: Sequence[float]) -> float:
        return max(abs(x[0]), abs(x[-1]))

    @staticmethod
    def pcm16(x: Sequence[float]) -> bytes:
        return b"".join(struct.pack("<h", max(-32767, min(32767, round(v * 32767)))) for v in x)

    @staticmethod
    def mono(x: Sequence[float]) -> list[float]:
        return list(x)


class Arrays:
    """The second engine's: a numpy array, mono `(n,)` or stereo `(n, 2)`."""

    def __init__(self) -> None:
        import numpy
        from acoustic import meter
        self._np = numpy
        self.momentary_max, self.integrated, self.true_peak = meter.momentary_max, meter.integrated, meter.true_peak
        self._above = meter.above

    def channels(self, x: Any) -> int:
        return 1 if x.ndim == 1 else x.shape[1]

    def above(self, x: Any, hz: float) -> Any:
        return self._above(x, RATE, hz)

    def mixed(self, layers: list) -> Any:
        return sum(layers[1:], layers[0])

    def round(self, x: Any, times: int) -> Any:
        return self._np.concatenate([x] * times)

    def scaled(self, x: Any, by: float) -> Any:
        return x * by

    def edges(self, x: Any) -> float:
        return float(max(abs(x[0]).max(), abs(x[-1]).max()))

    def pcm16(self, x: Any) -> bytes:
        return self._np.clip(self._np.rint(x * 32767.0), -32767, 32767).astype("<i2").tobytes()

    def mono(self, x: Any) -> list[float]:
        return (x if x.ndim == 1 else x.mean(axis=1)).tolist()


_arrays: list[Arrays] = []


def buffers(x: Any) -> type[Lists] | Arrays:
    """What handles these samples: lists for the first engine's, arrays for the second's."""
    if isinstance(x, (list, tuple)):
        return Lists
    if not _arrays:
        _arrays.append(Arrays())
    return _arrays[0]

