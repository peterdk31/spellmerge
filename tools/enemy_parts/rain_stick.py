# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rain Stick: a fat storm-blue tube plugged with pale caps. Strings of drops hang from its upper cap and
rattle at all it does; as it winds up the cap tips back and a great drop gathers on it."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_CAP = dict(material="Bone", surface="pores")


def _string(x: float) -> list:
    """Three drops on a cord, hanging from the cap's rim at `x`."""
    drops = [ball((x, y), r, r * 1.15, material="Ice", glint=True) for y, r in ((9.6, 1.3), (13.0, 1.5), (16.6, 1.7))]
    return [rod((x, 5.4), (x, 16.0), 0.4, material="Bone", seam=False), *drops]


PARTS = {
    "tube": LoosePart(
        [
            rod((16.0, 6.0), (16.0, 25.6), 5.0, 4.6, material="Mana", surface="grain", seed=41),
            box(10.6, 18.0, 21.4, 19.6, corner=0.5, material="Ice"),
            box(10.8, 20.4, 21.2, 24.4, corner=0.6, material="Wood", surface="grain"),
            box(10.6, 24.8, 21.4, 28.0, corner=1.0, **_CAP),
            poly([(13.8, 27.8), (18.2, 27.8), (16.0, 30.4)], material="Bone", glint=True),
        ],
        (16.0, 26.0),
    ),
    "drops_left": LoosePart(_string(8.4), (8.5, 5.5), "cap"),
    "drops_right": LoosePart(_string(23.6), (23.5, 5.5), "cap"),
    "rain": LoosePart(
        [
            ball((16.0, -0.6), 5.0, 4.2, lean=0.8, material="Water", glint=True),
            poly([(12.0, -2.6), (16.0, -7.0), (20.0, -2.6)], material="Water", bevel=0.8, seam=False),
        ],
        (16.0, 2.0),
        "cap",
    ),
    "cap": LoosePart(
        [
            box(7.0, 2.0, 25.0, 5.8, corner=1.6, bevel=1.0, **_CAP),
            box(10.4, 5.4, 21.6, 7.4, corner=0.6, material="Ice"),
        ],
        (16.0, 7.0),
    ),
}
