#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The art of the castle's roof, drawn at 2x detail by tools/sprite_rules.py with the metal of
tools/weathercock_art.py: the small copper rods the Lightning Rod plants (content/props/copper_rod/;
docs/milestones/boss-lightning-rod.md, "The one idea"), standing, shaken loose, falling, getting up and burnt; a
chimney (content/props/roof_chimney/); and the storm behind the roof's far wall (art/grounds/castle_roof/sky).

    tools/roof_art.py            # writes every file
    tools/roof_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import Part, ball, box  # noqa: E402
from staff_art import Canvas  # noqa: E402
from weathercock_art import COPPER, IRON, Point, spline, tube, twist  # noqa: E402

COPPER_ROD = sr.ROOT / "content/props/copper_rod"
# Every picture of the rod has one frame, its foot at the same place, so a state changes nothing but the rod.
SIZE = (80, 52)
FOOT = (40.0, 45.0)
LONG = 36.0
# How far it lies over when it is down (degrees).
DOWN = 86.0


def _turned(x: float, up: float, lean: float) -> Point:
    """The point `up` along a rod that leans `lean` degrees to the right, `x` off its middle."""
    a = math.radians(lean)
    return (FOOT[0] + x * math.cos(a) + up * math.sin(a), FOOT[1] + x * math.sin(a) - up * math.cos(a))


def rod(lean: float, long: float = LONG, material: str = COPPER) -> list[Part]:
    """A twisted copper bar with a ball and a spike on it, in a lead shoe on the slates."""
    def at(x: float, up: float, r: float) -> tuple[float, float, float]:
        return (*_turned(x, up, lean), r)

    parts = [ball((FOOT[0], FOOT[1] + 1.0), 6.5, 2.8, material=IRON)]
    if long > 12.0:
        parts += tube([at(0.0, long - 5.0, 1.3), at(0.0, long + 2.5, 0.4)], material)
    parts += tube([at(0.0, 0.0, 2.3), at(0.0, max(long - 4.5, 1.0), 1.7)], material, twist(3.4))
    if long > 12.0:
        parts += [ball(_turned(0.0, long - 4.5, lean), 2.9, 2.9, material=material)]
        parts += tube([at(-2.4, long * 0.42, 0.9), at(2.4, long * 0.42, 0.9)], IRON)
    parts += tube([(FOOT[0] - 3.0, FOOT[1] - 0.3, 1.5), (FOOT[0] + 3.0, FOOT[1] - 0.3, 1.5)], IRON)
    wire = spline([(FOOT[0] - 5.0, FOOT[1] + 0.6, 0.6), (FOOT[0] - 9.0, FOOT[1] + 2.6, 0.6), (FOOT[0] - 13.0, FOOT[1] + 0.8, 0.6), (FOOT[0] - 16.5, FOOT[1] + 2.8, 0.55)], 6)
    return parts + tube(wire, IRON)


def burnt() -> list[Part]:
    """What the strike left: the shoe, and a stump of the bar, bent and black."""
    stump = tube([(*FOOT, 2.3), (FOOT[0] + 0.5, FOOT[1] - 4.5, 2.0), (FOOT[0] + 3.0, FOOT[1] - 8.0, 1.2)], IRON)
    drops = [ball((FOOT[0] + 9.0, FOOT[1] + 2.5), 1.7, 1.0, material=IRON), ball((FOOT[0] - 8.0, FOOT[1] + 3.5), 1.4, 0.9, material=IRON)]
    return [ball((FOOT[0], FOOT[1] + 1.0), 6.5, 2.8, material=IRON)] + stump + drops


# The lean of each frame: tipping, one bounce, down; and getting up, rocking from side to side.
FALLING = (18.0, 38.0, 64.0, DOWN, 76.0, 81.0, DOWN)
RISING = (DOWN, 82.0, DOWN, 80.0, DOWN, 76.0, 70.0, 60.0, 44.0, 26.0, 8.0, -7.0, -4.0, 5.0, 3.0, -2.0)
PLANTING = (3.0, 9.0, 16.0, 24.0, 31.0, LONG)


CHIMNEY = sr.ROOT / "content/props/roof_chimney"
CHIMNEY_SIZE = (48, 68)


