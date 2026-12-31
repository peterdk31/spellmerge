# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The lost shore: the sea under a last ember of the sun, cut open to its bed, a wreck, the beach, and the jungle under
the gardens' cliff."""

from __future__ import annotations

import numpy as np

from .. import plan
from ..paint import WIDE, X, Y, curve, rgb
from .green import leafy, palm
from .roads import road, track
from .sheet import INK, LIGHT, SEPIA, Sheet, heights, noise, oval, shape, star

DEEP = "#134a6c"
BEACH = [(652, 478), (740, 502), (830, 520), (920, 524), (1020, 518), (1078, 500),
         (1112, 482), (1136, 486), (1138, 512), (1112, 552), (1062, 590), (980, 612), (900, 622), (850, 632), (812, 632), (760, 590), (700, 520), (652, 478)]
# The foot of the jungle, along the beach.
JUNGLE = curve([(700, 470), (760, 488), (820, 502), (890, 512), (970, 510), (1054, 496)], 2)
STEPS = [(1104, 514), (1076, 482), (1108, 452), (1070, 424), (1080, 402)]


def _jungle_foot(x: np.ndarray | float) -> np.ndarray | float:
    return np.interp(x, JUNGLE[:, 0], JUNGLE[:, 1])


def ember(s: Sheet) -> None:
    """What is left of the sun over the sea."""
    s.begin(plan.SHORE, 500)
    for y, half, colour in ((352, 13, "#ff6430"), (328, 11, "#ff9048"), (306, 7, "#ffbc70")):
        left = 1132 + (plan.HORIZON - y) * 0.5 + 70 * noise(Y / 2.4, y, y, 2) + 20 * np.abs(Y - y) / half
        held = (np.abs(Y - y) < half + 3 * (noise(X / 14, 0, y, 2) - 0.5)) & (X > left) & (X < 1264)
        s.bare(held, 0.4)
        s.wash(held, colour, 0.85, y, 0.3, 0.2, (0, 0))


def sea(s: Sheet) -> None:
    s.begin(plan.SHORE, 501)
    beach = shape(curve(BEACH, 4))
    water = (Y > plan.HORIZON) & (Y < 644) & (X > 800 + 60 * (Y < 470)) & (X < 1262) & ~beach & ((X > 1120) | (Y > 540))
    s.bare(water, 0.55)
    s.wash(water, "#28b0b8", 0.85, 201, 0.45, 0.2, (0, 0))
    s.wash(water & (Y < 440 + 24 * noise(X / 40, 0, 212, 2)), "#4078c0", 0.55, 213, 0.3, 0.2, (0, 0))
    shallow = water & (np.roll(beach, 14, 0) | np.roll(beach, 14, 1) | np.roll(beach, (9, 9), (0, 1)))
    s.bare(shallow, 0.6)
    s.wash(shallow, "#a0ecd8", 0.7, 202, 0.3, 0.35, (0, 0))
    s.wash(water & (Y < 420) & (X > 1140) & (noise(X / 12, Y / 2, 203, 2) > 0.55), "#ff9050", 0.85, 204, 0.2, 0.1, (0, 0))
    with s.pen(DEEP, water) as pen:
        pen.line([(1136, 367), (1262, 366)], 1.8, False, 0.3)
        for _ in range(95):
            x, y = s.rng.uniform(800, 1255), s.rng.uniform(374, 640)
            near = (y - plan.HORIZON) / 270
            long, up = 5 + 17 * near, 2.4 * near + 1
            pen.line([(x - long, y), (x - long * 0.4, y - up), (x, y), (x + long * 0.5, y - up), (x + long, y)], 1 + near * 0.8, wobble=0.2)
    s.bare(beach, 0.55)
    s.wash(beach, "#ffcc6c", 0.7, 205, 0.4, 0.3, (1, 1))
    s.wash(beach & (Y < 530), "#e8986c", 0.4, 206, 0.3, 0.2, (0, 0))
    road(s, plan.SHORE, 8, "#f0b464")
    with s.pen(SEPIA, beach) as pen:
        pen.line([(652, 478), (700, 520), (760, 590), (812, 632)], 2)
        pen.line([(812, 632), (850, 632), (900, 622), (980, 612), (1062, 590), (1112, 552), (1138, 512)], 1.8)
        for _ in range(46):
            x, y = s.rng.uniform(690, 1100), s.rng.uniform(512, 620)
            pen.line([(x, y), (x + s.rng.uniform(8, 20), y + s.rng.uniform(-1.5, 1.5))], 1)
        for _ in range(150):
            pen.dot(s.rng.uniform(700, 1110), s.rng.uniform(520, 628), 0.5)
    _depths(s)
    _wreck(s)


