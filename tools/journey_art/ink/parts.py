# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lives on the map or lies on it, each a small picture of its own with its anchor: the point of it that is put
where it stands (a waiter's foot, the quill's nib); what has one place in the picture is anchored at the picture's corner."""

from __future__ import annotations

import math
from typing import Callable

import numpy as np

from ..atlas import packed
from ..paint import HIGH, WIDE, X, Y, curve, ramp, rgb
from . import shaft, waiters
from .raster import Marks, box_of
from .sheet import INK, RED, Point, Sheet, block, noise, oval, rim, shape, spread, star

Sprite = tuple[np.ndarray, float, float]
AT: Point = (float(waiters.AT_X), float(waiters.AT_Y))
# The pale rim that keeps a small thing clear of what is drawn under it.
HALO = rgb("#fbeecb")
PLAIN = np.broadcast_to(rgb("#f6e6c4"), (HIGH, WIDE, 3))
CANDLE_X = 58.0
POT: Point = (1222.0, 64.0)


def atlas() -> tuple[np.ndarray, dict[str, list[float]]]:
    """The parts' picture, and where each lies in it: x, y, wide, high, and its anchor from its top left."""
    sprites = _sprites()
    sheet, places = packed({name: sprite[0] for name, sprite in sprites.items()}, 512)
    return sheet, {name: [*places[name], round(sprites[name][1], 1), round(sprites[name][2], 1)] for name in places}


def _sprites() -> dict[str, Sprite]:
    out = {"candle": _candle(), "pot": _pot(), **_quill()}
    out["bridge"] = _drawn(shaft.bridge)
    for name in shaft.LOST:
        out[f"lost_{name}"] = _drawn(lambda s, name=name: shaft.lost(s, name))
    for name in waiters.BEATEN:
        s = Sheet(PLAIN)
        eyes = waiters.blot(s, name)
        held = spread(s.touched)
        s.look[held & ~s.touched] = HALO
        out[f"{name}_blot"] = _cut(s.look, held, AT)
        eye_look = np.where(rim(eyes)[..., None], rgb("#ffa820"), rgb("#ffdc50"))
        out[f"{name}_eyes"] = _cut(eye_look, eyes, AT)
        out[f"{name}_beaten"] = _drawn(lambda s, name=name: waiters.beaten(s, name), AT, 2)
    for kind in range(4):
        out[f"dash_{kind}"] = _dash(kind)
        out[f"dot_{kind}"] = _dot(kind)
    out["moth"], out["star"] = _moth(), _star()
    out["mote"] = (np.array([[[*rgb("#c8fff0"), 1.0]] * 2] * 2), 1.0, 1.0)
    return out


def _cut(look: np.ndarray, held: np.ndarray, anchor: Point = (0.0, 0.0)) -> Sprite:
    box = box_of(held, 0)
    if box is None:
        raise ValueError("nothing drawn")
    return np.concatenate([look[box], held[box][..., None]], -1), anchor[0] - box[1].start, anchor[1] - box[0].start


def _drawn(draw: Callable[[Sheet], None], anchor: Point = (0.0, 0.0), halo: int = 0) -> Sprite:
    s = Sheet(PLAIN)
    draw(s)
    held = spread(s.touched, halo)
    s.look[held & ~s.touched] = HALO
    return _cut(s.look, held, anchor)


def _dash(kind: int) -> Sprite:
    """A dash of the way walked, in red, lying to the right."""
    s = Sheet(PLAIN)
    s.begin(0, 900 + kind)
    with s.pen(RED) as pen:
        pen.line([(AT[0] - 4.5, AT[1] + (kind % 2) * 0.6), (AT[0] + 4.5, AT[1])], 4, False, 0.45, False, press=0.2)
    held = spread(s.touched)
    s.look[held & ~s.touched] = HALO
    return _cut(s.look, held, AT)


def _dot(kind: int) -> Sprite:
    s = Sheet(PLAIN)
    s.begin(0, 920 + kind)
    with s.pen("#4a2a30") as pen:
        pen.dot(*AT, 1.5 if kind % 2 else 1.0)
        pen.line([(AT[0] - 1, AT[1]), (AT[0] + 1.5 + kind % 3, AT[1] + 1)], 2, False, 0.2)
    return _cut(s.look, s.touched, AT)


def _star() -> Sprite:
    s = Sheet(PLAIN)
    spark = shape(star(*AT, 5.5, 2.5))
    s.put(spread(spark), INK)
    s.put(spark, "#ffd040")
    return _cut(s.look, s.touched, AT)


def _moth() -> Sprite:
    """One wing, its body at the left."""
    s = Sheet(PLAIN)
    s.put(shape([(640, 360), (645, 354), (649, 354), (648, 360), (644, 362), (645, 366), (641, 364)]), "#c89858")
    s.put(shape([(641, 360), (645, 356), (647, 356), (646, 359)]), "#ffe8b0")
    s.outline(s.touched.copy(), "#5a3a30")
    return _cut(s.look, s.touched, (640.0, 360.0))


def _lay(look: np.ndarray, held: np.ndarray, colours: np.ndarray, level: np.ndarray) -> None:
    look[held] = colours[np.clip(level, 0, len(colours) - 1).astype(int)][held]


