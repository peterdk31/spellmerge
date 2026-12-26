#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The crypt's things, drawn at 2x detail from their own shapes (docs/milestones/crypt-looks.md): the
place under the wizard's tower where worn-out staffs and forgotten things were put away.

- **The room's own art** (`art/tilesets/crypt/`): candles in four arrangements and the one flame they
  all burn with (`FLAMES`: where each wick is), skulls, bones and rubble in three drawings each,
  sarcophagi (a sleeper, one opened to put staffs in, one used as a shelf), the workbench and the staff rack that
  take a sarcophagus's place, the fallen column.
- **What tells what the place was**: worn-out staffs in a heap and laid out with their tags, books,
  papers, broken pots; and flat things of the floor, quieter than anything that moves over it (a worn
  runner, a carved ring, a drain, a nest, claw marks, a carved medallion).
- **The props** (`content/props/`): the crypt pillar and three ways its roots come down it (`ROOTS`,
  a layer of their own), the block pillar and the statue that stands for some of them, the
  burial jar in two drawings and the crate, each with every frame of how it breaks. Each stage
  starts on the last frame of the one before (docs/STYLE.md, "Smooth"), and each keeps its frame, its
  feet and the ground it blocks.

Drawn by tools/sprite_rules.py, as tools/prop_art.py and tools/graveyard_art.py draw theirs.

    tools/crypt_art.py             # writes every file
    tools/crypt_art.py --check     # fails when a file differs from what the rules draw
    tools/crypt_art.py candles     # only these (a file's name before its @2x, or a prop's folder)
"""

from __future__ import annotations

import argparse
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from dataclasses import replace
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import prop_art as pa  # noqa: E402
import sprite_rules as sr  # noqa: E402
from graveyard_art import about, dull, tarnished  # noqa: E402
from prop_art import chunk, column, lerp, shifted, spine, tilted  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Hit, Part, ball, box, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

ROOT = sr.ROOT
CRYPT = ROOT / "art/tilesets/crypt"
# The big flat pieces lie with the baked grounds, which the shared texture pages leave off
# (core/loading/shared_page_task.gd): nothing batches with them, and they are too big to carry there.
FLOORS = ROOT / "art/grounds/crypt_floor"
PROPS = ROOT / "content/props"
Point = tuple[float, float]
Look = tuple[Callable[[int], list[Part]], int, int, int, bool]

STONE = dict(material="Tomb", surface="worn", raised=True)
WAX = dict(material="Bone")
BONE = dict(material="Bone", surface="pores")
WOOD = dict(material="Wood", surface="grain")
BOARD = dict(material="Wood", surface="board")
IRON = dict(material="Stone", surface="", raised=True)
ROOT_BARK = dict(material="Oil", surface="grain")
S0, S1, S2 = PALETTE["Tomb"]
B0, B1, B2 = PALETTE["Bone"]
W0, W1, W2 = PALETTE["Wood"]
G0, G1, G2 = PALETTE["Spark"]


def dot(x: float, y: float, colour: str, r: float = 0.3) -> Part:
    return ball((x, y), r, r, colour=colour, seam=False)


def strokes(lines: list[list[Point]], colour: str, r: float = 0.32) -> Part:
    """Thin lines of one colour as one part (carving, cracks), no seam. As `graveyard_art.strokes`,
    each segment filed by the unit cells it crosses, so a floor's worth of carving draws quickly."""
    cells: dict[tuple[int, int], list[tuple[Point, Point]]] = {}
    for points in lines:
        for a, b in zip(points, points[1:]):
            for cx in range(math.floor(min(a[0], b[0]) - r), math.floor(max(a[0], b[0]) + r) + 1):
                for cy in range(math.floor(min(a[1], b[1]) - r), math.floor(max(a[1], b[1]) + r) + 1):
                    cells.setdefault((cx, cy), []).append((a, b))

    def test(x: float, y: float) -> Hit | None:
        for a, b in cells.get((math.floor(x), math.floor(y)), ()):
            dx, dy = b[0] - a[0], b[1] - a[1]
            t = min(1.0, max(0.0, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy or 1e-9)))
            if math.hypot(x - a[0] - dx * t, y - a[1] - dy * t) <= r:
                return Hit((0.0, 0.0, 1.0), 0.0, 0.0)
        return None

    return Part(test, colour=colour, seam=False)


# --- candles ------------------------------------------------------------------------------------
#
# 32 by 32 units, standing on the floor at y 29. Every wick is a place in `FLAMES`; the flame itself
# is one strip (`flame`), a sprite of its own at each wick, so each can lean on its own foot.

FLAME_W, FLAME_H, FLAME_FRAMES = 8, 10, 6
## The flame's foot in its frame.
FLAME_FOOT: Point = (4.0, 9.0)
FLAMES: dict[str, list[Point]] = {
    "candles": [(9.6, 12.6), (16.4, 17.0), (22.6, 20.6)],
    "candles_stand": [(6.4, 8.0), (16.0, 4.6), (25.6, 8.0)],
    "candles_skull": [(14.2, 11.4), (24.0, 21.0), (6.6, 22.6)],
    "candles_stubs": [(8.4, 21.6), (14.6, 18.0), (21.4, 20.2), (25.6, 24.2)],
}


def _candle(cx: float, top: float, foot: float, r: float, seed: int, lean: float = 0.0) -> list[Part]:
    """A tallow candle: its hollow top lit through from inside, runs of wax down it, one long."""
    side = 1.0 if seed % 2 == 0 else -1.0
    return [
        rod((cx + lean, top + 0.9), (cx, foot), r, r + 0.25, seed=seed, **WAX),  # type: ignore[arg-type]
        rod((cx + lean + side * (r - 0.3), top + 1.2), (cx + side * r, top + 4.0 + seed % 3), 0.55, 0.75, seam=False, **WAX),  # type: ignore[arg-type]
        rod((cx + lean - side * (r - 0.5), top + 1.2), (cx - side * (r - 0.1), top + 2.6), 0.5, 0.6, seam=False, **WAX),  # type: ignore[arg-type]
        ball((cx + lean, top + 0.9), r, 0.85, colour=G2, seam=False),
        ball((cx + lean, top + 1.1), r * 0.55, 0.45, colour=G1, seam=False),
        rod((cx + lean, top + 0.9), (cx + lean, top), 0.3, colour=OUTLINE, seam=False),
    ]


def _wax_pool(cx: float, y: float, rx: float, ry: float) -> list[Part]:
    """Wax run out over the floor: a low flat pool, its near edge a shade down."""
    return [
        ball((cx, y), rx, ry, lean=0.35, **WAX),  # type: ignore[arg-type]
        ball((cx - rx * 0.62, y + ry * 0.45), rx * 0.42, ry * 0.7, lean=0.3, seam=False, **WAX),  # type: ignore[arg-type]
        ball((cx + rx * 0.7, y + ry * 0.35), rx * 0.36, ry * 0.65, lean=0.3, seam=False, **WAX),  # type: ignore[arg-type]
    ]


def candles() -> list[Part]:
    """Three candles burnt down to different heights on a chipped slab, stuck there by their wax."""
    return [
        poly([(3.6, 26.4), (6.0, 24.8), (26.4, 24.8), (28.6, 26.6), (28.4, 29.6), (24.0, 30.4), (6.4, 30.4), (3.4, 29.2)], bevel=0.9, seed=11, **STONE),  # type: ignore[arg-type]
        strokes([[(5.2, 27.8), (12.0, 28.2), (19.0, 27.8), (27.0, 28.0)]], S0, 0.28),
        *_wax_pool(15.8, 26.4, 9.6, 1.7),
        rod((20.0, 27.0), (20.4, 29.6), 0.7, 0.9, seam=False, **WAX),  # type: ignore[arg-type]
        *_candle(9.6, 12.6, 26.0, 2.2, 2),
        *_candle(16.4, 17.0, 26.6, 2.0, 5, 0.2),
        *_candle(22.6, 20.6, 26.4, 1.8, 4),
    ]


def candles_stand() -> list[Part]:
    """A tall iron candlestand, its three arms bent by age, a stub in each cup, wax hung from them."""
    arm = dict(IRON, seam=False)
    parts: list[Part] = [
        *[rod((16.0, 25.0), (x, 29.4), 0.8, 0.6, **IRON) for x in (9.4, 22.8)],  # type: ignore[arg-type]
        rod((16.0, 25.0), (16.2, 30.0), 0.8, 0.7, **IRON),  # type: ignore[arg-type]
        rod((16.0, 9.4), (16.0, 26.0), 0.95, **IRON),  # type: ignore[arg-type]
        ball((16.0, 18.6), 1.8, 1.4, **IRON),  # type: ignore[arg-type]
        spine([(16.0, 19.0), (10.4, 18.8), (7.0, 16.4), (6.4, 13.0)], 0.8, 0.7, **arm),  # type: ignore[arg-type]
        spine([(16.0, 19.0), (21.6, 18.8), (25.0, 16.4), (25.6, 13.0)], 0.8, 0.7, **arm),  # type: ignore[arg-type]
    ]
    for cx, top, foot, seed in ((6.4, 8.0, 12.2, 4), (25.6, 8.0, 12.2, 7), (16.0, 4.6, 9.0, 6)):
        parts += [
            tilted(box(cx - 2.9, foot, cx + 2.9, foot + 1.6, bevel=0.5, corner=0.5, **IRON), 0.0, -0.4),  # type: ignore[arg-type]
            *_candle(cx, top, foot + 0.2, 1.5, seed),
            rod((cx + 1.7, foot + 0.4), (cx + 1.8, foot + 3.4), 0.5, 0.35, seam=False, **WAX),  # type: ignore[arg-type]
        ]
    return parts


def skull_at(cx: float, cy: float, s: float = 1.0, seed: int = 0, jaw: bool = True, turn: float = 0.0) -> list[Part]:
    """A skull three quarters turned: a heavy brow, a cheek, deep sockets, a jaw with gaps in it."""
    dark = dict(colour=OUTLINE, seam=False)
    parts: list[Part] = []
    if jaw:
        parts += [
            poly([(-2.7, 2.2), (2.4, 2.2), (2.2, 4.4), (0.8, 5.2), (-2.0, 5.0)], bevel=0.5, seed=seed + 1, **BONE),  # type: ignore[arg-type]
            strokes([[(-2.4, 3.5), (2.2, 3.5)]], OUTLINE, 0.24),
        ]
    parts += [
        poly([(-3.0, 0.6), (3.2, 0.6), (2.6, 3.2), (-2.4, 3.2)], bevel=0.5, seam=False, seed=seed + 2, **BONE),  # type: ignore[arg-type]
        ball((0.5, -0.9), 4.6, 3.9, lean=0.95, seed=seed, **BONE),  # type: ignore[arg-type]
        ball((-2.0, 0.6), 1.15, 1.2, **dark),  # type: ignore[arg-type]
        ball((1.3, 0.7), 1.25, 1.2, **dark),  # type: ignore[arg-type]
        poly([(-0.9, 2.5), (-0.1, 2.5), (-0.5, 1.4)], bevel=0.0, **dark),  # type: ignore[arg-type]
        strokes([[(-3.4, -0.9), (-1.0, -0.8)], [(0.2, -0.8), (2.8, -0.9)]], B0, 0.28),
        *[rod((x, 3.0), (x, 4.2), 0.22, colour=OUTLINE, seam=False) for x in ((-1.5, -0.4, 0.9) if jaw else ())],
        strokes([[(2.2, -4.2), (2.8, -2.8), (2.1, -1.9)]], B0, 0.26),
    ]
    return [sr.moved(part, cx, cy, s, turn) for part in parts]


def candles_skull() -> list[Part]:
    """Somebody stuck a candle on a skull. It has been here long enough not to mind."""
    return [
        *_wax_pool(14.8, 28.2, 8.6, 1.5),
        *skull_at(14.0, 23.0, 1.15, 21),
        ball((14.2, 18.4), 3.6, 1.3, lean=0.4, seam=False, **WAX),  # type: ignore[arg-type]
        rod((11.4, 18.8), (10.8, 22.2), 0.6, 0.7, seam=False, **WAX),  # type: ignore[arg-type]
        rod((17.4, 18.8), (18.0, 21.0), 0.55, 0.65, seam=False, **WAX),  # type: ignore[arg-type]
        *_candle(14.2, 11.4, 18.2, 1.9, 4),
        *_candle(24.0, 21.0, 28.0, 1.8, 5),
        *_candle(6.6, 22.6, 28.0, 1.6, 6),
    ]


def candles_stubs() -> list[Part]:
    """Four stubs burnt nearly out in one wide spill of wax."""
    return [
        *_wax_pool(16.6, 28.0, 11.6, 2.0),
        *_candle(14.6, 18.0, 27.0, 2.3, 4),
        *_candle(8.4, 21.6, 27.8, 2.0, 7),
        *_candle(21.4, 20.2, 27.8, 2.1, 2),
        *_candle(25.6, 24.2, 28.4, 1.6, 5),
    ]


FLAME_LOOKS: list[tuple[float, float, float]] = [(6.0, 0.0, 1.0), (6.7, 0.25, 0.95), (7.1, 0.5, 0.9), (6.5, 0.2, 0.98), (5.7, -0.25, 1.05), (5.6, -0.35, 1.05)]


def flame(frame: int) -> list[Part]:
    """One candle's flame: an amber tongue, a gold heart, white at its root. Six looks that rise and
    sink into one another."""
    height, lean, fat = FLAME_LOOKS[frame]
    x, foot = FLAME_FOOT

    def tongue(width: float, tall: float, colour: str) -> Part:
        w = width * fat
        return poly([(x - w * 0.5, foot), (x - w, foot - tall * 0.3), (x - w * 0.55, foot - tall * 0.6), (x + lean, foot - tall),
                     (x + w * 0.6, foot - tall * 0.58), (x + w, foot - tall * 0.28), (x + w * 0.5, foot)], bevel=0.0, colour=colour, seam=False)

    return [tongue(1.9, height, PALETTE["Fire"][2]), tongue(1.4, height * 0.78, G1), tongue(0.85, height * 0.5, G2)]


# --- skulls, bones and rubble -------------------------------------------------------------------


