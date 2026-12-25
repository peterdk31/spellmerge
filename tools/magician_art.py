#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Magician's art, drawn at 2x detail from its own shapes (docs/milestones/magician.md, "His
look"; the owner on the pictures, 2026-12-24: "Yes, exactly like this").

He is a black wand with white ends and a thin gold ring at each; his face is the game's own
(gameplay/actor/face.gd). Two white gloves with nobody in them do the acting, five shapes each for
left and right, side by side in one strip (`gloves@2x.png`, `GLOVES` names its frames). His hat is
black with a gold band, brim down (`hat`) or mouth up (`hat_up`). A gold star and a rabbit go under
it. The knots of his scarf are bows, one a silk (`knots`, `SILKS`). For the card trick his hat
stands on a small table (`table`) and what may come out is painted on a board (`board`). His stage is posts, a back cloth, swags and boards with brass footlights (`stage`), and one half of its
curtain in CURTAIN frames from closed to tied back with its cord (`curtain`; the other is it mirrored).

Drawn by tools/sprite_rules.py, as tools/folk_art.py draws the folk; the stage and its cloth per pixel.

    tools/magician_art.py           # writes every file
    tools/magician_art.py --check   # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
OUT = ROOT / "art/magician"

# His own blacks: the wand's lacquer, the hat's silk (its light edge brighter, so it reads on stone),
# and the curtain's dark reds.
LACQUER = ("#14121f", "#2b2840", "#4a4663")
SILK = ("#14121f", "#2b2840", "#7a7694")
CLOTH = ("#2a0f1a", "#4a1826", "#722634", "#9c3b40")

# The scarf's silks along it, and a knot's frame.
SILKS = ("Spark", "Void", "Ice", "Bone")
KNOT_W, KNOT_H = 14, 11

GLOVE = 18
WAND_W, WAND_H = 14, 54
HAT_W, HAT_H = 26, 22
# The stage's picture in art pixels; its cloth hangs from TOP to FLOOR, its boards end at EDGE.
STAGE_W, STAGE_H = 416, 236
TOP, FLOOR, EDGE = 26, 148, 204
# One half of the curtain: its box in art pixels, its left edge at SIDE in the stage's picture.
SIDE = 20
HALF_W = STAGE_W // 2 - SIDE
GATHERED = 76
CURTAIN = 12
# The card trick's board with its easel in art pixels, and one of its six pictures.
CELL_W, CELL_H = 24, 28
BOARD_W, BOARD_H = CELL_W * 3 + 12, 94


def _own(colours: tuple[str, ...]) -> dict:
    """A material of his own (sprite_rules' parts take one by name)."""
    name = {LACQUER: "Lacquer", SILK: "Silk"}[colours]
    PALETTE.setdefault(name, colours)
    return dict(material=name)


BLACK = _own(LACQUER)
HAT = _own(SILK)
WHITE = dict(material="Bone")


def wand() -> list[Part]:
    x, r, top, foot = 7.0, 2.9, 2.5, 51.5
    return [
        rod((x, top + 6), (x, foot - 6), r, **BLACK),
        rod((x - 1.5, top + 11), (x - 1.5, foot - 11), 0.3, colour=PALETTE["Stone"][2], seam=False),
        box(x - r - 0.5, top, x + r + 0.5, top + 9, bevel=0.9, corner=1.4, **WHITE),
        box(x - r - 0.5, foot - 9, x + r + 0.5, foot, bevel=0.9, corner=1.4, **WHITE),
        box(x - r - 0.7, top + 8.6, x + r + 0.7, top + 10, bevel=0.3, material="Spark"),
        box(x - r - 0.7, foot - 10, x + r + 0.7, foot - 8.6, bevel=0.3, material="Spark"),
    ]


