# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Tide Rod: a round blue-green orb in a pale bone cup, a yellow bolt in it and three yellow points on top."""
from sprite_rules import ball, box, poly, rod
from . import LoosePart
_ROOM = 20
_W = dict(material="Water")
PARTS = {
    "spark": LoosePart([
        *[poly([(x - 1.9, y), (x + lean * 0.4 - 1.5, y - high * 0.5), (x + lean, y - high), (x + lean * 0.6 + 1.5, y - high * 0.45), (x + 1.9, y)], bevel=0.7, material="Spark", glint=(lean == 0)) for x, y, high, lean in ((9.8, -9.6, 7.0, -4.4), (22.2, -9.6, 7.0, 4.4), (16.0, -12.0, 9.6, 0))],
    ], (16.0, -11.0), room=_ROOM + 4),
    "stem": LoosePart([
        rod((16.0, 2.0), (16.0, 26.0), 2.0, 1.8, seed=1, material="Bone"),
        *[box(13.4, y, 18.6, y + 1.8, corner=0.5, **_W) for y in (9.4, 12.8, 21.6)],
        poly([(14.2, 25.4), (17.8, 25.4), (17.0, 28.2), (16.0, 30.6), (15.0, 28.2)], material="Spark", glint=True),
    ], (16.0, 26.0)),
    "orb": LoosePart([
        ball((16.0, -5.0), 9.8, 8.8, **_W),
        poly([(17.6, -12.2), (12.4, -5.0), (15.6, -5.0), (13.6, 0.0), (20.0, -7.0), (16.6, -7.0), (20.0, -12.2)], bevel=0.3, seam=False, material="Spark"),
        poly([(8.6, -0.6), (23.4, -0.6), (21.0, 4.0), (11.0, 4.0)], bevel=0.9, material="Bone"),
        box(12.8, 2.4, 19.2, 6.2, corner=0.8, material="Bone"),
    ], (16.0, 4.0), room=_ROOM),
}
