#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' things of one place each, at 2x detail (docs/milestones/castle-gardens.md, CG5): the round pond,
the low terrace wall, the wizard who pours from his hat, the gardener's bench, and what nobody has tidied since the Shears was thrown out: a
hedge half clipped with the ladder still by it, a fallen pot, a rake left lying, weeds.

    tools/gardens_things_art.py            # writes every file
    tools/gardens_things_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gardens_art as ga  # noqa: E402
import sprite_rules as sr  # noqa: E402
from gardens_art import LEAF, STONE, _canvas, _dice, _leaf, hedge_rows  # noqa: E402
from graveyard_art import strokes  # noqa: E402
from prop_shapes import spine  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
LYING = ROOT / "content/rooms/gardens/lying"
GREY, WOOD, WATER = PALETTE["Stone"], PALETTE["Wood"], PALETTE["Water"]

# --- the pond ---------------------------------------------------------------------------------------

# How far from its middle the pond's stones reach, and how wide they are (world units).
POND, RIM = 72, 8
ROOM = 2


def _round(draw: Callable[[float, float, float, float], str | None]) -> Canvas:
    """A picture of the pond's size, each pixel by its place from the middle: (x, y, how far, which way in turns)."""
    side = (POND + ROOM) * 2 * 2
    rows: ga.Rows = [[None] * side for _ in range(side)]
    for y in range(side):
        for x in range(side):
            dx, dy = (x + 0.5 - side / 2) / 2, (y + 0.5 - side / 2) / 2
            rows[y][x] = draw(dx, dy, math.hypot(dx, dy), (math.atan2(dy, dx) / math.tau) % 1.0)
    return _canvas(rows)


def pond() -> Canvas:
    """A round basin set in the ground: a ring of dressed stones, dark still water, lily pads and a few leaves on it."""
    dice = _dice(4, 11)
    pads = [(-34, -20, 9, 0.1), (-22, -32, 7, 0.6), (-40, -4, 6, 0.8), (30, 26, 9, 0.35), (42, 12, 6, 0.9), (16, 38, 6, 0.55)]
    drift = [(dice.uniform(-50, 50), dice.uniform(-50, 50)) for _ in range(14)]

    def at(dx: float, dy: float, far: float, way: float) -> str | None:
        if far > POND + 0.5:
            return None
        inner = POND - RIM
        if far > POND - 0.25 or abs(far - inner) < 0.5:
            return OUTLINE
        if far > inner:
            joint = (way * 28) % 1.0
            if joint < 0.045:
                return GREY[0]
            sun = -(dx + dy) / far
            edge = far > POND - 1.25 if sun > 0 else far < inner + 1.25
            return GREY[2] if edge and abs(sun) > 0.4 else GREY[1]
        for px, py, size, slit in pads:
            ox, oy = dx - px, (dy - py) * 1.35
            near = math.hypot(ox, oy)
            turn = (math.atan2(oy, ox) / math.tau - slit) % 1.0
            if near < size and 0.05 < turn < 0.95:
                return LEAF[0] if near > size - 0.8 else LEAF[2] if near > size - 1.8 and ox + oy < 0 else LEAF[1]
            if math.hypot(ox - 1.5, oy - 2.0) < size:
                return OUTLINE
        for lx, ly in drift:
            if abs(dx - lx) < 1.1 and abs(dy - ly) < 0.6:
                return WOOD[2] if dx < lx else WOOD[1]
        # The rim's shade lies on the water along the west and north; the evening sky lies in the rest, in bands.
        if math.hypot(dx - 6.0, dy - 3.0) > inner:
            return GREY[0]
        band = dy + 4.0 * math.sin(dx * 0.09 + dy * 0.05)
        if band % 17 < 0.55 and (dx * 0.7 + dy * 3.1) % 23 < 12:
            return WATER[1]
        return WATER[0]

    return _round(at)