def _candle() -> Sprite:
    """On its brass dish at the sheet's corner, half burnt down; its flame is drawn live."""
    x, look = CANDLE_X, np.zeros((HIGH, WIDE, 3))
    dish = oval(x, 104, 36, 9)
    _lay(look, dish, ramp("#6a4a24", "#a87830", "#e0b048", "#ffe08c"), 2.6 - (X - x) / 22 - (Y - 104) / 7)
    look[oval(x, 102, 28, 6)] = rgb("#6a4a24")
    body = block(x - 11, 36, x + 11, 104) | oval(x, 102, 17, 5)
    for dx, long in ((-10, 34), (-4, 20), (7, 46), (12, 26)):
        body |= block(x + dx - 3, 40, x + dx + 3, 44 + long) | oval(x + dx, 44 + long, 3.6, 3.6)
    wax = 3.4 - np.abs(X - x + 3) / 6 - (Y - 36) / 60 + noise(X / 3, Y / 9, 321, 2) - 0.5
    _lay(look, body, ramp("#c08a78", "#ecc49c", "#fbe8c0", "#fffbe6"), np.maximum(wax, 0))
    look[oval(x, 39, 9, 3)] = rgb("#fff6c8")
    look[block(x - 1, 30, x + 1, 39)] = INK
    held = spread(dish) | spread(body) | block(x - 1, 30, x + 1, 39)
    look[(spread(body) & ~body) | (spread(dish) & ~dish & ~body)] = INK
    return _cut(look, held)


def _pot() -> Sprite:
    x, y = POT
    look = np.zeros((HIGH, WIDE, 3))
    glass = shape([(x - 24, y + 24), (x - 27, y + 4), (x - 14, y - 10), (x + 14, y - 10), (x + 27, y + 4), (x + 24, y + 24)])
    glass |= oval(x, y + 24, 24, 6) | block(x - 11, y - 20, x + 11, y - 8)
    _lay(look, glass, ramp("#1c1440", "#342870", "#5848a8", "#a8a0f0"), np.maximum(2.2 - (X - x + 14) / 14 - (Y - y) / 40, 0))
    look[shape([(x - 20, y + 16), (x - 22, y + 4), (x - 17, y), (x - 15, y + 16)])] = rgb("#d0d8ff")
    look[oval(x, y - 20, 14, 4)] = rgb("#b8a4e0")
    look[oval(x, y - 20, 10, 2.6)] = INK
    held = spread(glass | oval(x, y - 20, 14, 4))
    look[held & ~(glass | oval(x, y - 20, 14, 4))] = INK
    return _cut(look, held)


def _quill() -> dict[str, Sprite]:
    """A heron's feather dyed violet, its nib at the anchor; and its shadow, alone."""
    nib, tip = np.array([600.0, 500.0]), np.array([688.0, 344.0])
    long = float(np.hypot(*(tip - nib)))
    way = (tip - nib) / long
    side = np.array([-way[1], way[0]])

    def spine(u: float) -> np.ndarray:
        return nib + way * u * long + side * (-14 * math.sin(u * math.pi * 0.9) * u)

    def half(u: float, most: float) -> float:
        return most * math.sin(min(max((u - 0.30) / 0.70, 0.0), 1.0) ** 0.62 * math.pi) ** 0.75

    steps = np.linspace(0.30, 0.999, 30)
    left = [tuple(spine(u) + side * (half(u, 17) + (3.2 if i % 5 == 0 else 0))) for i, u in enumerate(steps)]
    right = [tuple(spine(u) - side * (half(u, 12) - (5 if i in (9, 17) else 0))) for i, u in enumerate(steps)]
    vane = shape([*left, *right[::-1]])
    marks = Marks()
    run = curve([tuple(spine(u)) for u in np.linspace(0.07, 1, 12)], 3)
    marks.line(run, np.linspace(3.4, 1, len(run) - 1))
    metal = shape([tuple(nib), tuple(spine(0.09) + side * 3.6), tuple(spine(0.13)), tuple(spine(0.09) - side * 3.6)])
    whole = vane | marks.mask | metal
    held = spread(whole)
    look = np.zeros((HIGH, WIDE, 3))
    look[held] = INK
    along = (X - nib[0]) * way[0] + (Y - nib[1]) * way[1]
    share = np.clip(along / long, 0, 1)
    across = (X - nib[0]) * side[0] + (Y - nib[1]) * side[1] + 14 * np.sin(share * math.pi * 0.9) * share
    barbs = (along - np.abs(across) * 0.9) / 3
    level = np.floor(1.2 - across / 8 + along / 110 + (noise(barbs, across / 40, 351, 2) - 0.5) * 2.2)
    _lay(look, vane, ramp("#6a3ca0", "#a060d8", "#d8a4f4", "#fff0ff"), np.maximum(level, 0))
    look[vane & (np.mod(barbs * 3, 9) < 1.1) & (np.abs(across) > 3) & (noise(X / 6, Y / 6, 352, 2) > 0.45)] = rgb("#5a2c80")
    look[marks.mask] = rgb("#fff4dc")
    look[marks.mask & (across > 0.6)] = rgb("#c0a088")
    look[metal] = rgb("#f0b030")
    look[metal & (along < 9)] = INK
    anchor = (float(nib[0]), float(nib[1]))
    return {"quill": _cut(look, held, anchor), "quill_shadow": _cut(np.zeros_like(look), held, anchor)}
