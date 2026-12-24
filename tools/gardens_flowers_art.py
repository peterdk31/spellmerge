#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' flowers (docs/milestones/castle-gardens.md, "The flower beds"), at 2x detail: one sheet a bed's
element, `content/cover/<element>_bed/flowers@2x.png`.

    python3 tools/gardens_flowers_art.py            # writes every file
    python3 tools/gardens_flowers_art.py --check    # fails when a file differs from what the rules draw

A sheet is two clumps of 24 frames, 24 x 24 units each, a clump a cell (16 units) of the bed: `STAGES` says what each
frame shows, and a kind's states (its `.tres`) name them by number. After them come `ALIVE` frames of each open clump, the
flowers' own life, played round while the bed is open: no sign stands by a bed (the owner, 2026-12-24), so the flowers say
their element. A tulip is lit like a flame and flickers a little over a warm glow, a daisy has petals tipped with ice, frost at its feet and
a low mist over them, a spike zigzags from a dark foot to a near white tip and throws an arc to its neighbour now and then.
Four blooms a clump, of their own sizes and tilts, in rows offset like bricks that go on into the next cells'
(`CoverKind.in_rows`). The rim's cells at rest are a few leaves and nubs over the border `tools/gardens_lying_art.py` draws.
Python 3.10 and the standard library only.
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import PALETTE  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
COVER = ROOT / "content/cover"
W, H = 48, 48
LEAF, WOOD, ICE, STONE, FIRE, SPARK = (PALETTE[m] for m in ("Leaf", "Wood", "Ice", "Stone", "Fire", "Spark"))
Rows = list[list[str | None]]

# What each frame of a clump shows: how far its flowers are open (0 a green nub, 1 a bud, 2 half, 3 open), how much frost
# lies on it (0 to 1), how high it burns (0 to 1), whether it is burnt, how much of its leaves stand (0 to 1), and the drops.
STAGES: tuple[tuple[int, float, float, bool, float, int], ...] = (
    (3, 0, 0, False, 1, 0), (3, 0, 0.35, False, 1, 0), (3, 0, 1, True, 0.8, 0), (0, 0, 0.7, True, 0.4, 0), (0, 0, 0.3, True, 0, 0), (0, 0, 0, True, 0, 0),
    (0, 0, 0, True, 0.3, 0), (0, 0, 0, True, 0.6, 0), (0, 0, 0, False, 0.8, 0), (1, 0, 0, False, 0.9, 0), (2, 0, 0, False, 1, 0), (3, 0, 0, False, 1, 0),
    (3, 0.3, 0, False, 1, 0), (3, 0.65, 0, False, 1, 0), (3, 1, 0, False, 1, 0), (3, 0.65, 0, False, 1, 0), (3, 0.3, 0, False, 1, 0), (3, 0, 0, False, 1, 0),
    (3, 0, 0, False, 1, 1), (3, 0, 0, False, 1, 2), (3, 0, 0, False, 1, 0), (2, 0, 0, False, 1, 0), (1, 0, 0, False, 0.9, 0), (0, 0, 0, False, 0.3, 0),
)
# Where a clump's flowers stand, back to front: across, how far up the bed from its foot, the stem's height, the bloom's
# size (1 the middling one) and its tilt (east above 0). Rows offset like bricks, each flower a little off its place.
FLOWERS = (
    ((21, 19, 9, 1.0, 0.12), (35, 17, 8, 0.82, -0.2), (12, 4, 10, 1.12, -0.1), (29, 2, 8, 0.92, 0.22)),
    ((19, 17, 8, 0.86, -0.2), (36, 19, 10, 1.1, 0.1), (13, 2, 8, 0.95, 0.2), (27, 4, 9, 1.05, -0.12)),
)
ELEMENTS = ("fire", "frost", "lightning")
# How much of its size a bloom has at each stage.
OPENING = (0.0, 0.4, 0.7, 1.0)
# How wide a clump's leaves are (a cell) and how high.
CUSHION = (32, 34)
# The frames of an open clump's own life.
ALIVE = 16
# The last stage: a cell of the border at rest, a few leaves and nubs over the border drawn on the floor.
RESTING = 23
DARK = PALETTE["Oil"][0]
# What lies between the leaves by the flowers' feet: a warm glow, frost, a shade; its near and its far tone.
GROUND = {"fire": (FIRE[0], PALETTE["Oil"][1]), "frost": (ICE[2], ICE[1]), "lightning": (PALETTE["Arc"][0], DARK)}


def _put(rows: Rows, x: int, y: int, colour: str) -> None:
    if 0 <= x < W and 0 <= y < H:
        rows[y][x] = colour


