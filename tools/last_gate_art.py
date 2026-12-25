#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The way home's art (art/last_gate/; gameplay/feel/torn_hole.gd), drawn at 2x detail: the wizard's floor torn
open from the other side, by the hole the staffs were once dropped through, and a room far away in it.

- `hole`: FRAMES of it, the ground cracking, then the hole tearing open to its whole size (the last).
- `room`: what is seen through it, over the last frame's own: with its candle burning higher, and dimmed.
- `candle`, `flame`: a stub of wax a player colour (and the spark's, for nobody known), its flame in FLICKERS shapes.
- `plank`: the broken pieces that fly up as it opens.

    tools/last_gate_art.py            # writes every file
    tools/last_gate_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_grid  # noqa: E402
from staff_art import OUTLINE, ROOT, Canvas  # noqa: E402

FOLDER = ROOT / "art/last_gate"
Pixels = dict[tuple[int, int], str]

WOOD = ("#3d2a2e", "#7a4a35", "#b27a4a")
STONE = ("#2b2840", "#4a4663", "#7a7694")
BONE = ("#a39fb8", "#d4d0e0", "#f4f1ea")
SPARK = ("#b8801f", "#f2c230", "#fff3a6")
EMBER = "#ffa23c"
RUG = "#8f2d2a"
DEEP = "#211a1e"
RAMPS = (
    ("#1d3a6b", "#3b73c9", "#7fc0f0"),
    ("#7a2347", "#d9477a", "#f59ab8"),
    ("#1f4a3a", "#3f8f4f", "#8fd46a"),
    ("#4a2a6b", "#8a4fc4", "#c99af0"),
    SPARK,
)

# The hole's picture: a frame's size, its middle in it, and how far open each frame is (a crack's half length
# first, then the hole's share of its whole size).
CELL = (152, 128)
MIDDLE = (76, 62)
CRACKS = (12, 24, 34, 42)
OPENS = (0.3, 0.52, 0.7, 0.83, 0.92, 0.97, 1.0)
FRAMES = len(CRACKS) + len(OPENS)
# The whole hole's scale on the shapes below, and its ground's half size there.
SCALE = 0.92
GROUND = (61.0, 50.0)
# The boards run a little down to the right: a row of art pixels every 1 / SLOPE.
SLOPE = 0.16
CANDLE_CELL = (20, 24)
FLAME_CELL = (20, 28)
FLICKERS = 4
PLANK_CELL = (40, 14)
PLANKS = 4

# The boards: where each starts across them, and where each is snapped off on either side (part across, along).
BOARDS = (-78, -64, -51, -37, -24, -10, 3, 17, 30, 44, 57, 70)
LEFT = {
    3: ((0, -11), (0.2, -24), (0.45, -17), (0.7, -33), (1, -29)),
    4: ((0, -34), (0.15, -27), (0.35, -39), (0.6, -30), (0.8, -41), (1, -38)),
    5: ((0, -46), (0.25, -37), (0.5, -26), (0.65, -41), (1, -45)),
    6: ((0, -40), (0.3, -46), (0.55, -38), (0.8, -47), (1, -43)),
    7: ((0, -41), (0.2, -30), (0.4, -20), (0.5, -34), (0.8, -29), (1, -37)),
    8: ((0, -33), (0.35, -22), (0.6, -27), (1, -13)),
}
RIGHT = {
    3: ((0, 20), (0.3, 29), (0.5, 18), (0.75, 34), (1, 27)),
    4: ((0, 37), (0.3, 27), (0.5, 41), (0.75, 33), (1, 40)),
    5: ((0, 43), (0.2, 46), (0.45, 34), (0.6, 45), (0.85, 39), (1, 47)),
    6: ((0, 47), (0.25, 36), (0.4, 22), (0.55, 40), (1, 46)),
    7: ((0, 39), (0.3, 45), (0.6, 33), (0.8, 42), (1, 35)),
    8: ((0, 28), (0.35, 33), (0.6, 15), (0.8, 26), (1, 11)),
}


def chance(*key: object) -> float:
    """0 to 1, the same for the same `key` on every machine."""
    return random.Random("/".join(map(str, key))).random()


def along(points: tuple[tuple[float, float], ...], at: float) -> float:
    for (a, b), (c, d) in zip(points, points[1:]):
        if at <= c:
            return b + (d - b) * (at - a) / (c - a)
    return points[-1][1]


def outlined(pixels: Pixels, colour: str = OUTLINE) -> Pixels:
    edge = {(x + a, y + b) for x, y in pixels for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))} - pixels.keys()
    return pixels | dict.fromkeys(edge, colour)


