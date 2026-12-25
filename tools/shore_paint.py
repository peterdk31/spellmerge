# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What the shore's flat art is painted with (tools/shore_lying_art.py, tools/jungle_lying_art.py): a sheet of see-through
pixels, soft noise the same on every machine, and the running of a tool that writes its files or checks them.

A piece lies on the ground and is never turned over (a mirrored room moves it by its middle), so whatever it is, its
light is from the upper left. Python 3.10 and the standard library only.
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ground_shape as gs  # noqa: E402

RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]
Point = tuple[float, float]
CLEAR: RGBA = (0, 0, 0, 0)
ROOT = gs.ROOT


def rgb(text: str) -> RGB:
    return (int(text[1:3], 16), int(text[3:5], 16), int(text[5:7], 16))


def smooth(a: float, b: float, x: float) -> float:
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


class Sheet:
    """A picture `w` x `h` world units, two pixels each; every place below is in its pixels."""

    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w * 2, h * 2
        self.pixels: list[RGBA] = [CLEAR] * (self.w * self.h)

    def put(self, x: float, y: float, colour: RGB, alpha: int = 255) -> None:
        px, py = math.floor(x), math.floor(y)
        if 0 <= px < self.w and 0 <= py < self.h:
            self.pixels[py * self.w + px] = (*colour, alpha)

    def over(self, x: int, y: int, colour: RGB, alpha: float) -> None:
        """`colour` laid over what is there, `alpha` 0 to 1."""
        if not (0 <= x < self.w and 0 <= y < self.h) or alpha <= 0.0:
            return
        at = y * self.w + x
        r, g, b, a = self.pixels[at]
        under = a / 255.0 * (1.0 - alpha)
        whole = alpha + under
        self.pixels[at] = (round((colour[0] * alpha + r * under) / whole), round((colour[1] * alpha + g * under) / whole), round((colour[2] * alpha + b * under) / whole), round(whole * 255))

    def dab(self, x: float, y: float, r: float, colour: RGB, alpha: float = 1.0) -> None:
        for j in range(math.floor(y - r), math.ceil(y + r) + 1):
            for i in range(math.floor(x - r), math.ceil(x + r) + 1):
                if (i + 0.5 - x) ** 2 + (j + 0.5 - y) ** 2 <= r * r:
                    self.over(i, j, colour, alpha)

    def lay(self, held: set[tuple[int, int]], colour: RGB, alpha: float, rim: float | None = None) -> None:
        """`colour` once over every pixel of `held`, `rim` (a share) at its outline."""
        for x, y in held:
            edge = rim is not None and not all((x + i, y + j) in held for i, j in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            self.over(x, y, colour, rim if edge and rim is not None else alpha)

    def paste(self, other: "Sheet", x: int, y: int) -> None:
        for j in range(other.h):
            for i in range(other.w):
                r, g, b, a = other.pixels[j * other.w + i]
                if a:
                    self.over(x + i, y + j, (r, g, b), a / 255.0)

    def turned(self) -> "Sheet":
        """Its x and y swapped: a line across is one down."""
        out = Sheet(self.h // 2, self.w // 2)
        for i, pixel in enumerate(self.pixels):
            out.pixels[(i % self.w) * out.w + i // self.w] = pixel
        return out

    def png(self) -> bytes:
        return gs.png(self.w, self.h, bytearray(v for p in self.pixels for v in p))


class Noise:
    """Soft noise from its own seed, 0 to 1."""

    def __init__(self, seed: int) -> None:
        dice = random.Random(seed)
        self.grid = [[dice.random() for _ in range(65)] for _ in range(65)]
        for row in self.grid:
            row[64] = row[0]
        self.grid[64] = self.grid[0]

    def at(self, x: float, y: float) -> float:
        xi, yi = math.floor(x), math.floor(y)
        fx, fy = x - xi, y - yi
        fx, fy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
        top, low = self.grid[yi & 63], self.grid[(yi & 63) + 1]
        i = xi & 63
        a, c = top[i], low[i]
        a += (top[i + 1] - a) * fx
        c += (low[i + 1] - c) * fx
        return a + (c - a) * fy

    def deep(self, x: float, y: float, octaves: int = 3) -> float:
        out = total = 0.0
        share = 1.0
        for i in range(octaves):
            out += share * self.at(x + 11.3 * i, y + 5.9 * i)
            total += share
            share *= 0.5
            x, y = x * 2.0, y * 2.0
        return out / total


def fill(points: list[Point]) -> set[tuple[int, int]]:
    """The pixels whose middles the polygon `points` holds."""
    held: set[tuple[int, int]] = set()
    low, high = min(p[1] for p in points), max(p[1] for p in points)
    for y in range(math.floor(low), math.ceil(high) + 1):
        at = y + 0.5
        cuts = sorted(a[0] + (at - a[1]) * (b[0] - a[0]) / (b[1] - a[1]) for a, b in zip(points, points[1:] + points[:1]) if (a[1] <= at) != (b[1] <= at))
        for left, right in zip(cuts[::2], cuts[1::2]):
            held.update((x, y) for x in range(math.ceil(left - 0.5), math.floor(right - 0.5) + 1))
    return held


def curved(points: list[Point], steps: int = 6) -> list[Point]:
    """The closed outline `points` with its corners drawn round (through every point)."""
    out: list[Point] = []
    n = len(points)
    for i in range(n):
        a, b, c, d = points[i - 1], points[i], points[(i + 1) % n], points[(i + 2) % n]
        for k in range(steps):
            t = k / steps
            out.append((_through(a[0], b[0], c[0], d[0], t), _through(a[1], b[1], c[1], d[1], t)))
    return out


def _through(a: float, b: float, c: float, d: float, t: float) -> float:
    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3)


def stroke(points: list[Point], width: Callable[[float], float]) -> set[tuple[int, int]]:
    """The pixels within `width(t)` (half, by the share of the way) of the line `points`."""
    held: set[tuple[int, int]] = set()
    lengths = [math.dist(a, b) for a, b in zip(points, points[1:])]
    whole, run = sum(lengths) or 1.0, 0.0
    for (a, b), long in zip(zip(points, points[1:]), lengths):
        for step in range(max(1, math.ceil(long))):
            t = step / max(1, math.ceil(long))
            x, y, r = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, width((run + long * t) / whole)
            for j in range(math.floor(y - r), math.ceil(y + r) + 1):
                reach = r * r - (j + 0.5 - y) ** 2
                if reach > 0.0:
                    side = math.sqrt(reach)
                    held.update((i, j) for i in range(math.ceil(x - side - 0.5), math.floor(x + side - 0.5) + 1))
        run += long
    return held


def leaf(at: Point, turn: float, long: float, wide: float, notches: bool = False) -> list[Point]:
    """A leaf's outline from its stalk at `at`."""
    c, s = math.cos(turn), math.sin(turn)
    side: list[Point] = []
    for i in range(15):
        t = i / 14
        r = wide * math.sin(math.pi * t**0.72) ** 0.85 if 0 < t < 1 else 0.0
        side.append((t * long, r * (0.45 if notches and i % 2 and 0.15 < t < 0.95 else 1.0)))
    return [(at[0] + x * c - y * s, at[1] + x * s + y * c) for x, y in side + [(x, -r) for x, r in reversed(side)]]


def frond(at: Point, turn: float, long: float, droop: float, fingers: int = 15, wide: float = 26.0) -> set[tuple[int, int]]:
    """A palm's leaf: slim fingers off a bent rib."""
    held: set[tuple[int, int]] = set()
    x, y = at
    rib = [at]
    for i in range(fingers):
        t = i / (fingers - 1)
        turn += droop / fingers
        x, y = x + math.cos(turn) * long / fingers, y + math.sin(turn) * long / fingers
        rib.append((x, y))
        r = wide * math.sin(math.pi * (0.12 + 0.86 * t)) ** 0.6
        for side in (-1, 1):
            b = turn + side * (1.15 - 0.6 * t)
            nx, ny = -math.sin(b) * 2.6, math.cos(b) * 2.6
            held |= fill([(x + nx, y + ny), (x + math.cos(b) * r, y + math.sin(b) * r), (x - nx, y - ny)])
    return held | stroke(rib, lambda t: 2.4 - 1.6 * t)


# --- running a tool -----------------------------------------------------------------------------

Looks = dict[Path, Callable[[], Sheet]]


def _drawn(job: tuple[str, str]) -> bytes:
    module, name = job
    looks: Looks = __import__(module).looks()
    return next(draw for path, draw in looks.items() if path.name == name)().png()


def run(module: str, looks: Looks, about: str, argv: list[str] | None) -> int:
    """Writes the files of `module` (its `looks()`), or with --check fails when one differs. A process a core."""
    parser = argparse.ArgumentParser(description=about.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("names", nargs="*", help="only these files (their names)")
    args = parser.parse_args(argv)
    asked = [path for path in looks if not args.names or path.name.split("@")[0] in args.names]
    status = 0
    with ProcessPoolExecutor() as pool:
        for path, data in zip(asked, pool.map(_drawn, [(module, path.name) for path in asked])):
            if not args.check:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
            elif not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/{module}.py draws", file=sys.stderr)
                status = 1
    return status
