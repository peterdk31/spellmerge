#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lies on the castle gardens' ground (docs/milestones/castle-gardens.md, "He is watching"), at 2x detail: the light of
the castle's windows across the lawn, dew, the lines a rake left in the gravel, the moon's long shades, the light under a
lamp, what grows wild in the corners nobody keeps, fallen petals and leaves (content/rooms/gardens/lying/ and
night/), and the beds' soil in its clipped border (art/tilesets/gardens/).

    python3 tools/gardens_lying_art.py            # writes every file
    python3 tools/gardens_lying_art.py --check    # fails when a file differs from what the rules draw

A room lays the first as sprites in its `Lying` node, which its floor's bake draws into the floor (content/rooms/README.md),
so they cost a frame nothing. **A shade is a picture of its own a thing** (`shade_<prop>`), laid at the thing's feet, which
are the picture's middle: a mirrored room moves it and never flips it, so the moon stays in the west. A hedge has none: the
Shears cuts it, so its shade is drawn live (gameplay/feel/cast_shades.gd, the same moon and colour). **A window's light lies whole**, its sill and its arch
both in the picture, for the same reason: it falls from the north however the room is mirrored. Python 3.10 and the standard library only.
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import garden_night as night  # noqa: E402
import ground_shape as gs  # noqa: E402
from garden_night import MOONLIGHT, SLATE, YEW, Rows, rgb  # noqa: E402
from shore_lying_art import Sheet  # noqa: E402
from sprite_rules import OUTLINE, PALETTE  # noqa: E402

LYING = gs.ROOT / "content/rooms/gardens/lying"
# The wide pictures only a floor's bake draws, off the shared texture pages (core/loading/shared_page_task.gd).
NIGHT_LYING = gs.ROOT / "content/rooms/gardens/night"
TILES = gs.ROOT / "art/tilesets/gardens"
Colour = tuple[int, int, int]

# The moon, from the west and a little north: where the shade of a point one unit up falls (world units).
SUN = (1.5, 0.5)
SHADE: Colour = (6, 10, 30)
SHADE_ALPHA = 130
# The raked gravel's furrow, a line of pixels each: the crest the moon is on, then the furrow's dark side.
FURROW: tuple[tuple[int, Colour, int], ...] = ((0, (226, 236, 250), 50), (1, (226, 236, 250), 26), (3, (12, 20, 32), 70), (4, (12, 20, 32), 34))
FURROW_EVERY = 8


def over(sheet: Sheet, x: int, y: int, colour: Colour, share: float) -> None:
    """`colour` laid over the pixel (x, y), `share` of it (0 to 1)."""
    if share <= 0.004 or not (0 <= x < sheet.w and 0 <= y < sheet.h):
        return
    r, g, b, alpha = sheet.pixels[y * sheet.w + x]
    under = alpha / 255 * (1 - share)
    full = share + under
    sheet.pixels[y * sheet.w + x] = (*(round((new * share + old * under) / full) for new, old in zip(colour, (r, g, b))), round(full * 255))  # type: ignore[assignment]


def noise(seed: int, scale: float) -> Callable[[float, float], float]:
    """Smooth noise, 0 to 1, its hills `scale` pixels apart."""
    dice, lattice = random.Random(f"noise {seed}"), {}

    def at(x: float, y: float) -> float:
        u, v = x / scale, y / scale
        gx, gy = math.floor(u), math.floor(v)
        fx, fy = ((f * f * (3 - 2 * f)) for f in (u - gx, v - gy))
        corners = []
        for spot in ((gx, gy), (gx + 1, gy), (gx, gy + 1), (gx + 1, gy + 1)):
            if spot not in lattice:
                lattice[spot] = dice.random()
            corners.append(lattice[spot])
        return (corners[0] * (1 - fx) + corners[1] * fx) * (1 - fy) + (corners[2] * (1 - fx) + corners[3] * fx) * fy

    return at


# --- the rake's lines -------------------------------------------------------------------------------


