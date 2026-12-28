# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shepherd: a herder's crook. A tall hook of ram's horn on a wooden shaft, a brass bell hung from the hook's tip, and
a hood of raw fleece round a dark hollow its eyes look out of. In the hook sits the ball of wool it throws: gone with the
throw, it grows back there."""
import math

import sheep_art  # noqa: F401
import castle_shapes  # noqa: F401
from boss_designs.shapes import band, limb, mass
from sprite_rules import PALETTE, Part, ball, box, poly

from . import LoosePart

_ROOM = 32
PALETTE.setdefault("Horn", ("#a39fb8", "#f5cfa8", "#f4f1ea"))
_WOOD = dict(material="Wood", surface="grain")
_HOOK = [(16.0, -5.0), (15.0, -13.0), (17.0, -21.5), (24.0, -25.5), (31.0, -22.0), (32.6, -15.0), (29.0, -11.0), (31.6, -8.4), (34.6, -9.6)]


def _fleece(c: tuple[float, float], rx: float, ry: float, n: int, r: float, turn: float) -> list[Part]:
    """A ball of wool round `c`: `n` curls of size `r` round a middle `rx` by `ry`."""
    out = [ball(c, rx, ry, lean=0.9, material="Fleece", seam=False)]
    for k in range(n):
        a = turn + math.tau * k / n
        out.append(ball((c[0] + math.cos(a) * rx, c[1] + math.sin(a) * ry), r * (1.0 + 0.16 * (k % 2)), r * (0.94 + 0.14 * (k % 3) / 2), lean=0.9, material="Fleece", seam=False))
    out.sort(key=lambda p: p.box[1])
    return out


PARTS = {
    "hook": LoosePart(
        [limb(_HOOK, [2.6, 2.5, 2.4, 2.3, 2.0, 1.7, 1.3, 1.0, 0.6], material="Horn")]
        + [band(_HOOK, t, 2.7 - 1.3 * t, 0.3, colour="#988c7e", seam=False, slant=0.5) for t in (0.13, 0.19, 0.25, 0.31, 0.37, 0.43, 0.49, 0.55, 0.61)]
        + [box(12.6, -8.4, 19.4, -5.6, corner=0.9, material="Brass")],
        (16.0, -5.0), room=_ROOM),
    "bell": LoosePart(
        [limb([(29.0, -11.0), (29.0, -7.0)], [0.6, 0.6], material="Oil", seam=False),
         ball((29.0, 0.2), 1.2, 1.2, material="Oil"),
         mass([(27.4, -7.2), (30.6, -7.2), (31.5, -3.4), (32.9, -1.0), (32.3, 0.0), (25.7, 0.0), (25.1, -1.0), (26.5, -3.4)], rim=2.4, material="Brass")],
        (29.0, -10.5), "hook", room=_ROOM),
    "wool": LoosePart(
        _fleece((24.2, -17.0), 3.6, 3.4, 8, 2.3, 0.3)
        + [ball((x, y), 1.9, 1.7, lean=0.95, material="Fleece", seam=True) for x, y in ((22.8, -18.4), (25.8, -17.6), (23.8, -15.6))],
        (24.0, -17.0), "hook", room=_ROOM),
    "hood": LoosePart(
        _fleece((16.0, 2.6), 7.6, 6.6, 11, 3.4, 0.2)
        + [ball((16.0, 3.4), 6.6, 5.0, material="Muzzle", lean=0.5)]
        + [ball((x, y), r, r * 0.9, lean=0.95, material="Fleece", seam=True) for x, y, r in ((12.4, -2.2, 2.9), (19.6, -2.2, 2.9), (16.0, -3.2, 3.2))],
        (16.0, 7.0), room=_ROOM),
    "locks": LoosePart(
        [ball((x, y), r, r * 1.2, lean=0.9, material="Fleece", seam=False) for x, y, r in ((12.6, 10.0, 2.6), (19.4, 10.0, 2.5), (16.0, 11.4, 3.0), (14.2, 13.6, 1.9), (17.6, 14.2, 1.6))],
        (16.0, 7.0), room=_ROOM),
    "shaft": LoosePart(
        [limb([(16.0, 29.0), (16.6, 14.0), (16.0, -6.0)], [1.9, 2.1, 2.2], seed=7, **_WOOD),
         box(13.4, 16.6, 18.8, 18.6, corner=0.8, material="Oil"), box(13.4, 20.6, 18.8, 22.6, corner=0.8, material="Oil"),
         poly([(14.0, 26.6), (18.0, 26.6), (17.4, 29.0), (16.0, 31.2), (14.6, 29.0)], bevel=0.8, material="Brass")],
        (16.0, 30.0), room=_ROOM),
}
