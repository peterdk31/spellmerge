# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Shapes the castle gardens' foes share (tools/enemy_parts/: dibber, hoe, watering_can, topiary, topiary_elite): the
wizard's own staffs, turned wood under gold, and what grows on them. On top of tools/sprite_rules.py and
tools/boss_designs/shapes.py; world units on a foe's 32x32 cell, its foot at (16, 31)."""

from __future__ import annotations

import math
import random

from boss_designs.shapes import clip, curve, limb, mass, turned
from sprite_rules import OUTLINE, PALETTE, Hit, Part, Point, ball, box, poly, shade_of

WOOD = dict(material="Wood", surface="grain")
STEEL = dict(material="Bone")
GOLD = dict(material="Spark", glint=True)
LEAF = PALETTE["Leaf"]


def flat(points: list[Point], colour: str) -> Part:
    """A patch of one colour on what lies under it."""
    return poly(points, colour=colour, seam=False)


def dot(x: float, y: float, r: float, colour: str) -> Part:
    return ball((x, y), r, r, colour=colour, seam=False)


def bar(x0: float, y0: float, x1: float, y1: float, corner: float = 0.6) -> Part:
    """A band of gold."""
    return box(x0, y0, x1, y1, corner=corner, **GOLD)  # type: ignore[arg-type]


def star(at: Point, r: float, **kw: object) -> Part:
    points = []
    for i in range(10):
        a, k = i * math.pi / 5.0, r if i % 2 == 0 else r * 0.45
        points.append((at[0] + math.sin(a) * k, at[1] - math.cos(a) * k))
    return poly(points, bevel=0.3, **(kw or GOLD))  # type: ignore[arg-type]


def leaf(x: float, y: float, turn: float, long: float = 3.4, wide: float = 1.2, material: str = "Leaf") -> list[Part]:
    """One leaf on its stalk at (x, y), its tip up before it is turned."""
    points = [(x - wide, y - long * 0.35), (x, y - long), (x + wide, y - long * 0.35), (x, y)]
    return turned([poly(points, bevel=0.5, material=material)], (x, y), turn)


def daisy(x: float, y: float, r: float = 0.95) -> list[Part]:
    petals = [dot(x + math.sin(i * math.tau / 6) * r * 1.6, y - math.cos(i * math.tau / 6) * r * 1.6, r, PALETTE["Bone"][2]) for i in range(6)]
    return [*petals, dot(x, y, r, PALETTE["Spark"][1])]


def shaft(top: float, seed: int, wrap: tuple[float, float], cloth: str, inlay: bool = True) -> list[Part]:
    """A staff of the wizard's own: turned and oiled wood from `top` down, a line of gold winding up it, its grip
    wrapped in `cloth` between two bands, a gilded foot with a steel point."""
    parts: list[Part] = [limb([(16.0, 29.0), (16.2, 22.0), (15.9, 14.0), (16.0, top)], [1.9, 2.3, 2.1, 2.4], seed=seed, **WOOD)]  # type: ignore[arg-type]
    y = 26.5
    while inlay and y > top + 2.0:
        parts.append(limb([(14.0, y), (16.0, y - 0.9), (18.1, y - 2.0)], [0.35, 0.4, 0.35], material="Spark", seam=False))
        y -= 4.2
    parts.append(limb([(16.0, wrap[0]), (16.0, wrap[1])], [3.0, 3.0], material=cloth, surface="wrap"))
    parts += [bar(12.7, y - 0.7, 19.3, y + 0.8) for y in wrap]
    parts += [bar(13.0, 26.0, 19.0, 28.0, 0.7), poly([(13.6, 27.8), (18.4, 27.8), (17.4, 30.2), (16.0, 31.8), (14.6, 30.2)], bevel=0.9, **STEEL)]  # type: ignore[arg-type]
    return parts


def collar(y0: float, y1: float) -> list[Part]:
    """The gold collar a head sits in, a star of bone on it."""
    return [bar(12.2, y0, 19.8, y1, 1.0), star((16.0, (y0 + y1) / 2.0), 1.6, material="Bone")]


