# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The sheet he draws on: old paper, the pen's lines and hatching, and washes of watered colour laid inside them. The
same strokes give the inked sheet and, `pencilled`, the one he has only sketched: `Sheet.begin` starts each place's
chance anew, so both hold the same lines.

A colour is a "#rrggbb" or three numbers 0..1, a mask a whole picture of booleans; places are in the picture's pixels."""

from __future__ import annotations

import math
from functools import lru_cache
from typing import Sequence

import numpy as np

from menu_art import draw

from ..paint import HIGH, WIDE, X, Y, curve, edge, inside, ramp, rgb
from .raster import Box, Marks, box_of

Point = tuple[float, float]
Colour = str | np.ndarray

INK, SEPIA, PENCIL = rgb("#1b1226"), rgb("#4a2a30"), rgb("#77604f")
RED, SOFT_INK, LIGHT = rgb("#a8242c"), rgb("#5a3a48"), rgb("#f6e2b6")
# The white he lays under a wash, so that it stays fresh on the brown paper.
GROUND = rgb("#fffaf0")
SIDES = ((1, 0), (-1, 0), (0, 1), (0, -1))

_tooth = np.random.default_rng(8).random((HIGH, WIDE))
# The paper's own tooth, which a wash catches on, and a second one beside it.
TOOTH = (_tooth + np.roll(_tooth, 1, 1)) / 2
GRAIN = np.random.default_rng(9).random((HIGH, WIDE)) * 0.5 + 0.25


def colour_of(colour: Colour) -> np.ndarray:
    return rgb(colour) if isinstance(colour, str) else np.asarray(colour)


def noise(x: np.ndarray | float, y: np.ndarray | float, seed: int, octaves: int) -> np.ndarray:
    """`layered_noise`; over the whole picture, what only changes along one side is worked out along that side."""
    x, y = np.asarray(x, float), np.asarray(y, float)
    if x.shape == (HIGH, WIDE) and y.shape in ((), (HIGH, WIDE)):
        y = np.broadcast_to(y, x.shape)
        if (x[0] == x[-1]).all() and (y[0] == y[-1]).all() and (x[0] == x[97]).all() and (y[0] == y[97]).all():
            return np.broadcast_to(draw.layered_noise(x[:1], y[:1], seed, octaves), x.shape)
        if (x[:, 0] == x[:, -1]).all() and (y[:, 0] == y[:, -1]).all() and (x[:, 0] == x[:, 97]).all() and (y[:, 0] == y[:, 97]).all():
            return np.broadcast_to(draw.layered_noise(x[:, :1], y[:, :1], seed, octaves), x.shape)
    return draw.layered_noise(x, np.broadcast_to(y, x.shape), seed, octaves)


@lru_cache(maxsize=None)
def _field(across: float, down: float, octaves: int) -> np.ndarray:
    return noise(X / across, Y / down, 17 + octaves, octaves).astype(np.float32)


def _cut(field: np.ndarray, box: Box, seed: int) -> np.ndarray:
    """A piece of `field` the size of `box`, another for every seed."""
    rows = (np.arange(box[0].start, box[0].stop) + seed * 131) % HIGH
    columns = (np.arange(box[1].start, box[1].stop) + seed * 257) % WIDE
    return field[rows[:, None], columns[None, :]]


def ring(x: float, y: float, rx: float, ry: float | None = None, start: float = 0.0, end: float = math.tau, count: int = 24) -> list[Point]:
    """Points round an oval, from angle `start` to `end`."""
    high = rx if ry is None else ry
    return [(x + rx * math.cos(a), y + high * math.sin(a)) for a in np.linspace(start, end, count)]


def star(x: float, y: float, long: float, short: float, points: int = 5) -> list[Point]:
    radii = (long, short)
    return [(x + radii[i % 2] * math.sin(i * math.pi / points), y - radii[i % 2] * math.cos(i * math.pi / points)) for i in range(points * 2)]


def oval(x: float, y: float, rx: float, ry: float) -> np.ndarray:
    out = np.zeros((HIGH, WIDE), bool)
    box = np.s_[max(int(y - ry) - 1, 0):max(int(y + ry) + 2, 0), max(int(x - rx) - 1, 0):max(int(x + rx) + 2, 0)]
    out[box] = ((X[box] - x) / rx) ** 2 + ((Y[box] - y) / ry) ** 2 < 1
    return out


def shape(points: Sequence[Point], smooth: bool = False) -> np.ndarray:
    """A polygon's pixels, or those inside a smooth line round through `points`."""
    return inside(curve([*points, points[0]], 3) if smooth else points)


