#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2027 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Staffsmith and his forge, drawn at 2x detail from their own shapes (docs/milestones/staffsmith.md, "Who he is").

He is a living staff with a hammer's head for a forehead: he hits your staff with it, so there is a plaster on it. His
shaft bends as a cane does, in an even curve from his foot to his neck (`Bend`), and every part of him sits on that curve;
bent the whole way the hammer's broad face lies flat on the anvil (`HIT`).

His strips (content/props/staffsmith/), each ending where the next begins:
- `rest`: nobody's staff before him, his hand on his hip; breathing, and a blink. `scratch`: he rubs his plaster.
- `reach`: from `rest` to `ready`. `ready`: he bends a little over the staff on the anvil and holds it.
- `tap`: a light knock. `blow`: back, and down with the whole forehead. `daze`: after it, his eyes each their own way.
The forge (`block`, `hearth`) is the prop's own art; `thrown` is the shape of the shade it all throws. What lies on the anvil is drawn by the game
(`gameplay/feel/smith_figure.gd`).

    tools/staffsmith_art.py           # writes every file
    tools/staffsmith_art.py --check   # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from prop_shapes import Point, spine, strip  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, moved, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

# Ramps of his own out of the palette's colours: singed wood, dark iron and leather.
PALETTE["Char"] = (PALETTE["Oil"][0], PALETTE["Wood"][0], PALETTE["Wood"][1])
PALETTE["Iron"] = (PALETTE["Stone"][0], PALETTE["Stone"][1], PALETTE["Slate"][2])
PALETTE["Hide"] = (PALETTE["Wood"][1], PALETTE["Wood"][2], PALETTE["Skin"][1])

FOLDER = sr.ROOT / "content/props/staffsmith"
WOOD = dict(material="Wood", surface="grain")
BONE, FIRE, SPARK = PALETTE["Bone"], PALETTE["Fire"], PALETTE["Spark"]

# His frames, in world units: how far they reach left and right of his foot, and up; narrow for him standing, wide for a
# blow. A foot's width of ground under it.
HIGH = 67
GROUND = 2.0
NARROW = (21, 19)
WIDE = (53, 29)
# Up his shaft: his apron's middle, his shoulder, his face and his neck, where the hammer's head begins; and its top.
APRON, SHOULDER, FACE, NECK, TOP = 27.5, 33.0, 43.0, 50.0, 54.0
# The anvil's top over the floor, and its middle from his foot.
ANVIL_UP = 23.6
ANVIL_X = -30.0
# Where his hand holds the staff on it, from his foot, and where it hangs on his hip.
HOLD: Point = (-13.0, -(ANVIL_UP + 1.0))
HIP: Point = (6.5, -24.0)
# His bends: over the staff, back for a tap and a blow, and the forehead down on it.
LEAN, BACK_TAP, BACK, HIT = 0.1, -0.02, -0.26, 0.9


@dataclass(frozen=True)
class Pose:
    """How he stands: his bend (0 upright, 1 his neck level to the left), where he looks, how open his eyes are (0 to 1;
    below 0 screwed up), his brows' lift, his hand, and how far round his eyes roll (None: they look one way)."""

    bend: float = 0.0
    look: Point = (-0.3, 0.3)
    open: float = 1.0
    brows: float = 0.0
    hand: Point = HIP
    turn: float = 0.0
    dizzy: float | None = None


class Bend:
    """His shaft's curve: the point and the lean at a height up it."""

    def __init__(self, bend: float) -> None:
        self.round = bend * math.pi / 2.0 / NECK

    def lean(self, up: float) -> float:
        return self.round * up

    def at(self, up: float, aside: float = 0.0) -> Point:
        lean = self.lean(up)
        if abs(self.round) < 1e-6:
            return (aside, -up)
        x, y = -(1.0 - math.cos(lean)) / self.round, -math.sin(lean) / self.round
        return (x + aside * math.cos(lean), y - aside * math.sin(lean))

    def put(self, parts: list[Part], up: float) -> list[Part]:
        """`parts`, drawn about (0, 0), sat on him there."""
        x, y = self.at(up)
        return [moved(part, x, y, 1.0, -self.lean(up)) for part in parts]


