#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Favourite's art (content/bosses/favourite/), drawn at 2x detail by tools/sprite_rules.py from its design
(tools/boss_designs/favourite.py, "The King"): the loose parts its rig moves. Its great curl is no picture: it is drawn
as it bends (gameplay/actor/coil_part.gd), so only what sits on it is here: a leaf, a stud and the gem.

    tools/king_art.py            # writes every file
    tools/king_art.py --check    # fails when a file differs from what the rules draw
    tools/king_art.py --places   # where each part's pivot is, for favourite.tscn
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import favourite as design  # noqa: E402
import shapes  # noqa: E402
import sprite_rules as sr  # noqa: E402
from shapes import ball, limb, mass, poly, rod  # noqa: E402
from sprite_rules import OUTLINE, Part  # noqa: E402
from staff_art import Canvas  # noqa: E402

KING = sr.ROOT / "content/bosses/favourite"
Point = tuple[float, float]

# The shaft as it stands, from its lowest knot to its neck, its foot at (0, 0).
SHAFT: list[Point] = [(0.0, -12.0), (4.0, -45.0), (0.5, -79.0), (3.0, -109.0)]
NECK = SHAFT[-1]
# How large the head is drawn beside its design, and the face in the curl.
HEAD, FACE = 0.87, 0.87 * 0.98
# The face's middle over the neck.
FACE_UP = 48.0 * HEAD

SHAFT_SIZE, SHAFT_PIVOT = (32, 122), (14, 118)
CLOAK_SIZE, CLOAK_PIVOT = (96, 60), (48, 8)
RUFF_SIZE, RUFF_PIVOT = (60, 26), (30, 13)
FACE_PLATE, FACE_PIVOT = (54, 56), (27, 26)
# One frame of the eyes' and the brows' sheets, the face's middle in it.
FRAME, FRAME_MIDDLE = (60, 50), (30, 29)
LEAF_SIZE, LEAF_PIVOT = (30, 24), (4, 17)
STUD_SIZE, GEM_SIZE = (10, 10), (24, 24)

WORN_FRAMES = 6
# How far down each eye's lid hangs at its outer and inner side, by the row of its mood: grand, minded, undone.
LIDS = (((0.52, 0.62), (0.62, 0.52)), ((0.26, 0.42), (0.42, 0.26)), ((0.0, 0.12), (0.56, 0.44)))


def put(parts: list[Part], by: Point) -> list[Part]:
    return [sr.moved(part, *by) for part in parts]


def small(parts: list[Part], k: float, to: Point) -> list[Part]:
    """`parts` drawn round (0, 0), `k` times as large, with that point at `to`."""
    return shapes.turned(parts, (0.0, 0.0), 0.0, to, k)


# --- its body -----------------------------------------------------------------------------------


def shaft(worn: bool = False) -> Canvas:
    line = [(x + SHAFT_PIVOT[0], y + SHAFT_PIVOT[1]) for x, y in SHAFT]
    parts = design._shaft(line, worn)
    for wood in parts[:2 if worn else 1]:
        # Its end is in the gold foot, not beside it.
        shapes.clip(wood, lambda _x, y: y < SHAFT_PIVOT[1] - 18)
    return sr.draw(parts, *SHAFT_SIZE)


