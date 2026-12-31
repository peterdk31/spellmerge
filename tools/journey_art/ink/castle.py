# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The wizard's castle on its rock: as he has planned it, in construction lines, and as he inks it at last, with the
hat its great tower wears. Its window and the room with the hole in the carpet he drew first of all, and in ink."""

from __future__ import annotations

from typing import NamedTuple

import numpy as np

from .. import plan
from ..paint import X, Y, curve
from .sheet import INK, PENCIL, Point, Sheet, block, noise, oval, rim, ring, shape, star


class Tower(NamedTuple):
    x: float
    wide: float
    top: float
    foot: float
    roof: float  # how high its roof stands (0: battlements)
    colour: str


BEHIND = (Tower(748, 34, 128, 286, 66, "#2f8fc8"), Tower(546, 26, 116, 240, 50, "#c84878"), Tower(656, 32, 104, 240, 0, ""))
BEFORE = (Tower(500, 38, 158, 272, 58, "#2f8fc8"), Tower(696, 42, 168, 270, 0, ""))
MIDDLE = 600.0
WINDOW_Y = 143.0
ROCK = [(428, 344), (446, 302), (468, 268), (500, 250), (600, 247), (690, 250), (738, 256),
        (772, 272), (796, 300), (812, 344), (760, 352), (700, 350), (672, 380), (662, 430), (664, 500)]
ROCK_BACK = [(600, 510), (536, 500), (534, 440), (506, 420), (470, 372), (428, 344)]
HAT = [(562, 104), (572, 78), (576, 48), (592, 20), (628, 7), (660, 14), (668, 42), (652, 30), (630, 32), (622, 52), (630, 78), (640, 104)]
HAT_STARS = ((608, 64, 6), (590, 54, 4), (616, 40, 3))
STONE = "#c4b0ec"


def castle(s: Sheet) -> None:
    s.begin(plan.CASTLE, 301)
    rock = shape(curve([*ROCK, *ROCK_BACK], 3)) & ~((Y > plan.CREST) & (X < 548))
    keep = (np.abs(X - MIDDLE) < 35 + 5 * np.clip((Y - 200) / 54, 0, 1) ** 2) & (Y > 100) & (Y < 256)
    hat, brim = shape(curve(HAT, 3)), oval(599, 105, 60, 8)
    if s.sketches:
        _planned(s, rock, keep, hat | brim)
    else:
        _built(s, rock, keep, hat, brim)
    s.begin(plan.CASTLE, 302, True)
    _window(s)
    _room(s)


def _tower_shape(t: Tower) -> tuple[np.ndarray, np.ndarray]:
    walls = block(t.x - t.wide / 2, t.top, t.x + t.wide / 2, t.foot)
    roof = shape(_roof_line(t)) if t.roof else shape(_battlements(t))
    return walls, roof


def _roof_line(t: Tower) -> list[Point]:
    return [(t.x - t.wide / 2 - 6, t.top + 3), (t.x + 2, t.top - t.roof), (t.x + t.wide / 2 + 6, t.top + 3)]


def _battlements(t: Tower) -> list[Point]:
    left, step = t.x - t.wide / 2 - 4, (t.wide + 8) / 5
    line: list[Point] = []
    for i in range(5):
        x = left + step * i
        line += [(x, t.top - 2), (x, t.top - 9), (x + step * 0.55, t.top - 9), (x + step * 0.55, t.top - 2)]
    return [*line, (t.x + t.wide / 2 + 4, t.top - 2), (t.x + t.wide / 2 + 4, t.top + 5), (left, t.top + 5), (left, t.top - 2)]


# --- in pencil --------------------------------------------------------------------------------------


def _planned(s: Sheet, rock: np.ndarray, keep: np.ndarray, hat: np.ndarray) -> None:
    s.bare(rock)
    with s.pen(PENCIL, rock) as pen:
        line = curve(ROCK, 4)
        for off in (0, 2):
            pen.sketch([(x + off, y + off) for x, y in line[::4]], 0.3, wobble=1.2)
        pen.sketch([(506, 420), (534, 440), (536, 500)], 0.2)
        for _ in range(60):
            x, y, r = s.rng.uniform(440, 800), s.rng.uniform(262, 490), s.rng.uniform(9, 20)
            pen.sketch([(x - r, y + 4), (x - r * 0.4, y - r * 0.6), (x + r * 0.7, y - r * 0.5), (x + r, y + 5)], 0.45, wobble=0.7)
    s.hatch(rock & (X > 690) & (Y > 300), 60, 7, 1, PENCIL, 0.8, 0.4)
    s.hatch(rock & (X > 628) & (Y > 360), 60, 6, 1, PENCIL, 0.8, 0.35)
    with s.pen("#8c7054") as pen:  # what he measured it out with
        pen.sketch([(600, 2), (600, 262)], 0.35)
        for t in (*BEHIND, *BEFORE):
            pen.sketch([(t.x, t.top - t.roof - 20), (t.x, t.foot + 12)], 0.42)
        for y in (100, 206, 254):
            pen.sketch([(462, y), (792, y + 1)], 0.45)
        for r in (37, 58):
            pen.sketch(ring(600, 104, r, count=30), 0.5, wobble=1)
        for x in (462, 738):
            pen.sketch([(x, 254), (600, -40)], 0.6)
        pen.sketch(ring(600, 250, 118, None, 3.2, 6.2, 40), 0.5)
    for t in BEHIND:
        _planned_tower(s, t)
    wall = block(490, 206, 710, 256)
    s.bare(wall)
    with s.pen(PENCIL) as pen:
        for off in (0, 1):
            pen.sketch([(490, 206 + off), (710, 206 + off)], 0.2)
        for x in range(492, 708, 11):
            pen.sketch([(x, 206), (x, 200), (x + 6, 200), (x + 6, 206)], 0.2, smooth=False, wobble=0.3)
    s.hatch(wall, 62, 8, 1, PENCIL, 0.7, 0.4)
    s.bare(keep)
    with s.pen(PENCIL) as pen:
        for off in (0, 2):
            pen.sketch([(565 + off, 102), (565 + off, 200), (560 + off, 254)], 0.12)
            pen.sketch([(635 - off, 102), (635 - off, 200), (640 - off, 254)], 0.05)
        for y in (182, 205):
            pen.sketch([(565, y), (600, y + 2), (635, y)], 0.1)
            pen.sketch([(565, y + 4), (600, y + 6), (635, y + 4)], 0.25)
    s.hatch(keep & (X > 608), 62, 4.2, 1, PENCIL, 0.9, 0.12)
    s.bare(hat)
    with s.pen(PENCIL) as pen:
        for off in (0.0, 1.6):
            pen.sketch([(x + off, y) for x, y in HAT], 0.06, wobble=0.7)
            pen.sketch([(x, y + off) for x, y in ring(599, 105, 60, 8, count=36)], 0.08)
        for y in (82, 90):
            pen.sketch([(567, y), (600, y + 4), (634, y - 2)], 0.1)
        for x, y, r in HAT_STARS:
            line = star(x, y, r, r * 0.4)
            pen.sketch([*line, line[0]], 0, smooth=False, wobble=0.2)
    s.hatch(hat & (X + Y * 0.35 > 640), 55, 4, 1, PENCIL, 0.95, 0.1)
    for t in BEFORE:
        _planned_tower(s, t)


def _planned_tower(s: Sheet, t: Tower) -> None:
    walls, roof = _tower_shape(t)
    s.bare(walls | roof)
    left, right = t.x - t.wide / 2, t.x + t.wide / 2
    with s.pen(PENCIL) as pen:
        for off in (0, 1.5):
            pen.sketch([(left + off, t.top), (left, t.foot)], 0.22)
            pen.sketch([(right - off, t.top), (right, t.foot)], 0.12)
        line = _roof_line(t) if t.roof else _battlements(t)
        pen.sketch([*line, line[0]], 0.15, smooth=False, wobble=0.4)
        for y in range(int(t.top + 20), int(t.foot - 12), 30):
            pen.sketch([(t.x + 1, y), (t.x + 1, y + 9)], 0)
    s.hatch(walls & (X > t.x + t.wide * 0.16), 62, 5, 1, PENCIL, 0.85, 0.2)


# --- in ink -----------------------------------------------------------------------------------------


def _built(s: Sheet, rock: np.ndarray, keep: np.ndarray, hat: np.ndarray, brim: np.ndarray) -> None:
    _rock(s, rock)
    for t in BEHIND:
        _tower(s, t)
    wall = block(490, 206, 710, 256)
    for x in range(492, 708, 11):
        wall |= block(x, 200, x + 6, 208)
    s.bare(wall, 0.7)
    s.wash(wall, STONE, 0.6, 310, 0.3, 0.2, (1, 1))
    _bricks(s, wall)
    s.outline(wall, heavy=(0, 1))
    s.hatch(wall & (Y > 236), 62, 4, 1, INK, 0.8, 0.3)
    for x in (524, 676):  # arches, a light in each
        _lit_window(s, x, 232, 5, 9)
    for x in (560, 642):
        _banner(s, x, 208)
    s.bare(keep, 0.75)
    s.wash(keep, "#e0c4e8", 0.55, 311, 0.3, 0.25, (1, 1))
    s.wash(keep & (X > 616), "#8c78d0", 0.6, 312, 0.3, 0.2, (0, 0))
    _bricks(s, keep)
    s.outline(keep, heavy=(1, 0))
    s.hatch(keep & (X > 614), 62, 4.2, 1, INK, 0.9, 0.12)
    with s.pen() as pen:
        for y in (182, 187, 205):
            pen.line([(565, y), (600, y + 2), (635, y)], 1.6)
    _hat(s, hat, brim)
    for t in BEFORE:
        _tower(s, t)


def _rock(s: Sheet, rock: np.ndarray) -> None:
    s.bare(rock, 0.55)
    s.wash(rock, "#9c98d8", 0.75, 303, 0.5, 0.25, (1, 0))
    s.wash(rock & (Y > 300 + 50 * noise(X / 40, 0, 304, 2)), "#6c78c0", 0.6, 305, 0.4, 0.2, (0, 0))
    s.wash(rock & (Y < 268 + 22 * noise(X / 18, 0, 306, 2)), "#7cc070", 0.8, 307, 0.4, 0.3, (0, 0))
    with s.pen(clip=rock) as pen:
        pen.line(curve(ROCK, 8), 2.6, wobble=1)
        pen.line(ROCK_BACK[1:], 2.4)
        for _ in range(64):
            x, y, r = s.rng.uniform(440, 800), s.rng.uniform(272, 490), s.rng.uniform(9, 20)
            pen.line([(x - r, y + 4), (x - r * 0.4, y - r * 0.6), (x + r * 0.7, y - r * 0.5), (x + r, y + 5)], 1.6)
            if r > 13:
                pen.line([(x + r * 0.2, y - r * 0.4), (x + r * 0.1, y + r * 0.6)], 1.2)
    s.hatch(rock & (X > 690) & (Y > 300), 60, 4.4, 1, INK, 0.9, 0.2)
    s.hatch(rock & (X > 628) & (Y > 360), 60, 4, 1, INK, 0.9, 0.15)
    s.hatch(rock & (X < 500) & (Y > 330), 118, 6, 1, INK, 0.7, 0.35)
    with s.pen("#2c5a3c", rock) as pen:
        for _ in range(70):
            x, y = s.rng.uniform(450, 800), s.rng.uniform(256, 276)
            pen.line([(x, y), (x + s.rng.uniform(-3, 3), y - s.rng.uniform(4, 8))], 1, False, 0.2)


def _bricks(s: Sheet, held: np.ndarray) -> None:
    joints = ((np.mod(X + np.floor(Y / 7) * 6, 13) < 1.1) | (np.mod(Y, 7) < 1)) & (noise(X / 7, Y / 5, 320, 2) > 0.58)
    s.put(held & joints, "#5c4a7c", 0.8)


def _lit_window(s: Sheet, x: float, y: float, half: float, high: float) -> None:
    pane = block(x - half, y - high * 0.4, x + half, y + high) | (oval(x, y - high * 0.4, half, half) & (Y <= y - high * 0.4))
    s.put(rim(pane) | pane, INK)
    s.put(pane & ~rim(pane), "#ffb830")
    s.put(pane & ~rim(pane) & (Y > y + high * 0.35), "#ffe890")


def _banner(s: Sheet, x: float, y: float) -> None:
    s.fill(shape([(x - 6, y), (x + 6, y), (x + 6, y + 30), (x, y + 24), (x - 6, y + 30)]), "#d8303c", 0.95, 330)
    s.put(shape(star(x, y + 11, 4.4, 1.9)), "#ffd050")


def _tower(s: Sheet, t: Tower) -> None:
    walls, roof = _tower_shape(t)
    s.bare(walls | roof, 0.7)
    s.wash(walls, STONE, 0.65, t.x, 0.3, 0.25, (1, 1))
    s.wash(walls & (X > t.x + t.wide * 0.1), "#7c74cc", 0.6, t.x + 1, 0.3, 0.2, (0, 0))
    _bricks(s, walls)
    s.outline(walls, heavy=(1, 0), sides=((1, 0), (-1, 0)))
    s.hatch(walls & (X > t.x + t.wide * 0.12), 62, 4, 1, INK, 0.9, 0.12)
    if not t.roof:
        s.wash(roof, STONE, 0.6, t.x + 2, 0.3, 0.2, (0, 0))
        s.outline(roof, heavy=(0, 1))
    else:
        s.wash(roof, t.colour, 0.95, t.x + 3, 0.35, 0.3, (0, 0))
        with s.pen(clip=roof) as pen:
            for down in range(8, int(t.roof), 9):  # rows of slates
                half = (t.wide / 2 + 6) * down / t.roof
                pen.line([(t.x + 1 - half, t.top - t.roof + down), (t.x + 1, t.top - t.roof + down + 3), (t.x + 1 + half, t.top - t.roof + down)], 1.1)
        s.outline(roof, heavy=(1, 0))
        s.hatch(roof & (X > t.x + 5), 70, 3.4, 1, INK, 0.95, 0.1)
        _pennant(s, t.x + 2, t.top - t.roof)
    for y in range(int(t.top + 24), int(t.foot - 26), 34):
        _lit_window(s, t.x - 2, y, 3.6, 7)


def _pennant(s: Sheet, x: float, y: float) -> None:
    s.fill(shape([(x, y - 17), (x + 20, y - 14), (x + 14, y - 11), (x + 21, y - 7), (x, y - 7)]), "#e84838", 0.95, 331)
    with s.pen() as pen:
        pen.line([(x, y + 3), (x, y - 19)], 1.8, False, 0.2)


def _hat(s: Sheet, hat: np.ndarray, brim: np.ndarray) -> None:
    s.bare(hat | brim, 0.7)
    s.wash(hat | brim, "#6a44d0", 0.92, 312, 0.4, 0.3, (0, 0))
    s.wash(hat & (X + Y * 0.35 > 632), "#4a3cb0", 0.8, 313, 0.3, 0.3, (0, 0))
    band = hat & (Y > 82 + 0.05 * (X - 600)) & (Y < 93)
    s.fill(band, "#f0a828", 0.95, 314)
    for x, y, r in HAT_STARS:
        s.put(shape(star(x, y, r * 1.35, r * 0.56)), "#ffd860")
    s.outline(hat, heavy=(1, 0))
    s.outline(brim, heavy=(0, 1))
    with s.pen(clip=hat) as pen:
        for line in ([(578, 60), (596, 66), (612, 62)], [(588, 34), (602, 40), (620, 34)], [(632, 12), (640, 22), (650, 24)]):
            pen.line(line, 1.3)
    s.hatch(hat & (X + Y * 0.35 > 640), 55, 3.6, 1, INK, 0.95, 0.1)
    s.hatch(brim & (Y > 106), 0, 3, 1, INK, 0.9, 0.2)


# --- what was there first -----------------------------------------------------------------------------


def _window(s: Sheet) -> None:
    far = np.hypot(X - MIDDLE, Y - WINDOW_Y)
    for r, colour in ((30, "#ffe088"), (23, "#ffcc48")):
        s.put((far < r - 6 * noise(X / 5, Y / 5, 9, 2)) & (far > 11), colour, 0.6)
    s.put(far < 13, INK)
    s.put(far < 10.5, "#ffc23c")
    s.put(far < 6.5, "#fff0a0")
    s.put((far < 10.5) & ((np.abs(X - MIDDLE) < 1) | (np.abs(Y - WINDOW_Y) < 1)), INK)


def _room(s: Sheet) -> None:
    """The room with the hole in its carpet, cut open."""
    room = (np.abs(X - MIDDLE) < 45) & (Y < 255) & ((Y > 222) | oval(MIDDLE, 222, 45, 15))
    s.bare(room, 0.7)
    s.wash(room, "#ffd890", 0.7, 9, 0.2, 0.3, (0, 0))
    s.outline(room, heavy=(1, 1), sides=((1, 0), (-1, 0), (0, -1)))
    with s.pen(clip=room) as pen:  # shelves of books, his chair
        for left, right, y in ((560, 584, 228), (560, 584, 240), (616, 630, 226)):
            pen.line([(left, y), (right, y)], 1.4, False, 0.2)
        pen.line([(632, 254), (632, 238), (639, 232), (646, 238)], 1.4)
    for i, colour in enumerate(("#c83a30", "#2f8f94", "#e8a82c", "#5a4a94", "#5c9450", "#c83a30", "#2f8fc8", "#e8a82c", "#8a3fb0", "#2f8f94")):
        row = i // 5
        x = 562 + (i % 5) * 4
        s.put(block(x, 240 + row * -12 - 5 - i * 7 % 4, x + 3, 240 + row * -12), colour)
    rug = room & (Y > 246) & (np.abs(X - MIDDLE) < 41)
    s.wash(rug, "#d82838", 0.95, 10, 0.2, 0.2, (0, 0))
    s.put(oval(MIDDLE, 253, 24, 5), INK)
    with s.pen() as pen:
        pen.line([(556, 256), (644, 256)], 2.2, False, 0.3)

