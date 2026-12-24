"""A room's pits, drawn over its ground (content/edges/README.md, "shaft"). Used by
tools/ground_shape.py once the ground itself is drawn: a pass of its own, so the ground's own drawing
(and its native twin) knows nothing of it; its game twin is gameplay/feel/ground/ground_pits.gd,
the same bytes.

A pit is a place where the floor has fallen in. It is drawn from its **hole cells** (the 8 px cells a
body falls through), not from the shape's oval, so the edge one sees is the edge one falls from, to a
few pixels: the lip's broken edge wanders `CORNER` art pixels at most from its cells' sides, and the opening's
corners are broken off by four at most. Everything is worked
out in whole art pixels (2 a world pixel) and hashes of whole numbers:

- **the lip**: thick broken flagstones round the opening, each its own tone, its top and left side lit
  and its foot shaded; some are sunk, some gone, so it never closes into a ring;
- **the shaft**: under every edge that faces down, the slab's cut face, then the shaft's far wall in
  courses of stone that grow shorter and darker as they go down, stones missing from them, until the
  dark; the west side's shadow lies over it (the light comes from the upper left);
- **the storey below**: far down, a pool of cold light on what is left of it, stumps and fallen stones;
- **loose stones** on the floor round it: a few sunk, a few lifted.

A pit is of a style: all of its colours and measures are the edge style's `shaft` (content/edges).
"""

from __future__ import annotations

from typing import Callable

Colour = tuple[int, int, int]

# A hole cell's side in world pixels (ground_shape.CELL) and in art pixels, and the art's detail.
CELL = 8
DETAIL = 2
SIDE = CELL * DETAIL
# The most a corner of the opening is broken off, and a lip stone's edge strays, in art pixels.
CORNER = 8
JUTS = 3
# The sides of a cell as the floor lies across them.
NORTH, EAST, SOUTH, WEST = 0, 1, 2, 3
AWAY = ((0, -1), (1, 0), (0, 1), (-1, 0))
# What each hash is drawn for (its last number), so no two choices follow each other.
LENGTH, JUT, DEPTH, TONE, KIND, WORN, BLOCK, GONE, LOOSE, BELOW = range(9101, 9111)
RAG, CRACK, THING = range(9131, 9134)
# How far a north stone juts, and the most the broken edge wanders besides, in art pixels: together at
# most `CORNER`. The masonry begins this far below the hole's own side, under the slab.
NORTH_JUTS = (-5, -2, 0, 1, 3, 6)
RAGGED = 2
WALL_FROM = 6
# The most a stone may hang over its own north side: the opening starting farther below a side was closed by
# another side, and no overhang is drawn there.
HANG_MOST = 16
# How far in from the void a gap that runs out into it is swept clean of its lip (the most a lip wanders), and
# how far above its column a thing in the shaft needs floor to hang from: with none it is not drawn.
SWEPT = 8
# How much floor of its own (world pixels of 64) a cell beside the pit needs to be laid with floor: a shape
# round a hole leaves far more, and less is a crumb at the edge of the void.
FLOORED = 16


class Stone:
    """One flagstone of the lip: which side of the hole it lies on, how far along (`a0` to `a1`), where
    its edge is, how far it juts over the hole (less than 0: broken back), how deep it lies on the floor,
    what it is (0 whole, 1 sunk, 2 gone), and where its straight run of sides starts and ends."""

    def __init__(self, way: int, a0: int, a1: int, edge: int, jut: int, depth: int, key: int, kind: int, first: int, last: int) -> None:
        self.way, self.a0, self.a1, self.edge, self.first, self.last = way, a0, a1, edge, first, last
        self.jut, self.depth, self.key, self.kind = jut, depth, key, kind

    def box(self) -> tuple[int, int, int, int]:
        """Its rectangle (left, top, right, bottom; the last two past it)."""
        if self.way == NORTH:
            return self.a0, self.edge - self.depth, self.a1, self.edge + self.jut
        if self.way == SOUTH:
            return self.a0, self.edge - self.jut, self.a1, self.edge + self.depth
        if self.way == WEST:
            return self.edge - self.depth, self.a0, self.edge + self.jut, self.a1
        return self.edge - self.jut, self.a0, self.edge + self.depth, self.a1


