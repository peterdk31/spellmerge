"""Tests of tools/magic_field.py, the magic field of the hub's ground (docs/milestones/hub-awakening.md,
"The magic field: motes and the places' runes"; hub awakening HA4).

The hub's field as drawn from its shape (and so as committed: tools/test_ground_shape.py holds every
room's files to what is drawn): written the same each time; about 31,000 motes, on the bare floor
only, none touching another or a rune; about 1,800 runes in four rings round each place, painted into
the floor at their dim colour (a step under the family's shadow) exactly where the mask says; each rune pixel's offset leads to its
anchor; every mask pixel's kind, family and phase in range; each rune and mote in the family of the
coast's band in its direction; both details agree (the 1x field the 2x one thinned); each mask under
1 MB. On a small island: a place moved in the shape moves its rings.

    python3 -m unittest discover -s tools
"""

from __future__ import annotations

import json
import math
import sys
import unittest
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import ground_shape as gs  # noqa: E402
import magic_field as mf  # noqa: E402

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


def _images_of(drawing: gs.Drawing, shape: dict) -> tuple[bytearray, bytearray, bytearray, bytearray]:
    """The masks and the painted floors of a drawing's field. At module level, so a worker process can
    work them out."""
    field = mf.field_of(drawing, shape)
    return field.fine_mask, field.mask, field.fine_floor, field.floor


class HubFieldTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.shape = json.loads(HUB.read_text(encoding="utf-8"))
        cls.drawing = gs.draw(HUB)
        # The field takes long to work out: the two tests that do it again have it done in processes of
        # their own, beside this one.
        # The 2x drawing is made (on first asking) before it is handed to them, so it is drawn once.
        cls.drawing.fine
        pool = ProcessPoolExecutor(max_workers=2)
        cls.addClassCleanup(pool.shutdown)
        cls.again = pool.submit(_images_of, cls.drawing, cls.shape)
        cls.files = pool.submit(gs.files_of, cls.drawing, HUB)
        cls.field = mf.field_of(cls.drawing, cls.shape)
        cls.fine = _pixels(cls.field.fine_mask, cls.field.fw)
        cls.coarse = _pixels(cls.field.mask, cls.field.w)

    def test_the_same_field_each_time(self) -> None:
        fine_mask, mask, fine_floor, floor = self.again.result()
        self.assertEqual(fine_mask, self.field.fine_mask)
        self.assertEqual(mask, self.field.mask)
        self.assertEqual(fine_floor, self.field.fine_floor)
        self.assertEqual(floor, self.field.floor)

    def test_every_mask_pixel_in_range(self) -> None:
        for pixels, d in ((self.fine, 2), (self.coarse, 1)):
            for (x, y), (grey, alpha) in pixels.items():
                kind, family, spare = grey & 3, grey >> 2 & 7, grey >> 5
                self.assertIn(kind, (mf.KIND_MOTE, mf.KIND_RUNE), f"{x},{y} at {d}x: a mote or a rune's stroke")
                self.assertLess(family, len(self.field.families), f"{x},{y}: a family of the coast")
                self.assertEqual(spare, 0, f"{x},{y}: the spare bits clear")
                if kind == mf.KIND_RUNE:
                    size = mf.GLYPH[d]
                    dx, dy = divmod(alpha - 1, 5)
                    self.assertTrue(0 <= dx < size and 0 <= dy < size, f"{x},{y}: its offset within its box")
        # Nothing is a pixel with no alpha: every pixel with a kind has an alpha.
        for mask in (self.field.mask, self.field.fine_mask):
            self.assertFalse(any(mask[i] and not mask[i + 1] for i in range(0, len(mask), 2)), "a kind with no alpha")

    def test_about_31000_motes_on_the_bare_floor_none_touching(self) -> None:
        motes = [(x, y) for (x, y), (grey, _) in self.fine.items() if grey & 3 == mf.KIND_MOTE]
        self.assertEqual(len(motes), len(self.field.motes))
        self.assertTrue(26000 <= len(motes) <= 38000, f"about 31,000 motes: {len(motes)}")
        phases = [a for (grey, a) in self.fine.values() if grey & 3 == mf.KIND_MOTE]
        self.assertTrue(all(1 <= a <= 255 for a in phases), "phases 1 to 255")
        self.assertGreater(len(set(phases)), 200, "phases spread over the range")
        floor, w = self.field.fine_floor, self.field.fw
        for x, y in motes:
            i = (y * w + x) * 4
            self.assertEqual(tuple(floor[i:i + 3]), self.field.bare, f"mote {x},{y} on the bare floor")
            for nx in range(x - 1, x + 2):
                for ny in range(y - 1, y + 2):
                    if (nx, ny) != (x, y):
                        self.assertNotIn((nx, ny), self.fine, f"mote {x},{y} touches nothing")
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

    def test_about_1800_runes_in_four_rings_round_each_place(self) -> None:
        runes = self.field.runes
        self.assertTrue(1500 <= len(runes) <= 2200, f"about 1,800 runes: {len(runes)}")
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
            for p in range(len(mask) // 2):
                rune = mask[p * 2 + 1] and mask[p * 2] & 3 == mf.KIND_RUNE
                if rune:
                    family = mask[p * 2] >> 2 & 7
                    self.assertEqual(tuple(floor[p * 4:p * 4 + 3]), self.field.dims[family], f"{p % w},{p // w} at {d}x: its family's dim colour")
                    self.assertEqual(tuple(drawn[p * 4:p * 4 + 4]), self.field.bare + (255,), f"{p % w},{p // w} at {d}x: on the bare floor")
                elif floor[p * 4:p * 4 + 4] != drawn[p * 4:p * 4 + 4]:
                    self.fail(f"{p % w},{p // w} at {d}x: the floor changed where no rune is")
        mats = gs.materials()
        self.assertEqual(self.field.shadows, [tuple(mats[name][0]) for name in ("fire", "spark", "arc", "ice", "void")], "the seam's five, their shadows")
        # A step fainter than the shadow (the owner, 2026-12-03), still off the black.
        percent = int(self.shape["field"]["dim_toward_floor"])
        self.assertTrue(30 <= percent <= 70, f"{percent}% of the way to the floor")
        for shadow, dim in zip(self.field.shadows, self.field.dims):
            self.assertEqual(dim, mf.dim_colour(shadow, self.field.bare, percent))
            self.assertLess(sum(dim), sum(shadow), "fainter than the shadow")
            self.assertGreater(max(abs(a - b) for a, b in zip(dim, self.field.bare)), 24, f"{dim} still reads on the black")

    def test_each_family_is_the_coasts_band_in_its_direction(self) -> None:
        # Where a ray from the centre meets the coast, the seam's band there (the drawing's own band
        # of the rim pixel nearest that point) is the family of every rune and mote on that ray.
        cx, cy = self.shape["outlines"][0]["centre"]
        d = self.drawing
        rim = d.rims[0]
        checked = 0
        for _, _, x, y, family, _, _ in self.field.runes[::25]:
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
        files = self.files.result()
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