def skull() -> list[Part]:
    return skull_at(15.6, 13.6, 1.0, 31, turn=0.08)


def skull_side() -> list[Part]:
    """Rolled onto its side, its jaw a little way off."""
    return [
        *skull_at(14.4, 15.4, 1.0, 34, jaw=False, turn=-1.15),
        poly([(20.0, 17.4), (21.2, 16.6), (24.6, 17.6), (25.2, 19.4), (23.4, 20.0), (20.6, 19.4)], bevel=0.5, seed=35, **BONE),  # type: ignore[arg-type]
        *[dot(x, 17.6, OUTLINE, 0.25) for x in (21.6, 22.8, 24.0)],
    ]


def skull_sunk() -> list[Part]:
    """Half sunk in the dust."""
    return [
        *[ga.clipped(part, lambda _x, y: y < 16.2) for part in skull_at(15.8, 14.4, 1.05, 37, jaw=False)],
        ball((15.8, 16.6), 6.4, 1.4, lean=0.4, colour=S1),
        *[dot(x, y, S2, 0.26) for x, y in ((11.6, 16.4), (14.6, 17.0), (19.4, 16.4))],
    ]


def _bone(a: Point, b: Point, r: float, seed: int) -> list[Part]:
    """A long bone: a waisted shaft, a double knuckle at each end."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy) or 1.0
    px, py = -dy / n, dx / n
    parts = [rod(a, b, r, r * 0.9, seed=seed, **BONE)]  # type: ignore[arg-type]
    for end in (a, b):
        for side in (-1.0, 1.0):
            parts.append(ball((end[0] + px * side * r, end[1] + py * side * r), r * 1.15, r * 1.1, seam=False, seed=seed, **BONE))  # type: ignore[arg-type]
    return parts


def _rib(cx: float, cy: float, r: float, start: float, end: float) -> Part:
    points = [(cx + math.cos(lerp(start, end, i / 7.0)) * r, cy + math.sin(lerp(start, end, i / 7.0)) * r * 0.8) for i in range(8)]
    return spine(points, 0.6, 0.35, **BONE)  # type: ignore[arg-type]


def bone_pile() -> list[Part]:
    return [
        *_bone((4.4, 12.4), (15.6, 8.4), 0.8, 41), _rib(22.6, 12.2, 4.4, 3.4, 5.9), _rib(25.6, 12.6, 4.0, 3.4, 5.7),
        *_bone((8.4, 11.2), (27.6, 12.2), 0.95, 43), *skull_at(12.4, 8.0, 0.8, 45),
    ]


def bone_pile_ribs() -> list[Part]:
    """A rib cage come apart, a thigh bone across it."""
    return [
        *[_rib(9.0 + i * 3.6, 11.6, 5.0 - abs(i - 1.5) * 0.5, 3.3, 5.6) for i in range(4)],
        rod((5.0, 12.2), (23.0, 12.6), 0.8, seed=47, material="Bone", surface="wrap"), *_bone((16.0, 14.0), (28.4, 9.6), 0.85, 48),
    ]


def bone_pile_long() -> list[Part]:
    """Long bones stacked tidily, as someone once did all of them."""
    return [
        *_bone((5.4, 13.0), (15.0, 13.0), 0.9, 51), *_bone((17.4, 13.2), (27.0, 13.0), 0.9, 52), *_bone((8.0, 10.6), (19.0, 10.8), 0.9, 53),
        *_bone((20.0, 10.6), (28.4, 11.4), 0.75, 54), *_bone((10.0, 8.2), (23.0, 8.4), 0.9, 55), *skull_at(16.4, 4.6, 0.7, 56, jaw=False),
    ]


def _rubble(stones: list[tuple[float, float, float, float, float]], chips: list[Point], seed: int) -> list[Part]:
    """Broken stone lying in its own dust."""
    return [
        *[ball((x, y + h * 0.42), w * 0.62, h * 0.3, colour=S0, seam=False) for x, y, w, h, _t in stones],
        *[_block(x, y, w, h, t, seed + i) for i, (x, y, w, h, t) in enumerate(stones)],
        *[chunk(x, y, 1.6, 1.3, 0.4 * i, seed + 20 + i) for i, (x, y) in enumerate(chips)],
    ]


def _block(cx: float, cy: float, w: float, h: float, turn: float, seed: int) -> Part:
    """A lump of broken masonry: a lit top face over a front one, its corners gone."""
    hw, hh = w / 2.0, h / 2.0
    k = min(hw, hh)
    points = [(-hw + k * 0.5, -hh), (hw - k * 0.7, -hh + 0.3), (hw, -hh + k * 0.8), (hw - 0.3, hh - k * 0.3), (hw - k * 0.7, hh), (-hw + k * 0.3, hh - 0.2), (-hw, hh - k * 0.6), (-hw + 0.2, -hh + k * 0.7)]
    return shifted(poly(points, bevel=1.0, cracks=[[(-hw * 0.9, hh * 0.05), (hw * 0.2, hh * 0.15), (hw * 0.9, -hh * 0.1)]], seed=seed, **STONE), cx, cy, turn)  # type: ignore[arg-type]


def rubble() -> list[Part]:
    return _rubble([(9.0, 19.6, 7.4, 5.4, 0.12), (18.0, 22.6, 8.6, 5.6, -0.08), (24.6, 18.4, 5.4, 4.2, 0.3)], [(12.6, 25.0), (26.0, 23.4), (4.4, 22.6)], 61)


def rubble_flag() -> list[Part]:
    """A flagstone broken in three where it fell."""
    def slab(points: list[Point], seed: int) -> list[Part]:
        return [poly([(x, y + 1.4) for x, y in points], bevel=0.4, colour=S0), tilted(poly(points, bevel=0.6, seed=seed, **STONE), 0.0, -0.25)]  # type: ignore[arg-type]
    return [
        *slab([(4.0, 18.0), (12.4, 15.6), (14.4, 19.0), (12.0, 23.4), (5.4, 23.0)], 71),
        *slab([(15.6, 15.4), (24.0, 16.6), (22.6, 20.4), (16.0, 19.4)], 72),
        *slab([(14.4, 22.4), (17.0, 21.0), (24.6, 22.2), (22.0, 26.0), (15.0, 25.8)], 73),
        chunk(27.4, 20.2, 2.2, 1.7, 0.3, 74),
    ]


def rubble_carved() -> list[Part]:
    """A piece of an old frieze: a carved spiral, broken through."""
    return [
        _block(13.6, 20.6, 14.0, 8.8, -0.14, 81),
        strokes([[(9.0 + math.cos(t * 0.55) * (3.0 - t * 0.17) + 4.2, 20.4 + math.sin(t * 0.55) * (2.7 - t * 0.15)) for t in range(16)]], S0, 0.34),
        _block(24.0, 24.0, 6.0, 4.2, 0.3, 82), chunk(5.0, 25.4, 2.2, 1.7, 0.2, 83), chunk(20.0, 27.2, 1.7, 1.3, 0.5, 84),
    ]


# --- worn-out staffs ----------------------------------------------------------------------------


def _staff(head: str, length: float = 20.0) -> list[Part]:
    """A whole staff standing on (0, `length`), its head up: gone dull, a tag tied under its head."""
    draw, _keepsake = ga.HEADS[head]
    return [
        rod((0.0, 0.0), (0.0, length), 1.7, 1.5, seed=90 + len(head), **WOOD),  # type: ignore[arg-type]
        *[tarnished(part) if part.colour is None else part for part in draw()],
        strokes([[(1.4, 6.0), (3.4, 8.0)]], B0, 0.26),
        poly([(2.4, 8.0), (4.8, 7.6), (5.6, 11.0), (3.2, 11.4)], bevel=0.4, **WAX),  # type: ignore[arg-type]
        strokes([[(3.4, 9.0), (4.6, 8.8)], [(3.6, 10.2), (4.8, 10.0)]], W0, 0.22),
    ]


def _laid(head: str, cx: float, cy: float, turn: float, length: float = 20.0, scale: float = 0.72) -> list[Part]:
    """That staff lying with its shaft's middle at (cx, cy), turned by `turn` (0: its head up)."""
    whole = [shifted(part, 0.0, -length / 2.0) for part in _staff(head, length)]
    return [sr.moved(part, cx, cy, scale, turn) for part in whole]


def faded(parts: list[Part]) -> list[Part]:
    """`parts` with their brightest colours a step down: their magic gone, so nothing in the walls
    shines like a shot."""
    down = {ramp[2]: ramp[1] for ramp in PALETTE.values()} | {ramp[1]: ramp[0] for ramp in PALETTE.values()}
    return [replace(part, colour=down.get(part.colour, part.colour)) if part.colour is not None else tarnished(part) for part in parts]


def staff_heap() -> list[Part]:
    """Worn-out staffs put down here in a heap, one new-staff day after another, each with its tag."""
    return [
        ball((28.0, 24.4), 25.0, 4.2, lean=0.2, colour=S0, seam=False),
        *_laid("moon", 31.0, 13.6, 1.85, 28.0), *_laid("ring", 26.0, 12.6, -1.2, 28.0),
        *_laid("leaf", 30.0, 20.0, 1.4, 28.0), *_laid("crook", 27.0, 21.4, -1.72, 30.0),
    ]


def staff_put_away() -> list[Part]:
    """One staff laid straight on its own cloth."""
    return [
        poly([(3.0, 6.4), (43.4, 5.0), (45.2, 14.8), (4.2, 16.4)], bevel=0.7, material="Bone", colour=S2),
        strokes([[(4.6, 14.4), (44.0, 13.0)], [(5.0, 8.0), (42.4, 6.8)]], S1, 0.3),
        *_laid("claw", 27.0, 10.6, -1.6, 32.0),
    ]


# --- sarcophagi ---------------------------------------------------------------------------------
#
# 64 by 32 units: the wall under it is the whole of it (`Block`, 64 by 32), its lid's top to y 20.


def _chest(seed: int) -> list[Part]:
    """The stone chest's front under the lid's lip: arched panels between pilasters, a worn foot."""
    parts: list[Part] = [box(1.6, 19.6, 62.4, 30.0, bevel=0.8, seed=seed, **STONE), box(0.6, 28.2, 63.4, 31.4, bevel=0.8, corner=0.5, seed=seed + 1, **STONE)]  # type: ignore[arg-type]
    for x in (4.4, 16.4, 28.4, 40.4, 52.4):
        arch = [(x, 27.6), (x, 24.6), (x + 1.4, 23.0), (x + 3.6, 22.4), (x + 5.8, 23.0), (x + 7.2, 24.6), (x + 7.2, 27.6)]
        parts += [poly(arch, bevel=0.0, colour=S0, seam=False), strokes([[(x + 7.6, 27.6), (x + 7.6, 24.4)], [(x, 28.0), (x + 7.4, 28.0)]], S2, 0.24)]
        if (int(x) + seed) % 3 != 0:
            parts += [rod((x + 3.6, 24.2), (x + 3.6, 27.2), 0.45, colour=S1, seam=False), dot(x + 3.6, 23.9, S1, 0.7)]
    return parts


def _lid(points: list[Point], seed: int) -> list[Part]:
    """The lid's slab: its lit rim, a groove run round inside it."""
    cx, cy = sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points)
    inner = [(cx + (x - cx) * 0.94, cy + (y - cy) * 0.82) for x, y in points]
    return [
        poly([(x, y + 1.8) for x, y in points], bevel=0.4, colour=S0),
        tilted(poly(points, bevel=1.1, seed=seed, **STONE), 0.0, -0.5),  # type: ignore[arg-type]
        strokes([[*inner, inner[0]]], S1, 0.34),
    ]


LID: list[Point] = [(0.6, 1.6), (2.0, 0.6), (57.0, 0.6), (58.6, 1.8), (61.0, 1.4), (61.8, 3.2), (63.4, 3.8), (63.4, 18.2), (62.2, 19.4), (1.6, 19.4), (0.6, 18.4)]


def sarcophagus() -> list[Part]:
    """A stone sleeper on its lid, hands folded round its staff, its nose long since knocked off."""
    robe = dict(STONE, seed=103)
    return [
        *_chest(101), *_lid(LID, 102),
        poly([(5.0, 5.4), (14.6, 4.4), (15.2, 15.8), (5.2, 14.8)], bevel=1.1, **robe),  # type: ignore[arg-type]
        poly([(15.0, 6.6), (21.0, 3.8), (33.0, 4.4), (50.0, 5.8), (56.4, 5.2), (57.6, 7.6), (57.6, 12.8), (56.4, 15.0), (50.0, 14.4), (33.0, 15.6), (21.0, 16.2), (15.0, 13.4)], bevel=1.5, **robe),  # type: ignore[arg-type]
        tilted(ball((11.4, 10.0), 4.2, 4.0, lean=1.0, seed=105, **STONE), -0.35, -0.35),  # type: ignore[arg-type]
        strokes([[(12.0, 7.8), (13.2, 8.2)], [(12.0, 12.2), (13.2, 11.8)], [(14.4, 9.2), (14.4, 10.8)], [(8.6, 6.8), (7.8, 10.0), (8.6, 13.2)]], OUTLINE, 0.3),
        # Folds of the robe, the sleeves met over the staff.
        strokes([[(30.0, 6.2), (42.0, 7.2), (54.0, 7.0)], [(30.0, 13.8), (42.0, 13.0), (54.0, 13.4)], [(38.0, 11.8), (55.0, 11.6)]], S0, 0.3),
        poly([(21.0, 4.6), (27.4, 7.6), (27.4, 12.6), (21.4, 15.4), (23.6, 10.0)], bevel=0.8, **robe),  # type: ignore[arg-type]
        rod((20.0, 10.0), (52.0, 10.0), 0.75, colour=S2),
        ring((18.4, 10.0), 2.4, 1.1, **STONE),  # type: ignore[arg-type]
        ball((26.4, 10.0), 1.5, 2.1, **STONE),  # type: ignore[arg-type]
        strokes([[(48.0, 1.4), (46.6, 4.0), (48.8, 6.8), (47.0, 10.0), (49.0, 13.4)]], OUTLINE, 0.3),
    ]


