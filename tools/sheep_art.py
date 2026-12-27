#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The sheep a staff is turned into (the Polymorph card; gameplay/feel/sheep_look.gd draws it), at 2x detail
from its own shapes: a cloud of wool on four legs like short staffs, a dark face with ears out to the sides,
and a scarf. The staff it was stands up out of the wool and lends it its eyes; the game draws both.

Four sheets, laid over one another (world units; drawn at twice as many art pixels):
- `body@2x.png`: the wool and the legs. A row a direction (the way it faces: right, then clockwise, eight), a
  column a frame: WALK frames of a step, then standing, then in a hop. The feet are at FEET in a frame.
- `head@2x.png`: the head, its face's middle (where the eyes go) in the middle of a frame. A column a look (LOOKS:
  how far it faces right), a row a state (STATES).
- `scarf@2x.png`: the scarf in greys, tinted by the game; a column a swing of its loose end.
- `tufts@2x.png`: loose tufts of wool.

A point of the sheep is (forward, to its right, up) from its feet, turned by the way it faces and seen from above
(`_seen`), so every direction is the same animal.

    tools/sheep_art.py            # writes every file
    tools/sheep_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
FOLDER = ROOT / "art/vfx/sheep"
FRAME = 44
FEET = (22.0, 38.0)
DIRECTIONS = 8
WALK = 8
HEAD = (28, 24)
LOOKS = (-1.0, -0.7, 0.0, 0.7, 1.0)
STATES = ("still", "chews left", "chews right", "ears back")
SCARF = (20, 16)
SWINGS = (-1.0, 0.0, 1.0)
TUFT = 10
TUFTS = 3
# How deep a circle on the floor looks from above, over its width.
FORE = 0.5
STEP = 1.8
LIFT = 2.0

# Wool: Bone, lit a shade up (docs/STYLE.md); the face and the hooves: Night; the scarf is tinted.
sr.PALETTE["Fleece"] = ("#a39fb8", "#d4d0e0", "#f4f1ea")
sr.PALETTE["Muzzle"] = ("#1b162e", "#2d2549", "#514574")
sr.PALETTE["Undyed"] = ("#777777", "#b4b4b4", "#ffffff")

Item = tuple[float, Part]


def _seen(yaw: float, forward: float, side: float, up: float) -> tuple[float, float, float]:
    """Where that point is in a frame, and how near (its y on the floor)."""
    c, n = math.cos(yaw), math.sin(yaw)
    near = forward * n + side * c
    return FEET[0] + forward * c - side * n, FEET[1] + near * FORE - up, near


def _leg(yaw: float, forward: float, side: float, phase: float, step: float | None, hop: bool) -> list[Item]:
    lift = 0.0
    swing = 0.0
    if hop:
        lift = 1.6
        swing = 2.2 if forward > 0 else -2.2
    elif step is not None:
        turn = 2.0 * math.pi * (step + phase)
        lift = max(0.0, math.sin(turn)) * LIFT
        swing = math.cos(turn) * STEP
    top = _seen(yaw, forward, side, 8.0)
    foot = _seen(yaw, forward + swing, side, 1.2 + lift)
    return [
        (foot[2] - 3.0, rod(top[:2], foot[:2], 1.35, 1.28, material="Wood")),
        (foot[2] - 2.9, ball((foot[0], foot[1] + 0.1), 1.7, 1.3, material="Muzzle")),
    ]


def body(yaw: float, step: float | None = None, hop: bool = False) -> list[Part]:
    items: list[Item] = []
    for forward, side, phase in ((4.5, 3.4, 0.0), (4.5, -3.4, 0.5), (-4.5, 3.4, 0.5), (-4.5, -3.4, 0.0)):
        items += _leg(yaw, forward, side, phase, step, hop)
    # It rolls from foot to foot: its wool a little to the side it stands on, and lower at each footfall.
    roll = 0.0 if step is None else math.sin(2.0 * math.pi * step) * 0.7
    sink = 0.0 if step is None else math.cos(4.0 * math.pi * step) * 0.35
    puffs = [(0.0, 0.0, 11.5, 7.6)]
    for k in range(8):
        a = k * math.pi / 4.0
        puffs.append((7.0 * math.cos(a), 5.4 * math.sin(a), 10.0 + (k % 2) * 0.8, 4.0))
    for k in range(6):
        a = k * math.pi / 3.0 + 0.4
        puffs.append((4.6 * math.cos(a), 3.6 * math.sin(a), 16.0, 3.7))
    puffs.append((-0.5, 0.0, 18.2, 3.8))
    # Its tail.
    puffs.append((-10.2, 0.0, 12.6 + (1.0 if hop else 0.0), 2.4))
    for forward, side, up, r in puffs:
        x, y, near = _seen(yaw, forward, side + roll * up / 18.0, up - sink + (0.8 if hop else 0.0))
        items.append((near + up * 0.02, ball((x, y), r, r * 0.95, lean=0.95, material="Fleece", seam=False)))
    items.sort(key=lambda item: item[0])
    return [part for _, part in items]