def clipped(points: list[Point], seed: int, much: float = 1.0, material: str = "Yew", rim: float = 3.0, lean: float = 0.95) -> list[Part]:
    """A bush clipped to the shape `points`: a round mass, its small leaves the base on its light and its shadow, and a light
    or a dark one here and there on its base (which covers the most: docs/STYLE.md)."""
    dice = random.Random(seed)
    body = mass(points, rim=rim, lean=lean, material=material, wobble=0.2)
    held = body.test
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    parts = [body]
    ramp = PALETTE[material]
    for _ in range(int((max(xs) - min(xs)) * (max(ys) - min(ys)) * 0.62 * much)):
        x, y = dice.uniform(min(xs), max(xs)), dice.uniform(min(ys), max(ys))
        hit: Hit | None = held(x, y)
        roll, turn = dice.random(), dice.uniform(-1.0, 1.0)
        if hit is None or roll >= 0.62:
            continue
        lit = shade_of(hit.normal)
        colour = ramp[1] if lit != 1 or 0.14 <= roll < 0.50 else ramp[2 if roll < 0.40 else 0]
        if material == "Yew" and lit == 2 and roll < 0.3:
            colour = PALETTE["Moonlight"][0 if roll < 0.18 else 1]
        parts += turned([flat([(x - 0.9, y), (x, y - 1.6), (x + 0.9, y), (x, y + 0.7)], colour)], (x, y), turn)
    return parts


def thorns(points: list[Point], seed: int, long: float = 2.4) -> list[Part]:
    """Thorns square to the edge of the clipped shape `points`, to lie behind it."""
    dice = random.Random(seed)
    line = curve(points, True)
    held = mass(points).test
    parts: list[Part] = []
    gone = 0.0
    for a, b in zip([line[-1], *line], line):
        step = math.hypot(b[0] - a[0], b[1] - a[1])
        gone += step
        if gone < 2.3 or step <= 0.0:
            continue
        gone = 0.0
        nx, ny = (b[1] - a[1]) / step, -(b[0] - a[0]) / step
        if held(b[0] + nx, b[1] + ny) is not None:
            nx, ny = -nx, -ny
        far, tx, ty = long + 1.5 * dice.random(), -ny * 1.15, nx * 1.15
        parts.append(poly([(b[0] - tx - nx * 1.4, b[1] - ty - ny * 1.4), (b[0] + nx * far, b[1] + ny * far), (b[0] + tx - nx * 1.4, b[1] + ty - ny * 1.4)], bevel=0.4, material="Yew"))
    return parts


def bare(points: list[Point], seed: int) -> list[Part]:
    """What is left of the clipped shape `points` once its leaves are thrown: twigs, and a leaf here and there."""
    dice = random.Random(seed)
    held = mass(points).test
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    middle = (min(xs) + max(xs)) / 2.0
    foot, top = max(ys) - 1.0, min(ys) + 2.0
    parts: list[Part] = []
    rows = max(int((foot - top) / 3.4), 2)
    for i in range(rows):
        y = foot - (foot - top) * i / rows
        for side in (-1.0, 1.0):
            far = 0.0
            while held(middle + side * (far + 1.0), y - far * 0.35) is not None and far < 20.0:
                far += 0.5
            if far < 1.5:
                continue
            tip = (middle + side * far, y - far * 0.42 - dice.uniform(0.0, 1.4))
            parts.append(limb([(middle, y + 0.6), (middle + side * far * 0.5, y - far * 0.16), tip], [0.85, 0.6, 0.35], **WOOD))  # type: ignore[arg-type]
            if dice.random() < 0.8:
                parts += leaf(tip[0], tip[1] + 0.4, side * dice.uniform(0.3, 1.1), 3.0, 1.1, "Yew")
            if dice.random() < 0.5:
                parts += leaf(middle + side * far * 0.55, y - far * 0.2, side * dice.uniform(-0.6, 0.6), 2.6, 1.0, "Yew")
    parts.append(limb([(middle, foot + 1.0), (middle + 0.4, (foot + top) / 2.0), (middle - 0.3, top)], [1.5, 1.2, 0.7], seed=seed, **WOOD))  # type: ignore[arg-type]
    return parts


def nest(x: float, y: float, turn: float = 0.0) -> list[Part]:
    """A bird's nest with two eggs in it."""
    parts = [ball((x + 0.7, y - 1.6), 1.1, 1.4, material="Ice"), ball((x - 1.4, y - 1.4), 1.1, 1.3, material="Ice"),
             mass([(x - 4.2, y - 1.2), (x + 4.2, y - 1.2), (x + 2.8, y + 1.8), (x - 2.8, y + 1.8)], rim=1.0, **WOOD)]  # type: ignore[arg-type]
    parts += [limb([(x + side * 2.0, y + 0.6), (x + side * far, y - 0.8)], [0.45, 0.3], material="Wood", seam=False) for side, far in ((-1.0, 5.4), (1.0, 5.8))]
    return turned(parts, (x, y), turn)


def round_of(x: float, y: float, rx: float, ry: float) -> list[Point]:
    return [(x + math.sin(i * math.tau / 10) * rx, y - math.cos(i * math.tau / 10) * ry) for i in range(10)]


__all__ = ["GOLD", "LEAF", "OUTLINE", "STEEL", "WOOD", "bar", "bare", "clip", "clipped", "collar", "daisy", "dot", "flat", "leaf", "nest", "round_of", "shaft", "star", "thorns"]
