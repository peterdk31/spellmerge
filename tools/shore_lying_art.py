#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lies on the beach's sand (docs/milestones/third-place.md, BJ4): ripples, tracks, the tide's old lines, a
wreck's ribs, a buried crate, the palms' shade, puddles, and the tufts and roots the jungle's edge breaks up in, in content/rooms/shore/lying/ at 2x detail.

    python3 tools/shore_lying_art.py            # writes every file
    python3 tools/shore_lying_art.py --check    # fails when a file differs from what the rules draw

A room lays them as sprites in its `Lying` node, which its floor's bake draws into the floor (content/rooms/README.md),
so they cost a frame nothing. They are part of the ground: the sand's own colours and see-through where the sand
lies over them, never the dark outline of what stands on it. Python 3.10 and the standard library only.
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ground_shape as gs  # noqa: E402

HERE = gs.ROOT / "content/rooms/shore/lying"
RGBA = tuple[int, int, int, int]
CLEAR: RGBA = (0, 0, 0, 0)
# The sand's own shades (content/grounds/sand/ground.json) and one deeper; the shade is the rooms' (`Shade`'s polygons).
PALE, DEEP, DARK = (247, 232, 194), (184, 146, 88), (140, 104, 62)
SHADE: RGBA = (58, 40, 52, 64)
SHADE_RIM: RGBA = (58, 40, 52, 32)
WOOD = ((94, 66, 44), (128, 92, 60), (160, 120, 80))
WEED = ((58, 92, 52), (84, 122, 62))
# The wet sand's (content/grounds/wet_sand/ground.json): its light, a deeper hollow; and the sky a puddle mirrors.
WET_PALE, WET_DEEP = (184, 154, 112), (108, 80, 50)
SKY = ((92, 158, 170), (134, 196, 198), (226, 244, 236))
# The jungle floor's (content/grounds/jungle_moss/ground.json), dark to light, and its roots.
MOSS = ((38, 54, 29), (53, 73, 42), (74, 102, 54), (101, 134, 70))
ROOT = ((70, 48, 34), (104, 74, 50), (138, 102, 68))


