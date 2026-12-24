# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Fishing Rod, the beach's mini boss (docs/milestones/mini-bosses.md): a cane rod standing on its cork grip, a red and
white float for a head with one eye wide open and a feathered fly stuck in it, a brass reel, and a tip in three lengths
that bends under what hangs on its line. The hook on the line's end is a part of its own."""

from sprite_rules import OUTLINE, ball, box, poly, ring, rod

from . import LoosePart

_CANE = dict(material="Wood", surface="grain")
_BRASS = dict(material="Spark")
# How far past the cell it reaches.
_TALL = 80
# The middle of its float, and where its tip starts, is joined and ends.
_HEAD = (16.0, -45.0)
_TIP = [(17.0, -60.0), (24.0, -68.0), (34.0, -72.0), (45.0, -70.0)]


def _half(top: bool) -> list[tuple[float, float]]:
    """The float's upper or lower half, a little egg-shaped."""
    from math import cos, pi, sin

    x, y = _HEAD
    turns = [pi + pi * n / 14 for n in range(15)] if top else [pi * n / 14 for n in range(15)]
    return [(x + 13.4 * cos(a), y + (13.2 if top else 14.4) * sin(a)) for a in turns]


def _eye(x: float, r: float, look: float) -> list:
    y = -47.0
    return [
        ball((x, y), r, r, material="Bone", colour="#f4f1ea"),
        ball((x + look, y + 0.6), r * 0.42, r * 0.5, material="Bone", colour=OUTLINE, seam=False),
    ]


def _length(n: int) -> LoosePart:
    """One length of its tip, from joint `n` to the next, thinner each time."""
    a, b = _TIP[n], _TIP[n + 1]
    thick = [2.3, 1.8, 1.4, 1.0]
    shapes = [rod(a, b, thick[n], thick[n + 1], seed=11 + n, **_CANE)]
    if n == 0:
        shapes = [box(12.6, -61.6, 19.4, -57.6, corner=0.8, **_BRASS), *shapes]
    else:
        shapes.append(ball(a, thick[n] + 0.5, thick[n] + 0.5, seam=False, **_BRASS))
    if n == 2:
        shapes.append(ring((b[0] + 1.0, b[1] + 0.8), 2.4, 1.0, glint=True, **_BRASS))
    return LoosePart(shapes, a, "head" if n == 0 else f"tip_{n}", room=_TALL)


PARTS = {
    "shaft": LoosePart(
        [
            rod((16.0, -31.0), (16.0, 14.0), 2.6, 3.0, seed=4, cracks=[[(15.0, -8.0), (16.2, -2.0), (15.4, -4.0)]], **_CANE),
            *[box(12.4, y, 19.6, y + 2.2, corner=0.5, **_BRASS) for y in (-25.4, -14.6, -4.0)],
            box(11.6, 11.8, 20.4, 26.4, corner=1.6, material="Skin", surface="pores", seed=6),
            box(12.0, 25.6, 20.0, 29.4, corner=1.0, material="Stone"),
        ],
        (16.0, 28.0),
        room=_TALL,
    ),
    "reel": LoosePart(
        [
            rod((18.0, 6.6), (24.0, 6.6), 1.4, material="Stone"),
            ball((25.0, 6.6), 6.6, 6.6, **_BRASS),
            ball((25.0, 6.6), 4.6, 4.6, material="Stone", seam=False),
        ],
        (25.0, 6.5),
        "shaft",
        room=_TALL,
    ),
    "crank": LoosePart(
        [
            ball((25.0, 6.6), 1.9, 1.9, material="Stone", glint=True),
            rod((25.0, 6.6), (32.4, 2.4), 1.3, material="Stone"),
            ball((33.0, 2.0), 2.4, 2.4, material="Bone", glint=True),
        ],
        (25.0, 6.5),
        "reel",
        room=_TALL,
    ),
    "head": LoosePart(
        [
            box(12.6, -32.6, 19.4, -29.0, corner=0.8, **_BRASS),
            poly(_half(False), material="Bone", bevel=2.2),
            poly(_half(True), material="Fire", bevel=4.5),
            box(2.8, -46.2, 29.2, -44.4, corner=0.4, material="Bone", colour="#f4f1ea", seam=False),
            *_eye(10.6, 5.6, 1.0),
            *_eye(22.0, 4.6, 0.4),
        ],
        (16.0, -31.0),
        "shaft",
        room=_TALL,
    ),
    "lid": LoosePart(
        [poly([(16.8, -52.6), (27.2, -52.6), (27.4, -46.8), (16.6, -47.4)], material="Fire", bevel=0.8)],
        (22.0, -52.0),
        "head",
        room=_TALL,
    ),
    "brow_left": LoosePart([rod((4.4, -55.2), (14.6, -56.4), 1.5, seed=25, **_CANE)], (13.0, -56.0), "head", room=_TALL),
    "brow_right": LoosePart([rod((17.4, -54.4), (27.4, -52.8), 1.5, seed=22, **_CANE)], (19.0, -54.0), "head", room=_TALL),
    "fly": LoosePart(
        [
            poly([(3.8, -52.6), (-3.4, -59.6), (-2.6, -55.4), (-6.6, -54.4), (-3.0, -52.4), (-5.2, -49.0), (2.6, -50.0)], material="Water", bevel=0.8),
            ball((4.4, -51.4), 1.9, 1.9, glint=True, **_BRASS),
        ],
        (4.0, -51.5),
        "head",
        room=_TALL,
    ),
    "tip_1": _length(0),
    "tip_2": _length(1),
    "tip_3": _length(2),
    # The hook, hung by its bow; its line is drawn to there.
    "hook": LoosePart(
        [
            rod((46.0, -45.0), (46.0, -34.0), 1.4, material="Stone"),
            rod((46.0, -34.0), (43.4, -30.6), 1.4, material="Stone"),
            rod((43.4, -30.6), (39.6, -31.4), 1.4, material="Stone"),
            rod((39.6, -31.4), (38.4, -36.4), 1.3, 0.8, material="Stone", glint=True),
            poly([(46.0, -46.0), (40.6, -49.6), (41.4, -43.2)], bevel=0.6, **_BRASS),
            poly([(46.0, -46.0), (51.4, -49.6), (50.6, -43.2)], material="Fire", bevel=0.6),
            ball((46.0, -46.0), 1.5, 1.5, material="Fire", glint=True),
        ],
        (46.0, -46.0),
        room=_TALL,
    ),
}
