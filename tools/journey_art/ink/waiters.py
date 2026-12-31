# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Who waits on the road, as he sees them: a blot with eyes until they are met; once beaten, drawn from life in ink and
wash, lying where they fell with a plaster on. All are told round the point of the road they stand at."""

from __future__ import annotations

import math
from typing import Callable

import numpy as np

from .. import waiting
from ..paint import HIGH, WIDE, rgb
from .sheet import INK, Point, Sheet, moved, oval, shape, spread

# Where they are drawn, to be cut out: a spot of the empty sheet.
AT_X, AT_Y = 640, 360
WOOD, DARK_WOOD, BONE = "#c07848", "#8a4c34", "#f4ecf8"


def _points(told: list[Point]) -> list[Point]:
    return [(AT_X + x, AT_Y + y) for x, y in told]


# --- not yet met --------------------------------------------------------------------------------------


def blot(s: Sheet, name: str) -> np.ndarray:
    """The blot, its eyes left out; the pixels of its eyes are given back."""
    s.begin(0, 800 + len(name) * 7)
    figure = waiting.dark(waiting.figure(name))
    high, wide = figure.shape[:2]
    box = np.s_[AT_Y - high:AT_Y, AT_X - wide // 2:AT_X - wide // 2 + wide]
    held, look = np.zeros((HIGH, WIDE), bool), np.zeros((HIGH, WIDE))
    held[box] = figure[..., 3] > 0
    look[box] = figure[..., :3].max(-1)
    columns = np.flatnonzero(held.any(0))
    with s.pen() as pen:  # it ran, and it was flicked from the nib
        for _ in range(6):
            x = int(s.rng.choice(columns))
            y = float(np.flatnonzero(held[:, x]).max())
            long = s.rng.uniform(4, 13)
            pen.line([(x, y - 3), (x, y + long)], 2.2, False, 0.1)
            pen.dot(x, y + long, 1.5)
        for _ in range(12):
            angle, far = s.rng.uniform(0, math.tau), s.rng.uniform(28, 38)
            y = AT_Y - 26 + far * math.sin(angle)
            pen.dot(AT_X + far * math.cos(angle), min(y, AT_Y + 6), s.rng.choice([0.5, 1.0, 1.5, 2.0]))
    s.put(spread(held), INK)
    # Thinner where the ink dried first.
    s.put(held & ~moved(held, 2, 2) & ~(look > 0.5), rgb("#4a3a78"))
    return held & (look > 0.5)


# --- beaten ---------------------------------------------------------------------------------------------


def _crossed(s: Sheet, x: float, y: float, r: float = 4.0) -> None:
    with s.pen() as pen:
        for a, b in ((-1, 1), (1, -1)):
            pen.line([(AT_X + x - r, AT_Y + y + a * r), (AT_X + x + r, AT_Y + y + b * r)], 2, False, 0.3)


def _plaster(s: Sheet, x: float, y: float) -> None:
    for turn in (0.6, -0.8):
        dx, dy = 8 * math.cos(turn), 8 * math.sin(turn)
        nx, ny = -dy * 0.38, dx * 0.38
        s.fill(shape(_points([(x - dx + nx, y - dy + ny), (x + dx + nx, y + dy + ny), (x + dx - nx, y + dy - ny), (x - dx - nx, y - dy - ny)])), "#ffb890", 0.8, 5, 0.6)
    with s.pen("#a85840") as pen:
        for dx, dy in ((-1, -1), (1.5, 1), (1, -1.5)):
            pen.dot(AT_X + x + dx, AT_Y + y + dy, 0.4)


def _broom(s: Sheet) -> None:
    straw = [(-38, -36), (-10, -41), (-6, -8), (-22, -2), (-28, -6), (-33, 0),
             (-35, -8), (-42, -7), (-39, -16), (-46, -19), (-39, -26), (-45, -30)]
    s.fill(shape(_points([(16, -30), (40, -39), (42, -33), (18, -23)])), DARK_WOOD, 0.9, 1)  # its stick
    s.fill(shape(_points([(-12, -44), (-4, -46), (3, -6), (-5, -3)])), BONE, 0.4, 2, 0.8)
    s.fill(shape(_points(straw)), "#ffc838", 0.95, 3, heavy=(0, 1))
    with s.pen("#a86820") as pen:
        for i in range(7):
            pen.line(_points([(-9 + i * 0.4, -38 + i * 5), (-26, -34 + i * 4.8), (-38 + i, -31 + i * 4.4)]), 1.4)
    s.fill(shape(_points([(-3, -46), (17, -50), (24, -8), (4, -4)]), False), WOOD, 0.9, 4, heavy=(1, 0))
    with s.pen(rgb("#6a3424")) as pen:
        for x in (4, 13):
            pen.line(_points([(x - 2, -44), (x + 1, -28), (x + 4, -9)]), 1)
    s.outline(oval(AT_X + 42, AT_Y - 37, 5, 5))
    _crossed(s, 7, -35)
    _crossed(s, 12, -18)
    _plaster(s, 19, -44)


def _mourner(s: Sheet) -> None:
    veil = [(36, -20), (31, -38), (14, -45), (-6, -38), (-22, -40), (-44, -34), (-38, -26),
            (-46, -18), (-37, -12), (-41, -2), (-24, -5), (-14, 0), (-2, -4), (12, 0), (28, -4)]
    s.fill(shape(_points(veil), True), "#48d8d8", 0.9, 1, heavy=(0, 1))
    with s.pen("#1c7c8c") as pen:
        for line in ([(-38, -33), (-18, -32), (0, -28)], [(-42, -18), (-20, -21), (-2, -20)], [(-36, -5), (-18, -10), (0, -10)], [(26, -7), (32, -18)]):
            pen.line(_points(line), 1.8)
    s.fill(shape(_points([(-52, -23), (0, -25), (0, -18), (-52, -15)])), BONE, 0.4, 2, 0.9)
    s.fill(oval(AT_X + 13, AT_Y - 23, 20, 20), BONE, 0.5, 3, 0.9, (1, 1))
    s.put(oval(AT_X + 13, AT_Y - 23, 14, 14), INK)
    with s.pen("#80f0f0") as pen:
        for y in (-29, -17):
            pen.line(_points([(8, y - 3), (13, y), (18, y - 2)]), 2.2, wobble=0.2)
    _plaster(s, 27, -38)


def _castaway(s: Sheet) -> None:
    top = [(4, -58), (22, -52), (36, -36), (40, -18), (34, 0), (26, -4), (24, -14), (17, -20), (18, -31), (10, -38), (11, -48)]
    s.fill(shape(_points([(-40, -10), (-20, -18), (-18, -11), (-38, -3)])), BONE, 0.4, 1, 0.9)
    shade = shape(_points(top))
    s.fill(shade, "#fff4ec", 0.6, 2, 0.9)
    for stripe in ([(22, -52), (31, -44), (18, -31), (10, -38)], [(36, -36), (40, -18), (24, -14), (18, -26)]):
        part = shape(_points(stripe)) & shade
        s.wash(part, "#f05828", 0.95, 3, 0.25, 0.2, (0, 0))
        s.outline(part)
    s.outline(shade, heavy=(1, 0))
    s.put(oval(AT_X + 39, AT_Y - 34, 3.6, 3.6), INK)
    s.put(oval(AT_X + 39, AT_Y - 34, 2.4, 2.4), "#ffc838")
    s.fill(oval(AT_X - 5, AT_Y - 18, 18, 17), WOOD, 0.95, 4, heavy=(0, 1))
    with s.pen("#6a3424") as pen:
        for y in (-29, -8):
            pen.line(_points([(-16, y), (-6, y - 2), (6, y + 1)]), 1.2)
    for leaf in ([(-26, -38), (-14, -34), (-20, -28)], [(12, -10), (22, -6), (13, 0)]):
        s.fill(shape(_points(leaf)), "#6cc048", 0.95, 5)
    _crossed(s, -11, -19)
    _crossed(s, 4, -21)
    _plaster(s, 29, -10)


def _shears(s: Sheet) -> None:
    for blade in ([(6, -26), (34, -48), (42, -45), (40, -39), (14, -18)], [(8, -26), (44, -22), (48, -16), (42, -12), (8, -16)]):
        s.fill(shape(_points(blade)), "#d8dcf8", 0.7, 1, 0.9, (0, 1))
    with s.pen() as pen:
        pen.line(_points([(16, -27), (36, -42)]), 1, False)
        pen.line(_points([(18, -20), (42, -17)]), 1, False)
    for x, y in ((-34, -36), (-26, -11)):
        loop = oval(AT_X + x, AT_Y + y, 12, 11.5) & ~oval(AT_X + x, AT_Y + y, 5.5, 5)
        s.fill(loop, DARK_WOOD, 0.95, 2, heavy=(1, 0))
    for x, y in ((-7, -34), (0, -13)):
        s.fill(oval(AT_X + x, AT_Y + y, 13, 12), WOOD, 0.95, 3, heavy=(0, 1))
        _crossed(s, x, y, 4.6)
    s.put(oval(AT_X - 14, AT_Y - 23, 5, 5), INK)
    s.put(oval(AT_X - 14, AT_Y - 23, 3.6, 3.6), "#ffc838")
    _plaster(s, 28, -30)


def _stray(s: Sheet) -> None:
    s.fill(shape(_points([(-32, -7), (-9, -11), (-12, -6), (-6, -4), (-10, 0), (-32, 0)])), DARK_WOOD, 0.95, 1)  # snapped off
    head = [(-6, -14), (-10, -30), (-22, -44), (-2, -38), (6, -52), (13, -38), (34, -42), (27, -26), (28, -10), (18, -1), (2, -2)]
    s.fill(shape(_points(head)), WOOD, 0.95, 2, heavy=(1, 0))
    with s.pen("#6a3424") as pen:
        for line in ([(-4, -32), (10, -36), (24, -33)], [(-4, -10), (8, -7), (22, -10)]):
            pen.line(_points(line), 1.3)
    s.fill(shape(_points([(18, -2), (26, -10), (36, -5), (30, 1)])), "#f06030", 0.95, 3)
    _crossed(s, 3, -22, 4.4)
    _crossed(s, 18, -20, 4.4)
    _plaster(s, 20, -36)


# How each is drawn, and the middle of the stars that go round it.
BEATEN: dict[str, tuple[Callable[[Sheet], None], Point]] = {
    "broom": (_broom, (8, -58)), "mourner": (_mourner, (12, -55)), "castaway": (_castaway, (-10, -46)), "shears": (_shears, (-6, -56)), "stray": (_stray, (4, -58)),
}


def beaten(s: Sheet, name: str) -> None:
    s.begin(0, 850 + len(name))
    s.hatch(oval(AT_X, AT_Y, 42, 5), 15, 3, 1, INK, 0.9, 0.1)
    BEATEN[name][0](s)