class Glove:
    """One glove's parts, `side` 1 the one on our right, -1 on our left (its thumb toward the wand)."""

    def __init__(self, side: int) -> None:
        self.side = side

    def x(self, x: float) -> float:
        return GLOVE / 2 + self.side * x

    def finger(self, a: tuple[float, float], b: tuple[float, float], r: float = 1.35) -> Part:
        return rod((self.x(a[0]), a[1]), (self.x(b[0]), b[1]), r, r * 0.95, **WHITE)

    def palm(self, x: float, y: float, w: float, h: float) -> Part:
        return ball((self.x(x), y), w, h, **WHITE)

    def cuff(self, x: float, y: float, turn: float = 0.0, half: float = 2.6) -> Part:
        dx, dy = math.cos(turn) * half, math.sin(turn) * half
        return rod((self.x(x - dx), y - dy), (self.x(x + dx), y + dy), 1.35, **WHITE)

    def stitch(self, x: float) -> Part:
        return rod((self.x(x), 7.2), (self.x(x), 9.6), 0.28, colour=PALETTE["Bone"][0], seam=False)

    def rest(self) -> list[Part]:
        """Hanging, easy: the cuff above, the fingers curled down."""
        f = self.finger
        return [f((-2.6, 8.4), (-4.6, 11.4), 1.2), f((2.3, 10), (2.9, 14)), f((0, 10.4), (0.2, 14.8)), f((-2.2, 10), (-2.3, 13.8)),
                self.palm(0, 8.4, 3.7, 3.5), self.stitch(-1.2), self.stitch(0.9), self.cuff(0, 4.4)]

    def wave(self) -> list[Part]:
        """Open and up."""
        f = self.finger
        return [f((-2.8, 9.6), (-6.2, 7.6), 1.25), f((-2, 7), (-3.6, 2.6)), f((0, 6.6), (0.2, 1.9)), f((2, 7), (4.2, 3)),
                self.palm(0, 9, 3.8, 3.6), self.cuff(0, 13.6)]

    def grip(self) -> list[Part]:
        """Closed round something: three knuckles toward the wand."""
        f = self.finger
        return [self.palm(0.4, 9, 3.7, 3.7), f((0.8, 6.6), (-3.4, 6.4)), f((0.8, 9), (-3.9, 9)), f((0.8, 11.4), (-3.4, 11.5), 1.3),
                self.cuff(4.6, 9.2, math.pi / 2, 2.4)]

    def show(self) -> list[Part]:
        """The palm up, offered to the side."""
        f = self.finger
        return [f((-1, 8.2), (-2.2, 4.6), 1.2), f((2, 8.4), (6.6, 6.6)), f((2, 9.6), (7.4, 8.9)), f((2, 10.8), (6.8, 11.2)),
                self.palm(0, 9.8, 3.7, 3.3), self.cuff(-4.4, 10.8, math.pi / 2 + 0.25, 2.3)]

    def point(self) -> list[Part]:
        f = self.finger
        return [f((-1.2, 7.4), (-2.4, 4.4), 1.2), self.palm(0, 9.4, 3.6, 3.5), f((1.6, 8.2), (7.4, 8.2), 1.3), f((2.4, 10.2), (-0.6, 10.4), 1.25),
                f((2.2, 12), (-0.4, 12.2), 1.2), self.cuff(-4.4, 9.8, math.pi / 2, 2.3)]


# The strip's frames: each shape on our left, then on our right (the view's `Pose`).
GLOVES = ("rest", "wave", "grip", "show", "point")


def gloves() -> Canvas:
    return sr.strip([getattr(Glove(side), pose)() for pose in GLOVES for side in (-1, 1)], GLOVE, GLOVE)


def hat() -> list[Part]:
    return [
        ball((13, 18), 11.2, 2.8, lean=0.7, **HAT),
        poly([(6.6, 2.6), (19.4, 2.6), (18.4, 17.6), (7.6, 17.6)], bevel=1.2, **HAT),
        poly([(7.4, 13.4), (18.6, 13.4), (18.4, 17), (7.6, 17)], bevel=0.5, material="Spark"),
    ]


def hat_up() -> list[Part]:
    return [
        poly([(7.6, 6), (18.4, 6), (19.2, 19.6), (6.8, 19.6)], bevel=1.2, **HAT),
        poly([(7.6, 6.4), (18.4, 6.4), (18.7, 10.4), (7.3, 10.4)], bevel=0.5, material="Spark"),
        ball((13, 5), 11.2, 3.3, lean=0.7, **HAT),
        ball((13, 5), 8, 1.9, colour=OUTLINE),
    ]


def rabbit() -> list[Part]:
    return [
        rod((5, 8), (3.8, 2.4), 1.35, 1.2, **WHITE), rod((9, 8), (10.4, 2.6), 1.35, 1.2, **WHITE), ball((7, 10.4), 4.1, 3.7, **WHITE),
        ball((5.3, 10), 0.7, 0.9, colour=OUTLINE, seam=False), ball((8.7, 10), 0.7, 0.9, colour=OUTLINE, seam=False),
        ball((7, 11.8), 0.7, 0.5, colour=PALETTE["Skin"][1], seam=False),
    ]


