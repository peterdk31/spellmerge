# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rain Stick: a storm-blue drum plugged with pale caps on a long shaft. Strings of drops hang from its upper cap and
rattle at all it does; as it winds up the cap tips back and a great drop gathers on it."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_CAP = dict(material="Bone", surface="pores")
# How far past the cell its head reaches.
_TALL = 24


def _string(x: float) -> list:
    """Three drops on a cord, hanging from the cap's rim at `x`."""
    drops = [ball((x, y), r, r * 1.15, material="Ice", glint=True) for y, r in ((-2.4, 1.3), (1.0, 1.5), (4.6, 1.7))]
    return [rod((x, -6.6), (x, 4.0), 0.4, material="Bone", seam=False), *drops]


PARTS = {
    "tube": LoosePart(
        [
            rod((16.0, 6.0), (16.0, 27.4), 1.9, 1.7, material="Mana", surface="grain", seed=12),
            box(13.4, 14.0, 18.6, 15.6, corner=0.5, material="Ice"),
            box(13.4, 20.0, 18.6, 21.6, corner=0.5, material="Ice"),
            poly([(14.0, 26.6), (18.0, 26.6), (17.2, 28.6), (16.0, 30.6), (14.8, 28.6)], material="Bone", glint=True),
            rod((16.0, -6.0), (16.0, 3.4), 5.0, 4.8, material="Mana", surface="grain", seed=41),
            box(10.6, 3.6, 21.4, 5.0, corner=0.5, material="Ice"),
            box(10.6, 4.8, 21.4, 7.8, corner=1.0, **_CAP),
        ],
        (16.0, 26.0),
        room=_TALL,
    ),
    "drops_left": LoosePart(_string(8.4), (8.5, -6.5), "cap", _TALL),
    "drops_right": LoosePart(_string(23.6), (23.5, -6.5), "cap", _TALL),
    "rain": LoosePart(
        [
            ball((16.0, -12.6), 5.0, 4.2, lean=0.8, material="Water", glint=True),
            poly([(12.0, -14.6), (16.0, -19.0), (20.0, -14.6)], material="Water", bevel=0.8, seam=False),
        ],
        (16.0, -10.0),
        "cap",
        _TALL,
    ),
    "cap": LoosePart(
        [
            box(7.0, -10.0, 25.0, -6.2, corner=1.6, bevel=1.0, **_CAP),
            box(10.4, -6.6, 21.6, -4.6, corner=0.6, material="Ice"),
        ],
        (16.0, -5.0),
        room=_TALL,
    ),
}
