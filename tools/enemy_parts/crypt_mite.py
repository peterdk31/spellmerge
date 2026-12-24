# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Crypt Mite: the end of a staff, snapped off: a short stick on its ferrule, its one eye in a knot of the
wood under the splints of its break. A splint of bone stands off its side, and is what it cuts with."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart, upright

_WOOD = dict(material="Wood", surface="grain")

PARTS = {
    "splints": LoosePart(
        [
            upright([(12.4, 12.6), (10.8, 7.4), (13.2, 9.2), (13.4, 5.4), (15.4, 8.4), (16.6, 4.0), (17.8, 8.0), (20.4, 6.2), (19.6, 12.6)], bevel=0.7, seed=3, **_WOOD),
        ],
        (16.0, 12.0),
    ),
    "stick": LoosePart(
        [
            rod((16.0, 14.0), (16.0, 27.0), 2.3, 1.9, seed=5, **_WOOD),
            ball((16.0, 14.0), 4.2, 4.0, lean=0.7, seed=5, **_WOOD),
            box(13.0, 20.0, 19.0, 21.8, corner=0.5, material="Skin"),
            poly([(13.6, 26.0), (18.4, 26.0), (17.6, 28.4), (16.0, 30.6), (14.4, 28.4)], material="Stone", glint=True),
            ball((16.2, 14.0), 2.9, 2.7, material="Wood", colour=OUTLINE, seam=False),
        ],
        (16.0, 27.0),
    ),
    "fang": LoosePart(
        [
            poly([(17.0, 23.6), (19.4, 22.4), (20.6, 19.8), (21.2, 14.6), (22.3, 18.6), (21.8, 22.0), (20.0, 24.4), (17.4, 25.4)], material="Bone", bevel=0.5),
        ],
        (17.5, 24.5),
    ),
}
