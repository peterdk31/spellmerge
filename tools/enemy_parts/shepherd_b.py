"""Look B: the crook's curl is a great ribbed ram's horn wound round its face; two bells on a thong."""
import math
import sheep_art  # noqa: F401
import castle_shapes  # noqa: F401
from boss_designs.shapes import band, limb, mass, relit
from sprite_rules import PALETTE, ball, box, poly
from . import LoosePart

_ROOM = 32
_C = (17.0, -9.0)
PALETTE.setdefault("Ram", ("#5a5049", "#b27a4a", "#f5cfa8"))


def _coil(a0, a1, r0, r1, n=26):
    return [(_C[0] + math.cos(a0 + (a1 - a0) * k / n) * (r0 + (r1 - r0) * k / n), _C[1] + math.sin(a0 + (a1 - a0) * k / n) * (r0 + (r1 - r0) * k / n) * 0.96) for k in range(n + 1)]


# Up from the shaft at the lower left, over and round, ending in a flick outward at the right.
_LINE = _coil(math.radians(128), math.radians(400), 12.2, 11.0)
_LINE = [(15.6, 8.0), (12.6, 4.6)] + _LINE[2:] + [(26.4, 0.6), (30.2, 2.0), (33.2, -0.8)]


def _bell(x, y, k):
    return [ball((x, y + 4.6 * k), 0.9 * k, 0.9 * k, material="Oil"),
            mass([(x - 1.4 * k, y - 1.2 * k), (x + 1.4 * k, y - 1.2 * k), (x + 2.2 * k, y + 1.8 * k), (x + 3.0 * k, y + 3.8 * k), (x - 3.0 * k, y + 3.8 * k), (x - 2.2 * k, y + 1.8 * k)], rim=1.6, material="Brass")]


PARTS = {
    "horn": LoosePart(
        [limb(_LINE, [2.4, 3.6, 4.6, 4.8, 4.6, 4.0, 3.2, 2.2, 1.0], material="Ram", seam=True)]
        + [band(_LINE, t, 4.6 - 2.2 * max(0.0, t - 0.4) * 1.6, 0.35, colour="#5a5049", seam=False, slant=0.9) for t in [0.12 + 0.052 * k for k in range(15)]],
        (15.5, 7.0), room=_ROOM),
    "heart": LoosePart(
        [ball((17.0, -8.6), 8.0, 7.6, material="Mahogany", surface="grain", lean=0.6, seed=4)],
        (15.5, 7.0), room=_ROOM),
    "bells": LoosePart(
        [limb([(13.0, 8.0), (9.0, 10.0), (8.0, 13.0)], [0.7, 0.6, 0.6], material="Oil", seam=False), *_bell(8.0, 13.6, 1.0),
         limb([(19.0, 8.0), (21.6, 9.6), (22.4, 12.0)], [0.6, 0.6], material="Oil", seam=False), *_bell(22.4, 12.6, 0.8)],
        (15.5, 8.0), room=_ROOM),
    "wool": LoosePart(
        [ball((x, y), r, r * 0.95, lean=0.9, material="Fleece", seam=False) for x, y, r in ((28.6, 1.6, 2.2), (31.4, 3.0, 2.5), (29.4, 5.0, 2.1), (30.4, 7.4, 1.3))],
        (30.0, 1.0), "horn", room=_ROOM),
    "shaft": LoosePart(
        [limb([(16.0, 29.0), (15.6, 20.0), (15.6, 5.0)], [1.9, 2.1, 2.3], seed=7, material="Wood", surface="grain"),
         box(12.4, 5.6, 18.8, 8.4, corner=0.9, material="Oil"),
         poly([(14.0, 26.6), (18.0, 26.6), (17.4, 29.0), (16.0, 31.2), (14.6, 29.0)], bevel=0.8, material="Brass")],
        (16.0, 30.0), room=_ROOM),
}
ORDER = ["shaft", "heart", "horn", "wool", "bells"]
FACE = (17.0, -8.4)
