#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What lies on the castle gardens' ground (docs/milestones/castle-gardens.md, CG3), at 2x detail: the lines a rake left
in the gravel, the long shades of a low sun, the light under a lamp, fallen petals and leaves
(content/rooms/gardens/lying/), and the beds' soil (art/tilesets/gardens/).

    python3 tools/gardens_lying_art.py            # writes every file
    python3 tools/gardens_lying_art.py --check    # fails when a file differs from what the rules draw

A room lays the first as sprites in its `Lying` node, which its floor's bake draws into the floor (content/rooms/README.md),
so they cost a frame nothing. **A shade is a picture of its own a thing** (`shade_<prop>`), laid at the thing's feet, which
are the picture's middle: a mirrored room moves it and never flips it, so the sun stays in the west. A hedge has none: the
Shears cuts it, so its shade is drawn live (gameplay/feel/cast_shades.gd, the same sun and colour). Python 3.10 and the standard library only.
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
from shore_lying_art import Sheet  # noqa: E402
from sprite_rules import OUTLINE, PALETTE  # noqa: E402

LYING = gs.ROOT / "content/rooms/gardens/lying"
TILES = gs.ROOT / "art/tilesets/gardens"
Colour = tuple[int, int, int]

# The low sun, from the west and a little north: where the shade of a point one unit up falls (world units).
SUN = (1.5, 0.5)
SHADE: Colour = (48, 28, 78)
SHADE_ALPHA = 112
# The raked gravel's furrow, a line of pixels each: the crest the sun is on, then the furrow's dark side.
FURROW: tuple[tuple[int, Colour, int], ...] = ((0, (255, 236, 200), 92), (1, (255, 236, 200), 48), (3, (92, 58, 52), 74), (4, (92, 58, 52), 36))
FURROW_EVERY = 8


def _rgb(name: str) -> Colour:
    return (int(name[1:3], 16), int(name[3:5], 16), int(name[5:7], 16))


# --- the rake's lines -------------------------------------------------------------------------------


def _furrows(sheet: Sheet, seed: int, at: Callable[[int, int], int | None]) -> None:
    """The rake's lines where `at` says how far across them pixel (x, y) is (None: none there), broken here and
    there where a pebble jumped."""
    dice = random.Random(seed)
    for y in range(sheet.h):
        for x in range(sheet.w):
            across = at(x, y)
            if across is None:
                continue
            for row, colour, alpha in FURROW:
                if across % FURROW_EVERY == row and dice.random() > 0.1:
                    sheet.put(x, y, colour, alpha)


def rake(w: int, h: int, seed: int) -> Sheet:
    """`w` x `h` units of straight furrows, west to east; one laid beside another goes on with its lines."""
    sheet = Sheet(w, h)
    _furrows(sheet, seed, lambda x, y: y)
    return sheet


def rake_square(side: int, seed: int) -> Sheet:
    """A square raked round and round, corner to corner."""
    sheet = Sheet(side, side)
    _furrows(sheet, seed, lambda x, y: min(x, y, sheet.w - 1 - x, sheet.h - 1 - y))
    return sheet


# How far from its middle the gravel round the pond reaches.
ROUND = 136


def rake_round(radius: int, seed: int) -> Sheet:
    """A round place raked in rings about its middle."""
    sheet = Sheet(radius * 2, radius * 2)

    def ring(x: int, y: int) -> int | None:
        far = math.hypot(x + 0.5 - sheet.w / 2, y + 0.5 - sheet.h / 2)
        return round(radius * 2 - far) if far < radius * 2 else None

    _furrows(sheet, seed, ring)
    return sheet


# --- light and shade --------------------------------------------------------------------------------


def shade(wide: float, deep: float, high: float, top: float = 1.0) -> Sheet:
    """The shade of a thing on `wide` x `deep` of ground, `high` tall, its top `top` times as wide as its foot:
    its feet (the middle of its ground's south side) are the picture's middle."""
    reach_x, reach_y = wide / 2 + SUN[0] * high + 2, max(deep, SUN[1] * high) + 2
    sheet = Sheet(math.ceil(reach_x) * 2, math.ceil(reach_y) * 2)
    cx, cy = sheet.w / 2, sheet.h / 2
    steps = round(high * 4)
    for step in range(steps + 1):
        t = step / steps
        half = wide * (1.0 + (top - 1.0) * t)
        ox, oy = cx + SUN[0] * high * t * 2, cy + SUN[1] * high * t * 2
        for y in range(round(oy - deep * 2), round(oy)):
            for x in range(round(ox - half), round(ox + half)):
                sheet.put(x, y, SHADE, SHADE_ALPHA)
    return sheet


