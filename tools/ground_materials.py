"""Ground materials, drawn per pixel (content/grounds/README.md; docs/milestones/crypt-rework.md,
"Built for every room"). Used by tools/ground_shape.py, which works out where each material lies;
this only says what colour a pixel of a material is.

A material (`content/grounds/<id>/ground.json`) is a `base` colour and, each optional:

- `patches`: soft patches of another colour where smooth noise is above a level;
- `speckle`: flecks, `[colour, share]` pairs;
- `slabs`: irregular flagstones from a seeded cell pattern (never a tile, so no grid shows): their
  `size` in pixels, how far each slab's middle strays (`jitter`, 0 to 1), how much flatter than wide
  they are (`squash`), a second colour each slab's tone leans toward by chance (`tone`, `vary`), the
  joints' colour and width (`joint`, `joint_width`), and a lit upper edge (`light`, `light_width`);
- `toward_edge`: a colour mixed in by noise, more of it the nearer the floor's edge (dust and grit at
  a wall's foot: a material, not a shadow), within `reach` pixels, at most `most` of a pixel's share;
- `fine`: what only the finer art shows (never drawn at 1x): `grains`, `[top, under, share]`
  triples, a fleck of `top` with a fleck of `under` right below it (a blade, a grain lit from above)
  on `share` of the pixels;
- `strokes`: faint broken arcs round the area's middle in a colour (a broom's sweeping): rings
  `spacing` pixels apart, wavering, `share` of each ring drawn in long pieces, from `inner` pixels
  out.

**At a finer detail** (`detail` art pixels a world pixel, ArtDetail; 2 for the 64x64 art, the owner's
decision of 2026-11-21): every length above is the same in the world, the same slabs, patches and
grit in the same places, drawn with more pixels and with what only finer pixels can show: a slab's
joint a thin dark line with a shaded lower lip under it (`shade`, the slab's tone toward the joint)
and its lit upper lip a broken line, worn by noise; a few pits worn into each slab; flecks a quarter
the size, half as many to a pixel (so the floor stays as quiet). One detail is the 1x ground.

Python 3.10 and the standard library only (tools/README.md); the same inputs give the same pixels.
"""

from __future__ import annotations

import math
from typing import Callable, Sequence

# The colour helpers and the noise are the generator's (one definition of each).
Colour = tuple[int, int, int]
# A hash over this is its `unit`.
WHOLE = 4294967296.0


