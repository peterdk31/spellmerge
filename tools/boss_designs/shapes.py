# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Shapes for a boss's big forms, on top of tools/sprite_rules.py: round masses, curved limbs, bands
and sleeves that follow a bent shaft, and eyes that sit under a lid. Everything is a
`sprite_rules.Part`, so a design can be handed to `sprite_rules.draw` or cut into `LoosePart`s as it is.
"""

from __future__ import annotations

import math
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, Hit, Part, Point, ball, box, box_round, moved, poly, ring, rod, unit  # noqa: E402,F401

# Facings that give each shade (sprite_rules.shade_of).
_FACING = {0: unit(0.8, 0.9, 0.25), 1: (0.0, 0.0, 1.0), 2: unit(-0.55, -0.62, 0.56)}
Where = Callable[[float, float], bool]


def curve(points: list[Point], closed: bool = False, steps: int = 7) -> list[Point]:
    """A smooth line through `points` (Catmull-Rom)."""
    n = len(points)
    out: list[Point] = []
    for i in range(n if closed else n - 1):
        p = [points[(i + k) % n] if closed else points[min(n - 1, max(0, i + k))] for k in (-1, 0, 1, 2)]
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * p[1][a] + (p[2][a] - p[0][a]) * t + (2 * p[0][a] - 5 * p[1][a] + 4 * p[2][a] - p[3][a]) * t * t + (3 * p[1][a] - p[0][a] - 3 * p[2][a] + p[3][a]) * t ** 3) for a in (0, 1)))  # type: ignore[arg-type]
    if not closed:
        out.append(points[-1])
    return out


def mass(points: list[Point], rim: float = 4.0, lean: float = 0.7, smooth: bool = True, wobble: float = 0.16, **kw: object) -> Part:
    """A closed shape, solid and round: its rim turns away over `rim` units, and the whole is turned a
    little by `lean`, so its upper left is lit and its lower right lies in shadow; `wobble` keeps the edge of that shadow from being a ruler's line."""
    line = curve(points, True) if smooth else points
    xs, ys = [x for x, _ in line], [y for _, y in line]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    rx, ry = (max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2
    n = len(line)
    size = max(rim, 1.0)
    cells: dict[tuple[int, int], list[int]] = {}
    for i in range(n):
        (ax, ay), (bx, by) = line[i], line[(i + 1) % n]
        for gx in range(int(min(ax, bx) // size), int(max(ax, bx) // size) + 1):
            for gy in range(int(min(ay, by) // size), int(max(ay, by) // size) + 1):
                cells.setdefault((gx, gy), []).append(i)
    rows: dict[float, list[float]] = {}

    def crossings(y: float) -> list[float]:
        if y not in rows:
            rows[y] = sorted((line[(i + 1) % n][0] - line[i][0]) * (y - line[i][1]) / (line[(i + 1) % n][1] - line[i][1]) + line[i][0] for i in range(n) if (line[i][1] > y) != (line[(i + 1) % n][1] > y))
        return rows[y]

    def test(x: float, y: float) -> Hit | None:
        if sum(1 for c in crossings(y) if c < x) % 2 == 0:
            return None
        best, nx, ny = rim, 0.0, 0.0
        gx, gy = int(x // size), int(y // size)
        for ox in (-1, 0, 1):
            for oy in (-1, 0, 1):
                for i in cells.get((gx + ox, gy + oy), ()):
                    a, b = line[i], line[(i + 1) % n]
                    t, _, _ = sr._seg(x, y, a, b)
                    t = min(1.0, max(0.0, t))
                    px, py = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                    d = math.hypot(x - px, y - py)
                    if d < best:
                        best, nx, ny = d, (px - x) / (d or 1e-9), (py - y) / (d or 1e-9)
        k = 1.0 - best / rim
        gone = (x - cx) / rx, (y - cy) / ry
        wave = wobble * (math.sin(x * 0.31 + y * 0.11) + 0.7 * math.sin(y * 0.43 - x * 0.17 + 2.0) + 0.5 * math.sin((x + y) * 0.83))
        return Hit(unit(nx * k * 1.5 + gone[0] * lean + wave, ny * k * 1.5 + gone[1] * lean + wave, 1.0), y - min(ys), gone[0])

    return Part(test, box=box_round(line), **kw)  # type: ignore[arg-type]


def limb(points: list[Point], radii: list[float], smooth: bool = True, **kw: object) -> Part:
    """A round limb bent along `points`, as thick at each as `radii` says: a shaft, a neck, a cord."""
    line = curve(points) if smooth else points
    last = len(line) - 1
    thick = []
    for i in range(last + 1):
        at = i / last * (len(radii) - 1)
        k = min(len(radii) - 2, int(at)) if len(radii) > 1 else 0
        thick.append(radii[k] + (radii[min(k + 1, len(radii) - 1)] - radii[k]) * (at - k))
    lengths = [0.0]
    for a, b in zip(line, line[1:]):
        lengths.append(lengths[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))

    def test(x: float, y: float) -> Hit | None:
        best, found = 1.0, None
        for i in range(last):
            a, b = line[i], line[i + 1]
            reach = max(thick[i], thick[i + 1])
            if x < min(a[0], b[0]) - reach or x > max(a[0], b[0]) + reach or y < min(a[1], b[1]) - reach or y > max(a[1], b[1]) + reach:
                continue
            t, across, length = sr._seg(x, y, a, b)
            t = min(1.0, max(0.0, t))
            r = thick[i] + (thick[i + 1] - thick[i]) * t
            px, py = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            d = math.hypot(x - px, y - py) / max(r, 1e-9)
            if d <= best:
                best, found = d, (x - px, y - py, r, lengths[i] + t * length, math.copysign(d, across))
        if found is None:
            return None
        dx, dy, r, u, v = found
        return Hit(unit(dx / r, dy / r, 0.75), u, v)

    return Part(test, box=box_round(line, max(thick)), **kw)  # type: ignore[arg-type]


def clip(part: Part, where: Where) -> Part:
    """Only what of `part` lies `where`."""
    inner = part.test
    part.test = lambda x, y: inner(x, y) if where(x, y) else None
    return part


def relit(part: Part, dark: float, light: float) -> Part:
    """`part` with its own limits of shadow and light (sprite_rules.lit: a flat face is about 0.56)."""
    inner = part.test

    def test(x: float, y: float) -> Hit | None:
        hit = inner(x, y)
        if hit is None:
            return None
        level = sr.lit(hit.normal)
        return Hit(_FACING[0 if level < dark else (2 if level > light else 1)], hit.u, hit.v)

    part.test = test
    return part


def _twist(hit: Hit, shade: int) -> int:
    """A rope's lay: its strands slanting across it, a dark line between two."""
    lane = (hit.u + hit.v * 2.2) % 4.6
    return max(0, shade - 1) if lane < 0.9 else shade


_known = sr._surface
sr._surface = lambda part, hit, shade, ax, ay: _twist(hit, shade) if part.surface == "twist" else _known(part, hit, shade, ax, ay)


def inside(points: list[Point], smooth: bool = True) -> Where:
    held = mass(points, smooth=smooth).test
    return lambda x, y: held(x, y) is not None


def below(a: Point, b: Point) -> Where:
    """Below the line from `a` to `b` (left to right)."""
    return lambda x, y: y > a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])


def above(a: Point, b: Point) -> Where:
    under = below(a, b)
    return lambda x, y: not under(x, y)


def lidded(c: Point, rx: float, ry: float, lid: tuple[float, float], material: str) -> list[Part]:
    """An eye's upper lid, down to these shares of its height at its left and right side."""
    (x, y), (left, right) = c, lid
    return [clip(ball(c, rx + 0.9, ry + 0.9, material=material), above((x - rx, y - ry + 2 * ry * left), (x + rx, y - ry + 2 * ry * right)))]


def eye(c: Point, rx: float, ry: float, look: Point = (0.0, 0.0), lid: tuple[float, float] | None = None,
        lid_material: str = "Wood", white: str = "#f4f1ea", shade: str = "#d4d0e0", dazed: bool = False) -> list[Part]:
    """An eye in its socket: `look` (-1 to 1), and its upper `lid` if it is drawn with it (`lidded`)."""
    x, y = c
    parts = [ball(c, rx + 0.9, ry + 0.9, colour=OUTLINE, seam=False), ball(c, rx, ry, colour=white, seam=False)]
    parts.append(clip(ball(c, rx, ry, colour=shade, seam=False), lambda px, py: ((px - x) / rx + 0.35) ** 2 + ((py - y) / ry + 0.4) ** 2 > 1.1))
    if dazed:
        parts += [ring(c, min(rx, ry) * 0.78, min(rx, ry) * 0.5, colour=OUTLINE, seam=False), ball(c, rx * 0.2, ry * 0.2, colour=OUTLINE, seam=False)]
    else:
        pr = min(rx, ry) * 0.42
        px, py = x + look[0] * (rx - pr) * 0.8, y + look[1] * (ry - pr) * 0.8
        parts += [ball((px, py), pr, pr * 1.15, colour=OUTLINE, seam=False), ball((px - pr * 0.35, py - pr * 0.45), pr * 0.3, pr * 0.3, colour=white, seam=False)]
    if lid is not None:
        parts += lidded(c, rx, ry, lid, lid_material)
    return parts


def turned(parts: list[Part], at: Point, by: float, to: Point | None = None, scale: float = 1.0) -> list[Part]:
    """`parts` turned `by` radians about `at`, which goes `to`."""
    goal = to or at
    cs, sn = math.cos(by) * scale, math.sin(by) * scale
    return [moved(p, goal[0] - (at[0] * cs - at[1] * sn), goal[1] - (at[0] * sn + at[1] * cs), scale, by) for p in parts]


def tuft(at: Point, size: float, turn: float = 0.0, blades: int = 4, material: str = "Leaf") -> list[Part]:
    """A tuft of grass."""
    out = []
    for i in range(blades):
        lean = (i - (blades - 1) / 2) * 0.42 + turn
        long = size * (1.0 - 0.18 * abs(i - (blades - 1) / 2))
        tip = (at[0] + math.sin(lean) * long, at[1] - math.cos(lean) * long)
        base = at[0] + (i - (blades - 1) / 2) * size * 0.16
        out.append(poly([(base - size * 0.11, at[1]), tip, (base + size * 0.11, at[1])], material=material, bevel=0.4))
    return out


def along(points: list[Point], t: float) -> tuple[Point, Point]:
    """The point at share `t` of a bent line, and which way the line runs there."""
    line = curve(points)
    i = min(len(line) - 2, max(0, int(t * (len(line) - 1))))
    (ax, ay), (bx, by) = line[i], line[i + 1]
    size = math.hypot(bx - ax, by - ay) or 1.0
    return line[i], ((bx - ax) / size, (by - ay) / size)


def band(points: list[Point], t: float, r: float, thick: float = 2.0, slant: float = 0.0, **kw: object) -> Part:
    """A ring round a shaft bent along `points`, at share `t`, reaching `r` to each side."""
    (x, y), (dx, dy) = along(points, t)
    return limb([(x - dy * r + dx * slant, y + dx * r + dy * slant), (x, y), (x + dy * r - dx * slant, y - dx * r - dy * slant)], [thick, thick * 1.1, thick], **kw)


def stretch(points: list[Point], a: float, b: float, r: float, **kw: object) -> Part:
    """A sleeve on a shaft from share `a` to share `b`: a grip, a wrap."""
    return limb([along(points, a + (b - a) * k / 4)[0] for k in range(5)], [r, r], **kw)


def grown(parts: list[Part], k: float, foot: Point) -> list[Part]:
    """`parts` drawn `k` times as large, on the same foot."""
    return turned(parts, foot, 0.0, None, k)


Box = tuple[float, float, float, float]


@dataclass
class Staff:
    """One pose of a design, for whoever draws or builds it.

    `pieces` are its loose parts by name, in the order they are drawn. `points` are places on it: always
    `foot` (the end of the shaft, which it turns and grows about), `ground` (what stands on the floor), `grip`,
    `neck` and `tip`, and the design's own. `hits` are the boxes it could be hit in (left,
    top, right, bottom): a suggestion. All in the design's own coordinates, in world units, y down."""

    pieces: dict[str, list[Part]]
    points: dict[str, Point]
    hits: dict[str, Box] = field(default_factory=dict)

    def parts(self) -> list[Part]:
        return [part for piece in self.pieces.values() for part in piece]

    def grown(self, k: float) -> Staff:
        """The whole staff `k` times as large, on the same foot."""
        fx, fy = foot = self.points["foot"]
        put = lambda x, y: (fx + (x - fx) * k, fy + (y - fy) * k)  # noqa: E731
        return Staff({name: grown(piece, k, foot) for name, piece in self.pieces.items()},
                     {name: put(*p) for name, p in self.points.items()},
                     {name: (*put(a, b), *put(c, d)) for name, (a, b, c, d) in self.hits.items()})


def spot(p: Point, by: float, to: Point, k: float = 1.0) -> Point:
    """Where `p` of a head drawn about (0, 0) lies once it is turned by `by`, drawn `k` times as large and put at `to`."""
    return to[0] + (p[0] * math.cos(by) - p[1] * math.sin(by)) * k, to[1] + (p[0] * math.sin(by) + p[1] * math.cos(by)) * k


def around(p: Point, wide: float, high: float) -> Box:
    return p[0] - wide / 2, p[1] - high / 2, p[0] + wide / 2, p[1] + high / 2


def turned_box(box: Box, by: float, to: Point, k: float = 1.0) -> Box:
    """The upright box round `box` of a head drawn about (0, 0), turned, scaled and put as `spot` does."""
    left, top, right, bottom = box
    corners = [spot(p, by, to, k) for p in ((left, top), (right, top), (right, bottom), (left, bottom))]
    return min(x for x, _ in corners), min(y for _, y in corners), max(x for x, _ in corners), max(y for _, y in corners)
