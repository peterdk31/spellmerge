#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' props, drawn at 2x detail (docs/milestones/castle-gardens.md, CG3): clipped hedges tall and
cut, the wizard's statue, lamps, and bushes in pots.

    tools/gardens_art.py            # writes every file
    tools/gardens_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from graveyard_art import strokes  # noqa: E402
from prop_shapes import spine  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
Point = tuple[float, float]
LEAF = PALETTE["Leaf"]
STONE = dict(material="Stone")


# --- the hedges -----------------------------------------------------------------------------------

TALL, LOW = 26, 9
# Each piece: its folder, how wide and how deep its ground is (world units).
HEDGES: dict[str, tuple[int, int]] = {"hedge": (32, 32), "hedge_wide": (128, 32), "hedge_long": (32, 128)}
# How far past its ground its clippings lie, each way (world units).
LITTER = 8
Rows = list[list[str | None]]


def _dice(*values: int) -> random.Random:
    """Dice of a drawing's own: the same for the same `values`, on every machine."""
    return random.Random(" ".join(map(str, values)))


# A leaf's four ways to lie, each a small picture: `l` its lit side, `b` its middle, `d` its side in shade.
LEAVES = (
    (" ll  ", "lbbb ", " bbbd", "  dd "),
    ("  ll ", " bbbl", "dbbb ", " dd  "),
    (" l ", "lbb", "lbd", "bbd", " d "),
    (" l ", "lbb", "bbb", "bdd", " d "),
)
SMALL = (("lb", " d"), ("bl", "d "), ("l", "b", "d"), ("lb", "bd"))


def _leaf(rows: Rows, x: int, y: int, tone: int, turn: int, keep: tuple[int, int, int, int], leaves: tuple[tuple[str, ...], ...] = LEAVES) -> None:
    """One leaf at (x, y), lying one of four ways, its upper left lit and its lower right in shade, only inside
    `keep` (left, top, right, bottom)."""
    for dy, line in enumerate(leaves[turn]):
        for dx, part in enumerate(line):
            if part != " " and keep[0] <= x + dx < keep[2] and keep[1] <= y + dy < keep[3]:
                rows[y + dy][x + dx] = LEAF[max(0, min(2, tone + {"l": 1, "b": 0, "d": -1}[part]))]


