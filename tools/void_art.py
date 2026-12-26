#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The hub's deep void (hub awakening HA6, docs/milestones/hub-awakening.md, "The void"): the
pictures of its far layers, drawn at 2x detail from their own rules, each a `Parallax2D` layer of
content/rooms/hub/hub.tscn, farthest first:

- `void_stars@2x.png`: **far stars**, the farthest layer and the void's own dark (the outline's
  black, opaque): one-pixel dots in the void's cool colours (Stone's shadow and base, a fleck of
  Mana's and Void's shadow), a few brighter crosses. A tile of `STARS` art pixels that repeats with
  no seam (a dot near an edge is drawn again from the other side), so the layer reaches past the
  room by its scroll at the cost of one tile.
- `void_ring@2x.png`: **the huge slow shapes**: one quarter of a colossal rune ring (`RING`
  across), its corner the ring's middle; the scene lays it four times, flipped, for each of the two
  rings. Two lines and a hair line in Stone's shadow, barely lighter than the void. Only the lines
  are baked (a circle looks the same however it turns); the glyphs that turn with it are
  `void_glyphs@2x.png`, placed round it a step at a time by Feel (gameplay/feel/hub_void.gd).
- `void_glyphs@2x.png`: the rings' glyphs, `GLYPHS` of the island's runes (tools/room_art.py's
  `RUNES`) drawn large in Stone's shadow, a strip of `GLYPH` art pixels a glyph.
- `void_debris@2x.png`: **far debris**: slabs of rock floating in the void, at several sizes
  (smaller the farther), each its top face of Stone lit from the top-left, a thin rim of one of the
  coast's colours round it and its broken rock face hanging under it into the dark; an atlas the
  scene's sprites take regions of (`SLABS`, their rects), and what fell past the island (`DRIFTERS`).
- `void_motes_mask.png` (never drawn): where the near layer's motes (`content/motes/void_deep.tres`)
  leave from: every `MASK_CELL` world units of the room with no pixel of the island (its baked
  floor and the rock face under it, art/grounds/hub/) within `MASK_MARGIN`, so no mote of the void
  drifts over the island.

