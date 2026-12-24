# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spade, the graveyard's mini boss (docs/milestones/mini-bosses.md): a tall digging spade standing on its handle,
blade up, a tired face on the blade with mud on its chin and grass in the mud, and a green rag tied round its shaft. Its
blade nods on its socket, its lids drop as it leans, and the rag, the grass and the mud swing after it."""

from itertools import pairwise

from graveyard_art import dull
from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart

_WOOD = dict(material="Wood", surface="grain")
_IRON = dict(material="Stone", surface="speckle")
# How far past the cell its blade reaches.
_TALL = 72


# Just inside the blade's left edge, and its right one mirrored.
_RIM = [(15.6, -63.6), (11.6, -60.4), (9.2, -57.0), (8.4, -53.4), (6.2, -53.2), (4.6, -50.2), (3.8, -41.6), (3.8, -36.4)]
_RIM_RIGHT = [(4.6, -50.2), (3.8, -41.6), (3.8, -36.4)]


def _edge(a: tuple[float, float], b: tuple[float, float], r: float):
    """The worn, bright edge of the blade."""
    return rod(a, b, r, material="Bone", seam=False)


def _eye(x: float) -> list:
    y = -47.0
    return [
        ball((x, y), 4.0, 4.0, material="Bone", colour="#d4d0e0"),
        ball((x + 0.8, y + 1.4), 1.7, 2.0, material="Bone", colour=OUTLINE, seam=False),
        # The bag under it.
        poly([(x - 4.2, y + 3.0), (x + 4.2, y + 3.0), (x + 4.0, y + 4.8), (x - 4.0, y + 4.8)], material="Stone", bevel=0.5),
    ]


def _lid(x: float, droop: float) -> list:
    y = -47.0
    return [
        poly([(x - 4.6, y - 5.0), (x + 4.6, y - 5.0), (x + 4.6, y - 0.4 + droop), (x - 4.6, y - 0.4 - droop)], material="Stone", bevel=0.7),
        dull(rod((x - 4.4, y - 6.2 - 1.6 * droop), (x + 4.4, y - 6.2 + 1.6 * droop), 1.1, material="Oil")),
    ]


PARTS = {
    "shaft": LoosePart(
        [
            rod((16.0, -30.0), (16.0, 21.0), 2.9, 2.6, seed=4, cracks=[[(15.0, -13.0), (16.0, -5.0), (15.4, -7.5)]], **_WOOD),
            # Its handle's grip, the foot it stands on.
            rod((16.0, 20.0), (9.4, 24.4), 1.9, seed=7, **_WOOD),
            rod((16.0, 20.0), (22.6, 24.4), 1.9, seed=8, **_WOOD),
            rod((9.0, 24.0), (8.6, 27.4), 1.9, seed=7, **_WOOD),
            rod((23.0, 24.0), (23.4, 27.4), 1.9, seed=8, **_WOOD),
            rod((7.8, 28.0), (24.2, 28.0), 2.1, seed=9, **_WOOD),
            box(12.2, -1.0, 19.8, 6.6, corner=1.0, material="Leaf", surface="wrap"),
        ],
        (16.0, 28.0),
        room=_TALL,
    ),
    "blade": LoosePart(
        [
            poly([(12.4, -37.0), (19.6, -37.0), (18.8, -24.6), (13.2, -24.6)], material="Stone", surface="rivets", bevel=1.0),
            ball((16.0, -27.4), 1.0, 1.0, material="Spark", glint=True),
            poly(
                [(16.0, -64.6), (20.6, -61.4), (25.4, -56.4), (28.2, -50.0), (29.0, -41.6), (29.0, -34.4), (21.0, -33.6), (19.4, -31.6), (12.6, -31.6), (11.0, -33.6), (3.0, -34.4), (3.0, -41.6), (3.8, -50.4), (5.8, -54.0), (7.8, -54.2), (8.4, -57.4), (11.4, -61.4)],
                bevel=1.6, seed=5, cracks=[[(24.8, -54.6), (23.2, -52.0), (24.2, -50.2)]], **_IRON,
            ),
            _edge((16.0, -63.8), (20.4, -60.4), 0.9),
            _edge((20.4, -60.4), (24.8, -55.4), 0.8),
            _edge((24.8, -55.4), (27.4, -49.6), 0.7),
            _edge((16.0, -63.8), (11.6, -60.4), 0.9),
            # The treads, worn flat by boots.
            rod((3.2, -34.8), (11.4, -34.0), 1.4, material="Stone"),
            rod((28.8, -34.8), (20.6, -34.0), 1.4, material="Stone"),
            *_eye(11.0),
            *_eye(21.0),
        ],
        (16.0, -26.0),
        "shaft",
        room=_TALL,
    ),
    # The cold light on it: its eyes, and a thin rim down both edges.
    "gleam": LoosePart(
        [
            *[_edge(a, b, 0.5) for a, b in pairwise(_RIM)],
            *[_edge((32.0 - a[0], a[1]), (32.0 - b[0], b[1]), 0.5) for a, b in pairwise(_RIM_RIGHT)],
            *[shape for x in (11.0, 21.0) for shape in _eye(x)[:2]],
        ],
        (16.0, -26.0),
        "shaft",
        room=_TALL,
        outlined=False,
    ),
    "lid_left": LoosePart(_lid(11.0, -0.9), (11.0, -52.0), "blade", room=_TALL),
    "lid_right": LoosePart(_lid(21.0, 0.9), (21.0, -52.0), "blade", room=_TALL),
    "mud": LoosePart(
        [
            poly([(23.2, -38.4), (25.4, -46.4), (25.8, -38.4)], material="Leaf", bevel=0.5),
            poly([(24.8, -38.4), (29.6, -43.6), (27.0, -38.2)], material="Leaf", bevel=0.5),
            dull(poly([(4.4, -40.4), (9.4, -38.4), (16.0, -39.4), (22.6, -38.0), (27.8, -40.4), (27.8, -35.8), (22.4, -35.0), (21.0, -31.0), (19.2, -34.6), (11.6, -34.6), (10.4, -32.2), (8.8, -35.0), (4.4, -35.8)], material="Oil", surface="pores", bevel=0.8)),
            ball((7.2, -37.6), 0.9, 0.7, material="Stone", seam=False),
            ball((23.8, -36.8), 1.0, 0.7, material="Stone", seam=False),
        ],
        (16.0, -39.0),
        "blade",
        room=_TALL,
    ),
    "rag": LoosePart(
        [poly([(18.6, 1.0), (26.6, 4.6), (24.6, 6.2), (26.4, 11.0), (20.6, 6.6), (18.6, 6.0)], material="Leaf", bevel=0.6)],
        (19.0, 3.0),
        "shaft",
        room=_TALL,
    ),
}