def shaft(curve: Bend) -> list[Part]:
    parts: list[Part] = []
    for end, middle in (((-7.0, 0.4), (-3.4, -1.2)), ((7.2, 0.5), (3.8, -0.8)), ((-2.4, 0.8), (-1.2, 0.0)), ((3.0, 0.8), (1.6, 0.0))):
        parts.append(spine([(0.0, -2.0), middle, end], 1.1, 0.5, seed=75, **WOOD))
    steps = 9
    points = [curve.at(1.0 + (TOP - 1.0) * i / (steps - 1), math.sin(i * 1.6) * 0.8 if 0 < i < steps - 1 else 0.0) for i in range(steps)]
    parts.append(spine(points, 2.3, 1.7, seed=74, **WOOD))
    # A singed foot, and cracks that still glow.
    parts.append(spine([curve.at(1.0), curve.at(9.0)], 2.1, 1.9, material="Char", surface="bark", seed=76))
    for aside, up, side in ((-0.9, 5.0, 1.0), (0.9, 8.4, -1.0), (-0.5, 11.4, 1.0)):
        x, y = curve.at(up, aside)
        parts.append(spine([(x, y + 1.4), (x + side * 0.6, y), (x - side * 0.1, y - 1.5)], 0.34, 0.34, colour=FIRE[2], seam=False))
    return parts


def apron() -> list[Part]:
    """Narrow, tied round his shaft with a cord, something gold in its pocket."""
    return [
        poly([(-3.2, -6.5), (3.2, -6.5), (4.0, 0.6), (4.3, 6.5), (1.4, 7.4), (-2.0, 6.5), (-4.2, 7.0), (-3.9, 0.6)], bevel=0.8, material="Hide", surface="pores", seed=5),
        rod((-3.4, -6.0), (3.4, -6.0), 0.75, material="Char"),
        spine([(3.2, -5.9), (6.0, -4.9), (6.8, -2.5)], 0.55, 0.35, material="Char"),
        box(-2.6, -0.3, 2.8, 3.9, bevel=0.4, corner=0.7, material="Hide"),
        rod((1.1, 0.0), (1.1, -2.6), 0.5, material="Spark"),
    ]


def face(pose: Pose) -> list[Part]:
    parts: list[Part] = [ball((0.0, 0.0), 5.0, 4.1, lean=0.85, seed=80, **WOOD)]
    for side in (-1.0, 1.0):
        x, y = side * 2.35, 0.1
        if pose.open < 0.0:
            # Screwed up.
            parts.append(spine([(x + side * 1.4, y - 1.4), (x - side * 1.1, y), (x + side * 1.4, y + 1.4)], 0.5, 0.5, colour=OUTLINE, seam=False))
            continue
        high = 2.1 * pose.open
        if high < 0.6:
            parts.append(rod((x - 1.7, y + 0.3), (x + 1.7, y + 0.3), 0.45, colour=OUTLINE, seam=False))
            continue
        look = pose.look
        if pose.dizzy is not None:
            angle = math.tau * (pose.dizzy * side + 0.25)
            look = (0.9 * math.cos(angle), 0.9 * math.sin(angle))
        down = y + (2.1 - high) * 0.6
        px, py = x + look[0], down + look[1] * pose.open
        parts += [
            ball((x, down), 2.25, high + 0.4, colour=OUTLINE, seam=False), ball((x, down), 1.85, high, colour=BONE[2], seam=False),
            ball((px, py), 0.95, min(1.05, high), colour=OUTLINE, seam=False), box(px - 0.5, py - 0.7, px, py - 0.2, bevel=0, colour=BONE[2], seam=False),
        ]
    for side in (-1.0, 1.0):
        lift = pose.brows
        parts.append(spine([(side * 0.5, -2.6 - lift), (side * 2.5, -3.3 - lift), (side * 4.9, -2.1 - lift * 0.5)], 0.85, 0.45, colour=BONE[0]))
    return parts