def block(left: float, top: float, right: float, foot: float) -> np.ndarray:
    return shape([(left, top), (right, top), (right, foot), (left, foot)])


def rim(mask: np.ndarray, sides: Sequence[tuple[int, int]] = SIDES) -> np.ndarray:
    """The outermost pixels of `mask`."""
    box = box_of(mask)
    out = np.zeros_like(mask)
    if box is not None:
        for side in sides:
            out[box] |= edge(mask[box], *side)
    return out


def moved(mask: np.ndarray, dx: int, dy: int) -> np.ndarray:
    return np.roll(mask, (dy, dx), (0, 1))


def spread(mask: np.ndarray, by: int = 1) -> np.ndarray:
    for _ in range(by):
        mask = mask | moved(mask, 1, 0) | moved(mask, -1, 0) | moved(mask, 0, 1) | moved(mask, 0, -1)
    return mask


def _worn(mask: np.ndarray) -> np.ndarray:
    return mask & ~rim(mask)


def heights(line: np.ndarray, first: int, last: int, step: int, down: float = 0.0) -> list[Point]:
    """Points along a line told as a height for every column."""
    return [(x, float(line[min(max(x, 0), WIDE - 1)]) + down) for x in range(first, last, step)]


class Pen:
    """Strokes put down together, when the `with` they are drawn in ends."""

    def __init__(self, sheet: Sheet, colour: Colour, clip: np.ndarray | None, much: float) -> None:
        self.sheet, self.colour, self.clip, self.much = sheet, colour_of(colour), clip, much
        self.marks = Marks()

    def __enter__(self) -> Pen:
        return self

    def __exit__(self, *_: object) -> None:
        self.sheet.put(self.marks.mask if self.clip is None else self.marks.mask & self.clip, self.colour, self.much)

    def _wobbled(self, points: np.ndarray, much: float, scale: float) -> np.ndarray:
        """A hand that is not quite steady."""
        count = max(4, int(len(points) / scale) + 3)
        pushes = self.sheet.rng.normal(size=(count, 2))
        at = np.linspace(0, count - 1.001, len(points))
        low = at.astype(int)
        share = (at - low)[:, None]
        share = share * share * (3 - 2 * share)
        return points + (pushes[low] * (1 - share) + pushes[np.minimum(low + 1, count - 1)] * share) * much

    @staticmethod
    def _run(points: Sequence[Point], smooth: bool, step: float) -> np.ndarray:
        if smooth and len(points) > 2:
            return curve(points, 3)
        legs = [np.linspace(a, b, max(2, int(math.dist(a, b) / step)), endpoint=False) for a, b in zip(points[:-1], points[1:])]
        return np.concatenate([*legs, np.array([points[-1]], float)])

    def line(self, points: Sequence[Point], wide: float = 1.6, smooth: bool = True, wobble: float = 0.7, taper: bool = True,
             close: bool = False, press: float = 0.35) -> None:
        """One stroke: it swells and thins as he presses, and thins out at both its ends."""
        points = [(float(x), float(y)) for x, y in points]
        run = self._run([*points, points[0]] if close else points, smooth, 4)
        run = self._wobbled(run, wobble, 6)
        rng = self.sheet.rng
        count = len(run)
        widths = wide * (1 + press * np.sin(np.linspace(0, rng.uniform(2, 6), count) + rng.uniform(0, 6)))
        if taper and not close:
            along = np.linspace(0, 1, count)
            widths = widths * np.clip(np.minimum(along, 1 - along) * 6 + 0.45, 0, 1)
        self.marks.line(run, widths[:-1])

    def dot(self, x: float, y: float, radius: float = 1.2) -> None:
        self.marks.dot(x, y, radius)

    def sketch(self, points: Sequence[Point], gaps: float = 0.2, smooth: bool = True, wobble: float = 0.5) -> None:
        """A pencil's stroke: a hair wide, missing where it did not catch the paper (`gaps`, 0 to 1)."""
        run = self._wobbled(self._run([(float(x), float(y)) for x, y in points], smooth, 3), wobble, 9)
        caught = draw.layered_noise(np.arange(len(run)) / 3.0, np.zeros(len(run)), int(self.sheet.rng.integers(1, 9999)), 2) > gaps
        for a, b, held in zip(run[:-1], run[1:], caught):
            if held:
                self.marks.line(np.array([a, b]), [1.0])


