# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Where everything lies in the journey's picture: the land's lines, the road, and who waits on it."""

from __future__ import annotations

from .paint import Point, curve, line_y

VOID, HUB, CRYPT, GRAVEYARD, SHORE, GARDENS, CASTLE = range(7)

MOON: Point = (262.0, 146.0)
MOON_SIZE = 86.0
HORIZON = 366

# The hill of the graveyard against the sky, and the lip where the land is cut open.
CREST = line_y([(-20, 322), (110, 298), (260, 288), (390, 304), (480, 344), (550, 398), (610, 452), (700, 520), (1300, 560)], 3, 3)
LIP = line_y([(-20, 452), (90, 446), (250, 441), (420, 449), (520, 474), (600, 520), (670, 578), (730, 622), (770, 641), (1300, 644)], 2.5, 4)
# The land's underside, hanging in the void.
UNDER = line_y([(-20, 486), (60, 500), (112, 536), (138, 600), (150, 672), (230, 704), (380, 712), (560, 702), (700, 712), (900, 706), (1080, 716), (1300, 704)], 9, 5, 14)
# The gardens' plateau: its far side, its lip over the cliff, and the cliff's foot.
PLATEAU_BACK = line_y([(560, 332), (606, 308), (720, 290), (860, 284), (1000, 292), (1090, 324), (1120, 360)], 1.5, 6)
PLATEAU_LIP = line_y([(560, 334), (590, 372), (650, 410), (780, 426), (920, 426), (1030, 410), (1096, 374), (1120, 362)], 2, 7)
CLIFF_FOOT = line_y([(540, 420), (600, 440), (700, 474), (860, 494), (1000, 488), (1064, 486), (1130, 470)], 4, 8)

HUB_AT: Point = (70.0, 628.0)

# The road, place by place, as the staffs walk it.
ROAD: dict[int, list[Point]] = {
    HUB: [(78, 632), (118, 640), (160, 653)],
    CRYPT: [(160, 653), (250, 654), (370, 654), (470, 654), (524, 654), (500, 610), (464, 550), (440, 549), (330, 549), (240, 549), (224, 540), (190, 494), (158, 450)],
    GRAVEYARD: [(158, 444), (176, 420), (240, 400), (310, 394), (372, 404), (428, 410), (486, 424), (540, 456), (586, 494)],
    SHORE: [(586, 494), (626, 530), (690, 566), (770, 588), (850, 578), (930, 586), (1010, 576), (1064, 546), (1090, 512), (1062, 480), (1094, 452), (1056, 424), (1066, 402)],
    GARDENS: [(1066, 402), (1050, 394), (1010, 392), (930, 398), (840, 400), (750, 396), (676, 380), (650, 354), (690, 330), (752, 318)],
    CASTLE: [(752, 318), (790, 302), (776, 282), (804, 264), (846, 254)],
}


def road(place: int) -> "object":
    return curve(ROAD[place], 2.0)