def _bloom(element: str, size: float, tilt: float, beat: float) -> dict[tuple[int, int], str]:
    """A bloom's pixels round the top of its stem (up is below 0). `beat`: where its own life is, 0 to 1 and round."""
    turn, found = beat * math.tau, {}
    for y in range(-30, 9):
        for x in range(-16, 17):
            up, colour = -y, None
            across = x - tilt * up
            if element == "fire":
                # A tulip lit like a flame: a round cup of three petals with pointed tips, the middle one before the
                # others, each in a deeper red edge, a small warm heart low in the cup; its tips sway a little.
                sway = across - 0.7 * math.sin(turn) * max(up, 0) / (14 * size)
                for middle, reach, wide in ((-3.4, 13.0, 3.3), (3.4, 12.0, 3.3), (0.0, 11.5, 3.6)):
                    rise = (up + 2.5 * size) / ((reach + 2.5) * size)
                    if not 0 <= rise <= 1:
                        continue
                    half = wide * size * math.sin(math.pi * rise ** 0.62) ** 0.7
                    off = sway - middle * size * (0.45 + 0.85 * rise)
                    if abs(off) <= half:
                        edge = half - abs(off) < 1.0 or rise < 0.12
                        colour = FIRE[0] if edge and middle == 0 else FIRE[1] if edge or off > half * 0.3 else FIRE[2]
                        if middle == 0 and not edge and 0.15 < rise < 0.55 and abs(off) < half * 0.5:
                            colour = SPARK[1]
            elif element == "frost":
                # A daisy seen a little from the front: pale petals, their tips ice.
                ex, ey = across / (7.6 * size), (up - 3 * size) / (6.2 * size)
                far, angle = math.hypot(ex, ey), math.atan2(ey, ex) + tilt
                reach = 0.74 + 0.3 * abs(math.cos(angle * 4))
                if far < 0.32:
                    colour = SPARK[2] if ex + -ey < -0.05 else SPARK[1] if ex - ey < 0.25 else SPARK[0]
                elif far < reach:
                    colour = ICE[1] if far > reach - 0.2 else ICE[2] if abs(math.cos(angle * 4)) < 0.3 or ey < -0.45 else PALETTE["Bone"][2]
            else:
                # A spike that zigzags up, dark at its foot and near white at its tip.
                high = 18.0 * size
                if -2 <= up <= high:
                    leg = up / high * 3.0
                    zig = abs(leg % 2 - 1) * 2 - 1
                    half = (3.5 - 1.6 * up / high) * size + 0.5
                    if abs(across - zig * 3.0 * size) <= half:
                        rise = up / high + (0.1 if across < zig * 3.0 * size else -0.08)
                        arc = PALETTE["Arc"]
                        colour = arc[0] if rise < 0.2 else arc[1] if rise < 0.52 else arc[2] if rise < 0.82 else PALETTE["Bone"][2]
            if colour:
                found[x, y] = colour
    return found


def _flame(size: float, tilt: float, beat: float) -> dict[tuple[int, int], str]:
    """A flame's pixels over a burning flower, red outermost: a round foot, a tall tongue that sways, a lick a side."""
    turn, found = beat * math.tau, {}
    high = (15.5 + 1.5 * math.sin(turn)) * size
    for y in range(-30, 9):
        for x in range(-16, 17):
            up = -y
            sway = x - tilt * up - 1.3 * math.sin(turn + up * 0.35) * up / high
            rise = (up + 3 * size) / (high + 3 * size)
            half = 6.6 * size * max(0.0, math.sin(math.pi * rise ** 0.55)) ** 0.8 if 0 <= rise <= 1 else -1
            if abs(sway) <= half:
                near = abs(sway) / max(half, 0.1)
                core = near + max(0.0, rise - 0.25) * 1.5
                found[x, y] = (FIRE[0] if up < -size else SPARK[2] if core < 0.42 else FIRE[2] if core < 0.72
                               else FIRE[1] if near < 0.78 or sway < 0 else FIRE[0])
            elif any(abs(sway - s * 5.4 * size - s * up * 0.08) < 1.7 * size * (1 - up / (tall * size)) and 0 <= up < tall * size
                     for s, tall in ((-1, 10 + 1.5 * math.cos(turn)), (1, 8 - 1.5 * math.cos(turn)))):
                found[x, y] = FIRE[1] if sway < 0 else FIRE[0]
    return found


