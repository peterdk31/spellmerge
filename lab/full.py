# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The graveyard rooms' whole piece, written out of its lines; `score(who)` has the lone line sung or bowed."""
from sketches import MASTER

R = "r:4"
ROOTS = {"D": ("D2", "A1"), "G": ("G1", "D2"), "F": ("F1", "C2"), "Bb": ("Bb1", "F1"), "A": ("A1", "E1"), "C": ("C2", "G1")}
BED = {"D": "D2+A2+F3", "G": "D2+G2+Bb2+D3", "F": "C2+A2+F3", "Bb": "Bb1+F2+D3", "A": "A1+E2+C#3", "C": "C2+G2+E3"}
SECTIONS = {
    "far": dict(notes="The lone voice, its tune in pieces; the cello answers twice.", roots="D D D D G D F G D Bb A D", bed="pp",
        voice=[R, R, "p < D4:2.5 E4:0.5 F4:1", "A4:4 mp", "> G4:4 p", R, "p < F4:2.5 G4:0.5 A4:1", "C5:2 > Bb4:2 mp", "> A4:4 pp", R,
               "p G4:1.5 F4:0.5 E4:2", "> D4:4 pp"],
        cello=[R] * 5 + ["pp < D3:2 F3:1 E3:1 mp", "> C3:4 pp", R, R, "mp A3:1.5 G3:0.5 F3:2", "> E3:4 p", "> D3:4 ppp"]),
    "wander": dict(notes="The voice is gone; the cello by itself, a little light, in F.", roots="F C D Bb G D A Bb", bed="p",
        cello=["p < F3:1.5 G3:0.5 A3:1 C4:1 mp", "> G3:4 p", "< A3:1.5 G3:0.5 F3:2 mp", "> D3:4 pp", "p < Bb2:1 D3:1 G3:2", "A3:3 > F3:1 mp",
               "G3:1.5 F3:0.5 E3:2", "> D3:4 pp"]),
    "answer": dict(notes="Voice and cello in turn, the tune's second half first.", roots="G D D C G F D C Bb A", bed="p",
        voice=["p D5:2 > C5:1 Bb4:1", "A4:2 F4:2 pp", R, R, "p < G4:1.5 A4:0.5 Bb4:2 mp", "> A4:4 pp", R, R, "p Bb4:1 > A4:3", "G4:2 E4:2 pp"],
        cello=[R, R, "p < A3:1.5 G3:0.5 F3:2 mp", "> E3:4 pp", R, R, "p < D3:1.5 E3:0.5 F3:1 A3:1 mp", "> G3:4 pp", R, R]),
    "bare": dict(notes="Nobody: the slow heart, the bed and a hum far under them.", roots="D D Bb F G A", bed="pp",
        hum=["pp < A2+F3:4", "A2+E3:4", "F2+D3:4 p", "> A2+C3:4", "G2+D3:4 pp", "A2+C#3:4"]),
    "together": dict(notes="The fullest, still soft: the voice starts the tune whole, breaks off, and the cello ends it.",
        roots="D C F Bb G D A D Bb D", bed="p",
        voice=["mp < D4:1.5 E4:0.5 F4:1 A4:1", "> G4:4 p", "< F4:1.5 G4:0.5 A4:1 C5:1 mf", "Bb4:1 > A4:3 p"] + [R] * 6,
        cello=[R, R, R, R, "mp < D4:2 > C4:1 Bb3:1 mf", "A3:2 F3:2 mp", "> G3:1.5 F3:0.5 E3:1 C#3:1 p", "D3:4", "p F3:2 D3:2", "> A2:4 ppp"],
        hum=["p A2+F3:4", "G2+E3:4", "C3+F3:4", "< Bb2+F3:4 mp", "Bb2+D3:4", "> A2+D3:4 p", "A2+C#3:4", "A2+D3:4", "Bb2+D3:4", "> A2+D3:4 ppp"]),
    "leaving": dict(notes="The first four notes once more, farther off; the last bar leans back to the first.", roots="D G D F Bb A", bed="pp",
        voice=[R, R, "pp < D4:2.5 E4:0.5 F4:1 p", "> A4:4 pp", R, R], cello=[R, R, R, R, "p F3:2 D3:2", "> E3:4 pp"]),
}
LONE = {"voice": {"source": "choir", "players": 1, "width": 0.0, "vowels": "oo oh oh oo", "gain": -3.5, "pan": -0.12, "send": 7},
        "three": {"source": "choir", "players": 3, "width": 0.25, "vowels": "oo oh oh oo", "gain": -3.5, "pan": -0.12, "send": 7},
        "cello": {"source": "cello", "gain": -3.5, "pan": -0.12, "send": 6}}
