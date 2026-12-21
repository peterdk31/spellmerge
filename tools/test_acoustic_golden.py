# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The physical engine's golden fingerprints (tools/acoustic/):  python3 -m unittest discover -s tools

`ENGINE` (tools/acoustic/__init__.py) is raised by hand when a change to the engine changes what a
recipe sounds like, and the hash test then names every sound to rebake. As test_sound_golden.py does
for the first engine, this makes that hard to forget: a reference recipe for each source and
instrument, a loop and a small score are rendered and compared with the fingerprints kept here (the
RMS of each twentieth of their length).

Rendering needs numpy, which CI does not have. So the sources the fingerprints were made with are kept
too, as a hash: a change to the engine that nobody rendered fails everywhere. After any change there:

    python3 tools/test_acoustic_golden.py --write   # says which fingerprints moved, and writes them here

Fingerprints that moved mean the sounds did: raise ENGINE and rebake what `sound.py check` names.
"""

import hashlib
import importlib.util
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import acoustic  # noqa: E402
import acoustic.recipe  # noqa: E402
import acoustic.score  # noqa: E402

HAS_NUMPY = importlib.util.find_spec("numpy") is not None
# What makes the sound; the analysis (analyse.py) does not.
ENGINE_FILES = ("dsp", "instruments", "lines", "materials", "meter", "players", "recipe", "render", "rooms", "score", "space",
                "struck", "weather")
PARTS = 20
NEAR = 0.002  # another numpy or processor rounds otherwise in the last digits

FLAT = [[40, 0], [400, 0], [2000, -12], [9000, -40]]
SUNG = {"players": 2, "soft": FLAT, "loud": FLAT, "line": "p D3:0.2 < F3+A3:0.2 f"}


def one(layer: dict, **more: object) -> dict:
    return {"version": 2, "kind": "sfx", "family": "combat", "seconds": 0.4, "layers": [layer], "notes": "a reference", **more}


# One reference a source and an instrument, and one with everything a mix can do.
SOUNDS = {
    "body": one({"source": "body", "material": "iron", "pitch": 300}),
    "skin": one({"source": "skin", "pitch": 90}),
    "thump": one({"source": "thump", "from": 160, "to": 60, "rough": 0.5}),
    "debris": one({"source": "debris", "material": "stone", "pitch": {"from": 300, "to": 1200}, "count": 12, "over": 0.2}),
    "air": one({"source": "air", "pitch": {"from": 300, "to": 900}, "gust": 0.5}),
    "fire": one({"source": "fire", "cracks": 20}),
    "water": one({"source": "water", "pitch": {"from": 200, "to": 800}, "count": 20}),
    "sparks": one({"source": "sparks", "pitch": 400}),
    "thunder": one({"source": "thunder", "distance": 60}),
    "bowed": one({"source": "bowed", **SUNG}),
    "brass": one({"source": "brass", **SUNG}),
    "voice": one({"source": "voice", **SUNG}),
    "piano": one({"source": "piano", "line": "D2+A2:0.2 F3:0.2"}),
    "harp": one({"source": "harp", "line": "D3:0.2 F3:0.2"}),
    "drum": one({"source": "drum", "pitch": 80, "line": "x:0.2 x:0.2a"}),
    "bell": one({"source": "bell", "line": "D4:0.4"}),
    "cymbal": one({"source": "cymbal", "line": "p < x:0.4 f"}),
    "mixed": one({"source": "thump", "from": 160, "to": 60, "env": {"attack": 0.01, "decay": 0.3}, "drive": 6,
                  "eq": [{"type": "peak", "hz": 200, "gain": 6}]},
                 vary={"pitch": 0.1, "time": 0.1, "seed": 3}, room={"kind": "crypt", "mix": -4},
                 master={"glue": {"threshold": -3, "ratio": 3}, "drive": 3, "limit": 8}),
    "held": one({"source": "air", "pitch": 300}, kind="held", family="held"),
}
SCORE = {"version": 2, "tempo": 120, "beats": 2, "breath": 0.04, "phrase": 2, "notes": "a reference",
         "instruments": {"low": {"source": "bowed", "players": 2, "soft": FLAT, "loud": FLAT, "pan": 0.4},
                         "keys": {"source": "piano", "pan": -0.3}},
         "sections": {"a": {"bars": 2, "parts": {"low": "D2:4", "keys": "r:1 F3:1 A3:2"}}}, "form": ["a"],
         "layers": [{"id": "calm", "instruments": ["low", "keys"], "notes": "all of it"}], "room": {"kind": "hall", "mix": -6}}

# --- written by --write ---
SOURCES_HASH = "7fb7cf2a9eb38efd6e5064a22ab3fd6ce656a617845c40b36f553c54a90a49f9"
FINGERPRINTED_WITH = 2
FINGERPRINTS: dict[str, list[float]] = {
    "body": [0.222, 0.199, 0.182, 0.153, 0.143, 0.121, 0.112, 0.097, 0.087, 0.079, 0.067, 0.063, 0.052, 0.049, 0.037, 0.028, 0.017, 0.009, 0.003, 0.001],
    "skin": [0.292, 0.247, 0.197, 0.186, 0.142, 0.124, 0.108, 0.09, 0.082, 0.068, 0.063, 0.053, 0.047, 0.042, 0.031, 0.024, 0.014, 0.007, 0.003, 0.0],
    "thump": [0.349, 0.288, 0.192, 0.148, 0.106, 0.069, 0.049, 0.035, 0.024, 0.018, 0.013, 0.009, 0.006, 0.005, 0.003, 0.002, 0.001, 0.0, 0.0, 0.0],
    "debris": [0.342, 0.141, 0.085, 0.227, 0.07, 0.041, 0.06, 0.024, 0.015, 0.002, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "air": [0.086, 0.093, 0.094, 0.078, 0.067, 0.085, 0.093, 0.112, 0.132, 0.106, 0.104, 0.115, 0.14, 0.123, 0.119, 0.082, 0.051, 0.032, 0.015, 0.003],
    "fire": [0.119, 0.059, 0.078, 0.091, 0.069, 0.05, 0.126, 0.151, 0.176, 0.131, 0.119, 0.229, 0.258, 0.161, 0.084, 0.068, 0.055, 0.024, 0.008, 0.001],
    "water": [0.103, 0.07, 0.043, 0.245, 0.156, 0.074, 0.081, 0.055, 0.068, 0.073, 0.062, 0.081, 0.095, 0.129, 0.186, 0.11, 0.06, 0.035, 0.011, 0.001],
    "sparks": [0.001, 0.0, 0.0, 0.004, 0.061, 0.212, 0.121, 0.093, 0.29, 0.081, 0.139, 0.087, 0.133, 0.081, 0.028, 0.03, 0.015, 0.012, 0.011, 0.002],
    "thunder": [0.826, 0.725, 0.107, 0.123, 0.139, 0.104, 0.094, 0.116, 0.075, 0.059, 0.078, 0.123, 0.023, 0.055, 0.073, 0.037, 0.034, 0.015, 0.006, 0.0],
    "bowed": [0.0, 0.005, 0.016, 0.033, 0.056, 0.081, 0.109, 0.132, 0.147, 0.151, 0.136, 0.104, 0.096, 0.117, 0.159, 0.187, 0.173, 0.114, 0.05, 0.011],
    "brass": [0.0, 0.0, 0.001, 0.009, 0.023, 0.04, 0.06, 0.081, 0.098, 0.114, 0.077, 0.065, 0.11, 0.151, 0.193, 0.234, 0.216, 0.15, 0.069, 0.015],
    "voice": [0.0, 0.0, 0.003, 0.008, 0.015, 0.024, 0.035, 0.044, 0.058, 0.058, 0.059, 0.083, 0.143, 0.245, 0.254, 0.216, 0.149, 0.118, 0.06, 0.008],
    "piano": [0.0, 0.105, 0.16, 0.135, 0.156, 0.149, 0.146, 0.116, 0.132, 0.115, 0.126, 0.127, 0.151, 0.119, 0.112, 0.069, 0.051, 0.026, 0.009, 0.002],
    "harp": [0.0, 0.0, 0.147, 0.145, 0.139, 0.134, 0.129, 0.123, 0.117, 0.112, 0.107, 0.125, 0.135, 0.195, 0.114, 0.121, 0.063, 0.041, 0.013, 0.003],
    "drum": [0.0, 0.056, 0.252, 0.211, 0.171, 0.14, 0.116, 0.102, 0.086, 0.073, 0.063, 0.069, 0.229, 0.168, 0.109, 0.071, 0.046, 0.021, 0.007, 0.001],
    "bell": [0.0, 0.096, 0.213, 0.187, 0.166, 0.152, 0.143, 0.132, 0.122, 0.114, 0.099, 0.084, 0.074, 0.065, 0.053, 0.038, 0.024, 0.012, 0.004, 0.001],
    "cymbal": [0.0, 0.0, 0.0, 0.003, 0.006, 0.009, 0.016, 0.027, 0.04, 0.04, 0.06, 0.088, 0.131, 0.149, 0.172, 0.169, 0.129, 0.082, 0.044, 0.01],
    "mixed": [0.219, 0.215, 0.19, 0.166, 0.168, 0.137, 0.102, 0.116, 0.037, 0.107, 0.08, 0.031, 0.065, 0.097, 0.083, 0.097, 0.049, 0.013, 0.015, 0.001],
    "held": [0.195, 0.2, 0.195, 0.173, 0.157, 0.174, 0.2, 0.228, 0.181, 0.283, 0.242, 0.175, 0.236, 0.225, 0.221, 0.187, 0.142, 0.193, 0.173, 0.22],
    "score": [0.539, 0.435, 0.63, 0.636, 0.614, 0.724, 0.723, 0.768, 0.803, 0.73, 0.925, 0.87, 0.797, 0.689, 0.697, 0.682, 0.71, 0.721, 0.768, 0.691],
}
# --- end ---


def sources_hash() -> str:
    digest = hashlib.sha256()
    for name in ENGINE_FILES:
        digest.update((Path(acoustic.__file__).parent / f"{name}.py").read_bytes())
    return digest.hexdigest()


def fingerprints() -> dict[str, list[float]]:
    import numpy as np
    from acoustic import render

    def levels(x: object) -> list[float]:
        return [round(float(np.sqrt(np.mean(part * part))), 3) for part in np.array_split(x, PARTS)]
    found = {name: levels(render.sound(acoustic.recipe.validate(recipe, {}), 2 if "vary" in recipe else 1))
             for name, recipe in SOUNDS.items()}
    found["score"] = levels(render.music(acoustic.score.validate(SCORE, {}), workers=1)["calm"])
    return found


def moved(now: dict[str, list[float]]) -> list[str]:
    return [name for name, levels in now.items() if name not in FINGERPRINTS or len(FINGERPRINTS[name]) != len(levels)
            or any(abs(a - b) > NEAR for a, b in zip(levels, FINGERPRINTS[name]))]


class AcousticGoldenTest(unittest.TestCase):
    def test_the_fingerprints_were_made_with_these_sources(self) -> None:
        self.assertEqual(SOURCES_HASH, sources_hash(),
                         "tools/acoustic/ changed: run python3 tools/test_acoustic_golden.py --write (needs numpy); if it says "
                         "a fingerprint moved, raise ENGINE (tools/acoustic/__init__.py), write again and rebake")
        self.assertEqual(FINGERPRINTED_WITH, acoustic.ENGINE, "ENGINE was raised: --write again")

    def test_every_source_and_instrument_has_a_reference(self) -> None:
        self.assertEqual({r["layers"][0]["source"] for r in SOUNDS.values()},
                         {*acoustic.recipe.SOURCES, *acoustic.recipe.instruments.KINDS})
        self.assertEqual(set(FINGERPRINTS), {*SOUNDS, "score"})

    @unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
    def test_every_reference_renders_as_fingerprinted(self) -> None:
        self.assertEqual(moved(fingerprints()), [], "these sound different: see this file's head")


def write() -> None:
    now = fingerprints()
    changed = moved(now)
    print("moved: " + (", ".join(changed) + " (raise ENGINE if it is still the one these sounds were baked with)" if changed else "nothing"))
    rows = "".join(f'    "{name}": {levels},\n' for name, levels in now.items())
    block = (f'# --- written by --write ---\nSOURCES_HASH = "{sources_hash()}"\nFINGERPRINTED_WITH = {acoustic.ENGINE}\n'
             f"FINGERPRINTS: dict[str, list[float]] = {{\n{rows}}}\n# --- end ---\n")
    path = Path(__file__)
    text = path.read_text(encoding="utf-8")
    path.write_text(re.sub(r"^# --- written by --write ---\n.*?^# --- end ---\n", lambda _: block, text, flags=re.S | re.M), encoding="utf-8")


if __name__ == "__main__":
    if "--write" in sys.argv:
        write()
    else:
        unittest.main()