def _flower(rows: Rows, element: str, place: tuple[int, int, int, float, float], stage: int, beat: float) -> None:
    """One flower at `place` (`FLOWERS`): its shadow on the leaves, its stem and leaves, its bloom in a dark edge."""
    x, up, stem, size, tilt = place
    stem -= 2 if element == "lightning" else 0
    foot, tall = H - 1 - up, (3, 5, stem - 2, stem)[stage]
    if stage > 1:
        for dx in range(0, 11):
            for dy in range(-1, 2):
                if abs(dx - 5) / 5 + abs(dy) / 2 <= 1 and x + dx < W and rows[foot + dy][x + dx]:
                    _put(rows, x + dx, foot + dy, DARK)
    for i in range(tall):
        _put(rows, x, foot - i, LEAF[1])
        _put(rows, x + 1, foot - i, LEAF[0])
    if stage > 1:
        for i in range(1, 5):
            _put(rows, x - i, foot - 1 - i // 2, LEAF[2 if i > 2 else 1])
            _put(rows, x + 1 + i, foot - 2 - i // 2, LEAF[1])
    top = foot - tall
    if stage == 0:
        for dx, dy, tone in ((0, 0, 2), (-1, 1, 1), (1, 1, 1), (0, 1, 2)):
            _put(rows, x + dx, top + dy, LEAF[tone])
        return
    bloom = _bloom(element, size * OPENING[stage], tilt, beat)
    for dx, dy in bloom:
        for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            if (dx + ox, dy + oy) not in bloom:
                _put(rows, x + dx + ox, top + dy + oy, LEAF[0])
    for (dx, dy), colour in bloom.items():
        _put(rows, x + dx, top + dy, colour)


def clump(element: str, which: int, frame: int, alive: int = -1) -> Rows:
    """Frame `frame` of clump `which`: leaves, flowers, and what the frame's stage lays over them. `alive`: the frame of
    its life it is in, when it is open (-1: none)."""
    stage, frost, fire, burnt, green, drops = STAGES[frame]
    rows: Rows = [[None] * W for _ in range(H)]
    dice = random.Random(f"{element} {which}")
    blades = [(dice.randrange(3, W - 3), dice.randrange(0, 18), dice.randrange(5, 10), dice.choice((-1, 1)), dice.random()) for _ in range(50)]
    if burnt:
        for x, up, _tall, way, roll in blades[::3]:
            for i in range(3):
                _put(rows, x + way * i, H - 2 - up - i // 2, STONE[0] if roll < 0.7 else WOOD[0])
    # The leaves: a dark mass with a ragged edge, what lies between them by the flowers' feet, then their blades.
    across, high = CUSHION
    lush = green >= 0.6 and not burnt
    if green >= 0.6:
        for y in range(H - round(high * green), H):
            left, right = ((W - across) // 2 + dice.randrange(3), (W + across) // 2 - dice.randrange(3))
            for x in range(left, right):
                if y > H - round(high * green) + (x * 7 + which * 3) % 3:
                    rows[y][x] = LEAF[0]
    if lush and stage == 3:
        for x, up, _stem, size, _tilt in FLOWERS[which]:
            for dy in range(-5, 6):
                for dx in range(-11, 12):
                    far = math.hypot(dx / 11, dy / 5) / size + dice.uniform(-0.2, 0.2)
                    y = H - 2 - up + dy
                    if far < 1 and 0 <= x + dx < W and 0 <= y < H and rows[y][x + dx]:
                        if far < 0.45 or element != "frost" or dice.random() < 0.45:
                            rows[y][x + dx] = GROUND[element][0 if far < 0.45 else 1]
    for x, up, tall, way, roll in sorted(blades, key=lambda blade: -blade[1]):
        if roll >= green * (0.6 if lush else 1.0) or abs(x - W / 2) > across / 2 - 1:
            continue
        for i in range(max(2, round(tall * min(1.0, green + 0.2)))):
            for wide in range(2 if i < tall * 0.6 else 1):
                tip = i >= tall - 2 and roll < 0.25
                _put(rows, x + way * (i // 3) + wide, H - 1 - up - i, ICE[2] if tip and element == "frost" and stage == 3 else LEAF[2 if tip else 1])
    if green >= 0.6 or frame == RESTING:
        for n, place in enumerate(FLOWERS[which]):
            _flower(rows, element, place, stage, (max(alive, 0) / ALIVE + n * 0.37 + which * 0.2) % 1.0)
    if alive >= 0:
        _live(rows, element, which, alive)
    if frost:
        for y in range(H):
            for x in range(W):
                if rows[y][x] is None or dice.random() > frost * 0.75:
                    continue
                old = rows[y][x]
                rows[y][x] = ICE[0] if old == LEAF[0] else (ICE[1] if old == LEAF[1] else STONE[2] if (x + y) % 3 else ICE[2])
        for x in range(2, W - 1, 5):
            for i in range(round(dice.randrange(5, 11) * frost)):
                _put(rows, x, H - 1 - i, ICE[2 if i % 3 else 1])
                _put(rows, x + 1, H - 1 - i, ICE[1])
    if fire:
        # Each flower burns as a flame of its own, redder and wilder than a tulip: a burning bed is not a fire bed.
        for n, (x, up, _stem, size, tilt) in enumerate(FLOWERS[which]):
            for (dx, dy), colour in _flame((0.5 + 0.9 * fire) * size, -tilt, (frame * 0.25 + n * 0.37) % 1.0).items():
                _put(rows, x + dx, H - 4 - up + dy, colour)
    for n in range(drops * 3):
        x, y = (n * 11 + which * 5 + drops * 3) % (W - 2) + 1, 6 + (n * 13 + drops * 9) % 30
        for i in range(3):
            _put(rows, x, y + i, PALETTE["Water"][2])
    return rows


def _live(rows: Rows, element: str, which: int, alive: int) -> None:
    """What an open clump does now and then, beside its flowers' own flicker."""
    if element == "frost" and which == 0 and 4 <= alive < 8:
        # A glint on one flower, out and in again.
        x, y, far = 12, H - 1 - 4 - 10 - 7, (2, 4, 3, 1)[alive - 4]
        for d in range(-far, far + 1):
            _put(rows, x + d, y, PALETTE["Bone"][2])
            _put(rows, x, y + d, PALETTE["Bone"][2])
    if element == "frost":
        # A low mist that swells, drifts east over the feet and thins out.
        beat = (alive / ALIVE + which * 0.5) % 1.0
        long, x0, y0 = 15 * math.sin(beat * math.pi), 12 + 24 * beat, H - 7 - 12 * which
        for y in range(H):
            for x in range(W):
                if long > 2 and math.hypot((x - x0) / long, (y - y0 - math.sin(x * 0.5) * 0.8) / 3.2) < 1 and rows[y][x] in LEAF + GROUND["frost"] + (DARK,):
                    rows[y][x] = _misted(rows[y][x])
    if element == "lightning" and which == 0 and alive in (6, 7, 8, 9, 11):
        # An arc from one spike's tip to the next one's: a pale line in a lime glow.
        (x0, up0, stem0, size0, _), (x1, up1, stem1, size1, _) = FLOWERS[which][2], FLOWERS[which][3]
        y0, y1 = (H - 1 - up - stem - round(16 * size) for up, stem, size in ((up0, stem0, size0), (up1, stem1, size1)))
        line = []
        for x in range(x0, x1 + 1):
            # Up over the two and down again, its kinks new each frame.
            off = round((1, -1)[alive % 2] * (abs((x - x0) / 2.5 % 2 - 1) * 2 - 1) * 2 - 6 * math.sin(math.pi * (x - x0) / (x1 - x0)))
            line.append((x, round(y0 + (y1 - y0) * (x - x0) / (x1 - x0)) + off))
        for halo in (True, False):
            for (x, y), (_x, after) in zip(line, line[1:] + line[-1:]):
                for step in range(min(y, after), max(y, after) + 1):
                    for dy in ((-1, 1) if halo else (0,)):
                        _put(rows, x, step + dy, PALETTE["Arc"][1] if halo else PALETTE["Bone"][2])


def _misted(colour: str) -> str:
    """`colour` under thin mist: a tone nearer the ice."""
    return {DARK: ICE[0], LEAF[0]: ICE[0], LEAF[1]: ICE[1], LEAF[2]: ICE[2], ICE[1]: ICE[2]}.get(colour, colour)


def sheet(element: str) -> Canvas:
    """The stages of each clump, then each open clump's life."""
    canvas = Canvas(W * (len(STAGES) + ALIVE) * 2, H)
    for which in range(2):
        for frame in range(len(STAGES)):
            for y, row in enumerate(clump(element, which, frame)):
                at = (which * len(STAGES) + frame) * W
                canvas.pixels[y][at:at + W] = row
        for alive in range(ALIVE):
            at = (len(STAGES) * 2 + which * ALIVE + alive) * W
            for y, row in enumerate(clump(element, which, 0, alive)):
                canvas.pixels[y][at:at + W] = row
    return canvas


def looks() -> dict[Path, str]:
    """Every file drawn here, and its element."""
    return {COVER / f"{element}_bed/flowers@2x.png": element for element in ELEMENTS}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, element in looks().items():
        data = sheet(element).png()
        if not args.check:
            path.write_bytes(data)
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/gardens_flowers_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
