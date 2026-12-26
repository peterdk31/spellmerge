# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snow Globe: a ball of glass on a carved bowl with a brass rim, the castle itself in it with one window lit, its
face in the bowl. Its snow is parts of their own: lying at the castle's feet, and flying as it is shaken."""

import random

from boss_designs.shapes import clip, limb, mass, relit
from castle_shapes import BRASS, DARK_WOOD, ROOM, at, blob, cut, far, form, half, shaft, slab
from sprite_rules import PALETTE, Part, ball, ring

from . import LoosePart

_C = (100.0, 74.0)
_R = 58.0
_DEEP, _ICE = PALETTE["Slate"], PALETTE["Ice"]


def _in_glass(x: float, y: float, off: float = 3.0) -> bool:
    (cx, cy), bottom = at(*_C), at(0.0, 129.0)[1]
    return (x - cx) ** 2 + (y - cy) ** 2 < far(_R - off) ** 2 and y < bottom


def _glass() -> list[Part]:
    """The ball, its night sky lighter to the ground, the castle dark in it, one window lit."""
    night = ball(at(*_C), far(_R), far(_R), colour=PALETTE["Mana"][0], seam=False)
    parts: list[Part] = [night]
    for top, colour in ((52.0, _DEEP[0]), (88.0, _DEEP[1])):
        edge = at(0.0, top)[1]
        parts.append(clip(ball(at(*_C), far(_R - 2.0), far(_R - 2.0), colour=colour, seam=False), lambda x, y, e=edge: y > e + ((int(x * 2.0) % 3) - 1) * 0.5))
    dark = dict(colour=PALETTE["Oil"][0], seam=False)
    for points in (
        [(66.0, 128.0), (66.0, 72.0), (75.0, 50.0), (84.0, 72.0), (84.0, 92.0), (118.0, 92.0), (118.0, 60.0), (128.0, 34.0), (138.0, 60.0), (138.0, 128.0)],
        [(94.0, 94.0), (94.0, 80.0), (100.0, 70.0), (106.0, 80.0), (106.0, 94.0)],
    ):
        parts.append(clip(cut(points, **dark), _in_glass))
    parts += [slab(128.0, 76.0, 6.0, 9.0, 0.3, colour=PALETTE["Spark"][1], seam=False), slab(127.0, 74.5, 3.0, 4.0, 0.2, colour=PALETTE["Spark"][2], seam=False)]
    parts.append(clip(ring(at(*_C), far(_R), far(_R - 4.0), colour=_ICE[0], seam=False), lambda x, y: True))
    shine = limb([at(60.0, 78.0), at(58.0, 60.0), at(68.0, 42.0), at(84.0, 32.0)], [0.6, 1.3, 1.3, 0.6], colour=PALETTE["Bone"][2], seam=False)
    return [*parts, shine, blob(61.0, 90.0, 2.4, 3.2, colour=PALETTE["Bone"][2], seam=False), blob(140.0, 106.0, 3.0, 5.0, colour=_ICE[2], seam=False)]


def _drift() -> list[Part]:
    """The snow that lies at the castle's feet."""
    line = [(44.0, 132.0), (56.0, 116.0), (74.0, 112.0), (90.0, 118.0), (108.0, 114.0), (126.0, 111.0), (144.0, 117.0), (156.0, 132.0)]
    return [clip(relit(mass([at(*p) for p in line], rim=1.6, lean=0.5, material="Moonlight"), 0.2, 0.6), lambda x, y: _in_glass(x, y, 4.0))]


def _flakes(seed: int, many: int) -> list[Part]:
    dice = random.Random(seed)
    parts: list[Part] = []
    while len(parts) < many:
        x, y = dice.uniform(48.0, 152.0), dice.uniform(22.0, 120.0)
        if (x - _C[0]) ** 2 + (y - _C[1]) ** 2 < 46.0 ** 2:
            r = dice.choice((1.7, 1.7, 2.6, 3.4))
            parts.append(blob(x, y, r, r, colour=PALETTE["Bone"][2] if r > 2.0 else _ICE[2], seam=False))
    return parts


PARTS = {
    "shaft": LoosePart(shaft(150.0, 9.0, (182.0,), seed=9, **DARK_WOOD), half(at(100.0, 200.0)), room=ROOM),
    "glass": LoosePart(_glass(), half(at(100.0, 128.0)), room=ROOM),
    "drift": LoosePart(_drift(), half(at(100.0, 128.0)), under="glass", room=ROOM, outlined=False),
    "flakes": LoosePart(_flakes(3, 26), half(at(*_C)), under="glass", room=ROOM, outlined=False),
    "bowl": LoosePart(
        [
            relit(form([(52.0, 132.0), (148.0, 132.0), (146.0, 150.0), (130.0, 170.0), (112.0, 178.0), (88.0, 178.0), (70.0, 170.0), (54.0, 150.0)], rim=3.0, lean=0.6, material="Claret"), 0.24, 0.8),
            slab(100.0, 133.0, 110.0, 13.0, 1.2, **BRASS),
            slab(100.0, 177.0, 30.0, 6.0, 0.8, **BRASS),
        ],
        half(at(100.0, 178.0)),
        room=ROOM,
    ),
}
