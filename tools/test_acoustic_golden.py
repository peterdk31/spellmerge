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
ENGINE_FILES = ("blows", "cello", "choir", "crowd", "dsp", "hands", "instruments", "lines", "materials", "meter", "paint", "players",
                "recipe", "render", "rooms", "score", "space", "stereo", "strings", "struck", "weather")
PARTS = 20
NEAR = 0.002  # another numpy or processor rounds otherwise in the last digits

FLAT = [[40, 0], [400, 0], [2000, -12], [9000, -40]]
PHRASE = "p D3:0.2 < F3+A3:0.2 f"
SUNG = {"players": 2, "soft": FLAT, "loud": FLAT, "line": PHRASE}


def one(layer: dict, **more: object) -> dict:
    return {"version": 2, "kind": "sfx", "family": "combat", "seconds": 0.4, "layers": [layer], "notes": "a reference", **more}


# One reference a source and an instrument, and one with everything a mix can do.
SOUNDS = {
    "body": one({"source": "body", "material": "iron", "pitch": 300}),
    "skin": one({"source": "skin", "pitch": 90}),
    "debris": one({"source": "debris", "material": "stone", "pitch": {"from": 300, "to": 1200}, "count": 12, "over": 0.2}),
    "air": one({"source": "air", "pitch": {"from": 300, "to": 900}, "gust": 0.5}),
    "water": one({"source": "water", "pitch": {"from": 200, "to": 800}, "count": 20}),
    "painted": one({"source": "painted", "tone": FLAT, "fall": [[40, 0.4], [4000, 0.1]], "sparse": 0.5, "lag": 0.02}),
    "shock": one({"source": "shock", "last": 0.005}),
    "breaks": one({"source": "breaks", "pitch": {"from": 700, "to": 3000}, "count": 20, "over": 0.2}),
    "push": one({"source": "push", "from": 120, "to": 60}),
    "chatter": one({"source": "chatter", "material": "wood", "pitch": 300, "rate": {"from": 60, "to": 30}, "bouts": 6, "last": 0.15}),
    "impact": one({"source": "impact", "weight": 0.5, "sharp": 0.5}),
    "shove": one({"source": "shove", "weight": 0.5, "sharp": 0.5}),
    "shot": one({"source": "shot", "weight": 0.5, "sharp": 0.5}),
    "lightning": one({"source": "lightning", "sharp": 0.5, "dry": 0.5}),
    "strings": one({"source": "strings", "players": 2, "line": PHRASE}),
    "cello": one({"source": "cello", "line": "p D3:0.2 < F3:0.2 f"}),
    "choir": one({"source": "choir", "players": 2, "line": PHRASE}),
    "crowd": one({"source": "crowd", "line": PHRASE}),
    "roll": one({"source": "drum", "pitch": 80, "line": "p < x:0.3t f"}),
    "hide": one({"source": "hide", "pitch": 60, "line": "x:0.2 x:0.2a"}),
    "brass": one({"source": "brass", **SUNG}),
    "piano": one({"source": "piano", "line": "D2+A2:0.2 F3:0.2"}),
    "harp": one({"source": "harp", "line": "D3:0.2 F3:0.2"}),
    "drum": one({"source": "drum", "pitch": 80, "line": "x:0.2 x:0.2a"}),
    "bell": one({"source": "bell", "line": "D4:0.4"}),
    "cymbal": one({"source": "cymbal", "line": "p < x:0.4 f"}),
    "mixed": one({"source": "push", "from": 160, "to": 60, "env": {"attack": 0.01, "decay": 0.3}, "drive": 6,
                  "eq": [{"type": "peak", "hz": 200, "gain": 6}]},
                 vary={"pitch": 0.1, "time": 0.1, "seed": 3}, room={"kind": "crypt", "mix": -4},
                 master={"glue": {"threshold": -3, "ratio": 3}, "drive": 3, "limit": 8}),
    "held": one({"source": "air", "pitch": 300}, kind="held", family="held"),
}
SCORE = {"version": 2, "tempo": 120, "beats": 2, "breath": 0.04, "phrase": 2, "notes": "a reference",
         "instruments": {"low": {"source": "strings", "players": 2, "pan": 0.4},
                         "keys": {"source": "piano", "pan": -0.3}},
         "sections": {"a": {"bars": 2, "parts": {"low": "D2:4", "keys": "r:1 F3:1 A3:2"}}}, "form": ["a"],
         "layers": [{"id": "calm", "instruments": ["low", "keys"], "notes": "all of it"}], "room": {"kind": "hall", "mix": -6}}

