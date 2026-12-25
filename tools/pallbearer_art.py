#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Pallbearer (content/enemies/pallbearer/; docs/milestones/graveyard.md, "Enemies"), drawn at 2x
detail from its own shapes.

- **Its body** (`body()`, in loose parts, written by tools/enemy_art.py): a stout staff in an
  undertaker's low black hat, a mourning sash round its shaft, two bent limbs that hold the slab, its
  burl bare for the game's `Face`. Drawn by tools/sprite_rules.py.
- **Its slab** (`slab@2x.png`): one block of stone, its shoulders cut, a staff's ring carved in its
  front and two carrying straps across its back, seen from where the game looks (from the south, and
  above). A sheet of `TURNS` ways it faces (the first right, then on clockwise) by `STAGES` further and
  further down in the ground: the frames of a `TurnedPart` (gameplay/actor/turned_part.gd).

    tools/pallbearer_art.py            # writes the slab
    tools/pallbearer_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import sprite_rules as sr  # noqa: E402
from enemy_parts import LoosePart  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

FOLDER = ga.ENEMIES / "pallbearer"

# --- the slab -----------------------------------------------------------------------------------

TURNS, STAGES, COLUMNS = 48, 5, 16
SLAB_W, SLAB_H = 30, 44
# Where the middle of its foot stands in its frame (world units).
FOOT = (15.0, 33.0)
# Half as wide and as thick as it is, and how high.
WIDE, THICK, HIGH = 11.0, 2.4, 25.0
# How much a length along the floor away from the viewer is shortened (`TurnedPart.FLOOR_SHORT`).
FLOOR_SHORT = 0.7
# Its shoulders: the planes z + slope * |u| <= height that cut its two upper corners.
SHOULDERS = ((0.55, 28.2), (1.7, 38.6))
EDGE = 0.55


def _carved(u: float, z: float) -> bool:
    """On a line cut into its front: a border, a staff's ring on its shaft, two lines of a name."""
    border = min(WIDE - abs(u), z, HIGH - z, *(top - z - slope * abs(u) for slope, top in SHOULDERS))
    if 1.6 <= border < 2.15:
        return True
    r = math.hypot(u, z - 15.6)
    if 2.9 <= r < 3.7:
        return True
    return (abs(u) < 0.4 and 8.0 < z < 12.4) or (abs(u) < 4.4 and (5.6 <= z < 6.2)) or (abs(u) < 2.8 and 3.7 <= z < 4.3)


def _strap(u: float, z: float) -> int | None:
    """The shade of the strap across its back at (u, z); None off them."""
    for middle in (7.0, 16.0):
        off = z - middle
        if abs(off) <= 1.4:
            return 0 if off < -0.7 else 1
    return None


def slab_pixel(turn: float, x: float, y: float, down: float) -> tuple[str, str] | None:
    """What is seen of the slab at (x, y) from its foot's middle (world units, y down): which side of
    it and its colour. It faces `turn` radians (0 right, then clockwise) and is `down` in the ground."""
    c, s = math.cos(turn), math.sin(turn)
    # The point seen is (x, (y + z) / FLOOR_SHORT, z) for some z, the highest of those in the block: a
    # line through it, `at + z * step` along its width (u) and its thickness (w, out of its front).
    gy = y / FLOOR_SHORT
    u0, us = -s * x + c * gy, c / FLOOR_SHORT
    w0, ws = c * x + s * gy, s / FLOOR_SHORT
    # Each plane of the block as a * z <= b; what is above the ground is z >= 0 and its own top HIGH - down.
    top = HIGH - down
    planes = [("top", 1.0, top), ("right", us, WIDE - u0), ("left", -us, WIDE + u0), ("front", ws, THICK - w0), ("back", -ws, THICK + w0)]
    for slope, height in SHOULDERS:
        planes.append(("shoulder_right", 1.0 + slope * us, height - down - slope * u0))
        planes.append(("shoulder_left", 1.0 - slope * us, height - down + slope * u0))
    high, low, side = math.inf, 0.0, ""
    for name, a, b in planes:
        if a > 1e-9:
            if b / a < high:
                high, side = b / a, name
        elif a < -1e-9:
            low = max(low, b / a)
        elif b < 0.0:
            return None
    if high < low or side == "":
        return None
    u, z = u0 + us * high, high + down
    if side in ("top", "shoulder_right", "shoulder_left"):
        return side, PALETTE["Bone"][0]
    if side in ("right", "left"):
        return side, PALETTE["Stone"][1]
    # A face: its rim lit, its middle by how it stands to the light (from the left, and before it).
    facing = turn if side == "front" else turn + math.pi
    light = -0.55 * math.cos(facing) + 0.62 * math.sin(facing)
    if side == "front" and _carved(u, z):
        return side, OUTLINE
    if side == "back":
        strap = _strap(u, z)
        if strap is not None:
            return side, PALETTE["Skin"][strap]
    if light > 0.1:
        return side, PALETTE["Stone"][2]
    return side, PALETTE["Stone"][1]