class Material:
    """One ground material ready to draw: its colours looked up once, its patches' noise worked out
    on a coarse grid over the room (cheap) and read back."""

    # The patches' noise is worked out every this many pixels and read back between.
    STEP = 4

    def __init__(self, spec: dict, index: int, room_seed: int, size: tuple[int, int], centre: tuple[float, float],
                 colour: Callable[[str], Colour], tools: "Noise", detail: int = 1) -> None:
        self.spec = spec
        self.noise = tools
        self.detail = detail
        d = float(detail)
        self.base = colour(spec["base"])
        w, h = size
        self.width = w
        self.cols = w // self.STEP + 2
        rows = h // self.STEP + 2
        patches = spec.get("patches")
        self.patch_map: list[float] | None = None
        self.patch_colour: Colour | None = None
        self.patch_above = 2.0
        if patches is not None:
            seed = room_seed * 13 + index * 101 + int(patches.get("seed", 0))
            scales = [float(s) * d for s in patches["scales"]]
            self.patch_map = [tools.fbm2(cx * self.STEP, cy * self.STEP, scales, seed) for cy in range(rows) for cx in range(self.cols)]
            self.patch_colour = colour(patches["colour"])
            self.patch_above = float(patches.get("above", 0.5))
        self.speckles = [(colour(c), float(share) / d) for c, share in spec.get("speckle", [])]
        fine = spec.get("fine", {}) if detail > 1 else {}
        self.grains = [(colour(top), colour(under), float(share)) for top, under, share in fine.get("grains", [])]
        self.seed = room_seed * 7 + index * 31
        slabs = spec.get("slabs")
        self.slabs = slabs
        self._slabs_near: dict[tuple[int, int], list[tuple[float, float, Colour]]] = {}
        if slabs is not None:
            self.slab_size = float(slabs["size"]) * d
            self.slab_jitter = float(slabs.get("jitter", 0.8))
            self.slab_squash = float(slabs.get("squash", 1.0))
            self.slab_tone = colour(slabs["tone"]) if "tone" in slabs else self.base
            self.slab_vary = float(slabs.get("vary", 0.0))
            self.joint = colour(slabs["joint"])
            self.joint_width = float(slabs.get("joint_width", 1.2)) * d
            self.light = colour(slabs["light"]) if "light" in slabs else None
            self.light_width = float(slabs.get("light_width", 1.0)) * d
        edge = spec.get("toward_edge")
        self.edge = edge
        if edge is not None:
            self.edge_colour = colour(edge["colour"])
            self.edge_reach = float(edge["reach"]) * d
            self.edge_most = float(edge.get("most", 0.6))
            self.edge_scales = [float(s) * d for s in edge.get("scales", [10.0, 4.0])]
        strokes = spec.get("strokes")
        self.strokes = strokes
        if strokes is not None:
            self.stroke_colour = colour(strokes["colour"])
            self.stroke_spacing = float(strokes.get("spacing", 10.0)) * d
            self.stroke_share = float(strokes.get("share", 0.4))
            self.stroke_inner = float(strokes.get("inner", 24.0)) * d
            self.centre = centre

    def needs_edge_distance(self) -> bool:
        return self.edge is not None

    def at(self, x: int, y: int, edge_distance: float = 1e9) -> Colour:
        """The colour of this material at pixel (x, y); `edge_distance` is how far the pixel is from
        the floor's edge (only `toward_edge` reads it)."""
        return self.row(y, [x], {x: edge_distance})[0]

    def row(self, y: int, xs: list[int], edge_distance: "Sequence[float] | dict[int, float] | None" = None) -> list[Colour]:
        """The colours of this material at the pixels `xs` (left to right) of row `y`; `edge_distance`
        by x: how far each is from the floor's edge (None: far). A row at a time, as what its pixels
        share is then worked out once."""
        hashes = self.noise.row_hashes(self.width, y)
        begun = [hashes[x] for x in xs]
        rgbs = self._slab_row(y, xs, begun) if self.slabs is not None else [self.base] * len(xs)
        if self.patch_map is not None:
            self._patch_row(y, xs, rgbs)
        if self.strokes is not None:
            for i, x in enumerate(xs):
                rgbs[i] = self._stroke(x, y, rgbs[i])
        hashes = self.noise.row_hashes(self.width, y - 1) if self.grains else []
        self._fleck_row(xs, rgbs, begun, [hashes[x] for x in xs] if self.grains else [])
        if self.edge is not None and edge_distance is not None:
            for i, x in enumerate(xs):
                far = edge_distance[x]
                if far >= self.edge_reach:
                    continue
                near = (1.0 - far / self.edge_reach) * 1.6
                if near - 0.25 <= 0.08:
                    continue  # (Too far for any grit, which is below 1, to show.)
                grit = self.noise.fbm2(x, y, self.edge_scales, self.seed + 77)
                share = min(self.edge_most, max(0.0, near * grit - 0.25))
                if share > 0.08:
                    rgbs[i] = _mix(rgbs[i], self.edge_colour, share)
        return rgbs

    def _patch_row(self, y: int, xs: list[int], rgbs: list[Colour]) -> None:
        """The patches over `rgbs`: where the coarse grid, read between its points, is above the level."""
        grid, cols, step, above = self.patch_map, self.cols, self.STEP, self.patch_above
        fy = y / step
        top = int(fy) * cols
        cell = -1
        whole: bool | None = None
        for i, x in enumerate(xs):
            if x // step != cell:
                cell = x // step
                corners = (grid[top + cell], grid[top + cell + 1], grid[top + cols + cell], grid[top + cols + cell + 1])
                # A square of the grid with every corner well on one side of the level is all on it.
                whole = True if min(corners) > above + 1e-9 else False if max(corners) < above - 1e-9 else None
            if whole or (whole is None and _bilinear(grid, cols, x / step, fy) > above):
                rgbs[i] = self.patch_colour

    def _fleck_row(self, xs: list[int], rgbs: list[Colour], begun: list[int], above: list[int]) -> None:
        """The grains and then the speckles over `rgbs` (`begun`, `above`: the hashes begun of the pixels
        `xs` and of those right above them)."""
        for k, (top, under, share) in enumerate(self.grains):
            level = share * WHOLE
            for i, (here, over) in enumerate(zip(self._rolls(begun, self.seed, 4061 + k), self._rolls(above, self.seed, 4061 + k))):
                if here < level:
                    rgbs[i] = top
                elif over < level:
                    rgbs[i] = under
        if not self.speckles:
            return
        # A hair over every share together: the few under it are told apart one by one.
        most = (sum(share for _, share in self.speckles) + 1e-9) * WHOLE
        for i, h in enumerate(self._rolls(begun, 4041)):
            if h >= most:
                continue
            roll = h / WHOLE
            for speck, share in self.speckles:
                if roll < share:
                    rgbs[i] = speck
                    break
                roll -= share

    def _rolls(self, begun: list[int], *values: int) -> list[int]:
        """The hash of each pixel of `begun` and `values`: over WHOLE, its `unit`."""
        for value in values:
            begun = self.noise.hashes_on(begun, value)
        return self.noise.hashes_end(begun)

    def _slabs_round(self, cx0: int, cy0: int) -> list[tuple[float, float, Colour]]:
        """The nine slabs round cell (cx0, cy0), row by row: where each one's middle lies, jittered,
        and its tone (remembered: every pixel of the cell asks for the same nine)."""
        found = self._slabs_near.get((cx0, cy0))
        if found is None:
            s, sq = self.slab_size, self.slab_squash
            found = []
            for cy in range(cy0 - 1, cy0 + 2):
                # Every other row is offset half a slab, so the joints never line up into a grid.
                shift = 0.5 if cy % 2 else 0.0
                for cx in range(cx0 - 1, cx0 + 2):
                    px = (cx + shift + 0.5 + (self.noise.unit(self.seed, cx, cy, 1) - 0.5) * self.slab_jitter) * s
                    py = (cy + 0.5 + (self.noise.unit(self.seed, cx, cy, 2) - 0.5) * self.slab_jitter) * s * sq
                    tone = _mix(self.base, self.slab_tone, self.noise.unit(self.seed, cx, cy, 3) * self.slab_vary)
                    found.append((px, py, tone))
            self._slabs_near[(cx0, cy0)] = found
        return found

    def _slab_row(self, y: int, xs: list[int], begun: list[int]) -> list[Colour]:
        """The flagstone each pixel of `xs` in row `y` lies in (the nearest of the jittered cell middles
        round it), its tone, and whether the pixel is on its joint or its lit upper edge."""
        s, sq = self.slab_size, self.slab_squash
        fine = self.detail > 1
        # Further from a joint than this a slab is its plain tone (finer, but for its pits).
        lip = self.joint_width + (0.0 if self.light is None else self.light_width * (0.5 if fine else 1.0))
        pits = self._rolls(begun, self.seed, 4049) if fine else []
        pitted = 0.004 * WHOLE
        cy0 = math.floor((y + 0.5) / (s * sq))
        out: list[Colour] = []
        i, count = 0, len(xs)
        while i < count:
            # The pixels in one cell across share the nine slabs round it, and how far down each lies.
            cx0 = math.floor((xs[i] + 0.5) / s)
            j = i + 1
            while j < count and math.floor((xs[j] + 0.5) / s) == cx0:
                j += 1
            near = self._slabs_in_reach(y, xs[i] + 0.5, xs[j - 1] + 0.5, self._slabs_round(cx0, cy0))
            for k in range(i, j):
                at = xs[k] + 0.5
                best = second = 1e18
                for one in near:
                    d = at - one[0]
                    d = d * d + one[1]
                    if d < best:
                        second = best
                        best = d
                        mine = one
                    elif d < second:
                        second = d
                edge = math.sqrt(second) - math.sqrt(best)
                if edge >= lip:
                    out.append(_mix(mine[2], self.joint, 0.35) if fine and pits[k] < pitted else mine[2])
                elif fine:
                    out.append(self._fine_slab(xs[k], y, edge, mine[2], mine[3]))
                elif edge < self.joint_width:
                    out.append(self.joint)
                else:
                    # The upper edge of a slab (its middle lies below the pixel) catches the light.
                    out.append(self.light if mine[3] < 0.0 else mine[2])
            i = j
        return out

    def _slabs_in_reach(self, y: int, left: float, right: float, slabs: list[tuple[float, float, Colour]]) -> list[tuple[float, float, Colour, float]]:
        """Those of `slabs` that are one of the two nearest to some point of row `y` between `left` and
        `right`, in their order: where each one's middle lies across, how far down it is squared, its
        tone, and how far down."""
        found: list[tuple[float, float, Colour, float]] = []
        least: list[float] = []
        most: list[float] = []
        for px, py, tone in slabs:
            dy = (y + 0.5 - py) / self.slab_squash
            found.append((px, dy * dy, tone, dy))
            a, b = abs(left - px), abs(right - px)
            close = 0.0 if left <= px <= right else min(a, b)
            least.append(close * close + dy * dy)
            most.append(max(a, b) ** 2 + dy * dy)
        # Two slabs are never further than this, all along, so one that is always further is neither.
        bound = sorted(most)[1] + 1e-6
        return [one for one, low in zip(found, least) if low <= bound]

    def _fine_slab(self, x: int, y: int, edge: float, tone: Colour, dy: float) -> Colour:
        """A slab's pixel at a finer detail: the joint's dark core (its inner half), the slab's lower
        lip in the joint's outer half shaded toward it (the light comes from the upper left), its upper
        lip lit in a thin line broken where it is worn, and a few pits worn into its face."""
        jw = self.joint_width
        if edge < jw * 0.5:
            return self.joint
        if edge < jw:
            return _mix(tone, self.joint, 0.45) if dy > 0.0 else tone
        if self.light is not None and dy < 0.0 and edge < jw + self.light_width * 0.5:
            if self.noise.fbm2(x, y, [6.0 * self.detail], self.seed + 5) > 0.38:
                return self.light
        if self.noise.unit(x, y, self.seed, 4049) < 0.004:
            return _mix(tone, self.joint, 0.35)
        return tone

    def _stroke(self, x: int, y: int, rgb: Colour) -> Colour:
        """On a stroke: a ring round the centre every `stroke_spacing` pixels, one pixel wide, its
        radius wavering slowly with the angle, broken into pieces about 40 px long of which
        `stroke_share` are drawn (each ring its own)."""
        cx, cy = self.centre
        dx, dy = x + 0.5 - cx, y + 0.5 - cy
        r = math.sqrt(dx * dx + dy * dy)
        if r < self.stroke_inner:
            return rgb
        turn = (math.atan2(dy, dx) / math.tau) % 1.0
        r += (self.noise.noise1(turn * 6.0, self.seed + 9, 6) - 0.5) * self.stroke_spacing * 0.8
        ring = math.floor(r / self.stroke_spacing + 0.5)
        if abs(r - ring * self.stroke_spacing) >= 0.5:
            return rgb
        pieces = max(3, round(math.tau * ring * self.stroke_spacing / (40.0 * self.detail)))
        if self.noise.noise1(turn * pieces, self.seed + 31 * ring, pieces) < 1.0 - self.stroke_share:
            return rgb
        return _mix(rgb, self.stroke_colour, 0.5)


class Noise:
    """The generator's hashes and noise, handed in so this module keeps one definition of them."""

    def __init__(self, unit: Callable[..., float], noise1: Callable[..., float], fbm2: Callable[..., float],
                 row_hashes: Callable[[int, int], list[int]], hashes_on: Callable[[list[int], int], list[int]],
                 hashes_end: Callable[[list[int]], list[int]]) -> None:
        self.unit = unit
        self.noise1 = noise1
        self.fbm2 = fbm2
        self.row_hashes = row_hashes
        self.hashes_on = hashes_on
        self.hashes_end = hashes_end


def _mix(a: Colour, b: Colour, t: float) -> Colour:
    return (round(a[0] + (b[0] - a[0]) * t), round(a[1] + (b[1] - a[1]) * t), round(a[2] + (b[2] - a[2]) * t))


def _bilinear(grid: list[float], cols: int, fx: float, fy: float) -> float:
    ix, iy = int(fx), int(fy)
    tx, ty = fx - ix, fy - iy
    i = iy * cols + ix
    return (grid[i] * (1.0 - tx) + grid[i + 1] * tx) * (1.0 - ty) + (grid[i + cols] * (1.0 - tx) + grid[i + cols + 1] * tx) * ty
