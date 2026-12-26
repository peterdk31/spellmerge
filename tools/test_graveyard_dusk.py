# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Tests for tools/graveyard_dusk.py:  python3 -m unittest discover -s tools"""
import json
import re
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_dusk as gd  # noqa: E402

# How far a staff of the two near ranks keeps from the middle of a doorway: half a bridge and a little.
CLEAR = 20.0
SOCKET = re.compile(r'\[node name="Socket(?:North|South)" type="Node2D" parent="\."[^\n]*\]\nposition = Vector2\(([-\d.]+), [-\d.]+\)')


def spec(room: str) -> dict:
    return json.loads((gd.ROOMS / room / f"{room}.dusk.json").read_text(encoding="utf-8"))


class GraveyardDuskTest(unittest.TestCase):
    def test_every_room_has_its_light_and_it_is_laid(self) -> None:
        rooms = {path.parent.name for path in gd.ROOMS.glob("*/*.shape.json")}
        self.assertEqual(set(gd.rooms()), rooms)
        for room in gd.rooms():
            path, text = gd.laid(room)
            self.assertEqual(path.read_text(encoding="utf-8"), text, f"run tools/graveyard_dusk.py {room}")

    def test_it_takes_out_all_it_laid(self) -> None:
        for room in gd.rooms():
            left = gd.stripped(gd.laid(room)[1])
            for own in ("dusk_", "Dusk", "Behind", "Lift"):
                self.assertNotIn(own, left, room)

    def test_no_staff_stands_in_a_doorway(self) -> None:
        """A room is laid mirrored too: its south doorway may be its north one, on either side of its middle."""
        found = 0
        for room in gd.rooms():
            path, text = gd.laid(room)
            wide = json.loads((path.parent / f"{room}.shape.json").read_text(encoding="utf-8"))["size"][0]
            doors = [x for at in SOCKET.findall(text) for x in (float(at), wide - float(at))]
            found += len(doors)
            for rank in ("mid", "great"):
                for head, x, *_ in spec(room).get(rank, []):
                    _, _, w, _, foot = gd.wood_places()[f"{rank}_{head}"]
                    left = x - foot / 2
                    for door in doors:
                        self.assertGreaterEqual(max(left - door, door - left - w / 2), CLEAR, f"{room}: {rank} {head} at {x} and the doorway at {door}")
        self.assertGreater(found, 20, "the doorways are found")

    def test_a_giant_stands_on_its_foot(self) -> None:
        """The rest of a giant is laid over its foot, which is a prop of the room's."""
        found = []
        for room in gd.rooms():
            foot = re.search(r'\[node name="Giant"[^\n]*\nposition = Vector2\(([-\d.]+), ([-\d.]+)\)\n(?:.+\n)*?prop = ExtResource\("giant_(\w+)"\)', gd.laid(room)[1])
            self.assertEqual(foot is not None, "giant" in spec(room), room)
            if foot is not None:
                self.assertEqual(spec(room)["giant"], [foot[3], float(foot[1]), float(foot[2])], room)
                found.append(room)
        self.assertEqual(found, ["grave_lanes", "grave_neck", "grave_plot", "grave_ring"])

    def test_one_room_alone_faces_the_ghost_light(self) -> None:
        self.assertEqual([room for room in gd.rooms() if "ghost" in spec(room)], ["grave_fountain"])


if __name__ == "__main__":
    unittest.main()