def _furrows(sheet: Sheet, seed: int, at: Callable[[int, int], int | None]) -> None:
    """The rake's lines where `at` says how far across them pixel (x, y) is (None: none there), broken here and
    there where a pebble jumped."""
    dice = random.Random(seed)
    for y in range(sheet.h):
        for x in range(sheet.w):
            across = at(x, y)
            if across is None:
                continue
            for row, colour, alpha in FURROW:
                if across % FURROW_EVERY == row and dice.random() > 0.1:
                    sheet.put(x, y, colour, alpha)


def rake(w: int, h: int, seed: int) -> Sheet:
    """`w` x `h` units of straight furrows, west to east; one laid beside another goes on with its lines."""
    sheet = Sheet(w, h)
    _furrows(sheet, seed, lambda x, y: y)
    return sheet


def rake_square(side: int, seed: int) -> Sheet:
    """A square raked round and round, corner to corner."""
    sheet = Sheet(side, side)
    _furrows(sheet, seed, lambda x, y: min(x, y, sheet.w - 1 - x, sheet.h - 1 - y))
    return sheet


# How far from its middle the gravel round the pond reaches.
ROUND = 136


def rake_round(radius: int, seed: int) -> Sheet:
    """A round place raked in rings about its middle."""
    sheet = Sheet(radius * 2, radius * 2)

    def ring(x: int, y: int) -> int | None:
        far = math.hypot(x + 0.5 - sheet.w / 2, y + 0.5 - sheet.h / 2)
        return round(radius * 2 - far) if far < radius * 2 else None

    _furrows(sheet, seed, ring)
    return sheet


# --- light and shade --------------------------------------------------------------------------------


def shade(wide: float, deep: float, high: float, top: float = 1.0) -> Sheet:
    """The shade of a thing on `wide` x `deep` of ground, `high` tall, its top `top` times as wide as its foot:
    its feet (the middle of its ground's south side) are the picture's middle."""
    reach_x, reach_y = wide / 2 + SUN[0] * high + 2, max(deep, SUN[1] * high) + 2
    sheet = Sheet(math.ceil(reach_x) * 2, math.ceil(reach_y) * 2)
    cx, cy = sheet.w / 2, sheet.h / 2
    steps = round(high * 4)
    for step in range(steps + 1):
        t = step / steps
        half = wide * (1.0 + (top - 1.0) * t)
        ox, oy = cx + SUN[0] * high * t * 2, cy + SUN[1] * high * t * 2
        for y in range(round(oy - deep * 2), round(oy)):
            for x in range(round(ox - half), round(ox + half)):
                sheet.put(x, y, SHADE, SHADE_ALPHA)
    return sheet