def sarcophagus_open() -> list[Part]:
    """Its lid shoved aside and three staffs put away in it. There was room."""
    lid = [(35.6, 1.0), (61.6, 0.6), (63.4, 2.4), (63.4, 18.0), (62.0, 19.4), (39.6, 19.4), (37.0, 15.6), (38.8, 11.0), (35.8, 6.4)]
    return [
        *_chest(111),
        box(0.6, 0.6, 63.4, 20.4, bevel=1.4, corner=0.6, seed=112, **STONE),  # type: ignore[arg-type]
        box(3.4, 3.2, 60.6, 17.6, bevel=0.0, colour=OUTLINE),
        box(3.4, 3.2, 60.6, 5.2, bevel=0.0, colour=S0, seam=False),
        *[ga.clipped(part, lambda x, y: 3.4 < y < 17.6 and x > 3.4) for part in [*_laid("ring", 24.0, 7.6, -1.62, 34.0, 0.8), *_laid("claw", 27.0, 13.4, -1.5, 34.0, 0.8)]],
        *_lid(lid, 114),
        poly([(43.0, 6.4), (57.6, 5.6), (58.4, 9.6), (57.0, 13.8), (44.0, 14.6)], bevel=1.2, seed=115, **STONE),  # type: ignore[arg-type]
        strokes([[(46.0, 8.4), (56.0, 8.0)], [(46.4, 11.8), (56.4, 11.4)]], S0, 0.3),
    ]


def _book(x0: float, y: float, wide: float, thick: float, cover: str, lean: float = 0.0) -> list[Part]:
    """A shut book lying flat: its boards, the pages' edge between them."""
    ramp = PALETTE[cover]
    parts = [
        box(x0, y - thick, x0 + wide, y, bevel=0.35, corner=0.3, colour=ramp[0]),
        box(x0 + 1.0, y - thick + 0.7, x0 + wide - 0.1, y - 0.7, bevel=0.0, colour=B0, seam=False),
        strokes([[(x0 + 0.6, y - thick + 0.4), (x0 + wide - 0.6, y - thick + 0.4)]], ramp[1], 0.3),
    ]
    return about(parts, (x0 + wide / 2.0, y), 0.0, 0.0, lean)


def sarcophagus_shelf() -> list[Part]:
    """One nobody needed, so it became a shelf: books, a pot, a skull, a candle end."""
    return [
        *_chest(121), *_lid(LID, 122),
        *_book(5.0, 16.0, 13.0, 3.0, "Wood"), *_book(6.4, 13.0, 11.0, 2.8, "Oil", -0.05), *_book(5.6, 10.2, 12.0, 2.6, "Wood", 0.06),
        ball((28.6, 11.4), 4.4, 4.0, lean=0.9, seed=123, **dict(material="Oil", surface="pores")),  # type: ignore[arg-type]
        box(25.8, 6.6, 31.4, 8.2, bevel=0.5, corner=0.5, material="Oil"), box(26.8, 6.8, 30.4, 7.6, bevel=0.0, colour=OUTLINE, seam=False),
        *skull_at(43.4, 11.6, 0.85, 124),
        ball((54.4, 15.6), 4.2, 1.2, lean=0.3, **WAX), rod((54.4, 11.4), (54.4, 15.0), 1.7, **WAX),  # type: ignore[arg-type]
        rod((54.4, 10.2), (54.6, 8.6), 0.3, colour=OUTLINE, seam=False),
        strokes([[(36.0, 5.0), (39.6, 9.0), (37.6, 14.0), (39.0, 18.4)]], OUTLINE, 0.3),
    ]


# --- the fallen column --------------------------------------------------------------------------


def _drum(cx: float, cy: float, length: float, r: float, seed: int) -> list[Part]:
    """A drum of a column on its side, its flutes along it, its broken end to the right."""
    body = sr.moved(column(-r, r, -length / 2.0, length / 2.0, seed=seed, **STONE), cx, cy, 1.0, -math.pi / 2.0)  # type: ignore[arg-type]
    x0, x1 = cx - length / 2.0, cx + length / 2.0
    return [
        ball((cx, cy + r), length * 0.56, 1.2, colour=S0, seam=False), body,
        strokes([[(x0 + 0.6, cy + k * r), (x1 - 1.0, cy + k * r)] for k in (-0.55, -0.05, 0.45)], S0, 0.28),
        strokes([[(x0 + 0.6, cy + k * r + 0.55), (x1 - 1.0, cy + k * r + 0.55)] for k in (-0.55, -0.05)], S2, 0.22),
        tilted(ball((x1, cy), r * 0.42, r, lean=0.3, seed=seed + 1, **STONE), -0.8, -0.4),  # type: ignore[arg-type]
        strokes([[(x1 - 0.8, cy - r * 0.5), (x1 + 0.5, cy), (x1 - 0.3, cy + r * 0.6)]], S0, 0.3),
    ]


def fallen_column() -> list[Part]:
    stump = [(6.0, 13.0), (8.0, 9.4), (10.6, 12.6), (12.8, 7.6), (15.4, 11.8), (18.4, 10.0), (20.6, 14.4), (22.8, 13.6), (22.8, 25.0), (6.0, 25.0)]
    keep = ga.remembered(lambda x, y: ga.inside(stump, x, y))
    return [
        *_base(14.6, 24.0, 30.4, 13.0, 131),
        *[ga.clipped(part, keep) for part in [column(6.0, 22.8, 6.0, 25.4, seed=132, **STONE), *_flutes(6.0, 22.8, 7.0, 24.6)]],  # type: ignore[arg-type]
        strokes([[(stump[i][0], stump[i][1] + 0.9) for i in range(8)]], OUTLINE, 0.34),
        *_drum(42.0, 20.4, 18.0, 5.4, 134), *_drum(56.0, 26.0, 9.0, 4.0, 137),
        _block(33.0, 28.0, 4.6, 3.2, 0.2, 139), chunk(49.4, 28.6, 2.0, 1.6, 0.4, 140), chunk(61.4, 19.6, 1.8, 1.4, 0.1, 141),
    ]


# --- the crypt pillar ---------------------------------------------------------------------------
#
# 48 by 64 units, its feet at (24, 63). The tower's roots down it are a layer of their own over it
# (`roots`), each drawing another way down, so no two rooted pillars need look alike.

PILLAR_W, PILLAR_H = 48, 64
SHAFT: tuple[float, float] = (13.6, 34.4)
SHAFT_TOP, SHAFT_FOOT = 13.6, 55.0


PILLAR_SEED = 200
CRACK: list[Point] = [(31.4, 13.8), (29.8, 17.6), (31.6, 21.6), (29.4, 26.0), (31.2, 30.2), (28.8, 35.4), (30.6, 40.0), (29.2, 44.6), (30.8, 49.4)]
CRACK_2: list[Point] = [(20.4, 13.8), (21.8, 18.6), (19.6, 23.2), (22.0, 28.4), (20.2, 33.6), (22.4, 39.0), (20.6, 44.4)]


def _flutes(x0: float, x1: float, top: float, foot: float) -> list[Part]:
    """Flutes round a shaft, closer toward its sides as a round thing's are, worn smooth in places."""
    cx, r = (x0 + x1) / 2.0, (x1 - x0) / 2.0
    dark, light = [], []
    for angle in (-1.05, -0.62, -0.2, 0.2, 0.62, 1.05):
        x = cx + math.sin(angle) * r
        dark.append([(x, top), (x, foot)])
        if angle < 0.3:
            light.append([(x + 0.75, top), (x + 0.75, foot)])
    return [strokes(dark, S0, 0.32), strokes(light, S2, 0.24)]


def _base(cx: float, top: float, foot: float, half: float, seed: int) -> list[Part]:
    """A pillar's foot: a round moulding on a square plinth, its corners chipped."""
    return [
        poly([(cx - half + 0.6, top + 2.8), (cx + half - 0.8, top + 2.8), (cx + half, top + 3.8), (cx + half, foot - 1.6), (cx + half - 1.4, foot), (cx - half + 0.4, foot), (cx - half, foot - 0.8), (cx - half, top + 3.6)], bevel=1.0, seed=seed, **STONE),  # type: ignore[arg-type]
        tilted(box(cx - half + 0.8, top + 2.8, cx + half - 1.0, top + 4.0, bevel=0.3, seam=False, seed=seed + 1, **STONE), 0.0, -0.9),  # type: ignore[arg-type]
        strokes([[(cx - half + 4.0, foot - 0.6), (cx - half + 4.8, foot - 2.4)], [(cx + half * 0.5, top + 4.2), (cx + half * 0.44, foot - 0.4)]], S0, 0.3),
        rod((cx - half + 2.6, top + 1.4), (cx + half - 2.6, top + 1.4), 1.5, seed=seed + 2, **STONE),  # type: ignore[arg-type]
    ]


BAND_Y0, BAND_Y1 = 26.0, 36.0


def _carved_band() -> list[Part]:
    """A raised band round the shaft with four small staffs carved in it, each another head."""
    x0, x1 = SHAFT
    y0, y1 = BAND_Y0, BAND_Y1
    parts: list[Part] = [
        column(x0 - 1.0, x1 + 1.0, y0, y1, seed=206, **STONE),  # type: ignore[arg-type]
        *[rod((x0 - 1.0, y), (x1 + 1.0, y), 0.8, seam=False, seed=207, **STONE) for y in (y0, y1)],  # type: ignore[arg-type]
        strokes([[(x0 - 0.4, y0 + 1.2), (x1 + 0.4, y0 + 1.2)], [(x0 - 0.4, y1 + 1.0), (x1 + 0.4, y1 + 1.0)]], S0, 0.3),
    ]
    for k, x in enumerate((16.0, 20.8, 27.2, 32.0)):
        parts.append(strokes([[(x, y1 - 1.6), (x, y0 + 4.6)]], S0, 0.38))
        head = y0 + 3.4
        heads: list[list[Point]] = [
            [(x, head + 1.2), (x - 1.3, head), (x, head - 1.1), (x + 1.1, head)], [(x - 1.5, head - 0.9), (x - 1.2, head + 0.9), (x, head + 1.2), (x + 1.2, head + 0.9), (x + 1.5, head - 0.9)],
            [(x, head + 1.2), (x + 1.4, head + 0.2), (x, head - 1.2), (x - 1.4, head + 0.2), (x, head + 1.2)], [(x, head + 1.2), (x, head - 1.0), (x - 1.2, head - 0.2)],
        ]
        parts.append(strokes([heads[k]], S0, 0.36))
    return parts


# Each drawing's roots: a way down, how thick it starts and ends. Over the capital they keep to its
# right half, which stands until the shaft comes down (its left breaks off before: `LEFT_FALL`).
ROOTS: dict[str, list[tuple[list[Point], float, float]]] = {
    "a": [
        ([(24.8, 5.4), (27.6, 6.0), (29.0, 8.6), (33.2, 11.0), (34.4, 15.4), (33.6, 19.0), (30.4, 22.0), (26.4, 24.0), (22.0, 27.8), (15.6, 32.4), (13.4, 38.0), (16.6, 44.0), (20.4, 50.0), (17.0, 56.4), (10.8, 61.2)], 1.6, 0.7),
        ([(30.4, 22.0), (33.6, 28.0), (32.0, 35.4), (34.4, 42.0), (31.6, 49.6), (35.8, 57.0)], 1.05, 0.5),
        ([(15.6, 32.4), (20.4, 36.4), (24.6, 42.4), (23.0, 47.4)], 0.8, 0.4),
    ],
    # Two close together down the right side, that part at the foot.
    "b": [
        ([(36.2, 5.4), (37.4, 8.0), (34.8, 12.6), (35.2, 19.0), (32.4, 26.0), (34.6, 33.4), (31.8, 41.0), (34.8, 48.4), (33.0, 55.0), (38.4, 61.4)], 1.7, 0.8),
        ([(31.0, 5.2), (30.0, 9.6), (32.0, 15.0), (28.6, 21.0), (29.8, 28.6), (26.6, 36.0), (27.8, 43.6), (24.0, 51.0), (25.0, 59.8)], 1.2, 0.5),
        ([(26.6, 36.0), (21.6, 40.2), (17.4, 40.8), (14.6, 45.6)], 0.75, 0.35),
    ],
    # One wound twice round it, going behind and coming out again.
    "c": [
        ([(29.0, 5.4), (27.0, 8.6), (25.4, 13.0), (19.4, 17.0), (13.0, 19.6)], 1.5, 1.35),
        ([(35.0, 24.6), (29.0, 29.0), (21.0, 32.4), (13.0, 36.4)], 1.35, 1.2),
        ([(35.0, 41.6), (28.0, 46.4), (22.6, 51.0), (25.6, 56.0), (31.6, 61.2)], 1.15, 0.6),
        ([(21.0, 32.4), (19.0, 39.0), (20.6, 45.4), (16.8, 52.0), (12.6, 60.4)], 0.8, 0.4),
    ],
}
# What is left of each once the pillar is a heap: a length of it lying over the stones.
ROOTS_LAID: dict[str, list[Point]] = {
    "a": [(10.4, 56.4), (15.0, 51.6), (21.0, 53.4), (28.0, 49.8), (33.6, 52.6), (37.6, 58.0)],
    "b": [(10.6, 60.6), (14.6, 57.4), (19.4, 58.6), (26.0, 53.0), (32.0, 50.6), (37.0, 54.0)],
    "c": [(14.0, 60.6), (17.0, 54.6), (23.6, 50.6), (29.4, 53.6), (27.0, 58.4), (33.6, 61.0)],
}


# Their frame, narrower than the pillar's and on the same feet: a strip of them takes less of the page.
ROOTS_W, ROOTS_H = 32, 62


def _in_roots_frame(parts: list[Part]) -> list[Part]:
    return [shifted(part, (ROOTS_W - PILLAR_W) / 2.0, ROOTS_H - PILLAR_H) for part in parts]


def roots(way: str, top: float = 0.0) -> list[Part]:
    """The roots down the pillar by one of the `ROOTS`: what of them hangs below `top`."""
    parts = [dull(spine(points, r0, r1, seed=236 + i, **ROOT_BARK)) for i, (points, r0, r1) in enumerate(ROOTS[way])]  # type: ignore[arg-type]
    return [ga.clipped(part, lambda _x, y: y >= top) for part in parts] if top > 0.0 else parts


