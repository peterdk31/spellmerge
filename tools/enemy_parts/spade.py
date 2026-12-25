# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spade, the graveyard's mini boss (docs/milestones/mini-bosses.md): a tall digging spade standing on its handle,
blade up, a tired face on the blade with mud on its chin and grass in the mud, and a green rag tied round its shaft. Its
blade nods on its socket, its lids drop as it leans, and the rag, the grass and the mud swing after it."""

from itertools import pairwise

from boss_designs.planes import bound, plain, shaded, timber, undercut
from boss_designs.shapes import clip
from sprite_rules import OUTLINE, PALETTE, Hit, Part, ball, box, poly, rod

from . import LoosePart

# How far past the cell its blade reaches.
_TALL = 72
# The two draughts of its finish, till the owner has picked one.
_FIRM = False

_SHOULDER = [(29.0, -34.4), (21.0, -33.6), (19.4, -31.6), (12.6, -31.6), (11.0, -33.6), (3.0, -34.4)]
_LEFT = [(3.0, -41.6), (3.8, -50.4), (5.8, -54.0), (7.8, -54.2), (8.4, -57.4), (11.4, -61.4)]
_RIGHT = [(16.0, -64.6), (20.6, -61.4), (25.4, -56.4), (28.2, -50.0), (29.0, -41.6)]
_BLADE = [*_RIGHT, *_SHOULDER, *_LEFT]
# Where it hit a stone: out of its edge for good.
_NICK = [(22.6, -61.0), (22.8, -57.2), (27.0, -57.2)]
# Just inside the blade's left edge, the side the light comes from.
_RIM = [(15.6, -63.6), (11.6, -60.4), (9.2, -57.0), (8.4, -53.4), (6.2, -53.2), (4.6, -50.2), (3.8, -41.6), (3.8, -36.4)]
_EYES = (11.0, 21.0)
_EYE_Y = -47.0


def _wood(a: tuple[float, float], b: tuple[float, float], r: float, r_end: float | None = None, grain: list[tuple[float, float, float]] | None = None) -> Part:
    return timber(rod(a, b, r, r_end, material="Wood"), grain or [])


def _iron() -> Part:
    """The blade beaten in two planes that meet in its middle, the left one in the light."""

    def shade(x: float, y: float, _hit: Hit) -> int:
        # Lightly: only the strip along its left side turns to the light.
        turn = 15.7 if _FIRM else 7.2 + max(0.0, -52.0 - y) * 0.7
        return 2 if x < turn else 1

    return shaded(poly(_BLADE, material="Stone", bevel=0.0), shade)


def _worn() -> Part:
    """Its tip, ground bright by all it has dug: a hand's breadth at the point, running out to nothing down both sides."""
    held = poly([(16.0 + (x - 16.0) * 0.86, y + 3.0) for x, y in _BLADE]).test
    edge = clip(poly(_BLADE, material="Bone", bevel=0.0, seam=False), lambda x, y: y < -50.5 and held(x, y) is None)
    return shaded(edge, lambda x, _y, _hit: 1 if x < 15.7 else 0)


def _whole(part: Part) -> Part:
    """`part` without what the stone broke out of the edge."""
    gone = poly(_NICK).test
    return clip(part, lambda x, y: gone(x, y) is None)


def _tread(side: int) -> Part:
    """A shoulder turned over for the boot. It was dug with one foot all its life, so only that one is worn bright."""
    worn = side < 0
    part = rod((16.0 + side * 12.8, -34.8), (16.0 + side * 4.6, -34.0), 1.4, material="Bone" if worn else "Stone")
    return shaded(part, lambda x, y, _hit: (1 if y < -34.8 else 0) if worn else (2 if y < -35.0 else 1))


def _eye(x: float) -> list[Part]:
    return [
        ball((x, _EYE_Y), 4.0, 4.0, colour=PALETTE["Bone"][1]),
        ball((x + 0.8, _EYE_Y + 1.4), 1.7, 2.0, colour=OUTLINE, seam=False),
    ]


def _bag(x: float) -> Part:
    """The bag under it."""
    return plain(ball((x, _EYE_Y + 1.7), 4.1, 4.4, material="Stone"))


def _lid(x: float, droop: float) -> list[Part]:
    """A flat lid that hangs to the outside, and a brow of earth."""
    y = _EYE_Y
    edge = lambda px: y - 0.9 + droop * (px - x) / 4.6  # noqa: E731
    lid = clip(ball((x, y - 0.4), 4.9, 4.7, material="Stone"), lambda px, py: py < edge(px))
    low, high = (-1, 1) if droop < 0 else (1, -1)
    top = lambda side: y - 6.6 + 1.6 * droop * side  # noqa: E731
    brow = [(x + low * 5.4, top(low) + 0.6), (x + low * 4.6, top(low) - 0.9), (x + low * 1.4, top(low * 0.3) - 1.0), (x + high * 2.2, top(high * 0.5) - 1.3),
            (x + high * 5.4, top(high) - 0.6), (x + high * 5.2, top(high) + 1.0), (x + high * 2.0, top(high * 0.5) + 1.1), (x + low * 2.4, top(low * 0.5) + 1.3), (x + low * 4.6, top(low) + 1.1)]
    return [plain(lid), undercut(poly(brow, material="Oil"), 0.0, 0.9)]


