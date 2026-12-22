# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The three sketches: scores in the engine's own format, each hinting at staff_graveyard's melody."""
MASTER = {"eq": [{"type": "high", "hz": 32}, {"type": "peak", "hz": 240, "gain": -1.5, "q": 0.8}],
          "glue": {"threshold": 4, "ratio": 1.5, "attack": 0.03, "release": 0.3}}


def score(notes, tempo, instruments, sections, room, ride=None):
    made = {"version": 2, "tempo": tempo, "beats": 4, "breath": 0.05, "phrase": 4, "key": "D minor", "instruments": instruments,
            "sections": sections, "form": list(sections), "layers": [{"id": "sketch", "instruments": list(instruments)}],
            "room": room, "master": MASTER, "notes": notes}
    return {**made, "ride": ride} if ride else made


HEART = lambda low, five: f"{low}:1.5 {low}:0.5 {five}:2"
A = score("A far voice over a low bed; plucked basses go like a slow heart.", 56, {
    "voice": {"source": "choir", "players": 1, "width": 0.0, "vowels": "oo oh oh oo", "gain": -3.5, "pan": -0.12, "send": 7},
    "bed": {"source": "crowd", "gain": -7, "send": 1},
    "heart": {"source": "pluck", "players": 4, "body": "bass", "ring": 1.4, "gain": -2, "pan": 0.2, "send": 0},
    "cello": {"source": "cello", "gain": -5, "pan": 0.15, "send": 1},
}, {"far": {"bars": 13, "parts": {
    "voice": "r:8 | p < D4:2.5 E4:0.5 F4:1 | A4:4 mp | > G4:4 p | r:4 | p < F4:2.5 G4:0.5 A4:1 | C5:2 > Bb4:2 mp | > A4:4 pp | r:4 | "
             "p G4:1.5 F4:0.5 E4:2 | > D4:4 pp | r:4",
    "bed": "pp < D2+A2+D3:4 | D2+A2+D3:4 p | D2+A2+F3:4 | D2+A2+F3:4 | D2+G2+Bb2+D3:4 | D2+A2+D3:4 | C2+A2+F3:4 | G2+D3+F3:4 | "
           "F2+A2+D3:4 | Bb1+F2+D3:4 | A1+E2+G2+D3:2 A1+E2+G2+C#3:2 | > D2+A2+F3:4 ppp | r:4",
    "heart": "p " + " | ".join([HEART("D2", "A1")] * 4 + [HEART("G1", "D2"), HEART("D2", "A1"), HEART("F1", "C2"), HEART("G1", "D2"),
                                HEART("D2", "A1"), HEART("Bb1", "F1"), HEART("A1", "E1"), "D2:4", "r:4"]),
    "cello": "r:20 | pp < D3:2 F3:1 E3:1 mp | > C3:4 pp | r:8 | mp A3:1.5 G3:0.5 F3:2 | > E3:4 p | > D3:4 ppp | r:4"}}},
    {"kind": "hall", "seconds": 3.6, "mix": -5})