def _depths(s: Sheet) -> None:
    """The sea cut open: its bed, weed, fish, and where it runs over the edge."""
    bed = 690 + 6 * np.sin(X / 58) - 44 * np.clip((906 - X) / 100, 0, 1) ** 1.6
    deep = (Y >= 644) & (Y < bed) & (X > 808) & (X < 1262)
    s.bare(deep, 0.5)
    s.wash(deep, "#1c90b0", 0.9, 207, 0.4, 0.25, (0, 0))
    floor = (Y >= bed) & (Y < bed + 9) & (X > 800) & (X < 1262)
    s.bare(floor, 0.4)
    s.wash(floor, "#f0b060", 0.75, 208, 0.3, 0.2, (0, 0))
    with s.pen() as pen:
        pen.line([(806, 644), (1000, 645), (1262, 644)], 2.2, False, 0.6)
        pen.line(heights(bed[0], 806, 1260, 10), 1.8)
        pen.line(heights(bed[0], 806, 1260, 10, 9), 2)
    with s.pen("#1c6c4c") as pen:
        for x in (838, 852, 996, 1078, 1244):
            for k in range(3):
                y = float(bed[0, x])
                pen.line([(x + k * 5, y), (x + k * 5 + 3, y - 7), (x + k * 5 - 1, y - 14 - k * 4)], 2)
    for x, y, way in ((880, 662, 1), (906, 672, 1), (1040, 660, -1), (1066, 672, -1)):
        fish = oval(x, y, 8, 4) | shape([(x - way * 5, y), (x - way * 13, y - 5), (x - way * 13, y + 5)])
        s.fill(fish, "#ff9030", 0.95, 214, 0.6)
        s.put(oval(x + way * 4, y - 1, 1.1, 1.1), INK)
    s.hatch(deep & (Y > bed - 16), 0, 4, 1, rgb(DEEP), 0.7, 0.4)
    falls = (X > 1118) & (X < 1216) & (Y > 643) & (Y < 706 + 4 * noise(X / 4, 0, 209, 2))
    s.bare(falls, 0.7)
    s.wash(falls & (noise(X / 6, Y / 70, 210, 2) > 0.47), "#48c4d0", 0.85, 211, 0.2, 0.2, (0, 0))
    with s.pen(DEEP, falls) as pen:
        for x in range(1118, 1217, 5):
            pen.line([(x + s.rng.uniform(-1, 1), 645 + s.rng.uniform(0, 16)), (x, s.rng.uniform(672, 706))], 1.4, False, 0.4)


