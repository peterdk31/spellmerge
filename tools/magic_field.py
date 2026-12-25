#!/usr/bin/env python3
"""The magic field of a room's ground (docs/milestones/hub-awakening.md, "The magic field: motes and
the places' runes"; hub awakening HA4): a hidden field of single-pixel motes over the floor, and
round each of the room's places rings of tiny runes (`field.rings`).

    python3 tools/magic_field.py content/rooms/hub/hub.shape.json   # draw the room's ground and its field

A pass of its own, after the ground's drawing and outside it (`tools/ground_shape.py`'s `Drawing`,
which `gameplay/feel/ground/` and `GroundKernel` mirror, gains nothing for it): a shape file with a
`field` and `places` has its field placed from them when its ground is written (`ground_shape.files_of`
calls `files` below), so moving a place in the shape file moves its rings, and `ground_shape.py --check`
holds the field up to date with the ground. A room with a field is never drawn mirrored (the hub is in
no run's pool), so its baked art is what is shown.

What it writes, beside each floor image (`<room>_ground_floor.png`, `@2x`):

- **the places' runes painted into the floor** at their dim colour (their family's shadow taken
  `dim_toward_floor` per cent of the way to the floor material's own colour): the rest
  look once the island is awake, under full light. Each rune is one of the island's twelve
  (`room_art.RUNES`), upright, 5 art pixels a side at 2x and 3 at 1x, never touching another rune;
  a ring's runes are spaced `rune_every` world units round it, the rings `ring_gap` apart from the
  place's `inner` radius. A rune whose box at 2x would leave the free floor or touch an earlier one is
  left out (the earlier places' rings first: the first place, the great circle, keeps its rings
  whole); at 1x, where the boxes are closer, a rune is drawn where its box is free floor and touches
  no other there, so the 1x rings are the 2x ones thinned (the same places, glyphs and families).
- **the field's mask** (`<room>_ground_field.png`, `@2x`), a grey-and-alpha PNG the size of its floor:
  grey holds a pixel's kind in its low 2 bits (`KIND_*`: nothing, a mote, a rune's stroke) and its
  family in the next 3 (0 to 4: the coast's seam colours, fire, spark, arc, ice, void); alpha holds,
  for a mote, its phase (1 to 255), and for a rune's stroke its offset from the rune's anchor (the top
  left of its box: `1 + dx * 5 + dy`, dx and dy 0 to 4). Every other pixel of the free floor is
  `KIND_FREE` (alpha 255): an excited mote may light it (its jitter), so the shader needs no look at
  the floor itself; 0 is nothing, off the free floor, and the shader is done there at once.

**The free floor** is every pixel of the ground further than EDGE world units from its edge (never the
coast's seam, lip or rock), whatever is drawn on it: the hub's ground has a texture, paths and things
lying on it (tools/ground_dressing.py), and the magic lies over them all.

The motes: one in about `mote_every` by `mote_every` art pixels at 2x, a seeded point in each cell
of that grid (jittered, never a grid), kept only on the free floor and touching no other mote and no rune (8 neighbours). At 1x a
mote stands at its 2x pixel halved, kept where that pixel is free floor and touches no other there, so
the 1x mask is the 2x one's thinned (the same places, families and phases).

**A mote's or rune's family is the coast's**: the family of the seam's band where a ray from the
outline's centre through it meets the coast (the rim the ground drew, each point the band its seam
was drawn in there), so the
field's colours sweep round the island as the coast's do; a rune takes its ring's family at its anchor.

Python 3.10 and the standard library only (tools/README.md); the same inputs give the same files.
"""

from __future__ import annotations

import bisect
import math
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# A mask pixel's kind (its grey's low 2 bits).
KIND_NOTHING = 0
KIND_MOTE = 1
KIND_RUNE = 2
KIND_FREE = 3
FREE_ALPHA = 255
# How far in from the ground's edge the free floor begins (world units: past the lip and its stones).
EDGE = 9
# A rune's box at each detail (art pixels a side), by art pixels a world pixel.
GLYPH = {1: 3, 2: 5}
# The most bytes a mask may be (AGENTS.md, hard rule 3: 1 MB an image).
MOST_BYTES = 1024 * 1024
# The art pixels a world pixel of the fine field (ArtDetail.DETAIL).
DETAIL = 2


