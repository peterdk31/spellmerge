#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle gardens' props, drawn at 2x detail (docs/milestones/castle-gardens.md, "He is watching"): hedges clipped like
battlements, tall and cut, the wizard's statue, lamps lit and dead, and bushes in pots, all under the moon.

    tools/gardens_art.py            # writes every file
    tools/gardens_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from garden_night import MOONLIGHT, NIGHT, SMALL, YEW, Lie, Rows, ball as yew_ball, blank, cone as yew_cone, foliage, lay, leaf, sprinkled  # noqa: E402
from graveyard_art import strokes  # noqa: E402
from prop_shapes import spine  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, ball, box, poly, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
PROPS = ROOT / "content/props"
Point = tuple[float, float]
STONE = dict(material="Slate")
SLATE = PALETTE["Slate"]


# --- the hedges -----------------------------------------------------------------------------------

TALL, LOW = 26, 9
# Each piece: its folder, how wide and how deep its ground is (world units).
HEDGES: dict[str, tuple[int, int]] = {"hedge": (32, 32), "hedge_wide": (128, 32), "hedge_long": (32, 128)}
# How far past its ground its clippings lie, each way (world units).
LITTER = 8
# Its top is cut like the castle's battlements: a block stands and a gap follows, every BLOCK + GAP pixels, the block this
# much higher on a tall hedge and on a cut one.
BLOCK, GAP = 36, 28
RISE = {TALL: 12, LOW: 5}
# Room over a tall hedge's ground for its blocks (world units).
OVER = 6


def _dice(*values: int) -> random.Random:
    """Dice of a drawing's own: the same for the same `values`, on every machine."""
    return random.Random(" ".join(map(str, values)))


def _block(at: int) -> tuple[bool, int]:
    """Whether a block of the battlements stands `at` pixels along the hedge, and how far into the block or the gap that is."""
    into = at % (BLOCK + GAP)
    return (True, into) if into < BLOCK else (False, into - BLOCK)


def hedge_rows(wide: int, deep: int, high: int, seed: int) -> Rows:
    """A clipped hedge on `wide` x `deep` world units of ground, `high` tall: its top seen from above, cut like
    battlements along its length, its front face under it in the dark. The foot is the picture's bottom; every line of
    it is dead straight, so one piece runs on into the next."""
    w, h, face, rise = wide * 2, (deep + TALL + OVER) * 2, high * 2, RISE[high]
    top, lip = h - deep * 2 - face, h - face
    along = wide >= deep
    rows = blank(w, h)
    parts: dict[tuple[int, int], str] = {}

    def lie(x: int, y: int) -> Lie | None:
        if y < top - rise:
            return None
        if along:
            stands, into = _block(x)
            long = BLOCK if stands else GAP
            up = rise if stands else 0
            if y < top - up:
                return None
            if y < lip - up:
                # A top: rounded off at its ends and its long sides, the gap in the shade of the block west of it.
                v = (y - (top - up)) / (deep * 2) * 2 - 1
                u = into / long * 2 - 1
                shade = -0.5 if not stands and into < 9 else -0.24 if not stands else -0.03
                parts[x, y] = "top"
                return (_round(u, 7) * 0.7 if stands else 0.0, _round(v, 5) * 0.8, shade)
        else:
            # Its blocks go down the picture: a block's top lies over the end of the gap north of it, its own low
            # front over the start of its last pixels.
            down = y - top
            stands, into = _block(down)
            if down < 0 or (not stands and into >= GAP - rise):
                stands, into = True, (down + rise) % (BLOCK + GAP)
                if y >= lip - rise and down >= 0:
                    stands, into = False, GAP - 1
            elif stands and into < BLOCK - rise:
                into += rise
            elif stands and y < lip:
                parts[x, y] = "step"
                return (_round(x / (w - 1) * 2 - 1, 7) * 0.6, 0.62, -0.02)
            if y < lip:
                shade = -0.5 if not stands and into < 11 else -0.24 if not stands else -0.03
                parts[x, y] = "top"
                v = into / BLOCK * 2 - 1
                return (_round(x / (w - 1) * 2 - 1, 5) * 0.8, _round(v, 7) * 0.7 if stands else 0.0, shade)
        # The front: the block's own part of it a little lighter, all of it falling into the dark at its foot.
        parts[x, y] = "front"
        step = along and y < lip + (0 if _block(x)[0] else 1)
        return ((x / (w - 1) * 2 - 1) * 0.3 if not along else 0.0, 0.62, (-0.02 if step else -0.08 - 0.62 * ((y - lip) / face) ** 0.7))

    foliage(rows, lie, seed, 6, 0.6)
    sprinkled(rows, seed)
    dice = _dice(seed, 21)
    for (x, y), part in parts.items():
        above, below = parts.get((x, y - 1)), parts.get((x, y + 1))
        if y == h - 1 or above is None:
            rows[y][x] = OUTLINE
        elif part == "top" and below in ("front", "step"):
            # The moon along the lip, where the shears went.
            rows[y][x] = MOONLIGHT[0] if dice.random() < 0.72 else YEW[2]
        elif above == "top" and part != "top":
            rows[y][x] = YEW[0]
        elif part == "top" and parts.get((x, y - 2)) is None:
            rows[y][x] = MOONLIGHT[1 if dice.random() < 0.4 else 0] if not along or _block(x)[0] else MOONLIGHT[0]
        elif along and part != "front" and _block(x) == (True, 0) or part == "step" and x == 0:
            rows[y][x] = MOONLIGHT[0] if dice.random() < 0.8 else YEW[2]
        elif along and y < lip and _block(x) == (False, 0):
            rows[y][x] = YEW[0]
    if high == LOW:
        _twigs(rows, parts, dice)
    return rows


