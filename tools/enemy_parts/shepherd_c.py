"""Look C: the Loaded Crook. Its long hook holds a ball of wool, the very one it throws; the hook stands empty until it
has wound another. Its face is in a carved knot below, a bell on its collar."""
import math
import sheep_art  # noqa: F401
import castle_shapes  # noqa: F401
from boss_designs.shapes import band, limb, mass, relit, stretch
from sprite_rules import ball, box, poly
from . import LoosePart
from .shepherd_a import fleece

_ROOM = 32
_HOOK = [(16.0, -2.0), (13.4, -6.6), (8.6, -13.0), (9.0, -21.6), (16.4, -27.6), (25.4, -24.6), (28.4, -16.6), (25.0, -10.4), (28.4, -7.0), (32.4, -8.6)]
_WOOD = dict(material="Wood", surface="grain")

PARTS = {
    "hook": LoosePart(
        [limb(_HOOK, [2.7, 2.6, 2.5, 2.4, 2.3, 2.1, 1.8, 1.6, 1.3, 0.9], material="Wood"),
         stretch(_HOOK, 0.02, 0.14, 3.0, material="Claret", surface="wrap")],
        (16.0, -2.0), room=_ROOM),
    "ball": LoosePart(
        fleece((18.2, -16.4), 5.0, 4.6, 9, 3.4, 0.3)
        + [ball((x, y), r, r * 0.9, lean=0.95, material="Fleece", seam=True) for x, y, r in ((16.0, -18.2, 2.7), (20.6, -17.6, 2.8), (17.6, -13.6, 2.9))],
        (18.0, -16.5), "hook", room=_ROOM),
    "knot": LoosePart(
        [mass([(8.2, 3.6), (10.0, -0.8), (16.0, -2.8), (22.0, -0.8), (24.0, 3.6), (22.2, 8.2), (16.0, 10.6), (9.8, 8.2)], rim=3.0, seed=6, **_WOOD)],
        (16.0, 9.0), room=_ROOM),
    "bell": LoosePart(
        [ball((16.0, 17.6), 1.0, 1.0, material="Oil"),
         mass([(14.6, 11.4), (17.4, 11.4), (18.2, 14.2), (19.4, 16.4), (18.9, 17.3), (13.1, 17.3), (12.6, 16.4), (13.8, 14.2)], rim=2.2, material="Brass"),
         box(11.8, 9.4, 20.2, 11.8, corner=0.9, material="Claret")],
        (16.0, 10.5), room=_ROOM),
    "shaft": LoosePart(
        [limb([(16.0, 29.0), (15.6, 20.0), (16.0, 6.0)], [1.9, 2.1, 2.3], seed=7, **_WOOD),
         poly([(14.0, 26.6), (18.0, 26.6), (17.4, 29.0), (16.0, 31.2), (14.6, 29.0)], bevel=0.8, material="Brass")],
        (16.0, 30.0), room=_ROOM),
}
ORDER = ["shaft", "hook", "ball", "knot", "bell"]
FACE = (16.0, 4.0)