def _wreck(s: Sheet) -> None:
    hull = [(1126, 520), (1140, 527), (1164, 530), (1188, 530), (1196, 534), (1230, 540), (1258, 542), (1254, 560), (1150, 562), (1134, 548)]
    canvas = [(1178, 436), (1240, 430), (1246, 452), (1238, 450), (1240, 470), (1222, 464), (1210, 486), (1202, 468), (1186, 472)]
    wood, sail = shape(hull), shape(canvas)
    s.bare(wood | sail, 0.6)
    s.wash(wood, "#c0603c", 0.9, 212, 0.4, 0.3, (1, 1))
    s.wash(sail, "#e0d4f0", 0.6, 213, 0.3, 0.3, (1, 1))
    s.wash(sail & (np.mod(X, 22) < 10), "#e85848", 0.8, 215, 0.3, 0.2, (0, 0))
    with s.pen() as pen:
        pen.line(hull, 2.2, False, 0.6, close=True)
        pen.line([(1204, 532), (1213, 412)], 4, False)
        pen.line([(1172, 437), (1248, 428)], 3, False)
        pen.line(canvas, 1.6, False, close=True)
        for i in range(3):
            pen.line([(1134 + i * 4, 532 + i * 8), (1254, 546 + i * 5)], 1.2, False)
        for i, high in enumerate((22, 28, 24, 32, 24)):
            pen.line([(1218 + i * 9, 540), (1224 + i * 9, 540 - high)], 2.8)
        for x in (1158, 1178):
            pen.dot(x, 544, 3.4)
    s.hatch(wood & (Y > 545), 62, 3.4)
    s.hatch(sail & (X > 1212), 62, 5, 1, INK, 0.8)
    with s.pen(LIGHT) as pen:
        pen.line([(1122, 564), (1160, 561), (1200, 565), (1258, 562)], 2.4)


def cliff(s: Sheet) -> None:
    """The rock under the gardens, the jungle grown up it, a stream and the steps up."""
    s.begin(plan.SHORE, 502)
    rock = (Y > plan.PLATEAU_LIP) & (Y < plan.CLIFF_FOOT + 26) & (X > 706 + 7 * noise(Y / 11, 0, 150, 2)) & (X < 1144)
    s.bare(rock, 0.55)
    s.wash(rock, "#9c90d4", 0.8, 231, 0.4, 0.2, (1, 0))
    with s.pen(clip=rock) as pen:
        for x in range(1054, 1146, 9):
            top, foot = plan.PLATEAU_LIP[min(x, WIDE - 1)], plan.CLIFF_FOOT[min(x, WIDE - 1)]
            pen.line([(x + s.rng.uniform(-2, 2), top), (x + s.rng.uniform(-6, 3), top + 45), (x + s.rng.uniform(-6, 6), foot + 24)], 1.5)
        pen.line([(1143, 364), (1142, 430), (1144, 488)], 2.6)
    s.hatch(rock & (X > 1096), 62, 4, 1, INK, 0.9, 0.12)
    _jungle(s)
    x = 962
    stream = (np.abs(X - x - 1.6 * np.sin(Y / 11)) < 6) & (Y > plan.PLATEAU_LIP) & (Y < _jungle_foot(x) + 8)
    s.bare(stream, 0.8)
    s.wash(stream, "#78dce8", 0.7, 232, 0.2, 0.2, (0, 0))
    s.outline(stream, sides=((1, 0), (-1, 0)))
    with s.pen("#1c7a90", stream) as pen:
        for _ in range(9):
            at_x, y = x + s.rng.uniform(-4, 4), s.rng.uniform(430, 500)
            pen.line([(at_x, y), (at_x, y + s.rng.uniform(6, 14))], 1, False, 0.2)
    steps = track(STEPS, 8, 8) & (Y > plan.PLATEAU_LIP - 3) & (Y < 516)
    s.bare(steps, 0.6)
    s.wash(steps, "#dcd0f0", 0.45, 233, 0.2, 0.1, (0, 0))
    s.outline(steps, heavy=(1, 0))
    s.put(steps & (np.mod(Y, 5) < 1.2), INK, 0.85)


