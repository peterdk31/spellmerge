# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Splinter: a shard torn off a trunk, split down its middle. Its two halves are jaws that gape as
it winds up and snap shut as it springs; pale raw wood shows in the split; two snapped twigs flap."""

from sprite_rules import poly, rod

from . import LoosePart, upright

_BARK = dict(material="Wood", surface="grain")
_RAW = dict(material="Skin", bevel=0.5)

PARTS = {
    "twig_left": LoosePart(
        [rod((12.6, 21.4), (7.0, 18.4), 1.0, 0.55, **_BARK), rod((9.4, 19.6), (8.4, 22.2), 0.7, 0.4, **_BARK)],
        (12.5, 21.5),
    ),
    "twig_right": LoosePart(
        [rod((20.6, 22.6), (26.2, 20.4), 1.0, 0.55, **_BARK), rod((23.6, 21.4), (24.8, 18.2), 0.7, 0.4, **_BARK)],
        (21.0, 22.5),
    ),
    "trunk": LoosePart(
        [
            # The raw heart of the wood, standing in the split.
            poly([(14.4, 18.6), (15.2, 12.6), (16.0, 14.6), (16.8, 9.8), (17.6, 13.8), (18.4, 12.2), (18.8, 18.6)], **_RAW),
            upright([(10.8, 16.4), (13.0, 17.6), (16.4, 17.0), (20.0, 17.6), (22.2, 16.2), (21.8, 21.4), (20.2, 24.8), (18.4, 27.4), (16.6, 30.4), (14.8, 27.6), (12.8, 24.8), (11.2, 21.4)],
                 bevel=0.9, seed=2, cracks=[[(13.2, 24.0), (14.6, 26.0), (15.4, 28.2)], [(19.6, 23.4), (18.6, 25.4)]], **_BARK),
        ],
        (16.5, 24.0),
    ),
    "jaw_left": LoosePart(
        [
            poly([(13.6, 9.0), (15.0, 11.6), (16.2, 17.8), (13.0, 17.8)], **_RAW),
            upright([(10.6, 17.8), (9.6, 13.0), (8.4, 10.4), (9.4, 5.2), (10.8, 7.8), (12.2, 3.6), (13.4, 8.4), (13.6, 12.0), (14.6, 17.8)], bevel=0.8, seed=4, **_BARK),
        ],
        (12.5, 17.5),
    ),
    "jaw_right": LoosePart(
        [
            poly([(19.4, 7.4), (18.0, 10.4), (16.8, 17.8), (20.4, 17.8)], **_RAW),
            upright([(22.4, 17.8), (23.4, 12.6), (24.6, 9.6), (23.6, 6.4), (22.4, 8.0), (21.0, 1.6), (19.6, 6.8), (19.4, 11.6), (18.4, 17.8)], bevel=0.8, seed=6, **_BARK),
        ],
        (20.5, 17.5),
    ),
}
