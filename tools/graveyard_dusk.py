#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lays the graveyard's last light in its rooms (content/rooms/README.md, "The graveyard"): from a room's
`<room>.dusk.json`, the wood and the sky behind it, the strips of light and the great staffs' shades on its floor.

    python3 tools/graveyard_dusk.py [room ...]   # every room with a dusk.json, or these
    python3 tools/graveyard_dusk.py --check      # fails when a room's scene differs from what its file says

A room's file, in the room's own units:

- `sun`: the point the light comes from, past the north edge. Every strip and shade runs away from it, the live long
  shades of the room's stones with them (the marker `Sun`).
- `sky`: from where to where along the edge the last light shows (none: no sky).
- `far`, `mid`, `great`: the staffs of each rank, `[<head>, x]` or `[<head>_l, x, y]` (`_l`, `_r`: leaning), `y` where its
  foot is (none: on the lip). A great one throws its shade over the floor.
- `lanes`: the strips, `[<name>, x]`, `x` where it crosses the north edge.
- `lifts`: where the floor is a little paler under everything, `[x, y]` or `[x, y, wide, high]` (its middle, and how many
  times its picture's size): in the darkest middles, so small foes stand out. It turns with a mirrored room, as its floor.
- `giant`: `[<head>, x, y]`, the giant whose foot stands in the room's bay at (x, y) (the prop `giant_<head>`): the rest of
  it, behind the floor as the wood is. A bay turns with a mirrored room. Laid upside down it is in the south, where a whole
  giant would hide what passes behind it, so there this part lies under the floor and the foot stands alone, broken off.
- `ghost`: `[x]`, the one staff that still holds a light, and `rays`, `[<name>, degrees]` (0 straight down, more to the
  right): what shines from it. Such a room has no sun.
- `shades`: shades of staffs nobody sees, `[<head>, x]` (the wood goes on past the picture).

**The light never turns with a mirrored room:** the sun stays in the north. A mirrored piece moves each thing by its
picture's box (gameplay/feel/ground/mirrored_art.gd), so every strip and shade has a box round the room's own middle (its
`AtlasTexture`'s margin, which draws nothing), and the wood hangs from a point there: moved, each is where it was.

It writes only what it owns in the scene: the nodes `Behind` and `BehindGiant`, and the nodes `Dusk*` and `Lift*` in `Lying`. Python 3.10 and the
standard library only.
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
from functools import lru_cache
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ground_shape as gs  # noqa: E402

ROOMS = gs.ROOT / "content/rooms/graveyard"
DUSK = ROOMS / "dusk"
RES = "res://content/rooms/graveyard/dusk/"
# Under every room's floor, over the void.
BEHIND_Z = -60
RANKS = ("far", "mid", "great")
# Where a rank's feet are, the slab's lip in front of them; and where the sky ends.
FEET = {"far": 41.0, "mid": 43.0, "great": 46.0}
GROUND = 42.0
# Where a strip of light and a shade begin: the lip is at 32, and none is left bare.
LANE_FROM = 4.0
SHADE_FROM = 38.0
# A giant's foot is drawn this far under its place (the prop's own offset), and this much of the rest of it (units from
# its bottom) is its foot's alone.
GIANT_LOW = 3.0
GIANT_FOOT = 20
# Where the ghost staff's light is, from its foot (tools/graveyard_dusk_art.py, `ghost_staff`).
GHOST_LIGHT = (9.4, -93.0)


@lru_cache(maxsize=None)
def wood_places() -> dict[str, list[int]]:
    return json.loads((DUSK / "wood.json").read_text(encoding="utf-8"))


@lru_cache(maxsize=None)
def picture_size(name: str) -> tuple[int, int]:
    return _size_of(DUSK / f"{name}@2x.png")


def _size_of(path: Path) -> tuple[int, int]:
    data = path.read_bytes()[16:24]
    return int.from_bytes(data[:4], "big"), int.from_bytes(data[4:], "big")


def number(value: float) -> str:
    return f"{round(value, 4):g}"


def vector(x: float, y: float) -> str:
    return f"Vector2({number(x)}, {number(y)})"


class Laid:
    """One room's light, as the text of its scene."""

    def __init__(self, spec: dict, size: tuple[float, float]) -> None:
        self.spec = spec
        self.middle = (size[0] / 2, size[1] / 2)
        self.pictures: list[str] = []
        self.margins: list[str] = []
        self.floor: list[str] = []
        self.behind: list[str] = []
        self.giant = ""
        # Where a picture is that is not the dusk's own.
        self.art: dict[str, str] = {}

    def lay(self) -> "Laid":
        for x, y, *size in self.spec.get("lifts", []):
            self._lift(x, y, *size)
        if "ghost" in self.spec:
            self._ghost(*self.spec["ghost"])
        for name, x, *_ in self.spec.get("lanes", []):
            self._fall(f"lane_{name}", x, LANE_FROM)
        for head, x, *_ in [*self.spec.get("shades", []), *self.spec.get("great", [])]:
            whole = (DUSK / f"shade_{head}@2x.png").exists()
            self._fall(f"shade_{head if whole else head.split('_')[0]}", x, SHADE_FROM)
        self._shade_light(*(self.spec["sun"] if "sun" in self.spec else (self.spec["ghost"][0] + GHOST_LIGHT[0], FEET["great"] + GHOST_LIGHT[1])))
        self._sky()
        for rank in RANKS:
            for head, x, *foot in self.spec.get(rank, []):
                x0, y0, w, h, at = wood_places()[f"{rank}_{head}"]
                y = foot[0] if foot else FEET[rank]
                self._stand([x0, y0, w, h], x + (w / 2 - at) / 2, y - h / 4)
        if "giant" in self.spec:
            self._giant(*self.spec["giant"])
        return self

    def _giant(self, head: str, x: float, y: float) -> None:
        """A giant but for its foot. Its box ends as far under the room's upper quarter as it begins over it, so laid upside
        down it is half a room lower, under the floor."""
        art = f"res://content/props/giant_{head}/giant_{head}@2x.png"
        w, h = _size_of(gs.ROOT / art.removeprefix("res://"))
        high = h - GIANT_FOOT * 2
        pivot = self.middle[1] / 2
        top, bottom = round((y + GIANT_LOW - h / 2 - pivot) * 2), round((y + GIANT_LOW - GIANT_FOOT - pivot) * 2)
        half = max(-top, bottom)
        self.pictures.append("giant")
        self.art["giant"] = art
        self.margins.append(
            f'[sub_resource type="AtlasTexture" id="dusk_giant"]\natlas = ExtResource("dusk_giant")\nregion = Rect2(0, 0, {w}, {high})\n'
            f"margin = Rect2(0, {half + top}, 0, {half * 2 - high})\n")
        self.giant = (
            f'[node name="BehindGiant" type="Sprite2D" parent="."]\nz_index = {BEHIND_Z}\ntexture_filter = 1\nposition = {vector(x, pivot)}\n'
            'scale = Vector2(0.5, 0.5)\ntexture = SubResource("dusk_giant")\n')

    def _shade_light(self, x: float, y: float) -> None:
        """Where the light stands for the long shades of what stands in the room (core/base/shade_light.gd): under
        `Behind`, so it stays with the strips in a room laid mirrored."""
        self.behind.append(
            f'[node name="Sun" type="Marker2D" parent="Behind" groups=["shade_light"]]\nposition = {vector(x - self.middle[0] + 0.5, y - self.middle[1] + 0.5)}\n')

    def _fall(self, picture: str, x: float, y: float) -> None:
        """`picture` laid away from the sun, its top at `y` on the line that crosses the lip at `x`."""
        sun_x, sun_y = self.spec["sun"]
        way = math.atan2(-(x - sun_x), SHADE_FROM - sun_y)
        x -= math.sin(way) * (y - SHADE_FROM) / math.cos(way)
        self._lay(picture, x, y, way)

    def _lay(self, picture: str, x: float, y: float, way: float, middle: bool = False) -> None:
        """`picture` laid from its top middle (or its `middle`) at (x, y), turned by `way`."""
        w, h = picture_size(picture)
        # Where the picture's corner is from the room's middle, in the picture's own pixels.
        dx, dy = (x - self.middle[0]) * 2, (y - self.middle[1]) * 2
        left = round(dx * math.cos(way) + dy * math.sin(way) - w / 2)
        top = round(dy * math.cos(way) - dx * math.sin(way) - (h / 2 if middle else 0))
        half_w, half_h = max(-left, left + w), max(-top, top + h)
        index = len(self.floor) + 1
        self.margins.append(
            f'[sub_resource type="AtlasTexture" id="dusk_{index}"]\natlas = ExtResource("{self._picture(picture)}")\nregion = Rect2(0, 0, {w}, {h})\n'
            f"margin = Rect2({half_w + left}, {half_h + top}, {half_w * 2 - w}, {half_h * 2 - h})\n")
        self.floor.append(
            f'[node name="Dusk{index}" type="Sprite2D" parent="Lying" groups=["on_floor"]]\ntexture_filter = 1\nposition = {vector(*self.middle)}\n'
            f'rotation = {number(way)}\nscale = Vector2(0.5, 0.5)\ntexture = SubResource("dusk_{index}")\n')

    def _lift(self, x: float, y: float, wide: float = 1.0, high: float = 1.0) -> None:
        """The floor a little paler round (x, y). The same both ways round, so it needs no box of the room's."""
        self.floor.append(
            f'[node name="Lift{len(self.floor) + 1}" type="Sprite2D" parent="Lying" groups=["on_floor"]]\ntexture_filter = 1\nposition = {vector(x, y)}\n'
            f'scale = {vector(wide / 2, high / 2)}\ntexture = ExtResource("{self._picture("lift")}")\n')

    def _ghost(self, x: float) -> None:
        """The staff that still holds a light, its foot at `x` on the lip: its halo and itself behind the floor, its light
        round its foot and its rays (`rays`: [<name>, degrees], 0 straight down) from its head."""
        light_x, light_y = x + GHOST_LIGHT[0], FEET["great"] + GHOST_LIGHT[1]
        self._stand(wood_places()["ghost_halo"][:4], light_x, light_y)
        x0, y0, w, h, at = wood_places()["ghost"]
        self._stand([x0, y0, w, h], x + (w / 2 - at) / 2, FEET["great"] - h / 4)
        self.behind.append(
            f'[node name="Light" type="Marker2D" parent="Behind" groups=["light_spot"]]\nposition = {vector(light_x - self.middle[0] + 0.5, light_y - self.middle[1] + 0.5)}\n'
            "metadata/light_tint = Color(0.95, 1, 0.8, 1)\nmetadata/light_reach = 250.0\nmetadata/light_strength = 0.85\nmetadata/light_flicker = 0.0\n")
        self._lay("ghost_pool", light_x, SHADE_FROM + 20, 0.0, True)
        for name, degrees in self.spec["rays"]:
            self._lay(f"ray_{name}", light_x, 0.0, math.radians(-degrees))

    def _picture(self, name: str) -> str:
        if name not in self.pictures:
            self.pictures.append(name)
        return f"dusk_{name}"

    def _sky(self) -> None:
        if "sky" not in self.spec:
            return
        start, end = self.spec["sky"]
        wide = wood_places()["sky_middle"][2] / 2
        many = max(0, round((end - start) / wide) - 2)
        # As many middle pieces as fit, the ends round them.
        x = (start + end) / 2 - (many + 1) * wide / 2
        for name in ("left", *["middle"] * many, "right"):
            place = wood_places()[f"sky_{name}"]
            self._stand(place[:4], x, GROUND - place[3] / 4)
            x += wide

    def _stand(self, region: list[int], x: float, y: float) -> None:
        """A piece of the wood's sheet, its middle at (x, y) (put on whole pixels of its art)."""
        x, y = round(x * 2) / 2 + region[2] % 2 / 4, round(y * 2) / 2 + region[3] % 2 / 4
        self.behind.append(
            f'[node name="Piece{len(self.behind) + 1}" type="Sprite2D" parent="Behind"]\ntexture_filter = 1\nposition = {vector(x - self.middle[0] + 0.5, y - self.middle[1] + 0.5)}\n'
            f'scale = Vector2(0.5, 0.5)\ntexture = ExtResource("{self._picture("wood")}")\nregion_enabled = true\nregion_rect = Rect2({", ".join(map(str, region))})\n')

    def into(self, scene: str) -> str:
        """`scene` with this light in it, in place of what a run before laid."""
        scene = stripped(scene)
        pictures = "".join(f'[ext_resource type="Texture2D" path="{self.art.get(name, f"{RES}{name}@2x.png")}" id="dusk_{name}"]\n' for name in self.pictures)
        last = list(re.finditer(r"^\[ext_resource .*\]\n", scene, re.M))[-1].end()
        scene = scene[:last] + pictures + scene[last:]
        first = re.search(r"^\[(sub_resource|node) ", scene, re.M)
        assert first is not None
        scene = scene[: first.start()] + "".join(text + "\n" for text in self.margins) + scene[first.start():]
        # A sprite with no picture is one unit wide: its box is round the room's middle.
        behind = f'[node name="Behind" type="Sprite2D" parent="."]\nz_index = {BEHIND_Z}\nposition = {vector(self.middle[0] - 0.5, self.middle[1] - 0.5)}\n'
        block = "\n".join([behind, *self.behind, *([self.giant] if self.giant else [])]) + "\n" if self.behind else ""
        lying = re.search(r'^\[node name="Lying" type="Node2D" parent="\."[^\n]*\]\n(?:.+\n)*\n', scene, re.M)
        if lying is None:
            at = scene.index('[node name="Props" type="Node2D" parent="."')
            block += '[node name="Lying" type="Node2D" parent="."]\nz_index = -2\n\n'
        else:
            at = lying.end()
            scene = scene[: lying.start()] + block + scene[lying.start():]
            at, block = at + len(block), ""
        return counted(scene[:at] + block + "".join(text + "\n" for text in self.floor) + scene[at:])


def counted(scene: str) -> str:
    """`scene` with its header saying how many resources it has, as the editor writes it."""
    many = len(re.findall(r"^\[(?:ext|sub)_resource ", scene, re.M)) + 1
    return re.sub(r"(?<=load_steps=)\d+", str(many), scene, count=1)


def stripped(scene: str) -> str:
    """`scene` without what this tool laid in it."""
    scene = re.sub(r'^\[ext_resource [^\n]*id="dusk_\w+"\]\n', "", scene, flags=re.M)
    scene = re.sub(r'^\[sub_resource type="AtlasTexture" id="dusk_\w+"\]\n(?:.+\n)*\n', "", scene, flags=re.M)
    return re.sub(r'^\[node name="(?:Behind(?:Giant)?" type="Sprite2D" parent="\."|Piece\d+" type="Sprite2D" parent="Behind"|(?:Light|Sun)" type="Marker2D" parent="Behind"|(?:Dusk|Lift)\d+" type="Sprite2D" parent="Lying")[^\n]*\n(?:.+\n)*\n', "", scene, flags=re.M)


def laid(room: str) -> tuple[Path, str]:
    folder = ROOMS / room
    spec = json.loads((folder / f"{room}.dusk.json").read_text(encoding="utf-8"))
    size = json.loads((folder / f"{room}.shape.json").read_text(encoding="utf-8"))["size"]
    path = folder / f"{room}.tscn"
    scene = path.read_text(encoding="utf-8")
    return path, Laid(spec, (size[0], size[1])).lay().into(scene)


def rooms() -> list[str]:
    return sorted(path.parent.name for path in ROOMS.glob("*/*.dusk.json"))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a scene differs")
    parser.add_argument("rooms", nargs="*")
    args = parser.parse_args(argv)
    status = 0
    for room in args.rooms or rooms():
        scene, text = laid(room)
        if not args.check:
            scene.write_text(text, encoding="utf-8")
        elif scene.read_text(encoding="utf-8") != text:
            print(f"{scene.relative_to(gs.ROOT)} differs from its dusk.json: run tools/graveyard_dusk.py {room}", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
