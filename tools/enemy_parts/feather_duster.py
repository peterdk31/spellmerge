# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Feather Duster: a great soft ball of dusky plumes on a turned handle, drooping at the rim, its face deep in the
feathers. The plumes are a crown, a skirt to each side and one behind, each on a spring of its own, so they fly out as
it whirls."""

import math

from boss_designs.shapes import limb, mass, relit
from castle_shapes import DARK_WOOD, ROOM, at, blob, half, shaft
from sprite_rules import PALETTE, Part

from . import LoosePart

_MIDDLE = (100.0, 84.0)


def _plume(x: float, y: float, turn: float, long: float, wide: float, drop: float = 0.0) -> list[Part]:
    """A soft feather from (x, y), its tip `long` away along `turn` (0 up, clockwise) and hanging `drop` lower: a round
    vane, notched where its barbs part, over a pale quill."""
    dx, dy = math.sin(turn), -math.cos(turn)
    spine = [(x + dx * long * t, y + dy * long * t + drop * t * t) for t in (0.0, 0.25, 0.5, 0.78, 1.0)]
    left, right = [], []
    for i, ((px, py), share) in enumerate(zip(spine, (0.5, 0.95, 1.0, 0.72, 0.1))):
        ax, ay = spine[min(i + 1, 4)][0] - spine[max(i - 1, 0)][0], spine[min(i + 1, 4)][1] - spine[max(i - 1, 0)][1]
        size = math.hypot(ax, ay) or 1.0
        nx, ny = -ay / size * wide * share, ax / size * wide * share
        left.append(at(px + nx, py + ny))
        right.append(at(px - nx, py - ny))
        if 0 < i < 4:
            # A notch between two barbs.
            left.append(at(px + nx * 0.72 + ax * 0.22, py + ny * 0.72 + ay * 0.22))
    vane = mass([*left, *reversed(right)], rim=2.0, lean=0.8, material="Plume", wobble=0.22)
    quill = limb([at(*p) for p in spine[:4]], [0.35, 0.25], colour=PALETTE["Plume"][2], seam=False)
    return [relit(vane, 0.3, 0.86), quill]


def _fan(turns: list[float], long: float, wide: float, drop: float, out: float) -> list[Part]:
    """Plumes from round the middle, the outermost first."""
    parts: list[Part] = []
    for turn in turns:
        parts += _plume(_MIDDLE[0] + math.sin(turn) * out, _MIDDLE[1] - math.cos(turn) * out * 0.8, turn, long, wide, drop)
    return parts


PARTS = {
    "back": LoosePart(_fan([2.55, 3.73, 3.14], 38.0, 15.0, 20.0, 14.0), half(at(100.0, 92.0)), room=ROOM),
    "handle": LoosePart(shaft(118.0, 7.0, (152.0,), seed=6, **DARK_WOOD), half(at(100.0, 200.0)), room=ROOM),
    "skirt_left": LoosePart(_fan([-2.75, -0.8, -1.12, -2.3, -1.45, -1.85], 44.0, 14.0, 24.0, 18.0), half(at(86.0, 88.0)), room=ROOM),
    "skirt_right": LoosePart(_fan([2.75, 0.8, 1.12, 2.3, 1.45, 1.85], 44.0, 14.0, 24.0, 18.0), half(at(114.0, 88.0)), room=ROOM),
    "crown": LoosePart(_fan([-0.95, 0.95, -0.55, 0.55, 0.0], 46.0, 17.0, 14.0, 18.0), half(at(100.0, 74.0)), room=ROOM),
    "heart": LoosePart(
        [*_fan([3.14 + k * 0.57 for k in range(11)], 32.0, 11.0, 5.0, 10.0), relit(blob(100.0, 86.0, 25.0, 21.0, 0.75, material="Plume"), 0.12, 0.9)],
        half(at(100.0, 104.0)),
        room=ROOM,
    ),
}
