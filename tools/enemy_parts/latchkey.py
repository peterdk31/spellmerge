# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Latchkey: a big old iron key, rust in its corners: its bow of three pierced lobes for a head, its face in the
middle of it, its bit cut like teeth near its foot. A paper tag on a string hangs from its bow."""

from boss_designs.shapes import clip, relit
from castle_shapes import IRON, ROOM, RUST, at, bent, blob, cut, far, half, slab
from sprite_rules import PALETTE, Part, ring

from . import LoosePart

_LOBES = ((70.0, 66.0), (130.0, 66.0), (100.0, 34.0))


def _rust(spots: list[tuple[float, float, float, float]]) -> list[Part]:
    """Patches of rust, each a shade darker at its lower edge."""
    parts: list[Part] = []
    for x, y, rx, ry in spots:
        parts += [blob(x + 1.5, y + 1.5, rx, ry, colour=PALETTE["Skin"][0], seam=False), blob(x, y, rx * 0.8, ry * 0.8, colour=RUST, seam=False)]
    return parts


def _bow() -> list[Part]:
    parts: list[Part] = []
    for x, y in _LOBES:
        parts.append(ring(at(x, y), far(25.0), far(9.5), **IRON))  # type: ignore[arg-type]
    parts += _rust([(114.0, 22.0, 7.0, 4.5), (52.0, 80.0, 6.0, 5.0), (146.0, 52.0, 4.0, 6.0)])
    parts += [
        cut([(88.0, 86.0), (112.0, 86.0), (109.0, 98.0), (91.0, 98.0)], bevel=0.7, **IRON),
        relit(blob(100.0, 68.0, 24.0, 21.0, 0.75, **IRON), 0.18, 0.84),
    ]
    return parts


def _bit() -> list[Part]:
    """The teeth, cut out of one plate."""
    (x0, y0), (x1, y1) = at(125.0, 160.0), at(148.0, 167.0)
    (u0, v0), (u1, v1) = at(120.0, 178.0), at(131.0, 200.0)
    (s0, t0), (s1, t1) = at(140.0, 181.0), at(160.0, 188.0)

    def solid(x: float, y: float) -> bool:
        return not (x0 < x < x1 and y0 < y < y1) and not (u0 < x < u1 and v0 < y < v1) and not (s0 < x < s1 and t0 < y < t1)

    plate = clip(cut([(104.0, 152.0), (152.0, 152.0), (152.0, 200.0), (104.0, 200.0)], bevel=0.8, **IRON), solid)
    return [plate, *[clip(part, solid) for part in _rust([(144.0, 193.0, 5.0, 4.0), (113.0, 172.0, 4.0, 5.0)])]]


_STEM = [(100.0, 206.0), (100.0, 150.0), (100.0, 92.0)]

PARTS = {
    "tag": LoosePart(
        [
            bent([(70.0, 74.0), (66.0, 88.0), (68.0, 98.0)], [1.3, 1.3], material="Oil", seam=False),
            cut([(68.0, 96.0), (76.0, 103.0), (76.0, 126.0), (60.0, 126.0), (60.0, 103.0)], bevel=0.4, material="Wax"),
            blob(68.0, 103.0, 2.0, 2.0, material="Oil", seam=False),
            bent([(64.0, 111.0), (72.0, 111.0)], [1.0, 1.0], colour=PALETTE["Fire"][0], seam=False),
            bent([(64.0, 117.0), (70.0, 117.0)], [1.0, 1.0], colour=PALETTE["Fire"][0], seam=False),
        ],
        half(at(70.0, 76.0)),
        under="bow",
        room=ROOM,
    ),
    "bit": LoosePart(_bit(), half(at(104.0, 176.0)), under="stem", room=ROOM),
    "stem": LoosePart(
        [
            bent(_STEM, [6.0, 8.5, 9.0], **IRON),
            *_rust([(98.0, 150.0, 3.5, 6.0), (101.0, 186.0, 3.0, 5.0)]),
            cut([(92.0, 198.0), (108.0, 198.0), (104.0, 208.0), (100.0, 216.0), (96.0, 208.0)], bevel=0.8, **IRON),
            slab(100.0, 118.0, 30.0, 8.5, 0.9, **IRON),
            slab(100.0, 105.0, 26.0, 9.0, 0.9, material="Mahogany"),
        ],
        half(at(100.0, 200.0)),
        room=ROOM,
    ),
    "bow": LoosePart(_bow(), half(at(100.0, 97.0)), room=ROOM),
}