def knot(colour: str) -> list[Part]:
    """A knot of the scarf: a bow, its two ends out to the sides."""
    own = dict(material=colour)
    return [
        poly([(7, 5.2), (1.2, 1.4), (2.4, 5.4), (0.9, 9.4)], bevel=0.8, **own),
        poly([(7, 5.2), (12.8, 1.4), (11.6, 5.4), (13.1, 9.4)], bevel=0.8, **own),
        ball((7, 5.3), 2.7, 2.6, **own),
    ]


def knots() -> Canvas:
    return sr.strip([knot(colour) for colour in SILKS], KNOT_W, KNOT_H)


def star() -> list[Part]:
    points = [(7 + math.sin(i * math.pi / 5) * (5.6 if i % 2 == 0 else 2.5), 7.2 - math.cos(i * math.pi / 5) * (5.6 if i % 2 == 0 else 2.5)) for i in range(10)]
    return [poly(points, bevel=1.1, material="Spark")]


def table() -> list[Part]:
    """The small round table his hat stands on in the card trick, a white cloth over it with a scalloped edge."""
    lip = [(1.4 + 22.2 * i / 10, 14.2 if i % 2 else 10.8) for i in range(11)]
    return [
        rod((12.5, 11), (12.5, 20), 1.7, 1.9), box(5.2, 19, 19.8, 21.6, corner=0.6),
        poly([(0.9, 4), (24.1, 4), *reversed(lip)], bevel=0.8, **WHITE),
        ball((12.5, 4.2), 12, 3.4, lean=0.7, **WHITE),
    ]


# --- The stage, per pixel -----------------------------------------------------------------------


def _rect(on: Canvas, x0: int, y0: int, x1: int, y1: int, colour: str) -> None:
    for y in range(max(y0, 0), min(y1, on.height - 1) + 1):
        for x in range(max(x0, 0), min(x1, on.width - 1) + 1):
            on.pixels[y][x] = colour


def _line(on: Canvas, x0: int, y0: int, x1: int, y1: int, colour: str) -> None:
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        x, y = round(x0 + (x1 - x0) * i / steps), round(y0 + (y1 - y0) * i / steps)
        if 0 <= x < on.width and 0 <= y < on.height:
            on.pixels[y][x] = colour