def roots_falling(way: str, frame: int) -> list[Part]:
    """The roots as the pillar comes down (`pillar_collapsing`'s frames): cut where its shaft is, and
    last a length of them over the heap."""
    if frame == 0:
        return roots(way)
    top = COLLAPSE_TOPS[frame]
    if top > 0.0:
        return roots(way, top + 0.4)
    drop = max(0.0, 8.0 - frame) * 1.6
    return [dull(spine([(x, y - drop) for x, y in ROOTS_LAID[way]], 1.3, 0.6, seed=245, **ROOT_BARK))]  # type: ignore[arg-type]


def _shaft(top: float, cracks: list[list[Point]], jagged: bool) -> list[Part]:
    """The shaft from `top` down: its drums' joints, their edges chipped, what is carved or grown on
    it, and its cracks over all of it."""
    x0, x1 = SHAFT
    s = PILLAR_SEED
    parts: list[Part] = [column(x0, x1, SHAFT_TOP, SHAFT_FOOT, seed=s + 3, **STONE), *_flutes(x0, x1, SHAFT_TOP + 0.6, SHAFT_FOOT)]  # type: ignore[arg-type]
    y = 42.0
    parts += [
        strokes([[(x0 + 0.3, y), (x1 - 0.3, y)]], OUTLINE, 0.3), strokes([[(x0 + 0.6, y + 0.7), (x0 + 13.0, y + 0.7)]], S2, 0.24),
        poly([(x0 + 3.0, y), (x0 + 6.4, y), (x0 + 5.0, y + 1.8)], bevel=0.0, colour=S0, seam=False),
        *_carved_band(),
    ]
    # The broken top: teeth of stone, dark in the break.
    teeth = [(x0 - 2.0, 70.0), (x0 - 2.0, top + 1.6), (x0 + 2.6, top - 1.0), (x0 + 5.4, top + 2.2), (x0 + 9.0, top + 0.4), (x0 + 12.2, top + 3.0), (x0 + 15.4, top - 0.6), (x0 + 18.4, top + 1.8), (x1 + 2.0, top + 0.4), (x1 + 2.0, 70.0)]
    if jagged:
        inside = ga.remembered(lambda x, y: ga.inside(teeth, x, y))
        parts = [ga.clipped(part, inside) for part in parts]
        parts.append(strokes([[(max(x0 + 0.4, min(x1 - 0.4, x)), y + 0.8) for x, y in teeth[1:-1]]], OUTLINE, 0.4))
    for crack in cracks:
        rest = [point for point in crack if point[1] > top + 2.0]
        if len(rest) > 1:
            parts += [strokes([[(x + 0.6, y) for x, y in rest]], S2, 0.24), strokes([rest], OUTLINE, 0.42)]
    return parts


CAP_LEFT: list[Point] = [(8.4, 4.6), (9.4, 3.4), (21.6, 3.4), (23.0, 6.0), (21.4, 8.6), (22.8, 11.0), (9.2, 11.0), (8.4, 10.0)]


def _cap(right_chip: bool, left_gone: bool) -> list[Part]:
    """The capital: a slab over a carved moulding of leaves that narrows into the shaft."""
    s = PILLAR_SEED
    slab = [(8.4, 4.4), (9.6, 3.4), (38.2, 3.4), (39.6, 4.6), (39.6, 7.8), (38.8, 8.6), (9.0, 8.6), (8.4, 8.0)]
    if right_chip:
        slab = [(8.4, 4.4), (9.6, 3.4), (34.6, 3.4), (35.8, 5.4), (37.6, 5.8), (38.4, 7.6), (38.0, 8.6), (9.0, 8.6), (8.4, 8.0)]
    neck = [(10.2, 8.2), (37.8, 8.2), (36.8, 10.8), (34.8, 13.0), (34.6, 14.8), (13.4, 14.8), (13.2, 13.0), (11.2, 10.8)]
    parts: list[Part] = [
        poly(neck, bevel=1.0, seed=s + 1, **STONE),  # type: ignore[arg-type]
        *[poly([(x - 1.7, 9.4), (x + 1.7, 9.4), (x + 1.3, 12.4), (x, 14.0), (x - 1.3, 12.4)], bevel=0.6, seed=s + 2, **STONE) for x in (15.4, 19.8, 24.2, 28.6, 33.0)],  # type: ignore[arg-type]
        tilted(poly(slab, bevel=1.1, seed=s, **STONE), 0.0, -0.45),  # type: ignore[arg-type]
        strokes([[(10.0, 7.0), (37.4, 7.0)]], S0, 0.28),
    ]
    if left_gone:
        parts = [ga.clipped(part, lambda x, y: x > 22.4 + math.sin(y * 1.4) * 0.9) for part in parts]
    return parts


def _stub(seed: int) -> list[Part]:
    """The capital's left half, broken off: about its own middle."""
    return [
        tilted(poly([(x - 15.6, y - 7.2) for x, y in CAP_LEFT], bevel=1.1, seed=seed, **STONE), 0.0, -0.45),  # type: ignore[arg-type]
        strokes([[(-5.8, 0.6), (5.4, 0.6)], [(-3.0, 1.0), (-2.6, 3.4)], [(1.0, 1.0), (1.4, 3.4)]], S0, 0.28),
    ]


CHIP_FALL: list[Point | None] = [None, (40.6, 6.4), (41.6, 11.6), (42.2, 22.4), (42.0, 38.4), (41.2, 61.2)]
LEFT_FALL: list[tuple[float, float, float] | None] = [None, None, (-0.8, -0.4, -0.10), (-4.0, 1.0, -0.4), (-6.4, 11.0, -0.8), (-7.4, 33.0, -1.1), (-7.0, 52.2, -0.12)]


def pillar(crack: int = 0, crack_2: int = 0, chip: Point | None = None, right_chip: bool = False, left: tuple[float, float, float] | None = None) -> list[Part]:
    """The pillar: `crack` and `crack_2` points of its cracks run down it, a falling `chip`, the
    capital's right corner gone, its left half moved by `left` (dx, dy, turn)."""
    cracks = [run[:points] for run, points in ((CRACK, crack), (CRACK_2, crack_2)) if points >= 2]
    parts = [*_base(24.0, 54.4, 62.6, 14.8, PILLAR_SEED + 5), *_shaft(SHAFT_TOP, cracks, False), *_cap(right_chip, left is not None)]
    if left is not None:
        parts += [shifted(part, 15.6 + left[0], 7.2 + left[1], left[2]) for part in _stub(PILLAR_SEED + 7)]
    if chip is not None:
        parts.append(chunk(chip[0], chip[1], 3.0, 2.4, 0.4 + chip[1] * 0.03, PILLAR_SEED + 8))
    return parts


def pillar_cracking(frame: int) -> list[Part]:
    """Six frames: a chip knocked off its capital falls to its foot as a crack runs down its shaft."""
    return pillar(crack=(0, 3, 4, 6, 8, 9)[frame], chip=CHIP_FALL[frame], right_chip=frame > 0)


def pillar_splitting(frame: int) -> list[Part]:
    """Seven frames: a second crack splits it, its capital's left half breaks off and lands at its foot."""
    return pillar(crack=9, crack_2=(0, 4, 7, 7, 7, 7, 7)[frame], chip=CHIP_FALL[-1], right_chip=True, left=LEFT_FALL[frame])


HEAP: list[tuple[float, float, float, float, float]] = [
    (13.0, 58.0, 11.0, 6.6, 0.10), (35.0, 58.6, 10.0, 6.2, -0.12), (24.4, 57.0, 12.0, 7.4, 0.04), (17.6, 52.8, 9.4, 5.8, 0.30), (31.4, 53.0, 9.0, 5.4, -0.26),
    (5.8, 60.6, 5.6, 4.0, 0.3), (42.6, 60.8, 5.2, 3.8, -0.3), (24.0, 49.6, 8.0, 5.0, 0.16),
]
COLLAPSE_TOPS: list[float] = [13.6, 20.0, 28.0, 37.0, 45.0, 51.0, 0.0, 0.0, 0.0]
## How far each frame's stones of the heap still are above where they lie, by how many have come.
HEAP_SHARE: list[tuple[int, float]] = [(0, 0.0), (1, 12.0), (3, 11.0), (4, 9.0), (6, 7.0), (7, 5.0), (8, 2.4), (8, 0.6), (8, 0.0)]
CAP_FLIGHT: list[tuple[float, float, float]] = [(0.0, 0.0, 0.0), (1.6, 0.4, 0.14), (4.0, 3.0, 0.36), (6.4, 10.0, 0.7), (7.6, 22.0, 1.0), (7.0, 37.0, 1.3), (5.6, 49.6, 1.5), (5.2, 52.2, 1.56), (5.2, 52.4, 1.57)]


def pillar_collapsing(frame: int) -> list[Part]:
    """Nine frames: what is left of the capital tips off, the shaft comes down drum by drum, and its
    pieces drop into a heap over its foot."""
    if frame == 0:
        return pillar_splitting(6)
    parts: list[Part] = [*_base(24.0, 54.4, 62.6, 14.8, PILLAR_SEED + 5)]
    top = COLLAPSE_TOPS[frame]
    if top > 0.0:
        parts += _shaft(top, [CRACK, CRACK_2], True)
    dx, dy, turn = LEFT_FALL[6] or (0.0, 0.0, 0.0)
    parts += [shifted(part, 15.6 + dx, 7.2 + dy, turn) for part in _stub(PILLAR_SEED + 7)]
    count, above = HEAP_SHARE[frame]
    for i, (x, y, w, h, t) in enumerate(HEAP[:count]):
        high = above * (0.35 + 0.65 * (i / max(1.0, count - 1.0)))
        parts.append(_block(x, y - high, w, h, t + high * 0.05, PILLAR_SEED + 10 + i))
    if frame < 7:
        fx, fy, turned = CAP_FLIGHT[frame]
        right = [part for part in _cap(True, True)]
        parts += about(right, (30.0, 8.0), fx, fy, turned)
    else:
        parts.append(_block(37.0, 56.6, 8.0, 5.4, 0.5, PILLAR_SEED + 20))
    chip = CHIP_FALL[-1]
    assert chip is not None
    parts.append(chunk(chip[0], chip[1], 3.0, 2.4, 0.4 + chip[1] * 0.03, PILLAR_SEED + 8))
    return parts


# --- the block pillar ---------------------------------------------------------------------------
#
# 24 by 48 units: square blocks laid one on another, each a little out of line with the next.

BLOCK_CRACK_FRAMES = 5
BLOCK_FALL_FRAMES = 7
BLOCKS: list[tuple[float, float, float, float]] = [(12.0, 38.6, 17.0, 8.4), (11.4, 30.2, 15.8, 8.2), (12.5, 22.2, 16.2, 7.8), (11.7, 14.4, 15.6, 7.8), (12.0, 7.6, 19.6, 6.0)]
BLOCK_FALL: list[tuple[float, float, float]] = [(12.0, 42.4, 0.0), (6.6, 40.6, 0.18), (17.6, 40.4, -0.2), (11.8, 37.6, 0.12), (6.6, 43.8, -0.12)]
BLOCK_CRACK: list[Point] = [(13.4, 5.0), (12.0, 9.4), (14.4, 13.8), (11.8, 18.6), (14.0, 23.0), (11.4, 27.8), (13.4, 32.6), (11.6, 37.0)]


def _ashlar(cx: float, cy: float, w: float, h: float, turn: float, seed: int, mark: int) -> list[Part]:
    """A dressed block about its place: a lit top edge, a chipped corner, a mason's mark on it."""
    hw, hh = w / 2.0, h / 2.0
    chip = 1.6 if seed % 2 else 0.4
    points = [(-hw, -hh + 0.4), (-hw + 0.5, -hh), (hw - chip, -hh), (hw, -hh + chip), (hw, hh - 0.6), (hw - 0.6, hh), (-hw + 1.4, hh), (-hw, hh - 1.2)]
    marks: list[list[Point]] = [[(-2.0, 1.4), (0.0, -1.6), (2.0, 1.4)], [(-1.8, 0.0), (1.8, 0.0), (0.6, -1.4)], []]
    parts: list[Part] = [poly(points, bevel=1.0, seed=seed, **STONE), strokes([[(-hw + 1.2, -hh + 0.9), (hw - 2.4, -hh + 0.9)]], S2, 0.24)]  # type: ignore[arg-type]
    if marks[mark]:
        parts.append(strokes([marks[mark]], S0, 0.32))
    return [shifted(part, cx, cy, turn) for part in parts]


def block_pillar(crack: int = 0) -> list[Part]:
    parts: list[Part] = [poly([(1.6, 42.4), (22.4, 42.4), (22.8, 46.4), (21.6, 47.2), (1.4, 47.2), (1.2, 46.0)], bevel=0.9, seed=301, **STONE)]  # type: ignore[arg-type]
    for i, (cx, cy, w, h) in enumerate(BLOCKS):
        parts += _ashlar(cx, cy, w, h, 0.0, 302 + i, (0, 2, 1, 2, 2)[i])
    if crack >= 2:
        run = BLOCK_CRACK[:crack]
        parts += [strokes([[(x + 0.6, y) for x, y in run]], S2, 0.24), strokes([run], OUTLINE, 0.42)]
        if crack >= 6:
            parts.append(strokes([[(11.8, 18.6), (8.4, 20.4), (6.0, 19.6)], [(11.4, 27.8), (16.0, 29.2), (18.4, 28.2)]], OUTLINE, 0.34))
    return parts


def block_cracking(frame: int, count: int) -> list[Part]:
    return block_pillar(round(lerp(0.0, float(len(BLOCK_CRACK)), frame / (count - 1.0))))