def _split() -> Part:
    """The split in its shaft that the rag is tied over."""
    return poly([(15.6, -13.0), (16.9, -5.0), (16.9, 7.0), (15.8, 14.0), (15.2, 7.0), (15.4, -4.0)], colour=PALETTE["Oil"][0], seam=False)


def _rivets() -> list[Part]:
    if not _FIRM:
        return [plain(ball((16.0, -27.4), 1.0, 1.0, material="Spark"))]
    return [ball((16.0, y), 0.9, 0.9, colour=PALETTE["Bone"][0]) for y in (-29.3, -26.3)]


def _scuffs() -> list[Part]:
    """Two short scratches the way it goes into the ground."""
    return [rod((x, a), (x, b), 0.3, colour=PALETTE["Stone"][2], seam=False) for x, a, b in ((18.8, -59.0, -56.4), (21.3, -57.6, -55.6))]


def _grass(points: list[tuple[float, float]], rib: float) -> Part:
    return shaded(poly(points, material="Leaf"), lambda x, _y, _hit: 1 if x < rib else 0)


PARTS = {
    "shaft": LoosePart(
        [
            _wood((16.0, -30.0), (16.0, 21.0), 2.9, 2.6, [(-0.5, 7.0, 22.0), (0.45, 9.0, 27.0), (-0.45, 39.0, 48.0)]),
            _split(),
            # Its handle's grip, the foot it stands on.
            _wood((16.0, 20.0), (9.4, 24.4), 1.9),
            _wood((16.0, 20.0), (22.6, 24.4), 1.9),
            _wood((9.0, 24.0), (8.6, 27.4), 1.9),
            _wood((23.0, 24.0), (23.4, 27.4), 1.9),
            _wood((7.8, 28.0), (24.2, 28.0), 2.1, grain=[(0.1, 2.0, 9.0), (-0.3, 8.0, 15.0)]),
            bound(box(12.2, -1.0, 19.8, 6.6, corner=1.0, material="Leaf"), 2.6, 0.32, 18.0),
            *([undercut(ball((18.6, 3.2), 1.7, 1.5, material="Leaf"), 0.6, 0.7)] if _FIRM else []),
        ],
        (16.0, 28.0),
        room=_TALL,
    ),
    "blade": LoosePart(
        [
            shaded(poly([(12.4, -37.0), (19.6, -37.0), (18.8, -24.6), (13.2, -24.6)], material="Stone"), lambda x, _y, _hit: 2 if x < 14.6 else 1),
            *_rivets(),
            _whole(_iron()),
            _whole(_worn()),
            *(_scuffs() if _FIRM else []),
            _tread(-1),
            _tread(1),
            *[shape for x in _EYES for shape in (_bag(x), *_eye(x))],
        ],
        (16.0, -26.0),
        "shaft",
        room=_TALL,
    ),
    # The cold light on it: its eyes, and a thin rim down its lit edge.
    "gleam": LoosePart(
        [
            *[rod(a, b, 0.5, material="Stone", seam=False) for a, b in pairwise(_RIM)],
            *[shape for x in _EYES for shape in _eye(x)],
        ],
        (16.0, -26.0),
        "blade",
        room=_TALL,
        outlined=False,
    ),
    "lid_left": LoosePart(_lid(11.0, -0.9), (11.0, -52.0), "blade", room=_TALL),
    "lid_right": LoosePart(_lid(21.0, 0.9), (21.0, -52.0), "blade", room=_TALL),
    # The wet earth it was last pulled out of, with two blades of the grave's grass.
    "mud": LoosePart(
        [
            _grass([(23.2, -38.4), (25.4, -46.4), (25.8, -38.4)], 24.8),
            _grass([(24.8, -38.4), (29.6, -43.6), (27.0, -38.2)], 27.4),
            undercut(poly([(4.4, -40.4), (9.4, -38.4), (16.0, -39.4), (22.6, -38.0), (27.8, -40.4), (27.8, -35.8), (22.4, -35.0), (21.0, -31.0), (19.2, -34.6), (11.6, -34.6), (10.4, -32.2), (8.8, -35.0), (4.4, -35.8)], material="Oil"), 0.7, 1.3),
        ],
        (16.0, -39.0),
        "blade",
        room=_TALL,
    ),
    "rag": LoosePart(
        [
            # One fold runs down it from the knot.
            shaded(poly([(18.6, 1.0), (26.6, 4.6), (24.6, 6.2), (26.4, 11.0), (20.6, 6.6), (18.6, 6.0)], material="Leaf"), lambda x, y, _hit: 0 if y > 3.6 + (x - 18.6) * 0.62 else 1),
        ],
        (19.0, 3.0),
        "shaft",
        room=_TALL,
    ),
}