RUN = lambda a, b, c, d: f"{a}:0.5 {b}:0.5 {c}:0.5 {d}:0.5 {c}:0.5 {b}:0.5 {c}:0.5 {b}:0.5"  # three, three and two
STEP = lambda a, b, c: f"{a}:1.5 {b}:1.5 {c}:1"
B = score("An old music box that keeps starting the tune, over plucked strings going three, three and two.", 74, {
    "box": {"source": "box", "gain": -1, "pan": -0.15, "send": 3},
    "harp": {"patch": "harp_low", "gain": -4, "pan": 0.12, "send": 1},
    "plucked": {"source": "pluck", "players": 5, "body": "viola", "ring": 1.2, "gain": -11, "pan": -0.3, "send": 3},
    "cello": {"source": "cello", "gain": -3, "pan": 0.15, "send": 1},
    "far": {"source": "crowd", "crowd": "oo", "gain": -15, "send": 3},
}, {"wound": {"bars": 13, "parts": {
    "box": "r:8 | mp D4:1.5 E4:0.5 F4:1 A4:1 | G4:3 r:1 | r:4 | p F4:1.5 G4:0.5 A4:1 C5:1 | mp Bb4:1 A4:3 | r:8 | mp D5:1.5 C5:0.5 Bb4:2 | A4:2 F4:2 | "
           "p G4:1.5 F4:0.5 E4:2 | D4:4",
    "harp": "mp " + " | ".join([RUN("D2", "A2", "D3", "F3"), STEP("D2", "A2", "D3"), RUN("D2", "A2", "D3", "F3"), STEP("C2", "G2", "E3"),
                                RUN("F2", "C3", "F3", "A3"), STEP("F2", "C3", "F3"), RUN("Bb1", "F2", "Bb2", "D3"), STEP("G1", "D2", "Bb2"),
                                RUN("D2", "A2", "D3", "F3"), STEP("G1", "D2", "Bb2"), RUN("D2", "A2", "D3", "F3"), STEP("A1", "E2", "C#3"),
                                RUN("D2", "A2", "D3", "F3")]),
    "plucked": "r:4 | p r:2.5 A3:0.5 F3:1 | r:4 | r:2.5 G3:0.5 E3:1 | r:4 | r:2.5 A3:0.5 C4:1 | r:4 | r:2.5 D4:0.5 Bb3:1 | r:4 | r:2.5 D4:0.5 G3:1 | r:4 | "
               "r:2.5 A3:0.5 E3:1 | r:4",
    "cello": "r:28 | p < Bb2:2 D3:2 | F3:3 E3:1 mf | > D3:4 | F3:2 A2:2 mp | > A2:4 p | > D3:4 ppp",
    "far": "r:28 | ppp < G3+Bb3+D4:4 | F3+A3+D4:4 p | G3+Bb3+D4:4 | > F3+A3+D4:4 | E3+A3+C#4:4 | F3+A3+D4:4 ppp"}},
    "stops": {"bars": 4, "tempo": 54, "parts": {
        "harp": "p " + STEP("D2", "A2", "D3") + " | D2:4 | r:8",
        "box": "r:4 | p D4:1.5 E4:0.5 F4:2 | r:8"}}},
    {"kind": "chamber", "seconds": 1.9, "mix": -8})

C = score("A slow procession: low strings swell and stop, men's voices stay, one bell between.", 58, {
    "bell": {"source": "toll", "gain": -2.5, "pan": -0.3, "send": 6},
    "cellos": {"source": "strings", "players": 8, "width": 0.45, "pan": 0.2, "vibrato": 15, "loose": 0.02, "gain": -1, "send": 1},
    "bass": {"source": "strings", "players": 4, "body": "bass", "width": 0.2, "pan": 0.3, "vibrato": 6, "loose": 0.015, "gain": -6, "send": -3},
    "violas": {"source": "strings", "players": 6, "body": "viola", "width": 0.45, "pan": -0.25, "vibrato": 14, "loose": 0.018, "gain": -9, "send": 2},
    "men": {"source": "choir", "players": 6, "vowels": "oo oh", "gain": -7.5, "send": 4},
    "drum": {"source": "hide", "pitch": 48, "big": 1.5, "players": 1, "gain": -11, "send": 3},
}, {"walk": {"bars": 15, "parts": {
    "bell": "p D4:4 | r:12 | p D4:4 | r:12 | p D4:4 | r:12 | pp D4:4 | r:8",
    "cellos": "r:4 | pp < D3:3 E3:1 | F3:2 A3:2 mf | > G3:4 pp | r:4 | p < F3:3 G3:1 | A3:2 C4:2 mf | > Bb3:2 A3:2 pp | r:4 | "
              "mp D4:2 C4:1 Bb3:1 | > A3:2 F3:2 p | G3:2 E3:2 | > D3:4 ppp | r:8",
    "bass": "r:4 | pp < D2:4 | D2:4 mp | > C2:4 pp | r:4 | p < F2:4 | F2:4 mp | > Bb1:4 pp | r:4 | mp G1:4 | > D2:4 p | A1:4 | > D2:4 ppp | r:8",
    "violas": "r:4 | pp < F3+A3:4 | D3+A3:4 mp | > E3+G3:4 pp | r:4 | p < A3+C4:4 | F3+A3:4 mp | > D3+F3:4 pp | r:4 | mp D3+G3:4 | > D3+A3:4 p | "
              "C#3+A3:4 | > F3+A3:4 ppp | r:8",
    "men": ["r:12 | ppp < C3:4 | C3:4 p | > C3:4 pp | r:4 | pp < D3:4 | D3:4 p | D3:4 | D3:4 | C#3:4 | > D3:4 ppp | r:8",
            "r:12 | ppp < G3:4 | A3:4 p | > A3:4 pp | r:4 | pp < Bb3:4 | A3:4 p | Bb3:4 | A3:4 | A3:4 | > A3:4 ppp | r:8"],
    "drum": "p " + " | ".join(["x:2 x:1.5 x:0.5"] * 12 + ["x:4", "r:4", "r:4"])}}},
    {"kind": "hall", "seconds": 3.2, "mix": -6.5})
SKETCHES = {"A": A, "B": B, "C": C}
