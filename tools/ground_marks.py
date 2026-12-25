"""What time and hands left on a room's floor (content/grounds/README.md, "marks"): worn paths, stains,
sunk, lifted and missing flagstones, inlaid patterns, roots. Used by tools/ground_shape.py once the
ground itself is drawn and before its pits: a pass of its own, so the ground's own drawing (and its
native twin) knows nothing of it; its game twin is gameplay/feel/ground/ground_marks.gd, line by line,
the same bytes.

A room's shape file names each mark (`marks`), in world pixels; what they look like is the floor
material's `marks`. Everything is worked out in whole art pixels (2 a world pixel) and hashes of whole
numbers, and only tints what lies there (`_tint`), so the flagstones' joints show through and a mark
stays quieter than anything in the fight. A joint is known by its dark (`_dark`), which is also how a
flagstone is found: it is filled out from a point to the joints round it.

Python 3.10 and the standard library only (tools/README.md); the same inputs give the same pixels.
"""

from __future__ import annotations

from typing import Callable

Colour = tuple[int, int, int]

DETAIL = 2
# A path's blocks and a stain's, in art pixels.
STEP, DAB = 4, 2
# The furthest a flagstone reaches from its point: further, and the fill ran out through a joint hidden
# under dust.
SLAB_REACH = 90
# Where a flagstone is looked for, off its point, in turn: a mirrored room's own flagstones lie elsewhere,
# so its point may be on a joint.
TRIES = ((0, 0), (20, 0), (0, 20), (-20, 0), (0, -20), (32, 32), (-32, 32), (32, -32), (-32, -32), (60, 0), (0, 60), (-60, 0), (0, -60))
# An inlay's pieces: lost, or worn, one by one.
PIECE = (12, 8)
# What each hash is drawn for (its last number), so no two choices follow each other.
SLAB, INLAY, ROOT = range(9203, 9206)


