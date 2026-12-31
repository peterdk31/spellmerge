# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Graveyard: a bare hill of dead staffs before the moon, their shades laid long down the grass toward us."""

from __future__ import annotations

import graveyard_art as ga
import graveyard_dusk_art as dusk
import numpy as np
import sprite_rules as sr

from . import land
from ..paint import INK, X, Y, Canvas, along, curve, edge, inside, layered_noise, ramp, rgb, scatter, shade, small
from ..plan import CREST, GRAVEYARD, LIP, MOON, ROAD

GRASS = ramp("#1a1030", "#261742", "#352157", "#47306f", "#5e438a", "#7d61aa", "#a48fd0")
PATH = ramp("#5a466e", "#816a94", "#a893b8", "#d2c2dc")
# The great staffs on the crest: which head, where its foot is, how big, how tall its shaft (units), its lean.
GREAT = (("crook", 42, 1.75, 34, -0.07), ("star", 118, 1.35, 30, 0.05), ("ring", 196, 2.35, 34, -0.03), ("claw", 283, 1.35, 26, 0.09),
         ("moon", 340, 1.9, 31, 0.05), ("leaf", 408, 1.3, 23, 0.12))


# A dead tree's wood under this moon.
WOODEN = np.array([0.50, 0.46, 0.80, 1.0])


def ground() -> np.ndarray:
    return (Y > CREST) & (Y < LIP + 1) & (X < 556 + 14 * (layered_noise(Y / 7, X / 9, 100, 2) - 0.5) + (480 - Y) * 0.2)


def paint(canvas: Canvas) -> None:
    canvas.place = GRAVEYARD
    _wood(canvas)
    hill = ground()
    canvas.own(hill)
    depth = np.clip((Y - CREST) / (LIP - CREST + 1e-6), 0, 1)
    away = np.hypot((X - MOON[0]) / 420, (Y - 300) / 230)
    strokes = (layered_noise(X / 13 + Y / 9, Y / 2.6, 101, 3) - 0.5) * 0.30
    level = 0.86 - away * 0.62 + strokes
    # The light comes over the crest in lanes.
    angle = np.arctan2(X - MOON[0], Y - 206)
    lanes = layered_noise(angle * 11, angle * 0, 102, 2)
    level += np.where(lanes > 0.55, 0.13, 0) * (1 - depth * 0.4)
    level = np.where(Y < CREST + 2.2, 0.99, level)
    shades = _shades() & hill
    level = np.where(shades, level * 0.46, level)
    canvas.lay(hill, shade(level, GRASS, 0.5))
    _path(canvas, hill, shades)
    land.lip(canvas, 0, 566, GRASS[1:6], 103, 6)
    _blades(canvas, hill)
    _stand(canvas)


def _wood(canvas: Canvas) -> None:
    """Behind the crest, small and pale: the wood of all the staffs that lie here."""
    dice = np.random.default_rng(104)
    heads = list(ga.HEADS)
    for i in range(14):
        x = 8 + i * 31 + int(dice.integers(-7, 8))
        head = heads[int(dice.integers(0, len(heads)))]
        rank = dusk.RANKS["far"]
        body = _sheet(dusk.against_light(dusk.staff(head, 0.55 + float(dice.random()) * 0.3, 12 + float(dice.integers(0, 14)), float(dice.random() - 0.5) * 0.24), rank))
        canvas.stand(body, x, CREST[min(x, 1279)] + 8, tint=(0.95, 0.85, 1.12), dark=0.25, toward="#5a4a94")


def _sheet(sheet: "dusk.Sheet") -> np.ndarray:
    pixels = np.array(sheet.pixels, float).reshape(sheet.h, sheet.w, 4) / 255
    held = pixels[..., 3] > 0
    rows, columns = np.flatnonzero(held.any(1)), np.flatnonzero(held.any(0))
    return pixels[rows[0]:rows[-1] + 1, columns[0]:columns[-1] + 1]