def ripples() -> Canvas:
    """The light the water throws back: short glints, brightest in the sun's quarter."""
    dice = _dice(9, 3)
    glints = [(dice.uniform(-54, 54), dice.uniform(-54, 54), dice.uniform(3, 9)) for _ in range(46)]
    rows = _round(lambda *_: None)
    side = rows.width
    for gx, gy, long in glints:
        if math.hypot(gx, gy) > POND - RIM - 12:
            continue
        tone = WATER[2] if gx + gy > 10 else WATER[1]
        for i in range(round(long * 2)):
            rows.pixels[round(gy * 2 + side / 2)][round(gx * 2 + side / 2 - long) + i] = tone
    return rows


# --- the low wall -----------------------------------------------------------------------------------

WALL_WIDE, WALL_DEEP, WALL_HIGH = 64, 16, 10


def wall() -> Canvas:
    """A low terrace wall: two courses of stone under a flat coping, its ends plain so one runs on into the next."""
    w, h, face = WALL_WIDE * 2, (WALL_DEEP + WALL_HIGH) * 2, WALL_HIGH * 2
    lip = h - face
    rows: ga.Rows = [[None] * w for _ in range(h)]
    dice = _dice(14, 2)
    for y in range(h):
        for x in range(w):
            if y in (0, h - 1):
                colour = OUTLINE
            elif y < lip:
                # The coping, one slab each 32 units.
                colour = GREY[0] if x % 64 == 0 else GREY[2] if y < 3 or x % 64 == 1 or y == lip - 1 or dice.random() < 0.05 else GREY[1]
            else:
                course = (y - lip) // 10
                joint = (x + course * 16) % 32 == 0 or (y - lip) % 10 == 0
                colour = OUTLINE if y == lip else GREY[0] if joint or y < lip + 4 or dice.random() < 0.35 else GREY[1]
            rows[y][x] = colour
    for _ in range(26):
        # Moss along the coping's lip and the foot.
        x, y = dice.randrange(w - 6), dice.choice((lip - 4, lip - 3, h - 6, h - 5))
        _leaf(rows, x, y, dice.randrange(2), dice.randrange(4), (0, 1, w, h - 1), ga.SMALL)
    return _canvas(rows)


# --- the hedge half clipped -------------------------------------------------------------------------

# How far its wild half has grown over the clipped one (world units), and the room over it.
WILD = 12
OVER = 16


def _ladder(rows: ga.Rows, foot: tuple[int, int], head: tuple[int, int], apart: int = 14) -> None:
    """A wooden ladder from `foot` to `head`, its rails `apart` pixels from each other."""
    steps = max(abs(head[1] - foot[1]), abs(head[0] - foot[0]))
    down = abs(head[1] - foot[1]) >= abs(head[0] - foot[0])

    def put(x: int, y: int, colour: str) -> None:
        if 0 <= y < len(rows) and 0 <= x < len(rows[0]):
            rows[y][x] = colour

    for i in range(steps + 1):
        x, y = foot[0] + (head[0] - foot[0]) * i // steps, foot[1] + (head[1] - foot[1]) * i // steps
        if i % 10 == 6:
            for k in range(1, apart):
                rx, ry = (x + k, y) if down else (x, y + k)
                put(rx, ry, WOOD[2])
                put(rx + (0 if down else 1), ry + (1 if down else 0), OUTLINE)
        for side in (0, apart):
            rx, ry = (x + side, y) if down else (x, y + side)
            for k, colour in ((-1, OUTLINE), (0, WOOD[2]), (1, WOOD[1]), (2, OUTLINE)):
                put(rx + (k if down else 0), ry + (0 if down else k), colour)


