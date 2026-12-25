# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rime Crook: a shepherd's crook grown out of a burl, frozen. The crook is a spring over its
face; icicles hang in its curl; ice grows out of it and a coat of frost over it as it winds up."""

from sprite_rules import ball, box, poly, rod

from . import LoosePart

_WOOD = dict(material="Wood", surface="grain")
# The short bends of the crook: no grain, which would only darken them.
_BEND = dict(material="Wood", seam=False)
_ICE = dict(material="Ice", surface="streak")

PARTS = {
    "crystal": LoosePart(
        [poly([(14.6, 16.4), (14.2, 11.4), (16.2, 6.8), (17.8, 11.0), (17.4, 16.4)], glint=True, bevel=0.8, **_ICE)],
        (16.0, 16.0),
    ),
    "crook": LoosePart(
        [
            rod((14.6, 14.0), (14.0, 7.4), 2.3, 2.1, seed=4, **_WOOD),
            rod((14.0, 7.6), (16.4, 3.4), 2.1, 2.0, seam=False, **_WOOD),
            rod((16.4, 3.4), (20.8, 2.2), 2.0, 1.9, seam=False, **_WOOD),
            rod((20.8, 2.2), (24.4, 4.4), 1.9, 1.7, **_BEND),
            rod((24.4, 4.4), (24.4, 8.2), 1.7, 1.3, **_BEND),
            rod((24.4, 8.2), (22.4, 9.6), 1.3, 0.8, **_BEND),
            # Rime along its top.
            poly([(13.4, 4.6), (15.6, 1.4), (20.6, -0.2), (24.8, 1.8), (25.4, 3.4), (22.4, 2.2), (19.4, 2.0), (16.6, 3.2), (14.6, 6.0)], glint=True, bevel=0.6, **_ICE),
        ],
        (14.5, 13.0),
    ),
    "icicle": LoosePart(
        [poly([(18.0, 4.0), (20.8, 4.0), (20.2, 7.2), (19.4, 10.0), (18.6, 7.4)], glint=True, bevel=0.6, **_ICE)],
        (19.5, 4.0),
        "crook",
    ),
    "burl": LoosePart(
        [
            rod((16.0, 20.0), (16.0, 27.0), 2.7, 1.9, seed=7, **_WOOD),
            poly([(14.0, 26.4), (18.0, 26.4), (17.2, 28.6), (16.0, 30.6), (14.8, 28.4)], glint=True, **_ICE),
            box(12.6, 22.8, 19.4, 24.8, corner=0.8, glint=True, **_ICE),
            poly([(8.0, 14.6), (9.8, 12.4), (13.6, 11.6), (19.0, 11.8), (22.6, 12.8), (24.4, 15.4), (23.8, 19.0), (21.2, 21.4), (16.4, 22.2), (11.2, 21.4), (8.4, 18.8)],
                 bevel=1.4, seed=6, cracks=[[(20.6, 20.4), (22.2, 18.6), (22.8, 16.6)], [(9.6, 18.4), (10.8, 20.2)]], **_WOOD),
        ],
        (16.0, 24.0),
    ),
    "frost": LoosePart(
        [
            poly([(8.0, 14.8), (9.8, 12.4), (13.6, 11.6), (19.0, 11.8), (22.6, 12.8), (24.4, 15.4), (24.0, 18.4), (22.8, 16.2), (21.6, 17.4), (20.4, 14.4), (18.4, 15.0), (16.2, 13.8), (14.0, 15.0), (11.8, 14.2), (10.6, 17.2), (9.6, 15.8), (8.6, 18.6)], glint=True, bevel=0.7, **_ICE),
            poly([(11.2, 21.4), (14.0, 20.4), (16.2, 21.2), (18.8, 20.2), (21.4, 21.4), (16.4, 22.4)], glint=True, bevel=0.5, **_ICE),
        ],
        (16.0, 17.0),
    ),
}