FAR = [{"type": "low", "hz": 3200}]


def lone_line(bars, who):
    line = " | ".join(bars)
    return line if who != "cello" else line.replace("5:", "x:").replace("4:", "3:").replace("x:", "4:").replace("r:3", "r:4")


def score(who="voice"):
    instruments = {
        "voice": {**LONE[who], "eq": FAR},
        "bed": {"source": "crowd", "gain": -7, "send": 1},
        "heart": {"source": "pluck", "players": 4, "body": "bass", "ring": 1.4, "gain": -2, "pan": 0.2, "send": 0},
        "cello": {"source": "cello", "gain": -5, "pan": 0.15, "send": 1},
        "hum": {"source": "crowd", "crowd": "oo", "gain": -9, "send": 4},
        "drum": {"source": "hide", "pitch": 48, "big": 1.1, "players": 1, "gain": -7, "send": 1},
        "pulse": {"source": "pluck", "players": 5, "body": "cello", "ring": 0.9, "gain": -6, "pan": 0.1, "send": 0},
        "low": {"source": "strings", "players": 5, "body": "cello", "width": 0.45, "vibrato": 8, "loose": 0.02, "gain": -9, "pan": 0.2, "send": 1}}
    sections = {}
    for name, s in SECTIONS.items():
        roots = s["roots"].split()
        parts = {"bed": s["bed"] + " " + " | ".join(BED[k] + ":4" for k in roots),
                 "heart": "p " + " | ".join(f"{a}:1.5 {a}:0.5 {b}:2" for a, b in (ROOTS[k] for k in roots)),
                 "drum": "mp " + " | ".join("x:1.5 x:1.5 x:1" if i % 2 == 0 else "x:1.5 x:1 r:0.5 x:1" for i in range(len(roots))),
                 "pulse": "p " + " | ".join(pulse(BED[k], i) for i, k in enumerate(roots)),
                 "low": " | ".join(f"pp < {up(ROOTS[k][0])}:4 mp" if i % 2 == 0 else f"> {up(ROOTS[k][0])}:3.5 pp r:0.5" for i, k in enumerate(roots))}
        if "voice" in s:
            parts["voice"] = lone_line(s["voice"], who)
        for key in ("cello", "hum"):
            if key in s:
                parts[key] = " | ".join(s[key])
        sections[name] = {"bars": len(roots), "notes": s["notes"], "parts": parts}
    return {"version": 2, "tempo": 56, "beats": 4, "breath": 0.05, "phrase": 4, "key": "D minor", "instruments": instruments,
            "sections": sections, "form": list(sections),
            "layers": [{"id": "graveyard_rooms", "instruments": ["voice", "bed", "heart", "cello", "hum"]},
                       {"id": "graveyard_rooms_fight", "instruments": ["drum", "pulse", "low"]}],
            "room": {"kind": "hall", "seconds": 3.6, "mix": -5}, "master": MASTER, "notes": "The graveyard's rooms."}


def up(note):
    return note if note[:-1] in ("C", "D") else f"{note[:-1]}{int(note[-1]) + 1}"


def pulse(bed, i):
    """Eighths going three, three and two on the chord's own notes; every other bar thinner."""
    notes = bed.split("+")
    a, b, c = notes[-3], notes[-2], notes[-1]
    return f"{b}:0.5 {b}:0.5 {b}:0.5 {c}:0.5 {b}:0.5 {b}:0.5 {a}:0.5 {b}:0.5" if i % 2 == 0 else f"{b}:1.5 {c}:1 {b}:0.5 {a}:1"