def _shades() -> np.ndarray:
    """Every great staff's shade, laid away from the moon."""
    out = np.zeros(X.shape, bool)
    for head, x, scale, tall, _ in GREAT:
        foot = CREST[x] + 4
        dx = (x - MOON[0]) * 0.75
        reach = 150.0
        dy = 118.0
        w = 3.2 * scale
        tip = (x + dx * reach / 150, foot + dy)
        out |= inside([(x - w, foot - 3), (x + w, foot - 3), (tip[0] + w * 2.1, tip[1] - 34), (tip[0] - w * 2.1, tip[1] - 34)])
        big = 9.5 * scale
        round_ = ((X - tip[0]) / big) ** 2 + ((Y - tip[1] + 24) / (big * 0.8)) ** 2
        out |= (round_ < 1) & ((round_ > 0.36) | (head not in ("ring", "crook", "moon")))
    return out


def _path(canvas: Canvas, hill: np.ndarray, shades: np.ndarray) -> None:
    line = curve(ROAD[GRAVEYARD], 2.0)
    far, way = along(line, 16)
    wide = 6.5 + 1.8 * layered_noise(way / 14, way * 0, 105, 2)
    flat = np.hypot(far, 0) < wide
    body = flat & hill
    level = 0.62 + (layered_noise(X / 4, Y / 2.4, 106, 2) - 0.5) * 0.5
    canvas.lay(body, shade(np.where(shades, level * 0.5, level), PATH, 0.6))
    canvas.lay(edge(body, 0, -1), GRASS[0], 0.8)
    canvas.lay(edge(body, 0, 1), GRASS[6], 0.4)


def _blades(canvas: Canvas, hill: np.ndarray) -> None:
    """Tufts along the grass, a few lit pixels each."""
    for x, y in scatter(240, 107, hill & (Y > CREST + 6) & (Y < LIP - 4)):
        here = canvas.day[y, x]
        light = min(1.0, float(here.mean()) * 1.5 + 0.06)
        colour = GRASS[4] * light * 1.7
        for dx, tall in ((-1, 2), (0, 4), (2, 3)):
            canvas.day[max(y - tall, 0):y, min(x + dx, 1279)] = np.clip(colour, 0, 1)


def _stand(canvas: Canvas) -> None:
    for head, x, scale, tall, lean in GREAT:
        rank = dusk.Rank(scale, tall, (24, 15, 44), (58, 40, 88), (222, 214, 255))
        body = _sheet(dusk.against_light(dusk.staff(head, scale, float(tall), lean), rank, 0.16))
        canvas.stand(body, x, CREST[x] + 7)
        heap = (((X - x) / (7 * scale)) ** 2 + ((Y - CREST[x] - 8) / (3.4 * scale)) ** 2 < 1) & (Y < CREST[x] + 9)
        canvas.lay(heap, GRASS[1])
        canvas.lay(edge(heap, 0, -1), GRASS[6])
    things: list[tuple[float, float, np.ndarray, bool]] = []
    stone = {name: small(draw(), 48, 48, 0.46) for name, draw in ga.STONES.items()}
    for name, x, y in (("slab", 78, 346), ("round", 160, 344), ("ring", 236, 338), ("slab", 300, 340), ("round", 372, 344), ("slab", 432, 354),
                       ("round", 140, 392), ("mourner", 186, 394), ("slab", 226, 390), ("round", 296, 394), ("ring", 338, 396), ("slab", 384, 402), ("round", 444, 410),
                       ("slab", 92, 434), ("round", 134, 436), ("ring", 172, 438), ("slab", 216, 436), ("round", 512, 446)):
        things.append((x, y, stone[name], x > MOON[0]))
    tree = small(ga.bare_tree(), ga.TREE_W, ga.TREE_H, 0.84)
    things.append((36, 432, tree * WOODEN, False))
    things.append((486, 366, small(ga.bare_tree(), ga.TREE_W, ga.TREE_H, 0.55) * WOODEN, True))
    fence = small(ga.fence(), 64, 40, 0.5)
    for x, y in ((326, 445), (356, 446), (386, 448)):
        things.append((x, y, fence, False))
    for x, y, body, flip in sorted(things, key=lambda t: t[1]):
        # Its own shade first, away from the moon.
        h, w = body.shape[:2]
        dx = (x - MOON[0]) * 0.12
        long = min(h * 0.75, 26)
        shadow = inside([(x - w * 0.36, y - 1), (x + w * 0.36, y - 1), (x + w * 0.42 + dx, y + long), (x - w * 0.42 + dx, y + long)]) & (canvas.region == GRAVEYARD) & (Y < LIP)
        canvas.dim(shadow, 0.5, "#140c28")
        canvas.stand(body, x, y, tint=(0.82, 0.74, 1.02), flip=flip)
    _house(canvas)
    _grave(canvas)
    for x, y in ((64, 372), (340, 350), (418, 424), (548, 440)):
        lantern(canvas, x, y)


