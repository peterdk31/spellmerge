#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The one big thing each of the shore's special rooms is known by, but for its wrecks (content/rooms/README.md, "The
shore's special rooms"; the boat and the ship are tools/shore_wreck_art.py's): shells laid round a tide pool, a sail over
the sand, a treasure dig, a sea cave's lit water, a staff that took root, a den and the hollow under a great tree. In
content/rooms/shore/places/ at 2x detail.

    python3 tools/shore_places_art.py [names]    # writes every file, or those named
    python3 tools/shore_places_art.py --check    # fails when a file differs from what the rules draw

What lies is part of the ground, as tools/shore_lying_art.py's: baked with the floor, lit from the upper left, never
turned over, no dark outline. What stands is drawn from parts, with an outline, on tools/sprite_rules.py. Python 3.10 and
the standard library only.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import sprite_rules as sr  # noqa: E402
from graveyard_art import strokes  # noqa: E402
from jungle_lying_art import MOSS, SHADOW, _root, _sun  # noqa: E402
from prop_art import spine  # noqa: E402
from shore_lying_art import DARK, DEEP, GOLD, PALE, SHADE, WHITE  # noqa: E402
from shore_paint import RGB, ROOT, Looks, Noise, Point, Sheet, fill, leaf, rgb, run, smooth, stroke  # noqa: E402
from shore_wreck_art import IRON, ROPE, SEA_WOOD, grain  # noqa: E402
from sprite_rules import OUTLINE, PALETTE  # noqa: E402

HERE = ROOT / "content/rooms/shore/places"
Ramp = tuple[RGB, ...]


def ramp(*colours: str) -> Ramp:
    return tuple(rgb(c) for c in colours)


# --- the fountain: shells round a tide pool -----------------------------------------------------

SHELLS = (ramp("#a65a5a", "#dd8f80", "#f6c3ae", "#fff0e0"), ramp("#9a7f6c", "#d8c0a2", "#f3e4c8", "#fffaf0"), ramp("#6f5c86", "#a78fb8", "#d3bfd8", "#f6ecf6"), ramp("#a8693a", "#dc9c58", "#f2c98c", "#fff0d2"))


def _fan(sheet: Sheet, cx: float, cy: float, turn: float, r: float, colours: Ramp) -> None:
    """A fan shell from above, its hinge toward `turn`: ribs out from the hinge, bands of growth across them."""
    cs, sn = math.cos(turn), math.sin(turn)

    def held(x: float, y: float) -> tuple[float, float] | None:
        dx, dy = x - cx, y - cy
        a, b = dx * cs + dy * sn, -dx * sn + dy * cs
        far, way = math.hypot(a - r * 0.78, b), math.atan2(b, r * 0.78 - a)
        if abs(way) < 1.02 and far < r * (1.62 + 0.06 * abs(math.sin(way * 7.5))) and far > r * 0.10:
            return far / r, way
        return (0.0, way) if r * 0.66 < a < r * 0.98 and abs(b) < r * 0.34 else None

    for y in range(int(cy - r * 1.4), int(cy + r * 1.4) + 6):
        for x in range(int(cx - r * 1.4), int(cx + r * 1.4) + 6):
            here = held(x + 0.5, y + 0.5)
            if here is None:
                if held(x - 2.5, y - 3.5) is not None:
                    sheet.over(x, y, SHADE, 0.40)
                continue
            far, way = here
            side = held(x - 1.5, y - 1.5) is None
            low = held(x + 2.0, y + 2.0) is None
            groove = abs((way * 5.0 + 50.5) % 1.0 - 0.5) < 0.13
            shade = 0 if low else (3 if side else (1 if groove else 2))
            if far > 0.0 and not groove and abs((far * 3.2) % 1.0 - 0.5) < 0.12:
                shade = max(1, shade - 1)
            sheet.put(x, y, colours[shade])


def _whorl(sheet: Sheet, cx: float, cy: float, turn: float, long: float, colours: Ramp) -> None:
    """A twisted shell lying on its side."""
    cs, sn = math.cos(turn), math.sin(turn)
    line = [(cx + cs * long * (t / 10 - 0.5), cy + sn * long * (t / 10 - 0.5)) for t in range(11)]
    held = stroke(line, lambda t: long * 0.30 * math.sin(math.pi * min(1.0, 0.22 + t)) ** 0.8 * (1 - t) + 0.8)
    sheet.lay({(x + 2, y + 3) for x, y in held} - held, SHADE, 0.40)
    for x, y in held:
        along = (x + 0.5 - cx) * cs + (y + 0.5 - cy) * sn
        across = -(x + 0.5 - cx) * sn + (y + 0.5 - cy) * cs
        turnings = (along * (1.0 + 0.6 * along / long) + across * 0.35) % (long * 0.17)
        low, lit = (x + 2, y + 2) not in held, (x - 2, y - 2) not in held
        sheet.put(x, y, colours[0 if low or turnings < 1.4 else (3 if lit else (2 if turnings < long * 0.10 else 1))])


