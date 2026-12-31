# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What moves in the painting, each a small picture of its own: who waits on the road, its stones, the bridge over the
shaft and what falls through it, the wizard's shadow in his window, gulls, leaves and flags."""

from __future__ import annotations

import hub_art
import numpy as np

from .. import waiting
from ..paint import HIGH, WIDE, Canvas, ramp, rgb, small, trimmed
from . import shaft

GREY = "#14121f"
# The rim of a stone still asleep: the moon on it, so that the road is found in the dark.
RIM = "#8d97da"
# A stone of the road: walked, of the place the party is in, and of a place still asleep.
STONES = {"stone_gold": ("#c98a1f", "#ffd766", "#fff3a6"), "stone_near": ("#565a86", "#8e93bd", "#b9bee0"), "stone_far": ("#4a4e7c", "#7f86b8", "#a9b0dc")}


def sprites() -> dict[str, np.ndarray]:
    out = {"bridge": _bridge(), "shadow": _wizard(), **{f"gull_{k}": _gull(k) for k in range(3)}, **{f"flag_{k}": _flag(k) for k in range(4)}}
    for name, colours in STONES.items():
        out[name] = _stone(colours, RIM if name == "stone_far" else GREY)
    for kind in range(4):
        out[f"lost_{kind}"] = small(hub_art.lost(kind), 24, 24, 0.62)
    for name in waiting.FIGURES:
        asleep = waiting.dark(waiting.figure(name))
        out[f"{name}_dark"] = asleep
        out[f"{name}_shut"] = _shut(asleep)
        out[f"{name}_beaten"] = waiting.figure(name, True)
    out["leaf"] = _dots(["..o", ".oO", "oO."], {"o": "#7d61aa", "O": "#c8a9e6"})
    out["moth"] = _dots(["o.o", ".O.", "..."], {"o": "#ffe6a8", "O": "#a87830"})
    return out


def _dots(rows: list[str], colours: dict[str, str]) -> np.ndarray:
    out = np.zeros((len(rows), len(rows[0]), 4))
    for y, row in enumerate(rows):
        for x, letter in enumerate(row):
            if letter in colours:
                out[y, x] = [*rgb(colours[letter]), 1.0]
    return out


def _stone(colours: tuple[str, str, str], rim: str) -> np.ndarray:
    """A round pebble set flat in the road, its top edge lit."""
    rows = ["..ggggggg..", ".ggOOOOogg.", "ggOOOooooug", "goooooooouug", "gguooouuugg", ".ggguuuggg.", "...ggggg..."]
    return _dots([row.ljust(12, ".")[:12] for row in rows], {"g": rim, "O": colours[2], "o": colours[1], "u": colours[0]})


def _shut(asleep: np.ndarray) -> np.ndarray:
    """The same with its eyes closed: a lit line is left of each."""
    out = asleep.copy()
    bright = np.all(np.abs(asleep[..., :3] - np.array(waiting.EYE_LIGHT)) < 0.001, -1) & (asleep[..., 3] > 0)
    rows = np.flatnonzero(bright.any(1))
    line = (rows[0] + rows[-1]) // 2 + 1
    out[bright] = [*waiting.DARK, 1.0]
    row = bright.any(0)
    out[line, row] = [*(np.array(waiting.EYE_LIGHT) * 0.6), 1.0]
    return out


def _bridge() -> np.ndarray:
    """The planks as they lie over the shaft: painted on two grounds, what hides both is the bridge."""
    grounds = []
    for level in (0.0, 1.0):
        canvas = Canvas()
        canvas.day[:] = level
        shaft.bridge(canvas)
        grounds.append(canvas.day)
    hides = np.abs(grounds[0] - grounds[1]).max(-1) < 0.01
    sprite = np.zeros((HIGH, WIDE, 4))
    sprite[hides] = np.concatenate([grounds[0][hides], np.ones((hides.sum(), 1))], 1)
    return trimmed(sprite)


def _wizard() -> np.ndarray:
    """His shadow, as it passes the window: the hat, the nose, the beard."""
    y, x = np.mgrid[0:22, 0:18] + 0.5
    hat = (y < 9) & (np.abs(x - 9 - (9 - y) * 0.35) < 0.6 + y * 0.42)
    brim = ((x - 9) / 8.5) ** 2 + ((y - 9.4) / 1.3) ** 2 < 1
    head = ((x - 9) / 4.0) ** 2 + ((y - 12.5) / 4.0) ** 2 < 1
    nose = ((x - 4.6) / 2.2) ** 2 + ((y - 12.2) / 1.1) ** 2 < 1
    beard = (y > 13) & (np.abs(x - 8.4) < 4.4 - (y - 13) * 0.35)
    out = np.zeros((22, 18, 4))
    out[hat | brim | head | nose | beard] = [*rgb("#5a2418"), 1.0]
    return out


def _gull(frame: int) -> np.ndarray:
    """Far off over the sea: two wings up, level, down."""
    up = (4.0, 0.0, -3.0)[frame]
    y, x = np.mgrid[0:11, 0:17] + 0.5
    away = np.abs(x - 8.5) / 8.0
    wing = 5.5 - up * np.sin(away * 2.2)
    out = np.zeros((11, 17, 4))
    held = np.abs(y - wing) < 1.3 * (1 - away) + 0.35
    out[held] = [*rgb("#cfd6ea"), 1.0]
    out[held & (y > wing + 0.4)] = [*rgb("#7d86ac"), 1.0]
    return out


def _flag(frame: int) -> np.ndarray:
    """A long pennant from a tower's point, blowing."""
    y, x = np.mgrid[0:12, 0:26] + 0.5
    middle = 5.5 + 1.9 * np.sin(x / 3.6 - frame * np.pi / 2) * np.clip(x / 12, 0, 1)
    held = np.abs(y - middle) < 3.4 * (1 - x / 27)
    light = 0.55 + 0.4 * np.cos(x / 3.6 - frame * np.pi / 2)
    out = np.zeros((12, 26, 4))
    colours = ramp("#5a2030", "#a8323a", "#e0596a")[np.clip(np.floor(light * 3), 0, 2).astype(int)]
    out[held] = np.concatenate([colours[held], np.ones((held.sum(), 1))], 1)
    return out