class Pits:
    """The pits of one ground, drawn over its floor (1x and 2x) and its rock face (2x)."""

    def __init__(self, w: int, h: int, floor: bytearray, fine: bytearray, under: bytearray, seed: int,
                 spec: dict, colour: Callable[[str], Colour], hash32: Callable[..., int]) -> None:
        self.w, self.h = w * DETAIL, h * DETAIL
        self.floor, self.fine, self.under = floor, fine, under
        self.seed = seed
        self.hash = hash32
        lip, wall, below = spec["lip"], spec["wall"], spec["below"]
        self.tones = [colour(c) for c in lip["tones"]]
        self.lip_light, self.lip_dark = colour(lip["light"]), colour(lip["dark"])
        self.sunk = colour(lip["sunk"])
        self.stone_length = [int(v) for v in lip["length"]]
        self.stone_depth = [int(v) for v in lip["depth"]]
        self.gone = int(lip["gone"])
        self.sinks = int(lip["sinks"])
        self.loose = int(lip["loose"])
        self.deep = colour(spec["deep"])
        self.cut = [colour(c) for c in spec["cut"]]
        self.courses = [int(v) for v in wall["courses"]]
        self.missing = [int(v) for v in wall["missing"]]
        self.block = [int(v) for v in wall["block"]]
        # Each course's face, its lit top row and its joints, darker by the course; one more, the dark.
        fades = [int(v) for v in wall["fade"]] + [100]
        self.faces = [[_mix(colour(c), self.deep, f) for c in wall["faces"]] for f in fades]
        self.lights = [_mix(colour(wall["light"]), self.deep, f) for f in fades]
        self.joints = [_mix(colour(wall["joint"]), self.deep, f) for f in fades]
        self.most = int(wall["most"])
        self.shade = int(wall["shade"])
        self.glows = [colour(c) for c in below["glow"]]
        self.rubble = [colour(c) for c in below["rubble"]]
        self.stuff = {name: [colour(c) for c in found] for name, found in spec["things"].items()}

    def draw(self, pit: bytearray, things: list[tuple[int, int, str, int]] | None = None) -> None:
        """Every pit of the ground (`pit`: 1 at each world pixel of the shape's ovals), and in their
        shafts `things`: each a cell of its pit, what it is and how far along the pit (per cent)."""
        self.things = things or []
        cells = cells_of(pit, self.w // DETAIL, self.h // DETAIL)
        self._lay(pit, set(cells))
        left = set(cells)
        for start in cells:
            if start not in left:
                continue
            left.discard(start)
            found = [start]
            k = 0
            while k < len(found):
                cx, cy = found[k]
                k += 1
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        near = (cx + dx, cy + dy)
                        if near in left:
                            left.discard(near)
                            found.append(near)
            self._pit(found)

    def _lay(self, pit: bytearray, held: set[tuple[int, int]]) -> None:
        """Floor laid where the shape's ovals run past the hole cells: a body stands there. Not in a cell
        with next to no floor of its own (`FLOORED`): that is the void a gap runs out into."""
        wide = self.w // DETAIL
        # As it was before any was laid.
        was = bytes(self.floor)
        floored: dict[tuple[int, int], bool] = {}
        at = pit.find(1)
        while at >= 0:
            x, y = at % wide, at // wide
            cell = (x // CELL, y // CELL)
            if cell not in held and cell not in floored:
                floored[cell] = sum(was[((cell[1] * CELL + j) * wide + cell[0] * CELL + i) * 4 + 3] != 0 for j in range(CELL) for i in range(CELL)) >= FLOORED
            if floored.get(cell, False):
                self._lay_on(at)
                # And the seam between it and the floor, where a side drawn by points rounds to neither.
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    if not (0 <= x + 2 * dx < wide and 0 <= y + 2 * dy < self.h // DETAIL):
                        continue
                    q, past = at + dx + dy * wide, at + 2 * (dx + dy * wide)
                    if not pit[q] and not was[q * 4 + 3] and was[past * 4 + 3] and ((x + dx) // CELL, (y + dy) // CELL) not in held:
                        self._lay_on(q)
            at = pit.find(1, at + 1)

    def _lay_on(self, at: int) -> None:
        """Plain floor on a world pixel."""
        wide = self.w // DETAIL
        p = at // wide * DETAIL * self.w + at % wide * DETAIL
        for q in (p, p + 1, p + self.w, p + self.w + 1):
            self._put(self.fine, q, self.tones[0])
            self.under[q * 4:q * 4 + 4] = b"\0\0\0\0"
        self._put(self.floor, at, self.tones[0])

    # -- one pit --

    def _pit(self, cells: list[tuple[int, int]]) -> None:
        held = set(cells)
        # The box its opening is worked out in: the cells and one more round them (it may pass the
        # ground's border, where nothing is open).
        self.x0, self.y0 = min(c for c, _ in cells) * SIDE - SIDE, min(r for _, r in cells) * SIDE - SIDE
        self.x1, self.y1 = (max(c for c, _ in cells) + 2) * SIDE, (max(r for _, r in cells) + 2) * SIDE
        self.bw = self.x1 - self.x0
        self.open = bytearray(self.bw * (self.y1 - self.y0))
        for c, r in cells:
            self._mark(c * SIDE, r * SIDE, (c + 1) * SIDE, (r + 1) * SIDE, 1)
        stones = self._stones(held)
        self._cut_corners(held)
        self.base = bytes(self.open)
        for stone in stones:
            self._jut(stone)
        self._ragged()
        self._open_out(cells, held)
        self._clear(held)
        for stone in stones:
            self._draw_stone(stone)
        self._loose(stones)
        self._crack(stones)
        self._bevel()
        self._shaft(self._levels(cells))
        self._below(cells)
        left, right = self.x0 + SIDE, self.x1 - SIDE
        for c, r, kind, at in self.things:
            if (c, r) in held:
                self._thing(kind, left + (right - left) * at // 100, 1 if at < 50 else -1)
        self._coarse(self.x0 - SIDE, self.y0 - SIDE, self.x1 + SIDE, self.y1 + SIDE)

    def _mark(self, x0: int, y0: int, x1: int, y1: int, value: int) -> None:
        for y in range(max(y0, 0), min(y1, self.h)):
            row = (y - self.y0) * self.bw - self.x0
            for x in range(max(x0, 0), min(x1, self.w)):
                self.open[row + x] = value

    def _is_open(self, x: int, y: int) -> bool:
        return self.x0 <= x < self.x1 and self.y0 <= y < self.y1 and self.open[(y - self.y0) * self.bw + x - self.x0] != 0

    def _stones(self, held: set[tuple[int, int]]) -> list[Stone]:
        """The lip's stones: every straight run of cell sides, broken into stones of `length` pixels."""
        found: list[Stone] = []
        for way in (NORTH, WEST, EAST, SOUTH):
            ax, ay = AWAY[way]
            flat = way in (NORTH, SOUTH)
            sides = sorted(((r, c) if flat else (c, r)) for c, r in held if (c + ax, r + ay) not in held)
            k = 0
            while k < len(sides):
                line, first = sides[k]
                last = first
                k += 1
                while k < len(sides) and sides[k] == (line, last + 1):
                    last += 1
                    k += 1
                edge = (line + (1 if way in (EAST, SOUTH) else 0)) * SIDE
                self._break(found, way, first * SIDE, (last + 1) * SIDE, edge)
        return found

    def _break(self, found: list[Stone], way: int, a: int, end: int, edge: int) -> None:
        low, most = self.stone_length
        first = a
        while a < end:
            key = self.hash(self.seed, way, a, edge)
            size = low + self.hash(key, LENGTH) % (most - low + 1)
            if end - a - size < low:
                size = end - a
            depth = self.stone_depth[0] + self.hash(key, DEPTH) % (self.stone_depth[1] - self.stone_depth[0] + 1)
            roll = self.hash(key, KIND) % 100
            jut = NORTH_JUTS[self.hash(key, JUT) % len(NORTH_JUTS)] if way == NORTH else self.hash(key, JUT) % (2 * JUTS + 1) - JUTS
            kind = 2 if roll < self.gone else 1 if roll < self.gone + self.sinks else 0
            found.append(Stone(way, a, a + size, edge, jut, depth, key, kind, first, end))
            a += size

    def _jut(self, stone: Stone) -> None:
        """The opening as `stone` leaves it: broken back, or jutting over;
        not at the ends of its run, which the corners' cuts shape (`_cut_corners`)."""
        a0, a1 = max(stone.a0, stone.first + CORNER), min(stone.a1, stone.last - CORNER)
        if a0 >= a1 or stone.jut == 0:
            return
        # Broken back it takes the floor's side of its edge, jutting over the hole's.
        value = 1 if stone.jut < 0 else 0
        start = stone.edge - abs(stone.jut) if (stone.way in (NORTH, WEST)) == (stone.jut < 0) else stone.edge
        if stone.way in (NORTH, SOUTH):
            self._mark(a0, start, a1, start + abs(stone.jut), value)
        else:
            self._mark(start, a0, start + abs(stone.jut), a1, value)

    def _profile(self, key: int, count: int, reach: int) -> list[int]:
        """A broken edge: `count` numbers of 0 to twice `reach`, wandering, here and there snapped."""
        out: list[int] = []
        now = self.hash(key, count, RAG) % (2 * reach + 1)
        while len(out) < count:
            at = len(out)
            step = 3 + self.hash(key, at, RAG) % 7
            then = self.hash(key, at, JUT) % (2 * reach + 1)
            snapped = self.hash(key, at, KIND) % 3 == 0
            out += [now if snapped else (now * (step - i) + then * i) // step for i in range(step)]
            now = then
        return out[:count]

    def _ragged(self) -> None:
        """The opening's whole edge broken: each column's ends moved by a pixel or two, then each row's."""
        for way, count, dx, dy in ((NORTH, self.bw, 0, 1), (WEST, self.y1 - self.y0, 1, 0)):
            key = self.hash(self.seed, self.x0, self.y0, way)
            starts, ends = self._profile(key, count, RAGGED), self._profile(self.hash(key, RAG), count, RAGGED)
            was = bytes(self.open)
            step = dx + dy * self.bw
            for i, is_open in enumerate(was):
                if not is_open:
                    continue
                x, y = i % self.bw + self.x0, i // self.bw + self.y0
                k = x - self.x0 if dy else y - self.y0
                if not was[i - step]:
                    off = starts[k] - RAGGED
                    a, b = min(0, off), max(0, off)
                    self._mark(x + a * dx, y + a * dy, x + b * dx + dy, y + b * dy + dx, 0 if off > 0 else 1)
                if not was[i + step]:
                    off = ends[k] - RAGGED
                    a, b = 1 + min(0, off), 1 + max(0, off)
                    self._mark(x + a * dx, y + a * dy, x + b * dx + dy, y + b * dy + dx, 1 if off > 0 else 0)

    def _crack(self, stones: list[Stone]) -> None:
        """A flagstone here and there cracked through: a short dark line from the edge into the floor."""
        for stone in stones:
            if stone.way not in (NORTH, SOUTH) or self.hash(stone.key, CRACK) % 8:
                continue
            x = stone.a0 + self.hash(stone.key, CRACK, 1) % (stone.a1 - stone.a0)
            back = -1 if stone.way == NORTH else 1
            for i in range(CORNER * 2 + 4 + self.hash(stone.key, CRACK, 2) % 8):
                roll = self.hash(stone.key, CRACK, 3, i) % 5
                x += 1 if roll == 0 else -1 if roll == 1 else 0
                p = self._floor_at(x, stone.edge + back * (i - CORNER))
                if p >= 0:
                    self._put(self.fine, p, self.lip_dark)

    def _cut_corners(self, held: set[tuple[int, int]]) -> None:
        """The opening's corners broken off by a few pixels, out of the floor and out of the hole."""
        corners = sorted({(c + dx, r + dy) for c, r in held for dx in (0, 1) for dy in (0, 1)})
        for cx, cy in corners:
            around = [(cx - 1, cy - 1), (cx, cy - 1), (cx - 1, cy), (cx, cy)]
            count = sum(1 for cell in around if cell in held)
            if count not in (1, 3):
                continue
            size = CORNER - self.hash(self.seed, cx, cy, KIND) % 3
            for i, cell in enumerate(around):
                if (cell in held) != (count == 1):
                    continue
                sx, sy = (-1 if i % 2 == 0 else 1), (-1 if i < 2 else 1)
                for dy in range(size):
                    for dx in range(size - dy):
                        x = cx * SIDE + (dx if sx > 0 else -1 - dx)
                        y = cy * SIDE + (dy if sy > 0 else -1 - dy)
                        self._mark(x, y, x + 1, y + 1, 0 if count == 1 else 1)

    def _open_out(self, cells: list[tuple[int, int]], held: set[tuple[int, int]]) -> None:
        """Where the pit runs out of the room, no lip: with no floor beyond a cell's side, the opening
        goes to that side and no further (`_shaft` hangs no wall there either)."""
        for way in (NORTH, WEST, EAST, SOUTH):
            ax, ay = AWAY[way]
            for c, r in cells:
                if (c + ax, r + ay) in held:
                    continue
                for k in range(SIDE):
                    # The pixel just inside the cell's side, and out from it.
                    x = c * SIDE + (k if ax == 0 else SIDE - 1 if ax > 0 else 0)
                    y = r * SIDE + (k if ay == 0 else SIDE - 1 if ay > 0 else 0)
                    if self._floor_at(x + ax, y + ay) >= 0:
                        continue
                    for i in range(SWEPT):
                        self._mark(x - i * ax, y - i * ay, x - i * ax + 1, y - i * ay + 1, 1)
                        self._mark(x + (i + 1) * ax, y + (i + 1) * ay, x + (i + 1) * ax + 1, y + (i + 1) * ay + 1, 0)

    def _clear(self, held: set[tuple[int, int]]) -> None:
        """The floor and the rock face cleared over the opening, and floor laid under what juts over it."""
        for y in range(max(0, self.y0), min(self.h, self.y1)):
            for x in range(max(0, self.x0), min(self.w, self.x1)):
                p = y * self.w + x
                is_open = self.open[(y - self.y0) * self.bw + x - self.x0] != 0
                if not is_open and (x // SIDE, y // SIDE) not in held:
                    continue
                self.under[p * 4:p * 4 + 4] = b"\0\0\0\0"
                if is_open:
                    self.fine[p * 4:p * 4 + 4] = b"\0\0\0\0"
                else:
                    self._put(self.fine, p, self.tones[0])

    def _put(self, image: bytearray, p: int, rgb: Colour) -> None:
        image[p * 4] = rgb[0]
        image[p * 4 + 1] = rgb[1]
        image[p * 4 + 2] = rgb[2]
        image[p * 4 + 3] = 255

    def _floor_at(self, x: int, y: int) -> int:
        """The floor's pixel at (x, y), or -1 where there is none (the opening, the void)."""
        if not (0 <= x < self.w and 0 <= y < self.h):
            return -1
        p = y * self.w + x
        return p if self.fine[p * 4 + 3] else -1

    def _bevel(self) -> None:
        """The floor's own broken edge: lit where it faces up or left (the hole's south and east sides),
        dark on its west side; its north side's is the slab's cut face (`_shaft`)."""
        dark: list[tuple[int, int]] = []
        mid: list[tuple[int, int]] = []
        lit: list[tuple[int, int]] = []
        for y in range(self.y0, self.y1):
            for x in range(self.x0, self.x1):
                if not self.open[(y - self.y0) * self.bw + x - self.x0]:
                    continue
                if not self._is_open(x - 1, y):
                    dark.append((x - 1, y))
                if not self._is_open(x, y - 1):
                    dark.append((x, y - 1))
                if not self._is_open(x + 1, y):
                    lit.append((x + 1, y))
                    mid.append((x + 2, y))
                if not self._is_open(x, y + 1):
                    lit.append((x, y + 1))
                    mid.append((x, y + 2))
                    dark.append((x, y + 3))
        for places, rgb in ((dark, self.lip_dark), (mid, self.tones[-1]), (lit, self.lip_light)):
            for x, y in places:
                p = self._floor_at(x, y)
                if p >= 0:
                    self._put(self.fine, p, rgb)

    def _draw_stone(self, stone: Stone) -> None:
        # The far lip is the floor's own flagstones, broken off: a stone set there would look built.
        if stone.kind == 2 or stone.way == NORTH:
            return
        left, top, right, bottom = stone.box()
        self._slab(left, top, right, bottom, stone.key, stone.kind == 1)

    def _slab(self, left: int, top: int, right: int, bottom: int, key: int, sunk: bool) -> None:
        """A flagstone lying in the rectangle: its tone, its corners broken; lit along its top and left
        and dark along its foot and right (`sunk`: the other way round, and darker)."""
        tone = self.sunk if sunk else self.tones[self.hash(key, TONE) % len(self.tones)]
        first, last = (self.lip_dark, self.lip_light) if sunk else (self.lip_light, self.lip_dark)
        cuts = [self.hash(key, WORN, i) % 6 for i in range(4)]
        # A pit worn into its face.
        speck = (left + 3 + self.hash(key, WORN, 12) % max(1, right - left - 5), top + 3 + self.hash(key, WORN, 13) % max(1, bottom - top - 5))
        # How far in each side starts and ends (left, right, top, bottom), so no stone is square.
        lean = [self.hash(key, WORN, 4 + i) % 4 for i in range(8)]
        wide, high = max(1, right - left), max(1, bottom - top)
        box = left, top, right, bottom
        for y in range(box[1], box[3]):
            down = y - box[1]
            left = box[0] + (lean[0] * (high - down) + lean[1] * down) // high
            right = box[2] - (lean[2] * (high - down) + lean[3] * down) // high
            for x in range(box[0], box[2]):
                along = x - box[0]
                top = box[1] + (lean[4] * (wide - along) + lean[5] * along) // wide
                bottom = box[3] - (lean[6] * (wide - along) + lean[7] * along) // wide
                if not (left <= x < right and top <= y < bottom):
                    continue
                dx, dy = min(x - left, right - 1 - x), min(y - top, bottom - 1 - y)
                cut = cuts[(1 if x - left > right - 1 - x else 0) + (2 if y - top > bottom - 1 - y else 0)]
                if dx + dy < cut:
                    continue
                p = self._floor_at(x, y)
                if p < 0:
                    continue
                if y == bottom - 1 or x == right - 1:
                    rgb = last if not sunk or y == bottom - 1 else tone
                elif y == top or x == left or dx + dy == cut:
                    rgb = first
                    if not sunk and self.hash(x // 3, y // 3, key, WORN) % 4 == 0:
                        rgb = tone
                elif (x, y) == speck:
                    rgb = _mix(tone, self.lip_dark, 40)
                else:
                    rgb = tone
                self._put(self.fine, p, rgb)

    def _loose(self, stones: list[Stone]) -> None:
        """A few stones of the floor round the pit, sunk or lifted."""
        for stone in stones:
            if self.hash(stone.key, LOOSE) % 100 >= self.loose:
                continue
            ax, ay = AWAY[stone.way]
            out = self.stone_depth[1] + 6 + self.hash(stone.key, LOOSE, 1) % 20
            middle = (stone.a0 + stone.a1) // 2 + self.hash(stone.key, LOOSE, 2) % 13 - 6
            cx = (middle if ax == 0 else stone.edge) + ax * out
            cy = (middle if ay == 0 else stone.edge) + ay * out
            sw = 7 + self.hash(stone.key, LOOSE, 3) % 5
            sh = 5 + self.hash(stone.key, LOOSE, 4) % 4
            self._slab(cx - sw, cy - sh, cx + sw, cy + sh, self.hash(stone.key, LOOSE, 5), self.hash(stone.key, LOOSE, 6) % 3 != 0)
            self._coarse(cx - sw, cy - sh, cx + sw, cy + sh)

    def _levels(self, cells: list[tuple[int, int]]) -> list[int]:
        """How dark each course of this pit's far wall is: as many courses as fill `most` per cent of the
        pit's height, one at least, running through the whole fade, so a low pit is as deep as a high one."""
        high = (max(r for _, r in cells) - min(r for _, r in cells) + 1) * SIDE
        count, run = 0, len(self.cut)
        for height in self.courses:
            run += height
            if count and run * 100 > high * self.most:
                break
            count += 1
        return [course * len(self.courses) // count for course in range(count)]

    def _shaft(self, levels: list[int]) -> None:
        """The slab's broken face and the far wall under every edge that faces down, column by column, and
        the dark below them. The slab's face follows the broken edge, as thick as it broke; the masonry
        begins level under it, hung from the hole's own sides (`base`)."""
        tops, bases, jointed = [-1] * self.bw, [-1] * self.bw, [False] * self.bw
        # Whether it opens to the void there: no floor above it, so no slab and no wall under one.
        bare = [False] * self.bw
        thick = self._profile(self.hash(self.seed, self.x0, self.y0, DEPTH), self.bw, 2)
        blocks: dict[int, int] = {}
        for y in range(self.y0, self.y1):
            row = (y - self.y0) * self.bw
            since = 0
            for k in range(self.bw):
                i, x = row + k, self.x0 + k
                if self.base[i] and not self.base[i - self.bw]:
                    bases[k] = y
                if not self.open[i]:
                    since = 0
                    continue
                if not self.open[i - self.bw]:
                    tops[k] = y
                    jointed[k] = self._jointed(x, y - 3)
                    bare[k] = self._floor_at(x, y - 1) < 0
                    if not self.base[i]:
                        bases[k] = -1
                d = y - tops[k]
                t = 3 + thick[k]
                hang = max(0, tops[k] - bases[k]) if bases[k] >= 0 else 0
                if hang > HANG_MOST:
                    hang = 0
                if bare[k]:
                    rgb = self.deep
                elif d == 0:
                    rgb = self.cut[0] if self.hash(self.seed, x // 5, THING) % 4 else self.cut[1]
                elif d < t:
                    rgb = self.joints[0] if jointed[k] else self.cut[min(d, 4)]
                elif d < t + 3 + hang:
                    rgb = self.cut[5 + min(d - t, 2)]
                else:
                    rgb = self._wall(x, y - bases[k] - WALL_FROM if bases[k] >= 0 else -1, since, levels, blocks)
                self._put(self.under, y * self.w + x, rgb)
                since += 1

    def _jointed(self, x: int, y: int) -> bool:
        """Whether the floor's pixel (x, y) is of a joint between its flagstones, or a crack."""
        p = self._floor_at(x, y)
        return p >= 0 and sum(self.fine[p * 4:p * 4 + 3]) * 4 < sum(self.tones[0]) * 3

    def _wall(self, x: int, d: int, since: int, levels: list[int], blocks: dict[int, int]) -> Colour:
        """The masonry's pixel `d` below its top (less than 0: what a stone broken back shows of its first
        course) at column x, `since` pixels from the shadowed west side; `blocks`, each block's tone (-1:
        it is missing), as they are worked out."""
        hidden = d < 0
        d = max(0, d)
        for course, dark in enumerate(levels):
            height = self.courses[course]
            if d >= height:
                d -= height
                continue
            low, most = self.block
            # The blocks of a course: cells of one width, every other course shifted by half.
            size = low + self.hash(self.seed, course, BLOCK) % (most - low + 1)
            at = x + (size // 2 if course % 2 else 0) + self.hash(self.seed, course, LENGTH) % size
            block = at // size
            tone = blocks.get(block * 16 + course, -2)
            if tone == -2:
                key = self.hash(self.seed, block, course, GONE)
                tone = -1 if self.hash(key, GONE) % 100 < self.missing[dark] else self.hash(key, TONE) % len(self.faces[0])
                blocks[block * 16 + course] = tone
            if tone < 0:
                return self.deep
            level = dark + (2 if since < self.shade // 2 else 1 if since < self.shade else 0)
            level = min(level, len(self.faces) - 1)
            if d == height - 1 or at % size == 0:
                return self.joints[level]
            if d == 0 and not hidden:
                return self.lights[level]
            return self.faces[level][tone]
        return self.deep

    # -- what sticks out of a shaft --

    def _thing(self, kind: str, x: int, way: int) -> None:
        """What a pit names in its shaft (`shaft`), on its far wall at column x, leaning `way` (1 right,
        -1 left): nothing where no floor lies over it (`SWEPT`)."""
        k = x - self.x0
        y = next((y for y in range(self.y0, self.y1) if self.base[(y - self.y0) * self.bw + k]), None)
        if y is None or self._floor_at(x, y - SWEPT) < 0:
            return
        key = self.hash(self.seed, x, y, THING)
        {"beam": self._beam, "stair": self._stair, "roots": self._roots, "pillar": self._pillar}[kind](x, y, way, key)

    def _paint(self, x: int, y: int, rgb: Colour, dark: int) -> None:
        """A pixel in the shaft, `dark` per cent gone into the dark."""
        if self._is_open(x, y):
            self._put(self.under, y * self.w + x, _mix(rgb, self.deep, min(100, dark)))

    def _beam(self, x: int, y: int, way: int, key: int) -> None:
        """A floor beam of the storey, its end in the wall, broken off over the drop."""
        light, base, dark = self.stuff["wood"]
        y += 17
        for j in range(-2, 9):
            for i in range(-3, 2):
                self._paint(x + i * way, y + j, self.deep, 0)
        length = 24 + self.hash(key, 1) % 12
        for j in range(9):
            for i in range(length - self.hash(key, 2, j // 2) % 7):
                rgb = light if j == 0 else dark if j == 6 or self.hash(key, i // 5, j) % 6 == 0 else base if j < 6 else self.deep
                self._paint(x + i * way, y + i * 2 // 5 + j, rgb, 8 + i // 2)

    def _stair(self, x: int, y: int, way: int, key: int) -> None:
        """A stair's stump along the wall: a few steps down, the last one broken."""
        light, base, dark = self.stuff["stone"]
        steps = 4 + self.hash(key, 1) % 2
        for s in range(steps):
            wide = 10 if s < steps - 1 else 5
            for i in range(wide):
                deep = 9 if s < steps - 1 else 5 + self.hash(key, 2, i // 2) % 4
                for j in range(deep + 3):
                    rgb = light if j == 0 else base if j < 3 else dark if j < deep else self.deep
                    self._paint(x + (s * 10 + i) * way, y + 13 + s * 6 + j, rgb, 10 + s * 13)

    def _roots(self, x: int, y: int, way: int, key: int) -> None:
        """Roots hanging in from under the slab, thinning as they go down."""
        light, dark = self.stuff["root"]
        count = 4 + self.hash(key, 1) % 3
        for r in range(count):
            at = x + (r * 34 // count - 16 + self.hash(key, 2, r) % 5) * way
            length = 14 + self.hash(key, 3, r) % 26
            for i in range(length):
                if i % 3 == 2:
                    at += self.hash(key, 4, r, i) % 3 - 1
                for j in range(2 if i * 2 < length else 1):
                    self._paint(at + j, y + 5 + i, light if j == 0 else dark, i * 2)

    def _pillar(self, x: int, y: int, way: int, key: int) -> None:
        """A broken pillar's end standing up out of the dark, its shaft fluted."""
        light, base, dark = self.stuff["stone"]
        for i in range(16):
            gone = self.hash(key, 1, i // 3) % 7 + (i if way < 0 else 15 - i) // 3
            for j in range(gone, 46):
                rgb = light if j < gone + 2 else dark if i % 5 == 0 or i > 12 else base
                self._paint(x - 8 + i, y + 24 + j, rgb, 12 + (j - gone) * 2)

    def _below(self, cells: list[tuple[int, int]]) -> None:
        """Far down: a pool of cold light, and stumps and fallen stones of the storey below in it."""
        left, right = min(c for c, _ in cells) * SIDE, (max(c for c, _ in cells) + 1) * SIDE
        top, bottom = min(r for _, r in cells) * SIDE, (max(r for _, r in cells) + 1) * SIDE
        # Its middle: right of the pit's and below it, where the far wall is long gone into the dark.
        cx, cy = (left + right) // 2 + (right - left) // 16, top + (bottom - top) * 74 // 100
        rx, ry = max(8, (right - left) * 34 // 100), max(5, (bottom - top) * 17 // 100)
        for y in range(cy - ry, cy + ry + 1):
            for x in range(cx - rx, cx + rx + 1):
                far = ((x - cx) * (x - cx) * 100) // (rx * rx) + ((y - cy) * (y - cy) * 100) // (ry * ry)
                far += self.hash(x // 4, y // 2, self.seed, BELOW) % 24
                k = 2 if far < 34 else 1 if far < 68 else 0 if far < 104 else -1
                # What it falls on: the storey's own flagstones, their joints a step darker.
                u, v = x - cx + rx, y - cy + ry
                if v % 7 == 0 or (u + v // 7 * 9 + v) % 19 == 0:
                    k -= 1
                if k >= 0:
                    self._deepen(x, y, self.glows[k])
        for i in range(2 + (right - left) // 40):
            key = self.hash(self.seed, left, top, BELOW + i)
            x = cx - rx * 3 // 4 + self.hash(key, 1) % max(1, rx * 3 // 2)
            y = cy - ry // 2 + self.hash(key, 2) % max(1, ry)
            sw, tall = 5 + self.hash(key, 3) % 8, 2 + self.hash(key, 4) % 5
            for yy in range(y - 2, y + tall):
                for xx in range(x, x + sw):
                    self._deepen(xx, yy, self.rubble[0] if yy < y else self.rubble[1])

    def _deepen(self, x: int, y: int, rgb: Colour) -> None:
        """A pixel of what lies far down, where the shaft is dark there."""
        if not self._is_open(x, y):
            return
        p = y * self.w + x
        if tuple(self.under[p * 4:p * 4 + 3]) in (self.deep, *self.glows):
            self._put(self.under, p, rgb)

    def _coarse(self, x0: int, y0: int, x1: int, y1: int) -> None:
        """The 1x floor as the 2x one is in a box of art pixels: each world pixel its upper left one."""
        wide = self.w // DETAIL
        for y in range(max(0, y0) // DETAIL, min(self.h, y1 + 1) // DETAIL):
            for x in range(max(0, x0) // DETAIL, min(self.w, x1 + 1) // DETAIL):
                p, q = (y * wide + x) * 4, (y * DETAIL * self.w + x * DETAIL) * 4
                self.floor[p:p + 4] = self.fine[q:q + 4]


def _mix(a: Colour, b: Colour, percent: int) -> Colour:
    """`a` taken `percent` per cent of the way to `b`, in whole numbers (halves up)."""
    return ((a[0] * (100 - percent) + b[0] * percent + 50) // 100, (a[1] * (100 - percent) + b[1] * percent + 50) // 100,
            (a[2] * (100 - percent) + b[2] * percent + 50) // 100)


def cells_of(pit: bytearray, w: int, h: int) -> list[tuple[int, int]]:
    """The hole cells (column, row) of a ground's pits: those whose middle pixel is a pit's (`pit`: 1
    where one is; ground_shape.Drawing._grid_rects)."""
    half = CELL // 2
    return [(c, r) for r in range(h // CELL) for c in range(w // CELL) if pit[(r * CELL + half) * w + c * CELL + half]]