def _round(at: float, sharp: int) -> float:
    """How far a clipped top leans `at` -1 to 1 across it: flat, and round at its edges."""
    return math.copysign(abs(at) ** sharp, at)


def _twigs(rows: Rows, parts: dict[tuple[int, int], str], dice: random.Random) -> None:
    """The pale ends of the twigs a cut top shows, where most of its leaves were."""
    spots = [at for at, part in parts.items() if part == "top" and all(parts.get((at[0] + dx, at[1] + dy)) == "top" for dx in (-2, 3) for dy in (-3, 3))]
    for x, y in dice.sample(spots, len(spots) // 110):
        rows[y][x], rows[y][x + 1], rows[y + 1][x + 1] = PALETTE["Bone"][0], PALETTE["Wood"][2], PALETTE["Wood"][0]


def _canvas(rows: Rows) -> Canvas:
    canvas = Canvas(len(rows[0]), len(rows))
    canvas.pixels = rows
    return canvas


def hedge(name: str, high: int) -> Canvas:
    wide, deep = HEDGES[name]
    return _canvas(hedge_rows(wide, deep, high, 1 + list(HEDGES).index(name) * 50))


def clippings(name: str) -> Canvas:
    """A few leaves and twigs lying round a cut hedge."""
    wide, deep = HEDGES[name]
    w, h, out = (wide + LITTER * 2) * 2, (deep + LITTER * 2) * 2, LITTER * 2
    rows, dice = blank(w, h), _dice(77, wide, deep)
    for _ in range(wide + deep):
        x, y, roll = 2 + dice.randrange(w - 6), 2 + dice.randrange(h - 6), dice.randrange(4096)
        if out + 2 <= x < w - out - 4 and out + 2 <= y < h - out - 4:
            continue  # (Under the hedge.)
        if roll % 11 == 0:
            for i in range(4):
                rows[y + i // 2][x + i] = PALETTE["Wood"][1 if i else 2]
        else:
            leaf(rows, x, y, 2, roll % 4, (0, 0, w, h), SMALL)
    return _canvas(rows)


# --- what stands ----------------------------------------------------------------------------------

STATUE_W, STATUE_H = 64, 104


def statue() -> list[Part]:
    """The wizard in stone, looking wise: chin up, a staff in one hand, the other raised to make a point."""
    parts: list[Part] = [
        box(7.0, 88.0, 57.0, 101.0, 1.4, **STONE), box(11.0, 80.0, 53.0, 89.0, 1.2, **STONE),
        box(24.0, 90.6, 40.0, 97.0, 0.8, colour=SLATE[2], **STONE),
        strokes([[(26.0, 92.6), (38.0, 92.6)], [(27.0, 95.0), (37.0, 95.0)]], SLATE[0], 0.4),
        rod((14.4, 78.0), (14.4, 22.0), 1.5, 1.3, **STONE), ball((14.4, 18.4), 3.8, 3.8, **STONE),
        poly([(22.0, 44.0), (42.0, 44.0), (46.0, 62.0), (49.0, 80.6), (15.6, 80.6), (19.0, 62.0)], 1.8, **STONE),
        strokes([[(27.0, 58.0), (24.6, 80.0)], [(32.0, 62.0), (32.0, 80.0)], [(37.6, 58.0), (40.6, 80.0)]], SLATE[0], 0.55),
        spine([(24.0, 46.0), (18.0, 53.0), (14.6, 58.0)], 4.6, 2.8, **STONE), ball((14.6, 58.4), 2.7, 2.7, **STONE),
        spine([(40.0, 46.0), (48.0, 47.0), (52.0, 38.0)], 4.6, 2.8, **STONE), ball((52.6, 35.6), 2.6, 2.8, **STONE), rod((53.0, 34.0), (53.6, 29.0), 0.9, 0.8, **STONE),
        ball((32.0, 36.6), 7.4, 8.0, **STONE),
        poly([(24.6, 37.0), (39.4, 37.0), (38.6, 50.0), (32.6, 63.0), (30.6, 61.0), (25.4, 50.0)], 1.6, colour=SLATE[2], **STONE),
        strokes([[(29.0, 42.0), (30.4, 56.0)], [(35.0, 42.0), (33.4, 57.0)]], SLATE[1], 0.45),
        strokes([[(27.4, 34.4), (30.2, 34.8)], [(33.8, 34.8), (36.6, 34.4)]], SLATE[0], 0.6),
        ball((32.0, 38.0), 1.8, 2.4, **STONE),
        ball((32.0, 29.6), 15.4, 3.6, **STONE),
        poly([(22.4, 28.6), (27.0, 14.0), (32.0, 5.0), (39.6, 2.0), (37.0, 9.0), (38.6, 16.0), (41.6, 28.6)], 1.8, **STONE),
        strokes([[(22.8, 26.0), (32.0, 27.4), (41.0, 26.0)]], SLATE[0], 0.7),
        # Moss where the sun never comes: the hat's brim, a shoulder, the hem, the plinth.
        *(ball((x, y), rx, ry, material="Yew", surface="pores") for x, y, rx, ry in (
            (43.6, 29.0, 3.0, 1.6), (41.6, 45.6, 2.6, 1.9), (46.4, 77.4, 2.8, 2.6), (52.6, 82.0, 3.0, 1.7), (54.6, 90.4, 2.6, 2.4), (49.4, 100.0, 3.4, 1.4))),
        # A bird has the hat to itself.
        poly([(17.6, 25.4), (21.4, 23.6), (21.0, 26.6)], 0.5, colour=PALETTE["Wood"][0], material="Wood"),
        ball((23.4, 24.4), 2.9, 2.3, material="Wood"), ball((25.4, 21.6), 1.8, 1.7, material="Wood"),
        ball((24.2, 25.4), 1.5, 1.0, colour=PALETTE["Bone"][1], material="Bone"), rod((27.2, 21.8), (28.4, 22.1), 0.5, 0.2, colour=PALETTE["Spark"][1], material="Spark"),
    ]
    return parts


LAMP_W, LAMP_H = 24, 64


def lamp(lit: bool = True) -> list[Part]:
    """A garden lamp on its post; not `lit`: its glass dark, one pane gone."""
    glass = PALETTE["Fire"][2] if lit else YEW[0]
    flame = dict(colour=PALETTE["Spark"][2], material="Spark") if lit else dict(colour=YEW[1], material="Yew")
    return [
        box(7.0, 58.6, 17.0, 62.0, 0.8, **STONE), box(9.0, 55.6, 15.0, 59.0, 0.7, **STONE), rod((12.0, 57.0), (12.0, 22.0), 1.4, 1.2, **STONE),
        box(6.4, 19.4, 17.6, 22.0, 0.6, **STONE),
        box(7.0, 8.6, 17.0, 19.6, 0.5, colour=glass, material="Fire" if lit else "Yew"), box(9.6, 10.0, 14.4, 19.0, 0.0, **flame),  # type: ignore[arg-type]
        rod((12.0, 8.6), (12.0, 19.6), 0.5, 0.5, colour=SLATE[0], **STONE),
        poly([(4.4, 9.0), (8.0, 4.6), (16.0, 4.6), (19.6, 9.0)], 0.8, **STONE), ball((12.0, 3.4), 1.7, 1.7, **STONE),
    ]


def dead_lamp() -> Canvas:
    """A lamp nobody lights any more: ivy up its post and over its glass."""
    canvas = sr.draw(lamp(False), LAMP_W, LAMP_H)
    dice, keep = _dice(6, 14), (0, 2, LAMP_W * 2, LAMP_H * 2 - 2)
    spots = []
    for i in range(96):
        up = i / 95
        # Up the post it winds round, and over the lantern it hangs.
        spots.append((22 + 6 * math.sin(up * 15.0) + dice.uniform(-3, 3), 118 - 92 * up, 1))
    spots += [(dice.uniform(9, 36), dice.uniform(8, 40), 1) for _ in range(34)]
    for x, y, tone in sorted(spots, key=lambda at: at[1]):
        leaf(canvas.pixels, round(x), round(y), tone + dice.randrange(2), dice.randrange(4), keep)
    lay(canvas.pixels, outlined_sprigs(canvas.pixels))
    return canvas


def outlined_sprigs(rows: Rows) -> Rows:
    """The outline round what grew past a thing's own: every clear pixel beside a leaf."""
    h, w = len(rows), len(rows[0])
    found, leaves = blank(w, h), set(NIGHT)
    for y in range(h):
        for x in range(w):
            if rows[y][x] is None and any(0 <= x + dx < w and 0 <= y + dy < h and rows[y + dy][x + dx] in leaves for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))):
                found[y][x] = OUTLINE
    return found