def half_clipped() -> Canvas:
    """A hedge across, its west half dead straight and its east half grown wild, and the ladder where the work stopped."""
    wide, deep = ga.HEDGES["hedge_wide"]
    neat = hedge_rows(wide, deep, ga.TALL, 351)
    w, over = wide * 2, OVER * 2
    rows: ga.Rows = [[None] * w for _ in range(over)] + neat
    half, dice = w // 2 + 10, _dice(6, 6)
    # The wild half's top: leaves over its edge in bumps, each with its outline.
    crown = [round(2 * (WILD * 0.6 + WILD * 0.4 * math.sin(x * 0.13) * math.cos(x * 0.041 + 1.0) + dice.uniform(-0.6, 0.6)) * min(1.0, (x - half) / 14, (w - 1 - x) / 6)) for x in range(half, w)]
    for i, high in enumerate(crown):
        x = half + i
        for y in range(over - high, over + 4):
            sun = y < over - high + 4
            rows[y][x] = LEAF[2] if sun and dice.random() < 0.6 else LEAF[1] if dice.random() < 0.72 else LEAF[0]
        if high > 0:
            rows[over - high][x] = OUTLINE
    # Sprigs on its top, its lip and its face break the lines the shears made.
    lip = over + deep * 2
    for _ in range(170):
        x, y = half + dice.randrange(w - half - 6), over + dice.randrange(deep * 2 + 26)
        _leaf(rows, x, y, 2 if y < lip and dice.random() < 0.45 else 1 if y < lip or dice.random() < 0.4 else 0, dice.randrange(4), (half, over - 2, w, len(rows) - 2))
    for x in range(half + 4, w - 8, 13):
        for k in range(5 + dice.randrange(5)):
            _leaf(rows, x + dice.randrange(7), lip - 3 + k * 2, 1 if k < 4 else 0, dice.randrange(4), (half, 0, w, len(rows) - 2))
    _ladder(rows, (half - 26, len(rows) - 2), (half - 20, over + 10))
    return _canvas(rows)


def half_cut() -> Canvas:
    """The same hedge cut low by the Shears, the ladder thrown over it."""
    rows = ga.hedge("hedge_wide", ga.LOW, True).pixels
    _ladder(rows, (70, len(rows) - 46), (150, len(rows) - 54))
    return _canvas(rows)


# --- the wizard who pours ---------------------------------------------------------------------------

SPOUT_W, SPOUT_H = 64, 96


def spout() -> list[Part]:
    """The wizard in stone, bare headed for once, tipping water from his hat into the bowl at his feet."""
    dark, light = GREY[0], GREY[2]
    return [
        box(6.0, 82.0, 58.0, 94.0, 1.6, **STONE), ball((32.0, 82.0), 25.0, 5.6, **STONE), ball((32.0, 81.4), 21.6, 3.8, colour=WATER[0], material="Water"),
        poly([(12.0, 44.0), (27.0, 44.0), (31.0, 62.0), (33.0, 80.0), (7.0, 80.0), (9.0, 62.0)], 1.8, **STONE),
        strokes([[(15.0, 58.0), (13.0, 79.0)], [(20.0, 60.0), (20.0, 79.0)], [(25.0, 58.0), (28.0, 79.0)]], dark, 0.55),
        ball((20.0, 34.0), 7.6, 8.2, **STONE), ball((20.0, 27.4), 6.6, 3.2, **STONE),
        poly([(12.8, 36.0), (27.2, 36.0), (26.0, 50.0), (20.0, 62.0), (14.0, 50.0)], 1.6, colour=light, **STONE),
        strokes([[(17.0, 41.0), (18.6, 55.0)], [(23.0, 41.0), (21.4, 55.0)]], GREY[1], 0.45),
        strokes([[(16.0, 32.0), (18.4, 32.4)], [(21.8, 32.4), (24.4, 32.0)]], dark, 0.6), ball((20.4, 35.6), 1.7, 2.2, **STONE),
        # Both hands on the hat's brim, its tip up behind, its mouth down.
        poly([(38.0, 38.0), (52.0, 34.0), (47.0, 24.0), (42.0, 14.0), (36.0, 10.0), (37.0, 22.0)], 1.8, **STONE),
        poly([(33.0, 41.6), (55.4, 34.6), (56.4, 37.2), (34.0, 44.4)], 0.9, **STONE),
        spine([(24.0, 46.0), (31.0, 45.0), (37.0, 40.0)], 4.2, 2.6, **STONE), ball((37.0, 39.4), 2.5, 2.4, **STONE),
        *(ball((x, y), rx, ry, material="Leaf", surface="pores") for x, y, rx, ry in ((29.0, 78.0, 2.8, 2.2), (54.0, 84.0, 3.0, 1.8), (9.0, 92.0, 3.0, 1.6), (50.0, 32.0, 2.4, 1.4))),
    ]


