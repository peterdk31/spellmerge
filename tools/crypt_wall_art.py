#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The crypt's north wall and its light (docs/milestones/crypt-looks.md, "The candle bank"), at 2x detail: pieces a room's
scene puts together its own way (content/rooms/README.md, "The crypt").

- **The wall** (`WALLS`): ruined masonry, tombs in rows, an arch walled up, roots, and the niches a bank stands before. A
  piece's bottom lies FOOT_UNDER units under the floor's lip, so any lip fits it.
- **The bank** (`BANKS`): steps of candles on brass rails gone green, BANK_WIDE units a piece, laid side by side in any
  order. Its flames are one strip a piece (`<piece>_flames`, `flames_span` from its top), so a hundred flames are a handful of pictures.
- **The staffs put away** (`RACKS`): a bay of old staffs lit from behind, and the light it throws, the staffs' shades in it.
- **The strongroom's door** (once), and its light.
- **The vaults** (`VAULTS`) a slab stands on, hung under its south lip by the rooms' `RoomRim`.
- **What lies** (`FLOORS`): the bank's light on the floor, and spilt wax.

    python3 tools/crypt_wall_art.py            # writes every file
    python3 tools/crypt_wall_art.py --check    # fails when a file differs from what the rules draw
    python3 tools/crypt_wall_art.py bank_high  # only these

Python 3.10 and the standard library only.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path
from typing import Callable, NamedTuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shore_paint import RGB, ROOT, Looks, Noise, Sheet, rgb, run, smooth  # noqa: E402

STANDING = ROOT / "art/tilesets/crypt"
# The pictures only a bake draws, or a room shows a few of, too big to share a page with every body: off the shared texture pages (core/loading/shared_page_task.gd).
FLOORS = ROOT / "art/grounds/crypt_floor"

OUT: RGB = rgb("#14121f")
SOOT: RGB = rgb("#120e0e")
# The wall's stone, from its joints to where the light is on it.
STONE: tuple[RGB, ...] = tuple(rgb(c) for c in ("#171413", "#2b2523", "#443b37", "#665b52", "#958879", "#cabda9"))
WAX: tuple[RGB, ...] = tuple(rgb(c) for c in ("#6a6158", "#989085", "#c6beb0", "#e6dfd1", "#fff9ec"))
BRASS: tuple[RGB, ...] = tuple(rgb(c) for c in ("#123f38", "#1f6a5c", "#3b9a85", "#86d6bf"))
WOOD: tuple[RGB, ...] = tuple(rgb(c) for c in ("#1f1512", "#38261c", "#573d29", "#7c5a39", "#a57f52"))
IRON: tuple[RGB, ...] = tuple(rgb(c) for c in ("#17171b", "#2a2a30", "#44444c", "#686872", "#98989f"))
PALE: RGB = rgb("#f2dcc2")

# How far a wall's picture goes on under the floor's lip, and how high it stands over its foot (world units).
FOOT_UNDER, HIGH = 16, 96
COURSE = 11.0
BANK_WIDE = 40
FLAME_FRAMES = 4
RACK_WIDE, RACK_HIGH = 80, 104
VAULT_WIDE, VAULT_DEEP = 58, 58


def pick(ramp: tuple[RGB, ...], level: float) -> RGB:
    """The colour of `ramp` at `level` (0 to 1)."""
    return ramp[max(0, min(len(ramp) - 1, math.floor(level * len(ramp))))]


def stepped(value: float, steps: int, roll: float, rough: float = 0.6) -> float:
    """`value` in `steps` steps, their edges broken by `roll` (0 to 1): light as the art draws it."""
    return math.floor(value * steps + 0.5 + (roll - 0.5) * rough) / steps