def block_collapsing(frame: int, count: int) -> list[Part]:
    """Its blocks slide out of line and fall, the top one furthest, into a heap on its foot."""
    if frame == 0:
        return block_pillar(len(BLOCK_CRACK))
    t = frame / (count - 1.0)
    parts: list[Part] = [poly([(1.6, 42.4), (22.4, 42.4), (22.8, 46.4), (21.6, 47.2), (1.4, 47.2), (1.2, 46.0)], bevel=0.9, seed=301, **STONE)]  # type: ignore[arg-type]
    for i, (cx, cy, w, h) in enumerate(BLOCKS):
        x, y, turn = BLOCK_FALL[i]
        along, down = pa.ease_out(t), min(1.0, t * 1.15) ** 2
        # A stone breaks as it lands: smaller at the end than the block it was.
        size = lerp(1.0, 0.78, down)
        parts += _ashlar(lerp(cx, x, along), lerp(cy, y, down), w * size * lerp(1.0, 0.72, down), h * size, turn * along + math.sin(t * math.pi) * (0.25 if i % 2 else -0.2), 302 + i, 2)
    if t > 0.4:
        parts += [chunk(2.6, 45.6, 3.0, 2.2, 0.3, 311), chunk(21.0, 45.4, 3.2, 2.4, -0.3, 312)]
    return parts


# --- the statue ---------------------------------------------------------------------------------
#
# The wizard in stone, as wide and as tall as the block pillar whose place it takes: his hat, his beard,
# both hands on his staff, and where his face was a clean break.

STATUE_FOOT: list[Point] = [(1.6, 42.4), (22.4, 42.4), (22.8, 46.4), (21.6, 47.2), (1.4, 47.2), (1.2, 46.0)]
STATUE_CRACK: list[Point] = [(9.0, 17.6), (11.6, 21.0), (9.4, 25.0), (13.0, 29.0), (10.6, 33.0), (13.4, 37.4), (11.8, 41.6)]


def _statue_hat() -> list[Part]:
    """About the middle of its brim."""
    return [
        poly([(-6.0, -0.6), (-4.6, -4.8), (-1.6, -8.2), (2.0, -10.2), (5.4, -9.4), (3.6, -7.4), (4.6, -4.0), (6.2, -0.6)], bevel=1.3, seed=321, **STONE),  # type: ignore[arg-type]
        ball((0.0, 0.0), 9.0, 2.1, lean=0.5, seed=322, **STONE),  # type: ignore[arg-type]
        strokes([[(-5.2, -2.0), (0.0, -1.2), (5.6, -2.0)]], S0, 0.34),
    ]


def _statue_head() -> list[Part]:
    """About the middle of the face that is not there: the beard under it."""
    return [
        poly([(-4.6, -3.0), (4.6, -3.0), (5.2, 2.4), (3.4, 8.4), (0.4, 12.0), (-2.8, 8.8), (-5.0, 2.4)], bevel=1.4, seed=323, **STONE),  # type: ignore[arg-type]
        poly([(-3.4, -2.6), (3.0, -2.8), (3.8, 0.6), (1.4, 2.8), (-2.4, 2.2), (-3.8, -0.2)], bevel=0.0, colour=S2, seam=False),
        strokes([[(-3.4, -2.6), (-3.8, -0.2), (-2.4, 2.2), (1.4, 2.8), (3.8, 0.6), (3.0, -2.8)], [(-1.8, 0.8), (0.4, -1.4), (2.2, 0.4)]], S0, 0.34),
        strokes([[(-2.4, 4.2), (-1.4, 8.6)], [(0.6, 4.6), (0.4, 10.4)], [(2.9, 4.2), (2.0, 7.8)]], S0, 0.26),
    ]


def _statue_robe() -> list[Part]:
    """About its middle: the robe's folds, wide at its hem."""
    return [
        poly([(-5.6, -12.4), (5.6, -12.4), (8.0, -7.0), (8.0, 4.0), (9.2, 12.6), (-9.2, 12.6), (-8.0, 4.0), (-8.0, -7.0)], bevel=1.7, seed=324, **STONE),  # type: ignore[arg-type]
        strokes([[(-4.8, 2.0), (-5.8, 12.0)], [(-1.4, 4.0), (-1.8, 12.2)], [(2.0, 3.6), (2.2, 12.2)], [(5.0, 1.0), (6.2, 12.0)]], S0, 0.34),
        strokes([[(-4.1, 2.4), (-5.1, 11.8)], [(-0.7, 4.4), (-1.1, 12.0)], [(2.7, 4.0), (2.9, 12.0)]], S2, 0.24),
    ]


def _statue_staff() -> list[Part]:
    """About its middle: the stone staff, his hands one over the other on it."""
    return [
        rod((0.0, -12.0), (0.0, 13.0), 0.95, seed=325, **STONE),  # type: ignore[arg-type]
        ring((0.0, -13.6), 2.5, 1.1, seed=326, **STONE),  # type: ignore[arg-type]
        ball((-1.0, -2.4), 2.3, 1.5, seed=327, **STONE), ball((0.8, 0.0), 2.3, 1.5, seed=328, **STONE),  # type: ignore[arg-type]
    ]


# Each piece: how it is drawn, where its middle stands, where it lies once it has fallen and how turned.
STATUE: list[tuple[Callable[[], list[Part]], Point, tuple[float, float, float], float]] = [
    (_statue_robe, (12.0, 30.6), (11.6, 38.6, 0.06), 0.62),
    (_statue_head, (11.8, 16.0), (6.6, 40.2, -0.5), 0.8),
    (_statue_hat, (11.6, 13.2), (16.8, 43.0, 0.34), 0.72),
    (_statue_staff, (17.6, 28.6), (12.6, 44.0, 1.5), 0.68),
]


def _statue_plinth() -> list[Part]:
    return [
        poly(STATUE_FOOT, bevel=0.9, seed=320, **STONE),  # type: ignore[arg-type]
        strokes([[(4.6, 44.2), (4.6, 45.8)], [(6.8, 44.2), (8.4, 45.8)], [(10.8, 45.0), (13.2, 45.0)], [(16.0, 44.2), (15.2, 45.8)], [(18.8, 44.2), (18.8, 45.8)]], S0, 0.32),
    ]


def statue(crack: int = 0) -> list[Part]:
    parts = _statue_plinth()
    for draw, (x, y), _lies, _size in STATUE:
        parts += [shifted(part, x, y) for part in draw()]
    if crack >= 2:
        run = STATUE_CRACK[:crack]
        parts += [strokes([[(x + 0.6, y) for x, y in run]], S2, 0.24), strokes([run], OUTLINE, 0.42)]
        if crack >= 5:
            parts.append(strokes([[(9.4, 25.0), (6.4, 26.6), (4.8, 26.0)], [(13.0, 29.0), (15.2, 32.0), (18.8, 33.0)]], OUTLINE, 0.34))
    return parts


def statue_cracking(frame: int, count: int) -> list[Part]:
    return statue(round(lerp(0.0, float(len(STATUE_CRACK)), frame / (count - 1.0))))


def statue_collapsing(frame: int, count: int) -> list[Part]:
    """His robe breaks up and what stood on it comes down, his hat last, still a hat."""
    if frame == 0:
        return statue(len(STATUE_CRACK))
    t = frame / (count - 1.0)
    along, down = pa.ease_out(t), min(1.0, t * 1.15) ** 2
    parts = _statue_plinth()
    for draw, (x, y), (to_x, to_y, turn), size in STATUE:
        small = lerp(1.0, size, down)
        parts += [sr.moved(part, lerp(x, to_x, along), lerp(y, to_y, down), small, turn * along) for part in draw()]
    if t > 0.4:
        parts += [chunk(2.8, 45.6, 3.0, 2.2, 0.3, 331), chunk(21.2, 45.2, 3.2, 2.4, -0.3, 332)]
    return parts


# --- the burial jar -----------------------------------------------------------------------------
#
# 24 by 24 units, two drawings: a tall-shouldered urn with a cloth tied over it, and a squat pot with
# a lid and two ears. Each breaks into its own pieces.

JAR_FRAMES = 6
CLAY = dict(material="Oil", surface="pores")
JAR_SPLITS: list[tuple[Callable[[float, float], bool], Point, float]] = [
    (lambda x, y: y < 7.6, (6.0, 13.4), -1.0),
    (lambda x, y: 7.6 <= y < 14.6 + math.sin(x * 1.3) * 1.2 and x < 11.6 + math.sin(y) * 0.8, (-5.2, 8.4), -0.8),
    (lambda x, y: 7.6 <= y < 14.6 + math.sin(x * 1.3) * 1.2 and x >= 11.6 + math.sin(y) * 0.8, (4.6, 7.6), 0.7),
]


def _urn() -> list[Part]:
    """A tall clay urn, a band painted round it, a cloth tied over its mouth."""
    body = [(7.4, 6.0), (16.6, 6.0), (19.4, 9.2), (20.0, 12.4), (18.4, 17.0), (16.0, 21.0), (15.6, 22.8), (8.4, 22.8), (8.0, 21.0), (5.6, 17.0), (4.0, 12.4), (4.6, 9.2)]
    keep = ga.remembered(lambda x, y: ga.inside(body, x, y))
    return [
        ga.clipped(ball((12.0, 13.0), 8.8, 11.6, lean=0.95, seed=401, **dict(material="Bone", surface="pores")), keep),  # type: ignore[arg-type]
        strokes([[(4.6, 11.0), (8.0, 11.8), (16.0, 11.8), (19.6, 11.0)], [(5.0, 14.8), (8.4, 15.6), (15.6, 15.6), (19.0, 14.8)]], PALETTE["Void"][0], 0.36),
        strokes([[(5.8, 13.2), (7.4, 12.6), (8.6, 14.4), (10.2, 12.8), (11.8, 14.6), (13.4, 12.8), (15.0, 14.4), (16.4, 12.6), (18.2, 13.2)]], PALETTE["Void"][1], 0.34),
        poly([(6.6, 5.6), (7.4, 2.4), (10.0, 1.2), (14.4, 1.4), (16.8, 2.8), (17.4, 5.6), (18.6, 8.6), (15.6, 7.4), (13.0, 9.2), (10.0, 7.4), (6.0, 8.8)], bevel=0.9, material="Wood", surface="grain", seed=403),
        rod((6.8, 5.6), (17.2, 5.6), 0.7, material="Bone", surface="wrap", seed=404),
    ]


def _pot() -> list[Part]:
    """A squat dark pot, mended once with pitch, its lid not quite its own."""
    return [
        *[ring((x, 10.6), 2.6, 1.2, seed=411, **CLAY) for x in (5.0, 19.0)],  # type: ignore[arg-type]
        ball((12.0, 14.8), 8.8, 8.2, lean=0.95, seed=412, **CLAY),  # type: ignore[arg-type]
        strokes([[(4.6, 11.6), (8.6, 12.8), (15.4, 12.8), (19.4, 11.6)]], B0, 0.36),
        strokes([[(14.6, 14.0), (13.4, 16.4), (15.4, 18.2), (14.4, 20.4)]], OUTLINE, 0.36),
        *[strokes([[(x - 0.9, y), (x + 0.9, y - 0.3)]], B1, 0.28) for x, y in ((14.0, 15.4), (14.6, 17.6), (14.8, 19.6))],
        box(6.4, 5.8, 17.6, 7.8, bevel=0.6, corner=0.6, seed=413, **CLAY),  # type: ignore[arg-type]
        tilted(box(5.4, 3.0, 18.4, 5.8, bevel=0.8, corner=1.0, seed=414, **BONE), 0.0, -0.4),  # type: ignore[arg-type]
        ball((12.0, 2.4), 1.7, 1.4, **BONE),  # type: ignore[arg-type]
    ]


def jar(pot: bool) -> list[Part]:
    return _pot() if pot else _urn()


def jar_shattering(pot: bool, frame: int) -> list[Part]:
    """Six frames from the whole jar: its lid and shoulders come away in pieces and lie round what is left
    standing, dust run out of it."""
    whole = jar(pot)
    if frame == 0:
        return whole
    t = (0.0, 0.24, 0.5, 0.76, 0.93, 1.0)[frame]

    def rest(x: float, y: float) -> bool:
        return not any(split(x, y) for split, _to, _turn in JAR_SPLITS)

    keep = ga.remembered(rest)
    foot = [ga.clipped(part, keep) for part in whole]
    parts: list[Part] = [
        ball((12.0, 22.0), lerp(3.0, 11.0, t), 1.5, lean=0.3, material="Tomb", surface="speckle"),
        ball((12.0, 15.0), 6.6, 2.6, colour=OUTLINE, seam=False), *foot,
        strokes([[(4.8, 14.4), (7.0, 15.8), (9.6, 14.2), (12.0, 15.6), (14.6, 14.0), (17.0, 15.8), (19.2, 14.6)]], OUTLINE, 0.34),
    ]
    rises = (5.0, 3.0, 3.4)
    middles = ((12.0, 4.6), (7.4, 11.0), (16.4, 11.0))
    for (split, to, turn), rise, middle in zip(JAR_SPLITS, rises, middles):
        along = pa.ease_out(t)
        piece = [ga.clipped(part, ga.remembered(split)) for part in whole]
        # The pieces break smaller as they land, so they lie on the ground and in their frame.
        small = lerp(1.0, 0.62, t)
        moved = [sr.moved(part, middle[0] * (1.0 - small), middle[1] * (1.0 - small), small) for part in piece]
        parts += about(moved, middle, to[0] * along * 0.8, to[1] * min(1.0, t * 1.1) ** 2 + (1.4 if t > 0.9 else 0.0) - rise * math.sin(math.pi * t), turn * along)
    return parts


# --- the crate ----------------------------------------------------------------------------------
#
# 24 by 24 units: odd boards nailed up in a hurry, a cord round it and a tag on the cord.

CRATE_FRAMES = 6
CRATE_BOARDS: list[tuple[float, float, float]] = [(6.0, 10.4, 0.0), (10.8, 15.4, 0.3), (15.8, 20.2, -0.2)]


def _crate_lid(broken: bool) -> list[Part]:
    points = [(1.6, 2.8), (21.6, 1.8), (22.6, 2.4), (22.6, 6.6), (1.4, 6.8)]
    if broken:
        points = [(1.6, 2.8), (15.6, 2.1), (16.8, 4.4), (19.0, 3.6), (20.0, 5.6), (22.6, 5.0), (22.6, 6.6), (1.4, 6.8)]
    return [tilted(poly(points, bevel=0.5, seed=421, **BOARD), 0.0, -0.8), strokes([[(1.8, 4.7), (16.0, 4.3)]], W0, 0.3)]  # type: ignore[arg-type]