def _foliage(rows: Rows, keep: tuple[int, int, int, int], ground: int, share: int, lit: int, seed: int, deep: int) -> None:
    """Leaves over `keep`, back to front on a ground of LEAF shade `ground`: `share` of a hundred places hold a
    leaf of the shade above it, and `lit` of a hundred one of the lightest, in clumps. They
    are laid as for a face `deep` pixels high, so one that grows keeps its leaves."""
    left, top, right, bottom = keep
    for y in range(top, bottom):
        for x in range(left, right):
            rows[y][x] = LEAF[ground]
    dice = _dice(seed, left)
    clumps = [[dice.uniform(-26, 26) for _ in range((right - left) // 26 + 3)] for _ in range(deep // 16 + 3)]
    spots = [(gx, gy) for gy in range(deep // 5 + 2) for gx in range((right - left) // 6 + 2)]
    dice.shuffle(spots)
    for gx, gy in spots:
        x = left - 4 + gx * 6 + dice.randrange(6)
        y = top - 3 + gy * 5 + dice.randrange(5)
        pick, turn = dice.uniform(0, 100) + clumps[max(0, y - top) // 16][max(0, x - left) // 26], dice.randrange(4)
        if pick < share:
            _leaf(rows, x, y, 2 if ground and pick < lit else 1, turn, keep)
        elif ground and pick > 88:
            _leaf(rows, x, y, 0, turn, keep)


def hedge_rows(wide: int, deep: int, high: float, seed: int, cut: float = 0.0) -> Rows:
    """A clipped hedge on `wide` x `deep` world units of ground, `high` tall: its top seen from above, its front face
    under it, both dead straight. The picture is (deep + TALL) tall, the foot at its bottom. `cut` (0 to 1): how
    much of its top is still bare from the shears, brown wood and the pale ends of its twigs where the leaves were."""
    w, h = wide * 2, (deep + TALL) * 2
    face = round(high * 2)
    top, lip = h - deep * 2 - face, h - face
    rows: Rows = [[None] * w for _ in range(h)]
    # Its top lies in the sun, brighter where it was just cut; its face is in shade.
    bare = cut > 0.5
    _foliage(rows, (1, top + 1, w - 1, lip), 0 if bare else 1, round(52 * (1.0 - 0.6 * cut)), 2, seed, deep * 2)
    _foliage(rows, (1, lip, w - 1, h - 1), 0, 46, 0, seed + 3, TALL * 2)
    dice = _dice(seed, 21)
    for _ in range(wide * deep // 9):
        x, y, roll, way = 3 + dice.randrange(w - 9), top + 3 + dice.randrange(max(1, lip - top - 8)), dice.random(), dice.choice((-1, 1))
        if roll >= cut:
            continue
        # A twig lying along or running down into the hedge, one in three with its pale cut end showing.
        for i in range(3 + round(roll * 5) % 3):
            rows[y + i // 2][max(1, min(w - 2, x + 2 + way * i))] = PALETTE["Wood"][1 if i < 3 else 0]
        if roll < 0.35:
            rows[y][x + 2], rows[y][x + 3], rows[y + 1][x + 2] = PALETTE["Bone"][1], PALETTE["Wood"][2], PALETTE["Wood"][2]
    # The low sun: a crisp gold line where the shears went along the west and north edges, and along the front's lip.
    for x in range(1, w - 1):
        rows[top + 1][x] = LEAF[2]
        rows[lip - 1][x] = LEAF[2]
        if sr._hash(x // 3, seed, 31) % 100 < 60:
            rows[top + 2][x] = LEAF[2]
        rows[lip][x] = LEAF[0]
        rows[lip + 1][x] = LEAF[0]
        rows[h - 2][x] = rows[h - 3][x] = LEAF[0]
    for y in range(top + 1, h - 1):
        in_top = y < lip
        rows[y][1] = LEAF[2] if in_top else LEAF[1]
        if sr._hash(y // 3, seed, 32) % 100 < 60:
            rows[y][2] = LEAF[2] if in_top else LEAF[1]
        rows[y][w - 2] = LEAF[1] if in_top else LEAF[0]
    for x in range(w):
        rows[top][x] = rows[h - 1][x] = OUTLINE
    for y in range(top, h):
        rows[y][0] = rows[y][w - 1] = OUTLINE
    return rows


def _twigs(rows: Rows, wide: int, seed: int) -> None:
    """What the shears missed: a few stray sprigs of leaves over the top edge, in their own outline."""
    w, top = wide * 2, 0
    while rows[top][w // 2] is None:
        top += 1
    marks: dict[tuple[int, int], str] = {}
    for i in range(max(1, wide // 40)):
        x = 8 + sr._hash(i, seed, 41) % (w - 18)
        lean = 1 if sr._hash(i, seed, 42) % 2 else -1
        for dx, dy, shade in ((0, 0, 1), (0, -1, 1), (0, -2, 1), (lean, -3, 1), (lean, -4, 2), (lean * 2, -4, 2), (lean * 2, -5, 2), (-lean, -2, 1), (-lean * 2, -3, 2), (-lean * 3, -3, 2), (lean, -2, 0), (lean * 2, -3, 0)):
            marks[(x + dx, top + dy)] = LEAF[shade]
    for (x, y) in marks:
        for dx, dy in ((-1, 0), (1, 0), (0, -1)):
            if (x + dx, y + dy) not in marks and 0 <= y + dy < top and rows[y + dy][x + dx] is None:
                rows[y + dy][x + dx] = OUTLINE
    for (x, y), colour in marks.items():
        rows[y][x] = colour


# Room over a tall hedge's top for its stray twigs (world units).
STRAY = 4


def _canvas(rows: Rows) -> Canvas:
    canvas = Canvas(len(rows[0]), len(rows))
    canvas.pixels = rows
    return canvas


def hedge(name: str, high: float, cut: float = 0.0) -> Canvas:
    wide, deep = HEDGES[name]
    seed = 1 + list(HEDGES).index(name) * 50
    rows: Rows = [[None] * (wide * 2) for _ in range(STRAY * 2)] + hedge_rows(wide, deep, high, seed, cut)
    if high == TALL:
        _twigs(rows, wide, seed)
    return _canvas(rows)


def growing(name: str) -> Canvas:
    """Four frames from the low hedge to the tall one, the last held."""
    frames = [hedge(name, high, cut) for high, cut in ((LOW + 3, 0.75), (LOW + 8, 0.5), (TALL - 4, 0.2), (TALL, 0.0))]
    sheet = Canvas(frames[0].width * 4, frames[0].height)
    for i, frame in enumerate(frames):
        sheet.blit(frame, i * frame.width, 0)
    return sheet


def _litter(name: str) -> list[tuple[int, int, int]]:
    """Where a cut hedge's clippings lie round it: (x, y, a roll), in the picture's pixels."""
    wide, deep = HEDGES[name]
    w, h, out = (wide + LITTER * 2) * 2, (deep + LITTER * 2) * 2, LITTER * 2
    found = []
    dice = _dice(77, wide, deep)
    for _ in range((wide + deep) * 3):
        x, y, roll = 2 + dice.randrange(w - 6), 2 + dice.randrange(h - 6), dice.randrange(4096)
        if out + 2 <= x < w - out - 4 and out + 2 <= y < h - out - 4:
            continue  # (Under the hedge.)
        found.append((x, y, roll))
    return found


def clippings(name: str) -> Canvas:
    """Leaves and twigs lying round a cut hedge."""
    wide, deep = HEDGES[name]
    w, h = (wide + LITTER * 2) * 2, (deep + LITTER * 2) * 2
    rows: Rows = [[None] * w for _ in range(h)]
    for x, y, roll in _litter(name):
        if roll % 9 == 0:
            for i in range(4):
                rows[y + i // 2][x + i] = PALETTE["Wood"][1 if i else 2]
        else:
            _leaf(rows, x, y, 1 if roll % 3 else 2, roll % 4, (0, 0, w, h), SMALL)
    return _canvas(rows)


def clippings_burning(name: str) -> Canvas:
    """The same clippings alight: four frames of small flames, each clipping's own height."""
    wide, deep = HEDGES[name]
    w, h = (wide + LITTER * 2) * 2, (deep + LITTER * 2) * 2
    sheet = Canvas(w * 4, h)
    fire, spark = PALETTE["Fire"], PALETTE["Spark"]
    for frame in range(4):
        for x, y, roll in _litter(name):
            for dx in range(4):
                sheet.pixels[y + 1][frame * w + x + dx] = PALETTE["Wood"][0]
            if roll % 3:
                continue
            tall = 4 + (roll // 3 + frame * 5) % 6
            for up in range(tall):
                half = (3 if up < 2 else 2) - (up * 2) // tall
                for dx in range(-half, half + 1):
                    if 0 <= y - up and 0 <= x + 1 + dx < w:
                        colour = spark[2] if abs(dx) < half - 1 and up < tall // 3 else (fire[2] if abs(dx) < half and up < tall * 0.6 else (fire[1] if up < tall - 1 else fire[0]))
                        sheet.pixels[y - up][frame * w + x + 1 + dx] = colour
    return sheet


# --- bushes ---------------------------------------------------------------------------------------


def leafy(canvas: Canvas, seed: int) -> Canvas:
    """The bushes' smooth leaf shapes broken up into leaves: each drawn in the shade its place had."""
    old = [row[:] for row in canvas.pixels]
    green = set(LEAF)
    dice = _dice(seed)
    for gy in range(canvas.height // 3):
        for gx in range(canvas.width // 4):
            roll = dice.randrange(4096)
            x, y = gx * 4 + dice.randrange(4), gy * 3 + dice.randrange(3)
            spots = [(x + dx, y + dy) for dx in range(4) for dy in range(4)]
            if any(px >= canvas.width or py >= canvas.height or old[py][px] not in green for px, py in spots):
                continue
            tone = LEAF.index(old[y][x])  # type: ignore[arg-type]
            _leaf(canvas.pixels, x, y, max(0, tone - (1 if roll % 5 == 0 else 0)), (roll >> 8) % 4, (0, 0, canvas.width, canvas.height), SMALL)
            if roll % 3 == 0:
                canvas.pixels[y + 2][x + 1] = LEAF[max(0, tone - 1)]
    return canvas


# --- what stands ----------------------------------------------------------------------------------

STATUE_W, STATUE_H = 64, 104


def statue() -> list[Part]:
    """The wizard in stone, looking wise: chin up, a staff in one hand, the other raised to make a point."""
    parts: list[Part] = [
        box(7.0, 88.0, 57.0, 101.0, 1.4, **STONE), box(11.0, 80.0, 53.0, 89.0, 1.2, **STONE),
        box(24.0, 90.6, 40.0, 97.0, 0.8, colour=PALETTE["Stone"][2], **STONE),
        strokes([[(26.0, 92.6), (38.0, 92.6)], [(27.0, 95.0), (37.0, 95.0)]], PALETTE["Stone"][0], 0.4),
        rod((14.4, 78.0), (14.4, 22.0), 1.5, 1.3, **STONE), ball((14.4, 18.4), 3.8, 3.8, **STONE),
        poly([(22.0, 44.0), (42.0, 44.0), (46.0, 62.0), (49.0, 80.6), (15.6, 80.6), (19.0, 62.0)], 1.8, **STONE),
        strokes([[(27.0, 58.0), (24.6, 80.0)], [(32.0, 62.0), (32.0, 80.0)], [(37.6, 58.0), (40.6, 80.0)]], PALETTE["Stone"][0], 0.55),
        spine([(24.0, 46.0), (18.0, 53.0), (14.6, 58.0)], 4.6, 2.8, **STONE), ball((14.6, 58.4), 2.7, 2.7, **STONE),
        spine([(40.0, 46.0), (48.0, 47.0), (52.0, 38.0)], 4.6, 2.8, **STONE), ball((52.6, 35.6), 2.6, 2.8, **STONE), rod((53.0, 34.0), (53.6, 29.0), 0.9, 0.8, **STONE),
        ball((32.0, 36.6), 7.4, 8.0, **STONE),
        poly([(24.6, 37.0), (39.4, 37.0), (38.6, 50.0), (32.6, 63.0), (30.6, 61.0), (25.4, 50.0)], 1.6, colour=PALETTE["Stone"][2], **STONE),
        strokes([[(29.0, 42.0), (30.4, 56.0)], [(35.0, 42.0), (33.4, 57.0)]], PALETTE["Stone"][1], 0.45),
        strokes([[(27.4, 34.4), (30.2, 34.8)], [(33.8, 34.8), (36.6, 34.4)]], PALETTE["Stone"][0], 0.6),
        ball((32.0, 38.0), 1.8, 2.4, **STONE),
        ball((32.0, 29.6), 15.4, 3.6, **STONE),
        poly([(22.4, 28.6), (27.0, 14.0), (32.0, 5.0), (39.6, 2.0), (37.0, 9.0), (38.6, 16.0), (41.6, 28.6)], 1.8, **STONE),
        strokes([[(22.8, 26.0), (32.0, 27.4), (41.0, 26.0)]], PALETTE["Stone"][0], 0.7),
        # Moss where the sun never comes: the hat's brim, a shoulder, the hem, the plinth.
        *(ball((x, y), rx, ry, material="Leaf", surface="pores") for x, y, rx, ry in (
            (43.6, 29.0, 3.0, 1.6), (41.6, 45.6, 2.6, 1.9), (46.4, 77.4, 2.8, 2.6), (52.6, 82.0, 3.0, 1.7), (54.6, 90.4, 2.6, 2.4), (49.4, 100.0, 3.4, 1.4))),
        # A bird has the hat to itself.
        poly([(17.6, 25.4), (21.4, 23.6), (21.0, 26.6)], 0.5, colour=PALETTE["Wood"][0], material="Wood"),
        ball((23.4, 24.4), 2.9, 2.3, material="Wood"), ball((25.4, 21.6), 1.8, 1.7, material="Wood"),
        ball((24.2, 25.4), 1.5, 1.0, colour=PALETTE["Bone"][1], material="Bone"), rod((27.2, 21.8), (28.4, 22.1), 0.5, 0.2, colour=PALETTE["Spark"][1], material="Spark"),
    ]
    return parts


LAMP_W, LAMP_H = 24, 64


def lamp() -> list[Part]:
    """A garden lamp on its post."""
    glass = PALETTE["Fire"][2]
    return [
        box(7.0, 58.6, 17.0, 62.0, 0.8, **STONE), box(9.0, 55.6, 15.0, 59.0, 0.7, **STONE), rod((12.0, 57.0), (12.0, 22.0), 1.4, 1.2, **STONE),
        box(6.4, 19.4, 17.6, 22.0, 0.6, **STONE),
        box(7.0, 8.6, 17.0, 19.6, 0.5, colour=glass, material="Fire"), box(9.6, 10.0, 14.4, 19.0, 0.0, colour=PALETTE["Spark"][2], material="Spark"),
        rod((12.0, 8.6), (12.0, 19.6), 0.5, 0.5, colour=PALETTE["Stone"][0], **STONE),
        poly([(4.4, 9.0), (8.0, 4.6), (16.0, 4.6), (19.6, 9.0)], 0.8, **STONE), ball((12.0, 3.4), 1.7, 1.7, **STONE),
    ]


BUSH_W, BUSH_H = 32, 64


def pot(cx: float, foot: float) -> list[Part]:
    clay = dict(material="Wood", colour=PALETTE["Wood"][2])
    return [poly([(cx - 7.0, foot - 12.0), (cx + 7.0, foot - 12.0), (cx + 5.0, foot), (cx - 5.0, foot)], 1.0, **clay), box(cx - 8.4, foot - 14.6, cx + 8.4, foot - 11.0, 0.8, **clay)]  # type: ignore[arg-type]


def cone() -> list[Part]:
    bush = poly([(16.0, 4.0), (26.4, 46.6), (24.0, 49.0), (8.0, 49.0), (5.6, 46.6)], 2.6, material="Leaf")
    return [*pot(16.0, 62.0), bush]


def balls() -> list[Part]:
    return [*pot(16.0, 62.0), rod((16.0, 50.0), (16.0, 16.0), 1.2, 1.2, material="Wood"),
            *(ball((16.0, y), r, r, material="Leaf") for y, r in ((39.0, 11.0), (21.6, 7.6), (9.6, 5.0)))]


def looks() -> dict[Path, Callable[[], Canvas]]:
    """Every file drawn here."""
    found: dict[Path, Callable[[], Canvas]] = {
        PROPS / "garden_statue/still@2x.png": lambda: sr.draw(statue(), STATUE_W, STATUE_H),
        PROPS / "garden_lamp/still@2x.png": lambda: sr.draw(lamp(), LAMP_W, LAMP_H),
        PROPS / "bush_cone/still@2x.png": lambda: leafy(sr.draw(cone(), BUSH_W, BUSH_H), 5),
        PROPS / "bush_balls/still@2x.png": lambda: leafy(sr.draw(balls(), BUSH_W, BUSH_H), 9),
    }
    for name in HEDGES:
        found[PROPS / name / "tall@2x.png"] = lambda name=name: hedge(name, TALL)
        found[PROPS / name / "low@2x.png"] = lambda name=name: hedge(name, LOW, 1.0)
        found[PROPS / name / "growing@2x.png"] = lambda name=name: growing(name)
        found[PROPS / name / "clippings@2x.png"] = lambda name=name: clippings(name)
        found[PROPS / name / "clippings_burning@2x.png"] = lambda name=name: clippings_burning(name)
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
            print(f"{path.relative_to(ROOT)} differs from what tools/gardens_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