class Grain:
    """A roll (0 to 1) for each square of two pixels."""

    def __init__(self, seed: int) -> None:
        dice = random.Random(f"grain {seed}")
        self.rolls = [dice.random() for _ in range(4096)]

    def at(self, x: int, y: int) -> float:
        return self.rolls[((x // 2) * 67 + (y // 2) * 1031 + (x // 2) * (y // 2) * 13) & 4095]


def over(sheet: Sheet, colour: RGB, share: Callable[[float, float], float]) -> None:
    """`colour` over the whole of `sheet`, as much of it at each place (world units) as `share` says."""
    for j in range(sheet.h):
        for i in range(sheet.w):
            alpha = share((i + 0.5) / 2, (j + 0.5) / 2)
            if alpha > 0.004:
                sheet.over(i, j, colour, min(1.0, alpha))


def outlined(sheet: Sheet, colour: RGB = OUT) -> Sheet:
    """`sheet` with every clear pixel beside a solid one drawn dark."""
    w, h, solid = sheet.w, sheet.h, [p[3] > 200 for p in sheet.pixels]
    for j in range(h):
        for i in range(w):
            at = j * w + i
            if not solid[at] and ((i and solid[at - 1]) or (i < w - 1 and solid[at + 1]) or (j and solid[at - w]) or (j < h - 1 and solid[at + w])):
                sheet.pixels[at] = (*colour, 255)
    return sheet


# --- masonry -------------------------------------------------------------------------------------


class Masonry:
    """Dressed blocks: how light the stone is at a place by itself (about 0 to 1)."""

    def __init__(self, seed: int, wide: float, course: float = COURSE, block: float = 24.0) -> None:
        dice = random.Random(f"masonry {seed}")
        self.course, self.noise, self.grain = course, Noise(seed), Grain(seed)
        self.rows: list[list[tuple[float, float, float]]] = []
        for _ in range(16):
            x, row = -dice.uniform(0, block), []
            while x < wide:
                long = block * dice.uniform(0.65, 1.35)
                row.append((x, x + long, dice.uniform(-0.09, 0.09)))
                x += long
            self.rows.append(row)

    def at(self, x: float, y: float) -> float:
        row = math.floor(y / self.course)
        down = y - row * self.course
        left, right, tone = next(b for b in self.rows[row & 15] if x < b[1])
        if down > self.course - 1 or right - x < 0.8:
            return 0.06
        level = 0.47 + tone + (self.noise.at(x / 30, y / 30) - 0.5) * 0.14
        if down < 1.5:
            level += 0.15
        elif down > self.course - 2.5:
            level -= 0.13
        if x - left < 1.0:
            level += 0.07
        if self.grain.at(int(x * 2), int(y * 2)) > 0.965:
            level -= 0.13
        return level


def broken_top(seed: int, wide: float, least: float, most: float, ends: tuple[float, float] | None = None) -> Callable[[float], float]:
    """How high over its foot a ruined wall stands at a place along it, in whole courses, between `least` and `most`."""
    dice = random.Random(f"top {seed}")
    steps: list[tuple[float, float]] = []
    x, at = 0.0, dice.uniform(least, most)
    while x < wide:
        x += dice.uniform(11, 27)
        at = min(most, max(least, at + COURSE * dice.choice((-2, -1, -1, 0, 1, 1, 2))))
        steps.append((x, round(at / COURSE) * COURSE))
    return lambda x: next((high for end, high in steps if x < end), steps[-1][1])


def arch(x: float, up: float, half: float, spring: float) -> float:
    """How far inside a round-headed opening `half` wide a place is, `x` from its middle and `up` over the foot, its
    head round from `spring` up (units; below 0: outside)."""
    return half - math.hypot(x, up - spring) if up > spring else half - abs(x)


Opening = tuple[float, float, float]


class Wall(NamedTuple):
    """A piece of the wall: how wide it is, its top's least and most height, its openings (middle, half width, spring),
    how light it is, and what is drawn on it."""

    wide: int
    least: float
    most: float
    openings: tuple[Opening, ...] = ()
    lit: float = 0.62
    dress: Callable[[Sheet, int], None] | None = None


def wall(name: str) -> Sheet:
    piece = WALLS[name]
    seed = sum(map(ord, name)) + len(name) * 31
    sheet, stone = Sheet(piece.wide, HIGH + FOOT_UNDER), Masonry(seed, piece.wide)
    top, grain = broken_top(seed, piece.wide, piece.least, piece.most), Grain(seed + 1)
    for j in range(sheet.h):
        for i in range(1, sheet.w - 1):
            x, y = (i + 0.5) / 2, (j + 0.5) / 2
            up = HIGH - y
            nearest = max(piece.openings, key=lambda o: arch(x - o[0], up, o[1], o[2]), default=None)
            inside = arch(x - nearest[0], up, nearest[1], nearest[2]) if nearest else -99.0
            if up > (max(top(x), nearest[2] + nearest[1] + 13) if nearest and abs(x - nearest[0]) < nearest[1] + 9 else top(x)) or j == 0:
                continue
            # The light is on its foot, not its top.
            lit = piece.lit * (1.12 - 0.5 * max(0.0, up) / HIGH)
            if nearest is None or inside <= -7:
                level = stone.at(x, y) * lit
                if nearest is not None:
                    # Soot over the arch.
                    soot = 1 - math.hypot((x - nearest[0]) / nearest[1], (up - nearest[2] - nearest[1] - 6) / 26)
                    level *= 1 - 0.55 * max(0.0, stepped(max(0.0, soot), 5, grain.at(i, j)))
                colour = pick(STONE, level)
            elif inside <= 0:
                along = math.atan2(up - nearest[2], x - nearest[0]) * nearest[1] / 9 if up > nearest[2] else up / 10
                joint = along % 1.0 < 0.12 or -inside > 6.4 or -inside < 0.5
                colour = pick(STONE, (0.12 if joint else 0.66 + inside * 0.03 + (math.floor(along) * 7919 % 5) * 0.02) * lit * 1.25)
            else:
                # The dark in it, warm low down where the candles are.
                glow = 1 - math.hypot(x - nearest[0], (up - 14) * 0.8) / (nearest[1] * 1.7)
                deep = 1 - smooth(0, 7, inside)
                warm = max(0.0, stepped(max(0.0, glow), 6, grain.at(i, j))) * 0.75
                colour = tuple(round(a + (b - a) * warm - deep * 8 * (a > 10)) for a, b in zip((25, 20, 19), (112, 84, 58)))  # type: ignore[assignment]
            sheet.put(i, j, colour)
    if piece.dress:
        piece.dress(sheet, seed)
    return outlined(sheet)


def _tombs(sheet: Sheet, seed: int) -> None:
    """Rows of burial niches: skulls, jars, a few staffs pushed in, one broken open."""
    dice = random.Random(f"tombs {seed}")
    for row, up in enumerate((8, 34)):
        for column in range(4):
            cx, foot = 13 + column * 23.4, HIGH - up
            what = dice.choice(("skull", "skulls", "jar", "staffs", "empty"))
            for j in range(round((foot - 17) * 2), round(foot * 2)):
                for i in range(round((cx - 9.5) * 2), round((cx + 9.5) * 2)):
                    x, y = (i + 0.5) / 2 - cx, foot - (j + 0.5) / 2
                    inside = arch(x, y, 8.5, 8)
                    if inside > 0:
                        sheet.put(i, j, STONE[0] if inside > 1.6 or y > 2 else STONE[1])
                    elif inside > -1 and y >= 0:
                        sheet.put(i, j, STONE[4 if x < 0 and row == 0 else 3])
            if what in ("skull", "skulls"):
                for sx in ((-3.6, 3.4) if what == "skulls" else (0.5,)):
                    x, y = (cx + sx) * 2, (foot - 3.6) * 2
                    sheet.dab(x, y, 6.2, WAX[1])
                    sheet.dab(x - 1, y - 1.4, 4.4, WAX[2])
                    sheet.dab(x - 2.4, y + 0.6, 1.4, STONE[0])
                    sheet.dab(x + 2.4, y + 0.6, 1.4, STONE[0])
            elif what == "jar":
                x, y = cx * 2, (foot - 4) * 2
                sheet.dab(x, y, 7.4, STONE[3])
                sheet.dab(x - 2, y - 2, 3.6, STONE[4])
                sheet.dab(x, y - 8, 3.2, STONE[2])
            elif what == "staffs":
                for k in range(4):
                    sheet.dab((cx - 5 + k * 3.3) * 2, (foot - 2.6 - (k % 2) * 2.4) * 2, 2.6, WOOD[3])
                    sheet.dab((cx - 5 + k * 3.3) * 2 - 0.5, (foot - 2.6 - (k % 2) * 2.4) * 2 - 0.5, 1.2, WOOD[4])


def _walled_up(sheet: Sheet, seed: int) -> None:
    """The arch in it filled with small rough stones, a few fallen out."""
    stone, dice = Masonry(seed + 9, 64, 7, 11), random.Random(f"walled {seed}")
    cx, half, spring = WALLS["wall_walled_up"].openings[0]
    holes = [(cx + dice.uniform(-half, half), dice.uniform(30, 54), dice.uniform(3, 6)) for _ in range(4)]
    for j in range(sheet.h):
        for i in range(sheet.w):
            x, y = (i + 0.5) / 2, (j + 0.5) / 2
            up = HIGH - y
            if arch(x - cx, up, half, spring) > 0 and all(math.hypot(x - a, up - b) > r for a, b, r in holes):
                sheet.put(i, j, pick(STONE, stone.at(x, y) * 0.56))


def _roots(sheet: Sheet, seed: int) -> None:
    """The tower's roots coming down over it."""
    dice = random.Random(f"roots {seed}")
    for _ in range(5):
        x, y, turn, long = dice.uniform(8, sheet.w / 2 - 8), HIGH - WALLS["wall_roots"].least + 1.0, dice.uniform(-0.2, 0.2), dice.uniform(50, 96)
        thick = dice.uniform(1.6, 3.0)
        for step in range(round(long * 2)):
            t = step / (long * 2)
            turn += dice.uniform(-0.12, 0.12) - turn * 0.04
            x, y = x + math.sin(turn) * 0.5, y + 0.5
            r = thick * (1 - 0.75 * t) * 2
            if y * 2 < sheet.h - 2 and 4 < x * 2 < sheet.w - 4:
                sheet.dab(x * 2 + 1, y * 2 + 1, r + 1, STONE[0])
                sheet.dab(x * 2, y * 2, r, WOOD[1])
                sheet.dab(x * 2 - r * 0.4, y * 2, r * 0.45, WOOD[2])


def _gap(sheet: Sheet, seed: int) -> None:
    """Its blocks lying tumbled at its foot."""
    dice = random.Random(f"gap {seed}")
    for _ in range(11):
        cx, foot, w, h = dice.uniform(12, sheet.w / 2 - 12), HIGH - dice.uniform(-3, 13), dice.uniform(7, 13), dice.uniform(5, 9)
        lean = dice.uniform(-0.35, 0.35)
        for j in range(round((foot - h - 5) * 2), round((foot + 5) * 2)):
            for i in range(round((cx - w) * 2), round((cx + w) * 2)):
                u, v = (i + 0.5) / 2 - cx, (j + 0.5) / 2 - foot + h / 2
                u, v = u + v * lean, v - u * lean
                if abs(u) < w / 2 and abs(v) < h / 2:
                    edge = abs(u) > w / 2 - 0.6 or abs(v) > h / 2 - 0.6
                    sheet.put(i, j, STONE[0] if edge else STONE[4] if v < -h / 2 + 1.8 else STONE[2] if u < w / 4 else STONE[1])


WALLS: dict[str, Wall] = {
    "wall_whole": Wall(96, 66, 88),
    "wall_ruin": Wall(96, 30, 77),
    "wall_low": Wall(96, 11, 40),
    "wall_stub": Wall(48, 44, 80),
    "wall_tumbled": Wall(96, 11, 33, dress=_gap),
    "wall_tombs": Wall(96, 66, 77, lit=0.66, dress=_tombs),
    "wall_walled_up": Wall(64, 66, 88, ((32.0, 20.0, 34.0),), dress=_walled_up),
    "wall_roots": Wall(64, 77, 88, dress=_roots),
    "niche_great": Wall(112, 66, 88, ((56.0, 42.0, 34.0),), 0.95),
    "niche_side": Wall(72, 55, 77, ((36.0, 25.0, 32.0),), 0.88),
}


def wall_glow() -> Sheet:
    """The candles' light on the wall behind them, laid over it."""
    sheet, grain = Sheet(240, 112), Grain(5)

    def share(x: float, y: float) -> float:
        far = math.hypot((x - 120) / 1.9, (y - 88) * 1.05)
        return 0.34 * max(0.0, stepped(max(0.0, 1 - far / 62) ** 1.3, 9, grain.at(int(x * 2), int(y * 2))))

    over(sheet, rgb("#e8b88a"), share)
    return sheet


# --- the bank of candles -------------------------------------------------------------------------


class Candle(NamedTuple):
    x: float
    foot: float
    tall: float
    r: float
    lit: bool


class Bank(NamedTuple):
    """A piece of the bank: how high its picture is, how many steps it has, its candles' seed, and how many of them burn."""

    high: int
    steps: int
    seed: int
    burning: float = 0.9


BANKS: dict[str, Bank] = {
    "bank_low": Bank(40, 1, 3),
    "bank_low_b": Bank(40, 1, 14),
    "bank_mid": Bank(54, 2, 5),
    "bank_mid_b": Bank(54, 2, 22),
    "bank_high": Bank(74, 3, 7),
    "bank_high_b": Bank(74, 3, 31),
    # Nobody has lit it for years: it has no flames.
    "bank_out": Bank(54, 2, 9, 0.0),
}
RISE, TREAD = 13.0, 6.0


def candles_of(bank: Bank) -> list[Candle]:
    """The candles of a piece, those behind first."""
    dice, found = random.Random(f"bank {bank.seed}"), []
    for step in range(bank.steps, 0, -1):
        y = bank.high - step * RISE - TREAD + 3
        x = dice.uniform(2.6, 4.5)
        while x < BANK_WIDE - 2.4:
            r = dice.choices((1.0, 1.3, 1.7, 2.3), (0.3, 0.38, 0.24, 0.08))[0]
            tall = dice.uniform(4.0, 18.0 if step == bank.steps else 11.0) * (0.5 if bank.burning < 0.5 else 1.0)
            found.append(Candle(x, y + dice.uniform(-0.6, 3.0), tall, r, dice.random() < bank.burning))
            x += r * 2 + dice.uniform(0.6, 4.2)
    return sorted(found, key=lambda c: c.foot)


def bank(name: str) -> Sheet:
    piece = BANKS[name]
    sheet, noise, grain = Sheet(BANK_WIDE, piece.high), Noise(piece.seed), Grain(piece.seed)
    dice, dark = random.Random(f"wax {piece.seed}"), piece.burning < 0.5
    dim = 0.62 if dark else 1.0
    # Its steps, each before the one behind: a tread the light is on, its brass rail, its face in shade.
    for step in range(piece.steps, 0, -1):
        top = piece.high - step * RISE - TREAD
        for j in range(round(top * 2), sheet.h):
            for i in range(sheet.w):
                x, down = (i + 0.5) / 2, (j + 0.5) / 2 - top
                rough = (noise.at(x / 3.5 + 9 * step, down / 3.5) - 0.5) * 0.18
                if down < TREAD:
                    colour = pick(STONE, (0.8 + rough) * dim)
                elif down < TREAD + 2.4:
                    held = (x + step * 7) % 20 < 1.6
                    colour = BRASS[0] if down > TREAD + 1.9 else BRASS[1 + (down < TREAD + 1.2) + (held and down < TREAD + 1.2)]
                else:
                    joint = (x + step * 13) % 27 < 0.6
                    colour = STONE[0] if joint else pick(STONE, (0.42 - (down - TREAD) * 0.012 + rough) * dim)
                sheet.put(i, j, colour)
        # Wax run down over it.
        for _ in range(3 if not dark else 5):
            cx, long, half = dice.uniform(3, BANK_WIDE - 3), dice.uniform(5, 12), dice.uniform(0.8, 1.9)
            for j in range(round((top + 3) * 2), min(sheet.h, round((top + 4 + long) * 2))):
                t = ((j + 0.5) / 2 - top - 3) / long
                wide = half * (1 - 0.55 * t) if t < 0.86 else half * 0.62
                for i in range(round((cx - wide) * 2), round((cx + wide) * 2)):
                    if 0 <= i < sheet.w:
                        sheet.put(i, j, WAX[(1 if dark else 2) + (i / 2 < cx - wide * 0.2)])
    for one in candles_of(piece):
        for j in range(round((one.foot - one.tall) * 2) - 1, round(one.foot * 2) + 1):
            for i in range(round((one.x - one.r) * 2) - 1, round((one.x + one.r) * 2) + 1):
                if not (0 <= i < sheet.w and 0 <= j < sheet.h):
                    continue
                u, v = ((i + 0.5) / 2 - one.x) / one.r, (j + 0.5) / 2 - one.foot + one.tall
                if abs(u) >= 1 or not 0 <= v < one.tall:
                    if (abs(u) < 1 or 0 <= v < one.tall) and not (v >= one.tall and abs(u) < 1):
                        sheet.put(i, j, rgb("#3a2a22"))
                    continue
                level = (0.98 if one.lit else 0.6) - 0.5 * v / max(one.tall, 6) - 0.2 * abs(u + 0.3) + (grain.at(i, j) - 0.5) * 0.06
                sheet.put(i, j, pick(WAX, level))
    return sheet


# A flame, by the pixels it is wide a row, from its top: its rim, its body and its heart are one inside the other.
FLAME: tuple[float, ...] = (0.5, 0.8, 1.2, 1.7, 2.1, 2.4, 2.4, 1.9, 1.1)


def flames_span(name: str) -> tuple[int, int]:
    """Where a piece's flames begin and end from its top (units): their strip is no higher (the shared texture pages,
    core/loading/shared_page_task.gd, have few rows left)."""
    wicks = [(c.foot - c.tall, 0.9 + c.r * 0.14) for c in candles_of(BANKS[name]) if c.lit]
    return max(0, math.floor(min(y - len(FLAME) * big * 0.64 for y, big in wicks) - 0.5)), math.ceil(max(y for y, _ in wicks) + 0.5)


def bank_flames(name: str) -> Sheet:
    """The flames of a piece, FLAME_FRAMES pictures side by side, each flame in its own time."""
    piece, (from_top, end) = BANKS[name], flames_span(name)
    sheet = Sheet(BANK_WIDE * FLAME_FRAMES, end - from_top)
    for number, one in enumerate(c for c in candles_of(piece) if c.lit):
        phase, big = random.Random(f"flame {piece.seed} {number}").random() * math.tau, 0.9 + one.r * 0.14
        for frame in range(FLAME_FRAMES):
            turn = frame / FLAME_FRAMES * math.tau + phase
            sway, tall = math.sin(turn) * 1.3, round(len(FLAME) * big * (1.12 + 0.16 * math.sin(turn * 2 + phase)))
            left, foot = frame * BANK_WIDE * 2, round((one.foot - one.tall - from_top) * 2) - 1
            for row in range(tall):
                t = row / max(1, tall - 1)
                half = FLAME[min(len(FLAME) - 1, round(t * (len(FLAME) - 1)))] * big
                middle, y = one.x * 2 + sway * (1 - t) ** 1.4, foot - tall + row + 1
                for i in range(math.floor(middle - half), math.ceil(middle + half)):
                    off = abs(i + 0.5 - middle) / half
                    if off < 1 and 0 <= i < BANK_WIDE * 2 and y >= 0:
                        heart = off < 0.55 and 0.35 < t < 0.95
                        sheet.put(left + i, y, rgb("#fffbe8") if heart else rgb("#ffe39a") if t > 0.3 and off < 0.85 else rgb("#ffb454"))
    return sheet


# --- the staffs put away -------------------------------------------------------------------------

HEADS = ("orb", "crook", "moon", "fork", "star", "none")


class Rack(NamedTuple):
    """A bay of the rack: its staffs' seed, how many places stand empty, and whether it is barred."""

    seed: int
    empty: float
    barred: bool = False


RACKS: dict[str, Rack] = {"rack_full": Rack(4, 0.08), "rack_kept": Rack(11, 0.24), "rack_robbed": Rack(27, 0.72), "rack_barred": Rack(16, 0.12, True)}


class Staff(NamedTuple):
    x: float
    lean: float
    head: str
    tall: float


def staffs_of(rack: Rack) -> list[Staff]:
    dice, found, x = random.Random(f"rack {rack.seed}"), [], 9.0
    while x < RACK_WIDE - 7:
        roll, lean, head, tall = dice.random(), dice.uniform(-0.05, 0.05), dice.choice(HEADS), dice.uniform(42, 62)
        if roll > rack.empty:
            off = abs(x - RACK_WIDE / 2)
            found.append(Staff(x, lean, head, min(tall, 34 + math.sqrt(max(0.0, 36.0**2 - off**2)) * 0.8)))
        x += dice.uniform(9.5, 12.5)
    return found


def _head(kind: str, u: float, v: float, r: float) -> bool:
    """Whether the place (u, v) from its middle is on a staff's head of radius `r`."""
    d = math.hypot(u, v)
    if kind == "orb":
        return d < r * 0.7 or (abs(d - r * 0.98) < r * 0.17 and v > -r * 0.3)
    if kind == "crook":
        return abs(d - r * 0.75) < r * 0.27 and not (u > 0 and v > 0)
    if kind == "moon":
        return d < r and math.hypot(u, v + r * 0.6) > r * 0.8
    if kind == "fork":
        return (abs(abs(u) - r * 0.65) < r * 0.24 and -r < v < r * 0.5) or (abs(v - r * 0.45) < r * 0.24 and abs(u) < r * 0.8)
    if kind == "star":
        return abs(u) * abs(v) < r * r * 0.07 and d < r * 1.1
    return d < r * 0.32


def _on_staff(staffs: list[Staff], x: float, up: float, thick: float, r: float) -> Staff | None:
    """The staff that is at `x`, `up` over the foot."""
    for one in staffs:
        middle = one.x + up * one.lean
        if abs(x - middle) < thick and 0 < up < one.tall - 4 or (abs(x - middle) < r * 1.3 and _head(one.head, x - middle, one.tall - up, r)):
            return one
    return None


def rack(name: str) -> Sheet:
    piece = RACKS[name]
    sheet, stone, grain, noise = Sheet(RACK_WIDE, RACK_HIGH + FOOT_UNDER), Masonry(piece.seed, RACK_WIDE), Grain(piece.seed), Noise(piece.seed)
    top, half, spring, mid = broken_top(piece.seed, RACK_WIDE, 88, 99), 33.0, 44.0, RACK_WIDE / 2
    staffs, dice = staffs_of(piece), random.Random(f"tags {piece.seed}")
    for j in range(2, sheet.h):
        for i in range(1, sheet.w - 1):
            x, up = (i + 0.5) / 2, RACK_HIGH - (j + 0.5) / 2
            inside = arch(x - mid, up, half, spring)
            if inside <= -6:
                if up <= top(x):
                    sheet.put(i, j, pick(STONE, stone.at(x, RACK_HIGH - up) * 0.6))
                continue
            if inside <= 0:
                along = math.atan2(up - spring, x - mid) * half / 9 if up > spring else up / 10
                sheet.put(i, j, pick(STONE, 0.12 if along % 1.0 < 0.12 or inside < -5.4 or inside > -0.5 else 0.72 + inside * 0.03))
                continue
            glow = max(0.0, 1 - math.hypot((x - mid) / half * 0.8, (up - 30) / 66))
            low, high = stepped(glow**0.7, 7, grain.at(i, j)), stepped(max(0.0, glow * 1.7 - 0.75), 6, grain.at(i + 7, j))
            colour = tuple(a + (b - a) * min(1.0, low) for a, b in zip((62, 47, 33), (196, 160, 108)))
            colour = tuple(round(a + (b - a) * max(0.0, min(1.0, high)) * 0.9) for a, b in zip(colour, (246, 230, 194)))
            sheet.put(i, j, colour)  # type: ignore[arg-type]
            for rail, deep in ((44, 4), (10, 9)):
                if 0 <= rail - up < deep:
                    v = (rail - up) / deep
                    sheet.put(i, j, WOOD[0] if v < 0.12 or v > 0.86 else pick(WOOD, 0.75 - v * 0.45 + (noise.at(x / 2.5, up) - 0.5) * 0.2))
            one = _on_staff(staffs, x, up - 4, 1.7, 6.2)
            if one is not None and inside > 1:
                lean = x - one.x - (up - 4) * one.lean
                edge = _on_staff(staffs, x - 0.5, up - 4, 1.7, 6.2) is None or _on_staff(staffs, x + 0.5, up - 4, 1.7, 6.2) is None
                sheet.put(i, j, WOOD[0] if edge else pick(WOOD, 0.62 if lean < -0.3 else 0.36))
            if piece.barred and ((x - mid) % 9 < 1.8 or abs(up - 26) < 1.2 or abs(up - 58) < 1.2):
                sheet.put(i, j, IRON[1 if (x - mid) % 9 > 0.9 else 2])
    for one in staffs:
        if dice.random() < 0.6:
            tx, ty = one.x + 3.4, RACK_HIGH - one.tall + dice.uniform(17, 24)
            for j in range(round((ty - 4) * 2), round((ty + 4) * 2)):
                for i in range(round((tx - 2.6) * 2), round((tx + 2.6) * 2)):
                    rim = j in (round((ty - 4) * 2), round((ty + 4) * 2) - 1) or i in (round((tx - 2.6) * 2), round((tx + 2.6) * 2) - 1)
                    sheet.put(i, j, WOOD[1] if rim else rgb("#e6dcc2"))
            sheet.dab(tx * 2, (ty + 1.4) * 2, 2.2, rgb("#7c2f35"))
    for side in (-1, 1):
        for up in (42.0, 6.0):
            sheet.dab((mid + side * (half - 4)) * 2, (RACK_HIGH - up) * 2, 5.4, BRASS[1])
            sheet.dab((mid + side * (half - 4)) * 2 - 1.4, (RACK_HIGH - up) * 2 - 1.4, 2.2, BRASS[3])
    return outlined(sheet)


# How long the light a bay throws lies, by bay, and how much wider it grows.
RACK_LIGHT = (132, 200)
LONG: dict[str, float] = {"rack_full": 168.0, "rack_kept": 146.0, "rack_robbed": 176.0, "rack_barred": 128.0}


def rack_light(name: str) -> Sheet:
    """The light a bay throws over the floor from its foot (the picture's top), its staffs' shades long in it."""
    piece, long = RACKS[name], LONG[name]
    wide, high = RACK_LIGHT
    sheet, staffs, grain = Sheet(wide, high), staffs_of(piece), Grain(piece.seed + 3)
    light: RGB = rgb("#efd7ac")
    for j in range(sheet.h):
        for i in range(sheet.w):
            y, t = (j + 0.5) / 2, (j + 0.5) / 2 / long
            if t > 1.02:
                continue
            u = ((i + 0.5) / 2 - wide / 2) / (1 + 0.45 * t)
            # The bay's own shape, laid down: straight sides and a round head.
            edge = min(33 - abs(u), (33 - math.hypot(u, max(0.0, t - 0.56) * 74)) * 1.6)
            lit = smooth(0, 1.5 + 5 * t, edge) * (1 - 0.5 * t)
            if lit <= 0:
                continue
            up = t * 74 - 2
            soft = 1 - 0.55 * t
            dark = 0.0
            if _on_staff(staffs, u + RACK_WIDE / 2, up, 1.9 + t, 5.6) or abs(up - 38) < 1.8 or (piece.barred and u % 9 < 1.8 + t):
                dark = soft
            sheet.over(i, j, light, 0.44 * stepped(lit, 10, grain.at(i, j)) * (1 - 0.85 * dark))
            if dark:
                sheet.over(i, j, rgb("#170f0b"), 0.36 * dark * lit)
    return sheet


# --- the strongroom ------------------------------------------------------------------------------

# The door is the picture's middle, so its light stays under it in a room laid mirrored (its wall is drawn from STRONG_FROM
# to STRONG_TO, short enough to clear the room's middle doorway either way).
STRONG_WIDE, STRONG_HIGH, STRONG_FROM, STRONG_TO = 240, 100, 56, 238
DOOR_AT, LEAF_AT, DOOR_HALF = 120.0, 202.0, 32.0


def strongroom() -> Sheet:
    """The round brass door, its seals torn, swung back flat on the wall; the opening is barred, and old staffs stand
    behind the bars in a sick light, two of them looking out."""
    sheet, stone, grain, noise = Sheet(STRONG_WIDE, STRONG_HIGH + FOOT_UNDER), Masonry(77, STRONG_WIDE), Grain(77), Noise(77)
    top, half, spring = broken_top(77, STRONG_WIDE, 77, 94), DOOR_HALF, 36.0
    staffs = [Staff(DOOR_AT - 21, 0.0, "orb", 46), Staff(DOOR_AT - 9, 0.02, "crook", 34), Staff(DOOR_AT + 6, -0.02, "moon", 42), Staff(DOOR_AT + 20, 0.01, "star", 52)]
    lx, ly, lr = LEAF_AT, 40.0, 33.0
    for j in range(2, sheet.h):
        for i in range(STRONG_FROM * 2 + 1, STRONG_TO * 2 - 1):
            x, up = (i + 0.5) / 2, STRONG_HIGH - (j + 0.5) / 2
            inside = arch(x - DOOR_AT, up, half, spring)
            near = max(0.0, 1 - math.hypot((x - DOOR_AT) / 1.3, up - 36) / 90)
            if inside <= -9:
                if up <= top(x):
                    sheet.put(i, j, pick(STONE, stone.at(x, STRONG_HIGH - up) * (0.5 + 0.35 * near)))
            elif inside <= 0:
                along = math.atan2(up - spring, x - DOOR_AT) * half / 9 if up > spring else up / 10
                sheet.put(i, j, pick(IRON if along % 1.0 < 0.12 else STONE, 0.1 if along % 1.0 < 0.12 or inside < -8.4 else 0.84 + inside * 0.03))
            else:
                glow = max(0.0, 1 - math.hypot((x - DOOR_AT) / half, (up - 12) / 60))
                low, high = stepped(glow**0.6, 7, grain.at(i, j)), stepped(max(0.0, glow * 1.9 - 0.7), 6, grain.at(i + 5, j))
                colour = tuple(a + (b - a) * min(1.0, low) for a, b in zip((62, 74, 28), (160, 180, 60)))
                colour = tuple(round(a + (b - a) * max(0.0, min(1.0, high))) for a, b in zip(colour, (238, 245, 176)))
                if _on_staff(staffs, x, up, 1.8, 7.0):
                    colour = (29, 36, 20)
                bar = (x - DOOR_AT + 3.5) % 10.6
                if bar < 2.4 or 0 <= up - 27 < 2.4 or 0 <= up - 55 < 2.4:
                    colour = IRON[2] if bar < 0.8 else IRON[0]
                sheet.put(i, j, colour)  # type: ignore[arg-type]
            # The leaf.
            u, v = x - lx, ly - up
            d = math.hypot(u, v)
            if d < lr + 0.6:
                lean = 0.5 - 0.45 * (u + v) / lr
                turn = math.atan2(v, u)
                spoke = abs((turn / (math.tau / 3) + 0.25) % 1 - 0.5) * d * math.tau / 3 < 2.1 and lr * 0.36 < d < lr * 0.8
                bolt = abs((turn / (math.tau / 12)) % 1 - 0.5) * d * math.tau / 12
                if d > lr - 0.4:
                    colour = OUT
                elif lr * 0.80 < d < lr * 0.94 or lr * 0.28 < d < lr * 0.38 or spoke:
                    colour = pick(BRASS, max(0.05, lean + 0.1 + (noise.at(x / 3, up / 3) - 0.5) * 0.3))
                elif abs(d - lr * 0.69) < 1.7 and bolt < 1.7:
                    colour = IRON[4] if u + v < 0 else IRON[3]
                else:
                    colour = pick(IRON, 0.36 + 0.3 * (lean - 0.5) + (noise.at(x / 4, up / 4) - 0.5) * 0.2)
                sheet.put(i, j, colour)
    for one in (staffs[0], staffs[2]):
        for side in (-1, 1):
            ex, ey = (one.x + one.tall * one.lean + side * 2.7) * 2, (STRONG_HIGH - one.tall) * 2
            sheet.dab(ex, ey, 3.9, rgb("#fdffe0"))
            sheet.dab(ex + 1, ey + 0.8, 1.7, OUT)
    for dx, dy in ((-0.55, 0.42), (0.52, -0.38)):
        ex, ey = lx + lr * dx, STRONG_HIGH - ly + lr * dy
        for j in range(round(ey * 2), round((ey + 12) * 2)):
            for i in range(round((ex - 2.6) * 2), round((ex + 2.6) * 2)):
                sheet.put(i, j, rgb("#d9cfb9") if grain.at(i, j) < 0.9 else rgb("#b0a58e"))
        sheet.dab(ex * 2, ey * 2, 8.6, rgb("#5c2230"))
        sheet.dab(ex * 2 - 1.6, ey * 2 - 1.6, 5, rgb("#93404a"))
    return outlined(sheet)


STRONG_LIGHT = (260, 330)


def strongroom_light() -> Sheet:
    """The sick light through the bars, its foot at the picture's top, along the rails old staffs were wheeled in on."""
    wide, high = STRONG_LIGHT
    sheet, grain, noise, cx = Sheet(wide, high), Grain(88), Noise(88), wide / 2
    for j in range(sheet.h):
        for i in range(sheet.w):
            x, y = (i + 0.5) / 2 - cx, (j + 0.5) / 2
            t = y / high
            # The rails end before the light does.
            if y < 250:
                if abs(x) < 19 and y % 20 < 6 and noise.at((x + 40) / 11, y / 11) > 0.28:
                    sheet.over(i, j, rgb("#211a17"), 0.55)
                off = abs(x) - 12
                if abs(off) < 2 and noise.at(x / 15 + 9, y / 15) > 0.2:
                    sheet.over(i, j, OUT, 0.75)
                    if abs(off) < 1.2:
                        sheet.over(i, j, BRASS[2] if off < -0.4 and noise.at(x, y / 4) > 0.4 else BRASS[1], 1.0)
            half = 31 + 76 * t
            bar = ((x / (half / 31) + 3.5) % 10.6) < 2.2
            lit = smooth(0, 2 + 12 * t, half - abs(x)) * max(0.0, 1 - t) ** 0.8
            if bar:
                lit *= 0.3 + 0.7 * smooth(0.1, 0.75, t)
            if lit > 0:
                sheet.over(i, j, rgb("#dcea82"), 0.42 * stepped(lit, 11, grain.at(i, j)))
    return sheet


# --- what the slab stands on ---------------------------------------------------------------------

# How many arches a picture has.
VAULTS: dict[str, int] = {"vault_one": 1, "vault_two": 2, "vault_three": 3}


def vault(name: str) -> Sheet:
    """Vaults going down into the dark from the slab's lip (the picture's top), gone before their feet."""
    count = VAULTS[name]
    sheet, stone, grain = Sheet(VAULT_WIDE * count, VAULT_DEEP), Masonry(40 + count, VAULT_WIDE * count, 10, 20), Grain(40 + count)
    for j in range(sheet.h):
        for i in range(sheet.w):
            x, down = (i + 0.5) / 2, (j + 0.5) / 2
            u = x % VAULT_WIDE - VAULT_WIDE / 2
            opening = 21 - math.hypot(u, down - 30) if down < 30 else 21 - abs(u)
            if opening > 0:
                glow = max(0.0, 1 - math.hypot(u, (down - 46) * 0.8) / 30)
                share = max(0.0, stepped(glow, 5, grain.at(i, j))) * 0.5
                colour = tuple(round(a + (b - a) * share) for a, b in zip(STONE[0], STONE[3]))
            elif opening > -4:
                colour = pick(STONE, (0.1 if opening > -1 or opening < -3.4 else 0.62) * (1 - down / 90))
            else:
                colour = pick(STONE, stone.at(x, down) * (0.86 - down / 110))
            gone = max(0.0, stepped(1 - smooth(24, VAULT_DEEP, down), 8, grain.at(i, j)))
            if gone > 0:
                sheet.put(i, j, colour, round(255 * min(1.0, gone)))  # type: ignore[arg-type]
    return sheet


# --- what lies on the floor ----------------------------------------------------------------------


def bank_light(half: float, reach: float, seed: int) -> Sheet:
    """A bank's light over the floor from the wall (the picture's top): a fan of soft rays, brightest at the steps' foot.
    `half` the bank is half as wide, and it reaches `reach`."""
    wide, high = round((half * 0.7 + reach) / 8) * 16, round(reach / 8) * 8
    sheet, grain, rays = Sheet(wide, high), Grain(seed), Noise(seed)
    white: RGB = rgb("#fff0dc")
    for j in range(sheet.h):
        for i in range(sheet.w):
            x, y = (i + 0.5) / 2 - wide / 2, (j + 0.5) / 2 + 6
            out = max(0.0, abs(x) - half * 0.7)
            far = math.hypot(out, y) / reach
            if far >= 1:
                continue
            # Its rays spread from behind it, not from one point: a hundred small lights.
            turn = math.atan2(y + half * 1.1, x)
            light = (1 - far) ** 1.25 * (0.86 + 0.2 * rays.deep(turn * 7.0, seed, 2))
            light = max(0.0, stepped(light, 14, grain.at(i, j)))
            sheet.over(i, j, PALE, 0.52 * light)
            sheet.over(i, j, white, 0.55 * max(0.0, light - 0.58))
    return sheet


def wax_runs(w: int, h: int, seed: int, runs: int) -> Sheet:
    """Wax that dripped off the rails and ran a little way over the flagstones from the picture's top: `runs` thin runs,
    each ending in a drop, no two as long, and drops that fell by themselves."""
    sheet, dice = Sheet(w, h), random.Random(f"wax {seed}")
    noise = Noise(seed)
    lines = [(w * (k + dice.uniform(0.25, 0.75)) / runs, h * dice.choice((0.2, 0.34, 0.5, 0.72)) * dice.uniform(0.8, 1.15), dice.uniform(0.7, 1.3)) for k in range(runs)]
    drops = [(dice.uniform(3, w - 3), dice.uniform(3, h - 2), dice.uniform(0.7, 1.7)) for _ in range(runs)]

    def inside(x: float, y: float) -> bool:
        for at, long, half in lines:
            bend = x - at - (noise.at(at + 3, y / 7) - 0.5) * 5
            if (0 <= y < long and abs(bend) < half * (1.5 - 0.7 * y / long)) or math.hypot(bend, (y - long) / 0.7) < half * 1.6:
                return True
        return any(math.hypot(x - cx, (y - cy) / 0.6) < r for cx, cy, r in drops)

    for j in range(sheet.h):
        for i in range(sheet.w):
            x, y = (i + 0.5) / 2, (j + 0.5) / 2
            if inside(x, y):
                sheet.put(i, j, WAX[3] if not inside(x - 0.5, y - 0.5) else WAX[1] if not inside(x + 0.5, y + 0.5) else WAX[2])
            elif inside(x - 0.6, y - 0.8):
                sheet.over(i, j, SOOT, 0.4)
    return sheet


def looks() -> Looks:
    """Every file drawn here."""
    found: Looks = {}
    for name in WALLS:
        found[FLOORS / f"{name}@2x.png"] = lambda name=name: wall(name)  # type: ignore[misc]
    found[FLOORS / "wall_glow@2x.png"] = wall_glow
    for name in BANKS:
        found[(STANDING if BANKS[name].burning > 0.0 else FLOORS) / f"{name}@2x.png"] = lambda name=name: bank(name)  # type: ignore[misc]
        if BANKS[name].burning > 0.0:
            found[STANDING / f"{name}_flames@2x.png"] = lambda name=name: bank_flames(name)  # type: ignore[misc]
    for name in VAULTS:
        found[FLOORS / f"{name}@2x.png"] = lambda name=name: vault(name)  # type: ignore[misc]
    for name in RACKS:
        found[FLOORS / f"{name}@2x.png"] = lambda name=name: rack(name)  # type: ignore[misc]
        found[FLOORS / f"{name}_light@2x.png"] = lambda name=name: rack_light(name)  # type: ignore[misc]
    found[FLOORS / "strongroom@2x.png"] = strongroom
    found[FLOORS / "strongroom_light@2x.png"] = strongroom_light
    for name, half, reach, seed in (("bank_light_great", 120.0, 430.0, 3), ("bank_light", 80.0, 330.0, 5), ("bank_light_small", 34.0, 210.0, 8)):
        found[FLOORS / f"{name}@2x.png"] = lambda half=half, reach=reach, seed=seed: bank_light(half, reach, seed)  # type: ignore[misc]
    for name, w, h, seed, runs in (("wax_runs", 56, 28, 4, 5), ("wax_runs_long", 112, 30, 9, 9), ("wax_drops", 26, 14, 12, 2)):
        found[FLOORS / f"{name}@2x.png"] = lambda w=w, h=h, seed=seed, runs=runs: wax_runs(w, h, seed, runs)  # type: ignore[misc]
    return found


def main(argv: list[str] | None = None) -> int:
    return run("crypt_wall_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