def _house(canvas: Canvas) -> None:
    """The little house of stone the stairs out of the Vaults come up in."""
    stone = dict(material="Slate", surface="speckle", raised=True)
    parts = [
        sr.box(5, 20, 47, 52, seed=2, **stone), sr.box(2, 48, 50, 54, seed=3, **stone),
        sr.poly([(0, 21), (26, 5), (52, 21), (52, 24), (0, 24)], seed=4, **stone),
        sr.box(9, 24, 14, 48, seed=5, **stone), sr.box(38, 24, 43, 48, seed=6, **stone),
        sr.poly([(17, 53), (17, 34), (20, 29), (26, 27), (32, 29), (35, 34), (35, 53)], colour="#0d0b1c"),
        sr.ring((26, 15), 4.2, 2.4, material="Bone"),
    ]
    body = small(parts, 52, 55, 0.72)
    canvas.stand(body, 462, 455, tint=(0.86, 0.80, 1.08))
    canvas.lit(462, 446, 34, "#ff9a3c", 0.7, 0.7)
    glow = inside([(452, 453), (452, 442), (456, 436), (462, 434), (468, 436), (472, 442), (472, 453)])
    canvas.burn(glow & (Y > 440), rgb("#5a2c2c"))
    canvas.burn(glow & (Y > 449), rgb("#c4622a"))


def _grave(canvas: Canvas) -> None:
    """The open grave the moon falls through into the Vaults."""
    pit = (np.abs(X - 268) < 14 - np.abs(Y - 434) * 0.3) & (np.abs(Y - 434) < 6)
    canvas.lay(pit, rgb("#0c0818"))
    canvas.lay(edge(pit, 0, 1), rgb("#b9a8dc"))
    canvas.ink_round(pit, rgb("#3a2438"))
    heap = ((X - 292) / 11) ** 2 + ((Y - 436) / 6) ** 2 < 1
    canvas.lay(heap & (Y < 438), shade(0.7 - (X - 282) / 40 + (layered_noise(X / 2, Y / 2, 108, 2) - 0.5) * 0.4, land.EARTH))
    canvas.lay((np.abs(X - 296 - (Y - 420) * -0.16) < 0.9) & (Y > 412) & (Y < 432), rgb("#b27a4a"))


def lantern(canvas: Canvas, x: float, y: float) -> None:
    """An iron lantern with its cold blue flame."""
    post = (np.abs(X - x) < 1.2) & (Y > y - 27) & (Y < y)
    arm = (X > x - 1) & (X < x + 8) & (np.abs(Y - y + 27) < 1)
    canvas.own(post | arm)
    canvas.lay(post | arm, INK)
    canvas.lay(post & (X < x), rgb("#7a7694"))
    box = (np.abs(X - x - 7) < 3.4) & (Y > y - 25) & (Y < y - 16)
    canvas.own(box)
    canvas.lay(box, INK)
    canvas.burn((np.abs(X - x - 7) < 2) & (Y > y - 23.5) & (Y < y - 17), rgb("#4fd6dc"))
    canvas.burn((np.abs(X - x - 7) < 1) & (Y > y - 22) & (Y < y - 18), rgb("#e6fffb"))
    canvas.lit(x + 7, y - 18, 46, "#4fc8e8", 0.75, 0.85, halo=0.2)


