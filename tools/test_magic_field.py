"""Tests of tools/magic_field.py, the magic field of the hub's ground (docs/milestones/hub-awakening.md,
"The magic field: motes and the places' runes"; hub awakening HA4).

The hub's field as drawn from its shape (and so as committed: tools/test_ground_shape.py holds every
room's files to what is drawn): written the same each time; about 31,000 motes, on the free floor
only, none touching another or a rune; about 500 runes in a ring round each place, painted into
the floor at their dim colour (a step under the family's shadow) exactly where the mask says; each rune pixel's offset leads to its
anchor; every mask pixel's kind, family and phase in range; each rune and mote in the family of the
coast's band in its direction; both details agree (the 1x field the 2x one thinned); each mask under
1 MB; what lies on the floor and its light are tools/ground_dressing.py's (tools/test_ground_dressing.py). On a small island: a place moved in the shape moves its rings.

    python3 -m unittest discover -s tools
"""

from __future__ import annotations

import json
import math
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import ground_shape as gs  # noqa: E402
import magic_field as mf  # noqa: E402
import side_by_side  # noqa: E402

load_tests = side_by_side.load_tests

HUB = gs.ROOT / "content/rooms/hub/hub.shape.json"

# A small island with a field: two places, for what is quick to draw again.
SMALL = {
    "size": [320, 224],
    "seed": 5,
    "edge": "magic",
    "ground": "black",
    "void": "hole",
    "outlines": [{"centre": [160, 112], "radii": [140, 90], "waves": [[3, 0.05, 1.0]], "rough": [[60, 0.05]], "seed": 3}],
    "cracks": [],
    "field": {"seed": 3, "mote_every": 6, "ring_gap": 7, "rune_every": 4.5, "rings": 4},
    "places": [{"name": "a", "at": [110, 110], "inner": 20}, {"name": "b", "at": [220, 110], "inner": 16}],
}