def across(x: float, y: float) -> float:
    """How far across the boards a pixel lies."""
    return min(max(y + math.floor(x * SLOPE), BOARDS[0]), BOARDS[-1] - 1)


def board_of(v: float) -> tuple[int, float, int, int]:
    """The board `v` across lies on, the part across it, the pixels across it, and its width."""
    k = next(k for k in range(len(BOARDS) - 1) if v < BOARDS[k + 1])
    wide = BOARDS[k + 1] - BOARDS[k]
    return k, (v - BOARDS[k]) / wide, int(v - BOARDS[k]), wide


def in_hole(x: float, y: float, size: float) -> bool:
    x, y = x / size, y / size
    v = y + math.floor(x * SLOPE)
    if not BOARDS[0] <= v < BOARDS[-1]:
        return False
    k, part, _, _ = board_of(v)
    return k in LEFT and along(LEFT[k], part) < x < along(RIGHT[k], part)


def rim(turn: float) -> float:
    return 1 + 0.06 * math.sin(2 * turn + 0.6) + 0.05 * math.sin(3 * turn + 2.1) + 0.05 * math.sin(5 * turn + 0.4) + 0.035 * math.sin(9 * turn + 1) + 0.03 * math.sin(14 * turn)


def in_ground(x: float, y: float, size: float) -> bool:
    """Whether the ground is torn off the boards there; each board's end is laid bare a little further or less."""
    x, y = x / size, y / size
    k = board_of(across(x, y))[0]
    x -= (chance(k, x > 0, "end") - 0.5) * 14 * min(1.0, abs(x) / 40)
    return math.hypot(x / GROUND[0], y / GROUND[1]) < rim(math.atan2(y / GROUND[1], x / GROUND[0]))


def on_rim(turn: float, far: float, size: float) -> tuple[float, float]:
    return math.cos(turn) * GROUND[0] * far * rim(turn) * size, math.sin(turn) * GROUND[1] * far * rim(turn) * size