class Sheet:
    """The paper as it is drawn on. `owner` says which place each pixel was last drawn for (`plan`'s numbers)."""

    def __init__(self, paper: np.ndarray, pencilled: bool = False) -> None:
        self.paper = paper
        self.look = paper.copy()
        self.owner = np.zeros((HIGH, WIDE), np.uint8)
        self.touched = np.zeros((HIGH, WIDE), bool)
        self.sketches = pencilled
        self.pencilled = pencilled
        self.place = 0
        self.rng = np.random.default_rng(0)

    def begin(self, place: int, seed: int, always_inked: bool = False) -> None:
        """What is drawn from here on is `place`'s; `always_inked`: it was done long before the others."""
        self.place, self.rng = place, np.random.default_rng(seed)
        self.pencilled = self.sketches and not always_inked

    def put(self, mask: np.ndarray, colour: Colour, much: float | np.ndarray = 1.0) -> None:
        """Opaque colour (`much` of it)."""
        colour = colour_of(colour)
        if self.pencilled:
            # Of an inked place's darks only the lines were sketched, and nothing light.
            if colour.mean() > 0.45 or (colour.mean() < 0.2 and mask.sum() > 1500):
                return
            box = box_of(mask, 1)
            if box is None:
                return
            caught = np.zeros_like(mask)
            caught[box] = mask[box] & (_cut(_field(5, 5, 2), box, 77) > 0.27)
            mask, colour, much = caught, PENCIL, 0.8
        share = much[mask][:, None] if isinstance(much, np.ndarray) else much
        self.look[mask] = self.look[mask] * (1 - share) + colour * share
        self._own(mask)

    def bare(self, mask: np.ndarray, white: float = 0.0) -> None:
        """The paper again, so that nothing behind shows through; `white`: that much of a white ground on it."""
        share = 0.0 if self.pencilled else white
        self.look[mask] = self.paper[mask] * (1 - share) + GROUND * share
        self._own(mask)

    def tint(self, mask: np.ndarray, colour: Colour) -> None:
        """What is there multiplied by a colour (a shadow, a wet edge)."""
        if not self.pencilled:
            self.look[mask] *= colour_of(colour)
            self._own(mask)

    def _own(self, mask: np.ndarray) -> None:
        self.owner[mask] = self.place
        self.touched |= mask

    def wash(self, mask: np.ndarray, colour: Colour, much: float = 0.8, seed: float = 1, grain: float = 0.35, pool: float = 0.35,
             beside: tuple[int, int] = (2, 1), bleed: int = 1) -> None:
        """Watered colour: it catches on the paper's grain, stands darker where it pooled at its edge, and lies a little
        `beside` the lines it was meant for."""
        box = box_of(mask, 5)
        if box is None:
            return
        if self.pencilled:
            much, pool = much * 0.10, 0.1
        seed = int(seed)
        laid = np.roll(mask[box], (beside[1], beside[0]), (0, 1))
        if bleed:
            short = laid
            for _ in range(bleed):
                short = short & ~_sides(short)
            laid = np.where(_cut(_field(9, 9, 2), box, seed + 50) > 0.5, laid, short)
        core = laid & ~_sides(laid)
        core = core & ~_sides(core)
        cloud = _cut(_field(34, 22, 3), box, seed) * 0.8 + _cut(_field(3, 3, 2), box, seed + 7) * 0.2
        thick = much * (1 - grain + grain * 2 * np.floor(cloud * 5 + GRAIN[box] * 0.7) / 5)
        thick = np.clip(np.where(laid & ~core, thick + pool * much, thick), 0, 1)
        part = self.look[box]
        part[laid] *= 1 - thick[laid][:, None] * (1 - colour_of(colour))
        whole = np.zeros_like(mask)
        whole[box] = laid
        self._own(whole)

    def pen(self, colour: Colour = INK, clip: np.ndarray | None = None, much: float = 1.0) -> Pen:
        return Pen(self, colour, clip, much)

    def outline(self, mask: np.ndarray, colour: Colour = INK, heavy: tuple[int, int] = (0, 0), sides: Sequence[tuple[int, int]] = SIDES) -> None:
        """A line round a shape, drawn twice (`heavy` beside) where it should weigh."""
        line = rim(mask, sides)
        self.put(line | moved(line, *heavy) if heavy != (0, 0) else line, colour)

    def fill(self, mask: np.ndarray, colour: Colour, much: float = 0.9, seed: float = 1, white: float = 0.55, heavy: tuple[int, int] = (0, 0)) -> None:
        """A small thing: a white ground, its wash and its outline."""
        self.bare(mask, white)
        self.wash(mask, colour, much, seed, 0.25, 0.25, (0, 0))
        self.outline(mask, heavy=heavy)

    def hatch(self, mask: np.ndarray, angle: float = 60, gap: float = 5, wide: float = 1, colour: Colour = INK, much: float = 1.0, broken: float = 0.25) -> None:
        """Strokes side by side over `mask`, `angle` degrees, `gap` pixels apart, some of them (`broken`) left out."""
        box = box_of(mask, 0)
        if box is None:
            return
        top, foot, left, right = box[0].start, box[0].stop - 1, box[1].start, box[1].stop - 1
        way = np.array([math.cos(math.radians(angle)), math.sin(math.radians(angle))])
        across = np.array([-way[1], way[0]])
        middle, reach = np.array([(left + right) / 2, (top + foot) / 2]), math.hypot(right - left, foot - top) / 2 + 4
        rng = self.rng
        with self.pen(colour, mask, much) as pen:
            aside = -reach
            while aside < reach:
                at = -reach
                while at < reach:
                    long = rng.uniform(14, 40)
                    if rng.random() > broken:
                        start = middle + across * (aside + rng.uniform(-0.5, 0.5)) + way * at
                        pen.line([tuple(start), tuple(start + way * long + across * rng.uniform(-1, 1))], wide, False, 0.35)
                    at += long + rng.uniform(1, 4)
                aside += gap * rng.uniform(0.85, 1.15)