def _stream(frame: int) -> Canvas:
    """The water from the hat's brim into the bowl, one of FRAMES pictures that run on into each other."""
    canvas = Canvas(SPOUT_W * 2, SPOUT_H * 2)
    top, foot, run = 82, 162, 16
    for y in range(top, foot):
        t = (y - top) / (foot - top)
        middle, half = 90 + 3 * t, 5.0 - 1.6 * t
        for x in range(round(middle - half - 1), round(middle + half + 2)):
            off = abs(x - middle)
            if off > half:
                colour = OUTLINE if t < 0.96 else WATER[1]
            else:
                flow = (y - frame * run / FRAMES + sr._hash(x, 5, 1) % run) % run
                colour = WATER[2] if flow < 5 else WATER[1]
            canvas.pixels[y][x] = colour
    for ring in (0, 1):
        wide = 7 + ((frame / FRAMES + ring * 0.5) % 1.0) * 20
        for i in range(48):
            a = i / 48 * math.tau
            x, y = round(93 + math.cos(a) * wide), round(163 + math.sin(a) * wide * 0.2)
            if (i // 3) % 2 == 0 and abs(x - 64) < 40:
                canvas.pixels[y][x] = WATER[2 if wide < 16 else 1]
    return canvas


FRAMES = 4


def stream() -> Canvas:
    """The stream's pictures side by side."""
    strip = Canvas(SPOUT_W * 2 * FRAMES, SPOUT_H * 2)
    for frame in range(FRAMES):
        for y, row in enumerate(_stream(frame).pixels):
            strip.pixels[y][frame * SPOUT_W * 2:(frame + 1) * SPOUT_W * 2] = row
    return strip


# --- the gardener's bench ---------------------------------------------------------------------------

BENCH_W, BENCH_H = 60, 38


def bench() -> list[Part]:
    """A garden bench, three slats of a back over a seat, on feet of stone."""
    plank = dict(material="Wood", colour=WOOD[2])
    return [
        *(box(x, 20.0, x + 6.0, 36.0, 0.9, **STONE) for x in (7.0, 47.0)),
        *(rod((x, 24.0), (x, 3.0), 1.4, 1.2, material="Wood") for x in (8.0, 30.0, 52.0)),
        *(box(3.0, y, 57.0, y + 4.4, 0.7, **plank) for y in (4.0, 9.6, 15.2)),  # type: ignore[arg-type]
        box(1.6, 21.0, 58.4, 25.2, 0.7, **plank), box(1.6, 24.8, 58.4, 28.6, 0.7, material="Wood"),  # type: ignore[arg-type]
    ]


# --- what was left lying ----------------------------------------------------------------------------


def fallen_pot() -> Canvas:
    """A bush in its pot, blown over: the clay cracked, its earth spilled, the bush still clipped."""
    clay = dict(material="Wood", colour=WOOD[2])
    parts = [
        *(ball((x, y), rx, ry, material="Wood", colour=WOOD[0]) for x, y, rx, ry in ((8.0, 27.0, 6.0, 2.4), (16.0, 28.4, 7.0, 2.2), (4.0, 24.0, 3.0, 1.6))),
        poly([(5.0, 11.4), (17.0, 9.4), (17.0, 25.6), (5.0, 23.0)], 1.0, **clay), box(15.4, 8.0, 19.6, 27.0, 0.8, **clay),  # type: ignore[arg-type]
        strokes([[(6.0, 15.0), (10.0, 17.4), (9.0, 21.0), (13.0, 24.0)]], OUTLINE, 0.45),
        poly([(20.0, 8.0), (23.0, 6.4), (62.0, 19.4), (24.0, 28.6), (20.0, 27.0)], 2.4, material="Leaf"),
    ]
    return ga.leafy(sr.draw(parts, 68, 34), 15)


def left_rake() -> Canvas:
    """The gardener's rake, teeth up, where it was dropped."""
    parts = [
        rod((9.0, 13.6), (70.0, 7.0), 1.1, 1.0, material="Wood", colour=WOOD[2]),
        rod((7.4, 4.6), (9.6, 22.6), 1.2, 1.2, **STONE),
        *(rod((8.0 + i * 0.35, 5.4 + i * 2.8), (3.6 + i * 0.35, 6.0 + i * 2.8), 0.7, 0.4, **STONE) for i in range(7)),
    ]
    return sr.draw(parts, 74, 26)


def weeds(seed: int) -> Canvas:
    """Grass and dandelions gone their own way: tufts of long blades, a few in flower, one in seed."""
    dice, w, h = random.Random(seed), 128, 84
    rows: ga.Rows = [[None] * w for _ in range(h)]
    tufts = sorted((dice.gauss(h / 2 + 10, 14), dice.gauss(w / 2, 26)) for _ in range(13))
    for ty, tx in tufts:
        y0, x0 = round(max(26, min(h - 4, ty))), round(max(14, min(w - 15, tx)))
        blades = [(dice.uniform(-1.0, 1.0), dice.randrange(10, 20)) for _ in range(9)]
        for lean, high in blades:
            for i in range(high):
                x, y = round(x0 + lean * 4 + lean * i * i / 26), y0 - i
                if 1 <= x < w - 1 and 1 <= y < h - 1:
                    rows[y][x] = LEAF[0 if i < 4 else 2 if i > high - 5 else 1]
                    if rows[y][x + 1] is None:
                        rows[y][x + 1] = LEAF[0]
        if dice.random() < 0.55:
            head, seedy = y0 - 18 - dice.randrange(5), dice.random() < 0.3
            for i in range(y0 - head):
                rows[y0 - i][x0] = LEAF[1]
            for dy in range(-3, 4):
                for dx in range(-3, 4):
                    if dx * dx + dy * dy <= 10 and 0 <= head + dy < h:
                        inside = dx * dx + dy * dy <= 4
                        ramp = PALETTE["Bone"] if seedy else PALETTE["Spark"]
                        rows[head + dy][x0 + dx] = ramp[2 if inside and dx + dy < 1 else 1]
    return _canvas(rows)


def looks() -> dict[Path, Callable[[], Canvas]]:
    """Every file drawn here."""
    return {
        PROPS / "garden_pond/still@2x.png": pond,
        PROPS / "garden_pond/ripples@2x.png": ripples,
        PROPS / "garden_wall/still@2x.png": wall,
        PROPS / "hedge_ladder/tall@2x.png": half_clipped,
        PROPS / "hedge_ladder/low@2x.png": half_cut,
        PROPS / "garden_spout/still@2x.png": lambda: sr.draw(spout(), SPOUT_W, SPOUT_H),
        PROPS / "garden_spout/stream@2x.png": stream,
        PROPS / "garden_bench/still@2x.png": lambda: sr.draw(bench(), BENCH_W, BENCH_H),
        LYING / "fallen_pot@2x.png": fallen_pot,
        LYING / "left_rake@2x.png": left_rake,
        LYING / "weeds@2x.png": lambda: weeds(3),
        LYING / "weeds_b@2x.png": lambda: weeds(8),
    }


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
            print(f"{path.relative_to(ROOT)} differs from what tools/gardens_things_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
