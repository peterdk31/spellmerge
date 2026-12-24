# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bone Husk: a great skull, far too heavy for the spine it sits loose on, its jaw hung from one
hinge. A long rib stands up from its shoulder, honed to a blade: that is its katana, lowered wide as it
winds up and whipped up through with the cut."""

from sprite_rules import OUTLINE, ball, box, poly, rod

from . import LoosePart

_BONE = dict(material="Bone", surface="pores")
_SMOOTH = dict(material="Bone")
_HOLLOW = dict(material="Bone", colour=OUTLINE, seam=False)

PARTS = {
    "blade": LoosePart(
        [
            rod((17.0, 21.4), (22.4, 21.8), 1.0, 1.2, **_SMOOTH),
            poly([(21.6, 20.6), (24.8, 18.8), (26.6, 14.8), (26.8, 9.0), (24.6, 3.6), (21.8, -1.4), (27.4, 2.4), (30.2, 8.0), (30.4, 14.6), (28.4, 19.8), (24.6, 22.8), (21.6, 23.0)], bevel=0.9, **_SMOOTH),
            box(21.0, 20.2, 23.0, 23.4, corner=0.5, material="Wood"),
        ],
        (17.0, 21.5),
    ),
    "spine": LoosePart(
        [
            rod((16.0, 15.0), (16.0, 26.6), 1.5, 1.2, **_SMOOTH),
            # A stub of a rib, snapped off, at its other side.
            rod((15.4, 21.4), (10.6, 20.4), 1.0, 0.7, **_SMOOTH),
            rod((10.8, 20.4), (9.4, 22.4), 0.8, 0.5, seam=False, **_SMOOTH),
            rod((15.4, 24.2), (12.2, 24.0), 0.8, 0.5, **_SMOOTH),
            ball((16.0, 18.2), 2.7, 1.4, **_SMOOTH),
            ball((16.0, 21.4), 2.9, 1.5, **_SMOOTH),
            ball((16.0, 24.4), 2.5, 1.3, **_SMOOTH),
            poly([(14.2, 26.0), (17.8, 26.0), (17.0, 28.4), (16.0, 30.6), (15.0, 28.4)], material="Spark", glint=True),
        ],
        (16.0, 24.0),
    ),
    "skull": LoosePart(
        [
            ball((15.8, 7.8), 9.0, 7.6, lean=0.6, cracks=[[(20.2, 0.8), (19.0, 2.8), (20.8, 4.2), (20.0, 5.8)]], seed=3, **_BONE),
            # The cheekbones, and the teeth of the upper jaw.
            poly([(8.2, 9.6), (23.6, 9.6), (22.8, 13.4), (20.4, 15.4), (11.0, 15.4), (8.6, 13.4)], seam=False, seed=3, **_BONE),
            # The sockets its eyes burn in, and its nose.
            ball((13.4, 9.8), 3.4, 3.2, **_HOLLOW),
            ball((19.0, 9.8), 3.2, 3.2, **_HOLLOW),
            poly([(15.4, 14.2), (16.2, 12.4), (17.0, 14.2)], **_HOLLOW),
        ],
        (16.0, 16.0),
    ),
    "jaw": LoosePart(
        [
            poly([(9.8, 13.4), (11.4, 14.0), (12.0, 16.2), (19.6, 16.2), (20.2, 14.6), (21.6, 14.6), (21.2, 17.4), (19.0, 19.2), (12.6, 19.2), (10.4, 17.2)], bevel=0.7, **_SMOOTH),
            *[box(x, 14.8, x + 1.1, 16.6, corner=0.3, **_SMOOTH) for x in (12.6, 14.8, 17.0)],
        ],
        (11.0, 14.5),
        "skull",
    ),
}
