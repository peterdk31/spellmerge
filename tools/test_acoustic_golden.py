# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The physical engine's golden fingerprints (tools/acoustic/):  python3 -m unittest discover -s tools

A reference recipe for each source and instrument, a loop and a small score, each with its fingerprint
(the RMS of each twentieth of its length) and the stamp of the pieces of the engine it is played by
(acoustic/pieces.py), as it was when the fingerprint was made. Which recipes a change to the engine makes
stale is `sound.py check`'s to say; this says whether they sound different.

Rendering needs numpy, which CI does not have, but the stamps do not: a change nobody rendered fails
everywhere, by the names of what it touches. After any change in acoustic/:

    python3 tools/test_acoustic_golden.py --write   # says which fingerprints moved, and writes them here

then rebake what `sound.py check` names. One line a reference, so branches that add some merge.
"""

import importlib.util
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from acoustic import pieces  # noqa: E402
import acoustic.recipe  # noqa: E402
import acoustic.score  # noqa: E402

HAS_NUMPY = importlib.util.find_spec("numpy") is not None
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
    "bounces": one({"source": "bounces", "material": "wood", "pitch": {"from": 200, "to": 260}, "count": 5, "gap": 0.12, "keep": 0.7}),
    "crackle": one({"source": "crackle", "rate": [[0, 60], [0.3, 10]], "snaps": [[0, 1.0], [0.1, 0.5]]}),
    "flame": one({"source": "flame"}),
    "wind_gaps": one({"source": "wind_gaps", "last": 0.3}),
    "wind_open": one({"source": "wind_open", "last": 0.3}),
    "splash": one({"source": "splash", "size": 0.5}),
    "surge": one({"source": "surge", "last": 0.25, "rate": 3}),
    "hollow": one({"source": "hollow", "pitch": 60, "last": 0.25}),
    "throat": one({"source": "throat", "pitch": {"from": 90, "to": 60}}),
    "drip": one({"source": "drip", "pitch": 390}),
    "stirring": one({"source": "stirring", "pitch": 60, "last": 1}, seconds=1.5),
    "impact": one({"source": "impact", "weight": 0.5, "sharp": 0.5}),
    "shove": one({"source": "shove", "weight": 0.5, "sharp": 0.5}),
    "shot": one({"source": "shot", "weight": 0.5, "sharp": 0.5}),
    "lightning": one({"source": "lightning", "sharp": 0.5, "dry": 0.5}),
    "dragged": one({"source": "dragged", "pitch": 180, "speed": {"from": 0.6, "to": 1.2}, "catches": 40, "stroke": 0.4}),
    "swing": one({"source": "swing", "speed": 30, "thick": 12, "last": 0.3, "lean": 0.4, "edges": 2, "apart": 0.02}),
    "flaps": one({"source": "flaps", "pitch": 400, "rate": {"from": 40, "to": 20}, "over": 0.3}),
    "thrum": one({"source": "thrum", "pitch": 90, "rate": 18, "bite": 0.5}),
    "sharp_crack": one({"source": "sharp_crack", "pitch": {"from": 1400, "to": 8000}}),
    "sharp_tap": one({"source": "sharp_tap", "pitch": 230}),
    "sharp_rush": one({"source": "sharp_rush", "path": [[0, 2300], [0.16, 750]], "env": {"attack": 0.004, "decay": 0.25}}),
    "sharp_disc": one({"source": "sharp_disc", "pitch": 1850}),
    "sharp_flame": one({"source": "sharp_flame", "pitch": 150, "licks": 4.5}),
    "sharp_spark": one({"source": "sharp_spark", "rate": 10}),
    "burn_catch": one({"source": "burn_catch", "pitch": 150}),
    "burn_breath": one({"source": "burn_breath", "pitch": 170, "rate": 3, "hiss": 4}, kind="held", family="held"),
    "element_arc": one({"source": "element_arc", "pitch": 2500, "rate": {"from": 400, "to": 80}}),
    "element_gusts": one({"source": "element_gusts", "pitch": 2600, "rate": 4}, kind="held", family="held"),
    "element_drops": one({"source": "element_drops", "pitch": {"from": 700, "to": 3400}, "count": 6}),
    "element_chime": one({"source": "element_chime", "pitch": 1046}),
    "fly_beats": one({"source": "fly_beats", "pitch": {"from": 2400, "to": 1500}, "rate": {"from": 30, "to": 16}, "lose": 4}),
    "fly_snaps": one({"source": "fly_snaps", "pitch": {"from": 1500, "to": 7500}, "count": 6, "gap": 0.07, "keep": 0.7, "steel": 0.7}),
    "fly_hoop": one({"source": "fly_hoop", "pitch": 980}),
    "fly_drops": one({"source": "fly_drops", "pitch": {"from": 500, "to": 1400}, "count": 4}),
    "chime": one({"source": "chime", "pitch": 880}),
    "plop": one({"source": "plop", "pitch": 470}),
    "passes": one({"source": "passes", "pitch": 1500, "turn": 0.2}),
    "knocks": one({"source": "knocks", "pitch": 220, "snaps": [[0, 1.0], [0.2, 0.5]]}),
    "creaks": one({"source": "creaks", "pitch": 210, "rate": {"from": 15, "to": 50}}),
    "sweeps": one({"source": "sweeps", "pitch": 2400, "rate": 5, "last": 0.12}),
    "thin_steel": one({"source": "body", "material": "thin_steel", "pitch": 500}),
    "strings": one({"source": "strings", "players": 2, "line": PHRASE}),
    "trembling": one({"source": "trembling", "players": 2, "line": PHRASE}),
    "pluck": one({"source": "pluck", "line": "D3:0.2 F3:0.2"}),
    "blown": one({"source": "blown", "players": 2, "line": PHRASE}),
    "clarinet": one({"source": "blown", "pipe": "clarinet", "players": 1, "line": PHRASE}),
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
FINGERPRINTS: dict[str, tuple[str, list[float]]] = {
    "body": ("0fcb6a3be5afc258", [0.223, 0.199, 0.182, 0.153, 0.142, 0.121, 0.112, 0.097, 0.087, 0.079, 0.067, 0.063, 0.052, 0.049, 0.037, 0.028, 0.017, 0.009, 0.003, 0.001]),
    "skin": ("6c73db06eea3dfa4", [0.292, 0.247, 0.197, 0.186, 0.142, 0.124, 0.108, 0.09, 0.082, 0.068, 0.063, 0.053, 0.047, 0.042, 0.031, 0.024, 0.014, 0.007, 0.003, 0.0]),
    "debris": ("6f7d860eba4c3815", [0.342, 0.141, 0.085, 0.227, 0.07, 0.041, 0.06, 0.024, 0.015, 0.002, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "air": ("70c9ebe96cdf4b9a", [0.086, 0.093, 0.094, 0.078, 0.067, 0.085, 0.093, 0.112, 0.132, 0.106, 0.104, 0.115, 0.14, 0.123, 0.119, 0.082, 0.051, 0.032, 0.015, 0.003]),
    "water": ("8defd3ee04182072", [0.105, 0.07, 0.043, 0.244, 0.156, 0.073, 0.081, 0.055, 0.068, 0.073, 0.062, 0.081, 0.095, 0.129, 0.186, 0.11, 0.06, 0.035, 0.011, 0.001]),
    "painted": ("df6a7d91559e3f72", [0.426, 0.264, 0.202, 0.106, 0.08, 0.061, 0.037, 0.015, 0.025, 0.014, 0.009, 0.004, 0.003, 0.003, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0]),
    "shock": ("aa79ce285e190419", [0.517, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "breaks": ("b7668c94f1df94a1", [0.304, 0.025, 0.015, 0.075, 0.03, 0.006, 0.049, 0.012, 0.014, 0.007, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "push": ("a9ca6376a0dc4356", [0.532, 0.195, 0.133, 0.053, 0.028, 0.012, 0.008, 0.004, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "chatter": ("295ba58a9704ba8f", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.09, 0.208, 0.174, 0.274, 0.19, 0.107, 0.166, 0.085, 0.048, 0.005]),
    "bounces": ("bc7526ddc23029f5", [0.314, 0.183, 0.117, 0.076, 0.05, 0.053, 0.19, 0.091, 0.039, 0.094, 0.101, 0.058, 0.055, 0.07, 0.066, 0.046, 0.023, 0.009, 0.003, 0.0]),
    "crackle": ("67e6f320dd44915f", [0.202, 0.141, 0.106, 0.122, 0.119, 0.103, 0.044, 0.13, 0.029, 0.112, 0.168, 0.05, 0.005, 0.142, 0.034, 0.012, 0.002, 0.0, 0.0, 0.0]),
    "flame": ("7757af449b774955", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.057, 0.302, 0.171, 0.19, 0.209, 0.236, 0.201, 0.168, 0.176, 0.073, 0.025, 0.01, 0.001]),
    "wind_gaps": ("a95b169c7a7a1d0c", [0.02, 0.016, 0.009, 0.023, 0.014, 0.013, 0.018, 0.015, 0.037, 0.068, 0.103, 0.198, 0.238, 0.239, 0.282, 0.104, 0.099, 0.054, 0.015, 0.002]),
    "wind_open": ("ad432ba5c937baa9", [0.003, 0.013, 0.022, 0.082, 0.213, 0.175, 0.105, 0.126, 0.205, 0.46, 0.173, 0.1, 0.037, 0.077, 0.102, 0.071, 0.061, 0.006, 0.007, 0.001]),
    "splash": ("f8652548cba71545", [0.332, 0.11, 0.2, 0.191, 0.122, 0.07, 0.086, 0.059, 0.031, 0.032, 0.029, 0.02, 0.021, 0.022, 0.017, 0.026, 0.004, 0.005, 0.002, 0.001]),
    "surge": ("2684995a5320d61e", [0.005, 0.033, 0.052, 0.09, 0.205, 0.276, 0.209, 0.174, 0.193, 0.097, 0.096, 0.039, 0.06, 0.049, 0.077, 0.029, 0.006, 0.002, 0.0, 0.0]),
    "hollow": ("e98716e152ba6955", [0.003, 0.011, 0.012, 0.027, 0.033, 0.05, 0.086, 0.143, 0.21, 0.23, 0.413, 0.354, 0.149, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "throat": ("aac8ec670d28f3f4", [0.013, 0.039, 0.065, 0.107, 0.127, 0.128, 0.158, 0.139, 0.164, 0.139, 0.158, 0.144, 0.138, 0.136, 0.127, 0.075, 0.043, 0.014, 0.005, 0.001]),
    "drip": ("ac5c6293f948538f", [0.037, 0.426, 0.155, 0.041, 0.011, 0.129, 0.073, 0.03, 0.013, 0.005, 0.061, 0.014, 0.002, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "stirring": ("3550526e486f9211", [0.0, 0.0, 0.0, 0.0, 0.0, 0.003, 0.03, 0.065, 0.114, 0.166, 0.144, 0.126, 0.063, 0.028, 0.014, 0.006, 0.002, 0.001, 0.0, 0.0]),
    "impact": ("d79561b176390a07", [0.448, 0.271, 0.112, 0.026, 0.023, 0.01, 0.005, 0.004, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "shove": ("810fef9319fe165c", [0.386, 0.246, 0.165, 0.082, 0.055, 0.053, 0.033, 0.037, 0.035, 0.02, 0.023, 0.024, 0.018, 0.014, 0.022, 0.015, 0.01, 0.004, 0.002, 0.0]),
    "shot": ("0b127b1bc98d4e61", [0.421, 0.147, 0.09, 0.048, 0.03, 0.029, 0.013, 0.009, 0.007, 0.003, 0.003, 0.001, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "lightning": ("691ee4bdd001aab6", [0.302, 0.183, 0.193, 0.152, 0.1, 0.155, 0.083, 0.109, 0.078, 0.046, 0.06, 0.065, 0.11, 0.071, 0.047, 0.022, 0.015, 0.004, 0.002, 0.0]),
    "dragged": ("0e9b37a5c0fd6d31", [0.011, 0.032, 0.037, 0.091, 0.085, 0.032, 0.177, 0.183, 0.083, 0.048, 0.061, 0.006, 0.195, 0.106, 0.119, 0.227, 0.018, 0.005, 0.001, 0.0]),
    "swing": ("d0d1dbaaf734cb55", [0.0, 0.004, 0.028, 0.104, 0.146, 0.2, 0.195, 0.259, 0.159, 0.141, 0.095, 0.05, 0.02, 0.008, 0.003, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "flaps": ("a045e8c3ca2729c0", [0.091, 0.153, 0.018, 0.152, 0.16, 0.052, 0.178, 0.101, 0.046, 0.238, 0.031, 0.159, 0.109, 0.064, 0.066, 0.041, 0.002, 0.0, 0.0, 0.0]),
    "thrum": ("ab9e2ac2e5a6e78f", [0.167, 0.08, 0.03, 0.014, 0.034, 0.305, 0.126, 0.116, 0.236, 0.21, 0.058, 0.033, 0.019, 0.18, 0.059, 0.033, 0.073, 0.09, 0.021, 0.003]),
    "sharp_crack": ("3217f5a37ac8ed42", [0.324, 0.006, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "sharp_tap": ("dc9b7764e090b3e8", [0.492, 0.077, 0.015, 0.003, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "sharp_rush": ("fa6196c61d040245", [0.288, 0.167, 0.088, 0.054, 0.03, 0.019, 0.011, 0.005, 0.004, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "sharp_disc": ("bc598c5bc7c006c1", [0.281, 0.143, 0.081, 0.039, 0.02, 0.018, 0.015, 0.013, 0.011, 0.008, 0.005, 0.003, 0.001, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "sharp_flame": ("faeccf9a184b3071", [0.024, 0.038, 0.072, 0.113, 0.118, 0.124, 0.105, 0.102, 0.063, 0.037, 0.031, 0.031, 0.052, 0.14, 0.195, 0.175, 0.105, 0.076, 0.045, 0.01]),
    "sharp_spark": ("178ffa7ebcd8694f", [0.0, 0.0, 0.335, 0.031, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "burn_catch": ("d9a7d13b20a8fc4a", [0.454, 0.173, 0.095, 0.06, 0.048, 0.018, 0.012, 0.004, 0.002, 0.001, 0.002, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "burn_breath": ("f80e5c390af934be", [0.134, 0.127, 0.143, 0.12, 0.149, 0.278, 0.224, 0.235, 0.21, 0.193, 0.209, 0.256, 0.224, 0.201, 0.214, 0.213, 0.204, 0.146, 0.123, 0.169]),
    "element_arc": ("f21314ce7e091303", [0.162, 0.124, 0.079, 0.109, 0.068, 0.027, 0.112, 0.064, 0.081, 0.085, 0.073, 0.114, 0.077, 0.026, 0.07, 0.064, 0.044, 0.02, 0.005, 0.001]),
    "element_gusts": ("0b39f960f31995b0", [0.034, 0.051, 0.083, 0.131, 0.15, 0.109, 0.11, 0.136, 0.141, 0.127, 0.059, 0.057, 0.049, 0.027, 0.019, 0.015, 0.009, 0.006, 0.004, 0.004]),
    "element_drops": ("c036a1cb98ced896", [0.296, 0.099, 0.188, 0.074, 0.083, 0.002, 0.097, 0.063, 0.003, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "element_chime": ("1f35d5544b7b9dfc", [0.3, 0.197, 0.135, 0.094, 0.066, 0.047, 0.033, 0.023, 0.017, 0.012, 0.008, 0.006, 0.004, 0.003, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0]),
    "fly_beats": ("3780713b94ecdc53", [0.27, 0.157, 0.052, 0.092, 0.014, 0.067, 0.022, 0.032, 0.022, 0.017, 0.001, 0.022, 0.002, 0.012, 0.005, 0.001, 0.004, 0.001, 0.0, 0.0]),
    "fly_snaps": ("63f43667be2df1b1", [0.215, 0.012, 0.001, 0.0, 0.204, 0.017, 0.114, 0.044, 0.08, 0.054, 0.046, 0.005, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "fly_hoop": ("8ca6e0bdd0a158b4", [0.372, 0.118, 0.036, 0.009, 0.001, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "fly_drops": ("88c7738dbee176c4", [0.379, 0.257, 0.011, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "chime": ("742272b374170c65", [0.308, 0.224, 0.161, 0.116, 0.082, 0.057, 0.039, 0.026, 0.017, 0.01, 0.006, 0.004, 0.003, 0.003, 0.002, 0.002, 0.001, 0.001, 0.0, 0.0]),
    "plop": ("9ba4f99979d6727d", [0.464, 0.03, 0.002, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "passes": ("a28e4921bb281b67", [0.044, 0.051, 0.076, 0.11, 0.137, 0.154, 0.126, 0.066, 0.057, 0.044, 0.043, 0.053, 0.072, 0.123, 0.128, 0.097, 0.064, 0.024, 0.006, 0.001]),
    "knocks": ("673b0f4409af04ae", [0.401, 0.09, 0.022, 0.006, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.205, 0.043, 0.011, 0.003, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "creaks": ("35d87d12340c64ea", [0.22, 0.007, 0.0, 0.159, 0.045, 0.002, 0.088, 0.083, 0.086, 0.067, 0.003, 0.175, 0.113, 0.025, 0.145, 0.015, 0.065, 0.043, 0.018, 0.003]),
    "sweeps": ("912ea3409d280176", [0.218, 0.107, 0.074, 0.013, 0.011, 0.004, 0.001, 0.001, 0.0, 0.124, 0.161, 0.106, 0.037, 0.012, 0.012, 0.002, 0.002, 0.0, 0.0, 0.001]),
    "thin_steel": ("103ed06f5657e266", [0.427, 0.141, 0.039, 0.009, 0.004, 0.002, 0.001, 0.001, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
    "strings": ("ec8adbe3dd18e7c6", [0.0, 0.0, 0.006, 0.02, 0.024, 0.046, 0.067, 0.091, 0.103, 0.114, 0.12, 0.116, 0.116, 0.136, 0.184, 0.18, 0.189, 0.141, 0.059, 0.014]),
    "trembling": ("586e4d4b9c073a7e", [0.0, 0.003, 0.018, 0.043, 0.038, 0.033, 0.028, 0.084, 0.149, 0.093, 0.035, 0.022, 0.045, 0.125, 0.237, 0.283, 0.14, 0.059, 0.051, 0.011]),
    "pluck": ("b1d83ac2f9812cde", [0.0, 0.067, 0.111, 0.11, 0.118, 0.111, 0.1, 0.088, 0.076, 0.063, 0.051, 0.042, 0.19, 0.241, 0.194, 0.127, 0.066, 0.033, 0.01, 0.002]),
    "blown": ("775e15a41cd1b88e", [0.0, 0.01, 0.045, 0.087, 0.105, 0.108, 0.104, 0.109, 0.112, 0.113, 0.107, 0.09, 0.117, 0.151, 0.196, 0.181, 0.145, 0.092, 0.038, 0.009]),
    "clarinet": ("6188de171b14ed24", [0.0, 0.0, 0.018, 0.062, 0.099, 0.105, 0.106, 0.106, 0.106, 0.105, 0.102, 0.098, 0.13, 0.189, 0.213, 0.185, 0.135, 0.084, 0.037, 0.009]),
    "cello": ("67fe5dcad661dc25", [0.0, 0.0, 0.011, 0.039, 0.083, 0.116, 0.122, 0.137, 0.132, 0.13, 0.087, 0.094, 0.114, 0.166, 0.182, 0.153, 0.109, 0.068, 0.029, 0.006]),
    "choir": ("cb01a7c5b1fd9cc1", [0.006, 0.007, 0.004, 0.003, 0.004, 0.01, 0.022, 0.031, 0.054, 0.11, 0.122, 0.134, 0.181, 0.235, 0.223, 0.136, 0.094, 0.073, 0.042, 0.008]),
    "crowd": ("3564fe5d22925051", [0.0, 0.0, 0.003, 0.012, 0.028, 0.05, 0.077, 0.108, 0.14, 0.166, 0.185, 0.19, 0.183, 0.169, 0.134, 0.121, 0.106, 0.082, 0.043, 0.01]),
    "roll": ("889760664dd70961", [0.0, 0.055, 0.086, 0.072, 0.06, 0.082, 0.118, 0.095, 0.089, 0.077, 0.194, 0.203, 0.168, 0.156, 0.277, 0.169, 0.101, 0.046, 0.014, 0.002]),
    "hide": ("3ed999e7e3390cb4", [0.0, 0.179, 0.2, 0.112, 0.086, 0.077, 0.08, 0.063, 0.039, 0.038, 0.041, 0.3, 0.224, 0.251, 0.14, 0.088, 0.034, 0.015, 0.006, 0.0]),
    "brass": ("5787792e90ff21b4", [0.0, 0.0, 0.001, 0.009, 0.023, 0.04, 0.06, 0.081, 0.098, 0.114, 0.077, 0.065, 0.11, 0.151, 0.193, 0.234, 0.216, 0.15, 0.069, 0.015]),
    "piano": ("cdc49e8b63b0b985", [0.0, 0.105, 0.16, 0.135, 0.156, 0.149, 0.146, 0.116, 0.132, 0.115, 0.126, 0.127, 0.151, 0.119, 0.112, 0.069, 0.051, 0.026, 0.009, 0.002]),
    "harp": ("cd2020b9fbaade4a", [0.0, 0.0, 0.147, 0.145, 0.139, 0.134, 0.129, 0.123, 0.117, 0.112, 0.107, 0.125, 0.135, 0.195, 0.114, 0.121, 0.063, 0.041, 0.013, 0.003]),
    "drum": ("cfc907d847266841", [0.0, 0.056, 0.252, 0.211, 0.171, 0.14, 0.116, 0.102, 0.086, 0.073, 0.063, 0.069, 0.229, 0.168, 0.109, 0.071, 0.046, 0.021, 0.007, 0.001]),
    "bell": ("0a1911af2e1e40f8", [0.0, 0.096, 0.213, 0.187, 0.166, 0.152, 0.143, 0.132, 0.122, 0.114, 0.099, 0.084, 0.074, 0.065, 0.053, 0.038, 0.024, 0.012, 0.004, 0.001]),
    "cymbal": ("197cec75d6a6f244", [0.0, 0.0, 0.0, 0.003, 0.006, 0.009, 0.016, 0.027, 0.04, 0.04, 0.06, 0.088, 0.131, 0.149, 0.172, 0.169, 0.129, 0.082, 0.044, 0.01]),
    "mixed": ("2f8e085447729472", [0.222, 0.183, 0.169, 0.206, 0.175, 0.095, 0.084, 0.129, 0.12, 0.06, 0.115, 0.124, 0.114, 0.147, 0.032, 0.065, 0.038, 0.018, 0.01, 0.001]),
    "held": ("d550d38716a0620b", [0.195, 0.2, 0.195, 0.173, 0.157, 0.174, 0.2, 0.228, 0.181, 0.283, 0.242, 0.175, 0.236, 0.225, 0.221, 0.187, 0.142, 0.193, 0.173, 0.22]),
    "score": ("606ef8e2f0a8b32a", [1.362, 1.035, 1.016, 1.449, 1.389, 1.932, 2.131, 2.466, 2.729, 2.52, 2.575, 2.353, 2.347, 1.904, 2.072, 1.929, 2.013, 1.988, 2.162, 2.166]),
}
# --- end ---


def stamps() -> dict[str, str]:
    engine = pieces.engine()
    return {**{name: engine.stamp(pieces.SOUND, acoustic.recipe.validate(recipe, {})) for name, recipe in SOUNDS.items()},
            "score": engine.stamp(pieces.MUSIC, acoustic.score.validate(SCORE, {}))}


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
    return [name for name, levels in now.items() if name not in FINGERPRINTS or len(FINGERPRINTS[name][1]) != len(levels)
            or any(abs(a - b) > NEAR for a, b in zip(levels, FINGERPRINTS[name][1]))]


class AcousticGoldenTest(unittest.TestCase):
    def test_the_fingerprints_were_made_with_these_pieces(self) -> None:
        now = stamps()
        self.assertEqual([name for name in now if FINGERPRINTS.get(name, ("",))[0] != now[name]], [],
                         "tools/acoustic/ changed under these: run python3 tools/test_acoustic_golden.py --write (needs numpy)")

    def test_every_source_and_instrument_has_a_reference(self) -> None:
        self.assertEqual({r["layers"][0]["source"] for r in SOUNDS.values()},
                         {*acoustic.recipe.SOURCES, *acoustic.recipe.instruments.KINDS})
        self.assertEqual(set(FINGERPRINTS), {*SOUNDS, "score"})

    def test_no_reference_is_silent(self) -> None:
        self.assertEqual([name for name, (_, heard) in FINGERPRINTS.items() if max(heard) <= 0.0], [])

    @unittest.skipUnless(HAS_NUMPY, "rendering needs numpy")
    def test_every_reference_renders_as_fingerprinted(self) -> None:
        self.assertEqual(moved(fingerprints()), [], "these sound different: see this file's head")


def write() -> None:
    now, stamped = fingerprints(), stamps()
    print("moved: " + (", ".join(moved(now)) or "nothing") + " (now rebake what tools/sound.py check names)")
    rows = "".join(f'    "{name}": ("{stamped[name]}", {levels}),\n' for name, levels in now.items())
    block = f"# --- written by --write ---\nFINGERPRINTS: dict[str, tuple[str, list[float]]] = {{\n{rows}}}\n# --- end ---\n"
    path = Path(__file__)
    text = path.read_text(encoding="utf-8")
    path.write_text(re.sub(r"^# --- written by --write ---\n.*?^# --- end ---\n", lambda _: block, text, flags=re.S | re.M), encoding="utf-8")


if __name__ == "__main__":
    if "--write" in sys.argv:
        write()
    else:
        unittest.main()