class Marks:
    """The marks of one ground, drawn on its floor (2x, and the 1x one after it)."""

    def __init__(self, w: int, h: int, floor: bytearray, fine: bytearray, seed: int, spec: dict,
                 colour: Callable[[str], Colour], hash32: Callable[..., int]) -> None:
        self.w, self.h = w * DETAIL, h * DETAIL
        self.floor, self.fine = floor, fine
        self.seed = seed
        self.hash = hash32
        self.colours = {name: [colour(c) for c in found] for name, found in spec.items()}
        # A pixel darker than this is a joint's (its green, times eight; the void's is none).
        self.dark = self.colours["stone"][0][1] * 7
        self.tints: dict[tuple[Colour, Colour, int], Colour] = {}

    def draw(self, marks: list[dict]) -> None:
        for index, mark in enumerate(marks):
            key = self.hash(self.seed, index, SLAB)
            points = [(int(x) * DETAIL, int(y) * DETAIL) for x, y in mark["at"]]
            kind = mark["kind"]
            if kind == "path":
                self._path(points, int(mark["width"]) * DETAIL // 2, key)
            elif kind == "stain":
                self._stain(points[0], int(mark["radii"][0]) * DETAIL, int(mark["radii"][1]) * DETAIL, self.colours[mark["of"]][0], key)
            elif kind in ("sunk", "lifted", "gone"):
                for x, y in points:
                    any(self._slab((x + dx, y + dy), kind) for dx, dy in TRIES)
            elif kind == "inlay":
                self._inlay(points[0], int(mark["radius"]) * DETAIL, mark["pattern"], key)
            elif kind == "roots":
                self._roots(points[0], points[1], key)
            else:
                raise ValueError(f"unknown mark {kind!r}")

    # -- what they are drawn with --

    def _noise(self, x: int, y: int, cell: int, key: int) -> int:
        """Smooth noise, 0 to 255, its hills `cell` pixels apart."""
        ix, iy, fx, fy = x // cell, y // cell, x % cell, y % cell
        top = self.hash(ix, iy, key) % 256 * (cell - fx) + self.hash(ix + 1, iy, key) % 256 * fx
        foot = self.hash(ix, iy + 1, key) % 256 * (cell - fx) + self.hash(ix + 1, iy + 1, key) % 256 * fx
        return (top * (cell - fy) + foot * fy) // (cell * cell)

    def _tint(self, x: int, y: int, to: Colour, percent: int) -> None:
        """The floor's pixel taken `percent` per cent of the way to `to`; none where there is no floor."""
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        p = (y * self.w + x) * 4
        if not self.fine[p + 3]:
            return
        now = (self.fine[p], self.fine[p + 1], self.fine[p + 2])
        found = self.tints.get((now, to, percent))
        if found is None:
            found = tuple((now[i] * (100 - percent) + to[i] * percent + 50) // 100 for i in range(3))
            self.tints[(now, to, percent)] = found
        self.fine[p:p + 3] = bytes(found)
        # The 1x floor's pixel is the upper left one of its four.
        if x % DETAIL == 0 and y % DETAIL == 0:
            q = (y // DETAIL * (self.w // DETAIL) + x // DETAIL) * 4
            self.floor[q:q + 3] = bytes(found)

    def _is_stone(self, x: int, y: int) -> bool:
        """Whether the floor's pixel is a flagstone's own, not a joint's and not the void's."""
        if not (0 <= x < self.w and 0 <= y < self.h):
            return False
        return self.fine[(y * self.w + x) * 4 + 1] * 8 >= self.dark

    # -- the marks --

    def _path(self, points: list[tuple[int, int]], half: int, key: int) -> None:
        """Where feet went for an age: the stones a little paler, the joints between them filled with
        dust, most along the middle, its sides ragged."""
        blocks: dict[tuple[int, int], int] = {}
        reach = half * 13 // 10
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            # Along the way it mostly runs, block by block, and across it as far as it may reach.
            flat = abs(bx - ax) >= abs(by - ay)
            a, b, c, e = (ax, bx, ay, by) if flat else (ay, by, ax, bx)
            n = max(1, abs(b - a))
            # How much nearer the path is than it is straight across, squared, in 256ths; and across, its reach.
            near = n * n * 256 // (n * n + (e - c) * (e - c))
            aside = reach + reach * (e - c) * (e - c) // (2 * n * n) + STEP
            limits = (self.w, self.h) if flat else (self.h, self.w)
            for main in range(max(0, min(a, b) - reach) // STEP, min(limits[0], max(a, b) + reach) // STEP):
                along = (main * STEP + 2 - a) * (1 if b >= a else -1)
                on = max(0, min(n, along))
                middle = (c * (n - on) + e * on) // n
                past = (along - on) * (along - on)
                # How wide it is worn here, on its one side and the other: its sides wander on their own.
                widths = [half * (35 + self._noise(main * STEP, side, 44, key) * 70 // 255 + self._noise(main * STEP, side, 10, key) * 25 // 255) // 100
                          for side in (0, 440)]
                for cross in range(max(0, middle - aside) // STEP, min(limits[1], middle + aside) // STEP):
                    off = cross * STEP + 2 - middle
                    far = off * off * near // 256 + past
                    if far >= reach * reach:
                        continue
                    col, row = (main, cross) if flat else (cross, main)
                    wide = widths[off < 0]
                    worn = 3 if far * 25 < wide * wide * 9 else 2 if far * 25 < wide * wide * 16 else 1 if far < wide * wide else 0
                    if worn > blocks.get((col, row), 0):
                        blocks[(col, row)] = worn
        worn_to, dust = self.colours["worn"]
        for (col, row), worn in blocks.items():
            for y in range(row * STEP, row * STEP + STEP):
                for x in range(col * STEP, col * STEP + STEP):
                    if self._is_stone(x, y):
                        self._tint(x, y, worn_to, worn * 13)
                    else:
                        self._tint(x, y, dust, worn * 26)

    def _stain(self, at: tuple[int, int], rx: int, ry: int, to: Colour, key: int) -> None:
        """Something that soaked in and dried: darkest along its ragged rim."""
        cx, cy = at
        for y in range(max(0, cy - ry * 5 // 4) // DAB * DAB, min(self.h, cy + ry * 5 // 4), DAB):
            down = (y - cy) * (y - cy) * 100 // (ry * ry)
            for x in range(max(0, cx - rx * 5 // 4) // DAB * DAB, min(self.w, cx + rx * 5 // 4), DAB):
                far = (x - cx) * (x - cx) * 100 // (rx * rx) + down
                if far > 156:
                    continue
                far += self._noise(x, y, 34, key) * 170 // 255
                if far >= 156:
                    continue
                percent = 58 if far >= 142 else 46 if far < 80 else 34
                for j in range(DAB):
                    for i in range(DAB):
                        self._tint(x + i, y + j, to, percent)

    def _slab(self, at: tuple[int, int], kind: str) -> bool:
        """The flagstone at a point (false, and nothing drawn, where there is none to find), sunk (darker, its upper left in shade), lifted (paler, its foot in
        shade) or gone (earth and crumbs in its bed). The light comes from the upper left."""
        if not self._is_stone(*at):
            return False
        # Filled row by row from the point: each run of the stone, then the runs that touch it.
        inside: set[tuple[int, int]] = set()
        runs = []
        left = [at]
        while left:
            x, y = left.pop()
            if (x, y) in inside:
                continue
            first = last = x
            while self._is_stone(first - 1, y):
                first -= 1
            while self._is_stone(last + 1, y):
                last += 1
            if at[0] - first > SLAB_REACH or last - at[0] > SLAB_REACH or abs(y - at[1]) > SLAB_REACH:
                return False
            inside.update((i, y) for i in range(first, last + 1))
            runs.append((first, last, y))
            for row in (y - 1, y + 1):
                for i in range(first, last + 1):
                    if self._is_stone(i, row) and (i, row) not in inside and (i == first or not self._is_stone(i - 1, row)):
                        left.append((i, row))
        light, dark = self.colours["edge"]
        earth = self.colours["earth"]
        rim = 6 if kind == "gone" else 3
        for first, last, y in runs:
            for x in range(first, last + 1):
                upper = (x, y - rim) not in inside or x - rim < first
                lower = (x, y + 2) not in inside or x + 2 > last
                if kind == "lifted":
                    self._tint(x, y, light, 55 if upper and not lower else 26)
                    if lower:
                        self._tint(x, y, dark, 60)
                    continue
                if kind == "gone":
                    roll = self.hash(x // 3, y // 2, self.seed, SLAB)
                    self._tint(x, y, earth[roll % (len(earth) - 1)], 78)
                    if roll // 64 % 23 == 0:
                        self._tint(x, y, earth[-1], 70)
                else:
                    self._tint(x, y, dark, 36)
                if upper:
                    self._tint(x, y, dark, 60)
                elif lower:
                    self._tint(x, y, light, 55)
        return True

    def _inlay(self, at: tuple[int, int], r: int, pattern: str, key: int) -> None:
        """A pattern let into the floor round a point, `r` pixels out: two stones and the groove round
        them, pieces of it lost and all of it worn, the flagstones' joints running through it."""
        cx, cy = at
        stones = self.colours["inlay"]
        pieces: dict[tuple[int, int], int] = {}
        for y in range(max(0, cy - r) // DETAIL * DETAIL, min(self.h, cy + r + 1), DETAIL):
            for x in range(max(0, cx - r) // DETAIL * DETAIL, min(self.w, cx + r + 1), DETAIL):
                what = _pattern(pattern, x - cx, y - cy, r)
                if what == 0:
                    continue
                piece = (x // PIECE[0], y // PIECE[1])
                if piece not in pieces:
                    lost = self.hash(*piece, key, INLAY) % 100 < 14
                    pieces[piece] = 0 if lost else 50 if self._noise(x, y, 40, key) > 150 else 78
                if pieces[piece] == 0:
                    continue
                for j in range(DETAIL):
                    for i in range(DETAIL):
                        if self._is_stone(x + i, y + j):
                            self._tint(x + i, y + j, stones[what - 1], pieces[piece])

    def _roots(self, at: tuple[int, int], to: tuple[int, int], key: int) -> None:
        """A root come in over the floor from `at` toward `to`, thinning, with finer ones off it."""
        (ax, ay), (bx, by) = at, to
        flat = abs(bx - ax) >= abs(by - ay)
        n = max(1, abs(bx - ax), abs(by - ay))
        for i in range(n):
            wander = self._noise(i, 0, 24, key) * 28 // 255 - 14
            x, y = (ax * (n - i) + bx * i) // n, (ay * (n - i) + by * i) // n
            if flat:
                y += wander
            else:
                x += wander
            if i % 26 == 13:
                twig = self.hash(key, i, ROOT)
                side = 1 if twig % 2 else -1
                on = (1 if bx >= ax else -1) if flat else (1 if by >= ay else -1)
                for j in range(14 + twig // 8 % 34):
                    off = side * (j * 7 // 10 + self._noise(j, i, 9, key) * 6 // 255)
                    self._root(x + (j * on if flat else off), y + (off if flat else j * on), 2 if j < 9 else 1, flat)
            self._root(x, y, 1 + (n - i) * 5 // n, flat)

    def _root(self, x: int, y: int, thick: int, flat: bool) -> None:
        """A slice of a root across the way it runs: its lit side, its bark, and its shade beside it."""
        bark = self.colours["root"]
        for k in range(thick + 2):
            to, percent = (bark[0], 80) if k == 0 and thick > 1 else (bark[1], 80) if k < thick else (self.colours["edge"][1], 25)
            self._tint(x if flat else x + k, y + k if flat else y, to, percent)


def _pattern(name: str, dx: int, dy: int, r: int) -> int:
    """What an inlay is at (dx, dy) from its middle: 0 the floor, 1 dark stone, 2 pale stone, 3 the
    groove round them. Every outline but the moon's is the same in all eight ways round."""
    ax, ay = abs(dx), abs(dy)
    along_x = ax >= ay
    if not along_x:
        ax, ay = ay, ax
    d2 = ax * ax + ay * ay
    if name == "squares":
        if ax > r - 8:
            return 2 if ax < r - 2 else 3
        if r - 12 < ax + ay < r - 2:
            return 1
        if ax < r * 34 // 100:
            return 3 if ax > r * 34 // 100 - 3 else 1 + ((dx + 1200) // 14 + (dy + 1200) // 14) % 2
        return 0
    if d2 > r * r:
        return 0
    if d2 >= (r - 7) * (r - 7):
        return 2
    if d2 >= (r - 10) * (r - 10):
        return 3
    n = r - 14
    if d2 > n * n:
        return 0
    if name == "star":
        if ay * 100 < (n - ax) * 24:
            return 1 + int((dx * dy > 0) == along_x)
        along, across = (ax + ay) * 71 // 100, (ax - ay) * 71 // 100
        if across * 100 < (n * 68 // 100 - along) * 30:
            return 1 + int(along_x)
        return 3 if (n * 46 // 100) ** 2 < d2 < (n * 46 // 100 + 3) ** 2 else 0
    if name == "moon":
        if d2 < (n * 84 // 100) ** 2 and (dx - n * 34 // 100) ** 2 + dy * dy > (n * 64 // 100) ** 2:
            return 2
        return 1 if abs(dx - n * 40 // 100) + abs(dy) < n * 16 // 100 else 0
    if name == "cross":
        if d2 < (n * 30 // 100) ** 2:
            return 2 if d2 < (n * 30 // 100 - 3) ** 2 else 3
        edge = 5 + ax * 26 // 100
        return 0 if ay > edge else 3 if ay > edge - 3 else 1
    if name == "sun":
        if d2 < (n * 36 // 100) ** 2:
            return 2 if d2 < (n * 36 // 100 - 3) ** 2 else 3
        if d2 < (n * 44 // 100) ** 2:
            return 0
        if ay * 100 < ax * 13 or (ax - ay) * 100 < (ax + ay) * 13:
            return 1
        return 2 if abs(ay * 1000 - ax * 414) < ax * 90 and d2 < (n * 76 // 100) ** 2 else 0
    if name == "rosette":
        c = n // 2
        one, two = (ax - c) ** 2 + ay * ay - c * c, ax * ax + (ay - c) ** 2 - c * c
        if min(abs(one), abs(two)) < c * 4:
            return 3
        return 2 if one < 0 and two < 0 else 1 if d2 < (n * 20 // 100) ** 2 else 0
    raise ValueError(f"unknown inlay pattern {name!r}")