def _crate_front(cracked: bool) -> list[Part]:
    parts: list[Part] = [box(2.4, 6.6, 21.8, 22.6, bevel=0.0, colour=OUTLINE)]
    for i, (y0, y1, slip) in enumerate(CRATE_BOARDS):
        parts.append(poly([(2.6, y0 + 0.8 + slip), (21.6, y0 + 0.8 - slip), (21.6, y1 + 0.6 - slip), (2.6, y1 + 0.6 + slip)], bevel=0.4, seed=422 + i, **BOARD))  # type: ignore[arg-type]
    parts += [box(x, 6.6, x + 3.4, 22.8, bevel=0.6, seed=426 + i, **WOOD) for i, x in enumerate((1.6, 19.2))]  # type: ignore[arg-type]
    parts += [dot(x, y, S2, 0.42) for x in (3.3, 20.9) for y in (8.8, 13.6, 18.6)]
    if cracked:
        parts += [strokes([[(8.0, 11.6), (10.4, 13.2), (9.2, 15.2), (12.6, 17.0), (11.4, 20.2)], [(10.4, 13.2), (15.6, 12.2)]], OUTLINE, 0.42), strokes([[(8.8, 11.6), (11.0, 13.0)]], W2, 0.26)]
    return parts


def _crate_cord() -> list[Part]:
    return [
        strokes([[(13.6, 2.4), (14.4, 22.4)]], B0, 0.55),
        strokes([[(14.2, 12.4), (16.0, 13.6)]], B0, 0.26),
        poly([(15.0, 13.4), (18.6, 13.0), (19.0, 17.4), (15.4, 17.8)], bevel=0.4, **WAX),  # type: ignore[arg-type]
        strokes([[(16.0, 14.8), (17.8, 14.6)], [(16.1, 16.2), (17.4, 16.0)]], W0, 0.24),
    ]


def crate(cracked: bool = False) -> list[Part]:
    return [*_crate_front(cracked), *_crate_lid(cracked), *_crate_cord()]


CRATE_PIECES: list[tuple[float, float, float, float, float, float]] = [
    # A board's middle in the crate, its length, where it lies and how it is turned.
    (12.0, 4.4, 20.0, 10.6, 21.4, -0.10), (12.0, 9.0, 18.0, 6.4, 18.8, 0.42), (12.0, 13.6, 18.0, 17.0, 18.6, -0.36), (12.0, 18.6, 18.0, 13.0, 16.8, 0.10),
]


def crate_breaking(frame: int) -> list[Part]:
    """Six frames: its boards spring apart and drop in a heap, a corner post left standing."""
    if frame == 0:
        return crate(True)
    t = (0.0, 0.2, 0.46, 0.74, 0.92, 1.0)[frame]
    down = min(1.0, t * 1.08) ** 2
    parts: list[Part] = [
        rod((3.4, lerp(7.6, 14.0, down)), (3.8, 22.0), 1.5, 1.6, seed=426, **WOOD),  # type: ignore[arg-type]
        rod((lerp(20.8, 21.0, t), lerp(7.6, 17.4, down)), (20.6, 22.0), 1.5, 1.6, seed=427, **WOOD),  # type: ignore[arg-type]
    ]
    for i in (3, 2, 1, 0):
        cx, cy, length, x, y, turn = CRATE_PIECES[i]
        half = lerp(length, length * 0.72, t) / 2.0
        end = 0.9 if i % 2 else -0.9
        board = poly([(-half, -1.7), (half - 1.0, -1.7), (half + end, -0.4), (half - 1.4, 0.6), (half, 1.7), (-half + 1.2, 1.7), (-half - end, 0.4)], bevel=0.4, seed=422 + i, **BOARD)  # type: ignore[arg-type]
        parts.append(shifted(board, lerp(cx, x, pa.ease_out(t)), lerp(cy, y, down) - 2.4 * math.sin(math.pi * t), turn * pa.ease_out(t)))
    parts += [shifted(part, lerp(17.0, 19.4, t), lerp(15.4, 21.0, down), 0.9 * t) for part in [poly([(-1.8, -2.2), (1.8, -2.4), (2.0, 2.0), (-1.6, 2.2)], bevel=0.4, **WAX)]]  # type: ignore[arg-type]
    return parts


# --- what lies on the floor ---------------------------------------------------------------------
#
# Flat, with no outline: Stone's own shades and dull cloth, so a shot, a warning or a body over them
# reads as it does on the bare floor.


def books() -> list[Part]:
    """Books nobody came back for: two stacked, one open on its face."""
    return [
        *_book(3.0, 18.6, 12.0, 3.2, "Wood"), *_book(4.2, 15.4, 10.0, 2.8, "Oil", 0.05),
        *about([poly([(-5.4, 1.8), (-4.8, -1.4), (0.0, -2.6), (4.8, -1.4), (5.4, 1.8), (0.0, 0.8)], bevel=0.5, colour=W0), strokes([[(-4.6, 1.2), (0.0, 0.0), (4.6, 1.2)]], B0, 0.34), strokes([[(0.0, -2.2), (0.0, 0.2)]], W1, 0.3)], (0.0, 0.0), 22.4, 17.6, 0.12),
    ]


def papers() -> list[Part]:
    """Loose pages and a rolled one: a list of staffs, every name crossed out."""
    def page(cx: float, cy: float, turn: float) -> list[Part]:
        return about([poly([(-3.0, -3.8), (2.2, -3.8), (3.0, -2.8), (3.0, 3.8), (-3.0, 3.8)], bevel=0.0, colour=B0), strokes([[(-2.0, y), (1.8, y)] for y in (-2.0, -0.4, 1.2, 2.6)], S1, 0.24)], (0.0, 0.0), cx, cy, turn)
    return [
        *page(8.0, 14.0, -0.3), *page(14.4, 17.0, 0.24), *page(23.6, 13.4, 1.2),
        rod((17.0, 21.6), (25.0, 20.4), 1.2, colour=B0), strokes([[(17.2, 21.9), (25.0, 20.8)]], S2, 0.3), dot(21.0, 21.0, PALETTE["Fire"][0], 0.8),
    ]


def shards() -> list[Part]:
    """A pot broken long ago."""
    def shard(cx: float, cy: float, s: float, turn: float, seed: int) -> Part:
        return shifted(poly([(-2.6 * s, 1.4 * s), (-1.8 * s, -1.4 * s), (0.6 * s, -1.9 * s), (2.6 * s, -0.4 * s), (1.0 * s, 1.7 * s)], bevel=0.7, seed=seed, **CLAY), cx, cy, turn)  # type: ignore[arg-type]
    return [shard(9.0, 17.0, 1.2, 0.2, 441), shard(16.4, 20.0, 1.4, -0.4, 442), shard(22.6, 16.4, 1.0, 0.9, 443), shard(13.0, 13.4, 0.7, 1.4, 444), shard(24.6, 21.4, 0.6, 0.0, 445)]


def candle_box() -> list[Part]:
    """New candles in their box, the lid off: somebody will be back to light them."""
    return [
        ball((16.0, 21.6), 12.4, 1.5, colour=S0, seam=False),
        *[part for i, x in enumerate((8.0, 11.2, 14.6, 17.8, 21.4, 24.4)) for part in (
            box(x - 1.1, 7.6 + (i * 5 % 3), x + 1.1, 15.0, bevel=0.7, seed=701 + i, **WAX), rod((x, 6.6 + (i * 5 % 3)), (x + 0.2, 7.6 + (i * 5 % 3)), 0.24, colour=OUTLINE, seam=False))],
        box(4.6, 13.0, 27.6, 21.6, bevel=0.8, seed=711, **BOARD),  # type: ignore[arg-type]
        strokes([[(5.6, 17.2), (26.8, 17.2)]], W0, 0.34),
        box(1.4, 20.6, 13.0, 22.6, bevel=0.5, seed=712, **BOARD),  # type: ignore[arg-type]
    ]


def snuffer() -> list[Part]:
    """A candle snuffer on its long pole, put down."""
    return [
        rod((4.0, 11.6), (39.0, 5.4), 0.95, seed=721, **WOOD),  # type: ignore[arg-type]
        poly([(38.2, 2.6), (45.4, 3.4), (45.8, 7.6), (39.4, 7.8)], bevel=0.9, material="Water"),
        rod((37.0, 5.8), (39.2, 5.4), 1.2, material="Water"),
    ]


def step_ladder() -> list[Part]:
    """A step ladder, for the candles nobody can reach."""
    def leg(a: Point, b: Point, seed: int) -> Part:
        return rod(a, b, 1.1, seed=seed, **WOOD)  # type: ignore[arg-type]
    return [
        ball((16.0, 45.0), 13.0, 1.6, colour=S0, seam=False),
        leg((14.0, 5.0), (25.6, 42.0), 731), leg((19.4, 5.0), (29.6, 41.0), 732),
        *[rod((8.6 + k * 0.9 - 2.4 * (k / 4), y), (20.2 - k * 0.5, y), 1.25, seed=740 + k, **WOOD) for k, y in enumerate((36.6, 29.0, 21.4, 13.8))],  # type: ignore[arg-type]
        leg((12.4, 4.6), (5.0, 45.0), 733), leg((20.0, 4.6), (19.2, 45.0), 734),
        box(10.0, 2.6, 22.6, 5.6, bevel=0.6, seed=735, **BOARD),  # type: ignore[arg-type]
        box(13.4, 0.2, 15.4, 2.8, bevel=0.6, seed=736, **WAX), box(16.4, 1.2, 18.6, 2.8, bevel=0.5, seed=737, **WAX),  # type: ignore[arg-type]
    ]


def old_wizard() -> list[Part]:
    """A wizard's statue, taller than he was: his hat, his beard to his belt, both hands on his staff."""
    robe = [(8.6, 22.0), (19.4, 22.0), (22.6, 40.0), (24.6, 54.0), (4.4, 54.0), (6.0, 40.0)]
    return [
        ball((15.4, 61.8), 14.6, 2.0, colour=S0, seam=False),
        box(1.6, 57.0, 28.4, 62.0, bevel=1.0, corner=0.5, seed=801, **STONE), box(3.4, 53.0, 26.6, 57.4, bevel=0.9, seed=802, **STONE),  # type: ignore[arg-type]
        poly(robe, bevel=2.6, seed=803, **STONE),  # type: ignore[arg-type]
        strokes([[(9.6, 38.0), (8.0, 53.0)], [(13.4, 41.0), (12.8, 53.4)], [(17.4, 41.0), (18.6, 53.4)], [(20.4, 37.0), (22.0, 52.6)]], S0, 0.4),
        ball((14.0, 17.6), 4.6, 4.8, seed=804, **STONE),  # type: ignore[arg-type]
        poly([(9.8, 18.8), (18.2, 18.8), (17.4, 25.0), (14.2, 31.0), (10.8, 25.0)], bevel=1.4, seed=805, **STONE),  # type: ignore[arg-type]
        strokes([[(12.2, 21.0), (13.2, 29.0)], [(15.8, 21.0), (14.8, 29.0)], [(11.4, 15.8), (13.0, 16.0)], [(15.2, 16.0), (16.8, 15.8)]], S0, 0.36),
        poly([(9.2, 11.6), (11.6, 5.4), (15.6, 0.8), (19.8, 2.2), (17.0, 5.0), (18.8, 11.6)], bevel=1.8, seed=806, **STONE),  # type: ignore[arg-type]
        ball((14.0, 11.8), 8.4, 1.8, seed=807, **STONE),  # type: ignore[arg-type]
        rod((25.4, 10.0), (24.4, 54.0), 1.15, seed=808, **STONE), ring((25.6, 7.0), 4.0, 2.2, seed=809, **STONE),  # type: ignore[arg-type]
        poly([(18.6, 23.0), (24.6, 27.4), (23.6, 34.6), (19.0, 32.0)], bevel=1.2, seed=810, **STONE), ball((24.6, 28.6), 1.8, 1.6, seed=812, **STONE),  # type: ignore[arg-type]
        poly([(8.2, 23.6), (12.0, 27.6), (22.8, 33.2), (22.2, 38.6), (15.0, 41.0), (8.4, 34.0)], bevel=1.6, seed=811, **STONE), ball((24.4, 35.4), 1.9, 1.7, seed=813, **STONE),  # type: ignore[arg-type]
        strokes([[(6.6, 44.0), (9.4, 47.6), (8.4, 51.0)], [(20.0, 57.6), (18.0, 61.4)]], OUTLINE, 0.34),
    ]


def stony(parts: list[Part]) -> list[Part]:
    """`parts` in the room's own stone: put away for good, not a thing to break in a fight."""
    to = {colour: PALETTE["Tomb"][i] for ramp in PALETTE.values() for i, colour in enumerate(ramp)}
    return [replace(part, colour=to.get(part.colour, part.colour)) if part.colour is not None else replace(part, material="Tomb") for part in parts]


def urn_stack() -> list[Part]:
    """Urns put away three high, one gone from the row."""
    def at(x: float, y: float, turn: float = 0.0) -> list[Part]:
        return about(stony(jar(False)), (12.0, 22.0), x - 12.0, y - 22.0, turn)
    return [
        ball((24.0, 55.6), 22.0, 2.2, colour=S0, seam=False),
        *at(10.8, 54.0), *at(37.0, 54.4), *at(24.0, 55.0),
        box(3.0, 34.0, 45.0, 36.2, bevel=0.6, seed=821, **BOARD),  # type: ignore[arg-type]
        *at(16.0, 34.2), *at(31.6, 34.2, 0.05),
        box(11.0, 14.0 + 0.2, 37.0, 16.0, bevel=0.5, seed=822, **BOARD),  # type: ignore[arg-type]
        *[sr.moved(part, 14.4, 0.2, 0.68, 0.0) for part in stony(jar(True))],
    ]