def _jungle(s: Sheet) -> None:
    dark = (X > 712 + 16 * noise(Y / 7, 0, 236, 2) + (plan.CLIFF_FOOT - Y) * 0.06) & (X < 1058) & (Y > plan.PLATEAU_LIP + 6) & (Y < _jungle_foot(X) + 6)
    s.put(dark, "#143448")
    for row, (up, size, colour) in enumerate(((52, 20, "#2c8060"), (30, 20, "#40a054"), (6, 18, "#74c84c"))):
        for i in range(60):
            x = 724 + i * (27 - row * 2) + s.rng.uniform(-4, 4)
            if x > 1060:
                break
            if abs(x - 962) < 13 or (row == 2 and (abs(x - 820) < 15 or abs(x - 906) < 13)):
                continue
            wide = size * s.rng.uniform(0.75, 1.1)
            leafy(s, x, float(_jungle_foot(min(x, 1054))) - up - wide * 0.2, wide, wide * 0.74, colour, 240 + row * 30 + i)
        if row == 1:
            for x, lean, k in ((776, 1, 0.8), (858, -1, 0.95), (1010, 1, 0.8)):
                palm(s, x, float(_jungle_foot(x)) - 4, k, lean)
    for x, wide, high in ((820, 13, 18), (906, 10, 14)):  # ways in; something looks out of one
        s.put(oval(x, float(_jungle_foot(x)) - 6, wide, high) & (Y < _jungle_foot(x) + 6), INK)
    for x in (816, 824):
        s.put(oval(x, float(_jungle_foot(820)) - 2, 2, 1.5), "#ffd040")


def on_beach(s: Sheet) -> None:
    s.begin(plan.SHORE, 503)
    for x, y, k, lean in ((716, 508, 0.72, -1), (764, 542, 0.86, -1), (1008, 536, 0.84, 1), (1152, 540, 1.06, 1)):
        palm(s, x, y, k, lean)
    for x, y, r in ((900, 612, 16), (1044, 604, 28), (1130, 556, 22)):
        rock = oval(x, y, r, r * 0.62) & (Y < y + r * 0.42)
        s.bare(rock, 0.55)
        s.wash(rock, "#8c88d0", 0.8, int(x), 0.3, 0.3, (1, 1))
        s.outline(rock, heavy=(0, 1))
        s.hatch(rock & (X - x + (Y - y) > r * 0.2), 62, 3.2)
    x, y = 830, 557  # a castle of sand
    line = [(x - 20, y), (x - 20, y - 20), (x - 8, y - 20), (x - 8, y - 13), (x - 6, y - 30),
            (x + 6, y - 30), (x + 8, y - 13), (x + 8, y - 18), (x + 20, y - 18), (x + 22, y)]
    sand = shape(line)
    s.bare(sand, 0.6)
    s.wash(sand, "#f8b050", 0.85, 261, 0.3, 0.3, (1, 1))
    s.put(shape([(x, y - 41), (x + 8, y - 37), (x, y - 33)]), "#e03a30")
    with s.pen() as pen:
        pen.line(line, 1.8, False, 0.5)
        pen.line([(x - 4, y), (x - 4, y - 7), (x, y - 10), (x + 4, y - 7), (x + 4, y)], 1.6, False, 0.2)
        pen.line([(x, y - 30), (x, y - 41), (x + 8, y - 37), (x, y - 33)], 1.4, False, 0.3)
    x, y = 890, 552  # the castaway's fire
    for r, much in ((26, 0.4), (16, 0.65)):
        s.put(oval(x, y - 4, r, r * 0.55), "#ffe08c", much)
    s.fill(shape([(x - 6, y), (x - 5, y - 9), (x, y - 20), (x + 5, y - 8), (x + 6, y)], True), "#f06428", 1, 262, 0.2)
    s.put(shape([(x - 3, y), (x, y - 10), (x + 3, y)]), "#ffd850")
    with s.pen() as pen:
        pen.line([(x - 10, y + 2), (x + 10, y - 2)], 2.4, False)
        pen.line([(x - 10, y - 2), (x + 10, y + 2)], 2.4, False)
    with s.pen("#d83a2c") as pen:
        pen.line(star(964, 606, 5, 2), 1.6, False, 0.1, close=True)

