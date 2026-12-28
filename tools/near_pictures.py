# SPDX-License-Identifier: GPL-3.0-or-later
"""The rooms' large pictures loaded only near a view (core/base/near_picture.gd): a room's scene that names one as a
texture of its own holds it in video memory for the whole run, so here each is named by its path in a NearPicture.

    python3 tools/near_pictures.py            rewrite the rooms' scenes
    python3 tools/near_pictures.py --check    only say which scenes hold one (exit 1)

Left as they are: a small picture (LEAST), one that is on its place's shared page (its pixels are read as that is
built, core/loading/shared_page_task.gd), one a sprite repeats, one cut to a region of its own (the graveyard's shades), one of a decal of several plain layers (they are copied
to a page of their own, gameplay/feel/decal_pages.gd), and the hub's (its looks read their pixels).

A room's floor (its ground scene's `Floor`, tools/ground_shape.py) is one of them. The game reads its commonest colours as
a room is entered (RoomBase.floor_shades), with its picture maybe not here, so they are written beside it (COLOURS).
"""
import re
import struct
import sys
import zlib
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROOMS = "content/rooms"
SKIP = ("content/rooms/hub/",)
LEAST = 250_000
# TexturePage.SHARED_WIDEST and SHARED_MOST: a bigger picture is on no page.
WIDEST, MOST = 1024, 512
# A floor's commonest colours, most common first, as RGBA32 (RoomBase.FLOOR_COLOURS_META), those of ArtPixels.SHADES and
# RoomBase.FLOOR_MIN_SHARE; tests/content/rooms/test_floor_colours.gd holds them to the pictures.
COLOURS = "metadata/floor_colours"
SHADES, LEAST_SHARE = 3, 0.01
FLOOR = re.compile(r'(^\[node name="Floor" type="Sprite2D"[^\n]*\]\n(?:[^\n]+\n)*?texture = SubResource\("([^"]+)"\)\n(?:(?!metadata/floor_colours)[^\n]+\n)*)(?:metadata/floor_colours = [^\n]*\n)?', re.M)
SCRIPT_AT = re.compile(r'^\[ext_resource [^\n]*path="res://core/base/near_picture\.gd" id="([^"]+)"\]', re.M)
SCRIPT = '[ext_resource type="Script" path="res://core/base/near_picture.gd" id="near_picture"]'
# A near picture in a scene, whatever the order of its lines (the editor writes the region first).
NEAR = re.compile(r'^\[sub_resource type="AtlasTexture" [^\n]*\n(?=(?:[^\n]+\n)*?path = "res://([^"\n]+)")(?:[^\n]+\n)+', re.M)
REGION = re.compile(r"^region = Rect2\([^)]*\)$", re.M)
TEXTURE = re.compile(r'^\[ext_resource type="Texture2D"[^\n]*?path="res://([^"]+\.png)" id="([^"]+)"\]\n', re.M)


def size_of(path: Path) -> tuple[int, int]:
    """A PNG's width and height."""
    return struct.unpack(">II", path.read_bytes()[16:24])


def off_the_pages(root: Path) -> tuple[str, ...]:
    """The folders whose art no shared page holds (SharedPageTask.SKIP_DIRS)."""
    text = (root / "core/loading/shared_page_task.gd").read_text()
    return tuple(re.findall(r'"res://([^"]+)"', text.split("SKIP_DIRS", 1)[1].split("]", 1)[0]))