def staffs_leaning() -> list[Part]:
    """A narrow frame three tall staffs lean in, waiting for their tags."""
    parts: list[Part] = [
        ball((18.0, 59.4), 16.0, 1.9, colour=S0, seam=False),
        box(4.0, 20.0, 32.0, 23.0, bevel=0.6, seed=831, **BOARD),  # type: ignore[arg-type]
    ]
    for head, x, lean in (("moon", 11.4, -0.10), ("ring", 26.0, 0.12), ("crook", 18.6, 0.02)):
        parts += faded(faded(_laid(head, x, 37.0, lean, 44.0, 0.8)))
    return parts + [
        rod((4.6, 17.0), (2.8, 59.0), 1.5, seed=832, **WOOD), rod((31.4, 17.0), (33.2, 59.0), 1.5, seed=833, **WOOD),  # type: ignore[arg-type]
        box(3.0, 37.4, 33.0, 40.4, bevel=0.6, seed=834, **BOARD), box(1.6, 53.4, 34.4, 57.6, bevel=0.8, seed=835, **BOARD),  # type: ignore[arg-type]
        *[ball((x, y), 0.6, 0.6, **IRON) for x in (4.2, 32.0) for y in (38.9, 55.5)],  # type: ignore[arg-type]
    ]


def chain_frame() -> list[Part]:
    """An iron frame with chains and a hook, for letting heavy lids down; nothing hangs from it now."""
    def chain(x: float, y0: float, links: int, sway: float) -> list[Part]:
        return [part for k in range(links) for part in (
            [ring((x + sway * k * k / links, y0 + k * 3.3), 1.75, 0.8, **STONE)] if k % 2 == 0 else [rod((x + sway * k * k / links, y0 + k * 3.3 - 1.7), (x + sway * k * k / links, y0 + k * 3.3 + 1.7), 0.75, **STONE)])]  # type: ignore[arg-type]
    return [
        ball((22.0, 58.8), 20.0, 2.0, colour=S0, seam=False),
        *[rod((x, 50.0), (x + d, 59.0), 1.2, **STONE) for x, d in ((5.0, 5.4), (39.0, -5.4))],  # type: ignore[arg-type]
        rod((5.0, 5.0), (5.0, 59.0), 1.7, **STONE), rod((39.0, 5.0), (39.0, 59.0), 1.7, **STONE),  # type: ignore[arg-type]
        rod((2.4, 5.0), (41.6, 5.0), 1.9, **STONE),  # type: ignore[arg-type]
        rod((5.6, 14.0), (13.0, 6.0), 1.0, **STONE), rod((38.4, 14.0), (31.0, 6.0), 1.0, **STONE),  # type: ignore[arg-type]
        *chain(14.6, 8.4, 8, 0.1), *chain(30.0, 8.4, 6, -0.12), *chain(22.4, 8.4, 10, 0.05),
        spine([(22.8, 40.6), (22.9, 44.0), (25.6, 45.4), (26.0, 42.4)], 1.0, 0.6, **STONE),  # type: ignore[arg-type]
    ]


def coffin_lid() -> list[Part]:
    """A stone lid stood on its end, a staff carved down it where a name would be."""
    side = [(9.0, 2.4), (22.0, 2.4), (28.0, 14.0), (23.4, 58.0), (7.6, 58.0), (3.0, 14.0)]
    inner = [(10.4, 5.4), (20.6, 5.4), (25.0, 14.4), (21.4, 54.6), (9.6, 54.6), (6.0, 14.4), (10.4, 5.4)]
    return [
        ball((16.0, 58.4), 14.0, 2.0, colour=S0, seam=False),
        poly([(x + 2.4, y + 0.4) for x, y in side], bevel=0.8, colour=S0),
        poly(side, bevel=1.5, seed=841, **STONE),  # type: ignore[arg-type]
        strokes([inner], S0, 0.42), strokes([[(x + 0.6, y + 0.6) for x, y in inner[:3]]], S2, 0.24),
        ring((15.5, 16.6), 5.0, 3.4, colour=S0, seam=False), rod((15.5, 21.4), (15.5, 49.0), 0.95, colour=S0, seam=False),
        strokes([[(16.8, 22.0), (16.8, 49.0)]], S2, 0.24),
        strokes([[(10.6, 30.0), (13.0, 30.0)], [(18.4, 30.0), (20.8, 30.0)], [(11.0, 34.0), (13.0, 34.0)], [(18.4, 34.0), (20.4, 34.0)]], S0, 0.36),
        strokes([[(27.0, 17.0), (23.0, 21.0), (24.0, 25.4), (20.6, 28.0)], [(7.8, 52.0), (10.6, 50.0), (11.0, 46.6)]], OUTLINE, 0.36),
    ]


def crate_stack() -> list[Part]:
    """Crates nobody has opened, two and one on them, askew."""
    def at(x: float, y: float, turn: float = 0.0) -> list[Part]:
        return about(crate(), (12.0, 22.0), x - 12.0, y - 22.0, turn)
    return [ball((24.0, 47.0), 23.0, 2.2, colour=S0, seam=False), *at(12.8, 46.4), *at(33.6, 46.8), *at(22.0, 27.4, -0.07), *[sr.moved(part, 14.6, -0.6 + 1.0, 0.5, 0.05) for part in crate(True)]]


def stub_bucket() -> list[Part]:
    """A bucket of burnt stubs, kept to be melted down again."""
    return [
        ball((12.0, 21.4), 8.6, 1.4, colour=S0, seam=False),
        poly([(4.6, 9.4), (19.4, 9.4), (17.6, 21.4), (6.4, 21.4)], bevel=1.2, seed=751, **IRON),  # type: ignore[arg-type]
        ball((12.0, 9.4), 7.4, 2.1, colour=OUTLINE, seam=False),
        *[box(x - 1.2, y, x + 1.2, y + 4.4, bevel=0.7, seed=752 + i, **WAX) for i, (x, y) in enumerate(((7.4, 6.4), (10.4, 4.8), (13.4, 6.0), (16.4, 6.8)))],  # type: ignore[arg-type]
        strokes([[(5.0, 11.6), (19.0, 11.6)]], S2, 0.26), strokes([[(5.6, 18.4), (18.4, 18.4)]], OUTLINE, 0.3),
    ]


def tally() -> list[Part]:
    """A tally in chalk on the floor, by fives, the last one not finished."""
    lines: list[list[Point]] = []
    for row in range(2):
        for five in range(4 - row):
            x, y = 3.0 + five * 9.6, 3.0 + row * 9.6
            count = 2 if row == 1 and five == 2 else 4
            lines += [[(x + k * 1.9, y + (k % 2) * 0.5), (x + k * 1.9 - 0.4, y + 6.0)] for k in range(count)]
            if count == 4:
                lines.append([(x - 1.2, y + 5.0), (x + 7.0, y + 1.2)])
    return [strokes(lines, S2, 0.42)]


def runner() -> list[Part]:
    """A worn runner: dull cloth, a border, a row of lozenges, holes the floor shows through."""
    def cloth(x: float, y: float) -> bool:
        frayed = 2.4 + sr._hash(int(y * 1.0), 3, 7) % 4 * 0.7
        frayed_r = 2.0 + sr._hash(int(y * 1.0), 5, 9) % 4 * 0.7
        holes = ((31.0, 13.0, 3.2, 2.2), (92.0, 34.0, 4.4, 2.6), (70.0, 8.0, 2.2, 1.5))
        return frayed < x < 128.0 - frayed_r and not any(((x - hx) / rx) ** 2 + ((y - hy) / ry) ** 2 < 1.0 + 0.4 * math.sin(x * 2.0 + y) for hx, hy, rx, ry in holes)
    oil0, oil1, _ = PALETTE["Oil"]
    parts: list[Part] = [
        box(0.0, 2.0, 128.0, 46.0, bevel=0.0, colour=oil1, seam=False),
        strokes([[(0.0, y), (128.0, y)] for y in (4.6, 43.4)], W0, 0.9), strokes([[(0.0, y), (128.0, y)] for y in (7.4, 40.6)], W1, 0.35),
    ]
    for i in range(8):
        cx = 12.0 + i * 15.0
        parts += [
            poly([(cx - 5.6, 24.0), (cx, 14.0), (cx + 5.6, 24.0), (cx, 34.0)], bevel=0.0, colour=W0, seam=False),
            strokes([[(cx - 3.0, 24.0), (cx, 18.6), (cx + 3.0, 24.0), (cx, 29.4), (cx - 3.0, 24.0)]], W1, 0.32),
        ]
    # Worn down to its threads along its middle, where everyone walked.
    parts += [strokes([[(x, 22.0 + sr._hash(x, 1) % 5), (x + 4.0 + sr._hash(x, 2) % 6, 22.0 + sr._hash(x, 1) % 5)] for x in range(6, 120, 7)], oil0, 0.3)]
    return [ga.clipped(part, ga.remembered(cloth)) for part in parts]


def _arc(c: Point, r: float, a0: float, a1: float) -> list[Point]:
    steps = max(4, int(abs(a1 - a0) * r / 2.0))
    return [(c[0] + math.cos(lerp(a0, a1, i / steps)) * r, c[1] + math.sin(lerp(a0, a1, i / steps)) * r) for i in range(steps + 1)]


def _groove(lines: list[list[Point]], r: float = 0.4) -> list[Part]:
    """A line cut in the floor: dark, its lower right lip catching the light."""
    return [strokes([[(x + 0.6, y + 0.6) for x, y in line] for line in lines], S2, r * 0.55), strokes(lines, S0, r)]


def floor_ring() -> list[Part]:
    """A round place for contests, cut in the floor: two rings, worn through in places, a notch at
    each of twelve steps, and round it who stood here, tallied in fives."""
    c = (80.0, 80.0)
    lines: list[list[Point]] = []
    for r, breaks in ((74.0, (0.4, 2.7, 4.4)), (66.0, (1.3, 3.6, 5.5))):
        for i, start in enumerate(breaks):
            end = breaks[(i + 1) % 3] + (TAU if i == 2 else 0.0)
            lines.append(_arc(c, r, start + 0.12, end - 0.10))
    for i in range(12):
        a = i * TAU / 12.0
        lines.append([(c[0] + math.cos(a) * r, c[1] + math.sin(a) * r) for r in ((66.0, 58.0) if i % 3 == 0 else (66.0, 62.0))])
    for i, a in enumerate((0.26, 0.8, 1.9, 2.4, 3.4, 4.0, 5.0, 5.8)):
        for k in range(3 + (i * 2) % 3):
            b = a + k * 0.036
            lines.append([(c[0] + math.cos(b) * r, c[1] + math.sin(b) * r) for r in (68.4, 71.8)])
    lines.append(_arc(c, 18.0, 0.3, 5.7))
    lines += [[(c[0] + math.cos(a) * 18.0, c[1] + math.sin(a) * 18.0), (c[0] + math.cos(a) * 25.0, c[1] + math.sin(a) * 25.0)] for a in (0.785, 2.356, 3.927, 5.498)]
    return _groove(lines, 0.66)


TAU = math.tau


def medallion() -> list[Part]:
    """A round stone let into the floor, a staff's spiral cut in it, a third of it broken away."""
    c = (32.0, 32.0)
    keep = ga.remembered(lambda x, y: y - x * 0.5 < 33.0 + math.sin(x * 0.5) * 1.6 or y - x * 0.5 < 20.0)
    spiral = [(c[0] + math.cos(t * 0.35) * (17.0 - t * 0.4), c[1] + math.sin(t * 0.35) * (17.0 - t * 0.4)) for t in range(38)]
    lines = [_arc(c, 28.0, 0.0, TAU), _arc(c, 23.0, 0.0, TAU), spiral]
    lines += [[(c[0] + math.cos(a) * 23.0, c[1] + math.sin(a) * 23.0), (c[0] + math.cos(a) * 28.0, c[1] + math.sin(a) * 28.0)] for a in [i * TAU / 16.0 for i in range(16)]]
    return [ga.clipped(part, keep) for part in _groove(lines, 0.42)]


def drain() -> list[Part]:
    """An iron grate over a drain."""
    return [
        box(3.0, 5.0, 29.0, 27.0, bevel=0.0, corner=1.6, colour=S0, seam=False), box(5.0, 7.0, 27.0, 25.0, bevel=0.0, corner=0.8, colour=OUTLINE, seam=False),
        *[rod((x, 7.0), (x, 25.0), 0.8, seam=False, colour=S1) for x in (8.0, 12.0, 16.0, 24.0)], strokes([[(x - 0.4, 7.4), (x - 0.4, 24.6)] for x in (8.0, 12.0, 16.0, 24.0)], S2, 0.22),
        rod((20.4, 7.0), (19.2, 16.0), 0.8, seam=False, colour=S1), rod((5.0, 16.0), (27.0, 16.0), 0.8, seam=False, colour=S1),
    ]


def claw_marks() -> list[Part]:
    """Four long scratches in the stone, and four more across them."""
    lines = [[(6.0 + i * 5.0, 8.0 + i * 1.6), (13.0 + i * 5.2, 17.0 + i * 1.0), (17.0 + i * 5.6, 28.0 + (i % 2) * 3.0)] for i in range(4)]
    lines += [[(44.0 - i * 1.4, 6.0 + i * 4.4), (36.0 - i * 1.0, 12.0 + i * 4.6), (24.0 - (i % 2) * 3.0, 16.0 + i * 4.8)] for i in range(3)]
    return _groove(lines, 0.45)


def nest() -> list[Part]:
    """What sleeps here made itself a bed: straw and torn cloth pressed into a ring, staffs and bones
    dragged in round it."""
    c = (48.0, 36.0)
    straw: dict[str, list[list[Point]]] = {W0: [], W1: [], PALETTE["Oil"][1]: []}
    colours = list(straw)
    for i in range(230):
        a = i * 2.399963
        r = 0.62 + (sr._hash(i, 1) % 100) / 100.0 * 0.36
        x, y = c[0] + math.cos(a) * 42.0 * r, c[1] + math.sin(a) * 27.0 * r
        turn = a + math.pi / 2.0 + (sr._hash(i, 2) % 100 - 50) / 90.0
        long = 2.6 + sr._hash(i, 3) % 4
        straw[colours[sr._hash(i, 4) % 3]].append([(x - math.cos(turn) * long, y - math.sin(turn) * long * 0.7), (x + math.cos(turn) * long, y + math.sin(turn) * long * 0.7)])
    return [
        *[strokes(lines, colour, 0.36) for colour, lines in straw.items()],
        *[dull(part) if part.colour is None else part for part in [*_bone((14.0, 20.0), (24.0, 12.0), 0.9, 451), *_bone((70.0, 58.0), (82.0, 52.0), 0.9, 452), *skull_at(80.0, 22.0, 0.8, 453)]],
        *_laid("crook", 26.0, 56.0, 1.2, 26.0),
    ]


