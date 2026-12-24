# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Tomb Cudgel: a maul whose head is a gravestone on a yoke of wood, its haft driven through it. The stone looks
out from under its carved arch; it tips back off its collar as it winds up, its carving lights, and it slams over."""

from sprite_rules import OUTLINE, PALETTE, box, poly, ring, rod

from . import LoosePart, upright

_STONE = dict(material="Stone", surface="speckle")
_SLAB = [(5.0, 18.0), (4.6, 5.4), (6.0, 1.4), (9.6, -1.6), (16.0, -3.0), (22.4, -1.6), (26.0, 1.4), (27.4, 5.4), (27.0, 18.0)]
# Its face, inside a worn light rim: the rim holds its arch against a dark floor.
_FACE = [(6.8, 18.0), (6.4, 6.0), (7.5, 2.8), (10.4, 0.2), (16.0, -1.1), (21.6, 0.2), (24.5, 2.8), (25.6, 6.0), (25.2, 18.0)]

PARTS = {
    "haft": LoosePart(
        [
            poly([(11.0, 25.6), (21.0, 25.6), (20.4, 28.4), (18.4, 30.4), (13.6, 30.4), (11.6, 28.4)], bevel=0.7, **_STONE),
            upright([(11.4, 16.0), (20.6, 16.0), (21.4, 22.0), (20.8, 26.6), (11.2, 26.6), (10.6, 22.0)], bevel=1.1, seed=12, cracks=[[(18.4, 19.0), (19.2, 21.0), (18.6, 22.6)]], material="Wood", surface="grain"),
            box(9.8, 22.4, 22.2, 25.0, corner=0.7, material="Stone", surface="rivets"),
        ],
        (16.0, 26.0),
    ),
    "slab": LoosePart(
        [
            # The haft is driven through the stone and stands out of its top, wedged with bone.
            upright([(12.6, 1.0), (12.0, -6.4), (13.6, -7.6), (18.4, -7.6), (20.0, -6.4), (19.4, 1.0)], bevel=1.0, seed=15, cracks=[[(17.4, -6.6), (17.0, -4.6), (17.6, -3.2)]], material="Wood", surface="grain"),
            box(14.6, -8.8, 17.4, -5.4, corner=0.4, material="Bone", glint=True),
            # Grave moss hangs under its foot.
            poly([(6.0, 17.0), (12.4, 17.0), (11.0, 20.0), (9.6, 18.8), (8.2, 21.2), (7.0, 18.8)], material="Leaf", bevel=0.5),
            poly(_SLAB, bevel=0.0, material="Stone", colour=PALETTE["Stone"][2]),
            poly(_FACE, bevel=1.0, seed=13, cracks=[[(25.0, 3.4), (23.2, 4.4), (23.8, 6.8), (21.6, 8.6)], [(6.6, 14.0), (7.6, 14.8), (8.2, 16.6)]], **_STONE),
            # The staff carved in it, dark until it lights, and its foot.
            ring((16.0, 1.6), 2.6, 1.3, colour=OUTLINE, seam=False),
            box(15.3, 4.0, 16.7, 8.0, colour=OUTLINE, seam=False),
            box(13.4, 5.0, 18.6, 6.2, colour=OUTLINE, seam=False),
            box(3.6, 14.8, 28.4, 18.8, corner=0.9, bevel=1.0, seed=14, material="Wood", surface="grain"),
            box(6.0, 14.4, 8.6, 19.2, corner=0.3, bevel=0.5, material="Bone"),
            box(23.4, 14.4, 26.0, 19.2, corner=0.3, bevel=0.5, material="Bone"),
        ],
        (16.0, 18.0),
    ),
    "carving": LoosePart(
        # What is carved in it, lit: a staff laid to rest, its head a ring.
        [ring((16.0, 1.6), 2.6, 1.3, material="Spark"), box(15.3, 4.0, 16.7, 8.0, material="Spark", bevel=0.0), box(13.4, 5.0, 18.6, 6.2, material="Spark", bevel=0.0)],
        (16.0, 3.0),
        "slab",
    ),
    "shackle": LoosePart(
        [
            rod((25.0, 17.6), (25.0, 20.4), 0.8, material="Bone"),
            ring((25.0, 23.0), 3.0, 1.6, material="Bone"),
        ],
        (25.0, 17.5),
        "slab",
    ),
}
