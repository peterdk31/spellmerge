"""A room's pits, drawn over its ground (content/edges/README.md, "shaft"). Used by
tools/ground_shape.py once the ground itself is drawn: a pass of its own, so the ground's own drawing
(and its native twin) knows nothing of it; its game twin is gameplay/feel/ground/ground_pits.gd, line
by line, the same bytes.

A pit is a place where the floor has fallen in. It is drawn from its **hole cells** (the 8 px cells a
body falls through), not from the shape's oval, so the edge one sees is the edge one falls from, to a
few pixels: a stone of the lip ends within `JUTS` art pixels of its cells' sides, and the opening's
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

    def draw(self, pit: bytearray) -> None:
        """Every pit of the ground (`pit`: 1 at each world pixel of the shape's ovals)."""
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
        """Floor laid where the shape's ovals run past the hole cells: a body stands there."""
        wide = self.w // DETAIL
        at = pit.find(1)
        while at >= 0:
            x, y = at % wide, at // wide
            if (x // CELL, y // CELL) not in held:
                for p in (y * DETAIL * self.w + x * DETAIL, (y * DETAIL + 1) * self.w + x * DETAIL):
                    for q in (p, p + 1):
                        self._put(self.fine, q, self.tones[0])
                        self.under[q * 4:q * 4 + 4] = b"\0\0\0\0"
                self._put(self.floor, at, self.tones[0])
            at = pit.find(1, at + 1)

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
        for stone in stones:
            self._jut(stone)
        self._cut_corners(held)
        self._clear(held)
        for stone in stones:
            self._draw_stone(stone)
        self._loose(stones)
        self._bevel()
        self._shaft(self._levels(cells))
        self._below(cells)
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
            kind = 2 if roll < self.gone else 1 if roll < self.gone + self.sinks else 0
            found.append(Stone(way, a, a + size, edge, self.hash(key, JUT) % (2 * JUTS + 1) - JUTS, depth, key, kind, first, end))
            a += size

    def _jut(self, stone: Stone) -> None:
        """The opening as `stone` leaves it: broken back, or jutting over, by `JUTS` art pixels at most;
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
        if stone.kind == 2:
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
        """The slab's cut face and the far wall under every edge that faces down, column by column, and
        the dark below them."""
        tops = [-1] * self.bw
        blocks: dict[int, int] = {}
        for y in range(self.y0, self.y1):
            row = (y - self.y0) * self.bw - self.x0
            since = 0
            before = -1
            for x in range(self.x0, self.x1):
                k = x - self.x0
                if not self.open[row + x]:
                    tops[k] = -1
                    since = 0
                    before = -1
                    continue
                if tops[k] < 0:
                    tops[k] = y
                d = y - tops[k]
                rgb = self._wall(x, d, since, levels, blocks)
                if before >= 0 and abs(before - tops[k]) > 2 and rgb != self.deep:
                    rgb = self.joints[1]
                self._put(self.under, y * self.w + x, rgb)
                before = tops[k]
                since += 1

    def _wall(self, x: int, d: int, since: int, levels: list[int], blocks: dict[int, int]) -> Colour:
        """The shaft's pixel `d` below its edge at column x, `since` pixels from the shadowed west side;
        `blocks`, each block's tone (-1: it is missing), as they are worked out."""
        if d < len(self.cut):
            # The slab's cut face, broken here and there along it.
            if 0 < d < len(self.cut) - 2 and self.hash(self.seed, x // 11, BLOCK) % 11 == x % 11:
                return self.joints[0]
            return self.cut[d]
        d -= len(self.cut)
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
            if d == 0:
                return self.lights[level]
            return self.faces[level][tone]
        return self.deep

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
