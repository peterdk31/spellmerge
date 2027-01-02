# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Glare Rod: a great cut stone of light on a slim black rod, a dark band round its middle."""
from sprite_rules import box, poly, rod
from . import LoosePart
_K = dict(material="Oil", surface="grain")
_ROOM = 22
_L, _M, _D = "#fff3a6", "#f2c230", "#b8801f"
def _f(points, colour): return poly(points, colour=colour, seam=False)
PARTS = {
    "stone": LoosePart([
        poly([(16.0, -21.0), (24.6, -5.0), (16.0, 9.0), (7.4, -5.0)], bevel=0.2, material="Spark"),
        _f([(16.0, -21.0), (7.4, -5.0), (13.2, -5.0)], _M), _f([(16.0, -21.0), (13.2, -5.0), (18.8, -5.0)], _L), _f([(16.0, -21.0), (18.8, -5.0), (24.6, -5.0)], _D),
        _f([(7.4, -3.0), (13.2, -3.0), (16.0, 9.0)], _L), _f([(13.2, -3.0), (19.3, -3.0), (16.0, 9.0)], _M), _f([(19.3, -3.0), (24.6, -3.0), (16.0, 9.0)], _D),
        poly([(7.0, -7.6), (25.0, -7.6), (26.0, -4.0), (24.2, -0.4), (7.8, -0.4), (6.0, -4.0)], bevel=0.9, material="Oil"),
    ], (16.0, 8.0), room=_ROOM),
    "rod": LoosePart([
        rod((16.0, 8.0), (16.0, 26.0), 2.0, 1.9, seed=1, **_K),
        poly([(12.0, 5.0), (14.4, 7.4), (17.6, 7.4), (20.0, 5.0), (18.8, 10.6), (13.2, 10.6)], bevel=0.7, material="Oil"),
        box(13.2, 14.2, 18.8, 15.6, corner=0.4, material="Spark"), box(13.2, 21.4, 18.8, 22.8, corner=0.4, material="Spark"),
        poly([(14.2, 25.4), (17.8, 25.4), (17.0, 28.2), (16.0, 30.6), (15.0, 28.2)], material="Spark", glint=True),
    ], (16.0, 26.0)),
}