def _disc(on: Canvas, cx: float, cy: float, r: float, colour_at: Callable[[float, float], str]) -> None:
    for y in range(math.floor(cy - r), math.ceil(cy + r) + 1):
        for x in range(math.floor(cx - r), math.ceil(cx + r) + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and 0 <= x < on.width and 0 <= y < on.height:
                on.pixels[y][x] = colour_at((x - cx) / r, (y - cy) / r)


def _fold(wave: float, dark: int = 0) -> str:
    return CLOTH[max(0, (1 if wave < -0.35 else 2 if wave < 0.72 else 3) - dark)]


def stage() -> Canvas:
    on = Canvas(STAGE_W, STAGE_H)
    wood, brass = PALETTE["Wood"], PALETTE["Spark"]
    # The back cloth, in the shade, with a few tarnished stars.
    for x in range(28, STAGE_W - 28):
        for y in range(TOP, FLOOR):
            on.pixels[y][x] = _fold(math.sin((x - 28) / 26 * math.tau), 2 if (y - TOP) / (FLOOR - TOP) > 0.88 else 1)
    for sx, sy in ((118, 62), (150, 96), (208, 50), (262, 92), (300, 60), (182, 116), (236, 122)):
        for d in range(-2, 3):
            on.pixels[sy][sx + d] = on.pixels[sy + d][sx] = brass[0]
    # The posts, a brass knob on each.
    for x in (12, STAGE_W - 24):
        _rect(on, x, 10, x + 11, FLOOR + 4, OUTLINE)
        _rect(on, x + 1, 11, x + 10, FLOOR + 3, wood[1])
        _rect(on, x + 1, 11, x + 3, FLOOR + 3, wood[2])
        _rect(on, x + 8, 11, x + 10, FLOOR + 3, wood[0])
        _disc(on, x + 5.5, 8.5, 8.8, lambda u, v: OUTLINE)
        _disc(on, x + 5.5, 8.5, 7.6, lambda u, v: brass[2] if (u + 0.35) ** 2 + (v + 0.35) ** 2 < 0.16 else brass[0] if u + v > 0.85 else brass[1])
    # The boards, seen from above, then their front.
    dice = random.Random(7)
    _rect(on, 0, FLOOR - 1, STAGE_W - 1, STAGE_H - 1, OUTLINE)
    for row, y in enumerate(range(FLOOR, EDGE, 11)):
        end = min(EDGE, y + 10)
        _rect(on, 1, y, STAGE_W - 2, end - 1, wood[1])
        _line(on, 1, y, STAGE_W - 2, y, wood[2])
        _line(on, 1, end, STAGE_W - 2, end, wood[0])
        for joint in range(5):
            x = (row * 67 + joint * 96 + 20) % STAGE_W
            _line(on, x, y, x, end, wood[0])
        for _ in range(9):
            x = dice.randrange(4, STAGE_W - 30)
            _line(on, x, y + dice.randrange(3, 8), x + dice.randrange(8, 24), y + 5, wood[0])
    _rect(on, 0, EDGE, STAGE_W - 1, STAGE_H - 1, OUTLINE)
    for x in range(1, STAGE_W - 1, 26):
        end = min(STAGE_W - 2, x + 24)
        _rect(on, x, EDGE + 2, end, STAGE_H - 2, wood[0])
        _line(on, x, EDGE + 2, end, EDGE + 2, wood[1])
        _line(on, x, EDGE + 2, x, STAGE_H - 2, wood[1])
    # The footlights: brass shells.
    for x in range(40, STAGE_W - 20, 48):
        _disc(on, x, EDGE + 1, 8.4, lambda u, v: OUTLINE)
        _disc(on, x, EDGE + 1, 7.3, lambda u, v: brass[1] if abs(v) < 0.08 else brass[2] if v < 0 else brass[0])
    return on


def _card(on: Canvas, x: int, y: int, gem: str) -> None:
    """A card of the board's, its corner at (x, y): bone paper with a gem of its colour."""
    paper, shades = PALETTE["Bone"], PALETTE[gem]
    _rect(on, x, y, x + 10, y + 14, paper[1])
    _line(on, x, y, x + 10, y, paper[2])
    _line(on, x, y, x, y + 14, paper[2])
    _line(on, x + 10, y + 1, x + 10, y + 14, paper[0])
    _line(on, x + 1, y + 14, x + 10, y + 14, paper[0])
    for dy, half in enumerate((1, 2, 3, 3, 2, 1)):
        for dx in range(-half, half + 1):
            on.pixels[y + 5 + dy][x + 5 + dx] = shades[2 if dx + dy < 1 else 0 if dx + dy > 5 else 1]


def board() -> Canvas:
    """The card trick's board on its easel: what may come out of the hat, six pictures alike in size
    (`TrickLook.Way`'s order): the rabbit, a card, another; a rarer one, two of one, one a level up."""
    on = Canvas(BOARD_W, BOARD_H)
    wood, brass, slate, paper = PALETTE["Wood"], PALETTE["Spark"], LACQUER, PALETTE["Bone"]
    for x, out in ((14, -8), (BOARD_W - 18, 8)):
        for y in range(66, BOARD_H):
            at = x + round(out * (y - 66) / (BOARD_H - 66))
            edge = y == BOARD_H - 1
            for dx in range(6):
                on.pixels[y][at + dx] = OUTLINE if edge or dx in (0, 5) else wood[(2, 1, 1, 0)[dx - 1]]
    high = CELL_H * 2 + 13
    _rect(on, 0, 0, BOARD_W - 1, high, OUTLINE)
    _rect(on, 1, 1, BOARD_W - 2, high - 1, wood[1])
    _line(on, 1, 1, BOARD_W - 2, 1, wood[2])
    _line(on, 1, 1, 1, high - 1, wood[2])
    _line(on, 2, high - 1, BOARD_W - 2, high - 1, wood[0])
    _line(on, BOARD_W - 2, 2, BOARD_W - 2, high - 1, wood[0])
    _rect(on, 4, 4, BOARD_W - 5, high - 4, OUTLINE)
    _rect(on, 5, 5, BOARD_W - 6, high - 5, slate[0])
    for x in (5 + CELL_W, 6 + CELL_W * 2):
        _line(on, x, 7, x, high - 7, slate[2])
    _line(on, 7, 6 + CELL_H, BOARD_W - 8, 6 + CELL_H, slate[2])
    left, middle, right = 5, 6 + CELL_W, 7 + CELL_W * 2
    low = 7 + CELL_H
    # The rabbit.
    for ear in (left + 7, left + 14):
        _rect(on, ear, 9, ear + 2, 18, paper[1])
        _line(on, ear, 9, ear, 18, paper[2])
    _disc(on, left + 12, 22, 6.4, lambda u, v: paper[2] if u + v < -0.55 else paper[0] if u + v > 0.9 else paper[1])
    for eye in (left + 9, left + 14):
        _rect(on, eye, 21, eye + 1, 22, OUTLINE)
    _rect(on, left + 11, 25, left + 12, 25, PALETTE["Skin"][1])
    _card(on, middle + 6, 11, "Ice")
    _card(on, right + 6, 11, "Void")
    # A rarer card, a gold arrow up beside it.
    _card(on, left + 2, low + 7, "Spark")
    for step in range(4):
        _line(on, left + 18 - step, low + 8 + step, left + 18 + step, low + 8 + step, brass[2])
    _rect(on, left + 17, low + 12, left + 19, low + 20, brass[1])
    # The card and its copy, and the card with the two dots of a level up.
    _card(on, middle + 2, low + 4, "Ice")
    _rect(on, middle + 9, low + 8, middle + 21, low + 24, slate[0])
    _card(on, middle + 10, low + 9, "Ice")
    _card(on, right + 6, low + 9, "Ice")
    for dot in (right + 7, right + 13):
        _rect(on, dot, low + 4, dot + 2, low + 6, brass[1])
        on.pixels[low + 4][dot] = brass[2]
    return on


def swags() -> Canvas:
    """The valance over the stage and its curtain: six swags with a gold hem, under the beam."""
    on = Canvas(STAGE_W, 48)
    wood, brass = PALETTE["Wood"], PALETTE["Spark"]
    wide = (STAGE_W - 48) / 6
    for swag in range(6):
        left = 24 + swag * wide
        for x in range(int(left), int(left + wide)):
            u = (x - left) / wide
            deep = 16 + 20 * math.sin(max(u, 0.0) * math.pi)
            for y in range(12, int(12 + deep)):
                on.pixels[y][x] = _fold(math.sin((y - 12) / deep * 9 + abs(u - 0.5) * 3) + 0.1)
            for down, colour in enumerate((OUTLINE, brass[2], brass[1], brass[0], OUTLINE)):
                if int(12 + deep) + down < on.height:
                    on.pixels[int(12 + deep) + down][x] = colour
    _rect(on, 20, 8, STAGE_W - 21, 14, OUTLINE)
    _rect(on, 21, 9, STAGE_W - 22, 13, wood[1])
    _line(on, 21, 9, STAGE_W - 22, 9, wood[2])
    _line(on, 21, 13, STAGE_W - 22, 13, wood[0])
    return on


def curtain() -> Canvas:
    """The curtain's left half from closed (frame 0) to tied back: its folds gather as it draws aside, its
    waist narrows and the gold cord closes round it."""
    high = FLOOR + 2 - TOP
    out = Canvas(HALF_W * CURTAIN, high)
    brass = PALETTE["Spark"]
    for frame in range(CURTAIN):
        open_ = frame / (CURTAIN - 1)
        wide = HALF_W + (GATHERED - HALF_W) * open_
        one = Canvas(HALF_W, high)
        for y in range(high):
            v = y / (FLOOR - TOP)
            waist = wide * (1 - math.exp(-(((v - 0.62) / 0.2) ** 2)) * 0.52 * open_)
            for x in range(int(waist)):
                wave = math.sin(x / waist * math.tau * (4.0 - open_) - 0.6)
                one.pixels[y][x] = OUTLINE if x in (0, int(waist) - 1) else _fold(wave)
        # The cord closes over the last third of the way.
        tied = max(0.0, open_ * 3 - 2)
        if tied > 0:
            y, end = int(0.62 * (FLOOR - TOP)), int(wide * 0.48 * tied)
            _rect(one, 0, y - 3, end, y + 3, OUTLINE)
            _rect(one, 1, y - 2, end - 1, y + 2, brass[1])
            _line(one, 1, y + 2, end - 1, y + 2, brass[0])
            _line(one, 1, y - 2, end - 1, y - 2, brass[2])
        out.blit(one, frame * HALF_W, 0)
    return out


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Every file and what draws it, each drawn once, however often it is asked for."""
    out: dict[str, Callable[[], Canvas]] = {
        "wand": lambda: sr.draw(wand(), WAND_W, WAND_H),
        "gloves": gloves,
        "hat": lambda: sr.draw(hat(), HAT_W, HAT_H),
        "hat_up": lambda: sr.draw(hat_up(), HAT_W, HAT_H),
        "rabbit": lambda: sr.draw(rabbit(), 14, 16),
        "knots": knots,
        "star": lambda: sr.draw(star(), 14, 14),
        "table": lambda: sr.draw(table(), 25, 22),
        "board": board,
        "stage": stage,
        "swags": swags,
        "curtain": curtain,
    }
    return {OUT / f"{name}@2x.png": functools.cache(draw) for name, draw in out.items()}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/magician_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