def board(x: int, y: int) -> str:
    """The boards' own art: long grain, a knot here and there, where two meet, their nails."""
    k, _, down, wide = board_of(across(x, y))
    run = x + int(chance(k, "shift") * 90) + 400
    piece, at = run // 86, run % 86
    tone = chance(k, piece, "tone")
    if down == 0 or at == 0:
        return OUTLINE
    if down >= wide - 1:
        return WOOD[0]
    if at in (5, 6) and down in (3, 4, wide - 5, wide - 4):
        return STONE[2] if at == 5 and down in (3, wide - 5) else STONE[0]
    if chance(k, piece, "knot") > 0.55:
        off = ((at - 20 - int(chance(k, piece, "where") * 46)) / 3.2) ** 2 + ((down - wide // 2) / 2.2) ** 2
        if off < 2.3:
            return OUTLINE if off < 0.12 else WOOD[1] if 0.5 <= off < 1.5 else WOOD[0]
    for line in range(3):
        start = int(chance(k, piece, line, "from") * 60)
        long = 14 + int(chance(k, piece, line, "long") * 30)
        bend = 1 if line == 1 and long // 3 < at - start < 2 * long // 3 else 0
        if start <= at <= start + long and down == int(3 + chance(k, piece, line) * (wide - 6)) + bend:
            return WOOD[0]
    return WOOD[2] if (down == 1 and tone > 0.25) or (at == 1 and tone > 0.5) else WOOD[1]


def room(x: float, y: float, size: float, burn: float = 1.0) -> str:
    """What is seen through it: a room far away, its ceiling's boards and a rafter, and a candle on a table whose
    light falls off toward the hole (`burn`: how high it burns)."""
    x, y = x / size, y / size
    off_x, off_y = x - 9, y + 5
    turn = math.atan2(off_y, off_x)
    far = (math.hypot(off_x / 1.12, off_y) + 1.1 * math.sin(turn * 5 + 1) + 0.8 * math.sin(turn * 9)) / burn
    shades = (BONE[2], SPARK[2], SPARK[1], SPARK[0], WOOD[1], WOOD[0], DEEP)
    dark = 1 if far < 10 else 2 if far < 21 else 3 if far < 31 else 4 if far < 40 else 5
    if dark >= 2 and int(y + 0.42 * x + 90) % 9 == 0 and y < 9:
        dark += 1
    rafter = y - 0.95 * x
    if 9 < rafter < 17 and y < 8:
        dark += 2 if rafter >= 16 else 1
    table = 9 + (x - 9) * 0.12
    if -5 < x < 31 and table < y < table + 5:
        dark = 2 if y < table + 1.4 else 5
    elif y >= table + 5 and x > -5 - (y - table - 5) * 0.5:
        dark = max(dark, min(5, dark + 1))
    if 8 <= x <= 11 and -1 <= y <= table + 0.5:
        return BONE[1] if x < 10 else BONE[0]
    if ((x - 9.5) / 2.3) ** 2 + ((y + 5.5) / (5.2 * burn)) ** 2 < 1:
        return BONE[2]
    return shades[min(dark, 6)]


def depth(at: tuple[int, int], inside: set[tuple[int, int]], step: tuple[int, int], most: int) -> int:
    return next((k for k in range(1, most) if (at[0] + step[0] * k, at[1] + step[1] * k) not in inside), 99)


def into_hole(size: float, burn: float = 1.0) -> tuple[Pixels, set[tuple[int, int]]]:
    """The hole's inside: the boards' thickness along its top, black all round, and the room; and which of it is
    the room."""
    inside = {(x, y) for y in range(-60, 61) for x in range(-60, 61) if in_hole(x, y, size)}
    out: Pixels = {}
    lit: set[tuple[int, int]] = set()
    thick = max(1, round(5 * size))
    for x, y in inside:
        up = depth((x, y), inside, (0, -1), 14)
        side = min(depth((x, y), inside, step, 7) for step in ((-1, 0), (1, 0), (0, 1)))
        if up <= 1:
            colour = OUTLINE
        elif up <= thick:
            colour = WOOD[1] if up == 2 else WOOD[0]
        elif up <= thick + 4 + chance(x // 5, "gap") * 2 or side <= 3 + int(chance(y // 4, "side") * 2):
            colour = OUTLINE
        else:
            colour = room(x, y, size, burn)
            lit.add((x, y))
        out[x, y] = colour
    return out, lit


def cracks(size: float) -> Pixels:
    out: Pixels = {}
    for turn, long in ((0.35, 15), (1.25, 10), (2.3, 12), (2.95, 17), (3.8, 11), (4.6, 10), (5.6, 15)):
        x, y = on_rim(turn, 0.96, size)
        way = turn
        for k in range(int(long * size)):
            if k % 4 == 0:
                way = turn + (chance(turn, k) - 0.5) * 1.7
            x, y = x + math.cos(way), y + math.sin(way)
            out[int(x), int(y)] = OUTLINE
            if k < long * size * 0.5:
                out[int(x), int(y) + 1] = OUTLINE
    return out


def carpet(size: float) -> Pixels:
    """A scrap of the carpet that lay over the boards, out from under the ground and over the hole's edge."""
    out: Pixels = {}
    for py in range(-60, 0):
        for px in range(-56, 0):
            x, y = px / size, py / size
            u, v = x + 0.5 * y, y + x * 0.12
            torn = -21 - abs((int(x) + 60) % 9 - 4) * 1.1 + (3 if x > -30 else 0)
            if not (-60 + 3 * math.sin(y * 0.5) < u < -34 - (int(y) % 7 > 4) * 2 and v < torn and in_ground(px, py - 4, size) and in_ground(px - 3, py, size)):
                continue
            edge = min(u + 60, -34 - u)
            figure = edge >= 11 and int(u + v) % 8 < 2 and int(u - v) % 8 < 4
            out[px, py] = SPARK[0] if 5 <= edge < 7 else SPARK[1] if figure else RUG
    if not out:
        return out
    low: dict[int, int] = {}
    for x, y in out:
        low[x] = max(low.get(x, -99), y)
    out = outlined(out)
    for x in sorted(low)[3:-3:4]:
        for k in range(4 + x % 3):
            out[x, low[x] + 1 + k] = SPARK[1]
    return out


def nail(at_x: int, at_y: int) -> Pixels:
    """Bent over, its head still on."""
    out: Pixels = {}
    for k, (a, b) in enumerate(((0, 0), (0, -1), (0, -2), (1, -3), (1, -4), (2, -5), (3, -6), (4, -6), (5, -6))):
        for q in range(4):
            out[at_x + a + q % 2, at_y + b + q // 2] = STONE[2] if k % 2 else BONE[0]
    for q in range(10):
        out[at_x + 5 + q % 2, at_y - 8 + q // 2] = BONE[1]
    return outlined(out)


def hole(size: float) -> Pixels:
    out = cracks(size)
    for y in range(-66, 67):
        for x in range(-90, 91):
            if not in_ground(x, y, size):
                continue
            near = min((abs(a) + abs(b) for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1), (-2, 0), (2, 0), (0, -2), (0, 2)) if not in_ground(x + a, y + b, size)), default=9)
            up = next((k for k in range(1, 7) if not in_ground(x, y - k, size)), 9)
            colour = board(x, y)
            if near <= 1:
                colour = OUTLINE
            elif near <= 2 and chance(x // 3, y // 3, "lip") > 0.35:
                colour = STONE[0]
            elif up <= 4 + int(chance(x // 4, "shade") * 3) and colour != OUTLINE:
                colour = WOOD[0]
            out[x, y] = colour
    # Crumbs of the ground, and a few clods over the boards' ends.
    for k in range(20):
        x, y = map(int, on_rim(k * 2.399, 0.9 + chance(k, "crumb") * 0.28, size))
        big = 1 + int(chance(k, "size") * 3)
        crumb = {(x + a, y + b): STONE[0] if k % 3 else WOOD[0] for a in range(big + 1) for b in range(big)}
        crumb[x, y] = STONE[1] if k % 3 else WOOD[1]
        out |= outlined(crumb) if big > 1 else crumb
    for k in range(8):
        x, y = map(int, on_rim(k * 0.785 + 0.35, 0.98, size))
        wide, high = 3.5 + chance(k, "wide") * 4, 2.4 + chance(k, "high") * 2
        clod = {(x + a, y + b): STONE[1] if b < -high * 0.35 and a < wide * 0.4 else STONE[0] for a in range(-9, 10) for b in range(-6, 7) if (a / wide) ** 2 + (b / high) ** 2 + 0.25 * math.sin(a * 1.3 + k) < 1}
        out |= outlined(clod)
    inside, _ = into_hole(size)
    out |= inside
    # The splinters' edges catch the light from below.
    for x, y in inside:
        for a, b in ((-1, 0), (1, 0), (0, 1)):
            if (x + a, y + b) not in inside and in_ground(x + a, y + b, size):
                out[x + a, y + b] = OUTLINE
                past = (x + 2 * a, y + 2 * b)
                if past not in inside and out.get(past) in WOOD:
                    out[past] = EMBER if b else WOOD[2]
    out |= carpet(size)
    if size >= SCALE * 0.9:
        out |= nail(round(32 * size), round(-31 * size))
    return out


def crack(half: int) -> Pixels:
    """The light through the ground before it gives."""
    out: Pixels = {}
    for x in range(-half, half + 1):
        middle = round(3 * math.sin(x * 0.16) + (2 if (x // 5) % 2 else -2) + x * -SLOPE)
        wide = max(0, int(half / 14 * (1.5 - abs(x) / half * 1.4)))
        for k in range(-wide, wide + 1):
            out[x, middle + k] = SPARK[1] if abs(k) == wide else SPARK[2] if abs(k) > 1 or wide < 3 else BONE[2]
        for start, way in ((-22, -1), (4, 1), (20, -1), (-6, 1), (30, 1)):
            if x == start and abs(start) < half - 8:
                for k in range((half - abs(start)) // 2):
                    for thick in range(2 if k < 6 else 1):
                        out[x + k // 2 + (k % 5 > 2) + thick, middle + way * (k + 2)] = SPARK[2] if k < 6 else SPARK[1]
    return outlined(out)


def laid(cells: list[Pixels], cell: tuple[int, int], middle: tuple[int, int]) -> Canvas:
    """The pictures side by side, each round its cell's `middle`; none may leave its cell."""
    sheet = Canvas(cell[0] * len(cells), cell[1])
    for k, pixels in enumerate(cells):
        for (x, y), colour in pixels.items():
            at_x, at_y = x + middle[0], y + middle[1]
            if not (0 <= at_x < cell[0] and 0 <= at_y < cell[1]):
                raise ValueError(f"picture {k} leaves its {cell[0]}x{cell[1]} cell at {x}, {y}")
            sheet.pixels[at_y][at_x + k * cell[0]] = colour
    return sheet


def hole_sheet() -> Canvas:
    return laid([crack(half) for half in CRACKS] + [hole(size * SCALE) for size in OPENS], CELL, MIDDLE)


def room_sheet() -> Canvas:
    """The room alone, as the last frame shows it: its candle high, then low (somebody passes before it)."""
    whole = hole(SCALE)
    cells = []
    for burn in (1.14, 0.62):
        inside, lit = into_hole(SCALE, burn)
        shown = into_hole(SCALE)[0]
        cells.append({at: inside[at] for at in lit if whole[at] == shown[at]})
    return laid(cells, CELL, MIDDLE)


def candle(ramp: tuple[str, str, str], high: int) -> Pixels:
    """A stub of wax, run down into its own puddle, standing on (0, 0)."""
    out: Pixels = {}
    top = -high
    for y in range(top, 0):
        for x in range(-5, 6):
            out[x, y] = ramp[2] if x < -2 or y == top else ramp[0] if x > 3 else ramp[1]
    for x in range(-7, 8):
        out[x, -2] = ramp[2] if x < -3 else ramp[1]
        out[x, -1] = ramp[1]
        if -7 < x < 6:
            out[x, 0] = ramp[0]
    for y in range(top + 2, top + 6):
        out[-6, y] = ramp[2]
        out[6, y - 1] = ramp[1]
    out = outlined(out)
    for x in range(-2, 3):
        out[x, top] = ramp[0]
    for y in range(top - 3, top + 1):
        out[0, y] = OUTLINE
    return out


CANDLE_HIGH = 13


def flame(ramp: tuple[str, str, str], turn: float) -> Pixels:
    """Its flame, standing on the wick at (0, 0)."""
    out: Pixels = {}
    for y, wide in enumerate((2, 4, 5.2, 6, 6.4, 6.5, 6.4, 6.1, 5.7, 5.2, 4.7, 4.1, 3.6, 3.1, 2.7, 2.3, 1.9, 1.5, 1.2, 0.9, 0.6, 0.3)):
        bend = round(math.sin(y * 0.3 + turn) * y * 0.1)
        for x in range(-7, 8):
            if abs(x) <= wide:
                out[x + bend, -y] = ramp[2] if abs(x) > wide - 2.2 or y > 12 else BONE[2]
    return outlined(outlined(out, ramp[1]))


def plank(kind: int) -> Pixels:
    long, wide = (34, 28, 22, 16)[kind], (10, 9, 10, 8)[kind]
    left, right = ((0, 6, 1, 8), (5, 0, 7, 2), (2, 7, 0, 4), (6, 1, 5, 0))[kind], ((7, 0, 5, 1), (1, 8, 2, 6), (0, 5, 3, 7), (2, 6, 0, 4))[kind]
    out: Pixels = {}
    for y in range(wide):
        jag = min(y * 4 // wide, 3)
        for x in range(left[jag], long - right[jag]):
            grain = y == wide // 2 and (x + kind * 7) % 17 < 9
            out[x - long // 2, y - wide // 2] = WOOD[2] if y == 0 else WOOD[0] if y >= wide - 2 or grain else WOOD[1]
    return outlined(out)


def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        FOLDER / "hole@2x.png": hole_sheet,
        FOLDER / "room@2x.png": room_sheet,
        FOLDER / "candle@2x.png": lambda: laid([candle(ramp, CANDLE_HIGH) for ramp in RAMPS], CANDLE_CELL, (10, 21)),
        FOLDER / "flame@2x.png": lambda: laid([flame(ramp, k * math.tau / FLICKERS) for ramp in RAMPS for k in range(FLICKERS)], FLAME_CELL, (10, 24)),
        FOLDER / "plank@2x.png": lambda: laid([plank(kind) for kind in range(PLANKS)], PLANK_CELL, (20, 7)),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/last_gate_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