def held(text: str, root: Path, off: tuple[str, ...]) -> list[tuple[str, str, int, int]]:
    """The large pictures `text`, a room's scene, holds: (id, path, width, height)."""
    found = []
    for path, at in TEXTURE.findall(text):
        wide, tall = size_of(root / path)
        if wide * tall * 4 < LEAST or not (path.startswith(off) or wide > WIDEST or tall > MOST):
            continue
        uses = re.findall(r'^(.*?) = .*ExtResource\("%s"\)' % re.escape(at), text, re.M)
        if not uses or set(uses) != {"texture"}:
            continue
        # Only a Sprite2D's own texture is worn (GroundArt.paths_of): one that anything else shows as well is left.
        nodes = [node for node in re.split(r"\n(?=\[)", text) if f'ExtResource("{at}")' in node]
        sprites = [node for node in nodes if node.startswith("[node ") and 'type="Sprite2D"' in node.split("\n", 1)[0]]
        if len(sprites) != len(nodes) or text.count(f'ExtResource("{at}")') != len(uses):
            continue
        if not any(repeats(node, at, wide, tall) for node in nodes):
            found.append((at, path, wide, tall))
    return found


def is_paged_decal(text: str) -> bool:
    """Whether `text` is the scene of a decal whose layers DecalPages copies to a page: a plain Node2D over two or more
    pictures with no material and in no group."""
    nodes = [node for node in re.split(r"\n(?=\[)", text) if node.startswith("[node ")]
    if not nodes or 'type="Node2D"' not in nodes[0].split("\n", 1)[0] or "\nscript = " in nodes[0]:
        return False
    plain = [n for n in nodes[1:] if re.search(r"^(texture|sprite_frames) = ", n, re.M) and "groups=" not in n.split("\n", 1)[0] and "\nmaterial = " not in n]
    return len(plain) >= 2


def repeats(node: str, at: str, wide: int, tall: int) -> bool:
    """Whether `node` draws the picture `at` past its edges."""
    if f'texture = ExtResource("{at}")' not in node:
        return False
    region = re.search(r"^region_rect = Rect2\(([^)]*)\)", node, re.M)
    if region is None:
        return False
    x, y, w, h = (float(v) for v in region[1].split(","))
    return x < 0 or y < 0 or x + w > wide or y + h > tall


def resized(text: str, root: Path) -> str:
    """`text` with each near picture's region the size of its file (one drawn again may have another)."""
    def right(found: re.Match[str]) -> str:
        wide, tall = size_of(root / found[1])
        return REGION.sub(f"region = Rect2(0, 0, {wide}, {tall})", found[0])
    return NEAR.sub(right, text)


def rewritten(text: str, root: Path, off: tuple[str, ...]) -> str:
    """`text` with each large picture it holds named by its path, and the size of each so named right."""
    text = resized(text, root)
    large = held(text, root, off)
    if not large:
        return text
    script = SCRIPT_AT.search(text)
    script_id = script[1] if script else "near_picture"
    made = []
    for at, path, wide, tall in large:
        text = re.sub(r'\[ext_resource type="Texture2D"[^\n]* id="%s"\]\n' % re.escape(at), "", text)
        text = text.replace(f'ExtResource("{at}")', f'SubResource("near_{at}")')
        made.append(
            f'[sub_resource type="AtlasTexture" id="near_{at}"]\nscript = ExtResource("{script_id}")\n'
            f'path = "res://{path}"\nregion = Rect2(0, 0, {wide}, {tall})\n')
    head = re.split(r"\n(?=\[(?:sub_resource|node))", text, maxsplit=1)
    if script is None:
        head[0] = head[0].rstrip("\n") + "\n" + SCRIPT + "\n"
    return counted(head[0].rstrip("\n") + "\n\n" + "\n".join(made) + "\n" + head[1])


def as_written(png: bytes) -> bool:
    """Whether `png` is one ground_shape.read_png reads: 8 bits, indexed or RGBA, no row filtered."""
    wide, tall, bits, kind = struct.unpack(">IIBB", png[16:26])
    at, packed = 8, b""
    while at < len(png):
        many = struct.unpack(">I", png[at:at + 4])[0]
        packed += png[at + 8:at + 8 + many] if png[at + 4:at + 8] == b"IDAT" else b""
        at += 12 + many
    row = wide * (1 if kind == 3 else 4) + 1
    rows = zlib.decompress(packed)
    return bits == 8 and kind in (3, 6) and len(rows) == row * tall and not any(rows[::row])


