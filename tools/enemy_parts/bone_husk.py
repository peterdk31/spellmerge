# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bone Husk: a skull on a staff of one long thigh bone, its jaw hung from one hinge. A rib grows from
the bone's neck and lies along it, honed to a blade: that is its katana, swung out wide as it winds up and
whipped back in with the cut."""

from sprite_rules import OUTLINE, ball, box, moved, poly, rod

from . import LoosePart

_BONE = dict(material="Bone", surface="pores")
_SMOOTH = dict(material="Bone")
_HOLLOW = dict(material="Bone", colour=OUTLINE, seam=False)


def _skull(parts: list) -> list:
    """Told round its chin's joint, a little under its size, and put on the bone's top."""
    return [moved(part, 16.0, 5.0, 0.92) for part in parts]


PARTS = {
    "blade": LoosePart(
        [
            poly([(17.0, 9.0), (21.6, 9.4), (25.2, 12.4), (26.4, 17.0), (25.4, 22.0), (22.0, 27.0), (23.0, 21.6), (22.8, 17.4), (21.2, 14.0), (17.0, 12.4)], bevel=0.8, **_SMOOTH),
        ],
        (17.0, 10.5),
    ),
    "shaft": LoosePart(
        [
            rod((16.0, 6.0), (16.0, 25.4), 1.7, 1.6, seed=3, **_BONE),
            ball((14.2, 7.2), 2.2, 1.9, **_SMOOTH),
            ball((17.9, 7.2), 2.2, 1.9, **_SMOOTH),
            ball((14.3, 25.4), 2.0, 1.7, **_SMOOTH),
            ball((17.7, 25.4), 2.0, 1.7, **_SMOOTH),
            box(13.6, 15.0, 18.4, 19.4, corner=0.6, material="Wood", surface="grain", seed=6),
            poly([(14.2, 26.8), (17.8, 26.8), (17.0, 28.8), (16.0, 30.6), (15.0, 28.8)], material="Spark", glint=True),
        ],
        (16.0, 24.0),
    ),
    "skull": LoosePart(
        _skull([
            ball((-0.2, -8.2), 9.0, 7.6, lean=0.6, cracks=[[(4.2, -15.2), (3.0, -13.2), (4.8, -11.8), (4.0, -10.2)]], seed=3, **_BONE),
            # The cheekbones, and the teeth of the upper jaw.
            poly([(-7.8, -6.4), (7.6, -6.4), (6.8, -2.6), (4.4, -0.6), (-5.0, -0.6), (-7.4, -2.6)], seam=False, seed=3, **_BONE),
            # The sockets its eyes burn in, and its nose.
            ball((-2.9, -6.6), 3.6, 3.4, **_HOLLOW),
            ball((2.9, -6.6), 3.5, 3.4, **_HOLLOW),
            poly([(-0.6, -1.8), (0.2, -3.6), (1.0, -1.8)], **_HOLLOW),
        ]),
        (16.0, 5.0),
        room=20,
    ),
    "jaw": LoosePart(
        _skull([
            poly([(-6.2, -2.6), (-4.6, -2.0), (-4.0, 0.2), (3.6, 0.2), (4.2, -1.4), (5.6, -1.4), (5.2, 1.4), (3.0, 3.2), (-3.4, 3.2), (-5.6, 1.2)], bevel=0.7, **_SMOOTH),
            *[box(x, -1.2, x + 1.1, 0.6, corner=0.3, **_SMOOTH) for x in (-3.4, -1.2, 1.0)],
        ]),
        (11.5, 3.5),
        "skull",
    ),
}
