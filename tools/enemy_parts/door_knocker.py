# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Door Knocker: the brass bear's face off a castle door, still on its round plate of dark wood and iron nails, on
an iron shaft, a great ring through its nose. The ring swings by itself: it is what it knocks with."""

import math

from boss_designs.shapes import clip, relit
from castle_shapes import BRASS, IRON, ROOM, at, bent, blob, cut, far, half, shaft
from sprite_rules import PALETTE, Part, ball, ring

from . import LoosePart

_PLATE = (100.0, 58.0)
_NOSE = (100.0, 84.0)


def _plate() -> list[Part]:
    x, y = at(*_PLATE)
    top = at(0.0, 16.0)[1]
    parts: list[Part] = [
        clip(ball((x, y), far(50.0), far(47.0), lean=0.55, material="Mahogany", surface="grain"), lambda px, py: py > top),
        clip(ring((x, y), far(50.0), far(40.0), **IRON), lambda px, py: py > top),  # type: ignore[arg-type]
    ]
    for i in range(10):
        a = 0.31 + i * math.tau / 10.0
        parts.append(blob(_PLATE[0] + 45.0 * math.sin(a), _PLATE[1] - 42.0 * math.cos(a), 4.2, 4.2, **BRASS))
    return parts


def _face() -> list[Part]:
    parts: list[Part] = []
    for side in (-1.0, 1.0):
        parts += [blob(100.0 + side * 28.0, 31.0, 12.0, 14.0, **BRASS), blob(100.0 + side * 28.0, 32.0, 5.5, 7.0, material="Mahogany")]
    parts += [
        relit(blob(100.0, 61.0, 34.0, 30.0, 0.72, **BRASS), 0.18, 0.84),
        relit(blob(100.0, 82.0, 20.0, 15.0, 0.7, **BRASS), 0.2, 0.84),
    ]
    for side in (-1.0, 1.0):
        parts.append(bent([(100.0 + side * 28.0, 46.0), (100.0 + side * 16.0, 48.0), (100.0 + side * 4.0, 56.0)], [5.5, 6.0, 4.4], **BRASS))
    # Its snout, over the ring's top where the ring goes through.
    parts += [blob(_NOSE[0], _NOSE[1] - 5.0, 9.0, 5.5, material="Mahogany"), blob(_NOSE[0] - 3.0, _NOSE[1] - 7.0, 2.2, 1.4, colour=PALETTE["Skin"][0], seam=False)]
    return parts


def _ring() -> list[Part]:
    x, y = _NOSE[0], _NOSE[1] + 40.0
    return [
        relit(ring(at(x, y), far(43.0), far(29.0), **BRASS), 0.16, 0.86),  # type: ignore[arg-type]
        *[bent([(x + side * 27.0, y + 9.0), (x + side * 45.0, y + 12.0)], [2.4, 2.4], **BRASS) for side in (-1.0, 1.0)],
        relit(blob(x, y + 39.0, 17.0, 13.0, 0.75, **BRASS), 0.18, 0.84),
        cut([(x - 9.0, y + 47.0), (x + 9.0, y + 47.0), (x + 6.0, y + 53.0), (x - 6.0, y + 53.0)], bevel=0.5, **IRON),
    ]


PARTS = {
    "shaft": LoosePart(shaft(92.0, 8.0, (182.0,), bound="Slate", **IRON), half(at(100.0, 200.0)), room=ROOM),
    "plate": LoosePart(_plate(), half(at(100.0, 100.0)), room=ROOM),
    "ring": LoosePart(_ring(), half(at(*_NOSE)), under="plate", room=ROOM),
    "face": LoosePart(_face(), half(at(100.0, 96.0)), under="plate", room=ROOM),
}