def _pixels(mask: bytearray, w: int) -> dict[tuple[int, int], tuple[int, int]]:
    """Every pixel of a mask that holds something: (x, y) -> (grey, alpha)."""
    return {((i // 2) % w, (i // 2) // w): (mask[i], mask[i + 1]) for i in range(0, len(mask), 2) if mask[i + 1]}


class HubFieldTest(unittest.TestCase):
    SLOW = 80

    @classmethod
    def setUpClass(cls) -> None:
        cls.shape = json.loads(HUB.read_text(encoding="utf-8"))
        cls.drawing = gs.draw(HUB)
        cls.field = mf.field_of(cls.drawing, cls.shape)
        cls.fine = _pixels(cls.field.fine_mask, cls.field.fw)
        cls.coarse = _pixels(cls.field.mask, cls.field.w)

    def test_the_same_field_each_time(self) -> None:
        again = mf.field_of(self.drawing, self.shape)
        self.assertEqual(again.fine_mask, self.field.fine_mask)
        self.assertEqual(again.mask, self.field.mask)
        self.assertEqual(again.fine_floor, self.field.fine_floor)
        self.assertEqual(again.floor, self.field.floor)

    def test_every_mask_pixel_in_range(self) -> None:
        for pixels, d in ((self.fine, 2), (self.coarse, 1)):
            for (x, y), (grey, alpha) in pixels.items():
                kind, family, spare = grey & 3, grey >> 2 & 7, grey >> 5
                self.assertIn(kind, (mf.KIND_MOTE, mf.KIND_RUNE, mf.KIND_FREE), f"{x},{y} at {d}x: a mote, a rune's stroke or free floor")
                if kind == mf.KIND_FREE:
                    self.assertEqual((family, alpha), (0, mf.FREE_ALPHA), f"{x},{y}: free floor and nothing else")
                self.assertLess(family, len(self.field.families), f"{x},{y}: a family of the coast")
                self.assertEqual(spare, 0, f"{x},{y}: the spare bits clear")
                if kind == mf.KIND_RUNE:
                    size = mf.GLYPH[d]
                    dx, dy = divmod(alpha - 1, 5)
                    self.assertTrue(0 <= dx < size and 0 <= dy < size, f"{x},{y}: its offset within its box")
        # Nothing is a pixel with no alpha: every pixel with a kind has an alpha.
        for mask in (self.field.mask, self.field.fine_mask):
            self.assertFalse(any(mask[i] and not mask[i + 1] for i in range(0, len(mask), 2)), "a kind with no alpha")

    def test_about_31000_motes_on_the_free_floor_none_touching(self) -> None:
        motes = [(x, y) for (x, y), (grey, _) in self.fine.items() if grey & 3 == mf.KIND_MOTE]
        self.assertEqual(len(motes), len(self.field.motes))
        self.assertTrue(26000 <= len(motes) <= 38000, f"about 31,000 motes: {len(motes)}")
        phases = [a for (grey, a) in self.fine.values() if grey & 3 == mf.KIND_MOTE]
        self.assertTrue(all(1 <= a <= 255 for a in phases), "phases 1 to 255")
        self.assertGreater(len(set(phases)), 200, "phases spread over the range")
        free, w = self.field.free[2], self.field.fw
        land, reach = self.drawing.fine.ground.land, mf.EDGE * 2
        for x, y in motes:
            self.assertTrue(free[y * w + x], f"mote {x},{y} on the free floor")
            # Told from the drawing itself, not from what the field was placed by: well inside the coast.
            for dx, dy in ((reach, 0), (-reach, 0), (0, reach), (0, -reach)):
                self.assertTrue(land[(y + dy) * w + x + dx], f"mote {x},{y} at the coast")
            for nx in range(x - 1, x + 2):
                for ny in range(y - 1, y + 2):
                    if (nx, ny) != (x, y) and self.fine.get((nx, ny), (mf.KIND_FREE, 0))[0] & 3 != mf.KIND_FREE:
                        self.fail(f"mote {x},{y} touches something at {nx},{ny}")
        # Never a grid: neither the columns nor the rows of the motes repeat by the cell.
        cell = int(self.shape["field"]["mote_every"])
        self.assertGreater(len({x % cell for x, _ in motes}), cell - 1)
        self.assertGreater(len({y % cell for _, y in motes}), cell - 1)

    def _runes_by_anchor(self, pixels: dict, d: int) -> dict[tuple[int, int], list[tuple[int, int, int]]]:
        found: dict[tuple[int, int], list[tuple[int, int, int]]] = {}
        for (x, y), (grey, alpha) in pixels.items():
            if grey & 3 == mf.KIND_RUNE:
                dx, dy = divmod(alpha - 1, 5)
                found.setdefault((x - dx, y - dy), []).append((dx, dy, grey >> 2 & 7))
        return found

    def test_about_500_runes_in_a_ring_round_each_place(self) -> None:
        runes = self.field.runes
        self.assertTrue(400 <= len(runes) <= 700, f"about 500 runes: {len(runes)}")
        rings = int(self.shape["field"]["rings"])
        for k, place in enumerate(self.shape["places"]):
            px, py = place["at"]
            for ring in range(rings):
                mine = [r for r in runes if r[0] == k and r[1] == ring]
                self.assertGreater(len(mine), 20, f"{place['name']}: ring {ring + 1} has its runes")
                radius = place["inner"] + self.shape["field"]["ring_gap"] * ring
                for _, _, x, y, _, _, _ in mine:
                    self.assertAlmostEqual(math.hypot(x - px, y - py), radius, delta=0.01, msg=f"{place['name']}: round, on its ring")
        self.assertEqual(len(self._runes_by_anchor(self.fine, 2)), len(runes), "a rune in the 2x mask for each")

    def test_each_rune_pixels_offset_leads_to_its_anchor(self) -> None:
        for d, pixels in ((2, self.fine), (1, self.coarse)):
            anchors = self._runes_by_anchor(pixels, d)
            boxes = {mf.Field.box_of(d, x, y): (family, which) for _, _, x, y, family, which, shown in self.field.runes if d == 2 or shown}
            self.assertEqual(set(anchors), set(boxes), f"at {d}x: each stroke's anchor is a rune's box")
            for anchor, strokes in anchors.items():
                family, which = boxes[anchor]
                self.assertEqual(sorted((dx, dy) for dx, dy, _ in strokes), self.field.glyphs[d][which], f"{anchor} at {d}x: its glyph whole")
                self.assertEqual({f for _, _, f in strokes}, {family}, f"{anchor}: one family")

    def test_the_runes_are_painted_into_the_floor_at_dim_where_the_mask_says(self) -> None:
        for d, mask, floor, drawn, w in ((1, self.field.mask, self.field.floor, self.drawing.floor, self.field.w),
                                         (2, self.field.fine_mask, self.field.fine_floor, self.drawing.fine.floor, self.field.fw)):
            free = self.field.free[d]
            for p in range(len(mask) // 2):
                rune = mask[p * 2 + 1] and mask[p * 2] & 3 == mf.KIND_RUNE
                if rune:
                    family = mask[p * 2] >> 2 & 7
                    self.assertEqual(tuple(floor[p * 4:p * 4 + 3]), self.field.dims[family], f"{p % w},{p // w} at {d}x: its family's dim colour")
                    self.assertTrue(free[p], f"{p % w},{p // w} at {d}x: on the free floor")
                elif floor[p * 4 + 3] != drawn[p * 4 + 3]:
                    self.fail(f"{p % w},{p // w} at {d}x: the floor's shape changed")
        mats = gs.materials()
        self.assertEqual(self.field.shadows, [tuple(mats[name][0]) for name in ("fire", "spark", "arc", "ice", "void")], "the seam's five, their shadows")
        # A step nearer the floor than the shadow (the owner, 2026-12-03).
        percent = int(self.shape["field"]["dim_toward_floor"])
        self.assertTrue(30 <= percent <= 70, f"{percent}% of the way to the floor")
        for shadow, dim in zip(self.field.shadows, self.field.dims):
            self.assertEqual(dim, mf.dim_colour(shadow, self.field.bare, percent))
            self.assertGreater(max(abs(a - b) for a, b in zip(dim, self.field.bare)), 10, f"{dim} still told from the moss")

    def test_each_family_is_the_coasts_band_in_its_direction(self) -> None:
        # Where a ray from the centre meets the coast, the seam's band there (the drawing's own band
        # of the rim pixel nearest that point) is the family of every rune and mote on that ray.
        cx, cy = self.shape["outlines"][0]["centre"]
        d = self.drawing
        rim = d.rims[0]
        checked = 0
        for _, _, x, y, family, _, _ in self.field.runes[::8]:
            a = math.atan2(y - cy, x - cx)
            rx, ry = min(rim, key=lambda q: abs(math.remainder(math.atan2(q[1] - cy, q[0] - cx) - a, math.tau)))
            self.assertEqual(family, d.band[int(ry) * d.w + int(rx)], f"the rune at {x:.0f},{y:.0f}: its coast's band")
            checked += 1
        self.assertGreater(checked, 50)
        for x, y, family, _ in self.field.motes[::500]:
            self.assertEqual(family, self.field.family_at((x + 0.5) / 2, (y + 0.5) / 2))
        self.assertEqual(len({f for _, _, _, _, f, _, _ in self.field.runes}), 5, "the field's colours sweep round all five")

    def test_both_details_agree(self) -> None:
        for (x, y), (grey, alpha) in self.coarse.items():
            if grey & 3 == mf.KIND_MOTE:
                fine = [(fx, fy) for fx in (2 * x, 2 * x + 1) for fy in (2 * y, 2 * y + 1) if self.fine.get((fx, fy)) == (grey, alpha)]
                self.assertEqual(len(fine), 1, f"the 1x mote {x},{y} is a 2x mote halved, its family and phase")
        motes_1x = sum(1 for grey, _ in self.coarse.values() if grey & 3 == mf.KIND_MOTE)
        self.assertEqual(motes_1x, self.field.motes_1x)
        self.assertGreater(motes_1x, len(self.field.motes) * 0.6, "most motes show at 1x too")
        shown = [r for r in self.field.runes if r[6]]
        self.assertGreater(len(shown), len(self.field.runes) * 0.7, "most runes show at 1x too")

    def test_the_masks_are_written_beside_the_floors_under_1_mb(self) -> None:
        files = mf.written(self.field)
        outs = gs.outputs_of(HUB)
        self.assertEqual(outs["field"].name, "hub_ground_field.png")
        self.assertEqual(outs["fine_field"].name, "hub_ground_field@2x.png")
        for kind in ("field", "fine_field", "floor", "fine_floor"):
            self.assertLess(len(files[kind]), mf.MOST_BYTES, f"{kind}: under 1 MB")
        self.assertEqual(files["fine_field"][25], 4, "grey and alpha (colour type 4)")
        self.assertEqual(files["field"][25], 4)


class PlacesTest(unittest.TestCase):
    def test_a_place_moved_moves_its_rings(self) -> None:
        first = mf.field_of(gs.Drawing(SMALL), SMALL)
        moved_shape = json.loads(json.dumps(SMALL))
        moved_shape["places"][0]["at"] = [118, 104]
        moved = mf.field_of(gs.Drawing(moved_shape), moved_shape)

        def centre(field: mf.Field, k: int) -> tuple[float, float]:
            mine = [(x, y) for p, _, x, y, _, _, _ in field.runes if p == k]
            self.assertGreater(len(mine), 30)
            return sum(x for x, _ in mine) / len(mine), sum(y for _, y in mine) / len(mine)

        ax, ay = centre(first, 0)
        bx, by = centre(moved, 0)
        self.assertAlmostEqual(bx - ax, 8.0, delta=1.5, msg="its rings moved with it")
        self.assertAlmostEqual(by - ay, -6.0, delta=1.5)
        self.assertNotEqual(first.fine_mask, moved.fine_mask)


if __name__ == "__main__":
    unittest.main()