BUSH_W, BUSH_H = 32, 64


def pot(cx: float, foot: float) -> list[Part]:
    """A pot of slate, a band round it, the moon on its rim."""
    return [
        poly([(cx - 7.4, foot - 12.0), (cx + 7.4, foot - 12.0), (cx + 5.4, foot), (cx - 5.4, foot)], 1.2, **STONE),
        strokes([[(cx - 6.4, foot - 5.4), (cx, foot - 4.6), (cx + 6.4, foot - 5.4)]], SLATE[0], 0.5),
        box(cx - 8.8, foot - 15.0, cx + 8.8, foot - 11.0, 0.8, **STONE), box(cx - 6.8, foot - 1.6, cx + 6.8, foot + 0.6, 0.5, **STONE),
    ]


def potted(bush: Callable[[Rows], None]) -> Canvas:
    """A bush of clipped yew in its pot."""
    canvas = sr.draw([*pot(16.0, 62.0), rod((16.0, 50.0), (16.0, 14.0), 1.3, 1.2, material="Wood")], BUSH_W, BUSH_H)
    bush(canvas.pixels)
    return canvas


def cone(rows: Rows) -> None:
    yew_cone(rows, 32.0, 6.0, 98.0, 22.0, 5)


def balls(rows: Rows) -> None:
    for i, (y, r) in enumerate(((78.0, 21.0), (43.0, 15.0), (18.0, 10.0))):
        yew_ball(rows, 32.0, y, r, r, 9 + i)


def looks() -> dict[Path, Callable[[], Canvas]]:
    """Every file drawn here."""
    found: dict[Path, Callable[[], Canvas]] = {
        PROPS / "garden_statue/still@2x.png": lambda: sr.draw(statue(), STATUE_W, STATUE_H),
        PROPS / "garden_lamp/still@2x.png": lambda: sr.draw(lamp(), LAMP_W, LAMP_H),
        PROPS / "garden_lamp_dead/still@2x.png": dead_lamp,
        PROPS / "bush_cone/still@2x.png": lambda: potted(cone),
        PROPS / "bush_balls/still@2x.png": lambda: potted(balls),
    }
    for name in HEDGES:
        found[PROPS / name / "tall@2x.png"] = lambda name=name: hedge(name, TALL)
        found[PROPS / name / "low@2x.png"] = lambda name=name: hedge(name, LOW)
        found[PROPS / name / "clippings@2x.png"] = lambda name=name: clippings(name)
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