def join(*sheets: Sheet) -> Sheet:
    """Shades of one thing's parts as one, each round the same feet, no darker where two meet."""
    out = Sheet(max(s.w for s in sheets) // 2, max(s.h for s in sheets) // 2)
    for sheet in sheets:
        dx, dy = (out.w - sheet.w) // 2, (out.h - sheet.h) // 2
        for y in range(sheet.h):
            for x in range(sheet.w):
                if sheet.pixels[y * sheet.w + x][3]:
                    out.pixels[(y + dy) * out.w + x + dx] = sheet.pixels[y * sheet.w + x]
    return out


def cast_up(sheet: Sheet, up: float) -> Sheet:
    """`sheet`, the shade of a part that begins `up` over the ground: moved on by that much, the feet still in the middle."""
    dx, dy = round(SUN[0] * up * 2), round(SUN[1] * up * 2)
    out = Sheet(sheet.w // 2 + dx, sheet.h // 2 + dy)
    for y in range(sheet.h):
        for x in range(sheet.w):
            if sheet.pixels[y * sheet.w + x][3]:
                out.pixels[(y + 2 * dy) * out.w + x + 2 * dx] = sheet.pixels[y * sheet.w + x]
    return out


def in_row(sheet: Sheet, many: int, every: int) -> Sheet:
    """`sheet`, the shade of one thing, for a row of `many` standing `every` apart, no darker where two meet: the feet
    of the middle one are the picture's middle, so the row's is where it is laid, mirrored or not."""
    out = Sheet(sheet.w // 2 + (many - 1) * every, sheet.h // 2)
    for i in range(many):
        for y in range(sheet.h):
            for x in range(sheet.w):
                if sheet.pixels[y * sheet.w + x][3]:
                    out.pixels[y * out.w + x + i * every * 2] = sheet.pixels[y * sheet.w + x]
    return out


# How far apart the bushes of a rank stand.
RANK = 44


def cone_shade() -> Sheet:
    return join(shade(13, 8, 12), cast_up(shade(18, 10, 40, 0.1), 11))


def lamp_light() -> Sheet:
    """The light a lamp lays on the ground round it: warm, softest at its rim."""
    sheet = Sheet(140, 140)
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot(x + 0.5 - sheet.w / 2, y + 0.5 - sheet.h / 2) / (sheet.w / 2)
            if far < 1.0:
                sheet.put(x, y, (255, 196, 116), round(158 * (1.0 - far) ** 1.7))
    return sheet


# --- the castle's windows ---------------------------------------------------------------------------

# How bright a pane's light lies on the lawn at its sill, and how much of it is gone at its arch.
PANE, FAR = 0.62, 0.42
PANE_NEAR, PANE_FAR = (255, 206, 118), (255, 180, 84)


def window(w: int, h: int, panes: Callable[[float, float], float]) -> Sheet:
    """A window's light where it fell on the lawn, its sill at the picture's top and its arch at the bottom, wider the
    farther it falls and leaning a little east. `panes`: how much light comes through at (-1 to 1 across it, 0 to 1
    down it); past it a faint warm glow. Grainy as grass."""
    sheet, dice = Sheet(w, h), random.Random(f"window {w} {h}")
    grain = [[dice.uniform(0.9, 1.0) for _ in range(w)] for _ in range(h)]
    for y in range(sheet.h):
        t = (y + 0.5) / sheet.h
        half, middle = sheet.w * (0.25 + 0.14 * t), sheet.w * (0.465 + 0.06 * t)
        for x in range(sheet.w):
            across = (x + 0.5 - middle) / half
            glow = max(0.0, min(1.0, 1 - max(abs(across) - 0.8, 0) * 2.2)) * min(1.0, (1 - t) * 6) * min(1.0, t * 9)
            over(sheet, x, y, (255, 170, 92), round(glow * 13) / 100)
            lit = panes(across, t) if abs(across) < 1.0 else 0.0
            colour = tuple(round(a + (b - a) * t) for a, b in zip(PANE_NEAR, PANE_FAR))
            over(sheet, x, y, colour, lit * PANE * (1 - FAR * t) * grain[y // 2][x // 2])  # type: ignore[arg-type]
    return sheet


def _edge(inside: float, soft: float) -> float:
    return max(0.0, min(1.0, inside / soft))


def _lead(off: float, half: float) -> float:
    """What the lead of a window lets through: `off` from its middle, `half` as wide."""
    return 0.3 if abs(off) < half else 1.0


def lancets(rows: float) -> Callable[[float, float], float]:
    """Two tall arched lights side by side, a round one between their heads, `rows` rows of panes in them."""
    def panes(u: float, t: float) -> float:
        side = abs(abs(u) - 0.51) / 0.45
        arch = 0.93 - 0.17 * min(side, 1.0) ** 2
        soft = 0.03 + 0.05 * t
        lit = _edge(1 - side, soft) * _edge(arch - t, 0.02) * _edge(t - 0.015, 0.012)
        eye = 1 - math.hypot(u / 0.2, (t - 0.925) / 0.052)
        if eye > 0:
            return _edge(eye, 0.2)
        return lit * _lead((t * rows) % 1.0 - 0.5, 0.045) * _lead(side, 0.07)
    return panes


def lancet(u: float, t: float) -> float:
    """One narrow arched light."""
    arch = 0.97 - 0.2 * abs(u) ** 2.2
    return _edge(0.96 - abs(u), 0.08 + 0.06 * t) * _edge(arch - t, 0.02) * _edge(t - 0.015, 0.012) * _lead((t * 5.6) % 1.0 - 0.5, 0.045) * _lead(u, 0.05)


def rose(u: float, t: float) -> float:
    """A great round window: an eye, and eight petals about it."""
    v = (t - 0.5) / 0.485
    far, way = math.hypot(u, v), math.atan2(v, u) / math.tau * 8
    petal = abs((way + 0.5) % 1.0 - 0.5) * 2
    if far < 0.26:
        return _edge(0.26 - far, 0.05)
    if far < 0.34:
        return 0.0
    lit = _edge((1 - petal) * far - 0.09, 0.05) * _edge(0.93 - 0.17 * petal ** 3 - far, 0.03)
    small = 1 - math.hypot((abs(petal) - 1) * far * 0.42, far - 0.915) / 0.06
    return max(lit * _lead(far - 0.62, 0.02), _edge(small, 0.4))


def great(u: float, t: float) -> float:
    """The one great light he stands in (`gameplay/feel/window_watcher.gd` draws him in it, so it lies empty here)."""
    arch = 0.975 - 0.14 * abs(u) ** 2
    return _edge(0.98 - abs(u), 0.03 + 0.05 * t) * _edge(arch - t, 0.02) * _edge(t - 0.015, 0.01) * _lead((t * 7.2) % 1.0 - 0.5, 0.045) * _lead(abs(u) - 0.62, 0.022)


def dew(seed: int) -> Sheet:
    """Dew on a wet lawn: a breath of the moon's light, broken into glints."""
    sheet, dice, hills = Sheet(220, 160), random.Random(seed), noise(seed, 44)
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot((x + 0.5) / sheet.w * 2 - 1 + ((y + 0.5) / sheet.h - 0.5) * 0.5, (y + 0.5) / sheet.h * 2 - 1)
            near = max(0.0, 1 - far) * max(0.0, min(1.0, (hills(x, y) - 0.25) * 2))
            over(sheet, x, y, (150, 214, 220), round(near * 30) / 100)
            if dice.random() < 0.03 * near:
                over(sheet, x, y, rgb(MOONLIGHT[2]), 0.7)
    return sheet


# --- the corner nobody keeps ------------------------------------------------------------------------


def _blades(rows: Rows, dice: random.Random, x0: int, y0: int, tall: float, light: int, many: int = 6) -> None:
    """A tuft of long grass, its feet in the dark, a blade in ten with a pale head of seed."""
    h, w = len(rows), len(rows[0])
    for _ in range(many):
        lean, high, tone = dice.uniform(-1, 1), round(tall * dice.uniform(0.5, 1.0)), light + dice.randrange(2)
        x, y = x0, y0
        for i in range(high):
            x, y = round(x0 + lean * 5 + lean * i * i / 30), y0 - i
            if 0 <= x < w - 1 and 0 <= y < h:
                rows[y][x] = night.NIGHT[max(0, min(4, tone + (i > high * 0.45) + (i > high * 0.8) - (i < high * 0.25)))]
                rows[y][x + 1] = night.NIGHT[max(0, tone - 1)]
        if dice.random() < 0.1 and high > 14:
            for dx, dy, tone in ((0, 0, 1), (1, 0, 0), (0, -1, 1), (1, -1, 1), (0, -2, 1), (0, 1, 0)):
                if 0 <= x + dx < w and 0 <= y + dy < h:
                    rows[y + dy][x + dx] = MOONLIGHT[tone]


def _briar(rows: Rows, dice: random.Random, x: float, y: float, way: float, long: int, thick: float) -> None:
    """One thorny cane, wandering, with leaves and a dark rose or two."""
    h, w = len(rows), len(rows[0])
    turn, line, bend = way, [], dice.uniform(0, math.tau)

    def put(px: float, py: float, colour: str) -> None:
        if 0 <= math.floor(px) < w and 0 <= math.floor(py) < h:
            rows[math.floor(py)][math.floor(px)] = colour

    for i in range(long):
        turn += dice.gauss(0, 0.05) + 0.035 * math.sin(i * 0.06 + bend)
        x, y = x + math.cos(turn), y + math.sin(turn)
        line.append((x, y, thick * (1 - 0.7 * i / long)))
    wood = PALETTE["Wood"]
    for grow, up, colour in ((1.1, 0.0, OUTLINE), (0.0, 0.0, wood[0]), (-1.9, -0.9, wood[1])):
        for px, py, r in line:
            reach = r + grow
            for dy in range(-math.ceil(reach), math.ceil(reach) + 1):
                for dx in range(-math.ceil(reach), math.ceil(reach) + 1):
                    if reach > 0 and dx * dx + dy * dy <= reach * reach:
                        put(px + dx, py + dy + up, colour)
    for i in range(8, long, 11):
        px, py, r = line[i]
        side = 1 if i % 2 else -1
        for k in range(3):
            put(px + side * (r + k), py - k * 0.6, PALETTE["Bone"][0] if k == 2 else wood[1])
        roll = dice.random()
        if roll < 0.75:
            night.leaf(rows, round(px - side * 5), round(py - 2), dice.randrange(1, 3), dice.randrange(4), (0, 0, w, h))
        elif roll < 0.88:
            for dy in range(-5, 6):
                for dx in range(-5, 6):
                    far = dx * dx + dy * dy
                    if far <= 25:
                        put(px + dx, py + dy, OUTLINE if far > 17 else ROSE[0] if (dx * 3 + dy * 5 + far) % 11 < 4 or dx + dy > 3 else ROSE[1])


# The dark roses: Fire, all but out.
ROSE = ("#5e2430", PALETTE["Fire"][0])


def _sheet_of(rows: Rows, wash: Callable[[int, int], float]) -> Sheet:
    """What is drawn in `rows` over the dark its roots stand in, `wash` of it (0 to 1) at a pixel."""
    sheet = Sheet(len(rows[0]) // 2, len(rows) // 2)
    for y in range(sheet.h):
        for x in range(sheet.w):
            over(sheet, x, y, rgb(YEW[0]), max(0.0, min(0.62, wash(x, y))))
            colour = rows[y][x]
            if colour is not None:
                sheet.put(x, y, rgb(colour))
    return sheet


def _grown(w: int, h: int, seed: int, shape: Callable[[float, float], float], canes: int = 0) -> Sheet:
    """High grass let go of, `w` x `h` units: as thick as `shape` says (0 to 1, by the place from -1 to 1 each way), torn
    by the ground's own hills, so its rim is tongues and strays and never a line. `canes` thorny ones lie among it."""
    dice, hills, patches = random.Random(f"grown {seed}"), noise(seed, 38), noise(seed + 50, 26)

    def thick(x: float, y: float) -> float:
        u, v = x / w - 1, y / h - 1
        # Nothing at the picture's own edge, whatever the hills say.
        inside = min(1.0, (1 - abs(u)) * 5, (1 - abs(v)) * 4)
        return max(0.0, min(1.0, (shape(u, v) + (hills(x, y) - 0.46) * 2.4) * 1.6)) * max(0.0, inside)

    under = night.blank(w * 2, h * 2)
    for i in range(canes):
        x, y = w * (0.45 + 1.1 * (i + 0.5) / canes), h * dice.uniform(0.8, 1.2)
        _briar(under, dice, x, y, dice.uniform(-0.5, 0.5) + (math.pi if i % 2 else 0.0), dice.randrange(70, 120), 2.6)
    rows = night.blank(w * 2, h * 2)
    spots = sorted((gy + dice.randrange(-4, 5), gx + dice.randrange(-4, 5)) for gy in range(26, h * 2 - 6, 8) for gx in range(16, w * 2 - 16, 8))
    for i, (y, x) in enumerate(spots):
        much = thick(x, y)
        if i == len(spots) * 3 // 5:
            # The canes lie among the grass, not over all of it.
            night.lay(rows, under)
        if dice.random() < much * 1.1:
            tone = 0 if patches(x, y) < 0.36 else 1 if patches(x, y) < 0.66 else 2
            _blades(rows, dice, x, y, 10 + 30 * much * dice.uniform(0.6, 1.0), tone, 4 + round(2 * much))
    return _sheet_of(rows, lambda x, y: thick(x, y - 6) * 0.75)


def thicket_deep(seed: int) -> Sheet:
    """Where it began, in the corner itself."""
    return _grown(128, 108, seed, lambda u, v: 1.0 - 1.15 * math.hypot(u, v), 2)


def thicket_along(seed: int) -> Sheet:
    """Its way along a north or a south edge, thinning out both ways."""
    return _grown(190, 84, seed, lambda u, v: 0.62 - 0.55 * u * u - 1.0 * abs(v - 0.1), 1)


def thicket_up(seed: int) -> Sheet:
    """Its way up a west or an east edge."""
    return _grown(72, 170, seed, lambda u, v: 0.62 - 0.55 * v * v - 0.8 * abs(u))


def thicket_strays(seed: int) -> Sheet:
    """Its first tufts, far out on the mown lawn or the gravel."""
    return _grown(124, 84, seed, lambda u, v: 0.02 - 0.35 * math.hypot(u, v))


def thicket_ivy(seed: int) -> Sheet:
    """Ivy flat on the ground: runners that wander out from its middle, their leaves smaller toward their tips."""
    w, h = 130, 92
    dice, rows, dark = random.Random(f"ivy {seed}"), night.blank(w * 2, h * 2), {}
    leaves = []
    for runner in range(11):
        turn = math.tau * (runner + dice.uniform(-0.35, 0.35)) / 11
        x, y, long, bend = float(w), float(h), dice.randrange(46, 112), dice.uniform(0, math.tau)
        for i in range(long):
            turn += 0.075 * math.sin(i * 0.11 + bend) + dice.gauss(0, 0.05)
            x, y = x + math.cos(turn), y + math.sin(turn) * 0.7
            if not (12 < x < w * 2 - 14 and 12 < y < h * 2 - 14):
                break
            rows[int(y)][int(x)] = YEW[0]
            rows[int(y) + 1][int(x)] = OUTLINE
            if i % 3 == 0:
                side = 1 if i % 2 else -1
                leaves.append((y - side * 3 + dice.uniform(-2, 2), x + side * 3 + dice.uniform(-2, 2), i / long))
    for y, x, out in sorted(leaves):
        small = out > 0.6
        night.leaf(rows, round(x), round(y), (2 if dice.random() < 0.6 else 3), dice.randrange(4), (4, 4, w * 2 - 4, h * 2 - 4), night.SMALL if small else night.LEAVES)
        for dy in range(-1, 6):
            for dx in range(-1, 6):
                dark[(round(x) + dx + 1, round(y) + dy + 2)] = 0.45
    return _sheet_of(rows, lambda x, y: dark.get((x, y), 0.0))


def thicket_thorns(seed: int) -> Sheet:
    """Thorny canes that crept out on their own, a tuft or two at their foot."""
    w, h = 140, 80
    dice, rows = random.Random(f"thorns {seed}"), night.blank(w * 2, h * 2)
    for i in range(4):
        turn = (0.25, 2.85, -0.45, 3.6)[i] + dice.uniform(-0.2, 0.2)
        _briar(rows, dice, w + dice.uniform(-16, 16), h + dice.uniform(-10, 10), turn, dice.randrange(70, 105), 2.5)
    for _ in range(16):
        turn, far = dice.uniform(0, math.tau), dice.random()
        _blades(rows, dice, round(w + math.cos(turn) * far * 60), round(h + 8 + math.sin(turn) * far * 26), dice.uniform(12, 24), 1, 5)
    solid = [[colour is not None for colour in row] for row in rows]
    return _sheet_of(rows, lambda x, y: 0.4 if any(0 <= y - d < h * 2 and 0 <= x - d < w * 2 and solid[y - d][x - d] for d in (2, 4)) else 0.0)


# --- what fell -------------------------------------------------------------------------------------


def petals(material: str, seed: int) -> Sheet:
    """Petals the wind carried off a bed, lying where they fell."""
    dice, sheet = random.Random(seed), Sheet(56, 36)
    for _ in range(20):
        turn, far = dice.uniform(0, math.tau), dice.random() ** 0.7
        x, y = sheet.w / 2 + math.cos(turn) * far * (sheet.w / 2 - 6), sheet.h / 2 + math.sin(turn) * far * (sheet.h / 2 - 6)
        base, light = rgb(PALETTE[material][1]), rgb(PALETTE[material][2])
        for dx, dy, colour in ((0, 0, light), (1, 0, base), (dice.randrange(3), 1, base)):
            sheet.put(x + dx, y + dy, colour, 235)
    return sheet


def leaves(seed: int) -> Sheet:
    """Leaves blown against something, a few of them turned."""
    dice, sheet = random.Random(seed), Sheet(56, 28)
    for _ in range(24):
        turn, far = dice.uniform(0, math.tau), dice.random() ** 0.7
        x, y = sheet.w / 2 + math.cos(turn) * far * (sheet.w / 2 - 6), sheet.h / 2 + math.sin(turn) * far * (sheet.h / 2 - 6)
        ramp = PALETTE["Wood"] if dice.random() < 0.3 else (*YEW[1:], MOONLIGHT[0])
        for dx, dy, tone in ((0, 0, 2), (1, 0, 1), (1, 1, 1), (2, 1, 0)):
            sheet.put(x + dx, y + dy, rgb(ramp[tone]))
    return sheet


# --- the beds --------------------------------------------------------------------------------------

KERB = 5
# How wide a bed's clipped border is, inside the kerb.
BORDER = 10
# How much wider it is along the front: the flowers rise from their feet, so the soil before them would show bare
# and none behind them.
FRONT = 5
SOIL = ("#2c1f22", "#3b2a2a", "#1c1418")


def bed(w: int, h: int, seed: int) -> Sheet:
    """A flower bed `w` x `h` units across, the kerb of slate outside that: dark soil dug in rows, in a low clipped
    border of yew, a clipped ball at each corner."""
    dice = random.Random(seed)
    wide, high, k = (w + KERB * 2) * 2, (h + KERB * 2) * 2, KERB * 2
    rows = night.blank(wide, high)

    def inside(x: int, y: int) -> tuple[int, int, int]:
        """How far (x, y) is into the border, and which way its nearest side lies."""
        south = high - k - 1 - y
        ways = ((x - k, -1, 0), (y - k, 0, -1), (wide - k - 1 - x, 1, 0), (south if south < 12 else max(12, south - FRONT * 2), 0, 1))
        return min(ways)

    for y in range(high):
        for x in range(wide):
            side = min(x, y, wide - 1 - x, high - 1 - y)
            if side in (0, k - 1):
                colour = OUTLINE
            elif side < k - 1:
                lit = min(x, y) == side
                across = y if side in (x, wide - 1 - x) else x
                colour = SLATE[0] if across % 32 == 0 else SLATE[2 if side == 1 and lit else 1 if dice.random() < 0.9 else 0]
            else:
                # Dug in rows; the border's shade along the north and west.
                row = (y - k) % 16
                colour = SOIL[1] if row in (3, 4) and dice.random() < 0.8 else SOIL[2] if row > 11 or dice.random() < 0.05 else SOIL[0]
                if BORDER * 2 <= inside(x, y)[0] < BORDER * 2 + 5:
                    colour = OUTLINE
            rows[y][x] = colour

    def lie(x: int, y: int) -> night.Lie | None:
        far, wx, wy = inside(x, y)
        if not 0 <= far < BORDER * 2 or min(x, y, wide - 1 - x, high - 1 - y) < k:
            return None
        # Rounded over: its outer edge leans out, its inner one in.
        over_ = 1 - far / (BORDER - 0.5)
        return (wx * over_ * 0.9, wy * over_ * 0.9, 0.0)

    night.foliage(rows, lie, seed, 6)
    at = k + BORDER - 1
    for cx, cy in ((at, at), (wide - 1 - at, at), (at, high - 1 - at), (wide - 1 - at, high - 1 - at)):
        night.ball(rows, cx + 0.5, cy + 0.5, 15.0, 15.0, seed + cx + cy)
    sheet = Sheet(w + KERB * 2, h + KERB * 2)
    for y, row in enumerate(rows):
        for x, name in enumerate(row):
            if name is not None:
                sheet.put(x, y, rgb(name))
    return sheet


def looks() -> dict[Path, Callable[[], Sheet]]:
    """Every file drawn here."""
    found: dict[Path, Callable[[], Sheet]] = {
        LYING / "rake@2x.png": lambda: rake(64, 80, 1),
        LYING / "rake_down@2x.png": lambda: rake(64, 80, 2).turned(),
        LYING / "rake_short@2x.png": lambda: rake(8, 80, 9),
        LYING / "rake_short_down@2x.png": lambda: rake(8, 80, 10).turned(),
        LYING / "rake_square@2x.png": lambda: rake_square(160, 3),
        LYING / "rake_lane@2x.png": lambda: rake(64, 48, 12),
        LYING / "rake_lane_short@2x.png": lambda: rake(8, 48, 13),
        LYING / "rake_round@2x.png": lambda: rake_round(ROUND, 14),
        LYING / "lamp_light@2x.png": lamp_light,
        NIGHT_LYING / "window_pair@2x.png": lambda: window(118, 230, lancets(7.2)),
        NIGHT_LYING / "window_pair_short@2x.png": lambda: window(96, 150, lancets(5.2)),
        NIGHT_LYING / "window_lancet@2x.png": lambda: window(64, 170, lancet),
        NIGHT_LYING / "window_rose@2x.png": lambda: window(150, 124, rose),
        NIGHT_LYING / "window_great@2x.png": lambda: window(150, 250, great),
        NIGHT_LYING / "window_great_short@2x.png": lambda: window(112, 176, great),
        NIGHT_LYING / "dew@2x.png": lambda: dew(5),
        NIGHT_LYING / "dew_b@2x.png": lambda: dew(12),
        NIGHT_LYING / "thicket_deep@2x.png": lambda: thicket_deep(3),
        NIGHT_LYING / "thicket_deep_b@2x.png": lambda: thicket_deep(9),
        NIGHT_LYING / "thicket_along@2x.png": lambda: thicket_along(4),
        NIGHT_LYING / "thicket_along_b@2x.png": lambda: thicket_along(11),
        NIGHT_LYING / "thicket_up@2x.png": lambda: thicket_up(6),
        NIGHT_LYING / "thicket_up_b@2x.png": lambda: thicket_up(13),
        NIGHT_LYING / "thicket_strays@2x.png": lambda: thicket_strays(5),
        NIGHT_LYING / "thicket_strays_b@2x.png": lambda: thicket_strays(15),
        NIGHT_LYING / "thicket_ivy@2x.png": lambda: thicket_ivy(2),
        NIGHT_LYING / "thicket_thorns@2x.png": lambda: thicket_thorns(8),
        LYING / "petals_fire@2x.png": lambda: petals("Fire", 4),
        LYING / "petals_frost@2x.png": lambda: petals("Bone", 5),
        LYING / "petals_lightning@2x.png": lambda: petals("Arc", 6),
        LYING / "leaves@2x.png": lambda: leaves(7),
        LYING / "leaves_b@2x.png": lambda: leaves(8),
        LYING / "shade_statue@2x.png": lambda: join(shade(50, 20, 13), cast_up(shade(26, 12, 34, 0.7), 10), cast_up(shade(26, 12, 30, 0.1), 42)),
        LYING / "shade_spout@2x.png": lambda: join(shade(52, 18, 12), cast_up(shade(24, 10, 30, 0.6), 10)),
        LYING / "shade_lamp@2x.png": lambda: join(shade(3, 3, 38), cast_up(shade(11, 6, 12), 38)),
        LYING / "shade_bush_cone@2x.png": cone_shade,
        LYING / "shade_bush_cone_2@2x.png": lambda: in_row(cone_shade(), 2, RANK),
        LYING / "shade_bush_cone_3@2x.png": lambda: in_row(cone_shade(), 3, RANK),
        LYING / "shade_bush_balls@2x.png": lambda: join(shade(13, 8, 14), cast_up(shade(17, 10, 14), 11), cast_up(shade(12, 8, 10), 28), cast_up(shade(7, 6, 7), 42)),
        TILES / "bed_tall@2x.png": lambda: bed(96, 160, 11),
        TILES / "bed_wide@2x.png": lambda: bed(160, 96, 12),
        TILES / "bed_square@2x.png": lambda: bed(96, 96, 13),
        TILES / "bed_small@2x.png": lambda: bed(80, 80, 14),
    }
    return found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in looks().items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(gs.ROOT)} differs from what tools/gardens_lying_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