def chimney() -> list[Part]:
    """A squat stack of old brick with a stone cap and two pots, its base in lead (48x68)."""
    parts = [ball((24.0, 63.0), 20.0, 3.6, material=IRON), box(9.0, 18.0, 39.0, 63.0, bevel=1.4, material="Wood")]
    # The courses: joints cut in the ink of the outline, the odd brick lighter.
    for row in range(8):
        y = 23.0 + row * 5.2
        parts.append(box(10.0, y, 38.0, y + 0.55, bevel=0.0, colour="#3d2a2e", seam=False))
        for n in range(4):
            x = 10.4 + n * 8.0 + (4.0 if row % 2 else 0.0)
            if x < 37.0:
                parts.append(box(x, y - 4.7, x + 0.55, y, bevel=0.0, colour="#3d2a2e", seam=False))
    parts += [box(6.0, 13.0, 42.0, 20.0, bevel=1.4, corner=1.0, material="Stone")]
    for x in (13.0, 26.0):
        parts += [box(x, 3.0, x + 9.0, 14.0, bevel=1.2, corner=0.8, material="Fire"), box(x - 1.0, 2.0, x + 10.0, 5.0, bevel=0.8, corner=0.8, material="Fire"), ball((x + 4.5, 3.2), 3.6, 0.9, colour="#14121f", seam=False)]
    return parts


SKY_SIZE = (832, 66)
# The storm, from its dark to the thin light at the rim of the clouds: a backdrop, darker than the slates.
SKY = ("#0b0c18", "#11131f", "#181b2b", "#20253a", "#2a3049")
BACKDROP = sr.ROOT / "art/grounds/castle_roof/castle_roof_sky@2x.png"
LIGHTS = ("#7a4a35", "#b27a4a")


def _noise(x: float, y: float, seed: int) -> float:
    """Smooth noise, 0 to 1."""
    ix, iy = math.floor(x), math.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)

    def at(i: int, j: int) -> float:
        return (sr._hash(ix + i, iy + j, seed) % 997) / 996.0

    top = at(0, 0) + (at(1, 0) - at(0, 0)) * fx
    low = at(0, 1) + (at(1, 1) - at(0, 1)) * fx
    return top + (low - top) * fy


def sky() -> Canvas:
    """The storm over the far wall: soft banks of cloud, and the lights of the gardens far below them."""
    width, height = SKY_SIZE[0] * sr.DETAIL, SKY_SIZE[1] * sr.DETAIL
    sheet = Canvas(width, height)
    for y in range(height):
        down = y / height
        for x in range(width):
            wx, wy = x / sr.DETAIL, y / sr.DETAIL
            cloud = 0.56 * _noise(wx / 90.0, wy / 26.0, 3) + 0.3 * _noise(wx / 38.0, wy / 12.0, 5) + 0.14 * _noise(wx / 15.0, wy / 6.0, 7)
            level = (cloud - 0.22) * 6.6 + down * 0.9 - 0.4
            sheet.pixels[y][x] = SKY[max(0, min(len(SKY) - 1, int(level)))]
    for n in range(90):
        x, y = sr._hash(n, 1, 11) % (width - 2), int(height * 0.74) + sr._hash(n, 2, 11) % int(height * 0.24)
        sheet.pixels[y][x] = sheet.pixels[y][x + 1] = LIGHTS[n % 2]
    return sheet


def strip(frames: list[list[Part]]) -> Canvas:
    sheet = Canvas(SIZE[0] * sr.DETAIL * len(frames), SIZE[1] * sr.DETAIL)
    for n, parts in enumerate(frames):
        sheet.blit(sr.draw(parts, *SIZE), n * SIZE[0] * sr.DETAIL, 0)
    return sheet


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn = {
        "standing": lambda: sr.draw(rod(0.0), *SIZE),
        "loose": lambda: sr.draw(rod(9.0), *SIZE),
        "looser": lambda: sr.draw(rod(-15.0), *SIZE),
        "falling": lambda: strip([rod(lean) for lean in FALLING]),
        "rising": lambda: strip([rod(lean) for lean in RISING]),
        "burnt": lambda: sr.draw(burnt(), *SIZE),
        "planting": lambda: strip([rod(0.0, long) for long in PLANTING]),
    }
    found = {COPPER_ROD / f"{name}@2x.png": functools.cache(draw) for name, draw in drawn.items()}
    found[CHIMNEY / "standing@2x.png"] = functools.cache(lambda: sr.draw(chimney(), *CHIMNEY_SIZE))
    found[BACKDROP] = functools.cache(sky)
    return found


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(sr.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/roof_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