def runes() -> list[list[list[tuple[float, float]]]]:
    """The island's twelve runes (strokes in a 4 x 4 box round their middle, world units)."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import room_art  # noqa: E402 (the runes are its, kept for these rings: one definition)

    return room_art.RUNES


def glyph(strokes: list[list[tuple[float, float]]], size: int) -> list[tuple[int, int]]:
    """The pixels of a rune drawn in a box `size` pixels a side: its strokes, each corner put on the
    nearest pixel of the box and joined by a line a pixel wide (sorted, each once)."""
    def at(v: float) -> int:
        return max(0, min(size - 1, int(math.floor((v + 1.6) / 3.2 * (size - 1) + 0.5))))

    found: set[tuple[int, int]] = set()
    for stroke in strokes:
        for (x0, y0), (x1, y1) in zip(stroke, stroke[1:]):
            a, b = (at(x0), at(y0)), (at(x1), at(y1))
            steps = max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1)
            for i in range(steps + 1):
                t = i / steps
                found.add((int(math.floor(a[0] + (b[0] - a[0]) * t + 0.5)), int(math.floor(a[1] + (b[1] - a[1]) * t + 0.5))))
    return sorted(found)


class Field:
    """The field of one ground: where its motes and runes are, at both details, and what they paint.

    `floor` and `fine_floor` are the floor's RGBA bytes at 1x (`w` by `h`) and 2x, `free` and `fine_free`
    where a mote may lie (a byte a pixel); `bare` is the floor material's own colour; `families` the seam's colours, in order (their names); `rim` the
    coast's points (as the ground traced them) and `rim_bands` the seam's band at each (the drawing's own);
    `shadows` each family's shadow colour (the runes are painted a step under it, `dims`); `unit(*values)` the generator's hash to [0, 1)."""

    def __init__(self, shape: dict, w: int, h: int, floor: bytearray, fine_floor: bytearray,
                 free: bytearray, fine_free: bytearray, bare: tuple[int, int, int],
                 families: list[str], rim: list[tuple[float, float]], rim_bands: list[int],
                 shadows: list[tuple[int, int, int]], unit) -> None:
        self.spec = shape["field"]
        self.places = shape.get("places", [])
        self.centre = tuple(float(v) for v in shape["outlines"][0]["centre"])
        self.w, self.h = w, h
        self.fw, self.fh = w * DETAIL, h * DETAIL
        self.floor = bytearray(floor)
        self.fine_floor = bytearray(fine_floor)
        self.free = {1: free, DETAIL: fine_free}
        self.bare = bare
        self.families = families
        self.shadows = shadows
        # The runes' dim colour: each family's shadow taken `dim_toward_floor` per cent of the way to the
        # bare floor (the owner, 2026-12-03: a step fainter than the shadow, still read on the black).
        self.dims = [dim_colour(s, bare, int(self.spec.get("dim_toward_floor", 0))) for s in shadows]
        self.unit = unit
        self.seed = int(self.spec.get("seed", 0))
        self._bands(rim, rim_bands)
        self.mask = bytearray(w * h * 2)
        self.fine_mask = bytearray(self.fw * self.fh * 2)
        # Every rune's box and a pixel round it, at each detail: no mote stands there.
        self.reserved = {1: bytearray(w * h), 2: bytearray(self.fw * self.fh)}
        for d, mask in ((1, self.mask), (DETAIL, self.fine_mask)):
            for p, on in enumerate(self.free[d]):
                if on:
                    mask[p * 2] = KIND_FREE
                    mask[p * 2 + 1] = FREE_ALPHA
        # Runes as (place, ring, x, y, family, glyph index, drawn at 1x too), in the order placed; motes as
        # (x2, y2, family, phase) at 2x.
        self.runes: list[tuple[int, int, float, float, int, int, bool]] = []
        self.motes: list[tuple[int, int, int, int]] = []
        self.motes_1x = 0
        strokes = runes()
        self.glyphs = {d: [glyph(s, GLYPH[d]) for s in strokes] for d in GLYPH}
        self._place_runes()
        self._place_motes()

    # --- the coast's families --------------------------------------------------------------------

    def _bands(self, rim: list[tuple[float, float]], rim_bands: list[int]) -> None:
        """Each rim point's angle round the centre and its band, sorted by angle, for `family_at`."""
        cx, cy = self.centre
        marks = sorted((math.atan2(y - cy, x - cx), band) for (x, y), band in zip(rim, rim_bands))
        self._angles = [a for a, _ in marks]
        self._band_of = [b for _, b in marks]

    def family_at(self, x: float, y: float) -> int:
        """The family of the coast's band in the direction of (x, y) from the centre: the band of
        the rim point nearest that direction."""
        a = math.atan2(y - self.centre[1], x - self.centre[0])
        i = bisect.bisect_left(self._angles, a)
        n = len(self._angles)
        best = min((i - 1) % n, i % n, key=lambda k: abs(math.remainder(self._angles[k] - a, math.tau)))
        return self._band_of[best]

    # --- what is free ----------------------------------------------------------------------------

    def _is_free(self, d: int, x: int, y: int) -> bool:
        width, height = self.w * d, self.h * d
        return 0 <= x < width and 0 <= y < height and bool(self.free[d][y * width + x])

    def _taken(self, mask: bytearray, width: int, height: int, x: int, y: int) -> bool:
        """Whether a mote or rune lies on (x, y) or any of its 8 neighbours."""
        for ny in range(y - 1, y + 2):
            for nx in range(x - 1, x + 2):
                if 0 <= nx < width and 0 <= ny < height and mask[(ny * width + nx) * 2] & 3 in (KIND_MOTE, KIND_RUNE):
                    return True
        return False

    def _box_free(self, d: int, ox: int, oy: int) -> bool:
        """Whether a rune's box at detail `d`, its top left (ox, oy), lies on free floor and touches nothing."""
        mask, width, height = (self.mask, self.w, self.h) if d == 1 else (self.fine_mask, self.fw, self.fh)
        size = GLYPH[d]
        for y in range(oy, oy + size):
            for x in range(ox, ox + size):
                if not self._is_free(d, x, y) or self._taken(mask, width, height, x, y):
                    return False
        return True

    # --- the runes -------------------------------------------------------------------------------

    @staticmethod
    def box_of(d: int, x: float, y: float) -> tuple[int, int]:
        """The top left of the box of a rune whose middle is at world (x, y), at detail `d`."""
        size = GLYPH[d]
        return int(math.floor(x * d + 0.5)) - size // 2, int(math.floor(y * d + 0.5)) - size // 2

    def _place_runes(self) -> None:
        rings = int(self.spec.get("rings", 4))
        gap = float(self.spec["ring_gap"])
        every = float(self.spec["rune_every"])
        for k, place in enumerate(self.places):
            px, py = (float(v) for v in place["at"])
            for ring in range(rings):
                r = float(place["inner"]) + gap * ring
                count = max(6, int(round(math.tau * r / every)))
                turn = self.unit(self.seed, k, ring, 1)
                for i in range(count):
                    a = (i + turn) * math.tau / count
                    x, y = px + r * math.cos(a), py + r * math.sin(a)
                    fine_box = self.box_of(DETAIL, x, y)
                    if not self._box_free(DETAIL, *fine_box):
                        continue
                    family = self.family_at(x, y)
                    which = int(self.unit(self.seed, k, ring, i, 2) * len(self.glyphs[1])) % len(self.glyphs[1])
                    self._put_rune(DETAIL, *fine_box, family, which)
                    box = self.box_of(1, x, y)
                    shown = self._box_free(1, *box)
                    if shown:
                        self._put_rune(1, *box, family, which)
                    self.runes.append((k, ring, x, y, family, which, shown))

    def _put_rune(self, d: int, ox: int, oy: int, family: int, which: int) -> None:
        image, mask, width = (self.floor, self.mask, self.w) if d == 1 else (self.fine_floor, self.fine_mask, self.fw)
        r, g, b = self.dims[family]
        size = GLYPH[d]
        reserved = self.reserved[d]
        for y in range(max(0, oy - 1), min(len(reserved) // width, oy + size + 1)):
            for x in range(max(0, ox - 1), min(width, ox + size + 1)):
                reserved[y * width + x] = 1
        for dx, dy in self.glyphs[d][which]:
            p = (oy + dy) * width + ox + dx
            mask[p * 2] = KIND_RUNE | family << 2
            mask[p * 2 + 1] = 1 + dx * 5 + dy
            image[p * 4:p * 4 + 3] = bytes((r, g, b))

    # --- the motes -------------------------------------------------------------------------------

    def _place_motes(self) -> None:
        cell = int(self.spec["mote_every"])
        for cy in range(self.fh // cell):
            for cx in range(self.fw // cell):
                x = cx * cell + int(self.unit(self.seed, cx, cy, 11) * cell)
                y = cy * cell + int(self.unit(self.seed, cx, cy, 12) * cell)
                if self.reserved[2][y * self.fw + x] or not self._is_free(DETAIL, x, y) \
                        or self._taken(self.fine_mask, self.fw, self.fh, x, y):
                    continue
                family = self.family_at((x + 0.5) / DETAIL, (y + 0.5) / DETAIL)
                phase = 1 + int(self.unit(self.seed, cx, cy, 13) * 255) % 255
                p = y * self.fw + x
                self.fine_mask[p * 2] = KIND_MOTE | family << 2
                self.fine_mask[p * 2 + 1] = phase
                self.motes.append((x, y, family, phase))
        for x, y, family, phase in self.motes:
            hx, hy = x // DETAIL, y // DETAIL
            if not self.reserved[1][hy * self.w + hx] and self._is_free(1, hx, hy) \
                    and not self._taken(self.mask, self.w, self.h, hx, hy):
                p = hy * self.w + hx
                self.mask[p * 2] = KIND_MOTE | family << 2
                self.mask[p * 2 + 1] = phase
                self.motes_1x += 1


def dim_colour(shadow: tuple[int, int, int], floor: tuple[int, int, int], percent: int) -> tuple[int, int, int]:
    """`shadow` taken `percent` per cent of the way to `floor`, rounded to the nearest whole value
    (integers only, so tests/gameplay/feel/test_ground_drawing.gd works it out to the same bytes)."""
    return (
        (shadow[0] * (100 - percent) + floor[0] * percent + 50) // 100,
        (shadow[1] * (100 - percent) + floor[1] * percent + 50) // 100,
        (shadow[2] * (100 - percent) + floor[2] * percent + 50) // 100,
    )


def png_grey_alpha(width: int, height: int, la: bytearray) -> bytes:
    """A PNG of `la` (grey then alpha, 2 bytes a pixel, rows top down), 8 bits a channel."""
    stride = width * 2
    rows = bytearray()
    for y in range(height):
        rows.append(0)
        rows.extend(la[y * stride:(y + 1) * stride])
    out = bytearray(b"\x89PNG\r\n\x1a\n")
    for kind, data in ((b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 4, 0, 0, 0)), (b"IDAT", zlib.compress(bytes(rows), 9)), (b"IEND", b"")):
        out += struct.pack(">I", len(data)) + kind + data
        out += struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    return bytes(out)


def inside(drawing, reach: int = EDGE) -> bytearray:
    """A byte a pixel of the ground `drawing`: 1 where the floor is further than `reach` world units
    from its edge."""
    most = reach * drawing.detail
    far = drawing._edge_distance(most)
    return bytearray(1 if drawing.solid[p] and drawing.ground.land[p] and far[p] > most else 0 for p in range(drawing.w * drawing.h))


def field_of(drawing, shape: dict) -> Field:
    """The field of a ground drawn by `tools/ground_shape.py` (its `Drawing`) from `shape`, on its
    floor as it is dressed (`dressing`: tools/ground_dressing.py)."""
    import ground_dressing
    import ground_shape as gs

    style = gs.load_style(shape["edge"])
    seam = style["seam"]
    mats = gs.materials()
    families = list(seam["colours"])
    bare = gs.colour(gs.load_ground(shape["ground"])["base"], mats)
    fine = drawing.fine
    rim = drawing.rims[0]
    # The seam's band the ground drew at each rim point (one banding: the drawing's).
    bands = [drawing.band[int(y) * drawing.w + int(x)] for x, y in rim]
    free, fine_free = inside(drawing), inside(fine)
    floor, fine_floor = bytearray(drawing.floor), bytearray(fine.floor)
    dims = [dim_colour(tuple(mats[name][0]), bare, int(shape["field"].get("dim_toward_floor", 0))) for name in families]
    if "dressing" in shape:
        ground_dressing.dress(shape, drawing.w, floor, fine_floor, free, fine_free)
        ground_dressing.fewer(floor, drawing.w, dims)
        ground_dressing.fewer(fine_floor, fine.w, dims)
    return Field(shape, drawing.w, drawing.h, floor, fine_floor, free, fine_free, bare, families, rim, bands,
                 [tuple(mats[name][0]) for name in families], gs.unit)


def files(drawing, shape: dict) -> dict[str, bytes]:
    """The painted floors and the masks of a ground with a field, by what `ground_shape.outputs_of`
    calls them."""
    return written(field_of(drawing, shape))


def written(field: Field) -> dict[str, bytes]:
    """The files of `field`, by what `ground_shape.outputs_of` calls them."""
    import ground_shape as gs

    found = {
        "floor": gs.png(field.w, field.h, field.floor),
        "fine_floor": gs.png(field.fw, field.fh, field.fine_floor),
        "field": png_grey_alpha(field.w, field.h, field.mask),
        "fine_field": png_grey_alpha(field.fw, field.fh, field.fine_mask),
    }
    for kind in ("field", "fine_field"):
        if len(found[kind]) > MOST_BYTES:
            raise ValueError(f"the field's {kind} mask would be {len(found[kind])} bytes, over the {MOST_BYTES} a file may be")
    return found


def main(argv: list[str]) -> int:
    import ground_shape as gs

    if not argv:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    for name in argv:
        outs = gs.generate(Path(name).resolve())
        print("wrote " + ", ".join(str(p.relative_to(ROOT)) for p in outs.values()))
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    sys.exit(main(sys.argv[1:]))
