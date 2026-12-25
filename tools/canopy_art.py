# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A canopy on ribs (a parasol's cloth) drawn at 2x detail as a real surface of revolution seen from
above and before: the stills of a `CanopyBody` (gameplay/actor/canopy_body.gd), by the same rules, with
the same names and numbers, as its shader draws the moving one (gameplay/actor/canopy.gdshader).

Its ribs run out from the top of the pole. Each turns from `ribs[0]` (radians off the pole's own way down)
at the top to `ribs[1]` at its end, so one pair of numbers says everything it can do: shut (0.42, -0.1),
open (1.5, 0.55), flat (1.5, 1.3), blown inside out (1.75, 2.5). Standard library only; used by
tools/castaway_art.py.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field

import sprite_rules as sr
from sprite_rules import LIGHT, OUTLINE, PALETTE
from staff_art import Canvas

PANELS = 8
STEPS = 14
LONG = 70.0
# The leaves of its hem hang over it, so far (a share of a rib).
REACH = 1.07
FIRE, BONE, SKIN, LEAF, WOOD, STONE, SPARK = (PALETTE[name] for name in ("Fire", "Bone", "Skin", "Leaf", "Wood", "Stone", "Spark"))
# The panel mended with another cloth, and the middles of the tears (in panels).
PATCHED = 6
# How many leaves grow round it (a panel) and down it, and the panel the jungle has it from.
LEAF_LANES = 2.0
LEAF_ROWS = 9.0
GROWS_AT = 1.6
# How far down a leaf the line round its tip starts, and how many leaves lie in the shade of others.
LEAF_TIP = 0.45
LEAF_SHADED = 0.2
# How far across a leaf that line lies on its shaded side, and how much of that is asked on its lit side.
LEAF_LINE = 0.7
LEAF_LIT_SIDE = 0.8
# How soon a leaf is at its broadest: the lower, the longer its point.
LEAF_POINT = 0.55
CREEPERS = ((0.35, 25.0), (1.0, 17.0), (1.75, 29.0), (2.5, 21.0), (5.2, 14.0))

# The shader's own colours, by the names of its uniforms (`cloth_low`, `cloth_mid`, `cloth_high`...): every other panel,
# those between, where the first is bleached, the mended patch, what grows on it, its ribs.
DYES = {"cloth": FIRE, "pale": BONE, "worn": SKIN, "patch": SPARK, "leaf": LEAF, "rib": WOOD}


@dataclass
class Canopy:
    """What the shader is told (`CanopyBody`'s table of uniforms)."""

    ribs: tuple[float, float] = (1.5, 0.55)
    high: float = 0.42
    turn: float = 0.35
    furl: float = 0.0
    grown: float = 0.35
    torn: float = 0.3
    long: float = LONG
    bend: tuple[float, float] = (0.0, 0.0)
    dyes: dict[str, tuple[str, str, str]] = field(default_factory=lambda: dict(DYES))  # over DYES, what its scene's material says
    hollow: list = field(default_factory=list)  # parts (sprite_rules) its inside is seen behind


def hash1(x: float, y: float) -> float:
    a = ((int(math.floor(x)) + 32768) * 1597334677) & 0xFFFFFFFF
    b = ((int(math.floor(y)) + 32768) * 3812015801) & 0xFFFFFFFF
    return ((((a ^ b) * 1597334677) & 0xFFFFFFFF) >> 8) / 16777215.0


def noise(x: float, y: float) -> float:
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    top = hash1(ix, iy) * (1 - fx) + hash1(ix + 1, iy) * fx
    low = hash1(ix, iy + 1) * (1 - fx) + hash1(ix + 1, iy + 1) * fx
    return top * (1 - fy) + low * fy


def smooth(a: float, b: float, x: float) -> float:
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def rib(c: Canopy, s: float) -> tuple[float, float]:
    """How far out from the pole and down along it a rib is at `s` (0 the top, 1 its end)."""
    span = c.ribs[1] - c.ribs[0]
    if abs(span) < 0.02:
        span = 0.02
    at = c.ribs[0] + span * s
    return c.long * (math.cos(c.ribs[0]) - math.cos(at)) / span, c.long * (math.sin(at) - math.sin(c.ribs[0])) / span


def cloth(c: Canopy, x: float, y: float) -> tuple[float, float, float, bool] | None:
    """The cloth nearest the eye at (x, y) from the top of the pole: how far along its rib, its panel
    coordinate (0 to PANELS), its angle round the pole and whether its outside is seen."""
    sn, cs = math.sin(c.high), math.cos(c.high)
    if abs(sn) < 0.06:
        sn = 0.06 if sn >= 0 else -0.06
    best = None
    near = -1e9
    r0, h0 = rib(c, 0.0)
    f0 = ((y - h0 * cs) / sn) ** 2 + x * x - r0 * r0
    for i in range(1, STEPS + 1):
        r1, h1 = rib(c, i * REACH / STEPS)
        f1 = ((y - h1 * cs) / sn) ** 2 + x * x - r1 * r1
        from_t, to_t, first, last = 0.0, 1.0, f0, f1
        if f0 > 0.0 and f1 > 0.0 and (y - h0 * cs) * (y - h1 * cs) < 0.0:
            # Between two rings of a narrow one: through its side, whose near half is the one seen.
            middle = (y - h0 * cs) / ((h1 - h0) * cs)
            r, h = rib(c, (i - 1 + middle) * REACH / STEPS)
            f = ((y - h * cs) / sn) ** 2 + x * x - r * r
            if (h1 > h0) == (sn > 0.0):
                to_t, last = middle, f
            else:
                from_t, first = middle, f
        if (first > 0.0) != (last > 0.0):
            for _ in range(2):
                t = from_t + (to_t - from_t) * first / (first - last)
                r, h = rib(c, (i - 1 + t) * REACH / STEPS)
                f = ((y - h * cs) / sn) ** 2 + x * x - r * r
                if (f > 0.0) == (first > 0.0):
                    from_t, first = t, f
                else:
                    to_t, last = t, f
            s = (i - 1 + from_t + (to_t - from_t) * first / (first - last)) * REACH / STEPS
            r, h = rib(c, s)
            front = (y - h * cs) / sn
            theta = math.atan2(x, front)
            z = -h * sn + front * cs
            a = ((theta - c.turn - c.furl * s) / math.tau * PANELS) % PANELS
            if z > near and ((s < end(c, a) and not hole(c, s, a)) or leaf(c, s, a) is not None):
                near = z
                turn = c.ribs[0] + (c.ribs[1] - c.ribs[0]) * s
                outside = math.cos(turn) * math.cos(theta) * cs + math.sin(turn) * sn > 0.0
                best = (s, a, theta, outside)
        r0, h0, f0 = r1, h1, f1
    return best


def end(c: Canopy, a: float) -> float:
    """How far along its ribs the cloth reaches at `a`: it hangs in arcs between them."""
    return 1.0 - 0.075 * math.sin((a % 1.0) * math.pi)


def hole(c: Canopy, s: float, a: float) -> bool:
    """Whether the cloth is torn away there: from its hem up, more in some panels than in others."""
    panel, across = math.floor(a), a % 1.0
    own = hash1(panel, 91.0)
    deep = c.torn * (0.75 * own + 0.12) if own > 0.42 else max(0.0, c.torn - 0.6) * 0.8
    start = 1.0 - deep
    if s < start or deep < 0.03:
        return False
    middle = 0.35 + 0.3 * hash1(panel, 17.0)
    wide = (0.1 + 0.32 * c.torn) * (s - start) / deep
    return abs(across - middle + 0.1 * (noise(s * 22.0, panel * 7.0) - 0.5)) < wide


def leaf(c: Canopy, s: float, a: float) -> tuple[float, float, float] | None:
    """The leaf there: its own number, how far across it (-1 to 1) and how far down it (0 to 1)."""
    if s < 0.12:
        return None
    for back in (1, 0):  # each row's tips over the next row's stalks
        row = math.floor(s * LEAF_ROWS + 0.55) - back
        if row > LEAF_ROWS - 1.0:
            continue
        down = (s * LEAF_ROWS + 0.55 - row) / 1.75
        odd = 0.5 * (row % 2)
        lane = a * LEAF_LANES + odd
        cell = math.floor(lane)
        round_it = cell % int(PANELS * LEAF_LANES)
        own = hash1(round_it, row + 40.0)
        middle = (cell + 0.5 - odd) / LEAF_LANES
        away = abs((middle - GROWS_AT + PANELS * 1.5) % PANELS - PANELS / 2.0) / (PANELS / 2.0)
        bare = 0.2 + 1.35 * away - 1.15 * (c.grown - 0.35) - 0.3 * (row / LEAF_ROWS - 0.5)
        if noise(middle * 0.8 + 7.0, row * 0.45) * 0.7 + own * 0.3 < bare or hole(c, (row + 0.2) / LEAF_ROWS, middle % PANELS):
            continue
        across = (lane - cell - 0.5) * 2.0 + 0.9 * (own - 0.5) * down
        if abs(across) < 0.95 * math.sin(min(1.0, down) ** LEAF_POINT * math.pi) and down < 1.0:
            return own, across, down
    return None


def colour(c: Canopy, found: tuple[float, float, float, bool]) -> str:
    s, a, theta, outside = found
    cloth_, pale, worn, patch, leaf_, rib_ = (c.dyes[name] for name in ("cloth", "pale", "worn", "patch", "leaf", "rib"))
    sn, cs = math.sin(c.high), math.cos(c.high)
    panel, across = int(math.floor(a)), a % 1.0
    r, _ = rib(c, s)
    wide = math.tau * max(r, 0.5) / PANELS
    turn = c.ribs[0] + (c.ribs[1] - c.ribs[0]) * s
    edge = min(across, 1.0 - across) * wide
    if not outside:
        # Under it, in its own shade: only its ribs and its hem catch any light.
        if edge < 0.55:
            return rib_[2] if s < 0.96 else rib_[1]
        if s > end(c, a) - 0.05:
            return cloth_[0] if panel % 2 == 0 else STONE[2]
        return rib_[0] if panel % 2 == 0 else STONE[1]
    ct, st = math.cos(theta), math.sin(theta)
    n = [math.cos(turn) * st, math.cos(turn) * ct * sn - math.sin(turn) * cs, math.cos(turn) * ct * cs + math.sin(turn) * sn]
    # Shut, the cloth between two ribs folds out.
    bulge = (across - 0.5) * (0.7 + 1.9 * (1.0 - smooth(0.42, 1.2, c.ribs[0])))
    n = [n[0] + ct * bulge, n[1] - st * sn * bulge, n[2] - st * cs * bulge]
    size = math.sqrt(sum(v * v for v in n))
    level = sum(v * l for v, l in zip(n, LIGHT)) / size
    grows = leaf(c, s, a)
    if grows is not None:
        own, side, down = grows
        if own < LEAF_SHADED or down > LEAF_TIP and max(side, -LEAF_LIT_SIDE * side) > LEAF_LINE * math.sin(min(1.0, down) ** LEAF_POINT * math.pi):
            return leaf_[0]
        shown = level + 0.35 * (own - 0.5) - 0.25 * side
        return leaf_[2] if shown > 0.72 else (leaf_[1] if shown > 0.2 else leaf_[0])
    ramp = cloth_ if panel % 2 == 0 else pale
    # Bleached where the sun stood longest: round its top, in worn patches.
    if panel % 2 == 0 and noise(a * 2.6 + 3.0, s * 5.0) + 0.55 * (0.62 - s) > 0.62:
        ramp = worn
    if panel == PATCHED and 0.5 < s < 0.8 and 0.22 < across < 0.82:
        stitch = min(s - 0.5, 0.8 - s) * c.long < 1.1 or min(across - 0.22, 0.82 - across) * wide < 1.1
        ramp = patch
        if stitch and int((s * 31.0 if min(across - 0.22, 0.82 - across) * wide < 1.1 else across * 13.0)) % 2 == 0:
            return rib_[0]
    shade = 2 if level > (0.88 if panel % 2 == 0 else 0.74) else (1 if level > 0.12 else 0)
    if edge < 0.45 or abs(s - end(c, a) + 0.1) * c.long < 0.4:
        shade = max(0, shade - 1)
    return ramp[shade]


def creeper(c: Canopy, x: float, y: float) -> tuple[str, bool] | None:
    """The creeper hanging from its hem at (x, y): its colour, and whether it hangs before the cloth."""
    sn, cs = math.sin(c.high), math.cos(c.high)
    r, h = rib(c, 0.92)
    for number, (at, long) in enumerate(CREEPERS):
        theta = at / PANELS * math.tau + c.turn + c.furl * 0.92
        x0, y0 = r * math.sin(theta), h * cs + r * math.cos(theta) * sn
        grown = long * min(1.4, max(0.0, c.grown * 1.7 - 0.3 * hash1(number, 5.0)))
        v = (y - y0) / max(grown, 0.01)
        if grown < 2.0 or not 0.0 <= v <= 1.0:
            continue
        aside = x - x0 - c.bend[0] * v * v - 1.6 * math.sin(v * 4.0 + number)
        before = math.cos(theta) * sn > -0.05
        if abs(aside) < 0.55:
            return c.dyes["leaf"][0], before
        beat = (y - y0) / 4.6 + 0.5 * number
        side = 1.0 if math.floor(beat) % 2 == 0 else -1.0
        out, up = aside * side, beat % 1.0
        if 0.0 < out < 4.2 * math.sin(up * math.pi) * (1.0 - 0.45 * v):
            return (c.dyes["leaf"][2] if side < 0 and up < 0.5 else c.dyes["leaf"][1]), before
    return None


def sample(c: Canopy, x: float, y: float) -> str | None:
    found = cloth(c, x, y)
    if found is not None and not found[3]:
        for part in c.hollow:
            if part.test(x, y) is not None:
                return None
    hangs = creeper(c, x, y)
    if hangs is not None and (hangs[1] or found is None):
        return hangs[0]
    return None if found is None else colour(c, found)


def draw(c: Canopy, width: int, height: int, top: tuple[float, float]) -> Canvas:
    """It on a `width` x `height` world-unit picture, the pole's top at `top`."""
    out = Canvas(width * sr.DETAIL, height * sr.DETAIL)
    for py in range(out.height):
        for px in range(out.width):
            out.pixels[py][px] = sample(c, (px + 0.5) / sr.DETAIL - top[0], (py + 0.5) / sr.DETAIL - top[1])
    drawn = [[pixel is not None for pixel in row] for row in out.pixels]
    for y in range(out.height):
        for x in range(out.width):
            if not drawn[y][x] and any(0 <= x + dx < out.width and 0 <= y + dy < out.height and drawn[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out.pixels[y][x] = OUTLINE
    return out