def colours_of(path: Path) -> list[int]:
    """The commonest colours of the pixels that show of the picture `path`, as RoomBase.sample_floor counts them."""
    from ground_shape import read_png
    if not as_written(path.read_bytes()):
        raise ValueError(f"{path}: saved by another program than tools/ground_shape.py, which cannot read it: draw it again there")
    counts: dict[int, int] = {}
    for (r, g, b, a), many in Counter(struct.iter_unpack("4B", read_png(path.read_bytes())[2])).items():
        if a >= 128:
            rgba = r << 24 | g << 16 | b << 8 | 0xFF
            counts[rgba] = counts.get(rgba, 0) + many
    top = sorted(counts, key=lambda rgba: -counts[rgba])[:SHADES]
    return [rgba for rgba in top if counts[rgba] >= counts[top[0]] * LEAST_SHARE]


def coloured(text: str, root: Path) -> str:
    """`text` with the colours of its floor beside it, where that is a near picture."""
    def said(found: re.Match[str]) -> str:
        block = re.search(r'^\[sub_resource type="AtlasTexture" id="%s"\]\n(?:[^\n]+\n)*?path = "res://([^"\n]+)"' % re.escape(found[2]), text, re.M)
        if block is None:
            return found[0]
        return f"{found[1]}{COLOURS} = {colours_of(root / block[1])}\n"
    return FLOOR.sub(said, text, count=1)


def lacks_colours(text: str) -> bool:
    """Whether `text`'s floor is a near picture with no colours beside it."""
    found = FLOOR.search(text)
    return found is not None and COLOURS not in found[0]


def counted(scene: str) -> str:
    """`scene` with its header, where it says how many resources it has, right (as the editor writes it)."""
    many = len(re.findall(r"^\[(?:ext|sub)_resource ", scene, re.M)) + 1
    return re.sub(r"(?<=load_steps=)\d+", str(many), scene, count=1)


def is_looked_at(scene: Path, root: Path) -> bool:
    """Whether `scene` is one this tool rewrites: a room's but the hub's."""
    at = str(scene.relative_to(root))
    return at.startswith(ROOMS + "/") and not at.startswith(SKIP)


def scenes(root: Path) -> list[Path]:
    """The scenes this tool rewrites, but the decals' that keep their pictures."""
    found = [p for p in sorted((root / ROOMS).rglob("*.tscn")) if is_looked_at(p, root)]
    return [p for p in found if "decals" not in p.parts or not is_paged_decal(p.read_text())]


def as_committed(scene: Path, text: str, root: Path = ROOT) -> str:
    """`text`, written for `scene` by a tool that knows nothing of near pictures (tools/ground_shape.py), as this one
    leaves it."""
    return coloured(rewritten(text, root, off_the_pages(root)), root) if is_looked_at(scene, root) else text


def main(args: list[str]) -> int:
    off = off_the_pages(ROOT)
    bad = 0
    for scene in scenes(ROOT):
        text = scene.read_text()
        if "--check" in args:
            for _, path, wide, tall in held(text, ROOT, off):
                bad += 1
                print(f"{scene.relative_to(ROOT)}: holds {path} ({wide * tall * 4 / 1e6:.1f} MB) in every run: python3 tools/near_pictures.py")
            if lacks_colours(text):
                bad += 1
                print(f"{scene.relative_to(ROOT)}: its floor's colours are not said: python3 tools/near_pictures.py")
            if resized(text, ROOT) != text:
                bad += 1
                print(f"{scene.relative_to(ROOT)}: a near picture's region is not its file's size: python3 tools/near_pictures.py")
        else:
            new = coloured(rewritten(text, ROOT, off), ROOT)
            if new != text:
                scene.write_text(new)
                print(scene.relative_to(ROOT))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