class Sheet:
    """A picture `w` x `h` world units, two pixels each."""

    def __init__(self, w: int, h: int) -> None:
        self.w, self.h = w * 2, h * 2
        self.pixels: list[RGBA] = [CLEAR] * (self.w * self.h)

    def put(self, x: float, y: float, colour: tuple[int, int, int], alpha: int = 255) -> None:
        px, py = math.floor(x), math.floor(y)
        if 0 <= px < self.w and 0 <= py < self.h:
            self.pixels[py * self.w + px] = (*colour, alpha)

    def turned(self) -> "Sheet":
        """The picture's x and y swapped: a line across is one down."""
        out = Sheet(self.h // 2, self.w // 2)
        for y in range(self.h):
            for x in range(self.w):
                out.pixels[x * out.w + y] = self.pixels[y * self.w + x]
        return out

    def png(self) -> bytes:
        return gs.png(self.w, self.h, bytearray(v for p in self.pixels for v in p))


def ripples(seed: int) -> Sheet:
    """Ridges the wind left: each a pale crest over its own shade, thin at its ends."""
    dice, sheet = random.Random(seed), Sheet(144, 72)
    for line in range(8):
        long = dice.uniform(130, 250)
        start, y0 = dice.uniform(4, 282 - long), 12 + line * 17 + dice.uniform(-3, 3)
        turn = dice.uniform(0, math.tau)
        for x in range(int(long)):
            y = y0 + 3.4 * math.sin(x * 0.045 + turn) + 1.6 * math.sin(x * 0.11 + turn * 2)
            # A gap here and there, where the ridge broke.
            if math.sin(x * 0.07 + turn * 3) < -0.93:
                continue
            body = min(1.0, x / 26, (long - x) / 26)
            sheet.put(start + x, y, PALE, round(225 * body))
            if body > 0.4:
                sheet.put(start + x, y + 1, PALE, round(150 * body))
            sheet.put(start + x, y + 2, DEEP, round(215 * body))
            if body > 0.7:
                sheet.put(start + x, y + 3, DEEP, 120)
    return sheet


def _dent(sheet: Sheet, cx: float, cy: float, rx: float, ry: float) -> None:
    """A small hollow: its upper left bank in shade, its lower right one in the light."""
    for y in range(math.floor(cy - ry) - 1, math.ceil(cy + ry) + 2):
        for x in range(math.floor(cx - rx) - 1, math.ceil(cx + rx) + 2):
            far = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
            if far >= 1.0:
                continue
            lit = (x + 0.5 - cx) / rx + (y + 0.5 - cy) / ry
            sheet.put(x, y, DARK if lit < -0.2 else (PALE if lit > 0.8 else DEEP), 150 if lit < -0.2 else 130)


def hops() -> Sheet:
    """The round marks of a staff's foot, hopping off somewhere."""
    dice, sheet = random.Random(5), Sheet(128, 48)
    for i in range(10):
        x = 14 + i * 25
        _dent(sheet, x, 48 + 26 * math.sin(i * 0.55) + dice.uniform(-2, 2), 5.4, 3.8)
    return sheet


def crab() -> Sheet:
    """A crab's walk: two rows of pin pricks, sideways, stopping once to think."""
    dice, sheet = random.Random(9), Sheet(80, 40)
    for i in range(24):
        x = 8 + i * 6
        y = 38 + 20 * math.sin(i * 0.21 + 0.6)
        for side in (-1, 1):
            if dice.random() < 0.9:
                py = y + side * (7 + i % 2 * 2)
                for dx in range(2):
                    sheet.put(x + dx, py, DARK, 160)
                    sheet.put(x + dx, py + 1, PALE, 130)
    return sheet


def tide_line(seed: int) -> Sheet:
    """Where an older tide stopped: a thin damp line with the weed and grit it carried. It winds and is
    damp to both sides alike, so it reads the same whichever side the sea is on (rooms are mirrored)."""
    dice, sheet = random.Random(seed), Sheet(192, 32)
    y_at = lambda x: 32 + 7 * math.sin(x * 0.032 + seed) + 3 * math.sin(x * 0.083 + seed * 2)  # noqa: E731
    for x in range(6, 378):
        body = min(1.0, (x - 6) / 40, (378 - x) / 40)
        y = y_at(x)
        sheet.put(x, y, DARK, round(130 * body))
        sheet.put(x, y + 1, DEEP, round(150 * body))
        sheet.put(x, y - 1, PALE, round(120 * body))
        for deep in range(2, 7):
            sheet.put(x, y + deep, DEEP, round((52 - deep * 7) * body))
            sheet.put(x, y - deep, DEEP, round((52 - deep * 7) * body))
    for _ in range(16):
        x = dice.uniform(40, 340)
        y = y_at(x) + dice.uniform(-1, 4)
        if dice.random() < 0.45:
            bend = dice.uniform(-0.5, 0.5)
            for step in range(dice.randint(6, 13)):
                for deep in range(2):
                    sheet.put(x + step, y + 2.0 * math.sin(step * 0.6 + bend) + step * bend + deep, WEED[1 - deep], 220)
        else:
            shell = dice.random() < 0.5
            for dx in range(2):
                sheet.put(x + dx, y, PALE if shell else DARK, 230)
                sheet.put(x + dx, y + 1, DEEP if shell else DARK, 230)
    return sheet


def ribs() -> Sheet:
    """What is left of a boat: four of its ribs, one broken, all but gone under the sand."""
    dice, sheet = random.Random(3), Sheet(112, 72)

    def beam(points: list[tuple[float, float]], wide: float) -> None:
        (ax, ay), (bx, by), (cx, cy) = points
        # Each pixel by the nearest point of the curve: how far along it, how far off it and on which side.
        curve = [((1 - t) ** 2 * ax + 2 * t * (1 - t) * bx + t * t * cx, (1 - t) ** 2 * ay + 2 * t * (1 - t) * by + t * t * cy) for t in (i / 60 for i in range(61))]
        for py in range(sheet.h):
            for px in range(sheet.w):
                far, at = min((math.hypot(px + 0.5 - x, py + 0.5 - y), i) for i, (x, y) in enumerate(curve))
                half = wide * (1.0 - 0.4 * at / 60)
                if far > half + 2.4:
                    continue
                lit = (px + 0.5 - curve[at][0]) + (py + 0.5 - curve[at][1])
                # Sand over it in drifts, and banked against it on the shade's side.
                drift = math.sin(px * 0.09 + py * 0.05) + 0.5 * math.sin(py * 0.21 - px * 0.03) > 1.1
                if far > half or drift:
                    if lit > 0 and not drift and sheet.pixels[py * sheet.w + px] == CLEAR:
                        sheet.put(px, py, DEEP, 120)
                    continue
                shade = 2 if lit < -half * 0.75 else (0 if lit > half * 0.6 or (at % 9 == 4 and far < half * 0.35) else 1)
                sheet.put(px, py, WOOD[shade], 235)

    for i in range(4):
        tall = (66, 60, 50, 34)[i] * dice.uniform(0.92, 1.0)
        x = 26 + i * 44
        beam([(x + 26, 72 - tall), (x - 26, 72 - 4 * i), (x + 22, 72 + tall * (1.0 if i != 1 else 0.35))], 6.2 - 0.5 * i)
    return sheet


def crate() -> Sheet:
    """A crate gone down into the sand, only its lid's boards showing."""
    sheet = Sheet(56, 48)
    turn = 0.32
    cs, sn = math.cos(turn), math.sin(turn)
    for py in range(sheet.h):
        for px in range(sheet.w):
            x, y = px + 0.5 - 56, py + 0.5 - 46
            u, v = x * cs + y * sn, -x * sn + y * cs
            # The sand has it from below: a drift with a wandering edge.
            drift = 14 + 5 * math.sin(u * 0.13) + 2 * math.sin(u * 0.37) - u * 0.32
            if abs(u) < 34 and -26 < v < min(26.0, drift):
                board = (v + 26) % 13
                nail = abs(abs(u) - 27) < 1.6 and abs(board - 6.5) < 1.6
                shade = 0 if board < 1.6 or nail or abs(u) > 32.4 else (2 if board < 3.2 else (0 if math.sin(u * 0.16 + v * 1.9) > 0.93 else 1))
                sheet.put(px, py, WOOD[shade], 235)
            elif abs(u) < 34 and drift <= v < min(26.0, drift + 2.4):
                sheet.put(px, py, PALE, 200)
            elif abs(u) < 38 and -29 < v < min(30.0, drift + 5):
                sheet.put(px, py, DEEP, 120)
    return sheet


def palm_shade() -> Sheet:
    """A palm's shade, thrown to its lower right as every shade is: its trunk's, then its crown's leaves round the
    middle. The palm's foot is the picture's middle, so a room laid mirrored, which puts a sprite by its middle,
    still has it at the palm's foot."""
    dice, sheet = random.Random(12), Sheet(176, 128)
    foot, crown = (sheet.w / 2, sheet.h / 2), (sheet.w / 2 + 104, sheet.h / 2 + 62)
    held: set[tuple[int, int]] = set()

    def dab(x: float, y: float, r: float) -> None:
        for j in range(math.floor(y - r), math.ceil(y + r)):
            for i in range(math.floor(x - r), math.ceil(x + r)):
                if math.hypot(i + 0.5 - x, j + 0.5 - y) <= r:
                    held.add((i, j))

    for step in range(81):
        t = step / 80
        dab(foot[0] + (crown[0] - foot[0]) * t, foot[1] + (crown[1] - foot[1]) * t + 10 * math.sin(math.pi * t), 5.0 - 1.6 * t)
    for leaf in range(9):
        turn, long = math.tau * leaf / 9 + dice.uniform(-0.12, 0.12), dice.uniform(54, 66)
        for step in range(71):
            t = step / 70
            x = crown[0] + math.cos(turn + 0.35 * t) * long * t
            y = crown[1] + math.sin(turn + 0.35 * t) * long * 0.72 * t
            # Its fringe hangs in fingers.
            dab(x, y, (8.6 * math.sin(math.pi * min(1.0, 0.12 + 0.9 * t)) + 0.8) * (0.62 if step % 9 < 3 and t > 0.25 else 1.0))
    for x, y in held:
        if 0 <= x < sheet.w and 0 <= y < sheet.h:
            whole = all((x + i, y + j) in held for i, j in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            sheet.pixels[y * sheet.w + x] = SHADE if whole else SHADE_RIM
    return sheet


def damp(seed: int) -> Sheet:
    """Ripples the sea left in the wet sand: short, close and flat, light over dark, in a patch thin at its rim."""
    dice, sheet = random.Random(seed), Sheet(128, 48)
    for line in range(9):
        y0, turn = 10 + line * 9.4, dice.uniform(0, math.tau)
        for x in range(sheet.w):
            body = 1.0 - math.hypot((x - 128) / 122, (y0 - 48) / 48) ** 2
            broken = math.sin(x * 0.052 + turn) + 0.6 * math.sin(x * 0.13 + turn * 3)
            if body <= 0.08 or broken < 0.55 - 0.7 * body:
                continue
            y = y0 + 2.2 * math.sin(x * 0.06 + line * 0.5 + seed) + 1.0 * math.sin(x * 0.15 + turn)
            sheet.put(x, y, WET_PALE, 235 if body > 0.4 else 150)
            sheet.put(x, y + 1, WET_DEEP, 235 if body > 0.4 else 150)
            if body > 0.5:
                sheet.put(x, y + 2, WET_DEEP, 120)
    return sheet


def puddle(seed: int, w: int, h: int) -> Sheet:
    """A little of the sea left in a hollow: the sky lies in it, its upper left bank in shade."""
    dice, sheet = random.Random(seed), Sheet(w, h)
    turns = [dice.uniform(0, math.tau) for _ in range(3)]

    def deep(x: float, y: float) -> float:
        u, v = (x - sheet.w / 2) / (sheet.w / 2 - 3), (y - sheet.h / 2) / (sheet.h / 2 - 3)
        around = math.atan2(v, u)
        edge = 0.8 + 0.12 * math.sin(2 * around + turns[0]) + 0.07 * math.sin(3 * around + turns[1]) + 0.03 * math.sin(7 * around + turns[2])
        return edge - math.hypot(u, v)

    for y in range(sheet.h):
        for x in range(sheet.w):
            if deep(x, y) <= 0:
                if deep(x - 2, y - 2) > 0:
                    sheet.put(x, y, WET_PALE, 230)
                continue
            if deep(x - 2, y - 2) <= 0:
                sheet.put(x, y, WET_DEEP)
            elif deep(x - 4, y - 4) <= 0:
                sheet.put(x, y, SKY[0])
            else:
                # A bright bar or two of cloud, slanted.
                cloud = math.sin((x + y * 1.6) * 0.075 + turns[0])
                sheet.put(x, y, SKY[2] if cloud > 0.93 else (SKY[1] if cloud > 0.25 else SKY[0]))
    return sheet


def tuft(seed: int, w: int) -> Sheet:
    """Where the jungle's floor breaks up: a clump of grass seen from above, its blades out to every side, so it
    sits on an edge whichever way that runs."""
    dice, sheet = random.Random(seed), Sheet(w, w * 3 // 4)
    cx, cy = sheet.w / 2, sheet.h / 2
    squash = sheet.h / sheet.w

    def blade(turn: float, start: float, long: float, bend: float, dark: int) -> None:
        for step in range(int(long) + 1):
            t = step / long
            along = start + step
            x = cx + math.cos(turn + bend * t) * along
            y = cy + math.sin(turn + bend * t) * along * squash
            wide = 3 if t < 0.35 else (2 if t < 0.75 else 1)
            for i in range(wide):
                sheet.put(x + i, y, MOSS[dark + 1 if i == 0 and t > 0.3 else dark])
                sheet.put(x + i, y + 1, MOSS[dark])

    # Its shade first, then the blades from the outer ones in, the inner lighter.
    reach = sheet.w / 2 - 4
    count = 17 + w // 4
    for ring, (dark, far) in enumerate(((0, 1.0), (1, 0.82), (2, 0.55))):
        for i in range(count - ring * 4):
            turn = math.tau * (i + dice.uniform(-0.35, 0.35)) / (count - ring * 4)
            blade(turn, 0, reach * far * dice.uniform(0.55, 1.0), dice.uniform(-0.5, 0.5), dark)
    return sheet


def root(seed: int) -> Sheet:
    """A root that found its way out onto the sand: it winds, forks once and goes under at both ends."""
    dice, sheet = random.Random(seed), Sheet(64, 56)

    def run(x: float, y: float, turn: float, long: float, wide: float) -> None:
        sway = dice.uniform(0, math.tau)
        for step in range(int(long)):
            t = step / long
            turn += 0.05 * math.sin(step * 0.11 + sway)
            x, y = x + math.cos(turn), y + math.sin(turn)
            half = wide * (1.0 - t) * min(1.0, step / 8 + 0.3) + 0.6
            if t > 0.45 and math.sin(step * 0.13 + sway) > 0.94:
                continue
            for j in range(-math.ceil(half) - 2, math.ceil(half) + 3):
                if abs(j) <= half:
                    sheet.put(x, y + j, ROOT[2 if j < -half * 0.3 else (0 if j > half * 0.4 else 1)], 245)
                elif 0 < j <= half + 2:
                    sheet.put(x, y + j, DARK, 110)
            if step == int(long * 0.45) and wide > 2:
                run(x, y, turn - 0.8, long * 0.45, wide * 0.55)

    run(8, 14 + dice.uniform(0, 12), 0.55, 116, 4.4)
    return sheet


def looks() -> dict[Path, Callable[[], Sheet]]:
    """Every file drawn here."""
    return {
        HERE / "ripples@2x.png": lambda: ripples(1),
        HERE / "ripples_b@2x.png": lambda: ripples(2),
        HERE / "hops@2x.png": hops,
        HERE / "crab@2x.png": crab,
        HERE / "tide_line@2x.png": lambda: tide_line(1),
        HERE / "tide_line_b@2x.png": lambda: tide_line(4),
        HERE / "tide_line_down@2x.png": lambda: tide_line(6).turned(),
        HERE / "damp@2x.png": lambda: damp(1),
        HERE / "damp_b@2x.png": lambda: damp(2),
        HERE / "damp_down@2x.png": lambda: damp(3).turned(),
        HERE / "puddle@2x.png": lambda: puddle(1, 40, 18),
        HERE / "puddle_b@2x.png": lambda: puddle(5, 26, 13),
        HERE / "tuft@2x.png": lambda: tuft(1, 36),
        HERE / "tuft_b@2x.png": lambda: tuft(2, 28),
        HERE / "tuft_c@2x.png": lambda: tuft(3, 20),
        HERE / "root@2x.png": lambda: root(1),
        HERE / "root_b@2x.png": lambda: root(4),
        HERE / "ribs@2x.png": ribs,
        HERE / "crate@2x.png": crate,
        HERE / "palm_shade@2x.png": palm_shade,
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
            print(f"{path.relative_to(gs.ROOT)} differs from what tools/shore_lying_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