# --- the workbench and the staff rack -----------------------------------------------------------
#
# 64 by 32 units, as the sarcophagi: the wall under each is the whole of it (`Block`).


def workbench() -> list[Part]:
    """Where staffs were mended until it was easier to make a new one: one lies in the vice still."""
    parts: list[Part] = [box(2.4, 17.0, 61.6, 30.6, bevel=0.0, colour=S0)]
    for k, x in enumerate((1.4, 31.0, 56.8)):
        parts.append(box(x, 16.0, x + 5.6, 31.4, bevel=0.9, corner=0.3, seed=340 + k, **WOOD))  # type: ignore[arg-type]
    parts += [
        box(7.4, 26.4, 56.6, 29.6, bevel=0.6, seed=343, **BOARD),  # type: ignore[arg-type]
        *_book(10.0, 26.4, 9.0, 2.6, "Oil"), *_laid("crook", 45.0, 24.4, -1.5, 18.0, 0.5),
        box(8.0, 18.0, 29.6, 24.0, bevel=0.7, corner=0.3, seed=344, **BOARD),  # type: ignore[arg-type]
        ball((18.8, 21.2), 1.3, 1.1, **IRON),  # type: ignore[arg-type]
        poly([(1.0, 3.4), (62.8, 2.6), (63.4, 15.8), (0.6, 16.4)], bevel=1.0, seed=345, **BOARD),  # type: ignore[arg-type]
        poly([(0.6, 15.6), (63.4, 15.2), (63.4, 18.2), (0.6, 18.8)], bevel=0.8, seed=346, **WOOD),  # type: ignore[arg-type]
        strokes([[(2.0, 7.6), (62.0, 7.0)], [(1.6, 11.8), (62.6, 11.2)]], W0, 0.3),
        # The vice, the staff in it, and the half of another beside it.
        *_laid("moon", 25.0, 8.2, -1.56, 36.0, 0.72),
        box(29.4, 4.6, 32.6, 12.6, bevel=0.7, corner=0.4, seed=347, **IRON), box(34.0, 4.6, 37.2, 12.6, bevel=0.7, corner=0.4, seed=348, **IRON),  # type: ignore[arg-type]
        rod((32.0, 13.6), (32.0, 17.4), 0.7, **IRON), rod((29.6, 17.2), (34.4, 17.2), 0.6, **IRON),  # type: ignore[arg-type]
        rod((44.6, 12.8), (54.6, 11.6), 1.0, seed=349, **WOOD), strokes([[(54.4, 10.8), (55.8, 11.4), (54.4, 11.8), (55.6, 12.4)]], W2, 0.3),  # type: ignore[arg-type]
        # A saw, shavings, a candle's end.
        poly([(42.0, 5.0), (52.6, 4.2), (52.6, 6.6), (42.0, 7.6)], bevel=0.4, **IRON), rod((53.0, 5.2), (55.4, 5.0), 1.1, **WOOD),  # type: ignore[arg-type]
        *[ring((x, y), 1.0, 0.5, colour=W2, seam=False) for x, y in ((40.4, 13.6), (43.2, 14.4), (47.8, 14.2))],
        ball((59.2, 12.6), 2.8, 1.0, lean=0.3, **WAX), rod((59.2, 8.6), (59.2, 12.2), 1.3, **WAX), rod((59.2, 7.6), (59.3, 6.6), 0.3, colour=OUTLINE, seam=False),  # type: ignore[arg-type]
    ]
    return parts


def staff_rack() -> list[Part]:
    """A rack of worn-out staffs, a gap where somebody still wanted theirs."""
    parts: list[Part] = [box(2.6, 8.0, 61.4, 30.4, bevel=0.0, colour=S0), box(2.0, 14.6, 62.0, 17.0, bevel=0.6, seed=361, **BOARD)]  # type: ignore[arg-type]
    for k, (head, x, lean) in enumerate((("ring", 9.6, 0.05), ("claw", 17.4, -0.04), ("leaf", 25.6, 0.07), ("moon", 40.4, -0.06), ("crook", 48.2, 0.05), ("ring", 55.6, -0.05))):
        parts += faded(_laid(head, x, 20.6 + (k % 2) * 0.8, lean, 24.0, 0.6))
    parts += [
        box(1.2, 20.0, 62.8, 23.0, bevel=0.7, seed=362, **BOARD),  # type: ignore[arg-type]
        box(0.8, 27.0, 63.2, 31.4, bevel=0.9, corner=0.4, seed=363, **BOARD),  # type: ignore[arg-type]
        box(0.6, 2.4, 4.6, 31.4, bevel=0.9, corner=0.5, seed=364, **WOOD), box(59.4, 2.4, 63.4, 31.4, bevel=0.9, corner=0.5, seed=365, **WOOD),  # type: ignore[arg-type]
        *[ball((x, y), 0.6, 0.6, **IRON) for x in (2.6, 61.4) for y in (15.8, 21.4, 29.2)],  # type: ignore[arg-type]
        # The label under the gap: whoever took it wrote it down.
        box(29.8, 19.6, 36.4, 23.6, bevel=0.4, **WAX), strokes([[(31.0, 21.0), (35.2, 20.8)], [(31.0, 22.4), (34.0, 22.2)]], W0, 0.24),  # type: ignore[arg-type]
    ]
    return parts


# --- the files ----------------------------------------------------------------------------------

# Flat things of the floor and flames: no outline round them.
UNOUTLINED = {"tally", "flame", "runner", "floor_ring", "medallion", "drain", "claw_marks", "nest"}


def looks() -> dict[Path, Look]:
    """Every file: how its frame is drawn, a frame's size (world units), its frames, and whether it
    has an outline."""
    table: dict[Path, Look] = {}

    def room(name: str, draw: Callable[[], list[Part]], w: int, h: int, suffix: str = "png", folder: Path = CRYPT) -> None:
        table[folder / f"{name}@2x.{suffix}"] = (lambda _frame: draw(), w, h, 1, name not in UNOUTLINED)

    for name, draw in (("candles", candles), ("skull", skull), ("rubble", rubble)):
        room(name, draw, 32, 32, "svg")
    room("bone_pile", bone_pile, 32, 16, "svg")
    room("sarcophagus", sarcophagus, 64, 32, "svg")
    room("fallen_column", fallen_column, 64, 32, "svg")
    for name, draw in (("candles_stand", candles_stand), ("candles_skull", candles_skull), ("candles_stubs", candles_stubs), ("skull_side", skull_side), ("skull_sunk", skull_sunk),
                       ("rubble_flag", rubble_flag), ("rubble_carved", rubble_carved), ("books", books), ("papers", papers), ("shards", shards), ("drain", drain)):
        room(name, draw, 32, 32)
    room("bone_pile_ribs", bone_pile_ribs, 32, 16)
    room("bone_pile_long", bone_pile_long, 32, 16)
    room("sarcophagus_open", sarcophagus_open, 64, 32)
    room("sarcophagus_shelf", sarcophagus_shelf, 64, 32)
    room("workbench", workbench, 64, 32, folder=FLOORS)
    room("staff_rack", staff_rack, 64, 32, folder=FLOORS)
    room("staff_heap", staff_heap, 56, 32)
    room("staff_put_away", staff_put_away, 48, 20)
    room("candle_box", candle_box, 32, 24, folder=FLOORS)
    room("snuffer", snuffer, 48, 16, folder=FLOORS)
    room("step_ladder", step_ladder, 32, 48, folder=FLOORS)
    # What stands by a bank in a room with no pillar, one of a kind each, to throw its long shade.
    for name, draw, w, h in (("old_wizard", old_wizard, 32, 64), ("urn_stack", urn_stack, 48, 60), ("staffs_leaning", staffs_leaning, 36, 62),
                             ("chain_frame", chain_frame, 44, 62), ("coffin_lid", coffin_lid, 32, 62), ("crate_stack", crate_stack, 48, 50)):
        room(name, draw, w, h, folder=FLOORS)
    room("stub_bucket", stub_bucket, 24, 24)
    room("tally", tally, 40, 20)
    room("runner", runner, 128, 48, folder=FLOORS)
    room("floor_ring", floor_ring, 160, 160, folder=FLOORS)
    room("medallion", medallion, 64, 64, folder=FLOORS)
    room("claw_marks", claw_marks, 48, 32)
    room("nest", nest, 96, 72, folder=FLOORS)
    table[CRYPT / "flame@2x.png"] = (flame, FLAME_W, FLAME_H, FLAME_FRAMES, False)

    folder = PROPS / "crypt_pillar"
    table[folder / "intact@2x.svg"] = (lambda _f: pillar(), PILLAR_W, PILLAR_H, 1, True)
    table[folder / "cracking@2x.png"] = (pillar_cracking, PILLAR_W, PILLAR_H, 6, True)
    table[folder / "splitting@2x.png"] = (pillar_splitting, PILLAR_W, PILLAR_H, 7, True)
    table[folder / "collapsing@2x.png"] = (pillar_collapsing, PILLAR_W, PILLAR_H, 9, True)
    for way in ROOTS:
        table[folder / f"roots_{way}@2x.png"] = (lambda _f, way=way: _in_roots_frame(roots(way)), ROOTS_W, ROOTS_H, 1, True)  # type: ignore[misc]
        table[folder / f"roots_{way}_falling@2x.png"] = (lambda f, way=way: _in_roots_frame(roots_falling(way, f)), ROOTS_W, ROOTS_H, 9, True)  # type: ignore[misc]
    folder = PROPS / "cracked_pillar"
    table[folder / "intact@2x.svg"] = (lambda _f: block_pillar(), 24, 48, 1, True)
    table[folder / "cracked@2x.svg"] = (lambda f: block_cracking(f, BLOCK_CRACK_FRAMES), 24, 48, BLOCK_CRACK_FRAMES, True)
    table[folder / "rubble@2x.svg"] = (lambda f: block_collapsing(f, BLOCK_FALL_FRAMES), 24, 48, BLOCK_FALL_FRAMES, True)
    table[folder / "intact_statue@2x.png"] = (lambda _f: statue(), 24, 48, 1, True)
    table[folder / "cracked_statue@2x.png"] = (lambda f: statue_cracking(f, BLOCK_CRACK_FRAMES), 24, 48, BLOCK_CRACK_FRAMES, True)
    table[folder / "rubble_statue@2x.png"] = (lambda f: statue_collapsing(f, BLOCK_FALL_FRAMES), 24, 48, BLOCK_FALL_FRAMES, True)
    folder = PROPS / "burial_jar"
    for end, pot, suffix in (("", False, "svg"), ("_pot", True, "png")):
        table[folder / f"idle{end}@2x.{suffix}"] = (lambda _f, pot=pot: jar(pot), 24, 24, 1, True)  # type: ignore[misc]
        table[folder / f"shattered{end}@2x.{suffix}"] = (lambda f, pot=pot: jar_shattering(pot, f), 24, 24, JAR_FRAMES, True)  # type: ignore[misc]
    folder = PROPS / "crate"
    table[folder / "idle@2x.svg"] = (lambda _f: crate(), 24, 24, 1, True)
    table[folder / "cracked@2x.svg"] = (lambda _f: crate(True), 24, 24, 1, True)
    table[folder / "broken@2x.svg"] = (crate_breaking, 24, 24, CRATE_FRAMES, True)
    return table


def _closed(drawn: Canvas) -> Canvas:
    """`drawn` with what reaches its frame's edge closed in by its outline there (a piece that flies as
    far as the frame goes), so no frame looks cut."""
    for y, row in enumerate(drawn.pixels):
        for x, colour in enumerate(row):
            if colour is not None and (y in (0, drawn.height - 1) or x in (0, drawn.width - 1)):
                row[x] = OUTLINE
    return drawn


# The files drawn so far.
_drawn: dict[Path, Canvas] = {}


def picture(path: Path) -> Canvas:
    """The file at `path`, drawn once, however often it is asked for."""
    if path not in _drawn:
        _drawn[path] = _draw(path)
    return _drawn[path]


def _draw(path: Path) -> Canvas:
    draw, w, h, frames, outlined = looks()[path]
    canvas = Canvas(w * sr.DETAIL * frames, h * sr.DETAIL)
    for frame in range(frames):
        drawn = sr.draw(draw(frame), w, h, outline=outlined)
        canvas.blit(_closed(drawn) if outlined else drawn, frame * w * sr.DETAIL, 0)
    return canvas


def names_of(path: Path) -> set[str]:
    """What the command line may call `path` by: a prop's folder, or a room's piece."""
    return {path.parent.name} if path.is_relative_to(PROPS) else {path.name.split("@")[0]}


def draw_all(paths: list[Path]) -> dict[Path, Canvas]:
    """Every one of `paths` drawn, those not drawn yet on every core."""
    missing = [path for path in paths if path not in _drawn]
    if missing:
        with ProcessPoolExecutor() as pool:
            _drawn.update(zip(missing, pool.map(_draw, missing)))
    return {path: _drawn[path] for path in paths}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("names", nargs="*", help="only these (a piece's name, or a prop's folder)")
    args = parser.parse_args(argv)
    paths = list(looks())
    unknown = set(args.names) - {name for path in paths for name in names_of(path)}
    if unknown:
        parser.error(f"no such thing: {', '.join(sorted(unknown))}")
    chosen = [path for path in paths if not args.names or names_of(path) & set(args.names)]
    status = 0
    for path, canvas in draw_all(chosen).items():
        data = canvas.png() if path.suffix == ".png" else canvas.svg().encode("utf-8")
        if not args.check:
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(data)
            print(f"wrote {path.relative_to(ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(ROOT)} differs from what tools/crypt_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
