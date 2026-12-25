#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lies on the beach's sand (docs/milestones/third-place.md, "White noon, green cave"): dunes and wind ripples, the
wrack the sea left with its washed-up staffs, tide pools, tracks, a wreck's ribs, and one big shape a room that means
something (a giant staff's shadow, the groove of a boat dragged to the sea...), in content/rooms/shore/lying/ at 2x detail.

    python3 tools/shore_lying_art.py [names]    # writes every file, or those named
    python3 tools/shore_lying_art.py --check    # fails when a file differs from what the rules draw

A room lays them as sprites in its `Lying` node, which its floor's bake draws into the floor (content/rooms/README.md),
so they cost a frame nothing. They are part of the ground: the sand's own colours and see-through where the sand
lies over them, never the dark outline of what stands on it. A mirrored room moves a piece and never turns it over, so
each reads the same whichever side the sea is on. Python 3.10 and the standard library only.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import sprite_rules as sr  # noqa: E402
from shore_paint import CLEAR, RGB, ROOT, Looks, Noise, Point, Sheet, curved, fill, frond, leaf, rgb, run, smooth, stroke  # noqa: E402

HERE = ROOT / "content/rooms/shore/lying"
# The sand's own shades (content/grounds/sand/ground.json), and two deeper.
WHITE, PALE, GOLD, DEEP, DARK = (255, 246, 222), (250, 233, 198), (214, 178, 118), (190, 150, 92), (140, 104, 62)
# Every shade on the sand: a cool violet under the white sun.
SHADE: RGB = (62, 58, 112)
SHADED, SHADE_RIM = 0.44, 0.26
WOOD = ((94, 66, 44), (128, 92, 60), (160, 120, 80))
WEED = ((46, 74, 44), (74, 106, 52), (112, 138, 66))
BONE = ((176, 160, 134), (226, 214, 188), (255, 249, 232))
# A tide pool, from its rim in.
POOL = tuple(rgb(c) for c in ("#c4f5e6", "#7fe0d2", "#45c6c0", "#229fae", "#177f9c"))
# The jungle floor's (content/grounds/jungle_moss/ground.json), dark to light, and its roots.
MOSS = ((32, 52, 31), (47, 74, 48), (72, 110, 62), (106, 148, 78))
ROOT_WOOD = ((58, 42, 32), (92, 68, 46), (128, 98, 66))

# --- the sand's own form ------------------------------------------------------------------------


def dune(seed: int, w: int, h: int, ripple: float = 1.0) -> Sheet:
    """A low dune: its lit back and its shaded slip as light and gold over the sand, the wind's ripples on it,
    nothing left of it at the picture's rim."""
    sheet, noise, grain = Sheet(w, h), Noise(seed), random.Random(seed)
    # How high it stands at a pixel (in pixels), worked out a row at a time: the light is the slope to the lower right.
    def height(x: float, y: float) -> float:
        warp = 52.0 * noise.at(x / 230.0 + 7.0, y / 120.0)
        crest = 1.0 - abs(2.0 * noise.deep(x / 330.0, (y + 0.22 * x) / 125.0, 2) - 1.0)
        lines = math.sin((y * 0.95 + x * 0.17 + warp) * math.tau / 13.0)
        where = smooth(0.40, 0.62, noise.at(x / 210.0 + 20.0, y / 90.0 + 4.0))
        return 46.0 * crest * crest + 1.5 * ripple * where * lines

    rows = [[height(x, y) for x in range(sheet.w + 1)] for y in range(sheet.h + 1)]
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot((x + 0.5) / sheet.w * 2 - 1, (y + 0.5) / sheet.h * 2 - 1) + 0.3 * (noise.at(x / 70.0 + 40.0, y / 50.0) - 0.5)
            body = 1.0 - smooth(0.62, 0.98, far)
            if body <= 0.0:
                continue
            here = rows[y][x]
            slope = (rows[y][x + 1] - here) * 0.5 + (rows[y + 1][x] - here)
            step = math.floor(min(1.0, abs(slope) * 1.25) * body * 6.0 + grain.random()) / 6.0
            if step > 0.0:
                colour = (WHITE if step > 0.5 else PALE) if slope > 0 else (DEEP if step > 0.6 else GOLD)
                sheet.put(x, y, colour, round(215 * step))
    return sheet


# --- what the sea left --------------------------------------------------------------------------


def _weed(sheet: Sheet, dice: random.Random, x: float, y: float, long: float) -> None:
    """A strand of weed, its shade under it."""
    turn, points = dice.uniform(-0.5, 0.5), [(x, y)]
    for _ in range(int(long / 5)):
        turn += dice.uniform(-0.55, 0.55) - turn * 0.2
        points.append((points[-1][0] + 5 * math.cos(turn), points[-1][1] + 5 * math.sin(turn)))
    held = stroke(points, lambda t: 2.7 * (1 - t) + 0.9)
    sheet.lay({(i + 1, j + 2) for i, j in held}, DARK, 0.34)
    sheet.lay(held, WEED[0], 0.95)
    sheet.lay({(i, j) for i, j in stroke([(i, j - 1) for i, j in points], lambda t: 1.3 * (1 - t) + 0.5)}, WEED[dice.choice((1, 1, 2))], 0.95)


def _staff(head: str, scale_turn: float) -> Sheet:
    """A broken staff the sea washed up (the graveyard's, its colours paled), half gone in the sand."""
    drawn = sr.draw(ga.about([p for p in ga.lying(head)], (32.0, 16.0), 0.0, 0.0, scale_turn), 64, 32, outline=True)
    sheet = Sheet(64, 32)
    drift = Noise(len(head) + 9)
    for y in range(sheet.h):
        for x in range(sheet.w):
            colour = drawn.pixels[y][x]
            # The sand has crept over it here and there, more from below.
            if colour is None or drift.at(x / 17.0, y / 9.0) + 0.012 * (y - 30) > 0.72:
                continue
            r, g, b = rgb(colour)
            sheet.put(x, y, (round(r * 0.72 + 64), round(g * 0.72 + 52), round(b * 0.72 + 36)))
    shade = {(i % sheet.w + 3, i // sheet.w + 4) for i, p in enumerate(sheet.pixels) if p != CLEAR}
    out = Sheet(64, 32)
    out.lay(shade, SHADE, 0.30)
    out.paste(sheet, 0, 0)
    return out


def wrack(seed: int, heads: tuple[str, ...], down: bool = False) -> Sheet:
    """The line a spring tide left: weed, twigs and shells in clumps along a wandering way (across, or `down` a side's
    shore), and the staffs it brought back. Damp to both sides alike, so it reads the same whichever side the sea is on."""
    dice, noise = random.Random(seed), Noise(seed)
    sheet = Sheet(76, 192) if down else Sheet(256, 56)
    long, middle = (sheet.h, sheet.w / 2) if down else (sheet.w, sheet.h / 2)

    def on(along: float, off: float = 0.0) -> Point:
        across = middle + 15 * math.sin(along * 0.017 + seed) + 7 * math.sin(along * 0.047 + seed * 2) + off
        return (across, along) if down else (along, across)

    for along in range(8, long - 8):
        body = min(1.0, (along - 8) / 60, (long - 8 - along) / 60)
        for deep in range(-9, 10):
            share = 0.34 * body * (1 - abs(deep) / 10) * (0.5 + noise.at(along / 40, deep / 6))
            x, y = on(along, deep)
            sheet.over(math.floor(x), math.floor(y), DEEP, math.floor(share * 8) / 8)
    count = round(9 * long / 512)
    for i in range(count):
        at = 40 + (long - 80) * (i + dice.uniform(0.1, 0.9)) / count
        for _ in range(dice.randint(3, 8)):
            _weed(sheet, dice, *on(at + dice.gauss(0, 17), dice.gauss(0, 6)), dice.uniform(16, 44))
        for _ in range(dice.randint(1, 4)):
            (x, y), turn, twig = on(at + dice.gauss(0, 26), dice.gauss(0, 9)), dice.uniform(-0.7, 0.7), dice.uniform(7, 20)
            line = [(x, y), (x + twig * math.cos(turn), y + twig * math.sin(turn))]
            sheet.lay(stroke([(i2 + 1, j + 2) for i2, j in line], lambda t: 1.0), DARK, 0.4)
            sheet.lay(stroke(line, lambda t: 1.0), WOOD[dice.choice((0, 1, 2))], 1.0)
    for _ in range(14):
        x, y = on(dice.uniform(30, long - 30), dice.uniform(-14, 14))
        sheet.dab(x + 1, y + 1.4, 2.4, DARK, 0.35)
        sheet.dab(x, y, 2.0, BONE[dice.choice((1, 2))])
        sheet.put(x, y + 1, BONE[0])
    for i, head in enumerate(heads):
        x, y = on(long * (i + 0.5) / len(heads) + dice.uniform(-40, 40))
        sheet.paste(_staff(head, dice.uniform(-0.25, 0.25)), round(x) - 64, round(y) - 34)
    return sheet


def pool(seed: int, w: int, h: int) -> Sheet:
    """A pool the tide left, sunk in the sand: its upper left bank in shade, its lower right one in the light, clear
    water in steps with nets of light, and small stones on its bed, blue with depth, never standing out of it."""
    dice, noise, sheet = random.Random(seed), Noise(seed), Sheet(w, h)
    turns = [dice.uniform(0, math.tau) for _ in range(3)]
    small = min(sheet.w, sheet.h) / 2 - 10

    def deep(x: float, y: float) -> float:
        """Pixels in from its bank, about."""
        u, v = (x - sheet.w / 2) / (sheet.w / 2 - 10), (y - sheet.h / 2) / (sheet.h / 2 - 10)
        around = math.atan2(v, u)
        edge = 0.84 + 0.1 * math.sin(2 * around + turns[0]) + 0.06 * math.sin(3 * around + turns[1]) + 0.025 * math.sin(7 * around + turns[2])
        return (edge - math.hypot(u, v)) * small

    stones = [(dice.uniform(0.2, 0.8) * sheet.w, dice.uniform(0.2, 0.8) * sheet.h, dice.uniform(2.0, 4.6)) for _ in range(w * h // 260)]
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = deep(x + 0.5, y + 0.5)
            if far <= 0.0:
                if deep(x - 4, y - 4) > 0.0:
                    sheet.put(x, y, WHITE, 235)
                elif far > -8.0:
                    sheet.put(x, y, DEEP, round(110 * (1 + far / 8)))
                continue
            if deep(x - 3, y - 4) <= 0.0:
                sheet.put(x, y, DARK if deep(x - 1, y - 2) <= 0.0 else (96, 92, 84))
                continue
            shade = min(len(POOL) - 1, max(0, math.floor(far / 6.5 + 1.4 * (noise.deep(x / 44, y / 30, 2) - 0.5) + 0.35)))
            colour = POOL[shade]
            for i, (sx, sy, r) in enumerate(stones):
                off = math.hypot((x - sx) / 1.25, y - sy)
                if off < r and deep(sx, sy) > 9:
                    pale = POOL[max(0, shade - 1)]
                    colour = pale if (x - sx) + (y - sy) < -r * 0.3 else tuple((c * 3 + d) // 4 for c, d in zip(POOL[min(4, shade + 1)], (70, 80, 96)))  # type: ignore[assignment]
            net = min(abs(noise.at(x / 30 + 9, y / 21) - 0.5), abs(noise.at(x / 24, y / 17 + 31) - 0.5))
            if net < 0.022 and far > 5:
                colour = POOL[0] if shade > 1 else (240, 255, 248)
            sheet.put(x, y, colour)
    return sheet


# --- one big shape a room -----------------------------------------------------------------------


def staff_shade() -> Sheet:
    """The shadow of a staff as tall as a tower, thrown right across the sand: its foot, its grip's wrap, two holes
    of light where its eyes are, and its curl. It looks at whoever fights on it."""
    sheet = Sheet(432, 240)
    foot, neck = (26.0, 26.0), (600.0, 330.0)
    turn = math.atan2(neck[1] - foot[1], neck[0] - foot[0])
    c, s = math.cos(turn), math.sin(turn)

    def on(along: float, off: float) -> Point:
        return (foot[0] + along * c - off * s, foot[1] + along * s + off * c)

    long = math.dist(foot, neck)
    held = stroke([on(long * t / 24, 9 * math.sin(t * math.pi / 12) * (1 - t / 24)) for t in range(25)], lambda t: 13 + 9 * t)
    # The wrap's turns stand out of the shaft.
    for i in range(5):
        held |= stroke([on(long * 0.40 + i * 17, -25), on(long * 0.40 + i * 17 + 7, 25)], lambda t: 5.5)
    # The curl: a spiral on from the neck, drawing in.
    spiral = []
    for i in range(64):
        t = i / 63
        r = 91 * (1 - t) ** 0.75 + 15
        a = turn + math.pi / 2 - t * 5.1 * math.pi / 2 * 1.35
        spiral.append((on(long, -104)[0] + math.cos(a) * r, on(long, -104)[1] + math.sin(a) * r))
    held |= stroke(spiral, lambda t: 21 - 8 * t)
    held = {(x, y) for x, y in held if 0 <= x < sheet.w and 0 <= y < sheet.h}
    # Its eyes: round holes, each with its pupil.
    for side in (-1, 1):
        ex, ey = on(long * 0.70, side * 25)
        held |= {(x, y) for x in range(int(ex) - 26, int(ex) + 27) for y in range(int(ey) - 26, int(ey) + 27) if math.hypot(x - ex, y - ey) < 25}
        held -= {(x, y) for x in range(int(ex) - 26, int(ex) + 27) for y in range(int(ey) - 26, int(ey) + 27) if 9 < math.hypot(x - ex - 4, y - ey - 3) and math.hypot(x - ex, y - ey) < 19}
    sheet.lay(held, SHADE, SHADED, SHADE_RIM)
    return sheet


def hat_shade() -> Sheet:
    """The shadow of a wizard's hat far too big for any wizard: its brim, its band, its tip bent over."""
    sheet = Sheet(336, 200)
    brim = [(330 + 300 * math.cos(math.tau * i / 48), 262 + 82 * math.sin(math.tau * i / 48) + 12 * math.sin(math.tau * i / 16)) for i in range(48)]
    cone = [(168, 258), (206, 176), (236, 96), (276, 44), (338, 20), (420, 26), (486, 62), (520, 108), (500, 122), (458, 92), (418, 82), (408, 108), (440, 178), (486, 262)]
    held = fill(brim) | fill(curved(cone))
    # Light through the band, and a star's hole.
    held -= stroke([(184, 236), (250, 254), (330, 260), (410, 254), (472, 236)], lambda t: 4.5)
    star = [(338 + (26 if i % 2 == 0 else 10) * math.sin(math.tau * i / 10), 156 - (26 if i % 2 == 0 else 10) * math.cos(math.tau * i / 10)) for i in range(10)]
    held -= fill(star)
    sheet.lay({(x, y) for x, y in held if 0 <= x < sheet.w and 0 <= y < sheet.h}, SHADE, SHADED, SHADE_RIM)
    return sheet


def leaf_shade() -> Sheet:
    """Where the first trees shade the sand: one leaf's shadow as long as a room is high, cut deep between its ribs."""
    sheet = Sheet(400, 176)
    held: set[tuple[int, int]] = set()
    for y in range(sheet.h):
        for x in range(sheet.w):
            t = (x - 90) / (sheet.w - 110)
            off = (y + 0.5 - sheet.h / 2 - 16 * math.sin(t * 3)) / (sheet.h / 2 - 20)
            far = abs(off)
            if -0.09 < t < 1:
                # Its two lobes reach back past the stalk.
                half = (max(0.0, math.sin(math.pi * min(1.0, (t + 0.09) / 1.09) ** 0.62))) ** 0.75
                if far < half and not (t < 0.06 and far < 0.12 + (0.06 - t) * 1.5):
                    # The cuts run in from its edge between the ribs, wider toward the edge, rounded within.
                    rib = (t - 0.20 * far / 1.0 + (0.045 if off > 0 else 0.0)) * 6.4
                    apart = abs(rib - math.floor(rib) - 0.5)
                    depth = far / max(half, 0.01)
                    if not (depth > 0.5 and apart < 0.05 + 0.30 * (depth - 0.5) and 0.05 < t < 0.93) and not (0.17 < depth < 0.34 and apart < 0.10 and 0.12 < t < 0.8):
                        held.add((x, y))
    middle = lambda t: sheet.h / 2 + 16 * math.sin(t * 3)  # noqa: E731
    held -= stroke([(100 + (sheet.w - 170) * k / 12, middle((10 + (sheet.w - 170) * k / 12) / (sheet.w - 110))) for k in range(13)], lambda t: 2.6 * (1 - t) + 0.8)
    held |= stroke([(14, sheet.h / 2 + 34), (44, sheet.h / 2 + 10), (78, sheet.h / 2 + 1), (104, middle(0.02))], lambda t: 5.0)
    sheet.lay(held, SHADE, SHADED, SHADE_RIM)
    return sheet


def _trench(sheet: Sheet, points: list[Point], half: float, fade: float = 0.12) -> None:
    """A groove pressed into the sand: its bank toward the light in shade, the far one lit, sand heaped beside it."""
    long = len(points) - 1
    nearest: dict[tuple[int, int], tuple[float, float, float]] = {}
    for k in range(long):
        a, b = points[k], points[k + 1]
        for step in range(max(1, math.ceil(math.dist(a, b)))):
            t = step / max(1, math.ceil(math.dist(a, b)))
            x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            reach = half + 5
            for j in range(math.floor(y - reach), math.ceil(y + reach) + 1):
                for i in range(math.floor(x - reach), math.ceil(x + reach) + 1):
                    off = math.hypot(i + 0.5 - x, j + 0.5 - y)
                    if off <= reach and off < nearest.get((i, j), (99.0, 0.0, 0.0))[0]:
                        nearest[(i, j)] = (off, (i + 0.5 - x) + (j + 0.5 - y), (k + t) / long)
    for (i, j), (off, lit, t) in nearest.items():
        body = min(1.0, t / fade, (1 - t) / fade)
        if off > half:
            if lit > 0:
                sheet.over(i, j, WHITE, 0.8 * body * (1 - (off - half) / 5))
            else:
                sheet.over(i, j, PALE, 0.5 * body * (1 - (off - half) / 5))
        elif lit < -half * 0.35:
            sheet.over(i, j, DARK, 0.62 * body)
        else:
            sheet.over(i, j, PALE if lit > half * 0.9 else DEEP, 0.55 * body)


def keel() -> Sheet:
    """The groove of a boat somebody dragged down to the sea alone: its keel's deep line, its bilge's two shallow ones,
    and between them the round prints of the staff that pulled."""
    sheet, dice = Sheet(384, 96), random.Random(8)
    way = lambda x, off: (x, 96 + off + 16 * math.sin(x * 0.0082 + 0.5) + 4 * math.sin(x * 0.031))  # noqa: E731
    _trench(sheet, [way(16 + i * 16, 0) for i in range(47)], 7.5)
    for off in (-44, 46):
        _trench(sheet, [way(60 + i * 16, off + 3 * math.sin(i * 0.9)) for i in range(41)], 3.6)
    for i in range(21):
        x, y = way(60 + i * 32 + dice.uniform(-3, 3), 23 if i % 2 else -21)
        _dent(sheet, x, y, 6.0, 4.4)
    return sheet


def spiral() -> Sheet:
    """A spiral a staff hopped into the sand while it waited, round and round, out from the middle."""
    sheet = Sheet(272, 208)
    points = []
    for i in range(190):
        t = i / 189
        a = t * math.tau * 3.1 - 0.6
        r = 58 + 138 * t
        points.append((sheet.w / 2 + math.cos(a) * r * 1.3, sheet.h / 2 + math.sin(a) * r))
    _trench(sheet, points, 4.6, 0.05)
    x, y = points[-1]
    for i in range(3):
        _dent(sheet, x + 14 + i * 1.5, y + 16 + i * 16, 5.4, 4.0)
    return sheet


def bones() -> Sheet:
    """What the lair's staff once caught: a fish as long as the room is wide, its bones flat in the sand."""
    sheet, noise = Sheet(400, 152), Noise(17)
    spine = [(150 + i * 20, 152 + 12 * math.sin(i * 0.22 + 0.4)) for i in range(27)]
    held = stroke(spine, lambda t: 6.5 - 3.0 * t)
    for i in range(2, 23):
        x, y = spine[i]
        tall = 108 * math.sin(math.pi * (0.16 + 0.80 * (i - 2) / 21)) ** 0.8
        for side in (-1, 1):
            held |= stroke([(x, y), (x + 14, y + side * tall * 0.55), (x + 38, y + side * tall)], lambda t: 4.4 - 2.6 * t)
    tail = spine[-1]
    for side in (-1, 1):
        held |= stroke([tail, (tail[0] + 44, tail[1] + side * 34), (tail[0] + 84, tail[1] + side * 86)], lambda t: 5.0 - 3.0 * t)
        held |= stroke([tail, (tail[0] + 50, tail[1] + side * 18), (tail[0] + 92, tail[1] + side * 42)], lambda t: 3.6 - 2.2 * t)
    skull = fill([(150, 104), (112, 96), (62, 116), (20, 152), (10, 172), (44, 176), (24, 190), (72, 204), (122, 204), (152, 194), (168, 152)])
    eye = {(x, y) for x in range(70, 130) for y in range(110, 170) if math.hypot(x - 100, y - 138) < 17}
    gill = stroke([(146, 112), (132, 152), (144, 190)], lambda t: 2.6)
    held = (held | skull) - eye - gill
    # Sunk: the sand's bank in shade on their upper left, drifts over them.
    bare = {(x, y) for x, y in held if noise.deep(x / 46, y / 34, 2) < 0.66}
    for x, y in {(x + i, y + j) for x, y in bare for i, j in ((-2, -2), (2, 3))} - bare:
        sheet.over(x, y, DARK if (x + 2, y + 2) in bare else WHITE, 0.5)
    for x, y in bare:
        lit = (x + 2, y + 2) not in bare
        dark = (x - 2, y - 2) not in bare
        sheet.put(x, y, BONE[0] if dark else (BONE[2] if lit else BONE[1]), 240)
    return sheet


def tallies() -> Sheet:
    """How long it has waited: marks scratched round and round where it lies, four and one across, ring after ring."""
    sheet, dice = Sheet(344, 240), random.Random(44)
    for ring, (r, count) in enumerate(((146, 11), (184, 15), (220, 9))):
        for i in range(count):
            a = math.tau * (i + 0.4 * ring) / (count if ring < 2 else 20) + dice.uniform(-0.02, 0.02)
            x, y = sheet.w / 2 + math.cos(a) * r * 1.4, sheet.h / 2 + math.sin(a) * r * 0.96
            strokes = 5 if ring < 2 or i < count - 1 else 3
            for k in range(strokes):
                if k < 4:
                    line = [(x - 14 + k * 9, y - 12 + dice.uniform(-2, 2)), (x - 15 + k * 9 + dice.uniform(-2, 2), y + 12 + dice.uniform(-2, 2))]
                else:
                    line = [(x - 22, y + 7), (x + 20, y - 7)]
                held = stroke(line, lambda t: 1.9)
                sheet.lay({(i2 + 1, j + 1) for i2, j in held}, WHITE, 0.85)
                sheet.lay(held, DARK, 0.78)
    return sheet


# --- small things -------------------------------------------------------------------------------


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
                    sheet.put(x, y + j, ROOT_WOOD[2 if j < -half * 0.3 else (0 if j > half * 0.4 else 1)], 245)
                elif 0 < j <= half + 2:
                    sheet.put(x, y + j, DARK, 110)
            if step == int(long * 0.45) and wide > 2:
                run(x, y, turn - 0.8, long * 0.45, wide * 0.55)

    run(8, 14 + dice.uniform(0, 12), 0.55, 116, 4.4)
    return sheet


def looks() -> Looks:
    """Every file drawn here."""
    return {
        HERE / "dune@2x.png": lambda: dune(1, 320, 128),
        HERE / "dune_b@2x.png": lambda: dune(2, 288, 112),
        HERE / "dune_c@2x.png": lambda: dune(5, 208, 96, 1.6),
        HERE / "wrack@2x.png": lambda: wrack(1, ("crook", "ring")),
        HERE / "wrack_b@2x.png": lambda: wrack(4, ("claw",)),
        HERE / "wrack_down@2x.png": lambda: wrack(2, ("ring",), True),
        HERE / "wrack_down_b@2x.png": lambda: wrack(6, ("claw",), True),
        HERE / "pool@2x.png": lambda: pool(3, 144, 84),
        HERE / "pool_b@2x.png": lambda: pool(5, 72, 44),
        HERE / "pool_c@2x.png": lambda: pool(8, 40, 26),
        HERE / "staff_shade@2x.png": staff_shade,
        HERE / "hat_shade@2x.png": hat_shade,
        HERE / "leaf_shade@2x.png": leaf_shade,
        HERE / "keel@2x.png": keel,
        HERE / "spiral@2x.png": spiral,
        HERE / "bones@2x.png": bones,
        HERE / "tallies@2x.png": tallies,
        HERE / "hops@2x.png": hops,
        HERE / "crab@2x.png": crab,
        HERE / "ribs@2x.png": ribs,
        HERE / "crate@2x.png": crate,
        HERE / "tuft@2x.png": lambda: tuft(1, 36),
        HERE / "tuft_b@2x.png": lambda: tuft(2, 28),
        HERE / "tuft_c@2x.png": lambda: tuft(3, 20),
        HERE / "root@2x.png": lambda: root(1),
        HERE / "root_b@2x.png": lambda: root(4),
    }


def main(argv: list[str] | None = None) -> int:
    return run("shore_lying_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