def head(look: float, state: str = "still") -> list[Part]:
    """The head with the middle between its eyes in the middle of its frame, facing `look` of the way to the right."""
    x, y = HEAD[0] / 2.0 - look, HEAD[1] / 2.0 + 0.6
    rx, ry = 4.9, 4.6
    chews = {"chews left": -0.9, "chews right": 0.9}.get(state)
    back = state == "ears back"
    parts: list[Part] = []
    for s in (-1, 1):
        root = (x + s * rx * 0.8, y - 1.6)
        tip = (x + s * (rx + (2.6 if back else 3.6)), y + (-4.6 if back else 0.6))
        parts.append(rod(root, tip, 1.7, 1.0, material="Muzzle"))
        parts.append(rod((root[0] + s, root[1] + (-0.4 if back else 0.4)), (tip[0] - s * 0.7, tip[1] + (0.6 if back else 0.0)), 0.6, 0.4, material="Skin", seam=False))
    parts.append(ball((x, y), rx, ry, material="Muzzle"))
    nose = y + ry * 0.62 + (0.5 if chews is not None else 0.0)
    jaw = x + look * 1.2 + (chews or 0.0)
    parts.append(ball((jaw, nose), rx * 0.62, ry * 0.46, material="Muzzle", lean=1.0, seam=False))
    for s in (-1, 1):
        parts.append(ball((x + look * 1.4 + s * 1.1, y + ry * 0.62), 0.45, 0.45, colour=sr.PALETTE["Skin"][0], seam=False))
    if chews is not None:
        # A stalk of grass in the corner of its mouth.
        parts.append(rod((jaw + chews, nose + 1.0), (jaw + chews * 4.2, nose + 1.4), 0.3, 0.25, material="Leaf", seam=False))
    for dx, r, dy in ((-2.6, 2.1, 0.5), (2.6, 2.1, 0.5), (0.0, 2.6, -0.6)):
        parts.append(ball((x + dx - look * 0.8, y - ry + dy), r, r * 0.9, material="Fleece", lean=0.95, seam=dx != 0.0))
    return parts


def scarf(swing: float) -> list[Part]:
    x, y = SCARF[0] / 2.0, 5.0
    return [
        rod((x - 4.0, y), (x + 4.0, y), 1.7, 1.7, material="Undyed"),
        poly([(x + 1.0, y + 0.5), (x + 4.0, y + 0.8), (x + 4.4 + swing, y + 6.0), (x + 1.8 + swing, y + 5.4)], material="Undyed"),
    ]


def tuft(kind: int) -> list[Part]:
    c = TUFT / 2.0
    balls = (
        ((-1.0, 0.4, 2.0), (1.3, -0.2, 2.1), (0.1, -1.2, 1.7)),
        ((-0.8, 0.0, 1.7), (1.0, 0.5, 1.5)),
        ((0.0, 0.0, 1.5),),
    )[kind]
    return [ball((c + x, c + y), r, r * 0.92, lean=0.95, material="Fleece", seam=False) for x, y, r in balls]


def _sheet(rows: list[list[list[Part]]], width: int, height: int) -> Canvas:
    out = Canvas(width * sr.DETAIL * len(rows[0]), height * sr.DETAIL * len(rows))
    for y, row in enumerate(rows):
        for x, parts in enumerate(row):
            out.blit(sr.draw(parts, width, height), x * width * sr.DETAIL, y * height * sr.DETAIL)
    return out


def files() -> dict[Path, Callable[[], Canvas]]:
    yaws = [math.tau * d / DIRECTIONS for d in range(DIRECTIONS)]
    return {
        FOLDER / "body@2x.png": lambda: _sheet([[body(yaw, f / WALK) for f in range(WALK)] + [body(yaw), body(yaw, hop=True)] for yaw in yaws], FRAME, FRAME),
        FOLDER / "head@2x.png": lambda: _sheet([[head(look, state) for look in LOOKS] for state in STATES], *HEAD),
        FOLDER / "scarf@2x.png": lambda: _sheet([[scarf(swing) for swing in SWINGS]], *SCARF),
        FOLDER / "tufts@2x.png": lambda: _sheet([[tuft(kind) for kind in range(TUFTS)]], TUFT, TUFT),
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path.relative_to(ROOT)} differs from what tools/sheep_art.py draws", file=sys.stderr)
                status = 1
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
