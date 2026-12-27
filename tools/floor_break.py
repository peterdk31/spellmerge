#!/usr/bin/env python3
"""The parts of a room's floor that give way in a fight (`FloorBreak`, core/base/floor_break.gd).

A `<room>.break.json` beside the room's shape file says the holes there will be and what falls when:

    {
      "room": "wizards_room",
      "pits": [{"centre": [432, 296], "radii": [104, 62], "rough": [[40, 0.1]], "seed": 9, "splits": [200, 320, 80]}],
      "falls_at": [3.0, 3.4, 3.8]
    }

`pits` are a shape's own pits (tools/ground_shape.py) and take the place of the room's; `splits`, the directions
(degrees) a pit is cut into pieces at, each piece from one to the next. `falls_at` is by piece, in the pits' order.
The room is drawn again with those pits by the ground's own drawing, and what is not as the room has it is kept:

    <room>_break@2x.png   the floor as it is once all has fallen, clear where nothing changed
    <room>_break_map.png  which piece each pixel goes with (its number and 1; 0: none)
    <room>_break.tres     the `FloorBreak`: the pieces' holes in whole cells, their times and the art

    python3 tools/floor_break.py content/rooms/castle/wizards_room/wizards_room.break.json [--check]
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ground_shape as gs

ROOT = gs.ROOT
CELL = gs.CELL


def outputs_of(path: Path) -> dict[str, Path]:
    room = json.loads(path.read_text(encoding="utf-8"))["room"]
    art = gs.ART / room
    return {"art": art / f"{room}_break@2x.png", "map": art / f"{room}_break_map.png", "break": path.parent / f"{room}_break.tres"}


class Break:
    def __init__(self, path: Path) -> None:
        self.spec = json.loads(path.read_text(encoding="utf-8"))
        room = self.spec["room"]
        shape_path = path.parent / f"{room}.shape.json"
        shape = json.loads(shape_path.read_text(encoding="utf-8"))
        placed, clear = gs.placements(shape_path), gs.clear_points(shape_path)
        self.before = gs.Drawing(shape, placed, clear)
        self.after = gs.Drawing({**shape, "pits": self.spec["pits"]}, placed, clear)
        self.w, self.h = self.before.w, self.before.h
        self.first: list[int] = []
        many = 0
        for pit in self.spec["pits"]:
            self.first.append(many)
            many += max(1, len(pit.get("splits", [])))
        self.pieces = many
        if len(self.spec["falls_at"]) != many:
            raise ValueError(f"{path.name}: {many} pieces and {len(self.spec['falls_at'])} times")
        self.cells = self._cells()

    def piece_at(self, x: float, y: float) -> int:
        """The piece the place goes with: of the pit whose rim is nearest, by the way from its middle."""
        def far(n: int) -> float:
            pit = self.spec["pits"][n]
            (cx, cy), (rx, ry) = pit["centre"], pit["radii"]
            return math.hypot((x - cx) / rx, (y - cy) / ry)
        n = min(range(len(self.spec["pits"])), key=far)
        pit = self.spec["pits"][n]
        splits = pit.get("splits", [])
        if len(splits) < 2:
            return self.first[n]
        way = math.degrees(math.atan2(y - pit["centre"][1], x - pit["centre"][0])) % 360.0
        turns = [(way - split) % 360.0 for split in splits]
        return self.first[n] + turns.index(min(turns))

    def _cells(self) -> dict[tuple[int, int], int]:
        """The cells that are a hole after and were none before, each with its piece."""
        def of(rects: list[tuple[int, int, int, int]]) -> set[tuple[int, int]]:
            return {(cx, cy) for x, y, w, h in rects for cx in range(x // CELL, (x + w) // CELL) for cy in range(y // CELL, (y + h) // CELL)}
        old, new = of(self.before.holes), of(self.after.holes)
        if not old <= new:
            raise ValueError("a hole of the room's own is floor again after")
        return {c: self.piece_at(c[0] * CELL + CELL / 2, c[1] * CELL + CELL / 2) for c in sorted(new - old)}

    def _picture(self, fine: gs.Drawing) -> bytearray:
        """The floor, what is under it where it is open, and the dark where nothing is: solid everywhere but outside."""
        deep = bytes(self.after.deeps[1]) + b"\xff"
        out = bytearray(fine.floor)
        for p in range(0, len(out), 4):
            if out[p + 3] == 0:
                out[p:p + 4] = fine.under[p:p + 4] if fine.under[p + 3] else deep
        return out

    def files(self) -> dict[str, bytes]:
        d = gs.DETAIL
        was, now = self._picture(self.before.fine), self._picture(self.after.fine)
        fw, fh = self.w * d, self.h * d
        art = bytearray(fw * fh * 4)
        plan = bytearray(self.w * self.h * 4)
        for p in range(3, self.w * self.h * 4, 4):
            plan[p] = 255
        for y in range(fh):
            for x in range(fw):
                p = (y * fw + x) * 4
                if was[p:p + 4] == now[p:p + 4]:
                    continue
                art[p:p + 4] = now[p:p + 4]
                plan[((y // d) * self.w + x // d) * 4] = self.piece_at(x / d, y / d) + 1
        return {"art": gs.png(fw, fh, art), "map": gs.png(self.w, self.h, plan)}

    def resource(self, outs: dict[str, Path]) -> str:
        rects: list[tuple[int, int, int, int]] = []
        whose: list[int] = []
        for piece in range(self.pieces):
            cells = [[self.cells.get((c, r)) == piece for c in range(self.w // CELL)] for r in range(self.h // CELL)]
            for rect in gs.Drawing._merge(cells):
                rects.append(rect)
                whose.append(piece)
        floor = gs.ART / self.spec["room"] / f"{self.spec['room']}_ground_floor.png"
        return "\n".join([
            '[gd_resource type="Resource" script_class="FloorBreak" format=3]', "",
            '[ext_resource type="Script" path="res://core/base/floor_break.gd" id="break"]',
            f'[ext_resource type="Texture2D" path="{gs.res_path(floor)}" id="floor"]',
            f'[ext_resource type="Texture2D" path="{gs.res_path(outs["art"])}" id="fallen"]',
            f'[ext_resource type="Texture2D" path="{gs.res_path(outs["map"])}" id="map"]', "",
            "[resource]", 'script = ExtResource("break")', f"size = Vector2({self.w}, {self.h})",
            "falls_at = PackedFloat32Array(" + ", ".join(f"{t:g}" for t in self.spec["falls_at"]) + ")",
            "holes = Array[Rect2]([" + ", ".join(f"Rect2({x}, {y}, {w}, {h})" for x, y, w, h in rects) + "])",
            "pieces = PackedInt32Array(" + ", ".join(map(str, whose)) + ")",
            'floor = ExtResource("floor")', 'fallen = ExtResource("fallen")', 'map = ExtResource("map")', ""])


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("breaks", nargs="*", type=Path)
    parser.add_argument("--check", action="store_true", help="write nothing; fail when one is out of date")
    args = parser.parse_args(argv)
    stale = 0
    for path in [p.resolve() for p in args.breaks] or sorted((ROOT / "content").rglob("*.break.json")):
        made, outs = Break(path), outputs_of(path)
        files = {**made.files(), "break": made.resource(outs).encode("utf-8")}
        for kind, data in files.items():
            if args.check:
                if not outs[kind].exists() or outs[kind].read_bytes() != data:
                    print(f"{outs[kind].relative_to(ROOT)} is out of date: python3 tools/floor_break.py {path.relative_to(ROOT)}", file=sys.stderr)
                    stale = 1
            else:
                outs[kind].write_bytes(data)
                print("wrote", outs[kind].relative_to(ROOT), len(data))
    return stale


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