# --- written by --write ---
SOURCES_HASH = "f09cc14dc26529e395f030f10aaa1552363ebb6b0db7f3ee3639a87d25fd1269"
FINGERPRINTED_WITH = 3
FINGERPRINTS: dict[str, list[float]] = {
    "body": [0.223, 0.199, 0.182, 0.153, 0.142, 0.121, 0.112, 0.097, 0.087, 0.079, 0.067, 0.063, 0.052, 0.049, 0.037, 0.028, 0.017, 0.009, 0.003, 0.001],
    "skin": [0.292, 0.247, 0.197, 0.186, 0.142, 0.124, 0.108, 0.09, 0.082, 0.068, 0.063, 0.053, 0.047, 0.042, 0.031, 0.024, 0.014, 0.007, 0.003, 0.0],
    "debris": [0.342, 0.141, 0.085, 0.227, 0.07, 0.041, 0.06, 0.024, 0.015, 0.002, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "air": [0.086, 0.093, 0.094, 0.078, 0.067, 0.085, 0.093, 0.112, 0.132, 0.106, 0.104, 0.115, 0.14, 0.123, 0.119, 0.082, 0.051, 0.032, 0.015, 0.003],
    "water": [0.105, 0.07, 0.043, 0.244, 0.156, 0.073, 0.081, 0.055, 0.068, 0.073, 0.062, 0.081, 0.095, 0.129, 0.186, 0.11, 0.06, 0.035, 0.011, 0.001],
    "painted": [0.426, 0.264, 0.202, 0.106, 0.08, 0.061, 0.037, 0.015, 0.025, 0.014, 0.009, 0.004, 0.003, 0.003, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0],
    "shock": [0.517, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "breaks": [0.304, 0.025, 0.015, 0.075, 0.03, 0.006, 0.049, 0.012, 0.014, 0.007, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "push": [0.532, 0.195, 0.133, 0.053, 0.028, 0.012, 0.008, 0.004, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "chatter": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.09, 0.208, 0.174, 0.274, 0.19, 0.107, 0.166, 0.085, 0.048, 0.005],
    "impact": [0.448, 0.271, 0.112, 0.026, 0.023, 0.01, 0.005, 0.004, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "shove": [0.386, 0.246, 0.165, 0.082, 0.055, 0.053, 0.033, 0.037, 0.035, 0.02, 0.023, 0.024, 0.018, 0.014, 0.022, 0.015, 0.01, 0.004, 0.002, 0.0],
    "shot": [0.421, 0.147, 0.09, 0.048, 0.03, 0.029, 0.013, 0.009, 0.007, 0.003, 0.003, 0.001, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    "lightning": [0.302, 0.183, 0.193, 0.152, 0.1, 0.155, 0.083, 0.109, 0.078, 0.046, 0.06, 0.065, 0.11, 0.071, 0.047, 0.022, 0.015, 0.004, 0.002, 0.0],
    "strings": [0.0, 0.0, 0.006, 0.02, 0.024, 0.046, 0.067, 0.091, 0.103, 0.114, 0.12, 0.116, 0.116, 0.136, 0.184, 0.18, 0.189, 0.141, 0.059, 0.014],
    "cello": [0.0, 0.0, 0.011, 0.039, 0.083, 0.116, 0.122, 0.137, 0.132, 0.13, 0.087, 0.094, 0.114, 0.166, 0.182, 0.153, 0.109, 0.068, 0.029, 0.006],
    "choir": [0.006, 0.007, 0.004, 0.003, 0.004, 0.01, 0.022, 0.031, 0.054, 0.11, 0.122, 0.134, 0.181, 0.235, 0.223, 0.136, 0.094, 0.073, 0.042, 0.008],
    "crowd": [0.0, 0.0, 0.003, 0.012, 0.028, 0.05, 0.077, 0.108, 0.14, 0.166, 0.185, 0.19, 0.183, 0.169, 0.134, 0.121, 0.106, 0.082, 0.043, 0.01],
    "roll": [0.0, 0.055, 0.086, 0.072, 0.06, 0.082, 0.118, 0.095, 0.089, 0.077, 0.194, 0.203, 0.168, 0.156, 0.277, 0.169, 0.101, 0.046, 0.014, 0.002],
    "hide": [0.0, 0.179, 0.2, 0.112, 0.086, 0.077, 0.08, 0.063, 0.039, 0.038, 0.041, 0.3, 0.224, 0.251, 0.14, 0.088, 0.034, 0.015, 0.006, 0.0],
    "brass": [0.0, 0.0, 0.001, 0.009, 0.023, 0.04, 0.06, 0.081, 0.098, 0.114, 0.077, 0.065, 0.11, 0.151, 0.193, 0.234, 0.216, 0.15, 0.069, 0.015],
    "piano": [0.0, 0.105, 0.16, 0.135, 0.156, 0.149, 0.146, 0.116, 0.132, 0.115, 0.126, 0.127, 0.151, 0.119, 0.112, 0.069, 0.051, 0.026, 0.009, 0.002],
    "harp": [0.0, 0.0, 0.147, 0.145, 0.139, 0.134, 0.129, 0.123, 0.117, 0.112, 0.107, 0.125, 0.135, 0.195, 0.114, 0.121, 0.063, 0.041, 0.013, 0.003],
    "drum": [0.0, 0.056, 0.252, 0.211, 0.171, 0.14, 0.116, 0.102, 0.086, 0.073, 0.063, 0.069, 0.229, 0.168, 0.109, 0.071, 0.046, 0.021, 0.007, 0.001],
    "bell": [0.0, 0.096, 0.213, 0.187, 0.166, 0.152, 0.143, 0.132, 0.122, 0.114, 0.099, 0.084, 0.074, 0.065, 0.053, 0.038, 0.024, 0.012, 0.004, 0.001],
    "cymbal": [0.0, 0.0, 0.0, 0.003, 0.006, 0.009, 0.016, 0.027, 0.04, 0.04, 0.06, 0.088, 0.131, 0.149, 0.172, 0.169, 0.129, 0.082, 0.044, 0.01],
    "mixed": [0.222, 0.183, 0.169, 0.206, 0.175, 0.095, 0.084, 0.129, 0.12, 0.06, 0.115, 0.124, 0.114, 0.147, 0.032, 0.065, 0.038, 0.018, 0.01, 0.001],
    "held": [0.195, 0.2, 0.195, 0.173, 0.157, 0.174, 0.2, 0.228, 0.181, 0.283, 0.242, 0.175, 0.236, 0.225, 0.221, 0.187, 0.142, 0.193, 0.173, 0.22],
    "score": [1.362, 1.035, 1.016, 1.449, 1.389, 1.932, 2.131, 2.466, 2.729, 2.52, 2.575, 2.353, 2.347, 1.904, 2.072, 1.929, 2.013, 1.988, 2.162, 2.166],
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
