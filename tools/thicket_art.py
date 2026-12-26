#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The jungle's thicket in every state it has (content/props/thicket; docs/milestones/third-place.md, "White noon, green
cave"): one tangle of leaves with a dark heart, drawn from one list of leaves, so what burns, is cut, comes up and closes
is plainly the same bush. At 2x detail; each picture is a strip of frames FRAME world units big, its foot at their bottom.

    python3 tools/thicket_art.py [names]    # writes every file, or those named
    python3 tools/thicket_art.py --check    # fails when a file differs from what the rules draw

No leaf reaches higher than TALL, so a body behind it is never lost, and what no longer blocks lies under LOW.
Python 3.10 and the standard library only.
"""

from __future__ import annotations

import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from shore_paint import CLEAR, RGB, ROOT, Looks, Point, Sheet, fill, leaf, rgb, run, stroke  # noqa: E402

HERE = ROOT / "content/props/thicket"
FRAME = (56, 52)
TALL, LOW = 48, 15
# The thicket's own greens, its heart first, and what the fire leaves of them.
GREEN = tuple(rgb(c) for c in ("#0b1c18", "#143428", "#20543a", "#3a7c44", "#74aa4c", "#d6e07c"))
CHAR = tuple(rgb(c) for c in ("#0f0d12", "#1d181d", "#2e2429", "#46322f", "#6e4433", "#e0592f"))
FIRE = tuple(rgb(c) for c in ("#8f2d2a", "#e0592f", "#ffa23c", "#fff3a6"))
ASH = (rgb("#4a4663"), rgb("#7a7694"))
# How grown each frame is: shoots, then closing, then thick.
CLOSING = (0.30, 0.36, 0.42, 0.48)
THICK = (0.54, 0.66, 0.78, 0.90, 1.0)

Leaf = tuple[float, float, float, float, float, int]


def _leaves(seed: int) -> list[Leaf]:
    """The grown bush, back to front: each leaf's stalk from the foot's middle, its turn, length, width and shade."""
    dice = random.Random(seed)
    found: list[Leaf] = []
    # Out of the heart to every side, the dark ones first and longest; the light falls on the upper left ones.
    for shade, count, reach, low in ((1, 13, 25, 0.1), (2, 15, 22, 0.0), (3, 13, 18, 0.05), (4, 8, 13, 0.3)):
        for i in range(count):
            a = math.pi * (1.0 + (i + dice.uniform(-0.3, 0.3)) / (count - 1)) if shade > 1 else math.pi * (0.92 + 1.16 * (i + dice.uniform(-0.3, 0.3)) / (count - 1))
            r = reach * dice.uniform(0.45, 0.8)
            x, y = math.cos(a) * r * 1.5, -34 + math.sin(a) * r * 1.35 + low * 20
            long = dice.uniform(17, 27) - shade
            found.append((x, y + dice.uniform(0, 22), a + dice.uniform(-0.6, 0.6), long, long * dice.uniform(0.24, 0.34), shade))
    # The front's hanging leaves, over its foot.
    for i in range(7):
        x = -34 + 68 * (i + dice.uniform(0.2, 0.8)) / 7
        found.append((x, -21 + dice.uniform(-6, 4), math.pi / 2 + dice.uniform(-0.9, 0.9), dice.uniform(13, 18), dice.uniform(4.4, 6.4), dice.choice((2, 3, 3))))
    return found


def _drawn_leaf(sheet: Sheet, at: Point, turn: float, long: float, wide: float, ramp: tuple[RGB, ...], shade: int) -> None:
    held = {(x, y) for x, y in fill(leaf(at, turn, long, wide)) if y < sheet.h}
    # Its own dark line, so each leaf is told from the next.
    sheet.lay({(x + i, y + j) for x, y in held for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)) if y + j < sheet.h}, ramp[0], 1.0)
    c, s = math.cos(turn), math.sin(turn)
    for x, y in held:
        side = -(x - at[0]) * s + (y - at[1]) * c
        # The half that looks down and right is a shade darker.
        away = side * (c - s) > 0
        sheet.put(x, y, ramp[max(1, shade - 1)] if away else ramp[shade])
    tip = (at[0] + c * long * 0.82, at[1] + s * long * 0.82)
    sheet.lay(stroke([at, tip], lambda t: 0.8) & held, ramp[min(5, shade + 1)], 1.0)


def bush(seed: int, grown: float, ramp: tuple[RGB, ...] = GREEN, curl: float = 1.0) -> Sheet:
    """The bush `grown` so far (0 to 1); `curl`: how much of its leaves' width the fire has left."""
    sheet = Sheet(*FRAME)
    cx, foot = sheet.w / 2, sheet.h - 3.0
    tall = 0.30 + 0.70 * grown
    # Its heart: dark all the way down, so it stands on something and is plainly shut.
    wide = 35 * (0.55 + 0.45 * grown)
    heart = {(x, y) for x in range(sheet.w) for y in range(sheet.h - 1) if ((x + 0.5 - cx) / wide) ** 2 + ((y + 0.5 - (foot - 27 * tall)) / (31 * tall)) ** 2 < 1.0 or (abs(x + 0.5 - cx) < wide * 0.92 and foot - 26 * tall < y < foot)}
    sheet.lay(heart, ramp[0], 1.0)
    dice = random.Random(seed + 77)
    for _ in range(9):
        x = cx + dice.uniform(-0.8, 0.8) * wide
        sheet.lay({p for p in stroke([(x, foot), (x + dice.uniform(-6, 6), foot - 28 * tall)], lambda t: 1.3 - 0.5 * t) if p in heart}, ramp[2 if ramp is GREEN else 3], 1.0)
    leaves = _leaves(seed)
    for n, (x, y, turn, long, broad, shade) in enumerate(leaves):
        size = 0.55 + 0.45 * grown
        if curl < 1.0 and n % 5 == 0:
            continue
        lift = 0.0 if curl == 1.0 else 0.22 * math.sin(n * 2.1)
        _drawn_leaf(sheet, (cx + x * (0.6 + 0.4 * grown), foot + y * tall), turn + lift, long * size, broad * size * curl, ramp, shade)
    if ramp is CHAR:
        for _ in range(26):
            x, y = cx + dice.gauss(0, 15), foot - 26 + dice.gauss(0, 14)
            if 0 <= x < sheet.w and 0 <= y < sheet.h and sheet.pixels[int(y) * sheet.w + int(x)] != CLEAR:
                sheet.dab(x, y, 1.0, CHAR[5])
    top = sheet.h - TALL * 2
    for i in range(top * sheet.w):
        sheet.pixels[i] = CLEAR
    return sheet


