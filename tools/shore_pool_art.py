#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Lost Shore's fountain: a pool in living rock, sunk in the sand (core/base/room_basin.gd says how a room brings one;
content/rooms/shore/shore_basin.tres is this one). Two pictures at 2x detail in content/rooms/shore/places/, each four frames
side by side, one for each way a room is laid, for the light stays in the upper left:

- `rock_pool@2x.png`: the ring of stones and the bared hollow, with no water in it;
- `rock_pool_bed@2x.png`: where the liquid stands (red: how deep; green: how much it covers; blue: how far from the pool;
  see-through: where it foams as it spills).

    python3 tools/shore_pool_art.py            # writes both
    python3 tools/shore_pool_art.py --check    # fails when a file differs from what the rules draw

The stones are shapes with a height, seen from the front and a little above and lit by their slopes; everything stands in one
plan (pixels from the pool's middle), which a mirroring turns over before anything is lit. Python 3.10 and the standard
library only.
"""

from __future__ import annotations

import math
import random
import sys
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shore_lying_art import DEEP, GOLD, PALE, SHADE, WHITE  # noqa: E402
from shore_paint import RGB, ROOT, Looks, Noise, Point, Sheet, fill, rgb, run, smooth, stroke  # noqa: E402

HERE = ROOT / "content/rooms/shore/places"
# A frame (world units), the pool's middle in its own.
W, H = 124, 108
CX, CY = float(W), float(H)
# The pool's half size (pixels: the room's `fountain` zone is 80 by 64 units), and how much of a height is seen as up.
HALF = (79.0, 62.0)
UP = 0.62
# The light, from the upper left.
LIGHT = (-0.50, -0.52, 0.69)
# What core/base/room_basin.gd calls REACH, and the .tres `deep` (world units).
POOL_REACH = 24.0
DEEPEST = 30.0
# Half the width of the way out of it, where the room's stream begins (only its low lip's stones stand there).
GAP_HALF = 14.0
# The stream's line from the pool's middle (pixels), as shore_fountain.shape.json's ground has it.
STREAM = ((30.0, 24.0), (60.0, 46.0), (112.0, 94.0), (150.0, 130.0))


def _ramp(*colours: str) -> tuple[RGB, ...]:
    return tuple(rgb(c) for c in colours)


ROCKS = (
    _ramp("#2f2c44", "#4d4965", "#6f6a84", "#9a94a6", "#cbc5c8"),
    _ramp("#3a2f3c", "#5d4d56", "#836f70", "#ad9889", "#dccbb0"),
    _ramp("#28324a", "#42506a", "#637389", "#8fa0ac", "#c3d0d0"),
)
LINE = rgb("#1d1a2c")
WET = _ramp("#17182a", "#24273c", "#343a50", "#4a5468", "#6f7f8c")
WET_SAND = _ramp("#5a4a40", "#77634e", "#96805f")
WEED = _ramp("#2a3f2a", "#435c30", "#69803a", "#9aa950")
STAR = _ramp("#7a2f2c", "#c4502f", "#ee8648", "#ffc27a")
SHELL = _ramp("#7d7280", "#c9bfb4", "#f7f0e0")


@dataclass(frozen=True)
class Stone:
    """A stone of the ring: where round the pool its middle is (degrees), how far out of the pool's edge, half its length
    along the edge and across it, its height, how it is turned from the edge, its colours."""

    turn: float
    out: float
    along: float
    across: float
    high: float
    skew: float
    rock: int
    seed: int


# No two alike: long low slabs, a tall one, wedges between.
STONES = (
    Stone(62.0, 6.0, 17.0, 14.0, 15.0, 0.25, 0, 1),
    Stone(83.0, 8.0, 22.0, 12.0, 11.0, -0.10, 1, 2),
    Stone(103.0, 5.0, 12.0, 11.0, 13.0, 0.30, 2, 3),
    Stone(120.0, 9.0, 20.0, 15.0, 16.0, 0.12, 0, 4),
    Stone(141.0, 6.0, 15.0, 13.0, 12.0, -0.30, 1, 5),
    Stone(157.0, 10.0, 13.0, 17.0, 19.0, 0.10, 0, 6),
    Stone(176.0, 7.0, 21.0, 13.0, 13.0, -0.08, 2, 7),
    Stone(197.0, 7.0, 14.0, 12.0, 17.0, 0.22, 1, 8),
    Stone(217.0, 11.0, 25.0, 19.0, 25.0, -0.12, 0, 9),
    Stone(239.0, 6.0, 13.0, 11.0, 14.0, 0.20, 2, 10),
    Stone(256.0, 8.0, 21.0, 13.0, 18.0, 0.06, 1, 11),
    Stone(275.0, 6.0, 14.0, 12.0, 13.0, -0.25, 0, 12),
    Stone(293.0, 9.0, 19.0, 15.0, 22.0, 0.14, 0, 13),
    Stone(313.0, 6.0, 15.0, 12.0, 14.0, -0.18, 1, 14),
    Stone(331.0, 9.0, 18.0, 16.0, 20.0, 0.10, 2, 15),
    Stone(351.0, 6.0, 15.0, 12.0, 12.0, -0.15, 0, 16),
    Stone(371.0, 8.0, 17.0, 14.0, 17.0, 0.20, 1, 17),
)
# Small ones, wedged behind and beside the big: turn, out, radius.
PEBBLES = ((67.0, 25.0, 7.5), (73.0, 31.0, 4.0), (126.0, 26.0, 5.0), (131.0, 33.0, 3.5), (149.0, 27.0, 8.0), (188.0, 23.0, 7.0), (194.0, 29.0, 4.0),
    (247.0, 21.0, 7.5), (284.0, 23.0, 5.5), (303.0, 25.0, 8.5), (309.0, 32.0, 4.0), (318.0, 27.0, 5.0), (359.0, 25.0, 6.0), (24.0, 19.0, 7.0), (20.0, 28.0, 3.5),
    # The lip its water spills over: low ones, in and out of line, water between them.
    (28.6, 3.0, 5.0), (35.2, 0.0, 3.4), (40.6, 6.0, 4.6))


def _edge(turn: float) -> Point:
    """Where the pool's edge is `turn` degrees round it: a worn box, in and out a little."""
    a = math.radians(turn)
    c, s = math.cos(a), math.sin(a)
    r = (abs(c / HALF[0]) ** 2.7 + abs(s / HALF[1]) ** 2.7) ** (-1 / 2.7)
    r *= 1.0 + 0.030 * math.sin(3 * a + 0.8) + 0.022 * math.sin(5 * a + 2.1)
    return c * r, s * r


def _placed(turn: float, out: float) -> tuple[float, float, float]:
    """A place `out` pixels outside the edge, and the way the edge runs there."""
    x, y = _edge(turn)
    a, b = _edge(turn - 3.0), _edge(turn + 3.0)
    run_way = math.atan2(b[1] - a[1], b[0] - a[0])
    return x + math.sin(run_way) * out, y - math.cos(run_way) * out, run_way


def _way_half(down: float) -> float:
    """Half the width of the pool's way out, `down` pixels along it."""
    return GAP_HALF + 4.0 + max(0.0, down) * 0.16 + 2.0 * math.sin(down * 0.23)


class Rock:
    """A stone as it stands in a mirroring: its height at a place of the plan."""

    def __init__(self, number: int, x: float, y: float, way: float, along: float, across: float, high: float, rock: int, seed: int, sx: float, sy: float) -> None:
        dice = random.Random(seed * 77 + 5)
        self.number, self.x, self.y, self.high, self.rock = number, x * sx, y * sy, high, rock
        self.reach = max(along, across) * 1.3
        self.c, self.s, self.sx, self.sy = math.cos(way), math.sin(way), sx, sy
        self.along, self.across = along, across
        # Its outline: seven or eight worn corners. Its faces: planes that cut its dome.
        count = dice.randint(6, 8)
        self.sides = [(math.tau * (i + dice.uniform(-0.28, 0.28)) / count, dice.uniform(0.86, 1.08)) for i in range(count)]
        self.cuts = [(dice.uniform(0, math.tau), dice.uniform(0.25, 0.85), dice.uniform(0.72, 1.0)) for _ in range(4)]
        self.noise = Noise(seed + 400)

    def at(self, px: float, py: float) -> float:
        """Its height at a place of the plan (0 or less: outside)."""
        dx, dy = (px - self.x) * self.sx, (py - self.y) * self.sy
        u, v = (dx * self.c + dy * self.s) / self.along, (-dx * self.s + dy * self.c) / self.across
        far = max(u * math.cos(a) + v * math.sin(a) - r + 1.0 for a, r in self.sides)
        far = 0.72 * far + 0.28 * math.hypot(u, v)
        if far >= 1.0:
            return 0.0
        top = (1.0 - max(0.0, far) ** 3.2) ** 0.62
        for a, lean, tall in self.cuts:
            top = min(top, tall - lean * 0.55 * (u * math.cos(a) + v * math.sin(a)))
        return max(0.0, self.high * (top + 0.10 * (self.noise.deep(dx / 9.0 + 20.0, dy / 9.0 + 20.0, 2) - 0.5)))


class Pool:
    """The whole thing in one mirroring: who is seen at each pixel, and where the liquid stands."""

    def __init__(self, mirror: int) -> None:
        self.sx, self.sy = (-1.0 if mirror & 1 else 1.0), (-1.0 if mirror & 2 else 1.0)
        self.noise = Noise(611)
        self.w, self.h = W * 2, H * 2
        self.rocks: list[Rock] = []
        for s in STONES:
            x, y, way = _placed(s.turn, s.out)
            self.rocks.append(Rock(len(self.rocks), x, y, way + s.skew, s.along, s.across, s.high, s.rock, s.seed, self.sx, self.sy))
        for i, (turn, out, r) in enumerate(PEBBLES):
            x, y, way = _placed(turn, out)
            self.rocks.append(Rock(len(self.rocks), x, y, way + i, r * 1.15, r * 0.9, r * 0.9, i % 3, 60 + i, self.sx, self.sy))
        # Which rock is seen at a pixel, its height there and its light (0 to 1).
        self.seen: dict[tuple[int, int], tuple[int, float, float]] = {}
        # The pixels a rock's foot stands on (its place in the plan).
        self.foot: set[tuple[int, int]] = set()
        for rock in sorted(self.rocks, key=lambda r: r.y):
            self._stand(rock)
        self._water()

    def _stand(self, rock: Rock) -> None:
        for x in range(math.floor(rock.x - rock.reach), math.ceil(rock.x + rock.reach) + 1):
            y = math.floor(rock.y - rock.reach)
            while y < rock.y + rock.reach + 1:
                z = rock.at(x + 0.5, y)
                if z > 0.0:
                    e = 0.8
                    nx = (rock.at(x + 0.5 - e, y) - rock.at(x + 0.5 + e, y)) / (2 * e)
                    ny = (rock.at(x + 0.5, y - e) - rock.at(x + 0.5, y + e)) / (2 * e)
                    long = math.sqrt(nx * nx + ny * ny + 1.0)
                    lit = (nx * LIGHT[0] + ny * LIGHT[1] + LIGHT[2]) / long
                    self.seen[(math.floor(x + CX), math.floor(y - z * UP + CY))] = (rock.number, z, lit)
                    self.foot.add((math.floor(x + CX), math.floor(y + CY)))
                y += 0.25

    def _plan(self, x: int, y: int) -> Point:
        """The pixel's place in the plan before it was mirrored."""
        return (x + 0.5 - CX) * self.sx, (y + 0.5 - CY) * self.sy

    @staticmethod
    def _inside(px: float, py: float) -> float:
        """How far inside the pool's edge a place is, about (pixels; negative outside)."""
        ex, ey = _edge(math.degrees(math.atan2(py, px)))
        return math.hypot(ex, ey) - math.hypot(px, py)

    @staticmethod
    def _along(px: float, py: float) -> tuple[float, float]:
        """Where a place is on the stream: how far down it (pixels from where it leaves the pool), how far off its line."""
        best, near, went = (0.0, 0.0), 1.0e9, 0.0
        for a, b in zip(STREAM, STREAM[1:]):
            dx, dy = b[0] - a[0], b[1] - a[1]
            long = math.hypot(dx, dy)
            t = min(1.0, max(0.0, ((px - a[0]) * dx + (py - a[1]) * dy) / long**2))
            off = (px - a[0] - dx * t) * -dy / long + (py - a[1] - dy * t) * dx / long
            far = math.hypot(px - a[0] - dx * t, py - a[1] - dy * t)
            if far < near:
                best, near = (went + long * t, math.copysign(far, off)), far
            went += long
        return best[0] - 50.0, best[1]

    def _water(self) -> None:
        """The liquid's place: what of the pool no rock hides, and its way out."""
        self.water: set[tuple[int, int]] = set()
        self.way_out: dict[tuple[int, int], float] = {}
        for y in range(self.h):
            for x in range(self.w):
                px, py = self._plan(x, y)
                if self._inside(px, py) > 0.0:
                    if (x, y) not in self.seen:
                        self.water.add((x, y))
                    continue
                down, off = self._along(px, py)
                if -14.0 < down < 40.0 and abs(off) < _way_half(down) and (x, y) not in self.seen:
                    self.water.add((x, y))
                    self.way_out[(x, y)] = max(0.0, down)
        # How far each pixel of it is from what is not it, and each outside from it (pixels), by the way in or out.
        self.deep = _far(self.water, self.w, self.h, True)
        self.off = _far(self.water - set(self.way_out), self.w, self.h, False)

    def depth(self, x: int, y: int) -> float:
        """How deep the hollow is at a pixel under the liquid (world units, `DEEPEST` at most)."""
        px, py = self._plan(x, y)
        if (x, y) in self.way_out:
            # It falls dry from its far end up to the lip, long before the pool has sunk half.
            return max(0.4, 5.2 - 0.12 * self.way_out[(x, y)] + 1.2 * (self.noise.at(px / 5.0, py / 5.0) - 0.5))
        far = self.deep[(x, y)] / 2.0
        deep = far + 5.0 * smooth(0.0, 6.0, far) * (self.noise.deep(px / 34.0 + 9.0, py / 34.0 + 9.0, 3) - 0.5)
        # The ledge: a shelf along the far side and round its corner, broken off short.
        shelf = self.ledge(px, py)
        if shelf > 0.0:
            deep = min(deep, 2.2 + 0.18 * far + 1.6 * (self.noise.deep(px / 9.0, py / 9.0, 2) - 0.5) + (1.0 - shelf) * 9.0)
        # Shoaling to the way out.
        down, off = self._along(px, py)
        deep = min(deep, 4.8 + 0.42 * max(0.0, -down) + 0.10 * abs(off))
        return min(DEEPEST, max(0.3, deep))

    def ledge(self, px: float, py: float) -> float:
        """How much of the shelf a place is (0: none of it)."""
        a = math.degrees(math.atan2(py, px)) % 360.0
        wide = 25.0 * smooth(150.0, 186.0, a) * (1.0 - smooth(262.0, 292.0, a)) + 7.0 * (self.noise.at(a / 9.0, 2.0) - 0.5)
        return smooth(0.0, 3.0, wide - self._inside(px, py)) if wide > 4.0 else 0.0


def _far(held: set[tuple[int, int]], w: int, h: int, inside: bool) -> dict[tuple[int, int], float]:
    """How far each pixel in `held` is from the nearest outside it (or each outside it from the nearest in it): two sweeps
    over whole steps (the 5-7-11 chamfer), the picture's rim no edge."""
    big = 1.0e6
    rows = [[0.0 if ((x, y) in held) != inside else big for x in range(w)] for y in range(h)]
    steps = ((-1, 0, 1.0), (0, -1, 1.0), (-1, -1, 1.4), (1, -1, 1.4), (-2, -1, 2.2), (2, -1, 2.2), (-1, -2, 2.2), (1, -2, 2.2))
    for sign, ys, xs in ((1, range(h), range(w)), (-1, range(h - 1, -1, -1), range(w - 1, -1, -1))):
        for y in ys:
            row = rows[y]
            for x in xs:
                best = row[x]
                for dx, dy, long in steps:
                    i, j = x + dx * sign, y + dy * sign
                    if 0 <= i < w and 0 <= j < h and rows[j][i] + long < best:
                        best = rows[j][i] + long
                row[x] = best
    return {(x, y): rows[y][x] for y in range(h) for x in range(w)}


@lru_cache(maxsize=4)
def _pool(mirror: int) -> Pool:
    return Pool(mirror)


# --- the picture --------------------------------------------------------------------------------


def _hollow(sheet: Sheet, pool: Pool) -> None:
    """The bared hollow, wet: rock in steps down to sand in its deepest place, the shelf green with weed."""
    noise, deep = pool.noise, {(x, y): pool.depth(x, y) for x, y in pool.water}
    for (x, y), here in deep.items():
        px, py = pool._plan(x, y)
        # Its way down by the light: a slope to the upper left lies in shade, one to the lower right is lit.
        slope = deep.get((x + 2, y + 2), here) - deep.get((x - 2, y - 2), here)
        tone = 1.9 - 0.55 * slope - 0.045 * here + 1.3 * (noise.deep((px * 0.8 + py * 0.6) / 11.0 + 30.0, (py * 0.8 - px * 0.6) / 8.0, 2) - 0.5)
        if (x, y) in pool.way_out:
            down = pool.way_out[(x, y)]
            # The sill: wet stone worn low, thinning out under the stream.
            if down < 9.0 * noise.at(px / 5.0, py / 5.0) and abs(pool._along(px, py)[1]) < GAP_HALF - 5.0 + 4.0 * noise.at(px / 4.0, py / 4.0):
                sheet.put(x, y, WET[max(1, min(4, round(tone + 0.9)))])
            continue
        sand = here > 19.5 + 5.0 * (noise.at(px / 10.0, py / 8.0 + 6.0) - 0.5)
        if sand:
            sheet.put(x, y, WET_SAND[max(0, min(2, round(tone + 0.6)))])
            continue
        shade = max(0, min(4, round(tone)))
        colour = WET[shade]
        if pool.ledge(px, py) > 0.6 and noise.deep(px / 7.0 + 50.0, py / 6.0, 2) > 0.56:
            colour = WEED[max(0, min(2, shade - 1))]
        sheet.put(x, y, colour)


def _sand(sheet: Sheet, pool: Pool) -> None:
    """Damp sand round it, and the stones' short noon shade on it."""
    for y in range(pool.h):
        for x in range(pool.w):
            if (x, y) in pool.water:
                continue
            px, py = pool._plan(x, y)
            down, off = pool._along(px, py)
            far = -pool._inside(px, py) + 9.0 * (pool.noise.at(px / 15.0 + 5.0, py / 15.0) - 0.5)
            if far < 42.0:
                # None where the stream runs: the sea damps the sand there itself.
                dry = smooth(26.0, 58.0, abs(off)) if down > -40.0 else 1.0
                share = math.floor((1.0 - smooth(20.0, 42.0, far)) * dry * 4.0) / 4.0
                sheet.over(x, y, DEEP, 0.50 * share)
    shade = set()
    for x, y in pool.foot:
        shade.update({(x + 3, y + 3), (x + 5, y + 5)})
    sheet.lay({p for p in shade if p not in pool.water}, SHADE, 0.42)


def _stones(sheet: Sheet, pool: Pool) -> None:
    grain = Noise(83)
    for (x, y), (number, z, lit) in pool.seen.items():
        rock = pool.rocks[number]
        px, py = pool._plan(x, y)
        outside = -pool._inside(px, py + z * UP * pool.sy)
        ramp = ROCKS[rock.rock]
        tone = lit * 4.9 - 0.75 + 0.9 * (grain.deep(px / 5.0 + 40.0, py / 5.0 + 40.0, 2) - 0.5)
        tone += 0.35 * (z / rock.high - 0.5)
        # Wet where the water laps: darker to a hand over it, a wavering line, a glint where it is lit.
        lap = 5.0 + 5.0 * grain.at(px / 8.0, py / 8.0)
        wet = outside < 14.0 and z < lap
        # The sand has crept up its outer foot.
        if number < len(STONES) and outside > 13.0 and z < 1.6 + 3.4 * grain.at(px / 9.0 + 3.0, py / 9.0):
            sheet.put(x, y, WHITE if lit > 0.80 else (PALE if lit > 0.5 else GOLD))
            continue
        edge = any(pool.seen.get(p, (-1, 0.0, 0.0))[0] != number for p in ((x + 1, y), (x, y + 1), (x - 1, y), (x, y - 1)))
        if edge:
            behind = pool.seen.get((x, y - 1), (-1, 0.0, 0.0))[0] != number and lit > 0.6
            sheet.put(x, y, ramp[2] if behind and (x, y - 1) in pool.seen else LINE)
            continue
        if wet:
            shade = max(0, min(3, round(tone - 1.1)))
            colour = WET[shade + 1] if lit < 0.86 or grain.at(px / 3.0, py / 3.0) < 0.62 else ramp[4]
            sheet.put(x, y, colour)
        else:
            sheet.put(x, y, ramp[max(0, min(4, round(tone)))])


def _on(pool: Pool, number: int, u: float, v: float) -> Point:
    """The pixel where stone `number`'s surface is seen, `u` along it and `v` across it (-1 to 1, out of the pool)."""
    rock, s = pool.rocks[number], STONES[number]
    dx, dy = u * s.along * rock.c - v * s.across * rock.s, u * s.along * rock.s + v * s.across * rock.c
    # Across is out of the pool: the edge runs clockwise, so its left hand is outside.
    x, y = rock.x + dx * pool.sx, rock.y + dy * pool.sy
    return x + CX, y - rock.at(x, y) * UP + CY


def _barnacles(sheet: Sheet, pool: Pool) -> None:
    for number, u, v, count in ((3, 0.25, 0.35, 7), (8, -0.45, 0.45, 8), (12, 0.35, 0.40, 6), (16, 0.0, 0.3, 5)):
        dice = random.Random(number * 9)
        spots = [(u + dice.gauss(0, 0.20), v + dice.gauss(0, 0.20), dice.uniform(1.5, 2.6)) for _ in range(count)]
        for a, b, r in spots:
            x, y = _on(pool, number, a, b)
            if pool.seen.get((math.floor(x), math.floor(y)), (-1,))[0] != number:
                continue
            sheet.dab(x + 0.9, y + 1.0, r, LINE, 0.55)
            sheet.dab(x, y, r, SHELL[1])
            sheet.dab(x - 0.6, y - 0.6, r * 0.62, SHELL[2])
            sheet.put(x, y, SHELL[0])


def _weeds(sheet: Sheet, pool: Pool) -> None:
    """Weed grown on three of the stones: flat blades of many lengths, all combed one way by the water, hanging in to it."""
    for number, start, count in ((5, -0.1, 6), (10, 0.35, 7), (14, -0.2, 6)):
        dice = random.Random(number * 31)
        root = _on(pool, number, start, 0.10)
        inward = math.atan2(CY - root[1], CX - root[0])
        sway = dice.uniform(0.0, math.tau)
        for i in range(count):
            side = (i - (count - 1) / 2) * 2.5 + dice.uniform(-0.8, 0.8)
            back = dice.uniform(-3.0, 3.0)
            x, y = root[0] - math.sin(inward) * side + math.cos(inward) * back, root[1] + math.cos(inward) * side + math.sin(inward) * back
            points = [(x, y)]
            for step in range(dice.randint(4, 9)):
                bent = inward + side * 0.035 + 0.42 * math.sin(step * 0.8 + sway + i * 0.25)
                x, y = x + math.cos(bent) * 3.6, y + math.sin(bent) * 3.0
                points.append((x, y))
            held = stroke(points, lambda t: 0.7 + 1.7 * math.sin(math.pi * min(1.0, 0.12 + t * 0.86)))
            sheet.lay({(a + 1, b + 2) for a, b in held} - held, LINE, 0.40)
            tone = (i * 2 + 1) % 3
            for a, b in held:
                sheet.put(a, b, WEED[tone if (a + 1, b + 1) in held else 0])
            sheet.lay(stroke(points[1:-1], lambda t: 0.5), WEED[tone + 1], 1.0)


def _starfish(sheet: Sheet, pool: Pool) -> None:
    """One starfish, on the long low slab at the pool's near side."""
    x, y = _on(pool, 1, 0.1, -0.05)
    r, tips = 10.5, []
    for i in range(10):
        a = math.tau * i / 10 - 1.35 + 0.10 * math.sin(i * 2.0)
        far = r if i % 2 == 0 else r * 0.40
        tips.append((x + math.cos(a) * far, y + math.sin(a) * far * 0.86))
    held = fill(tips) | stroke(tips[0:1] * 2, lambda t: 1.2)
    for i in range(0, 10, 2):
        held |= stroke([(x, y), (x + (tips[i][0] - x) * 0.9, y + (tips[i][1] - y) * 0.9)], lambda t: 3.0 - 1.7 * t)
    sheet.lay({(a + 2, b + 2) for a, b in held} - held, LINE, 0.5)
    for a, b in held:
        low, lit = (a + 1, b + 1) not in held, (a - 1, b - 1) not in held
        sheet.put(a, b, STAR[0 if low else (2 if lit else 1)])
    for i in range(0, 10, 2):
        for t in (0.28, 0.52, 0.76):
            sheet.put(x + (tips[i][0] - x) * t, y + (tips[i][1] - y) * t, STAR[3])


def _art(mirror: int) -> Sheet:
    sheet, pool = Sheet(W, H), _pool(mirror)
    _sand(sheet, pool)
    _hollow(sheet, pool)
    _stones(sheet, pool)
    _barnacles(sheet, pool)
    _starfish(sheet, pool)
    _weeds(sheet, pool)
    return sheet


def _foam(noise: Noise, down: float, off: float) -> float:
    """How much a place under the lip foams: a thin line, broken and wavering, and a few flecks carried on from it."""
    line = 11.0 + 5.0 * (noise.at(off / 6.0 + 3.0, 1.0) - 0.5) + 2.5 * math.sin(off * 0.33)
    broken = noise.at(off / 4.0 + 11.0, down / 9.0 + 5.0)
    thick = 2.3 * smooth(0.30, 0.52, broken)
    if abs(down - line) < thick and abs(off) < _way_half(down):
        return 1.0 - 0.6 * abs(down - line) / thick
    fleck = noise.at(off / 2.4 + 40.0, down / 5.0 + 9.0)
    return 0.55 if fleck > 0.83 and line < down < line + 22.0 and abs(off) < _way_half(down) - 3.0 else 0.0


def _bed(mirror: int) -> Sheet:
    """Where the liquid stands. It covers no weed that floats on it."""
    sheet, pool, noise, floats = Sheet(W, H), _pool(mirror), Noise(207), Sheet(W, H)
    _weeds(floats, pool)
    for y in range(pool.h):
        for x in range(pool.w):
            if (x, y) not in pool.water:
                sheet.put(x, y, (0, 0, min(255, max(1, round(pool.off[(x, y)] / 2.0 / POOL_REACH * 255)))))
                continue
            px, py = pool._plan(x, y)
            deep, cover, foam = pool.depth(x, y), 1.0, 0.0
            if (x, y) in pool.way_out:
                # The pool's green runs out into the stream's blue in long uneven streaks, thin at both sides.
                down, off = pool._along(px, py)
                streak = noise.at(off / 2.6 + 30.0, down / 30.0) - 0.5
                side = smooth(0.0, 15.0, _way_half(down) - abs(off) + 10.0 * streak)
                cover = side * (1.0 - smooth(4.0, 42.0, down + 34.0 * streak))
                cover = math.floor(cover * 6.0 + noise.at(px / 2.2 + 7.0, py / 2.2)) / 6.0
                foam = _foam(noise, down, off)
            elif pool.ledge(px, py) > 0.0 and pool.deep[(x, y)] > 3.0:
                cover = 0.70 if deep < 5.0 else 0.85
            if floats.pixels[y * floats.w + x][3] == 255:
                cover = 0.0
            off_pool = min(255, round(pool.off[(x, y)] / 2.0 / POOL_REACH * 255))
            sheet.put(x, y, (max(1, round(deep / DEEPEST * 255)), round(min(1.0, cover) * 255), off_pool), 255 - round(foam * 200))
    return sheet


def _turns(draw: object) -> Sheet:
    """`draw` for each mirroring, side by side."""
    out = Sheet(W * 4, H)
    for mirror in range(4):
        out.paste(draw(mirror), mirror * W * 2, 0)  # type: ignore[operator]
    return out


def looks() -> Looks:
    """Every file drawn here."""
    return {HERE / "rock_pool@2x.png": lambda: _turns(_art), HERE / "rock_pool_bed@2x.png": lambda: _turns(_bed)}


def main(argv: list[str] | None = None) -> int:
    return run("shore_pool_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