def hammer() -> list[Part]:
    """His forehead, from his neck up: a narrow end to the right, a broad face to the left, worn bright; and the plaster."""
    plaster = [box(-3.3, -1.25, 3.3, 1.25, bevel=0.2, corner=1.0, material="Bone"), box(-1.0, -0.8, 1.0, 0.8, bevel=0, colour=BONE[0], seam=False)]
    return [
        poly([(3.5, -9.6), (11.5, -6.6), (12.0, -4.8), (3.5, -1.8)], bevel=0.9, material="Iron"),
        box(-6.4, -10.2, 4.4, -1.2, bevel=1.0, corner=0.6, material="Iron", surface="worn", seed=3),
        box(-9.4, -11.0, -5.8, -0.4, bevel=0.8, corner=0.8, material="Slate"),
        box(-1.6, -12.2, 1.6, -9.4, bevel=0.4, **WOOD),
        box(-2.9, -1.6, 2.9, 0.6, bevel=0.5, material="Spark"),
    ] + [moved(part, -1.4, -5.8, 1.0, 0.5) for part in plaster]


def hand(at: Point, turn: float) -> list[Part]:
    glove = [
        rod((-0.2, 1.4), (0.1, 4.0), 1.9, 2.2, material="Hide"), rod((-2.1, 3.9), (2.4, 4.1), 0.7, material="Char"),
        ball((0.0, -0.4), 2.7, 2.5, material="Hide", surface="pores"), rod((-1.9, -0.6), (-3.2, -2.0), 0.95, material="Hide"),
        rod((0.6, -2.3), (0.7, -0.4), 0.25, colour=PALETTE["Hide"][0], seam=False), rod((-0.7, -2.3), (-0.6, -0.6), 0.25, colour=PALETTE["Hide"][0], seam=False),
    ]
    return [moved(part, at[0], at[1], 1.0, turn) for part in glove]


def him(pose: Pose) -> list[Part]:
    """All of him, his foot at (0, 0)."""
    curve = Bend(pose.bend)
    shoulder = curve.at(SHOULDER)
    cuff = (pose.hand[0] - 3.6 * math.sin(pose.turn), pose.hand[1] + 3.6 * math.cos(pose.turn))
    middle = ((shoulder[0] + cuff[0]) * 0.5, max(shoulder[1], cuff[1]) + 1.5)
    arm = [spine([shoulder, middle, cuff], 0.95, 0.8, seed=33, **WOOD)]
    return (
        arm + shaft(curve) + curve.put(apron(), APRON) + curve.put(face(pose), FACE) + curve.put(hammer(), NECK)
        + hand(pose.hand, pose.turn)
    )


def between(a: Pose, b: Pose, t: float) -> Pose:
    def mix(p: float, q: float) -> float:
        return p + (q - p) * t

    return replace(
        a, bend=mix(a.bend, b.bend), look=(mix(a.look[0], b.look[0]), mix(a.look[1], b.look[1])), open=mix(a.open, b.open), brows=mix(a.brows, b.brows),
        hand=(mix(a.hand[0], b.hand[0]), mix(a.hand[1], b.hand[1])), turn=mix(a.turn, b.turn),
    )


REST = Pose()
READY = Pose(bend=LEAN, look=(-0.8, 0.75), hand=HOLD, turn=-0.2)
DOWN = replace(READY, bend=HIT, open=-1.0, brows=-0.6)


def breath(pose: Pose, frame: int, count: int, blink: int) -> Pose:
    sway = math.sin(math.tau * frame / count)
    return replace(pose, bend=pose.bend + 0.012 * sway, brows=0.25 * sway, open=0.1 if frame == blink else 0.55 if frame == blink - 1 else 1.0)