def strip(frames: list[Sheet]) -> Sheet:
    out = Sheet(FRAME[0] * len(frames), FRAME[1])
    for n, frame in enumerate(frames):
        for y in range(frame.h):
            out.pixels[y * out.w + n * frame.w : y * out.w + (n + 1) * frame.w] = frame.pixels[y * frame.w : (y + 1) * frame.w]
    return out


def _stubs(sheet: Sheet, ramp: tuple[RGB, ...], seed: int, tall: tuple[float, float], ends: RGB) -> None:
    dice = random.Random(seed)
    foot = sheet.h - 5.0
    for i in range(7):
        x, y = sheet.w / 2 - 27 + i * 9 + dice.uniform(-2, 2), foot - dice.uniform(0, 7)
        top = (x + dice.uniform(-3, 3), y - dice.uniform(*tall))
        sheet.lay(stroke([(x, y), top], lambda t: 3.0 - 0.5 * t), ramp[0], 1.0)
        sheet.lay(stroke([(x, y), top], lambda t: 1.9 - 0.4 * t), ramp[3], 1.0)
        sheet.dab(top[0], top[1], 1.7, ends)


def cut(seed: int = 0) -> Sheet:
    """Cut or washed down: its leaves lie flat, stalks to the middle, and nothing of it stands in the way."""
    sheet, dice = Sheet(*FRAME), random.Random(19 + seed)
    middle, foot = sheet.w / 2, sheet.h - 14.0
    sheet.lay(fill([(middle + 24 * math.cos(k * 0.5), foot + 7 * math.sin(k * 0.5)) for k in range(13)]), GREEN[0], 1.0)
    _stubs(sheet, GREEN, 3 + seed, (6, 10), GREEN[5])
    big = (1.0, 0.92, 0.84)[seed % 3]
    for i in range(17):
        a = math.tau * (i + dice.uniform(-0.3, 0.3)) / 17
        at = (middle + math.cos(a) * dice.uniform(0, 14), foot + math.sin(a) * dice.uniform(0, 4))
        flat = math.atan2(math.sin(a) * 0.32, math.cos(a))
        _drawn_leaf(sheet, at, flat, dice.uniform(15, 24) * big, dice.uniform(3.6, 5.2), GREEN, dice.choice((2, 2, 3)))
    return sheet


def burnt(seed: int = 0) -> Sheet:
    """Burnt down: black stalks in a bed of ash, embers in it."""
    sheet, dice = Sheet(*FRAME), random.Random(23 + seed)
    middle, foot = sheet.w / 2, sheet.h - 11.0
    for y in range(sheet.h - 26, sheet.h):
        for x in range(sheet.w):
            far = math.hypot((x + 0.5 - middle) / 42, (y + 0.5 - foot) / 10) + 0.22 * math.sin(x * 0.4) * math.sin(y * 0.9 + x * 0.13)
            if far < 0.95:
                sheet.put(x, y, CHAR[1] if far > 0.72 else (ASH[0] if dice.random() < 0.34 else CHAR[2]))
    _stubs(sheet, CHAR, 5 + seed, (7, 17), CHAR[4])
    for _ in range(15):
        sheet.dab(middle + dice.gauss(0, 16), foot + dice.uniform(-6, 5), dice.choice((0.9, 1.3)), FIRE[dice.choice((1, 1, 2))])
    for _ in range(9):
        sheet.put(middle + dice.gauss(0, 18), foot + dice.uniform(-6, 5), ASH[1])
    return sheet


