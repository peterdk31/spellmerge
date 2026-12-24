# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Tomb Cudgel: a maul on a long, stout haft, its head a gravestone in a yoke of wood, the haft driven through it.
The stone looks out from under its carved arch; it tips back off its yoke as it winds up, its carving lights, and it
slams over."""

from sprite_rules import OUTLINE, PALETTE, box, poly, ring, rod

from . import LoosePart, upright

_STONE = dict(material="Stone", surface="speckle")
_WOOD = dict(material="Wood", surface="grain")
_SLAB = [(6.4, 5.0), (6.0, -5.4), (7.2, -9.0), (10.4, -11.6), (16.0, -12.8), (21.6, -11.6), (24.8, -9.0), (26.0, -5.4), (25.6, 5.0)]
# Its face, inside a worn light rim: the rim holds its arch against a dark floor.
_FACE = [(8.0, 5.0), (7.6, -5.0), (8.6, -7.8), (11.2, -10.0), (16.0, -11.0), (20.8, -10.0), (23.4, -7.8), (24.4, -5.0), (24.0, 5.0)]
# How far past the cell it reaches up.
_ROOM = 18

PARTS = {
    "haft": LoosePart(
        [
            poly([(12.4, 26.0), (19.6, 26.0), (19.2, 28.6), (17.6, 30.4), (14.4, 30.4), (12.8, 28.6)], bevel=0.7, **_STONE),
            upright([(12.6, 3.0), (19.4, 3.0), (19.2, 26.6), (12.8, 26.6)], bevel=1.1, seed=12, cracks=[[(17.6, 10.0), (18.2, 12.0), (17.8, 13.6)]], **_WOOD),
            # Its grip: rings turned in its own wood.
            box(11.9, 16.0, 20.1, 17.6, corner=0.6, material="Wood"),
            box(11.9, 21.0, 20.1, 22.6, corner=0.6, material="Wood"),
            box(11.4, 24.0, 20.6, 26.4, corner=0.7, material="Stone", surface="rivets"),
        ],
        (16.0, 26.0),
        room=_ROOM,
    ),
    "slab": LoosePart(
        [
            # The haft is driven through the stone and stands out of its top, wedged with bone.
            upright([(13.2, -9.0), (12.8, -14.6), (14.0, -15.6), (18.0, -15.6), (19.2, -14.6), (18.8, -9.0)], bevel=1.0, seed=15, **_WOOD),
            box(14.8, -16.6, 17.2, -13.8, corner=0.4, material="Bone", glint=True),
            poly(_SLAB, bevel=0.0, material="Stone", colour=PALETTE["Stone"][2]),
            poly(_FACE, bevel=1.0, seed=13, cracks=[[(23.8, -6.0), (22.4, -5.2), (22.8, -3.0), (21.4, -1.6)]], **_STONE),
            # The staff carved in it, dark until it lights, and its foot.
            ring((16.0, -7.6), 2.1, 1.1, colour=OUTLINE, seam=False),
            box(15.4, -5.6, 16.6, -2.6, colour=OUTLINE, seam=False),
            box(13.8, -4.8, 18.2, -3.8, colour=OUTLINE, seam=False),
            box(5.0, 3.0, 27.0, 6.4, corner=0.9, bevel=1.0, seed=14, **_WOOD),
            box(7.0, 2.6, 9.4, 6.8, corner=0.3, bevel=0.5, material="Bone"),
            box(22.6, 2.6, 25.0, 6.8, corner=0.3, bevel=0.5, material="Bone"),
        ],
        (16.0, 6.0),
        room=_ROOM,
    ),
    "carving": LoosePart(
        # What is carved in it, lit: a staff laid to rest, its head a ring.
        [ring((16.0, -7.6), 2.1, 1.1, material="Spark"), box(15.4, -5.6, 16.6, -2.6, material="Spark", bevel=0.0), box(13.8, -4.8, 18.2, -3.8, material="Spark", bevel=0.0)],
        (16.0, -6.0),
        "slab",
        room=_ROOM,
    ),
    "shackle": LoosePart(
        [
            rod((24.0, 5.6), (24.0, 8.4), 0.8, material="Bone"),
            ring((24.0, 10.6), 2.7, 1.4, material="Bone"),
        ],
        (24.0, 5.5),
        "slab",
    ),
}