def shell_ring() -> Sheet:
    """Shells somebody lays round a tide pool, one for each tide: the big ones in a ring, small ones begun round it, a
    place still empty; the sand between damp and swept smooth by its foot."""
    sheet, noise, dice = Sheet(248, 208), Noise(29), random.Random(29)
    cx, cy = sheet.w / 2, sheet.h / 2
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot((x + 0.5 - cx) / 156.0, (y + 0.5 - cy) / 124.0) + 0.06 * (noise.at(x / 34.0, y / 26.0) - 0.5)
            if far < 1.0:
                damp = 1.0 - smooth(0.52, 1.0, far)
                sheet.put(x, y, DEEP if damp > 0.55 else GOLD, 40 + round(120 * math.floor(damp * 5) / 5))
    count = 15
    for i in range(count):
        turn = math.tau * (i + 0.5) / count - 2.2
        x, y = cx + math.cos(turn) * 140.0, cy + math.sin(turn) * 108.0
        if i == 11:
            continue  # the next one's place
        size = 14.5 + 2.6 * math.sin(i * 2.3)
        if i % 5 == 3:
            _whorl(sheet, x, y, turn + 0.5, size * 2.3, SHELLS[(i + 1) % 4])
        else:
            _fan(sheet, x, y, math.atan2(-math.sin(turn) * 0.8, -math.cos(turn)), size, SHELLS[(i * 3 + i // 4) % 4])
    for i in range(31):
        turn = math.tau * i / 44 - 2.0
        x, y = cx + math.cos(turn) * 198.0 + dice.uniform(-2, 2), cy + math.sin(turn) * 160.0 + dice.uniform(-2, 2)
        r = 5.6 + dice.uniform(0.0, 1.8)
        if i % 3:
            _fan(sheet, x, y, math.atan2(-math.sin(turn), -math.cos(turn)), r, SHELLS[(i * 7 // 3) % 4])
        else:
            _whorl(sheet, x, y, turn + 1.2, r * 2.4, SHELLS[(i // 3) % 4])
    return sheet


# --- the challenge: a sail over the sand --------------------------------------------------------

CANVAS = ramp("#34406a", "#475a88", "#5d76a2", "#7690b6", "#98adc8")
SIGN = ramp("#a99a94", "#d8c9ac", "#f0e2c0")


def sail() -> Sheet:
    """A ship's great sail come down over the sand and left: cloth in long widths sewn together, faded, in folds the
    wind laid, its edges torn, a moon sewn on it in paler cloth; the yard it hung from along its head, rope through its
    rings, sand over it at its foot."""
    sheet, noise, rag, drift = Sheet(440, 268), Noise(101), Noise(57), Noise(13)
    cx, cy = sheet.w / 2, sheet.h / 2

    def cloth(x: float, y: float) -> float:
        """Pixels in from the sail's edge, about."""
        v = (y - 44.0) / (sheet.h - 78.0)
        left = 62.0 - 30.0 * v + 18.0 * math.sin(v * 3.4) + 12.0 * (rag.at(y / 26.0, 3.0) - 0.5)
        right = sheet.w - 58.0 + 26.0 * v - 14.0 * math.sin(v * 2.8 + 0.6) + 12.0 * (rag.at(y / 22.0, 9.0) - 0.5)
        foot = sheet.h - 40.0 - 26.0 * math.sin((x - 40.0) / (sheet.w - 80.0) * math.pi) + 26.0 * abs(rag.at(x / 30.0, 21.0) - 0.5) * 2.0
        deep = min(x - left, right - x, y - 44.0, foot - y)
        for hx, hy, rx, ry in ((214.0, 366.0, 46.0, 20.0), (706.0, 140.0, 30.0, 34.0), (612.0, 420.0, 26.0, 15.0)):
            hole = (math.hypot((x - hx) / rx, (y - hy) / ry) - 1.0 + 0.7 * (rag.at(x / 13.0, y / 10.0) - 0.5)) * min(rx, ry)
            deep = min(deep, hole)
        return deep

    def rise(x: float, y: float) -> float:
        bend = 60.0 * noise.at(x / 240.0, y / 150.0)
        return 9.0 * math.sin((x * 0.42 + y * 0.9 + bend * 2.2) / 41.0) + 15.0 * noise.deep(x / 120.0 + 5.0, (y + x * 0.4) / 60.0, 2)

    moon = [(cx - 16.0 + 98.0 * math.cos(math.radians(d)), cy + 8.0 + 98.0 * math.sin(math.radians(d))) for d in range(42, 319, 6)]
    moon += [(cx + 26.0 + 76.0 * math.cos(math.radians(d)), cy + 8.0 + 76.0 * math.sin(math.radians(d))) for d in range(300, 59, -6)]
    sewn = fill(moon)
    for y in range(sheet.h):
        for x in range(sheet.w):
            deep = cloth(x + 0.5, y + 0.5)
            if deep <= 0.0:
                if cloth(x - 5.5, y - 6.5) > 0.0:
                    sheet.put(x, y, SHADE, 92)
                elif cloth(x + 6.5, y + 6.5) > 0.0:
                    sheet.put(x, y, WHITE, 120)
                continue
            slope = rise(x + 2.0, y + 2.6) - rise(x, y)
            shade = 2 + (1 if slope < -0.55 else 0) + (1 if slope < -1.15 else 0) - (1 if slope > 0.55 else 0) - (1 if slope > 1.2 else 0)
            seam = (x + 16.0 * math.sin(y / 120.0) + 6.0 * (noise.at(x / 80.0, y / 60.0) - 0.5)) % 72.0
            colours = CANVAS
            if (x, y) in sewn:
                rim = any((x + i, y + j) not in sewn for i, j in ((5, 0), (-5, 0), (0, 5), (0, -5)))
                sheet.put(x, y, SIGN[0] if rim and (x + y) // 5 % 2 else SIGN[max(0, min(2, shade - 1))])
                continue
            if seam < 1.5:
                shade -= 1
            elif seam < 3.0:
                shade += 1
            if deep < 3.0:
                shade = 4 if deep < 1.6 else 1
            buried = drift.deep(x / 90.0, y / 46.0, 3) + 0.36 * smooth(sheet.h * 0.52, sheet.h * 0.98, y)
            if buried > 0.80:
                ripple = math.sin((y * 0.95 + x * 0.17 + 40.0 * drift.at(x / 110.0, y / 70.0)) * math.tau / 13.0)
                sheet.put(x, y, PALE if ripple > 0.3 else GOLD, 235)
                continue
            if buried > 0.785:
                shade -= 1
            sheet.put(x, y, colours[max(0, min(4, shade))])
    # The yard along its head, bound to it at every width.
    yard = [(34.0 + i * 27.0, 34.0 + 5.0 * math.sin(i * 0.21)) for i in range(31)]
    spar = stroke(yard, lambda t: 8.0 + 5.0 * math.sin(math.pi * t))
    sheet.lay({(x + 5, y + 8) for x, y in spar} - spar, CANVAS[0], 0.6)
    for x, y in spar:
        off = y + 0.5 - (34.0 + 5.0 * math.sin((x - 34.0) / 27.0 * 0.21))
        shade = 5 if off < -6.0 else (1 if off > 7.0 else 3 + grain(noise, x, off, 5))
        sheet.put(x, y, SEA_WOOD[max(0, min(5, shade))])
    for i in range(11):
        x = 74.0 + i * 72.0
        band = stroke([(x - 3.0, 20.0), (x + 3.0, 52.0)], lambda t: 3.0)
        for px, py in band:
            if (px, py) in spar or cloth(px, py) > 0.0:
                sheet.put(px, py, ROPE[2 if (px + py) % 5 < 2 else 1] if py < 42 else ROPE[0])
    return sheet


# --- treasure: a dig ----------------------------------------------------------------------------


PIT = (ramp("#5e4329", "#7d5b37", "#9a7346", "#c39c62"), ramp("#3f2d20", "#573f2a", "#6f5136", "#94704a"), ramp("#261c19", "#37281f", "#4a3627", "#694d35"))
DUG = ramp("#80603c", "#a07a4b", "#bd955f", "#d9b67c")  # what came out of it, damper than the beach
PIT_FLOOR = (ramp("#a57f4f", "#b58d59", "#c49c66"), ramp("#735539", "#806040", "#8e6c49"), ramp("#33271f", "#3d2e24", "#48372a"))


def _inside(points: list[Point], x: float, y: float) -> bool:
    held = False
    for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
        if (ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax:
            held = not held
    return held


def _heap(sheet: Sheet, noise: Noise, cx: float, cy: float, rx: float, ry: float) -> None:
    """Sand thrown out by the spadeful: one heap with a ridge, its far side dark, clods come to rest about its foot."""
    for y in range(int(cy - ry * 1.3), int(cy + ry * 1.5)):
        for x in range(int(cx - rx * 1.3), int(cx + rx * 1.4)):
            def far(px: float, py: float) -> float:
                return math.hypot((px - cx) / rx, (py - cy) / ry) + 0.30 * (noise.deep(px / 26.0, py / 18.0, 2) - 0.5)
            here = far(x, y)
            if here >= 1.0:
                if far(x - 9.0, y - 11.0) < 1.0:
                    sheet.over(x, y, SHADE, 0.46)
                continue
            ridge = (x - cx) / rx * 0.55 + (y - cy) / ry * 1.0 + 0.55 * (noise.deep(x / 34.0 + 7.0, y / 20.0, 2) - 0.5)
            shade = DUG[3 if ridge < -0.46 else (2 if ridge < -0.04 else (1 if ridge < 0.44 else 0))]
            sheet.put(x, y, shade)


def _shovel(sheet: Sheet, x: float, y: float) -> None:
    """A shovel left standing in a heap, stuck in it at `x`, `y` by its blade and leaning."""
    top = (x + 50.0, y - 82.0)
    shaft = stroke([(x, y), top], lambda t: 4.4) | stroke([(top[0] - 15.0, top[1] - 9.0), (top[0] + 15.0, top[1] + 9.0)], lambda t: 5.0)
    blade = fill([(x - 14.0, y - 18.0), (x + 20.0, y + 3.0), (x + 6.0, y + 27.0), (x - 12.0, y + 26.0), (x - 27.0, y + 6.0)])
    sheet.lay(stroke([(x + 2.0, y + 12.0), (x + 58.0, y + 30.0)], lambda t: 4.4 - 1.4 * t), SHADE, 0.5)  # its short noon shade
    for part, colours in ((shaft, ramp("#4a3628", "#8a6844", "#c39c68")), (blade, IRON)):
        rim = {(px + i, py + j) for px, py in part for i in (-1, 0, 1) for j in (-1, 0, 1)} - part
        sheet.lay(rim, rgb("#2c2126"), 1.0)
        for px, py in part:
            sheet.put(px, py, colours[2 if (px - 3, py - 1) not in part else (0 if (px + 3, py + 1) not in part else 1)])
    for px in range(int(x) - 36, int(x) + 30):  # the sand it is stuck in, over the blade's foot
        foot = int(y) + 9 + int(3.0 * math.sin(px * 0.31))
        for py in range(foot, int(y) + 32):
            if any((px + i, py + j) in blade for i in (-2, 0, 2) for j in (-2, 0, 2)):
                sheet.put(px, py, DUG[3 if py < foot + 3 else 2])


def _steps(sheet: Sheet, held: set[tuple[int, int]], level: int, x0: int, x1: int, high: int) -> None:
    """A step cut in the middle of a wall, standing out from it: its tread in the light, its own wall below it."""
    top = min(y for x, y in held if x0 <= x < x1)
    for x in range(x0, x1 + 9):
        for y in range(top + high // 2, top + high + 17):
            if x >= x1:
                sheet.over(x, y, (18, 13, 14), 0.42)
                continue
            tread = y - top - high // 2
            sheet.put(x, y, PIT[level][3] if tread < 2 or x < x0 + 3 else (PIT_FLOOR[max(0, level - 1)][2 if level == 0 else 1] if tread < 15 else PIT[level][3 if tread < 18 else (1 if (x - x0) % 23 > 3 else 0)]))


def _great_head(sheet: Sheet, held: set[tuple[int, int]], cx: float, cy: float) -> None:
    """A great old staff's head come to light: a crook as wide as a wizard is tall, banded with bronze gone green, curled
    round its stone; the rest of it still down in the sand. Drawn only within `held`, the cut it lies in."""
    old, bronze = ramp("#4b3a38", "#8d735c", "#bda27c", "#e8d3a6"), ramp("#1c3a36", "#2f5f55", "#4f8f7a", "#8cc6a4")
    stone = ramp("#1d4460", "#2f7f96", "#74c8cf", "#e2fbf0")
    line = [(cx + 50.0, cy + 78.0), (cx + 44.0, cy + 48.0)]  # up out of the sand, over, and round into itself
    line += [(cx + (43.0 - 15.0 * k / 24) * math.cos(0.75 - k * 0.232), cy + (43.0 - 15.0 * k / 24) * math.sin(0.75 - k * 0.232)) for k in range(21)]
    crook = stroke(line, lambda t: 11.5 - 6.0 * t ** 1.5)
    ball = fill([(cx - 1.0 + 15.0 * math.cos(k * 0.262), cy + 1.0 + 15.0 * math.sin(k * 0.262)) for k in range(24)])
    whole = crook | ball
    sheet.lay(({(x + 5, y + 7) for x, y in whole} - whole) & held, (14, 10, 12), 0.6)
    rim = {(x + i, y + j) for x, y in whole for i in (-1, 0, 1) for j in (-1, 0, 1)} - whole
    sheet.lay(rim & held, (24, 17, 18), 1.0)
    bands = set().union(*(fill([(cx + r * math.cos(turn + off), cy + r * math.sin(turn + off)) for r, off in ((20.0, -0.12), (58.0, -0.09), (58.0, 0.09), (20.0, 0.12))]) for turn in (0.35, -1.45, -3.1)))
    for x, y in crook & held:
        colours = bronze if (x, y) in bands else old
        sheet.put(x, y, colours[3 if (x - 3, y - 3) not in crook else (0 if (x + 3, y + 3) not in crook else (2 if (x - 8, y - 8) not in crook else 1))])
    for x, y in (ball - crook) & held:
        lit = math.hypot(x - cx + 5.0, y - cy + 5.0)
        sheet.put(x, y, stone[3 if lit < 3.5 else (2 if lit < 10.0 else (1 if lit < 17.0 else 0))])
    noise = Noise(43)
    for x, y in held:  # the sand it still lies in, over its lower right
        over = (x - cx) * 0.62 + (y - cy) - 60.0 + 13.0 * (noise.deep(x / 22.0, y / 16.0, 2) - 0.5)
        if over > 0.0 and math.hypot(x - cx, y - cy) < 100.0:
            sheet.put(x, y, PIT_FLOOR[2][0 if over > 7.0 and noise.at(x / 20.0, y / 9.0) < 0.4 else 1] if over > 4.0 else PIT[2][3])


def dig() -> Sheet:
    """Where somebody's map said to dig: a great cross raked in the sand, and through it a pit cut with a spade, two steps
    down to damp dark sand, where a great old staff's head has come to light; the sand thrown up in heaps at two corners,
    the shovel left in one."""
    sheet, noise = Sheet(312, 248), Noise(37)
    for a, b in (((46.0, 40.0), (sheet.w - 44.0, sheet.h - 34.0)), ((sheet.w - 48.0, 36.0), (44.0, sheet.h - 38.0))):
        turn = math.atan2(b[1] - a[1], b[0] - a[0])
        for off in (-9.0, 0.0, 9.0):
            line = [(a[0] + (b[0] - a[0]) * i / 20 - math.sin(turn) * (off + 2.0 * math.sin(i * 0.9)), a[1] + (b[1] - a[1]) * i / 20 + math.cos(turn) * (off + 2.0 * math.sin(i * 0.9))) for i in range(21)]
            held = stroke(line, lambda t: 3.2 * min(1.0, t / 0.05, (1 - t) / 0.05) + 0.6)
            sheet.lay({(x + 2, y + 3) for x, y in held} - held, WHITE, 0.8)
            sheet.lay(held, DARK, 0.62)
    # The three cuts, each a spade's straight strokes, the lowest to the north: the steps down to it are on the near side.
    cuts: tuple[list[Point], ...] = (
        [(118, 96), (170, 84), (176, 70), (262, 64), (268, 54), (372, 60), (376, 74), (458, 82), (494, 104), (500, 176), (518, 182), (514, 300), (498, 306), (494, 392), (440, 398), (434, 416), (318, 422), (312, 412), (206, 418), (200, 402), (130, 392), (124, 330), (106, 324), (102, 206), (116, 200)],
        [(154, 134), (238, 122), (244, 112), (360, 108), (366, 118), (466, 130), (474, 206), (484, 212), (478, 318), (404, 324), (398, 336), (262, 340), (256, 331), (152, 324), (146, 232), (139, 226), (143, 178), (152, 174)],
        [(190, 170), (268, 160), (274, 151), (384, 156), (390, 164), (448, 170), (456, 226), (449, 278), (352, 288), (346, 279), (196, 282), (184, 222)])
    tall = (30, 32, 34)
    for level, cut in enumerate(cuts):
        held = fill([(float(x), float(y)) for x, y in cut])
        wall, floor, high = PIT[level], PIT_FLOOR[level], tall[level]
        for x, y in held:
            up = next((k for k in range(1, high + 13) if (x, y - k) not in held), 99)
            left = next((k for k in range(1, 23) if (x - k, y) not in held), 99)
            if up <= high:  # the far wall, seen whole: a facet for each stroke of the spade
                stroke_at = (x + 5.0 * math.sin((x // 24) * 2.3) + (up * 0.10)) / 24.0
                facet, along = math.floor(stroke_at), stroke_at % 1.0
                shade = 0 if along < 0.09 else (2 if (facet * 7 % 3 == 0) == (along < 0.55) else 1)
                if up < 4:
                    shade = 3
                elif up > high - 6 and along > 0.2:
                    shade = max(0, shade - 1)
                sheet.put(x, y, wall[shade])
            elif left <= 11:  # the wall on the sun's side, in shade
                sheet.put(x, y, wall[3 if left < 3 else (0 if (y // 22) % 3 == 0 and left > 5 else 1)])
            else:
                shaded = up <= high + 12 or left <= 22
                right = (x + 7, y) not in held or (x, y + 7) not in held
                bite = noise.deep(x / 40.0, y / 13.0, 2)
                sheet.put(x, y, wall[1] if shaded else (wall[3] if right and (x + 4, y) in held and (x, y + 4) in held else floor[0 if bite < 0.38 else (2 if bite > 0.64 else 1)]))
        if level == 0:  # a loose lip round the whole of it, bright where it faces the sun
            for x, y in held:
                loose = 2 + int(7.0 * noise.deep(x / 19.0, y / 19.0, 2) ** 1.6)
                for i, j in ((loose, 0), (0, loose), (-loose, 0), (0, -loose)):
                    if (x + i, y + j) not in held:
                        for k in range(1, loose + 1):
                            at = (x + (i > 0) * k - (i < 0) * k, y + (j > 0) * k - (j < 0) * k)
                            if at not in held:
                                sheet.put(at[0], at[1], WHITE if i + j > 0 else PALE)
        if level < 2:
            _steps(sheet, held, level, 196 + 6 * level, 262 - 8 * level, high)
    _great_head(sheet, held, 396.0, 216.0)
    _heap(sheet, noise, 92.0, 76.0, 74.0, 46.0)
    _heap(sheet, noise, 552.0, 420.0, 58.0, 40.0)
    dice = random.Random(41)
    for hx, hy in ((92.0, 76.0), (552.0, 420.0), (540.0, 90.0)):
        for _ in range(9):
            x, y, r = hx + dice.gauss(0, 44), hy + dice.gauss(8, 30), dice.uniform(3.5, 7.5)
            if min(x, y, sheet.w - x, sheet.h - y) < 14.0 or _inside([(float(a), float(b)) for a, b in cuts[0]], x, y):
                continue
            sheet.dab(x + 2.0, y + 3.0, r, SHADE, 0.45)
            sheet.dab(x, y, r, DUG[1])
            sheet.dab(x - r * 0.25, y - r * 0.3, r * 0.6, DUG[3])
    _shovel(sheet, 74.0, 100.0)
    return sheet


# --- treasure: the sea cave ---------------------------------------------------------------------

GROTTO = ramp("#0f4a63", "#136a83", "#1a8fa0", "#38bcbd", "#7fe6d6", "#d4fff0")


def grotto() -> Sheet:
    """A cave's floor with the sea come up through it, lit from below by the day outside: four pools of bright water, a
    bank of sand between them to every way in and a round one in the middle, nets of light over it all."""
    sheet, noise, net = Sheet(344, 280), Noise(71), Noise(72)
    cx, cy = sheet.w / 2, sheet.h / 2

    def deep(x: float, y: float) -> float:
        """Pixels in from the water's edge (below 0: sand)."""
        dx, dy = abs(x - cx), abs(y - cy)
        wave = 16.0 * (noise.deep(x / 60.0, y / 48.0, 2) - 0.5) + 4.0 * math.sin(x * 0.05 + y * 0.07)
        round_bank = (math.hypot(dx / 1.12, dy) - 158.0) * 0.9
        return min(round_bank, dx - 62.0 + 10.0 * math.sin(y * 0.02), dy - 54.0 + 8.0 * math.sin(x * 0.018)) + wave

    for y in range(sheet.h):
        for x in range(sheet.w):
            far = deep(x + 0.5, y + 0.5)
            bend = 26.0 * net.at(x / 70.0, y / 50.0 + 11.0)
            thread = abs(net.at((x + bend) / 58.0 + 9.0, (y + bend) / 34.0) - 0.5) + 0.05 * net.at(x / 40.0 + 3.0, y / 30.0)
            if far <= 0.0:
                if deep(x - 3.5, y - 4.5) > 0.0:
                    sheet.put(x, y, GROTTO[5], 150)
                elif far > -13.0:
                    sheet.put(x, y, DARK, round(120 * (1 + far / 13.0)))
                # The light the water throws up, thinning toward the middle.
                body = 1.0 - smooth(0.0, 78.0, -far)
                if thread < 0.040 and body > 0.05:
                    sheet.over(x, y, GROTTO[4], 0.45 * math.ceil(body * 4) / 4)
                continue
            if deep(x - 3.0, y - 4.0) <= 0.0:
                sheet.put(x, y, GROTTO[0])
                continue
            shade = min(4, math.floor(far / 24.0 + 2.6 * (noise.deep(x / 74.0, y / 46.0, 2) - 0.5) + 1.2))
            colour = GROTTO[max(1, shade)]
            if thread < 0.044:
                colour = GROTTO[min(5, shade + 1)] if shade < 4 else GROTTO[5]
            sheet.put(x, y, colour)
    return sheet


ROCK = {"Stone": ("#1d2a3d", "#35495e", "#5f8291")}


def _worn(parts: list[sr.Part], w: int, h: int, shades: dict[str, tuple[str, str, str]]) -> object:
    """`parts` drawn, each material of `shades` in this place's own three shades of it."""
    worn = {was: now for name, colours in shades.items() for was, now in zip(PALETTE[name], colours)}
    drawn = sr.draw(parts, w, h)
    drawn.pixels = [[worn.get(c, c) if c is not None else None for c in row] for row in drawn.pixels]
    return drawn


def cave_wall(kind: int) -> object:
    """The cave's wall behind its north lip: blocks of wet rock heaped against the dark, the light of the water on
    their faces."""
    dice, parts = random.Random(200 + kind), []

    def rock(x: float, foot: float, wide: float, high: float, colour: str | None = None) -> None:
        """One block: broad at its foot, broken at its top, a face turned away on its right."""
        left, right = x - wide / 2, x + wide / 2
        peak = x + dice.uniform(-0.18, 0.12) * wide
        outline = [(left - 1.0, foot), (left + wide * dice.uniform(0.0, 0.06), foot - high * dice.uniform(0.40, 0.55)), (left + wide * dice.uniform(0.12, 0.2), foot - high * dice.uniform(0.78, 0.9)), (peak, foot - high), (peak + wide * 0.2, foot - high * dice.uniform(0.88, 0.96)), (right - wide * dice.uniform(0.04, 0.14), foot - high * dice.uniform(0.5, 0.7)), (right + 1.0, foot)]
        if colour is not None:
            parts.append(sr.poly(outline, colour=colour))
            return
        parts.append(sr.poly(outline, bevel=3.0, material="Stone"))
        edge = peak + wide * 0.2
        parts.append(sr.poly([(edge, foot - high * 0.90), outline[5], (right, foot), (edge + wide * 0.10, foot), (edge - wide * 0.03, foot - high * 0.45)], colour=PALETTE["Stone"][0], material="Stone", seam=False))

    for x, wide, high in ((16.0, 38.0, 70.0), (47.0, 46.0, 88.0), (82.0, 48.0, 76.0), (107.0, 30.0, 60.0)):
        rock(x if kind == 0 else 122.0 - x, 95.0, wide * dice.uniform(0.92, 1.0), high * dice.uniform(0.94, 1.02), "#152033")
    for x, wide, high in ((22.0, 42.0, 50.0), (96.0, 44.0, 46.0), (60.0, 50.0, 62.0)):
        rock(x if kind == 0 else 118.0 - x, 95.0, wide, high * dice.uniform(0.9, 1.08))
    for x, wide, high in ((8.0, 20.0, 20.0), (40.0, 28.0, 26.0), (80.0, 30.0, 23.0), (108.0, 22.0, 17.0)):
        rock(x if kind == 0 else 117.0 - x, 95.0, wide, high)
    # The water's light, in broken lines on the wet foot of the rock.
    for k in range(6):
        x, y = 14.0 + 16.0 * k + dice.uniform(-3.0, 3.0), dice.uniform(60.0, 80.0)
        parts.append(strokes([[(x, y), (x + 4.0, y - 2.0), (x + 8.0, y - 0.6), (x + 12.0, y - 2.6)]], "#38bcbd" if k % 3 else "#7fe6d6", 0.42))
    return _worn(parts, 120, 96, ROCK)


# --- treasure: the staff that took root ---------------------------------------------------------

BLOSSOM = ramp("#a04a6c", "#dd7f9c", "#f7b6c2", "#ffe9e4")


def _flower(sheet: Sheet, x: float, y: float, r: float, turn: float) -> None:
    for i in range(5):
        a = turn + math.tau * i / 5
        sheet.dab(x + math.cos(a) * r + 1, y + math.sin(a) * r * 0.86 + 2, r * 0.72, SHADOW, 0.35)
    for i in range(5):
        a = turn + math.tau * i / 5
        px, py = x + math.cos(a) * r, y + math.sin(a) * r * 0.86
        sheet.dab(px, py, r * 0.72, BLOSSOM[1])
        sheet.dab(px - r * 0.16, py - r * 0.2, r * 0.46, BLOSSOM[2])
    sheet.dab(x, y, r * 0.42, rgb("#ffe08a"))


def sun_blossom() -> Sheet:
    """The one hole in the roof over the staff that took root: a long round of sun, its blossoms come down all through
    it, thickest in the middle."""
    sheet, noise, dice = Sheet(280, 212), Noise(63), random.Random(63)

    def inside(x: float, y: float) -> float:
        u, v = (x - sheet.w / 2) / (sheet.w / 2 - 12), (y - sheet.h / 2) / (sheet.h / 2 - 12)
        return 0.90 - math.hypot(u, v) + 0.34 * (noise.deep(x / 66, y / 58, 2) - 0.5)

    _sun(sheet, inside, 63)
    for i in range(150):
        far, turn = dice.random() ** 0.6, dice.uniform(0, math.tau)
        x, y = sheet.w / 2 + math.cos(turn) * far * (sheet.w / 2 - 26), sheet.h / 2 + math.sin(turn) * far * (sheet.h / 2 - 24)
        if i % 4 == 0:
            _flower(sheet, x, y, dice.uniform(3.4, 5.0), dice.uniform(0, 6))
        else:
            petal = fill(leaf((x, y), dice.uniform(0, math.tau), dice.uniform(6.0, 9.5), dice.uniform(1.8, 2.8)))
            sheet.lay({(px + 1, py + 2) for px, py in petal}, SHADOW, 0.30)
            sheet.lay(petal, BLOSSOM[dice.choice((1, 2, 2, 3))], 1.0)
    return sheet


def rooted_staff() -> object:
    """A wizard's staff somebody threw away and the jungle took in: its foot gone to roots, its shaft thick with bark
    above its old gold bands, its crook grown on into boughs in leaf and blossom, its stone still held in it."""
    bark, green = dict(material="Wood", surface="grain"), dict(material="Leaf", surface="pores")
    parts: list[sr.Part] = []

    def clump(x: float, y: float, r: float, seed: int) -> None:
        dice = random.Random(seed)
        for k in range(11):
            a, far = math.tau * k / 11 + dice.uniform(-0.2, 0.2), r * dice.uniform(0.55, 0.95)
            px, py = x + math.cos(a) * far, y + math.sin(a) * far * 0.72
            tip = (px + math.cos(a) * 6.0, py + math.sin(a) * 4.0 + 1.6)
            side = (-math.sin(a) * 2.7, math.cos(a) * 2.7)
            mid = ((px + tip[0]) / 2, (py + tip[1]) / 2)
            back = (px - math.cos(a) * 4.0, py - math.sin(a) * 3.0)
            parts.append(sr.poly([back, (mid[0] + side[0], mid[1] + side[1]), tip, (mid[0] - side[0], mid[1] - side[1])], bevel=0.7, colour=PALETTE["Leaf"][0 if a % math.tau < math.pi else 1], material="Leaf"))
        parts.append(sr.ball((x, y), r * 0.78, r * 0.60, **green))
        for k in range(4):
            a = math.tau * k / 4 + seed
            fx, fy = x + math.cos(a) * r * 0.52, y + math.sin(a) * r * 0.38
            parts.extend(sr.ball((fx + math.cos(p) * 1.5, fy + math.sin(p) * 1.4), 1.25, 1.2, colour="#f7b6c2", seam=False) for p in (0.3, 1.56, 2.8, 4.1, 5.3))
            parts.append(sr.ball((fx, fy), 0.8, 0.8, colour="#ffe08a", seam=False))

    clump(24.0, 34.0, 15.0, 1)
    clump(75.0, 25.0, 15.0, 2)
    for a, b, r0, seed in (((46.0, 98.0), (12.0, 112.0), 4.8, 51), ((52.0, 98.0), (86.0, 111.0), 4.8, 52), ((47.0, 100.0), (30.0, 117.0), 4.4, 53), ((51.0, 100.0), (66.0, 117.0), 4.4, 54)):
        parts.append(spine([a, ((a[0] * 2 + b[0]) / 3, a[1] + 8.0), ((a[0] + b[0] * 2) / 3, b[1] - 2.0), b], r0, 1.4, seed=seed, **bark))
    parts.append(spine([(45.0, 78.0), (34.0, 70.0), (24.0, 56.0), (25.0, 44.0), (19.0, 32.0)], 3.6, 1.6, seed=61, **bark))
    parts.append(spine([(66.0, 48.0), (72.0, 38.0), (76.0, 26.0)], 3.0, 1.6, seed=62, **bark))
    parts.append(spine([(49.0, 106.0), (48.0, 92.0), (49.0, 78.0), (46.0, 68.0)], 7.4, 5.6, seed=63, **bark))
    crook = [(46.0, 70.0), (39.0, 58.0), (35.0, 44.0), (38.0, 30.0), (48.0, 22.0), (59.0, 25.0), (65.0, 35.0), (63.0, 46.0), (55.0, 50.0)]
    parts.append(spine(crook, 5.8, 2.8, seed=64, **bark))
    stone = [(50.0, 27.4), (56.0, 35.0), (51.0, 45.0), (45.0, 36.0)]
    parts += [sr.poly(stone, bevel=1.4, material="Water", glint=True)]
    parts += [sr.poly([(41.4, 83.4), (49.0, 85.0), (56.4, 83.4), (56.4, 87.0), (49.0, 88.8), (41.2, 87.2)], bevel=0.9, material="Spark"), sr.poly([(41.6, 75.0), (48.4, 76.8), (55.0, 74.8), (55.6, 78.2), (48.8, 80.2), (42.0, 78.6)], bevel=0.9, material="Spark")]
    # A burl with its eyes shut, as every cast-off staff's here.
    parts.append(sr.ball((48.6, 96.0), 8.4, 6.0, **bark))
    parts.append(strokes([[(42.6, 95.6), (44.4, 97.2), (46.4, 95.8)], [(50.8, 95.8), (52.8, 97.2), (54.6, 95.6)]], OUTLINE, 0.6))
    clump(40.0, 16.0, 13.0, 3)
    clump(62.0, 13.0, 11.0, 4)
    clump(20.0, 24.0, 11.0, 5)
    return _worn(parts, 96, 122, {"Wood": ("#33262b", "#6b4a3a", "#a57a52"), "Leaf": ("#1b4a34", "#46823e", "#a8c65a")})


# --- secret: the den behind the thicket ---------------------------------------------------------


def den_floor() -> Sheet:
    """Earth trodden bare: somebody lives here."""
    sheet, noise = Sheet(216, 132), Noise(91)
    earth = ramp("#2c2a20", "#3e3828", "#4d4430")
    for y in range(sheet.h):
        for x in range(sheet.w):
            u, v = (x - sheet.w / 2) / (sheet.w / 2 - 14), (y - sheet.h / 2) / (sheet.h / 2 - 12)
            body = 0.92 - math.hypot(u, v) + 0.34 * (noise.deep(x / 54.0, y / 40.0, 2) - 0.5)
            if body > 0.0:
                sheet.put(x, y, earth[1 if noise.at(x / 30.0, y / 12.0) < 0.62 else 2] if body > 0.10 else earth[0], 255 if body > 0.10 else 170)
    return sheet


def den_mat() -> Sheet:
    """Somebody's bed: a mat woven of palm leaves, a pillow of moss at its head, a row of shells kept at its foot."""
    sheet, noise, dice = Sheet(108, 74), Noise(91), random.Random(91)
    # The mat: strips over and under one another, its edge bound, leaning a little.
    straw = ramp("#5b4d26", "#84703a", "#a98f4c", "#c9b066")
    turn, mx, my = -0.12, 98.0, 74.0
    cs, sn = math.cos(turn), math.sin(turn)
    for y in range(sheet.h):
        for x in range(sheet.w):
            a, b = (x - mx) * cs + (y - my) * sn, -(x - mx) * sn + (y - my) * cs
            frayed = 6.0 * noise.at(b / 3.0, 5.0)
            if abs(a) < 88.0 + frayed and abs(b) < 58.0:
                i, j = math.floor(a / 11.0), math.floor(b / 11.0)
                over = (i + j) % 2 == 0
                edge = (b % 11.0) if over else (a % 11.0)
                shade = 0 if edge < 1.3 else (3 if edge < 4.0 else (2 if edge < 8.0 else 1))
                if abs(b) > 53.0:
                    shade = 1 if (math.floor(a) // 4) % 2 else 3
                sheet.put(x, y, straw[shade])
            elif abs(a - 5.0) < 90.0 and abs(b - 6.0) < 59.0:
                sheet.over(x, y, SHADOW, 0.5)
    # A pillow of moss at its head, dented.
    for y in range(22, 132):
        for x in range(14, 70):
            far = math.hypot((x - 42.0) / 21.0, (y - 80.0) / 40.0)
            if far < 1.0:
                slope = noise.at(x / 6.0, y / 5.0) - noise.at((x + 3) / 6.0, (y + 3) / 5.0)
                sheet.put(x, y, MOSS[max(1, min(4, 3 + (1 if slope > 0.09 else 0) - (1 if slope < -0.09 else 0) - (1 if far > 0.84 else 0)))])
    for i in range(6):
        _fan(sheet, 192.0 + i * 1.5, 14.0 + i * 24.0, math.pi / 2 + dice.uniform(-0.3, 0.3), 7.2, SHELLS[i % 4])
    return sheet


def den_fire() -> Sheet:
    """Their fire: a ring of stones round old ash, two sticks with an ember left in them."""
    sheet, noise = Sheet(58, 48), Noise(91)
    # The fire's ring, its ash, one ember.
    fx, fy = sheet.w / 2, sheet.h / 2
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot((x - fx) / 40.0, (y - fy) / 31.0) + 0.2 * (noise.at(x / 9.0, y / 7.0) - 0.5)
            if far < 1.0:
                sheet.put(x, y, rgb("#1a1718") if far > 0.62 else (rgb("#77727f") if noise.at(x / 7.0, y / 5.0) > 0.45 else rgb("#4a4654")))
    for i, (a, b) in enumerate((((-20.0, 8.0), (16.0, -12.0)), ((-14.0, -14.0), (22.0, 10.0)))):
        stick = stroke([(fx + a[0], fy + a[1]), (fx + b[0], fy + b[1])], lambda t: 3.6 - t)
        sheet.lay(stick, rgb("#261c1c"), 1.0)
        sheet.lay({(x - 1, y - 1) for x, y in stick if (x + y) % 9 < 3}, rgb("#e8763a" if i else "#ffb454"), 0.9)
    for i in range(11):
        a = math.tau * i / 11
        x, y = fx + math.cos(a) * 46.0, fy + math.sin(a) * 36.0
        r = 8.0 + 2.0 * math.sin(i * 2.1)
        sheet.dab(x + 2, y + 4, r, SHADOW, 0.6)
        sheet.dab(x, y, r, rgb("#39405c"))
        sheet.dab(x - 1, y - 1.4, r * 0.80, rgb("#69708c"))
        sheet.dab(x - 2, y - 3.0, r * 0.42, rgb("#b0b2ba"))
    return sheet


def shelter() -> object:
    """A shelter against the trees: palm leaves laid over a crooked pole on two forked sticks, dark behind; strings of
    shells and a wizard's old bell hung from it, a staff's crook leant beside, eyes shut."""
    wood = dict(material="Wood", surface="grain")
    parts: list[sr.Part] = [sr.poly([(16.0, 74.0), (24.0, 34.0), (108.0, 32.0), (118.0, 74.0)], colour="#0b1713")]
    parts += [strokes([[(30.0 + 9.0 * i, 40.0), (27.0 + 10.0 * i, 73.0)] for i in range(9)], "#12251c", 1.3)]
    for x, lean, seed in ((20.0, 3.0, 1), (113.0, -3.0, 2)):
        parts.append(spine([(x, 80.0), (x + lean * 0.4, 56.0), (x + lean, 26.0)], 3.2, 2.4, seed=seed, **wood))
        parts.append(spine([(x + lean * 0.8, 34.0), (x + lean - 5.0, 22.0)], 2.0, 1.3, seed=seed + 4, **wood))
    dice = random.Random(17)
    # Leaves over it, the hind ones first, each a rib with its blade cut to fingers.
    for row, (y, shade) in enumerate(((24.0, 0), (25.0, 1))):
        for i in range(10 - row):
            x = 12.0 + row * 6.0 + i * 12.4 + dice.uniform(-1.5, 1.5)
            long, lean = dice.uniform(24.0, 31.0) - row * 6.0, dice.uniform(-4.0, 4.0)
            for part in frond_part((x, y - 11.0), (x + lean, y + long - 6.0), 8.6, shade):
                parts.append(part)
    parts.append(spine([(6.0, 17.0), (44.0, 18.6), (90.0, 16.0), (130.0, 18.0)], 4.2, 3.6, seed=9, **wood))
    for x in (22.0, 60.0, 108.0):
        parts.append(strokes([[(x, 13.0), (x + 2.0, 22.0)], [(x + 2.4, 13.0), (x + 4.4, 22.0)]], "#b08e5e", 0.7))
    for x, long in ((38.0, 15.0), (88.0, 18.0)):
        parts.append(strokes([[(x, 44.0), (x, 44.0 + long)]], "#b08e5e", 0.45))
        parts += [sr.ball((x, 48.0 + 5.0 * k), 1.9, 1.7, material="Bone") for k in range(int(long // 5))]
    parts.append(strokes([[(67.0, 42.0), (67.0, 50.0)]], "#b08e5e", 0.45))
    parts.append(sr.poly([(64.0, 51.0), (67.0, 48.6), (70.0, 51.0), (71.6, 57.0), (62.4, 57.0)], bevel=0.8, material="Spark"))
    parts.append(sr.ball((67.0, 58.2), 1.3, 1.2, material="Stone"))
    crook = [sr.rod((0.0, 4.0), (0.0, 34.0), 2.1, 2.1, seed=11, **wood), *ga._upper("crook")]
    parts += ga.about(ga._shift(crook, 100.0, 48.0), (100.0, 82.0), 0.0, 0.0, -0.14)
    return _worn(parts, 136, 88, {"Wood": ("#33262b", "#6b4a3a", "#a57a52"), "Leaf": ("#1b4a34", "#46823e", "#a8c65a")})


def frond_part(start: Point, end: Point, wide: float, shade: int) -> list[sr.Part]:
    """A palm leaf hanging from `start` to `end`: its blade cut to fingers down both sides, its rib."""
    dx, dy = end[0] - start[0], end[1] - start[1]
    long = math.hypot(dx, dy)
    ax, ay = dx / long, dy / long
    sides: list[list[Point]] = [[], []]
    for i in range(8):
        t = i / 7
        reach = wide * math.sin(math.pi * (0.2 + 0.72 * t)) ** 0.8
        for side, line in ((-1.0, sides[0]), (1.0, sides[1])):
            x, y = start[0] + dx * t, start[1] + dy * t
            line += [(x - ay * side * 0.8, y + ax * side * 0.8), (x - ay * side * reach + ax * 4.0, y + ax * side * reach + ay * 4.0)]
    tip = (end[0] + ax * 4.0, end[1] + ay * 4.0)
    return [sr.poly([*sides[0], tip, *reversed(sides[1])], bevel=0.7, colour=PALETTE["Leaf"][shade], material="Leaf"), strokes([[start, end]], PALETTE["Leaf"][min(2, shade + 1)], 0.45)]


# --- secret: the hollow under the great tree ----------------------------------------------------

GLOW = ramp("#1f6f6a", "#3fb8a0", "#8ff0c8", "#e2fff0")


def root_hall() -> Sheet:
    """The hollow a great tree stands over, seen from above: its roots come in from all sides and run down toward the
    middle, thick as walls at the edge, small lit mushrooms along them, the earth between trodden bare."""
    sheet, noise, dice = Sheet(280, 280), Noise(113), random.Random(113)
    cx, cy = sheet.w / 2, sheet.h / 2
    earth = ramp("#2f2822", "#43382d", "#544636", "#645440")
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot((x - cx) / (cx - 8.0), (y - cy) / (cy - 8.0)) + 0.24 * (noise.deep(x / 60.0, y / 50.0, 2) - 0.5)
            if far < 1.0:
                bed = noise.deep(x / 44.0, y / 20.0, 2)
                shade = (1 if bed < 0.40 else (3 if bed > 0.66 else 2)) - (1 if far > 0.86 else 0)
                sheet.put(x, y, earth[max(0, shade)], 255 if far < 0.95 else 180)
    # Ways in from the west, the east and one long side stay clear of the big ones, whichever side that is.
    for i in range(14):
        turn = math.tau * (i + 0.5) / 14 + dice.uniform(-0.08, 0.08)
        if min(abs(math.cos(turn)), abs(math.sin(turn))) < 0.30:
            continue
        reach = 1.0 / max(abs(math.cos(turn)) / (cx - 14.0), abs(math.sin(turn)) / (cy - 14.0))
        x, y = cx + math.cos(turn) * reach, cy + math.sin(turn) * reach
        _root(sheet, dice, (x, y), turn + math.pi + dice.uniform(-0.25, 0.25), dice.uniform(170.0, 215.0), dice.uniform(12.0, 17.0), noise, 3)
    for at, count in (((92.0, 128.0), 7), ((470.0, 150.0), 6), ((118.0, 452.0), 6), ((452.0, 430.0), 8)):
        for _ in range(count):
            _mushroom(sheet, at[0] + dice.gauss(0, 24), at[1] + dice.gauss(0, 17), dice.uniform(4.0, 9.0))
    return sheet


def _mushroom(sheet: Sheet, x: float, y: float, r: float) -> None:
    """A lit mushroom from above: its glow on the earth, its cap, its pale middle."""
    sheet.dab(x, y + 1, r * 2.0, GLOW[1], 0.14)
    sheet.dab(x + 1.5, y + 2.5, r, (10, 20, 18), 0.6)
    sheet.dab(x, y, r, GLOW[0])
    sheet.dab(x - 0.5, y - 0.7, r * 0.82, GLOW[1])
    for i in range(5):  # pale flecks, as a cap has
        a = math.tau * i / 5 + x
        sheet.dab(x + math.cos(a) * r * 0.5, y - 0.6 + math.sin(a) * r * 0.46, max(0.8, r * 0.15), GLOW[2])
    sheet.dab(x - 0.4, y - 0.8, max(0.9, r * 0.24), GLOW[3])


def root_wall(kind: int) -> object:
    """The great tree's roots where they come down behind the north lip: some thick as a door is wide, one over another, hung with
    fine ones, lit mushrooms on their steps."""
    dice, bark, parts = random.Random(300 + kind), dict(material="Wood", surface="grain"), []
    parts.append(sr.poly([(4.0, 92.0), (8.0, 20.0), (50.0, 6.0), (104.0, 14.0), (112.0, 92.0)], colour="#0b1713"))
    foots = ((8.0, 5.0), (27.0, 8.0), (52.0, 7.0), (74.0, 9.0), (98.0, 6.0))
    for i, (x, r) in enumerate(foots if kind == 0 else tuple((116.0 - a, b) for a, b in foots)):
        top = 58.0 + (x - 58.0) * 0.62 + dice.uniform(-5.0, 5.0)
        sway = dice.uniform(-9.0, 9.0)
        parts.append(spine([(x, 93.0), (x + sway * 0.5, 72.0), ((x + top) / 2 + sway, 44.0), (top, 4.0)], r, r * 0.72, seed=20 + i + kind * 9, **bark))
        if i in (1, 3):
            side = 1.0 if i == 1 else -1.0
            parts.append(spine([(x + sway * 0.4, 66.0), (x + side * 13.0, 78.0), (x + side * 17.0, 93.0)], r * 0.46, r * 0.30, seed=50 + i, **bark))
            for k in range(3):
                mx, my = x - side * (r - 1.0) + side * k * 0.8, 58.0 + 9.0 * k
                parts += [sr.ball((mx, my + 1.4), 1.0, 1.8, material="Bone"), sr.ball((mx, my), 3.6 - 0.5 * k, 2.0, colour="#3fb8a0"), sr.ball((mx - 0.7, my - 0.6), 1.7, 0.9, colour="#8ff0c8", seam=False)]
    parts.append(strokes([[(14.0 + 19.0 * k, 14.0), (15.0 + 19.0 * k + dice.uniform(-3, 3), 30.0), (14.0 + 19.0 * k + dice.uniform(-3, 3), dice.uniform(38.0, 56.0))] for k in range(6)], "#33262b", 0.5))
    return _worn(parts, 116, 96, {"Wood": ("#2a2020", "#4a3628", "#7d6040")})


def looks() -> Looks:
    """Every file drawn here."""
    return {
        HERE / "shell_ring@2x.png": shell_ring,
        HERE / "sail@2x.png": sail,
        HERE / "dig@2x.png": dig,
        HERE / "grotto@2x.png": grotto,
        HERE / "cave_wall_a@2x.png": lambda: cave_wall(0),  # type: ignore[dict-item, return-value]
        HERE / "cave_wall_b@2x.png": lambda: cave_wall(1),  # type: ignore[dict-item, return-value]
        HERE / "sun_blossom@2x.png": sun_blossom,
        HERE / "rooted_staff@2x.png": rooted_staff,  # type: ignore[dict-item]
        HERE / "den_floor@2x.png": den_floor,
        HERE / "den_mat@2x.png": den_mat,
        HERE / "den_fire@2x.png": den_fire,
        HERE / "shelter@2x.png": shelter,  # type: ignore[dict-item]
        HERE / "root_hall@2x.png": root_hall,
        HERE / "root_wall_a@2x.png": lambda: root_wall(0),  # type: ignore[dict-item, return-value]
        HERE / "root_wall_b@2x.png": lambda: root_wall(1),  # type: ignore[dict-item, return-value]
    }


def main(argv: list[str] | None = None) -> int:
    return run("shore_places_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