SCRATCH_AT: Point = (-1.0, -52.0)
SCRATCHES: tuple[Pose, ...] = (
    between(REST, Pose(hand=(9.5, -38.0), turn=0.3), 0.5),
    Pose(look=(0.0, -0.8), hand=(9.5, -43.0), turn=0.2, brows=0.4),
    Pose(look=(-0.2, -0.9), hand=(3.5, -51.0), turn=-0.5, brows=0.6),
    Pose(bend=0.02, open=0.5, hand=(0.6, -53.0), turn=-0.7),
    Pose(bend=-0.01, open=0.3, hand=(2.6, -51.6), turn=-0.5, brows=-0.3),
    Pose(bend=0.02, open=-1.0, hand=(0.4, -53.2), turn=-0.7, brows=-0.5),
    Pose(look=(0.0, -0.8), hand=(7.5, -47.0), turn=0.0, brows=0.5),
    Pose(look=(-0.3, 0.0), hand=(9.0, -36.0), turn=0.25, brows=0.2),
)
TAPS: tuple[Pose, ...] = (
    replace(READY, bend=0.04, brows=0.4),
    replace(READY, bend=BACK_TAP, brows=0.6),
    replace(READY, bend=0.45, open=0.5, brows=-0.3),
    DOWN,
    replace(DOWN, bend=HIT - 0.12, open=0.3),
    replace(READY, bend=0.5, open=0.6),
    replace(READY, bend=0.2, brows=0.3),
)
BLOWS: tuple[Pose, ...] = (
    replace(READY, bend=-0.02, brows=0.5),
    replace(READY, bend=-0.16, brows=0.8),
    replace(READY, bend=BACK, open=0.6, brows=-0.5),
    replace(READY, bend=BACK - 0.02, open=0.4, brows=-0.8),
    replace(READY, bend=0.2, open=0.3, brows=-0.6),
    replace(READY, bend=0.62, open=0.15, brows=-0.6),
    DOWN,
    replace(DOWN, bend=HIT - 0.06),
    replace(DOWN, bend=HIT - 0.02),
    replace(READY, bend=0.66, open=0.25),
    replace(READY, bend=0.34, open=0.5, brows=0.5),
    replace(READY, bend=0.08, dizzy=0.0, brows=0.8),
)
# Which frame of each has his forehead on the staff.
TAP_HITS, BLOW_HITS = TAPS.index(DOWN), BLOWS.index(DOWN)
DAZES = 10


def daze(frame: int) -> Pose:
    t = (frame + 1) / DAZES
    if frame == DAZES - 1:
        return replace(READY, bend=LEAN, open=0.3, brows=0.2)
    swing = math.sin(math.tau * t * 1.5) * (1.0 - t)
    return replace(READY, bend=LEAN + 0.13 * swing, dizzy=t * 1.5, brows=0.8 * (1.0 - t), hand=HOLD)


def block() -> list[Part]:
    """The anvil on its block of oak, the middle of its foot at (0, 0)."""
    return [
        box(-7.0, -13.0, 7.0, 0.6, bevel=1.1, corner=1.0, seed=5, **WOOD),
        box(-7.5, -10.8, 7.5, -8.9, bevel=0.4, material="Iron", raised=True), box(-7.5, -3.6, 7.5, -1.7, bevel=0.4, material="Iron", raised=True),
        box(-5.0, -15.6, 5.0, -12.6, bevel=0.5, material="Iron", raised=True), box(-3.0, -19.4, 3.0, -15.0, bevel=0.6, material="Iron"),
        poly([(-6.0, -ANVIL_UP), (8.4, -ANVIL_UP), (8.4, -19.2), (-6.0, -19.2), (-12.4, -23.3)], bevel=0.8, material="Iron"),
    ]


