# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Where everything lies in the journey's picture: the land's lines, the road, and who waits on it."""

from __future__ import annotations

from .paint import Point, line_y

VOID, HUB, CRYPT, GRAVEYARD, SHORE, GARDENS, CASTLE = range(7)

MOON: Point = (262.0, 146.0)
MOON_SIZE = 86.0
HORIZON = 366

# The hill of the graveyard against the sky, and the lip where the land is cut open.
CREST = line_y([(-20, 322), (110, 298), (260, 288), (380, 300), (450, 326), (510, 366), (556, 416), (620, 470), (1300, 560)], 3, 3)
LIP = line_y([(-20, 452), (90, 446), (250, 441), (400, 447), (500, 463), (570, 478), (650, 484), (706, 512), (752, 566), (786, 616), (830, 641), (1300, 644)], 2.5, 4)
# The land's underside, hanging in the void: hollow in the middle, where the shaft comes out over the hub.
UNDER = line_y([(-20, 706), (150, 714), (380, 712), (462, 706), (484, 690), (492, 640), (510, 612), (560, 598), (640, 596), (700, 606), (742, 634), (764, 676), (800, 706), (900, 712), (1080, 716), (1300, 704)], 7, 5, 12)
# The gardens' plateau: its far side, its lip over the cliff, and the cliff's foot.
PLATEAU_BACK = line_y([(690, 338), (720, 314), (800, 298), (920, 292), (1040, 300), (1110, 328), (1144, 362)], 1.5, 6)
PLATEAU_LIP = line_y([(690, 338), (712, 372), (760, 406), (860, 426), (970, 428), (1060, 412), (1118, 378), (1144, 364)], 2, 7)
CLIFF_FOOT = line_y([(680, 440), (740, 470), (860, 494), (1000, 488), (1078, 486), (1146, 470)], 4, 8)

# The shaft: from the hole in the wizard's carpet straight down to the hub, by its middle, half its width, its head and foot.
SHAFT, SHAFT_HALF, SHAFT_TOP, SHAFT_FOOT = 600.0, 21.0, 256.0, 604.0
HUB_AT: Point = (616.0, 664.0)

# The road, place by place, as the staffs walk it.
ROAD: dict[int, list[Point]] = {
    HUB: [(618, 662), (570, 664), (526, 664), (484, 655)],
    CRYPT: [(484, 655), (370, 654), (250, 654), (150, 654), (96, 654), (120, 610), (156, 550), (180, 549), (290, 549), (380, 549), (396, 540), (430, 494), (461, 452)],
    GRAVEYARD: [(461, 452), (436, 437), (390, 422), (320, 410), (240, 408), (160, 410), (104, 402), (82, 384), (112, 364), (190, 356), (290, 354), (380, 362), (450, 376), (508, 404), (540, 438), (566, 466)],
    SHORE: [(566, 466), (600, 473), (640, 474), (682, 500), (726, 548), (790, 584), (860, 590), (940, 590), (1020, 580), (1078, 548), (1104, 514), (1076, 482), (1108, 452), (1070, 424), (1080, 402)],
    GARDENS: [(1080, 402), (1050, 396), (970, 404), (880, 406), (806, 392), (762, 368), (752, 344), (782, 326)],
    CASTLE: [(782, 326), (796, 306), (770, 288), (724, 276), (682, 268), (642, 256)],
}

# Each place's id (its biome's) and name; the hub has none.
NAMES: dict[int, tuple[str, str]] = {
    HUB: ("hub", ""), CRYPT: ("crypt", "The Vaults"), GRAVEYARD: ("graveyard", "The Graveyard"), SHORE: ("shore", "The Lost Shore"),
    GARDENS: ("gardens", "The Castle Gardens"), CASTLE: ("castle", "The Wizard's Castle"),
}
# How far along its road a place's mini boss and its boss wait (0 to 1), and the boss's figure (`waiting.FIGURES`).
WAITING: dict[int, tuple[float, float, str]] = {
    CRYPT: (0.36, 0.70, "broom"), GRAVEYARD: (0.40, 0.80, "mourner"), SHORE: (0.40, 0.64, "castaway"), GARDENS: (0.42, 0.80, "shears"),
}
# The middle of each place's name, and how far the place reaches from the point its road comes in at.
LABELS: dict[int, Point] = {HUB: (616.0, 706.0), CRYPT: (250.0, 694.0), GRAVEYARD: (120.0, 250.0), SHORE: (930.0, 690.0), GARDENS: (930.0, 262.0), CASTLE: (790.0, 118.0)}
REACH: dict[int, float] = {HUB: 200.0, CRYPT: 480.0, GRAVEYARD: 480.0, SHORE: 730.0, GARDENS: 410.0, CASTLE: 420.0}
# Where the party stands before a run's first step: on the hub's grass before its rune circle, none of it hidden.
HUB_SPOTS: list[Point] = [(560.0, 688.0), (582.0, 699.0), (668.0, 700.0), (690.0, 690.0)]
