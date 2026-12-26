#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The graveyard's last light (docs/milestones/graveyard.md, "The last light"), as a few pictures every room shares, at 2x
detail (content/rooms/graveyard/dusk/):

- `wood@2x.png`: the wood of giant dead staffs behind the rooms, near, middle and far, and the sky behind them, on one
  sheet; `wood.json` says where each is on it;
- `shade_<head>@2x.png`: the shade a great staff throws over the ground, laid from its foot (the picture's top middle);
- `lane_<name>@2x.png`: a strip of the light that comes through between them, from its top middle;
- `content/props/giant_<head>/giant_<head>@2x.png`: a great staff that stands inside a room;
- `ray_<name>@2x.png`, `ghost_pool@2x.png`: the light of the one staff that still holds some (on the wood's sheet too).

    python3 tools/graveyard_dusk_art.py [name ...]   # writes every file, or these
    python3 tools/graveyard_dusk_art.py --check      # fails when a file differs from what the rules draw

Where each stands in a room is that room's `<room>.dusk.json`, laid by tools/graveyard_dusk.py. A staff here is a broken
staff's own head (tools/graveyard_art.py, `HEADS`) grown tall and seen against the light: nearly one dark, a bone-white line
along what faces up. Python 3.10 and the standard library only.
"""

from __future__ import annotations

import json
import math
import sys
from functools import lru_cache
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import prop_art as pa  # noqa: E402
import shore_paint as paint  # noqa: E402
import sprite_rules as sr  # noqa: E402
from shore_paint import RGB, Noise, Sheet, rgb  # noqa: E402

DUSK = paint.ROOT / "content/rooms/graveyard/dusk"
HEADS = tuple(ga.HEADS)
# How tall a head stands over its shaft's top, in a prop's units.
HEAD_TALL = 19.0


class Rank:
    """How the staffs of one rank of the wood look: the farther, the smaller and the paler."""

    def __init__(self, scale: float, shaft: float, dark: RGB, mid: RGB, rim: RGB) -> None:
        self.scale, self.shaft, self.dark, self.mid, self.rim = scale, shaft, dark, mid, rim


RANKS: dict[str, Rank] = {
    "far": Rank(1.0, 40.0, (66, 42, 96), (82, 54, 112), (138, 100, 172)),
    "mid": Rank(1.5, 50.0, (38, 24, 60), (54, 36, 78), (186, 158, 222)),
    "great": Rank(2.3, 62.0, (18, 12, 32), (38, 26, 56), (240, 230, 255)),
}
# How far a great or a middle staff may lean (radians); a far one stands up.
LEANS: dict[str, float] = {"l": -0.13, "": 0.02, "r": 0.13}


# --- the staffs -----------------------------------------------------------------------------------


@lru_cache(maxsize=None)
def staff(head: str, scale: float, shaft: float, lean: float) -> list[list[str | None]]:
    """A dead staff `shaft` units tall under its head, its head `scale` times a prop's: its pixels, its foot the
    picture's bottom middle."""
    draw, keepsake = ga.HEADS[head]
    tall = shaft + HEAD_TALL * scale
    w = math.ceil(24 * scale + abs(math.sin(lean)) * tall * 1.6) // 2 * 2 + 4
    h = math.ceil(tall) + 4
    parts = [
        sr.rod((0.0, 0.0), (0.0, shaft), scale * 1.9, scale * 2.3, seed=7, **ga.WOOD),  # type: ignore[arg-type]
        *(sr.moved(part, 0.0, 0.0, scale) for part in [*draw(), *ga._burl((0.0, ga.BURL)), *keepsake()]),
    ]
    foot = (w / 2, h - 1.0)
    canvas = sr.draw(ga.about([pa.shifted(part, foot[0], foot[1] - shaft) for part in parts], foot, 0.0, 0.0, lean), w, h)
    return canvas.pixels


def against_light(pixels: list[list[str | None]], rank: Rank, keep: float = 0.05) -> Sheet:
    """`pixels` seen against the light: nearly one dark, its own shades a breath of it, a lit line where it faces up."""
    h, w = len(pixels), len(pixels[0])
    out = Sheet(w // 2, h // 2)
    for y in range(h):
        for x in range(w):
            colour = pixels[y][x]
            if colour is None:
                continue
            if y < 2 or pixels[y - 2][x] is None:
                out.put(x, y, rank.rim)
                continue
            own = rgb(colour)
            grey = min(1.0, sum(own) / 765.0 * 2.2)
            out.put(x, y, tuple(min(255, round(d + (m - d) * grey + c * keep)) for d, m, c in zip(rank.dark, rank.mid, own)))  # type: ignore[arg-type]
    return out


def snapped() -> list[list[str | None]]:
    """A great staff broken off halfway up: its shaft, a band, its splinters."""
    scale, w, h = 2.6, 28, 60
    parts = [
        ga._splinters(w / 2 - 5.4, w / 2 + 5.4, 14.0, -11.0, 3),
        sr.rod((w / 2, 14.0), (w / 2, h), scale * 2.0, scale * 2.3, seed=9, **ga.WOOD),  # type: ignore[arg-type]
        *(pa.shifted(sr.moved(part, 0.0, 0.0, scale), w / 2, 8.0) for part in ga._band(9.0, "Stone")),
    ]
    return sr.draw(parts, w, h).pixels


def tree() -> list[list[str | None]]:
    """The graveyard's bare tree (tools/graveyard_art.py), grown."""
    scale = 1.25
    w, h = math.ceil(ga.TREE_W * scale) // 2 * 2, math.ceil(ga.TREE_H * scale)
    return sr.draw([sr.moved(part, 0.0, 0.0, scale) for part in ga.bare_tree()], w, h).pixels


def roof() -> list[list[str | None]]:
    """The gravedigger's hut: a sagging roof, a crooked chimney, one side propped by a staff."""
    wood = dict(material="Wood", surface="grain")
    parts = [
        sr.poly([(62.0, 6.0), (72.0, 4.0), (73.0, 34.0), (62.0, 34.0)], material="Stone", surface="speckle"),
        sr.poly([(16.0, 44.0), (84.0, 44.0), (82.0, 80.0), (19.0, 80.0)], seed=3, **wood),  # type: ignore[arg-type]
        sr.poly([(6.0, 48.0), (34.0, 14.0), (44.0, 12.0), (56.0, 17.0), (94.0, 50.0), (88.0, 53.0), (46.0, 24.0), (12.0, 53.0)], seed=4, **wood),  # type: ignore[arg-type]
        sr.poly([(18.0, 47.0), (46.0, 22.0), (82.0, 47.0)], seed=5, **wood),  # type: ignore[arg-type]
        sr.rod((98.0, 80.0), (86.0, 40.0), 2.6, 2.2, seed=6, **ga.WOOD),  # type: ignore[arg-type]
    ]
    return sr.draw(parts, 100, 80).pixels


# What stands in the great rank and is no staff of a head's own, by its name in a room's file.
FALLING = 0.62
OTHERS: dict[str, Callable[[], list[list[str | None]]]] = {
    "snapped": snapped,
    "tree": tree,
    "roof": roof,
    # Two that fell against a neighbour, one each way.
    "star_falling_l": lambda: staff("star", RANKS["great"].scale, RANKS["great"].shaft, -FALLING),
    "ring_falling_r": lambda: staff("ring", RANKS["great"].scale, RANKS["great"].shaft, FALLING),
}

# The one staff that still holds a light: a giant, lit from its own head.
GHOST_SCALE, GHOST_SHAFT, GHOST_LEAN = 4.2, 58.0, 0.1


def ghost_staff() -> Sheet:
    """The giant of the fountain: its eyes shut, its ring broken, lit from inside it."""
    pixels = staff("ring", GHOST_SCALE, GHOST_SHAFT, GHOST_LEAN)
    h, w = len(pixels), len(pixels[0])
    out = Sheet(w // 2, h // 2)
    # The light in the ring, in the picture's pixels.
    lx, ly = w / 2 + math.sin(GHOST_LEAN) * (GHOST_SHAFT + 8.4 * GHOST_SCALE) * 2, h - math.cos(GHOST_LEAN) * (GHOST_SHAFT + 8.4 * GHOST_SCALE) * 2
    for y in range(h):
        for x in range(w):
            colour = pixels[y][x]
            if colour is None:
                continue
            far = math.hypot(x - lx, y - ly)
            # Its near side faces the light: an edge towards it is lit, the rest falls off with the way from it.
            tx, ty = round(x + (lx - x) / max(far, 1.0) * 2.4), round(y + (ly - y) / max(far, 1.0) * 2.4)
            edge = 0 <= ty < h and 0 <= tx < w and pixels[ty][tx] is None
            share = max(0.0, 1.0 - far / 250.0)
            grey = min(1.0, sum(rgb(colour)) / 765.0 * 2.2)
            base = [d + (m - d) * grey * (0.35 + 0.65 * share) for d, m in zip((22, 22, 28), (150, 158, 124))]
            if far < 21 and grey < 0.9:
                base = list(GHOST)
            elif edge:
                base = [b + (g - b) * (0.25 + 0.7 * share) for b, g in zip(base, GHOST)]
            out.put(x, y, tuple(round(v) for v in base))  # type: ignore[arg-type]
    return out


def halo(size: int) -> Sheet:
    """The light round the ghost staff's head, in the air behind it."""
    out = Sheet(size, size)
    for y in range(out.h):
        for x in range(out.w):
            near = max(0.0, 1.0 - math.hypot(x + 0.5 - size, y + 0.5 - size) / size)
            alpha = _step(math.floor(near ** 2.2 * 30) / 30 * 0.85)
            if alpha:
                out.put(x, y, GHOST, alpha)
    return out


def standing(head: str, rank: str, lean: str = "") -> Sheet:
    at = RANKS[rank]
    return against_light(staff(head, at.scale, at.shaft, LEANS[lean]), at)


# --- the sky --------------------------------------------------------------------------------------

SKY_HIGH = 125
# The sky's middle piece goes on beside itself, as wide as an end.
SKY_WIDE = 128
SKY: tuple[tuple[float, RGB], ...] = (
    (0.0, (226, 74, 88)), (0.07, (178, 46, 88)), (0.17, (124, 58, 142)), (0.4, (84, 48, 128)), (0.7, (42, 28, 78)), (1.0, (18, 12, 38)))


def _between(stops: tuple[tuple[float, RGB], ...], t: float) -> RGB:
    for (a, first), (b, last) in zip(stops, stops[1:]):
        if t <= b:
            share = max(0.0, (t - a) / (b - a))
            return tuple(round(p + (q - p) * share) for p, q in zip(first, last))  # type: ignore[return-value]
    return stops[-1][1]


def sky(side: int) -> Sheet:
    """The last light over the ground: red at its foot, violet, gone in the dark above, and at its left (`side` -1) or
    right (1) end. The middle piece (0) and the ends go on into each other."""
    sheet, noise = Sheet(SKY_WIDE, SKY_HIGH), Noise(6)
    for y in range(sheet.h):
        for x in range(sheet.w):
            # Long streaks, the same again every piece.
            streak = noise.deep(x / sheet.w * 4.0, y / 8.0, 2) - 0.5
            t = min(1.0, max(0.0, (sheet.h - y) / sheet.h + streak * 0.22))
            t = math.floor(t * 26 + ((x // 2 + y // 2) % 2) * 0.5) / 26
            ends = 1.0 if side == 0 else (x if side < 0 else sheet.w - 1 - x) / sheet.w
            alpha = round(255 * min(1.0, (1.0 - t) * 1.5) * ends ** 1.3 / 6) * 6
            if alpha > 0:
                sheet.put(x, y, _between(SKY, t), min(255, alpha))
    return sheet


# --- the sheet of the wood --------------------------------------------------------------------------

SHEET_WIDE = 512


def _wood_pieces() -> dict[str, Sheet]:
    pieces = {f"sky_{name}": sky(side) for name, side in (("left", -1), ("middle", 0), ("right", 1))}
    for head in HEADS:
        for lean in LEANS:
            pieces[f"great_{head}{'_' + lean if lean else ''}"] = standing(head, "great", lean)
        for lean in ("l", "r"):
            pieces[f"mid_{head}_{lean}"] = standing(head, "mid", lean)
        pieces[f"far_{head}"] = standing(head, "far")
    for name, draw in OTHERS.items():
        pieces[f"great_{name}"] = against_light(draw(), RANKS["great"])
    pieces["ghost"] = ghost_staff()
    pieces["ghost_halo"] = halo(120)
    return pieces


def _trimmed(sheet: Sheet) -> tuple[Sheet, int]:
    """`sheet` without its clear columns (whole units of them), and where its foot, its bottom middle, is from its left."""
    held = [x for x in range(sheet.w) if any(sheet.pixels[y * sheet.w + x][3] for y in range(sheet.h))]
    left, right = held[0] // 2 * 2, held[-1] // 2 * 2 + 2
    out = Sheet((right - left) // 2, sheet.h // 2)
    for i in range(len(out.pixels)):
        out.pixels[i] = sheet.pixels[i // out.w * sheet.w + left + i % out.w]
    return out, sheet.w // 2 - left


@lru_cache(maxsize=None)
def _wood() -> tuple[Sheet, dict[str, list[int]]]:
    """The sheet, and where each piece is on it (its pixels: x, y, wide, high, and its foot from its left). Two clear
    pixels between them."""
    pieces: dict[str, Sheet] = {}
    feet: dict[str, int] = {}
    for name, whole in _wood_pieces().items():
        pieces[name], feet[name] = (whole, whole.w // 2) if name.startswith("sky") else _trimmed(whole)
    places: dict[str, list[int]] = {}
    x = y = row = 0
    for name in sorted(pieces, key=lambda name: (-pieces[name].h, name)):
        piece = pieces[name]
        if x + piece.w > SHEET_WIDE * 2:
            x, y, row = 0, y + row + 2, 0
        places[name] = [x, y, piece.w, piece.h, feet[name]]
        x, row = x + piece.w + 2, max(row, piece.h)
    sheet = Sheet(SHEET_WIDE, math.ceil((y + row) / 2))
    for name, (at_x, at_y, w, _, _) in places.items():
        for i, pixel in enumerate(pieces[name].pixels):
            sheet.pixels[(at_y + i // w) * sheet.w + at_x + i % w] = pixel
    return sheet, places


def wood() -> Sheet:
    return _wood()[0]


def wood_places() -> str:
    """`wood.json`: where each piece is on the sheet."""
    rows = ",\n".join(f"\t{json.dumps(name)}: {json.dumps(at)}" for name, at in sorted(_wood()[1].items()))
    return "{\n" + rows + "\n}\n"


# --- light and shade on the ground -------------------------------------------------------------------

SHADE: RGB = (16, 8, 28)
LIGHT: RGB = (186, 160, 232)
GHOST: RGB = (226, 240, 200)
LIFT: RGB = (124, 98, 146)


def _step(alpha: float, by: int = 6) -> int:
    """An alpha (0 to 1) in steps, so a picture packs small."""
    return min(255, round(alpha * 255 / by) * by)


def shade(pixels: list[list[str | None]], long: float, spread: float, strength: float) -> Sheet:
    """The shade of the thing `pixels` laid down the picture from its foot, `long` times as long as it is tall and `spread`
    wider at its end, thinning out towards it."""
    tall, across = len(pixels), len(pixels[0])
    out = Sheet(math.ceil(across * (1 + spread) / 2) + 1, math.ceil(tall * long / 2))
    for y in range(out.h):
        along = y / out.h
        row = pixels[min(tall - 1, max(0, tall - 1 - int(along * tall)))]
        alpha = _step(strength * (1.0 - 0.45 * along) * min(1.0, (1.0 - along) * 12))
        for x in range(out.w):
            # A twig's width more each side: what is thin throws a shade one still sees.
            u = (x + 0.5 - out.w / 2) / (1 + spread * along) + across / 2
            if any(0 <= int(u + by) < across and row[int(u + by)] is not None for by in (-1.5, 0.0, 1.5)):
                out.put(x, y, SHADE, alpha)
    return out


def lane(wide: float, long: float, spread: float, strength: float, seed: int, colour: RGB = LIGHT, fall: float = 1.5) -> Sheet:
    """A strip of light from its top middle, `wide` across where it begins and `spread` times wider at its end: bright in a
    few long streaks of its own, soft at both sides, spent at its end."""
    out, noise = Sheet(math.ceil(wide * (1 + spread)), math.ceil(long)), Noise(seed)
    for y in range(out.h):
        along = y / out.h
        half = wide * (1 + spread * along)
        fade = (1.0 - along) ** fall * min(1.0, 0.25 + along * 10)
        for x in range(out.w):
            side = (x + 0.5 - out.w / 2) / half
            if abs(side) >= 1.0:
                continue
            streak = 0.45 + 0.75 * paint.smooth(0.3, 0.62, noise.deep(side * wide / 13.0 + 7.0, along * 0.7, 2))
            alpha = _step(min(1.0, strength * fade * paint.smooth(1.0, 0.72, abs(side)) * streak))
            if alpha:
                out.put(x, y, colour, alpha)
    return out


def pool(rx: int, ry: int) -> Sheet:
    """The ghost light on the ground right under its staff: soft, round its middle."""
    out = Sheet(rx * 2, ry * 2)
    for y in range(out.h):
        for x in range(out.w):
            near = max(0.0, 1.0 - math.hypot((x + 0.5) / rx / 2 - 1, (y + 0.5) / ry / 2 - 1))
            alpha = _step(0.5 * paint.smooth(0.0, 1.0, near))
            if alpha:
                out.put(x, y, GHOST, alpha)
    return out


def lift(rx: int, ry: int, strength: float) -> Sheet:
    """What is left of the day on open ground: a wide even patch a little paler than the floor, with no edge one sees, so
    small brown bodies stand out in a room's darkest middle."""
    out = Sheet(rx * 2, ry * 2)
    for y in range(out.h):
        for x in range(out.w):
            near = 1.0 - math.hypot((x + 0.5) / rx / 2 - 1, (y + 0.5) / ry / 2 - 1)
            alpha = _step(strength * paint.smooth(0.0, 0.6, near), 3)
            if alpha:
                out.put(x, y, LIFT, alpha)
    return out


# --- the giants inside -------------------------------------------------------------------------------

# The heads of the great staffs that stand in a room, in a bay of its edge (content/props/giant_<head>/).
GIANTS = ("crook", "moon", "ring", "star")
GIANT_WIDE = 104
# Half as tall again as the great ones behind it and with more of its own colours: it stands nearer.
GIANT = Rank(3.9, 84.0, (26, 18, 42), (104, 82, 118), (250, 242, 255))


def giant(head: str) -> Sheet:
    """A giant staff in the heap of earth it was planted in, its foot the picture's bottom middle, 4 units up."""
    own = staff(head, GIANT.scale, GIANT.shaft, 0.0)
    rows: list[list[str | None]] = [[None] * (GIANT_WIDE * 2) for _ in range(len(own) + 8)]
    left = GIANT_WIDE - len(own[0]) // 2
    for y, line in enumerate(own):
        rows[y][left: left + len(line)] = line
    h = len(rows) // 2
    heap = sr.draw(ga._earth(GIANT_WIDE / 2, h - 0.5, 24.0, 12.0, 90 + len(head)), GIANT_WIDE, h).pixels
    for y, line in enumerate(heap):
        for x, colour in enumerate(line):
            rows[y][x] = colour if colour is not None else rows[y][x]
    out = against_light(rows, GIANT, 0.16)
    # The light behind it takes its sides too, two pixels wide.
    for y, line in enumerate(rows):
        for x, colour in enumerate(line):
            if colour is not None and any(not 0 <= x + by < len(line) or line[x + by] is None for by in (-2, -1, 1, 2)):
                r, g, b, _ = out.pixels[y * out.w + x]
                out.put(x, y, tuple(round(c + (edge - c) * 0.55) for c, edge in zip((r, g, b), GIANT.rim)))  # type: ignore[arg-type]
    return out


# How high (units) a giant's foot stands: past the bay's edge behind it, and no higher than a tree in front of a body.
STUMP = 60


def stump(head: str) -> Sheet:
    """What stands in the room of a giant: its foot, broken off. The rest of it is behind the floor (tools/graveyard_dusk.py,
    `giant`), and gone where the room is laid upside down."""
    whole = giant(head)
    out = Sheet(whole.w // 2, STUMP)
    top = whole.h - out.h
    splinters = Noise(60 + len(head))
    cut = [round(9 * splinters.deep(x / 3.0, 0.5, 2)) for x in range(out.w)]
    for y in range(out.h):
        for x in range(out.w):
            r, g, b, a = whole.pixels[(y + top) * whole.w + x]
            if a and y >= cut[x]:
                out.put(x, y, (r, g, b), a)
    return out


# --- running it -------------------------------------------------------------------------------------


def looks() -> dict[Path, Callable[[], Sheet]]:
    """Every picture drawn here."""
    found: dict[Path, Callable[[], Sheet]] = {DUSK / "wood@2x.png": wood}
    great = RANKS["great"]
    for head in HEADS:
        found[DUSK / f"shade_{head}@2x.png"] = lambda head=head: shade(staff(head, great.scale, great.shaft, 0.0), 2.7, 0.5, 0.72)  # type: ignore[misc]
    for name, draw in OTHERS.items():
        found[DUSK / f"shade_{name}@2x.png"] = lambda draw=draw: shade(draw(), 2.4, 0.5, 0.72)  # type: ignore[misc]
    found[DUSK / "lane_thin@2x.png"] = lambda: lane(17.0, 430.0, 0.9, 0.6, 11)
    found[DUSK / "lane_wide@2x.png"] = lambda: lane(38.0, 520.0, 0.9, 0.62, 12)
    found[DUSK / "lane_broad@2x.png"] = lambda: lane(76.0, 560.0, 0.9, 0.6, 13)
    # For the far end of a big room: narrower, and not spent before it is there.
    found[DUSK / "lane_long@2x.png"] = lambda: lane(30.0, 600.0, 1.1, 0.5, 14, LIGHT, 0.6)
    found[DUSK / "ray_thin@2x.png"] = lambda: lane(9.0, 440.0, 4.4, 0.7, 21, GHOST, 1.2)
    found[DUSK / "ray_wide@2x.png"] = lambda: lane(15.0, 520.0, 5.4, 0.74, 22, GHOST, 1.25)
    found[DUSK / "ghost_pool@2x.png"] = lambda: pool(150, 84)
    found[DUSK / "lift@2x.png"] = lambda: lift(150, 85, 0.36)
    for head in GIANTS:
        found[ga.PROPS / f"giant_{head}/giant_{head}@2x.png"] = lambda head=head: giant(head)  # type: ignore[misc]
        found[ga.PROPS / f"giant_{head}/giant_{head}_stump@2x.png"] = lambda head=head: stump(head)  # type: ignore[misc]
    return found


def main(argv: list[str] | None = None) -> int:
    status = paint.run("graveyard_dusk_art", looks(), __doc__ or "", argv)
    asked = sys.argv[1:] if argv is None else argv
    names = DUSK / "wood.json"
    if "--check" in asked:
        if not names.exists() or names.read_text(encoding="utf-8") != wood_places():
            print("content/rooms/graveyard/dusk/wood.json differs from what tools/graveyard_dusk_art.py writes", file=sys.stderr)
            status = 1
    elif not [name for name in asked if name != "wood"]:
        names.write_text(wood_places(), encoding="utf-8")
    return status


if __name__ == "__main__":
    sys.exit(main())