def worn() -> Canvas:
    """What it was painted over, coming through: the plain wood, a flake more in each frame."""
    whole, bare = shaft(), shaft(True)
    out = Canvas(whole.width * WORN_FRAMES, whole.height)
    for y in range(whole.height):
        for x in range(whole.width):
            if whole.pixels[y][x] == bare.pixels[y][x] or bare.pixels[y][x] is None:
                continue
            # Whole patches, not grains: each comes in one frame, the lower ones later.
            patch = sr._hash(int((x + y * 0.4) // 9), int(y // 11), 5) % 100 / 100
            comes = min(WORN_FRAMES - 1, int((patch * 0.6 + 0.4 * y / whole.height) * WORN_FRAMES))
            for frame in range(comes, WORN_FRAMES):
                out.pixels[y][x + frame * whole.width] = bare.pixels[y][x]
    return out


def cloak(half: str, torn: bool = False) -> Canvas:
    return sr.draw(design._cape(*CLOAK_PIVOT, 0.0, torn)[half], *CLOAK_SIZE)


def ruff() -> Canvas:
    return sr.draw(small(design._ruff((0.0, 0.0), False), 0.86, RUFF_PIVOT), *RUFF_SIZE)


# --- its face -----------------------------------------------------------------------------------


def face() -> Canvas:
    return sr.draw(small(design._porcelain((0.0, 0.0), "still")["face"], FACE, FACE_PIVOT), *FACE_PLATE)


def _lashes(side: int, x: float) -> list[Part]:
    return [rod((x + side * (8.4 + k), -2 - k * 1.6), (x + side * (14 + k), -4 - k * 3.2), 0.9, 0.5, colour=OUTLINE, seam=False) for k in range(3)]


def _eye(side: int, look: Point, row: int, shut: bool, lids: Point | None = None) -> list[Part]:
    x, y = side * 12.4, -1.0
    if shut:
        return [limb([(x - 9, -2), (x, 4), (x + 9, -2)], [1.6, 2.0, 1.6], colour=OUTLINE, seam=False)] + _lashes(side, x)
    # Looking up, it lifts its lids a little: grand, not asleep.
    lids = lids or tuple(share - 0.2 * max(0.0, -look[1]) for share in LIDS[min(row, 2)][0 if side < 0 else 1])
    parts = shapes.eye((x, y), 10.4, 10.0, (look[0] * 0.75, look[1] * 0.7 + 0.12), dazed=row == 3)
    if row != 3:
        parts += shapes.lidded((x, y), 10.4, 10.0, lids, "Void")
    return parts + _lashes(side, x)


def eyes() -> Canvas:
    """Nine looks and the shut eyes, by its mood: grand, minded, undone, dazed."""
    frames = []
    for row in range(4):
        for at in range(10):
            look = (at % 3 - 1.0, at // 3 - 1.0) if at < 9 else (0.0, 0.0)
            frames.append(small(_eye(-1, look, row, at == 9) + _eye(1, look, row, at == 9), FACE, FRAME_MIDDLE))
    wide, high = (side * sr.DETAIL for side in FRAME)
    out = Canvas(wide * 10, high * 4)
    for at, parts in enumerate(frames):
        out.blit(sr.draw(parts, *FRAME, outline=False), at % 10 * wide, at // 10 * high)
    return out


def face_dropped() -> Canvas:
    """Its face as it lies on the floor: its eyes and brows are on it, for the face that rides it is gone by then."""
    plate = small(design._porcelain((0.0, 0.0), "still")["face"], FACE, FACE_PIVOT)
    looks = [part for side in (-1, 1) for part in _eye(side, (0.0, -0.6), 0, False, lids=(0.0, 0.0)) + [_brow(side, BROWS[4][0])]]
    return sr.draw(plate + small(looks, FACE, FACE_PIVOT), *FACE_PLATE)


# Each mood's two brows (neutral, raised, angry, furious, worried): how high the inner end, the arch and the outer end are.
BROWS = (((17, 21, 13), (19, 28, 19)), ((20, 26, 17), (22, 31, 22)), ((12, 19, 16), (13, 23, 20)), ((9, 19, 20), (9, 21, 22)), ((23, 21, 12), (23, 21, 12)))


def _brow(side: int, high: tuple[int, int, int]) -> Part:
    inner, arch, outer = high
    return limb([(side * 3, -inner), (side * 13, -arch), (side * 24, -outer)], [2.0, 3.2, 1.2], material="Oil")


def brows() -> Canvas:
    frames = []
    for mood in BROWS:
        parts = [_brow(side, high) for side, high in zip((-1, 1), mood)]
        frames.append(small(parts, FACE, FRAME_MIDDLE))
    return sr.strip(frames, *FRAME)


# --- what sits on its curl ------------------------------------------------------------------------


def leaf() -> Canvas:
    parts = [mass([(-3, 5), (2, -6), (14, -11), (24, -5), (19, 0), (17, -4), (10, 0), (6, 7)], rim=3, lean=0.6, material="Spark")]
    return sr.draw(small(parts, HEAD * 0.95, LEAF_PIVOT), *LEAF_SIZE)


def stud() -> Canvas:
    return sr.draw([ball((5, 5), 3.4 * HEAD, 3.4 * HEAD, material="Void", glint=True)], *STUD_SIZE)


def gem() -> Canvas:
    cut = poly([(math.cos(k * math.pi / 4 + 0.39) * 8.6, math.sin(k * math.pi / 4 + 0.39) * 8.6) for k in range(8)], material="Ice", bevel=4.4)
    parts = [ball((0, 0), 10.6, 10.6, material="Spark"), shapes.relit(cut, 0.45, 0.66)]
    return sr.draw(small(parts, HEAD, (12, 12)), *GEM_SIZE)


# --- its portrait ---------------------------------------------------------------------------------

# One frame (BossIntro.FRAME), how large its head is there and where its neck stands.
PORTRAIT, PORTRAIT_HEAD, PORTRAIT_NECK = 96, 0.86, (43.0, 90.0)


def portrait() -> Canvas:
    """Its intro portrait: as it stands, then looking down on you, then its eyes alone as they light up."""
    def shown(pose: str, names: tuple[str, ...]) -> Canvas:
        staff = design.king(pose)
        neck = design.king("still").points["neck"]
        by = (PORTRAIT_NECK[0] - neck[0] * PORTRAIT_HEAD, PORTRAIT_NECK[1] - neck[1] * PORTRAIT_HEAD)
        parts = [part for name, pieces in staff.pieces.items() if name in names for part in pieces]
        return sr.draw(small(parts, PORTRAIT_HEAD, by), PORTRAIT, PORTRAIT)

    whole = ("shaft", "cloak_left", "cloak_right", "curl", "face", "eyes", "lids", "brows", "ruff")
    side = PORTRAIT * sr.DETAIL
    sheet = Canvas(side * 3, side)
    sheet.blit(shown("still", whole), 0, 0)
    sheet.blit(shown("cast", whole), side, 0)
    sheet.blit(shown("still", ("eyes",)), side * 2, 0)
    return sheet


# --- files ----------------------------------------------------------------------------------------


def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {
        "shaft": shaft,
        "worn": worn,
        "cloak_left": lambda: cloak("cloak_left"),
        "cloak_right": lambda: cloak("cloak_right"),
        "cloak_torn": lambda: cloak("cloak_right", True),
        "ruff": ruff,
        "face": face,
        "face_dropped": face_dropped,
        "eyes": eyes,
        "brows": brows,
        "leaf": leaf,
        "stud": stud,
        "gem": gem,
        "portrait": portrait,
    }
    return {KING / f"{name}@2x.png": functools.cache(draw) for name, draw in drawn.items()}


def places() -> str:
    """Each part's pivot in the actor (world units from its foot) and its art's offset from it (art pixels)."""
    lines = []
    for name, size, pivot, at in (("shaft, worn", SHAFT_SIZE, SHAFT_PIVOT, (0, 0)), ("cloaks", CLOAK_SIZE, CLOAK_PIVOT, (NECK[0], NECK[1] + 5)),
                                  ("ruff", RUFF_SIZE, RUFF_PIVOT, (NECK[0], NECK[1] + 1)), ("face", FACE_PLATE, FACE_PIVOT, (NECK[0], NECK[1] - FACE_UP))):
        offset = [(size[a] / 2 - pivot[a]) * sr.DETAIL for a in (0, 1)]
        lines.append(f"{name}: at {at[0]:g}, {at[1]:g}; offset {offset[0]:g}, {offset[1]:g}")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("--places", action="store_true", help="write nothing; say where the parts hang")
    args = parser.parse_args(argv)
    if args.places:
        print(places())
        return 0
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(sr.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/king_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