def slab_frame(index: int) -> Canvas:
    """Frame `index` of the sheet: turn `index % TURNS`, stage `index // TURNS`."""
    turn, down = math.tau * (index % TURNS) / TURNS, HIGH * (index // TURNS) / STAGES
    d = sr.DETAIL
    wide, high = SLAB_W * d, SLAB_H * d
    seen = [[slab_pixel(turn, (x + 0.5) / d - FOOT[0], (y + 0.5) / d - FOOT[1], down) for x in range(wide)] for y in range(high)]
    out = Canvas(wide, high)
    for y in range(high):
        for x in range(wide):
            here = seen[y][x]
            near = [seen[y + j][x + i] if 0 <= y + j < high and 0 <= x + i < wide else None for j in (-1, 0, 1) for i in (-1, 0, 1)]
            if here is None:
                if any(n is not None for n in near):
                    out.pixels[y][x] = OUTLINE
                continue
            out.pixels[y][x] = here[1]
    return out


def slab_sheet() -> Canvas:
    count = TURNS * STAGES
    out = Canvas(SLAB_W * sr.DETAIL * COLUMNS, SLAB_H * sr.DETAIL * (count // COLUMNS))
    with ProcessPoolExecutor() as pool:
        for i, frame in enumerate(pool.map(slab_frame, range(count), chunksize=8)):
            out.blit(frame, i % COLUMNS * SLAB_W * sr.DETAIL, i // COLUMNS * SLAB_H * sr.DETAIL)
    return out


# --- the body -----------------------------------------------------------------------------------


def body() -> dict[str, LoosePart]:
    """Its body in the parts it moves by (tools/enemy_parts/pallbearer.py): the rest hangs from its trunk."""
    wood = dict(material="Wood", surface="grain")
    cloth = dict(material="Oil")

    def black(part: Part) -> Part:
        """Mourning black: a shade down, and nothing on it shines."""
        return ga.dull(ga.tarnished(part))

    def arm(side: int) -> list[Part]:
        """A limb of the staff, bent at the elbow, that reaches round the slab: a knot of a hand."""
        def at(x: float, y: float) -> tuple[float, float]:
            return (16.0 + side * x, y)
        return [
            rod(at(2.6, 26.6), at(7.8, 30.8), 1.8, 1.5, seed=13, **wood),  # type: ignore[arg-type]
            rod(at(7.8, 30.8), at(11.2, 28.2), 1.5, 1.3, seed=14, **wood),  # type: ignore[arg-type]
            ball(at(11.8, 27.6), 2.3, 2.1, material="Wood"),
        ]

    return {
        "trunk": ga.raised([
            # Its shaft, thick as a post, and an iron shoe.
            rod((16.0, 22.0), (16.0, 42.0), 3.5, 3.0, seed=11, **wood),  # type: ignore[arg-type]
            box(12.6, 41.0, 19.4, 46.4, bevel=0.0, corner=0.8, material="Bone", colour=PALETTE["Stone"][1]),
            # The sash, once round.
            black(box(11.8, 27.6, 20.2, 31.4, bevel=0.8, corner=0.8, **cloth)),  # type: ignore[arg-type]
            ball((18.0, 29.6), 1.7, 1.7, material="Bone", glint=True),
            # The burl its face is in.
            ball((16.0, 18.4), 7.6, 6.6, seed=12, **wood),  # type: ignore[arg-type]
        ], (16.0, 46.0)),
        "arm_left": ga.raised(arm(-1), (13.5, 26.5), "trunk"),
        "arm_right": ga.raised(arm(1), (18.5, 26.5), "trunk"),
        # The sash's two tails.
        "tails": ga.raised([black(poly([(17.4, 30.0), (21.4, 30.6), (22.4, 40.0), (20.4, 38.6), (18.4, 40.6)], bevel=0.6, **cloth))], (19.0, 30.5), "trunk"),  # type: ignore[arg-type]
        # The hat: a low crown, a pale band, a wide brim pulled down over its brow.
        "hat": ga.raised([
            black(poly([(10.6, 3.6), (21.4, 3.6), (22.2, 12.0), (9.8, 12.0)], bevel=1.2, **cloth)),  # type: ignore[arg-type]
            box(9.6, 8.8, 22.4, 11.4, bevel=0.5, material="Bone", colour=PALETTE["Bone"][0]),
            black(ball((16.0, 12.6), 11.4, 2.3, **cloth)),  # type: ignore[arg-type]
        ], (16.0, 13.0), "trunk"),
    }


# --- the files ----------------------------------------------------------------------------------


FILES: dict[Path, Callable[[], Canvas]] = {
    FOLDER / "slab@2x.png": slab_sheet,
}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in FILES.items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ga.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ga.ROOT)} differs from what tools/pallbearer_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