def join(*sheets: Sheet) -> Sheet:
    """Shades of one thing's parts as one, each round the same feet, no darker where two meet."""
    out = Sheet(max(s.w for s in sheets) // 2, max(s.h for s in sheets) // 2)
    for sheet in sheets:
        dx, dy = (out.w - sheet.w) // 2, (out.h - sheet.h) // 2
        for y in range(sheet.h):
            for x in range(sheet.w):
                if sheet.pixels[y * sheet.w + x][3]:
                    out.pixels[(y + dy) * out.w + x + dx] = sheet.pixels[y * sheet.w + x]
    return out


def cast_up(sheet: Sheet, up: float) -> Sheet:
    """`sheet`, the shade of a part that begins `up` over the ground: moved on by that much, the feet still in the middle."""
    dx, dy = round(SUN[0] * up * 2), round(SUN[1] * up * 2)
    out = Sheet(sheet.w // 2 + dx, sheet.h // 2 + dy)
    for y in range(sheet.h):
        for x in range(sheet.w):
            if sheet.pixels[y * sheet.w + x][3]:
                out.pixels[(y + 2 * dy) * out.w + x + 2 * dx] = sheet.pixels[y * sheet.w + x]
    return out


def in_row(sheet: Sheet, many: int, every: int) -> Sheet:
    """`sheet`, the shade of one thing, for a row of `many` standing `every` apart, no darker where two meet: the feet
    of the middle one are the picture's middle, so the row's is where it is laid, mirrored or not."""
    out = Sheet(sheet.w // 2 + (many - 1) * every, sheet.h // 2)
    for i in range(many):
        for y in range(sheet.h):
            for x in range(sheet.w):
                if sheet.pixels[y * sheet.w + x][3]:
                    out.pixels[y * out.w + x + i * every * 2] = sheet.pixels[y * sheet.w + x]
    return out


# How far apart the bushes of a rank stand.
RANK = 44


def cone_shade() -> Sheet:
    return join(shade(13, 8, 12), cast_up(shade(18, 10, 40, 0.1), 11))


def lamp_light() -> Sheet:
    """The light a lamp already lays on the ground round it: warm, softest at its rim."""
    sheet = Sheet(120, 120)
    for y in range(sheet.h):
        for x in range(sheet.w):
            far = math.hypot(x + 0.5 - sheet.w / 2, y + 0.5 - sheet.h / 2) / (sheet.w / 2)
            if far < 1.0:
                near = (1.0 - far) ** 1.6
                sheet.put(x, y, (255, round(196 + 40 * near), round(96 + 80 * near)), round(150 * near))
    return sheet


# --- what fell -------------------------------------------------------------------------------------


def petals(material: str, seed: int) -> Sheet:
    """Petals the wind carried off a bed, lying where they fell."""
    dice, sheet = random.Random(seed), Sheet(56, 36)
    for _ in range(20):
        turn, far = dice.uniform(0, math.tau), dice.random() ** 0.7
        x, y = sheet.w / 2 + math.cos(turn) * far * (sheet.w / 2 - 6), sheet.h / 2 + math.sin(turn) * far * (sheet.h / 2 - 6)
        base, light = _rgb(PALETTE[material][1]), _rgb(PALETTE[material][2])
        for dx, dy, colour in ((0, 0, light), (1, 0, base), (dice.randrange(3), 1, base)):
            sheet.put(x + dx, y + dy, colour, 235)
    return sheet


def leaves(seed: int) -> Sheet:
    """Leaves blown against something, a few of them turned."""
    dice, sheet = random.Random(seed), Sheet(56, 28)
    for _ in range(24):
        turn, far = dice.uniform(0, math.tau), dice.random() ** 0.7
        x, y = sheet.w / 2 + math.cos(turn) * far * (sheet.w / 2 - 6), sheet.h / 2 + math.sin(turn) * far * (sheet.h / 2 - 6)
        ramp = PALETTE["Wood"] if dice.random() < 0.3 else PALETTE["Leaf"]
        for dx, dy, tone in ((0, 0, 2), (1, 0, 1), (1, 1, 1), (2, 1, 0)):
            sheet.put(x + dx, y + dy, _rgb(ramp[tone]))
    return sheet


# --- the beds --------------------------------------------------------------------------------------

KERB = 5
# How wide a bed's clipped border is, inside the kerb.
BORDER = 10
# How much wider it is along the front: the flowers rise from their feet, so the soil before them would show bare
# and none behind them.
FRONT = 5
SOIL = ("#4a3128", "#5e4032", "#382420")


def bed(w: int, h: int, seed: int) -> Sheet:
    """A flower bed `w` x `h` units across, the kerb of dressed stone outside that: warm brown soil dug in rows,
    in a low clipped border."""
    dice, sheet = random.Random(seed), Sheet(w + KERB * 2, h + KERB * 2)
    stone, k = [_rgb(c) for c in PALETTE["Stone"]], KERB * 2
    for y in range(sheet.h):
        for x in range(sheet.w):
            side = min(x, y, sheet.w - 1 - x, sheet.h - 1 - y)
            if side == 0:
                colour = _rgb(OUTLINE)
            elif side < k - 1:
                lit = min(x, y) == side
                across = y if side in (x, sheet.w - 1 - x) else x
                colour = stone[0] if across % 32 == 0 else (stone[2] if side == 1 and lit or side == k - 2 and not lit else stone[1])
            elif side == k - 1:
                colour = _rgb(OUTLINE)
            else:
                # Dug in rows; the kerb's shade along the north and west.
                row = (y - k) % 16
                colour = _rgb(SOIL[1] if row in (3, 4) and dice.random() < 0.8 else SOIL[2] if row > 11 or min(x, y) < k + 5 else SOIL[0])
                if dice.random() < 0.02:
                    colour = _rgb(dice.choice(SOIL + (PALETTE["Wood"][1],)))
            sheet.put(x, y, colour)
    # A low clipped border inside the kerb, BORDER wide: lit along its outer top edges, dark where it meets the soil.
    leaf = [_rgb(c) for c in PALETTE["Leaf"]]
    for y in range(k, sheet.h - k):
        for x in range(k, sheet.w - k):
            south = sheet.h - k - 1 - y
            south = south if south < 4 else max(4, south - FRONT * 2)
            inside = min(x - k, y - k, sheet.w - k - 1 - x, south)
            if inside < 2 or inside >= BORDER * 2 + dice.randrange(2):
                if inside < BORDER * 2 + 4 and inside > 2:
                    sheet.put(x, y, _rgb(SOIL[2]))
                continue
            sun = inside in (2, 3) and inside == min(x - k, y - k) or inside == BORDER * 2 - 4 and inside not in (x - k, y - k)
            shade = inside >= BORDER * 2 - 3 or inside in (2, 3) and not sun
            grain = dice.random()
            sheet.put(x, y, leaf[0] if shade else leaf[2 if grain < 0.7 else 1] if sun else leaf[1 if grain < 0.62 else 0 if grain < 0.93 else 2])
    return sheet


def looks() -> dict[Path, Callable[[], Sheet]]:
    """Every file drawn here."""
    found: dict[Path, Callable[[], Sheet]] = {
        LYING / "rake@2x.png": lambda: rake(64, 80, 1),
        LYING / "rake_down@2x.png": lambda: rake(64, 80, 2).turned(),
        LYING / "rake_short@2x.png": lambda: rake(8, 80, 9),
        LYING / "rake_short_down@2x.png": lambda: rake(8, 80, 10).turned(),
        LYING / "rake_square@2x.png": lambda: rake_square(160, 3),
        LYING / "rake_lane@2x.png": lambda: rake(64, 48, 12),
        LYING / "rake_lane_short@2x.png": lambda: rake(8, 48, 13),
        LYING / "rake_round@2x.png": lambda: rake_round(ROUND, 14),
        LYING / "lamp_light@2x.png": lamp_light,
        LYING / "petals_fire@2x.png": lambda: petals("Fire", 4),
        LYING / "petals_frost@2x.png": lambda: petals("Bone", 5),
        LYING / "petals_lightning@2x.png": lambda: petals("Arc", 6),
        LYING / "leaves@2x.png": lambda: leaves(7),
        LYING / "leaves_b@2x.png": lambda: leaves(8),
        LYING / "shade_statue@2x.png": lambda: join(shade(50, 20, 13), cast_up(shade(26, 12, 34, 0.7), 10), cast_up(shade(26, 12, 30, 0.1), 42)),
        LYING / "shade_spout@2x.png": lambda: join(shade(52, 18, 12), cast_up(shade(24, 10, 30, 0.6), 10)),
        LYING / "shade_lamp@2x.png": lambda: join(shade(3, 3, 38), cast_up(shade(11, 6, 12), 38)),
        LYING / "shade_bush_cone@2x.png": cone_shade,
        LYING / "shade_bush_cone_2@2x.png": lambda: in_row(cone_shade(), 2, RANK),
        LYING / "shade_bush_cone_3@2x.png": lambda: in_row(cone_shade(), 3, RANK),
        LYING / "shade_bush_balls@2x.png": lambda: join(shade(13, 8, 14), cast_up(shade(17, 10, 14), 11), cast_up(shade(12, 8, 10), 28), cast_up(shade(7, 6, 7), 42)),
        TILES / "bed_tall@2x.png": lambda: bed(96, 160, 11),
        TILES / "bed_wide@2x.png": lambda: bed(160, 96, 12),
        TILES / "bed_square@2x.png": lambda: bed(96, 96, 13),
        TILES / "bed_small@2x.png": lambda: bed(80, 80, 14),
    }
    return found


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
            print(f"{path.relative_to(gs.ROOT)} differs from what tools/gardens_lying_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
