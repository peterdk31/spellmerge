# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Twain Staff: split down its middle, half red and half grey: two hooks, one curling up, one down."""
from sprite_rules import box, poly, rod
from . import LoosePart, upright
_P = dict(material="Fire")
_K = dict(material="Stone")
_ROOM = 20
_C = (16.0, -4.0)
def _hook(side, mat):
    """An arm that goes out and curls back: the red one up and to the right, the grey one the same turned half round."""
    way = [(18.0, -4.0), (26.0, -5.2), (29.4, -10.0), (27.6, -15.6), (21.6, -17.4), (17.0, -14.6)]
    if side < 0:
        way = [(2 * _C[0] - x, 2 * _C[1] - y) for x, y in way]
    wide = [2.9, 2.9, 2.7, 2.4, 1.9, 0.8]
    return [rod(way[i], way[i + 1], wide[i], wide[i + 1], seam=False, **mat) for i in range(5)][::-1] + [
        box(way[1][0] - 1.2, way[1][1] - 3.6, way[1][0] + 1.2, way[1][1] + 3.6, corner=0.5, material="Bone")]
PARTS = {
    "hook_down": LoosePart(_hook(-1, _K), (12.0, -4.0), room=_ROOM),
    "hook_up": LoosePart(_hook(1, _P), (20.0, -4.0), room=_ROOM),
    "stem": LoosePart([
        upright([(13.9, 1.0), (16.0, 1.0), (16.0, 27.0), (14.1, 27.0)], bevel=0.6, **_K), upright([(16.0, 1.0), (18.1, 1.0), (17.9, 27.0), (16.0, 27.0)], bevel=0.6, seam=False, **_P),
        box(13.0, 13.0, 19.0, 14.6, corner=0.5, material="Bone"), box(13.0, 20.8, 19.0, 22.4, corner=0.5, material="Bone"),
        poly([(14.1, 26.4), (17.9, 26.4), (17.0, 28.6), (16.0, 30.6), (15.0, 28.6)], material="Bone", glint=True),
    ], (16.0, 26.0)),
    "block": LoosePart([
        poly([(8.8, -6.4), (11.0, -9.2), (16.0, -10.0), (16.0, 3.4), (11.4, 2.4), (8.8, -0.6)], bevel=1.0, **_K),
        poly([(16.0, -10.0), (21.0, -9.2), (23.2, -6.4), (23.2, -0.6), (20.6, 2.4), (16.0, 3.4)], bevel=1.0, seam=False, **_P),
    ], (16.0, 3.0), room=_ROOM),
}
