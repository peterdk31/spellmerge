# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shears: a long-legged bird. The blades are a beak, the handles are stilts, and every half has one eye."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (200, 180)
FLOOR = 154.0
PIN = (70.0, 62.0)


def _blade(upper: bool) -> list[Part]:
    """One blade along +x from the pin at (0, 0), its cutting edge toward the other."""
    s = 1 if upper else -1
    line = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (113, 3 * s), (60, 3.0 * s), (20, 3.0 * s), (-6, 6 * s)]
    held = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (110, 0), (60, -1.2 * s), (20, -1.2 * s), (-6, 2 * s)]
    parts = [relit(mass(line, rim=4, lean=0.8, material="Bone", cracks=[[(40, -8 * s), (47, -10 * s)], [(70, -5 * s), (75, -6 * s)]]), 0.22 if upper else 0.5, 0.52 if upper else 0.8)]
    # The ground edge, and the hollow along the blade.
    parts.append(clip(mass(line, rim=2, colour="#f4f1ea", seam=False), lambda x, y, h=inside(held): not h(x, y) and x > 14 and y * s > -2))
    parts.append(limb([(24, -9.5 * s), (52, -8.4 * s), (76, -4.6 * s)], [1.7, 1.5, 0.7], colour="#a39fb8", seam=False))
    for x, y, r in ((33, -13 * s, 1.5), (58, -10 * s, 1.1), (82, -3 * s, 1.0)):
        parts.append(ball((x, y), r, r, material="Wood", seam=False))
    return parts


def _leg(hip: Point, knee: Point, foot: Point, near: bool) -> list[Part]:
    """A handle: half of the one long staff it was, round outside, sawn flat and pale inside."""
    parts = [limb([hip, knee, foot], [5.0, 4.2, 4.4], smooth=False, material="Wood", surface="grain", seed=3 if near else 7)]
    parts.append(limb([(hip[0] + 2.6, hip[1] + 6), (knee[0] + 2.2, knee[1]), (foot[0] + 2.4, foot[1] - 9)], [1.9, 1.7, 1.7], smooth=False, material="Skin", surface="board", seam=False))
    t = lambda a, b, k: (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)  # noqa: E731
    parts.append(ball(knee, 5.8, 5.6, material="Wood", surface="grain"))
    parts.append(limb([t(knee, foot, 0.42), t(knee, foot, 0.72)], [5.6, 5.6], material="Fire", surface="wrap"))
    parts.append(ball((foot[0] + 2, foot[1] - 4), 8.0, 5.4, material="Wood", surface="grain", seed=5))
    return parts


def _sprig(x: float, y: float, turn: float, size: float, dark: bool = False) -> list[Part]:
    """A cut leaf, its rib down the middle."""
    leaf = relit(mass([(-3, 0), (3, -5.5), (11, -5), (20, 0), (11, 5), (3, 5.5)], rim=2.5, lean=0.7, material="Leaf"), 0.5 if dark else 0.3, 0.95 if dark else 0.72)
    return turned([leaf, rod((0, 0), (15, 0), 0.55, colour="#2f4022", seam=False)], (0, 0), turn, (x, y), size)


def _clippings(at: Point, scale: float = 1.0) -> list[Part]:
    """What it cut and never shook off: a breast of leaves laid like feathers, a tail of them behind."""
    parts: list[Part] = []
    for x, y, a, k in ((-32, 2, 2.62, 1.7), (-34, 8, 2.95, 1.9), (-30, 14, 2.35, 1.5)):
        parts += _sprig(x, y, a, k, True)
    parts.append(relit(mass([(-36, 6), (-27, -10), (-10, -17), (6, -12), (12, 4), (6, 20), (-10, 26), (-28, 20)], rim=7, lean=1.0, material="Leaf", seed=4), 0.36, 0.9))
    for x, y, a, k in ((-24, 17, 2.3, 0.9), (-10, 21, 1.95, 0.9), (4, 17, 1.6, 0.8), (-27, 5, 2.65, 1.0), (-14, 9, 2.4, 1.0), (0, 8, 2.1, 0.9), (-20, -6, 2.8, 1.0), (-7, -5, 2.6, 0.9)):
        parts += _sprig(x, y, a, k)
    for x, y in ((-17, 1), (-4, 15)):
        parts += [ball((x + dx, y + dy), 2.0, 2.0, material="Bone", seam=False) for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2))] + [ball((x, y), 1.5, 1.5, material="Spark", seam=False)]
    return turned(parts, (0, 0), 0.0, at, scale)


def _socket(upper: bool, dazed: bool, look: Point) -> list[Part]:
    """The wooden root of a blade with its one eye; the angry brow runs on into the blade."""
    s = 1 if upper else -1
    at = (4.0, -10.0 * s)
    lid = None if dazed else ((0.08, 0.36) if upper else (0.06, 0.2))
    out = [relit(ball((3, -9 * s), 15, 14, material="Wood", surface="grain", seed=6), 0.2, 0.74)]
    out += eye(at, 9.6, 9.2, look, lid, dazed=dazed)
    if upper:
        out.append(limb([(-10, -21), (4, -21), (18, -13)], [2.2, 3.8, 3.0], material="Leaf"))
    return out


def _pin(at: Point) -> list[Part]:
    return [ball(at, 6.0, 6.0, material="Spark", glint=True), limb([(at[0] - 3, at[1] + 2), (at[0] + 3, at[1] - 2)], [0.8, 0.8], colour=OUTLINE, seam=False)]


def _whole(up: float, down: float, legs: list[tuple[Point, Point, Point]], pin: Point, dazed: bool = False, look: Point = (0.6, 0.3)) -> list[Part]:
    far, near = legs
    parts = _leg(*far, near=False) + _leg(*near, near=True) + _clippings((pin[0] - 6, pin[1] + 4))
    parts += turned(_blade(False) + _socket(False, dazed, (look[0], look[1] - 0.8)), (0, 0), down, pin)
    parts += turned(_blade(True) + _socket(True, dazed, look), (0, 0), up, pin)
    return parts + _pin((pin[0] - 9, pin[1] + 1))


def half(pose: str = "left") -> list[Part]:
    """Phase two: one blade, one eye, one leg. Left hops on the upper half, Right on the lower."""
    upper = pose == "left"
    at = (84.0, 58.0)
    parts = _leg((78, 66), (62, 104), (84, FLOOR), True) + _clippings((80, 62), 0.7)
    parts += turned(_blade(upper) + _socket(upper, False, (0.6, 0.2)), (0, 0), -0.85 if upper else -0.3, at)
    return turned(parts, (86, FLOOR), 0.0, (76, FLOOR + 20), 0.8)


def heron(pose: str = "still") -> list[Part]:
    if pose == "snip":
        parts = _whole(-0.98, 0.32, [((56, 80), (32, 104), (40, FLOOR - 1)), ((74, 82), (66, 118), (98, FLOOR))], (76, 64))
    elif pose == "open":
        parts = _whole(0.74, 0.74, [((50, 72), (28, 98), (40, FLOOR - 1)), ((66, 78), (50, 110), (72, FLOOR))], (74, 66), True)
        parts = [clip(p, lambda x, y: y < 142 or x < 92) for p in parts] + tuft((140, 146), 12, -0.2, 5) + tuft((152, 146), 10, 0.4, 4)
    else:
        parts = _whole(-0.62, 0.10, [((52, 78), (34, 106), (50, FLOOR - 1)), ((68, 80), (56, 114), (78, FLOOR))], PIN)
    return turned(parts, (76, FLOOR), 0.0, (76, FLOOR + 20), 0.8)