def _sides(mask: np.ndarray) -> np.ndarray:
    return edge(mask, 1, 0) | edge(mask, -1, 0) | edge(mask, 0, 1) | edge(mask, 0, -1)


def paper() -> np.ndarray:
    """The bare sheet: fibres, browner at its edges, folded once each way too often."""
    level = noise(X / 160, Y / 120, 11, 4) * 0.65 + noise(X / 7, Y / 2, 12, 2) * 0.35
    shades = ramp("#c79c62", "#dbb47a", "#e8c890", "#f0d6a2", "#f6e2b6", "#f8e8c2")
    out = shades[np.clip(np.floor((level * 1.1 + 0.12) * 6 + TOOTH * 0.8 - 0.1), 1, 5).astype(int)]
    inward = np.minimum(np.minimum(X - 14, WIDE - 14 - X) / 70, np.minimum(Y - 8, HIGH - 6 - Y) / 50) + (noise(X / 40, Y / 40, 13, 3) - 0.5) * 1.2
    age = np.floor(np.clip(1 - inward, 0, 1) * 4 + TOOTH) / 4 * 0.38
    out = out * (1 - age[..., None] * (1 - rgb("#a8703c")))
    for off, dark in [(X - x - 1.5 * np.sin(Y / 60), 0.80) for x in (322, 644, 966)] + [(Y - 362 - 1.5 * np.sin(X / 80), 0.82)]:
        out[np.abs(off) < 1] *= dark
        lit = (off >= 1) & (off < 2.4)
        out[lit] = np.clip(out[lit] * 1.07, 0, 1)
    return out


def held() -> np.ndarray:
    """Where there is paper at all: its torn sides, and the corner that is gone."""
    left = 13 + 9 * noise(Y / 22, 0, 21, 3) + 4 * noise(Y / 4, 0, 22, 2)
    right = WIDE - 12 - 9 * noise(Y / 20, 0, 23, 3) - 4 * noise(Y / 4, 0, 24, 2)
    top = 7 + 7 * noise(X / 24, 0, 25, 3) + 3 * noise(X / 4, 0, 26, 2)
    foot = HIGH - 5 - 7 * noise(X / 26, 0, 27, 3) - 3 * noise(X / 4, 0, 28, 2)
    corner = (X + Y * 1.2) > 1.2 * 704 + 1238 + 4 * noise(X / 6, Y / 6, 29, 2)
    return (X > left) & (X < right) & (Y > top) & (Y < foot) & ~corner


def on_table(look: np.ndarray) -> np.ndarray:
    """The drawn sheet as it lies on his table, its edge worn and its shadow under it."""
    paper_held = held()
    grain = noise(X / 90, Y / 3.2, 311, 3)
    wood = ramp("#160e1a", "#21141f", "#2e1b26", "#40262c")[np.clip(np.floor(grain * 4 + TOOTH * 0.6 - 0.3), 0, 3).astype(int)]
    wood[moved(paper_held, 6, 6) & ~paper_held] *= 0.45
    out = np.where(paper_held[..., None], look, wood)
    first = rim(paper_held)
    second = _worn(paper_held)
    out[rim(second)] *= np.array([0.86, 0.76, 0.62])
    out[first] = rgb("#7a5030")
    return out