Every pixel is a palette colour, fully clear or opaque; nothing fades. Each picture stays far under
1 MB (tests/content/rooms/test_hub_void.gd holds it, and the layers' rates and reach).

    tools/void_art.py           # writes every file
    tools/void_art.py --check   # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from room_art import RUNES  # noqa: E402
from sprite_rules import GAME_RAMPS, OUTLINE, PALETTE  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "art" / "tilesets" / "hub"
FLOOR = ROOT / "art" / "grounds" / "hub" / "hub_ground_floor.png"
UNDER = ROOT / "art" / "grounds" / "hub" / "hub_ground_under@2x.png"

STONE_SHADOW, STONE_BASE, STONE_LIGHT = PALETTE["Stone"]
MANA_SHADOW = PALETTE["Mana"][0]
VOID_SHADOW = PALETTE["Void"][0]
BONE_SHADOW = PALETTE["Bone"][0]

# The far stars' tile (art pixels a side), its dots and its crosses.
STARS = 1024
STAR_DOTS = 1800
STAR_CROSSES = 52
STAR_BRIGHT = 16
STAR_SEED = 61

# The colossal ring: its quarter's side (art pixels; the ring is twice that across, 1200 world
# units) and its lines (radii in art pixels, from the middle: [inner, outer)).
RING = 1200
RING_LINES = ((1186.0, 1189.0), (1132.0, 1134.0), (1096.0, 1097.0))
# Where its glyphs stand (art pixels from the middle; gameplay/feel/hub_void.gd reads the scene's).
RING_GLYPHS_AT = 1160.0

# The glyphs: how many (of room_art's runes), each a square of GLYPH art pixels, PER_UNIT art pixels
# a rune unit, a stroke HALF_STROKE art pixels either side of its line.
GLYPHS = 8
GLYPH = 24
PER_UNIT = 6.0
HALF_STROKE = 1.0

# The slabs: [width, height of the top face, depth of its rock face] in art pixels, largest first,
# and the coast colour of each one's rim. Laid in one row, a pixel apart.
SLABS = (
    (168, 86, 64, "Ice"),
    (132, 68, 52, "Void"),
    (104, 54, 42, "Arc"),
    (84, 44, 34, "Fire"),
)
# Then what fell past the island and never landed (tools/hub_art.py's things, by name: a door, a chair, a
# hat, a book), each a shade darker than on the island, for it is far off.
DRIFTERS = ("door", "chair", "hat", "book")
SLAB_SEED = 29
SLAB_GAP = 2

# The motes' mask: one pixel every MASK_CELL world units of the room, lit off the island grown by
# MASK_MARGIN world units (a mote of the void rises and drifts about 20 in its life).
MASK_CELL = 4
MASK_MARGIN = 32.0


def stars() -> Canvas:
    """The far stars: an opaque tile of the void's dark, its dots and crosses repeating with no seam."""
    canvas = Canvas(STARS, STARS)
    canvas.pixels = [[OUTLINE] * STARS for _ in range(STARS)]
    rng = random.Random(STAR_SEED)

    def put(x: int, y: int, colour: str) -> None:
        canvas.pixels[y % STARS][x % STARS] = colour

    for _ in range(STAR_DOTS):
        roll = rng.random()
        colour = STONE_SHADOW if roll < 0.32 else STONE_BASE if roll < 0.8 else STONE_LIGHT if roll < 0.9 else MANA_SHADOW if roll < 0.96 else VOID_SHADOW
        put(rng.randrange(STARS), rng.randrange(STARS), colour)
    for k in range(STAR_CROSSES):
        x, y = rng.randrange(STARS), rng.randrange(STARS)
        bright = k < STAR_BRIGHT
        put(x, y, BONE_SHADOW if bright else STONE_LIGHT)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            put(x + dx, y + dy, STONE_LIGHT if bright else STONE_BASE)
        if bright:
            for dx, dy in ((2, 0), (-2, 0), (0, 2), (0, -2)):
                put(x + dx, y + dy, STONE_SHADOW)
    return canvas


def ring() -> Canvas:
    """A quarter of the colossal ring, its corner (0, 0) the ring's middle: its lines in Stone's shadow."""
    canvas = Canvas(RING, RING)
    low = min(inner for inner, _ in RING_LINES)
    for y in range(RING):
        fy = (y + 0.5) ** 2
        row = canvas.pixels[y]
        # Only the columns near the lines (the rest of the quarter is clear).
        start = int(math.sqrt(max(0.0, low * low - fy))) - 1 if fy < low * low else 0
        for x in range(max(0, start), RING):
            r = math.sqrt((x + 0.5) ** 2 + fy)
            if r >= RING_LINES[0][1]:
                break
            if any(inner <= r < outer for inner, outer in RING_LINES):
                row[x] = STONE_SHADOW
    return canvas


def _segment(px: float, py: float, a: tuple[float, float], b: tuple[float, float]) -> float:
    ax, ay = a
    bx, by = b
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0.0 if length == 0.0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def glyphs() -> Canvas:
    """The rings' glyphs: the first GLYPHS of the island's runes, large, in Stone's shadow, a strip."""
    canvas = Canvas(GLYPH * GLYPHS, GLYPH)
    middle = GLYPH * 0.5
    for k in range(GLYPHS):
        strokes = RUNES[k]
        for y in range(GLYPH):
            for x in range(GLYPH):
                px = (x + 0.5 - middle) / PER_UNIT
                py = (y + 0.5 - middle) / PER_UNIT
                for line in strokes:
                    if any(_segment(px, py, line[i], line[i + 1]) * PER_UNIT <= HALF_STROKE for i in range(len(line) - 1)):
                        canvas.pixels[y][k * GLYPH + x] = STONE_SHADOW
                        break
    return canvas


def slab_rects() -> list[tuple[int, int, int, int]]:
    """Each slab's rect in the debris atlas (x, y, width, height), in SLABS' order."""
    rects = []
    x = 0
    for width, top, depth, _ in SLABS:
        rects.append((x, 0, width + 2, top + depth + 2))
        x += width + 2 + SLAB_GAP
    for name in DRIFTERS:
        thing = _drifter(name)
        rects.append((x, 0, thing.width, thing.height))
        x += thing.width + SLAB_GAP
    return rects


def _drifter(name: str) -> Canvas:
    import hub_art
    import sprite_rules as sr

    parts, w, h = {"door": (hub_art.door(), 24, 44), "chair": (hub_art.lost(2), 24, 24), "hat": (hub_art.lost(0), 24, 24),
                   "book": (hub_art.book("Leaf"), 24, 18)}[name]
    darker = {shades[i]: shades[max(0, i - 1)] for shades in GAME_RAMPS for i in range(3)}
    canvas = sr.draw(parts, w, h)
    canvas.pixels = [[darker.get(c, c) for c in row] for row in canvas.pixels]
    return canvas


def _slab_top(width: int, top: int, rng: random.Random) -> list[list[bool]]:
    """A slab's top face: a rough oval `width` by `top`, its edge broken in a few bays and points."""
    waves = [(rng.randrange(3, 7), rng.uniform(0.04, 0.09), rng.uniform(0.0, math.tau)) for _ in range(3)]
    cx, cy = width * 0.5, top * 0.5
    face = [[False] * width for _ in range(top)]
    for y in range(top):
        for x in range(width):
            dx, dy = (x + 0.5 - cx) / cx, (y + 0.5 - cy) / cy
            angle = math.atan2(dy, dx)
            reach = 0.96 + sum(amount * math.sin(k * angle + phase) for k, amount, phase in waves)
            face[y][x] = dx * dx + dy * dy <= reach * reach
    return face


def debris() -> Canvas:
    """The slabs: each a lit top face with a rim of its coast colour and its rock face hanging under it."""
    rects = slab_rects()
    height = max(h for _, _, _, h in rects)
    canvas = Canvas(rects[-1][0] + rects[-1][2], height)
    rng = random.Random(SLAB_SEED)
    for (ox, oy, _, _), (width, top, depth, coast) in zip(rects, SLABS):
        face = _slab_top(width, top, rng)
        rim_base, rim_shadow = PALETTE[coast][1], PALETTE[coast][0]
        filled = [[False] * (width + 2) for _ in range(top + depth + 2)]

        def set_pixel(x: int, y: int, colour: str) -> None:
            canvas.pixels[oy + 1 + y][ox + 1 + x] = colour
            filled[1 + y][1 + x] = True

        # The rock face: under each column of the top face, hanging down and narrowing to a jagged keel.
        for x in range(width):
            column = [y for y in range(top) if face[y][x]]
            if not column:
                continue
            middle = abs(x + 0.5 - width * 0.5) / (width * 0.5)
            hang = max(1, round(depth * (1.0 - middle ** 1.5) * rng.uniform(0.45, 1.0)))
            bottom = column[-1]
            for d in range(1, hang + 1):
                y = bottom + d
                if y >= top + depth:
                    break
                colour = STONE_SHADOW if d <= hang * 0.6 else OUTLINE
                if d == 1 or (x % 5 == 2 and d <= hang * 0.5):
                    colour = STONE_BASE if d == 1 else colour
                set_pixel(x, y, colour)
        # The top face over it: lit from the top-left, shadowed at the bottom-right, its rim in the coast's colour.
        for y in range(top):
            for x in range(width):
                if not face[y][x]:
                    continue

                def out(dx: int, dy: int) -> bool:
                    nx, ny = x + dx, y + dy
                    return not (0 <= nx < width and 0 <= ny < top) or not face[ny][nx]

                if out(-1, 0) or out(0, -1) or out(1, 0) or out(0, 1):
                    colour = rim_base if (out(-1, 0) or out(0, -1)) else rim_shadow
                elif out(-2, 0) or out(0, -2) or out(-3, 0) or out(0, -3):
                    colour = STONE_LIGHT
                elif out(2, 0) or out(0, 2) or out(3, 0) or out(0, 3):
                    colour = STONE_SHADOW
                else:
                    colour = STONE_BASE
                set_pixel(x, y, colour)
        # A one-pixel outline round it all (the void's own dark).
        for y in range(top + depth + 2):
            for x in range(width + 2):
                if filled[y][x]:
                    continue
                if any(0 <= y + dy < top + depth + 2 and 0 <= x + dx < width + 2 and filled[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    canvas.pixels[oy + y][ox + x] = OUTLINE
    for (ox, oy, _, _), name in zip(rects[len(SLABS):], DRIFTERS):
        canvas.blit(_drifter(name), ox, oy)
    return canvas


def _opaque(path: Path):
    """A function telling whether pixel (x, y) of the PNG at `path` (one tools/ground_shape.py wrote:
    indexed or RGBA, filter 0) is drawn, and its size."""
    import struct
    import zlib

    data = path.read_bytes()
    pos = 8
    width = height = kind = 0
    idat = bytearray()
    alpha = b""
    while pos < len(data):
        (length,) = struct.unpack(">I", data[pos:pos + 4])
        chunk = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if chunk == b"IHDR":
            width, height, _, kind = struct.unpack(">IIBB", body[:10])
        elif chunk == b"tRNS":
            alpha = body
        elif chunk == b"IDAT":
            idat += body
    raw = zlib.decompress(bytes(idat))
    per = 1 if kind == 3 else 4
    stride = width * per + 1

    def drawn(x: int, y: int) -> bool:
        value = raw[y * stride + 1 + x * per + (0 if per == 1 else 3)]
        return (alpha[value] if value < len(alpha) else 255) > 0 if per == 1 else value > 0

    return drawn, width, height


def motes_mask() -> Canvas:
    """Where the void's motes leave from: one pixel every MASK_CELL world units of the room, lit where
    no pixel of the island (its floor and the rock face under it) is within MASK_MARGIN."""
    floor, width, height = _opaque(FLOOR)
    under, _, _ = _opaque(UNDER)
    cols, rows = width // MASK_CELL, height // MASK_CELL
    island = [[False] * cols for _ in range(rows)]
    for y in range(0, height, 2):
        for x in range(0, width, 2):
            if floor(x, y) or under(x * 2, y * 2):
                island[y // MASK_CELL][x // MASK_CELL] = True
    reach = math.ceil(MASK_MARGIN / MASK_CELL)
    # Grown by `reach` cells each way (along the rows, then the columns): a square, at least the margin.
    wide = [[any(row[max(0, x - reach):x + reach + 1]) for x in range(cols)] for row in island]
    canvas = Canvas(cols, rows)
    for x in range(cols):
        column = [wide[y][x] for y in range(rows)]
        for y in range(rows):
            if not any(column[max(0, y - reach):y + reach + 1]):
                canvas.pixels[y][x] = STONE_SHADOW
    return canvas


def files() -> dict[Path, bytes]:
    """Every file the rules draw, by path."""
    return {
        OUT / "void_stars@2x.png": stars().png(),
        OUT / "void_ring@2x.png": ring().png(),
        OUT / "void_glyphs@2x.png": glyphs().png(),
        OUT / "void_debris@2x.png": debris().png(),
        OUT / "void_motes_mask.png": motes_mask().png(),
    }


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail when a file differs from what the rules draw")
    args = parser.parse_args(argv)
    stale = []
    for path, data in files().items():
        if args.check:
            if not path.exists() or path.read_bytes() != data:
                stale.append(path.relative_to(ROOT))
        else:
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)} ({len(data)} bytes)")
    if stale:
        print("Stale (run tools/void_art.py): " + ", ".join(str(p) for p in stale))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