def hearth(frame: int) -> list[Part]:
    """A low round hearth of field stones, a bed of Heartwood alight in it."""
    parts = [ball((0.0, -10.5), 8.5, 3.1, colour=FIRE[0])]
    for i, (dx, dy, long, lean, material) in enumerate((
        (-4.8, 0.0, 4.8, -0.5, "Fire"), (4.1, 0.3, 5.1, 0.45, "Fire"), (-1.7, -0.3, 6.8, -0.16, "Spark"), (1.8, 0.0, 5.8, 0.2, "Fire"),
        (-3.4, 1.0, 2.7, -0.9, "Spark"), (3.1, 1.4, 3.1, 0.9, "Spark"), (0.0, 1.4, 3.4, 0.02, "Fire"),
    )):
        flicker = math.sin(math.tau * (frame / HEARTHS + i * 0.37))
        tall, turn = long * (1.0 + 0.22 * flicker), lean + 0.12 * math.cos(math.tau * (frame / HEARTHS + i * 0.37))
        foot = (dx, -9.9 + dy)
        parts.append(rod(foot, (foot[0] + math.sin(turn) * tall, foot[1] - math.cos(turn) * tall), 1.3, 0.5, material=material, surface="flame"))
    stones = ((-8.4, -6.5, 2.7, 3.1), (8.4, -6.5, 2.7, 3.1), (-3.8, -6.3, 3.3, 3.0), (2.9, -6.1, 3.8, 3.1), (-7.1, -2.3, 3.5, 2.7), (0.0, -2.2, 4.1, 2.7), (6.9, -2.2, 3.4, 2.7))
    parts += [ball((x, y), rx, ry, material="Slate", surface="worn", seed=i + 3) for i, (x, y, rx, ry) in enumerate(stones)]
    return parts


def thrown() -> list[Part]:
    """All of it still, for the shade it throws (never drawn)."""
    return [moved(part, ANVIL_X, 0.0) for part in block()] + him(REST) + [moved(part, 25.0, 0.0) for part in hearth(0)]


HEARTHS = 6
THROWN = 46
BLOCK_SIZE, HEARTH_SIZE = (30, 27), (26, 22)


def _stood(parts: list[Part], x: float, high: float) -> list[Part]:
    return [moved(part, x, high - GROUND, 1.0) for part in parts]


def _strip(poses: Callable[[int], Pose], count: int, reach: tuple[int, int]) -> Callable[[], Canvas]:
    return strip(lambda frame: _stood(him(poses(frame)), reach[0], HIGH), count, sum(reach), HIGH)


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        FOLDER / "rest@2x.png": _strip(lambda f: breath(REST, f, 8, 6), 8, NARROW),
        FOLDER / "scratch@2x.png": _strip(lambda f: SCRATCHES[f], len(SCRATCHES), NARROW),
        FOLDER / "reach@2x.png": _strip(lambda f: between(REST, READY, (f + 1) / 5.0), 4, NARROW),
        FOLDER / "ready@2x.png": _strip(lambda f: breath(READY, f, 8, 5), 8, NARROW),
        FOLDER / "tap@2x.png": _strip(lambda f: TAPS[f], len(TAPS), WIDE),
        FOLDER / "blow@2x.png": _strip(lambda f: BLOWS[f], len(BLOWS), WIDE),
        FOLDER / "daze@2x.png": _strip(daze, DAZES, NARROW),
        FOLDER / "block@2x.png": strip(lambda _f: _stood(block(), 17.0, BLOCK_SIZE[1]), 1, *BLOCK_SIZE),
        FOLDER / "hearth@2x.png": strip(lambda f: _stood(hearth(f), HEARTH_SIZE[0] / 2.0, HEARTH_SIZE[1]), HEARTHS, *HEARTH_SIZE),
        FOLDER / "thrown@2x.png": strip(lambda _f: _stood(thrown(), THROWN, HIGH), 1, THROWN * 2, HIGH),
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
                print(f"{path.relative_to(sr.ROOT)} differs from what tools/staffsmith_art.py draws", file=sys.stderr)
                status = 1
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        print(f"wrote {path.relative_to(sr.ROOT)}")
    return status


if __name__ == "__main__":
    sys.exit(main())