def shoots(seed: int = 0) -> Sheet:
    """Coming up again: pairs of new leaves, bright, so it is seen before it closes."""
    sheet, dice = cut_bed(seed), random.Random(29 + seed)
    foot = sheet.h - 6.0
    for i in range(6):
        x, y = sheet.w / 2 - 32 + i * 12.5 + dice.uniform(-2, 2), foot - dice.uniform(0, 8)
        long = dice.uniform(11, 16)
        sheet.lay(stroke([(x, y), (x, y - 7)], lambda t: 1.4), GREEN[2], 1.0)
        for side in (-1, 1):
            _drawn_leaf(sheet, (x, y - 5), -math.pi / 2 + side * dice.uniform(0.4, 0.75), long, long * 0.27, GREEN, 4)
    return sheet


def cut_bed(seed: int = 0) -> Sheet:
    """A few of the old leaves, gone dark."""
    sheet, dice = Sheet(*FRAME), random.Random(31 + seed)
    for i in range(9):
        a = math.tau * i / 9
        _drawn_leaf(sheet, (sheet.w / 2 + math.cos(a) * 14, sheet.h - 13 + math.sin(a) * 4), math.atan2(math.sin(a) * 0.3, math.cos(a)), dice.uniform(13, 19), 4.0, GREEN, 1 + i % 2)
    return sheet


def flames() -> Sheet:
    """Eight frames of fire over the whole of it, tongues that rise and fall each on its own time and come round."""
    frames = []
    for n in range(8):
        sheet, dice = Sheet(*FRAME), random.Random(37)
        for i in range(17):
            x, y = sheet.w / 2 + dice.uniform(-34, 34), sheet.h - dice.uniform(5, 62)
            beat = math.tau * (n / 8 + dice.random())
            tall, wide = dice.uniform(18, 32) * (0.76 + 0.24 * math.sin(beat)), dice.uniform(4.2, 7.2)
            lean = 4.0 * math.sin(beat + 1.0)
            tall = min(tall, y - (sheet.h - TALL * 2) - 1)
            if tall < 5:
                continue
            for shade, share in enumerate((1.0, 0.76, 0.48, 0.22)):
                w, h = wide * share, tall * (0.35 + 0.65 * share)
                sheet.lay(fill([(x - w, y - w * 0.6), (x - w * 0.6, y + w * 0.3), (x + w * 0.6, y + w * 0.3), (x + w, y - w * 0.6), (x + w * 0.5 + lean * 0.5 * share, y - h * 0.6), (x + lean * share, y - h), (x - w * 0.6 + lean * 0.5 * share, y - h * 0.5)]), FIRE[shade], 1.0)
        frames.append(sheet)
    return strip(frames)


def rustle(seed: int) -> Sheet:
    """A blow runs out through its leaves, a ring of them turned to the light; its last frame is empty."""
    grown = bush(seed, 1.0)
    frames = []
    for near, far in ((-1.0, 0.42), (0.30, 0.78), (0.66, 1.06), (0.98, 1.3), (9.0, 9.0)):
        sheet = Sheet(*FRAME)
        for i, pixel in enumerate(grown.pixels):
            if pixel == CLEAR or pixel[:3] in GREEN[:2]:
                continue
            x, y = i % grown.w, i // grown.w
            out = math.hypot((x - grown.w / 2) / 46, (y - grown.h + 42) / 44)
            if near < out < far:
                sheet.put(x, y, GREEN[5] if pixel[:3] == GREEN[2] else rgb("#f4f1ea"), 235)
        frames.append(sheet)
    return strip(frames)


def looks() -> Looks:
    """Every file drawn here. The three bushes are as big as each other (PropLayer.others), and each burns and rustles in its own shape."""
    found: Looks = {}
    for mark, seed in (("", 3), ("_b", 7), ("_c", 12)):
        found[HERE / f"thick{mark}@2x.png"] = lambda seed=seed: strip([bush(seed, g) for g in THICK])  # type: ignore[misc]
        found[HERE / f"closing{mark}@2x.png"] = lambda seed=seed: strip([bush(seed, g) for g in CLOSING])  # type: ignore[misc]
        found[HERE / f"charred{mark}@2x.png"] = lambda seed=seed: bush(seed, 1.0, CHAR, 0.55)  # type: ignore[misc]
        found[HERE / f"rustle{mark}@2x.png"] = lambda seed=seed: rustle(seed)  # type: ignore[misc]
    for i, mark in enumerate(("", "_b", "_c")):
        for name, draw in (("burnt", burnt), ("cut", cut), ("shoots", shoots)):
            found[HERE / f"{name}{mark}@2x.png"] = lambda draw=draw, i=i: draw(i * 100)  # type: ignore[misc]
    return found | {
        HERE / "flames@2x.png": flames,
    }


def main(argv: list[str] | None = None) -> int:
    return run("thicket_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
