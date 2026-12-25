#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""PROTOTYPE, for the picture round of the gardens' new look (2026-12-25), not for main: writes one of three whole looks
over the gardens' grounds, edge, hedges, beds, what lies on the floor, the rim, the air and the light, and lays them in
gardens_knot and rake_lawn. It needs numpy and Pillow; what is picked is built in the gardens' own tools instead.

    python3 tools/garden_look_round.py shadow|window|wild [framed]

It starts from the files as they are in `BASE`, so one look never lies over another.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BASE = "origin/main"
ROOMS = ROOT / "content/rooms/gardens"
LYING = ROOMS / "lying"
TILES = ROOT / "art/tilesets/gardens"
PROPS = ROOT / "content/props"
OUT = (20, 18, 31)
SIZES = {"gardens_knot": (832, 576), "rake_lawn": (896, 576)}
HEDGES = {"hedge": (32, 32), "hedge_wide": (128, 32), "hedge_long": (32, 128)}
WEST = np.array([-0.72, -0.42, 0.55])
MOON = np.array([-0.38, -0.62, 0.68])

LOOKS: dict[str, dict] = {
    # The castle's shadow has already reached the lawn.
    "shadow": dict(
        lawn=("#23453f", "#1f3c3a"), light=("#2c5548", "#274c43"), gravel=("#5e4f60", "#54465a"), kerb="#33293a",
        yew=["#0f1a22", "#17292d", "#213c38", "#325343", "#4d6f49"], rim=(255, 158, 74), sun=WEST, rake=(214, 178, 170), stone="#5a4a5e",
        blaze=1.7, ambient=0.58, shade=(0.84, 0.86, 1.0), lift=1.55, mist=((0.55, 0.44, 0.7), 0.14), motes=("spark", "fire"), rate=9.0,
        lamp=(1.0, 0.68, 0.34), pool=(255, 190, 96), throw=100, dark=(18, 14, 44, 120), edge=("#2c2234", "#43334a", "#150e1c")),
    # He is watching you from the window.
    "window": dict(
        lawn=("#254a48", "#214240"), light=("#30605a", "#2b5751"), gravel=("#7f8a9e", "#768196"), kerb="#2a3040",
        yew=["#0c1420", "#13242f", "#1b3a41", "#2f5d5c", "#5b8f88"], rim=(196, 226, 236), sun=MOON, rake=(226, 236, 250), stone="#66708a",
        ambient=0.58, shade=(0.74, 0.9, 1.0), lift=1.55, mist=None, motes=("bone", "ice"), rate=5.0,
        lamp=(1.0, 0.76, 0.46), pool=(255, 196, 116), dark=(6, 10, 30, 130), edge=("#232a3c", "#36405a", "#121624")),
    # Half of it is still cut every day; the other half has won.
    "wild": dict(
        lawn=("#3c5236", "#364a33"), light=("#475f3c", "#405738"), gravel=("#75694f", "#6b6049"), kerb="#33302a",
        yew=["#101a14", "#1b2c1c", "#2b4427", "#456333", "#768c45"], rim=(206, 208, 120), sun=MOON, rake=(226, 214, 168), stone="#5c5a52",
        ambient=0.6, shade=(0.88, 1.0, 0.84), lift=1.5, mist=((0.7, 0.82, 0.6), 0.34), motes=("spark", "leaf"), rate=16.0,
        lamp=(1.0, 0.78, 0.4), pool=(255, 206, 110), dark=(10, 18, 16, 130), edge=("#2b2a22", "#423f30", "#141510")),
}


def rgb(name: str) -> tuple[int, int, int]:
    return (int(name[1:3], 16), int(name[3:5], 16), int(name[5:7], 16))


def base(path: str) -> str:
    return subprocess.run(["git", "show", f"{BASE}:{path}"], cwd=ROOT, check=True, capture_output=True, text=True).stdout


def noise(h: int, w: int, scale: float, dice: np.random.Generator) -> np.ndarray:
    """Smooth noise, 0 to 1."""
    grid = dice.random((int(h / scale) + 3, int(w / scale) + 3)).astype(np.float32)
    big = Image.fromarray(grid).resize((int(grid.shape[1] * scale), int(grid.shape[0] * scale)), Image.BICUBIC)
    return np.clip(np.asarray(big)[:h, :w], 0, 1)


def blank(w: float, h: float) -> np.ndarray:
    """A clear picture `w` x `h` world units, 2 pixels each."""
    return np.zeros((int(h * 2), int(w * 2), 4), np.float32)


def over(under: np.ndarray, colour, alpha: np.ndarray) -> None:
    """`colour` laid over `under` where `alpha` (0 to 1) says."""
    a, was = alpha[..., None], under[..., 3:4] / 255.0
    full = a + was * (1 - a)
    col = np.broadcast_to(np.asarray(colour, np.float32), under.shape[:2] + (3,))
    under[..., :3] = np.where(full > 0, (col * a + under[..., :3] * was * (1 - a)) / np.maximum(full, 1e-6), 0)
    under[..., 3:4] = full * 255


def save(picture: np.ndarray, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.clip(picture + 0.5, 0, 255).astype(np.uint8), "RGBA").save(path, optimize=True)


# --- leaves ---------------------------------------------------------------------------------------


def foliage(mask: np.ndarray, nx: np.ndarray, ny: np.ndarray, look: dict, seed: int, lift: float = 0.0, cell: int = 7, rough: float = 0.75) -> np.ndarray:
    """A clipped mass filling `mask` whose surface leans `nx`, `ny`: clumps of leaves each lit by themselves."""
    h, w = mask.shape
    dice = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    best, bx, by, tone = np.full((h, w), 1e9), np.zeros((h, w)), np.zeros((h, w)), np.zeros((h, w))
    for gy in range(-1, h // cell + 2):
        for gx in range(-1, w // cell + 2):
            cx, cy = (gx + dice.random()) * cell, (gy + dice.random()) * cell
            x0, x1, y0, y1 = max(0, int(cx - cell * 1.6)), min(w, int(cx + cell * 1.6)), max(0, int(cy - cell * 1.6)), min(h, int(cy + cell * 1.6))
            if x0 >= x1 or y0 >= y1:
                continue
            part = (slice(y0, y1), slice(x0, x1))
            d = (xs[part] - cx) ** 2 + (ys[part] - cy) ** 2 * 1.5
            near = d < best[part]
            best[part] = np.where(near, d, best[part])
            bx[part], by[part] = np.where(near, (xs[part] - cx) / cell, bx[part]), np.where(near, (ys[part] - cy) / cell, by[part])
            tone[part] = np.where(near, dice.uniform(-0.09, 0.09), tone[part])
    ax, ay = nx + bx * rough, ny + by * rough
    az = np.sqrt(np.maximum(0.05, 1.3 - ax * ax - ay * ay))
    long = np.sqrt(ax * ax + ay * ay + az * az)
    sun = look["sun"]
    grain = np.repeat(np.repeat(dice.uniform(-0.12, 0.12, (h // 2 + 1, w // 2 + 1)), 2, 0), 2, 1)[:h, :w]
    lit = (ax * sun[0] + ay * sun[1] + az * sun[2]) / long
    lit = (lit - 0.55) * 1.5 + 0.5 + tone + grain + lift
    ramp = np.array([rgb(c) for c in look["yew"]], np.float32)
    step = np.clip(np.digitize(lit, [0.12, 0.42, 0.7, 0.93]), 0, 4)
    found = np.zeros((h, w, 4), np.float32)
    found[..., :3], found[..., 3] = ramp[step], np.where(mask, 255, 0)
    # The last light, or the moon's, caught along the sides that face it.
    facing = (nx * sun[0] + ny * sun[1])
    edge = (facing > 0.3) & (lit > 0.62) & mask
    much = np.minimum((0.18 + np.clip((lit - 0.62) * 1.1, 0, 0.5)) * look.get("blaze", 1.0), 0.85)[edge][:, None]
    found[edge, :3] = found[edge, :3] * (1 - much) + np.array(look["rim"], np.float32) * much
    found[~mask] = 0
    return found


def outlined(picture: np.ndarray) -> np.ndarray:
    solid = picture[..., 3] > 0
    pad = np.pad(solid, 1)
    inner = pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    picture[solid & ~inner, :3] = OUT
    return picture


def hedge(wide: int, deep: int, high: int, look: dict, seed: int, battled: bool = False) -> np.ndarray:
    """A clipped hedge with a rounded back: its top a barrel along its length, its front falling into the dark."""
    w, h, face = wide * 2, (deep + 30) * 2, high * 2
    mask = np.zeros((h, w), bool)
    top, lip = h - deep * 2 - face, h - face
    mask[top:] = True
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    nx, ny, lift = np.zeros((h, w), np.float32), np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)
    along = wide >= deep
    across_y = np.clip((ys - top) / (deep * 2) * 2 - 1, -1, 1)
    across_x = xs / (w - 1) * 2 - 1
    ny = np.where(ys < lip, np.sign(across_y) * np.abs(across_y) ** (1.0 if along else 7) * 0.9, 0)
    nx = np.sign(across_x) * np.abs(across_x) ** (1.0 if not along else 9) * 0.9
    front = ys >= lip
    down = np.clip((ys - lip) / max(1, face), 0, 1)
    ny = np.where(front, 0.75, ny)
    nx = np.where(front, nx * 0.5, nx)
    lift = np.where(front, -0.12 - 0.5 * down, 0)
    if battled:
        # Cut like the castle's own battlements: every other block stands a little higher, with a face of its own.
        run = xs if along else ys - top
        block = ((run // 32) % 2 == 0)
        into = run % 32
        if along:
            lift = np.where(~front & block, 0.16, np.where(~front, -0.3, lift))
            lift = np.where(front & block & (ys < lip + 6), 0.28, lift)
            lift = np.where(~front & ~block & (into < 5), -0.6, lift)
        else:
            lift = np.where(~front & block, 0.16, np.where(~front, -0.26, lift))
            lift = np.where(~front & ~block & (into < 9), -0.75, lift)
        nx = np.where(block & (into < 3) & along & ~front, -0.8, nx)
        ny = np.where(block & (into < 3) & (not along) & ~front, -0.8, ny)
    found = foliage(mask, nx, ny, look, seed, lift)  # type: ignore[arg-type]
    crown = (ys >= lip - 3) & (ys < lip) & (np.random.default_rng(seed).random((h, w)) < 0.8)
    found[crown, :3] = rgb(look["yew"][4 if not battled else 3])
    found[h - 6:, :, :3] *= 0.55
    return outlined(found)


def solid(shape: list[tuple], w: int, h: int, look: dict, seed: int) -> np.ndarray:
    """A clipped bush of round pieces (x, y, rx, ry, how pointed its top is) in art pixels, back to front."""
    found = np.zeros((h, w, 4), np.float32)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    for i, (x, y, rx, ry, point) in enumerate(shape):
        v = (ys - y) / ry
        half = rx * (np.sqrt(np.clip(1 - v * v, 0, 1)) if point == 0 else np.clip((v + 1) / 2, 0, 1) ** point * (v < 1))
        mask = (np.abs(xs - x) <= half) & (np.abs(v) <= 1)
        nx = np.clip((xs - x) / np.maximum(half, 1), -1, 1)
        part = outlined(foliage(mask, nx * 0.9, v * 0.6 if point == 0 else v * 0.1, look, seed + i))
        found = np.where(part[..., 3:4] > 0, part, found)
    return found


def tufts(picture: np.ndarray, chance: np.ndarray, look: dict, seed: int, tall: tuple[int, int] = (9, 26), every: int = 9) -> None:
    """Long grass over `picture` wherever `chance` (0 to 1) lets it, back to front; some blades carry a pale seed head."""
    h, w = chance.shape
    dice = np.random.default_rng(seed)
    ramp = [rgb(c) for c in look["yew"]]
    for gy in range(4, h - 2, every):
        for gx in range(4, w - 4, every):
            x0, y0 = int(gx + dice.integers(-4, 5)), int(min(h - 2, gy + dice.integers(-4, 5)))
            if x0 < 8 or x0 > w - 9 or dice.random() > chance[y0, x0]:
                continue
            for _ in range(6):
                lean, high = dice.uniform(-1, 1), int(dice.integers(*tall) * (0.5 + 0.5 * chance[y0, x0]))
                shade = int(dice.integers(1, 4))
                for i in range(high):
                    x, y = int(x0 + lean * 5 + lean * i * i / 30), y0 - i
                    if 0 <= x < w - 1 and 0 <= y < h:
                        picture[y, x] = (*ramp[min(4, shade + (1 if i > high * 0.7 else 0) - (1 if i < high * 0.25 else 0))], 255)
                        picture[y, x + 1] = (*ramp[max(0, shade - 1)], 255)
                if dice.random() < 0.05:
                    for dx, dy in ((0, 0), (1, 0), (0, -1), (1, -1), (-1, -1), (2, -1), (0, -2)):
                        if 0 <= x + dx < w and 0 <= y + dy < h:
                            picture[y + dy, x + dx] = (*((214, 206, 176) if dy else (150, 142, 118)), 255)


def briar(picture: np.ndarray, start: tuple[float, float], way: float, long: int, look: dict, seed: int, thick: float = 4.0) -> None:
    """One thorny cane from `start`, wandering, with leaves and dark roses."""
    h, w = picture.shape[:2]
    dice = np.random.default_rng(seed)
    x, y, turn = start[0], start[1], way
    line = []
    for i in range(long):
        turn += dice.normal(0, 0.05) + 0.03 * np.sin(i * 0.06 + seed)
        x, y = x + np.cos(turn), y + np.sin(turn)
        line.append((x, y, thick * (1 - 0.75 * i / long)))
    for grow, shift, colour in ((1.4, 2, None), (1.2, 0, OUT), (0.0, 0, (92, 58, 48)), (-1.4, -1, (142, 98, 70))):
        for x, y, r in line:
            r = r + grow
            if r <= 0:
                continue
            for dy in range(int(-r), int(r) + 1):
                for dx in range(int(-r), int(r) + 1):
                    px, py = int(x + dx + shift), int(y + dy + shift * 1.5)
                    if dx * dx + dy * dy <= r * r and 0 <= px < w and 0 <= py < h:
                        if colour is None:
                            if picture[py, px, 3] < 90:
                                picture[py, px] = (*OUT, 90)
                        else:
                            picture[py, px] = (*colour, 255)
    for i in range(6, long, 9):
        x, y, r = line[i]
        side = 1 if (i // 9) % 2 else -1
        size = int(dice.integers(4, 8))
        for dy in range(-size, size + 1):
            for dx in range(-size, size + 1):
                if abs(dx) + abs(dy) * 1.5 <= size:
                    px, py = int(x + dx + side * 5), int(y + dy + side * 4)
                    if 0 <= px < w and 0 <= py < h:
                        edge = abs(dx) + abs(dy) * 1.5 > size - 1.5
                        picture[py, px] = (*(rgb(look["yew"][0]) if edge else rgb(look["yew"][3 if dx + dy < 0 else 2])), 255)
        if dice.random() < 0.17:
            for dy in range(-6, 7):
                for dx in range(-6, 7):
                    far = dx * dx + dy * dy
                    px, py = int(x + dx), int(y + dy)
                    if far <= 38 and 0 <= px < w and 0 <= py < h:
                        petal = (dx * 3 + dy * 5 + far) % 11
                        picture[py, px] = (*(OUT if far > 29 else (142, 48, 62) if petal < 4 else (96, 30, 48) if dx + dy > 0 else (118, 36, 54)), 255)


# --- what lies on the floor -------------------------------------------------------------------------


def floor_grid(w: int, h: int) -> tuple[np.ndarray, np.ndarray]:
    ys, xs = np.mgrid[0:h * 2, 0:w * 2].astype(np.float32)
    return xs / 2, ys / 2


# The sun comes in low from the west: for three across, one down. What stands lies three times its height long.
SLOPE = 1 / 3
# Where the one gap in the castle lets the sun through, as the row (y - x * SLOPE) its light runs along, and where it starts:
# in the knot it ends on the statue, on the great lawn it runs from the tulips to the frost flowers.
BEAM = {"gardens_knot": (151, 58, 170), "rake_lawn": (108, 54, 170)}
# The castle's outline, thrown on the grass: (from the beam, how wide, how far, how high its roof is; 0 for battlements).
TOWERS = ((-250, 76, 800, 120), (-82, 92, 650, 130), (88, 100, 655, 0), (206, 40, 590, 80), (320, 90, 560, 0))
WALL = 500


def standing(text: str) -> list[tuple[float, float, float, float, float]]:
    """What stands in a room and how long it lies in this sun: (left, right, top, foot, long)."""
    found = []
    for px, py, kind in re.findall(r'position = Vector2\((\d+), (\d+)\)\nscript = ExtResource\("prop"\)\nprop = ExtResource\("(\w+?)(?:_new)?"\)', text):
        x, y = float(px), float(py)
        if kind in HEDGES:
            wide, deep = HEDGES[kind]
            found.append((x - wide / 2, x + wide / 2, y - deep, y, 105))
        elif kind == "garden_statue":
            found += [(x - 22, x + 22, y - 26, y, 60), (x - 14, x + 14, y - 22, y - 4, 190), (x - 5, x + 5, y - 17, y - 9, 240)]
        elif kind == "garden_lamp":
            found += [(x - 2, x + 2, y - 5, y - 1, 130)]
    return found


def last_light(room: str, stands: list, dice: np.random.Generator) -> np.ndarray:
    """The grass the sun is still on: past the castle's shadow, but for one beam through its gate and what stands in the way."""
    w, h = SIZES[room]
    xs, ys = floor_grid(w, h)
    at, wide, start = BEAM[room]
    row, along = ys - xs * SLOPE - at, xs + ys * SLOPE
    teeth = 9.0 * ((row // 11) % 2 == 0)
    reach = WALL + teeth
    for off, broad, long, roof in TOWERS:
        side = np.abs(row - off)
        reach = np.where(side < broad / 2, np.maximum(reach, long + (teeth if roof == 0 else 0)), reach)
        if roof:
            eaves = broad / 2 + 7
            reach = np.where(side < eaves, np.maximum(reach, long + roof * (1 - side / eaves)), reach)
    off = np.abs(row) / (wide / 2)
    soft = 1.5 + np.clip(along - 200, 0, 600) / 150
    beam = np.clip((along - start - 26 * off ** 2) / soft + 0.5, 0, 1) * np.clip((1 - off) * 14, 0, 1)
    lit = np.maximum(np.clip((along - reach) / soft + 0.5, 0, 1), beam)
    shade = np.zeros(xs.shape, np.float32)
    for x0, x1, y0, y1, long in stands:
        for s in np.arange(0, long, 1.5):
            thin = 0.25 * s / long * min(x1 - x0, y1 - y0) if x1 - x0 < 60 else 0
            back_x, back_y = xs - s, ys - s * SLOPE
            shade = np.maximum(shade, (back_x > x0) & (back_x < x1) & (back_y > y0 + thin) & (back_y < y1 - thin))
    lit *= 1 - 0.92 * shade
    # A tree over the wall breaks it a little; it burns down toward the garden's far side.
    dapple = noise(h * 2, w * 2, 44, dice) * 0.6 + noise(h * 2, w * 2, 15, dice) * 0.4
    lit *= 0.84 + 0.16 * np.clip((dapple - 0.38) * 6, 0, 1)
    lit *= 1 - 0.3 * np.clip((along - 640) / 400, 0, 1)
    found = blank(w, h)
    grain = np.repeat(np.repeat(dice.uniform(0.9, 1.0, (h, w)), 2, 0), 2, 1)
    over(found, (255, 186, 90), lit * 0.72 * grain)
    return found


def lantern(look: dict) -> np.ndarray:
    """A little lantern left standing on a bed's border: a hood, a flame behind three bars, a foot."""
    found = blank(14, 20)
    h, w = found.shape[:2]
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    x = np.abs(xs - (w - 1) / 2)
    iron, lit = np.array(rgb("#4a3f52"), np.float32), np.array(look["rim"], np.float32)
    for part, colour in (((ys >= 4) & (ys < 14) & (x < (ys - 2)), iron), ((ys >= 14) & (ys < 32) & (x < 9), iron), ((ys >= 32) & (ys < 38) & (x < 12), iron), ((ys < 5) & (x < 2.5), iron)):
        found[part, :3], found[part, 3] = colour, 255
    west = (found[..., 3] > 0) & (xs < w / 2 - 6)
    found[west, :3] = found[west, :3] * 0.4 + lit * 0.6
    pane = (ys >= 16) & (ys < 31) & (x < 7)
    found[pane, :3] = np.where((np.hypot(x, (ys - 24) * 0.7) < 4)[..., None], (255, 246, 206), (255, 190, 92))[pane]
    found[pane & (x > 2.5) & (x < 4.5), :3] = (120, 66, 44)
    return outlined(found)


def window_light(long: int, seed: int, him: bool = False) -> np.ndarray:
    """A tall castle window's light on the lawn, seen lying down: two arched lights, their leads, and in one of them him."""
    w, h = 150 if him else 118, long
    xs, ys = floor_grid(w, h)
    t = ys / h
    # Wider the farther it falls, and leaning a little east.
    half = (38 if him else 27) + 20 * t
    middle = w / 2 - 5 + 9 * t
    across = (xs - middle) / half
    # The arch lies at its far end. The window he stands in is one great light.
    side = np.abs(across) if him else np.abs(np.abs(across) - 0.52) / 0.46
    arch = 0.99 - (0.13 if him else 0.17) * np.clip(side, 0, 1) ** 2.0
    inside = (side < 1) & (t < arch) & (t > 0.0)
    soft = 0.02 + 0.05 * t
    lit = np.clip((1 - side) / soft / 2, 0, 1) * np.clip((arch - t) / 0.025, 0, 1) * inside
    # The leads.
    lead = (np.abs((t * 7.2) % 1.0 - 0.5) > 0.455) | (np.abs(np.abs(across) - 0.62) < 0.02 if him else np.abs(side) < 0.06)
    lit *= np.where(lead, 0.35, 1.0)
    if him:
        # A tall hat, a beard and shoulders, and his staff: as he stands at the glass, looking out.
        x, y = xs - middle, ys
        brim = h * 0.60
        up = np.clip((y - brim) / (h * 0.27), 0, 1)
        hat = (y >= brim) & (y < h * 0.87) & (np.abs(x + 12 * up ** 2) < 14 * (1 - up) + 1)
        rim = (x / 29) ** 2 + ((y - brim) / 5) ** 2 < 1
        head = (x / 11) ** 2 + ((y - h * 0.545) / 17) ** 2 < 1
        slope = np.clip((h * 0.50 - y) / 22, 0, 1) ** 0.5
        body = (y < h * 0.50) & (np.abs(x) < 9 + 14 * slope + 0.05 * np.clip(h * 0.4 - y, 0, None))
        staff = (np.abs(x - 35) < 1.8) & (y < h * 0.68)
        knob = (x - 35) ** 2 + (y - h * 0.70) ** 2 < 40
        arm = (np.abs(y - h * 0.40 - (x - 20) * 0.25) < 5) & (x > 10) & (x < 37)
        lit *= np.where(hat | rim | head | body | staff | knob | arm, 0.05, 1.0)
    fade = 1 - 0.45 * t
    found = blank(w, h)
    # A wide faint glow round it, then the panes.
    halo = np.clip(1 - np.maximum(np.abs(across) - 0.8, 0) * 2.2, 0, 1) * np.clip((1 - t) * 6, 0, 1) * np.clip(t * 9, 0, 1)
    over(found, (255, 170, 92), halo * 0.13)
    over(found, np.stack([np.full(xs.shape, 255.0), 206 - 26 * t, 118 - 34 * t], -1), lit * 0.62 * fade)
    return found


def moon_sheen(w: int, h: int, dice: np.random.Generator) -> np.ndarray:
    """Dew on a wet lawn: a broad band of the moon's light broken into glints, brightest along the mower's stripes."""
    xs, ys = floor_grid(w, h)
    found = blank(w, h)
    band = np.exp(-(((xs - w * 0.55 + (ys - h / 2) * 0.7) / 90) ** 2)) + 0.8 * np.exp(-(((xs - w * 0.13 + (ys - h / 2) * 0.7) / 50) ** 2))
    broken = np.clip((noise(h * 2, w * 2, 40, dice) - 0.3) * 2, 0, 1)
    over(found, (150, 214, 220), band * broken * 0.20)
    glints = dice.random((h * 2, w * 2)) < 0.012 * (0.25 + band * broken * 2.4)
    over(found, (206, 238, 240), glints * 0.75)
    return found


def bed_ring(w: int, h: int, look: dict, seed: int, wild: bool) -> np.ndarray:
    """A bed's soil in a low clipped border: dark, dug in rows, its kerb nearly gone in the grass, a clipped ball at each corner."""
    w, h = (w + 10) * 2, (h + 10) * 2
    dice = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    side = np.minimum(np.minimum(xs, ys), np.minimum(w - 1 - xs, h - 1 - ys))
    found = np.zeros((h, w, 4), np.float32)
    found[..., 3] = 255
    soil = np.array([rgb("#1c1418"), rgb("#2c1f22"), rgb("#3b2a2a")], np.float32)
    rows = np.where((ys % 16 < 3) & (dice.random((h, w)) < 0.8), 2, np.where(ys % 16 > 10, 0, 1))
    found[..., :3] = soil[rows]
    stone = np.array(rgb(look["stone"]), np.float32)
    joint = ((xs + ys) % 34) < 1
    lit = (np.minimum(xs, ys) == side)
    for a, b, k in ((0, 1, None), (1, 6, 0.8), (6, 7, None)):
        ring = (side >= a) & (side < b)
        found[ring, :3] = OUT if k is None else stone * k
    found[(side >= 1) & (side < 2) & lit, :3] = np.minimum(255, stone * 1.45)
    found[(side >= 1) & (side < 6) & joint, :3] = OUT
    # The border: a small hedge going round, rounded over, its inner front in the dark.
    border = (side >= 7) & (side < 29)
    k = np.clip((side - 7) / 11 - 1, -1, 1)
    vertical = np.minimum(xs, w - 1 - xs) < np.minimum(ys, h - 1 - ys)
    turn = np.where(vertical, np.where(xs < w / 2, 1, -1), np.where(ys < h / 2, 1, -1))
    nx, ny = np.where(vertical, k * turn, 0), np.where(vertical, 0, k * turn)
    ring = foliage(border, nx * 0.9, ny * 0.9, look, seed + 5, 0.0, 6)
    found[border] = ring[border]
    inner = (side >= 27) & (side < 33)
    found[inner, :3] = np.array(OUT) * (1.0 if not wild else 0.9)
    for cx, cy in ((19, 17), (w - 20, 17), (19, h - 22), (w - 20, h - 22)):
        ball = solid([(cx, cy, 15, 15, 0)], w, h, look, seed + cx + cy)
        shade = ((xs - cx - 6) / 16) ** 2 + ((ys - cy - 8) / 13) ** 2 < 1
        found[shade, :3] *= 0.45
        found = np.where(ball[..., 3:4] > 0, ball, found)
    return found


def lamp_pool(look: dict) -> np.ndarray:
    """What a lamp throws on the ground: a hot middle, a wide fall, and the thin shades of its own four bars."""
    long = look.get("throw", 75)
    found = blank(long * 2, long * 2)
    xs, ys = floor_grid(long * 2, long * 2)
    dx, dy = xs - long, (ys - long) * 1.15
    far = np.hypot(dx, dy)
    near = np.clip(1 - far / long, 0, 1)
    if "throw" not in look:
        over(found, look["pool"], near ** 1.7 * 0.62)
        return found
    bars = np.abs(np.sin(2 * (np.arctan2(dy, dx) + 0.5)))
    bar = 1 - 0.34 * np.clip(1 - bars / 0.16, 0, 1) * np.clip((far - 12) / 14, 0, 1)
    over(found, look["pool"], (near ** 1.5 * 0.62 + 0.3 * np.exp(-((far / 26) ** 2))) * bar)
    return found


# --- the rim ------------------------------------------------------------------------------------------


def castle_wall(seed: int, towers: list[tuple[int, int, int]], w: int, look: dict) -> np.ndarray:
    """A piece of the castle's own wall over the garden's end, its windows lit: (middle, width, height) a tower."""
    h = 108
    found = blank(w, h)
    dice = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:h * 2, 0:w * 2].astype(np.float32)

    def block(x0: int, x1: int, high: int, tone: float) -> None:
        top = (h - high) * 2
        crenel = ((xs - x0 * 2) // 12) % 2 == 0
        mask = (xs >= x0 * 2) & (xs < x1 * 2) & (ys >= top - np.where(crenel, 10, 0))
        course = (ys - top) // 12
        joint = ((ys - top) % 12 < 1) | ((xs + course * 15) % 30 < 1)
        stone = np.array((44, 52, 76), np.float32) * tone
        grain = dice.uniform(0.92, 1.06, mask.shape)[..., None]
        lit = np.where((xs < x0 * 2 + 4)[..., None], stone * 1.7, np.where((xs > x1 * 2 - 12)[..., None], stone * 0.62, stone))
        col = np.where(joint[..., None], stone * 0.6, lit * grain)
        edge = mask & (ys < top - np.where(crenel, 10, 0) + 2)
        found[mask, :3], found[mask, 3] = col[mask], 255
        found[edge, :3] = stone * 2.2

    def window(cx: int, foot: int, wide: int, high: int) -> None:
        x, y = (xs - cx * 2) / (wide), (h - foot) * 2 - ys
        arch = high * 2 * (1 - 0.35 * np.clip(np.abs(x), 0, 1) ** 2)
        frame = (np.abs(x) < 1 + 3 / wide) & (y > -3) & (y < arch + 4)
        pane = (np.abs(x) < 1) & (y >= 0) & (y < arch)
        lead = (np.abs(xs - cx * 2) < 1) | (y % 14 < 1.5)
        found[frame, :3] = (92, 100, 128)
        warm = np.stack([np.full(xs.shape, 255.0), 178 + 40 * (y / (high * 2)), 88 + 40 * (y / (high * 2))], -1)
        found[pane, :3] = np.where(lead[..., None], (90, 50, 40), warm)[pane]

    block(0, w, 52, 0.9)
    for cx, wide, high in towers:
        block(cx - wide // 2, cx + wide // 2, high, 1.0)
        window(cx, 26, 8, 34)
        if high > 84:
            window(cx, 72, 4, 12)
    for cx in range(26, w - 10, 40):
        if all(abs(cx - t[0]) > t[1] / 2 + 8 for t in towers):
            window(cx, 14, 5, 20)
    # Clipped yews at its foot, so it stands in the garden.
    for cx in range(8, w, 22):
        bush = solid([(cx * 2, h * 2 - 16, 24, 20, 0)], w * 2, h * 2, look, seed + cx)
        found[:] = np.where(bush[..., 3:4] > 0, bush, found)
    return found


def topiary_rim(kind: int, look: dict, seed: int) -> np.ndarray:
    """What stands along the garden's end: a tall hedge with cones and balls clipped on it."""
    w, h = 176, 92
    foot = h * 2
    shapes: list[tuple] = []
    if kind == 0:
        shapes += [(60, foot - 88, 30, 78, 0.9), (176, foot - 112, 26, 26, 0), (176, foot - 74, 36, 34, 0), (292, foot - 88, 30, 78, 0.9)]
    elif kind == 1:
        shapes += [(56, foot - 70, 34, 34, 0), (120, foot - 92, 28, 86, 0.8), (184, foot - 70, 34, 34, 0), (296, foot - 80, 40, 60, 1.1)]
    else:
        shapes += [(90, foot - 78, 60, 24, 0), (90, foot - 108, 40, 20, 0), (90, foot - 134, 22, 18, 0), (250, foot - 78, 60, 24, 0), (250, foot - 108, 40, 20, 0), (250, foot - 134, 22, 18, 0)]
    found = solid(shapes, w * 2, h * 2, look, seed)
    low = hedge(w, 6, 22, look, seed + 9)
    low = low[-60:]
    part = found[-60:]
    found[-60:] = np.where(low[..., 3:4] > 0, low, part)
    return found


def bramble_rim(look: dict, seed: int) -> np.ndarray:
    """The same end of the garden, let go: hummocks of leaves and canes thrown over them."""
    w, h = 176, 92
    dice = np.random.default_rng(seed)
    shapes = [(int(dice.integers(30, w * 2 - 30)), int(h * 2 - dice.integers(24, 84)), int(dice.integers(26, 48)), int(dice.integers(22, 40)), 0) for _ in range(11)]
    shapes.sort(key=lambda s: s[1])
    found = solid(shapes + [(x, h * 2 - 18, 40, 26, 0) for x in range(30, w * 2, 58)], w * 2, h * 2, look, seed)
    for i in range(4):
        briar(found, (dice.integers(20, w * 2 - 60), h * 2 - 40), -1.1 + 0.2 * i, 150, look, seed + i, 3.4)
    return found


def gone_wild(picture: np.ndarray, look: dict, seed: int, deep: int, high: int) -> np.ndarray:
    """A hedge nobody has cut for years: shoots and hummocks over all its lines, canes across it."""
    h, w = picture.shape[:2]
    dice = np.random.default_rng(seed)
    top = h - deep * 2 - high * 2
    spots = []
    for _ in range(max(10, w * (deep * 2 + high) // 620)):
        r = int(dice.integers(11, 21))
        spots.append((int(dice.integers(r - 5, max(r - 4, w - r + 5))), int(dice.integers(max(r, top - 3), h - high)), r, int(r * 0.8), 0))
    spots.sort(key=lambda at: at[1])
    bumps = solid(spots, w, h, look, seed)
    found = np.where(bumps[..., 3:4] > 0, bumps, picture)
    chance = np.zeros((h, w))
    chance[max(0, top - 2):] = 0.5
    tufts(found, chance, look, seed, (8, 20), 11)
    for i in range(max(1, w // 90)):
        briar(found, (dice.integers(6, w - 6), h - 12), -1.57 + dice.uniform(-0.9, 0.9), min(150, h - top + 40), look, seed + i, 3.2)
    return found


def second(prop: str, name: str, look: dict, art: dict[str, np.ndarray], dead: bool = False) -> None:
    """The prop `name`, `prop` in another state of care: the same body, its own pictures."""
    text = base(f"content/props/{prop}/{prop}.tres")
    for file in art:
        text = text.replace(f"props/{prop}/{file}@2x.png", f"props/{name}/{file}@2x.png")
    text = text.replace(f'id = &"{prop}"', f'id = &"{name}"')
    if dead:
        text = re.sub(r"light_\w+ = .*\n", "", text)
    (PROPS / name).mkdir(exist_ok=True)
    (PROPS / name / f"{name}.tres").write_text(text)
    for file, picture in art.items():
        save(picture, PROPS / name / f"{file}@2x.png")


def ivy(path: Path, look: dict, seed: int, from_x: float, much: float) -> np.ndarray:
    """The picture at `path` with ivy climbing it from its east side."""
    picture = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32).copy()
    h, w = picture.shape[:2]
    dice = np.random.default_rng(seed)
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    body = picture[..., 3] > 0
    climb = noise(h, w, 13, dice) + (xs / w - from_x) * 1.3 + (ys / h - 0.6) * 0.8
    leaves = foliage(body & (climb > 1 - much), (xs / w - 0.5), np.zeros((h, w)), look, seed, 0.05, 6)
    return outlined(np.where(leaves[..., 3:4] > 0, leaves, picture))


def neglect(text: str, frontier: float) -> str:
    """The hedges and lamps of `text` past `frontier`, as nobody has kept them."""
    refs = "".join(f'[ext_resource type="Resource" path="res://content/props/{n}/{n}.tres" id="{n}"]\n' for n in ("hedge_wide_wild", "hedge_long_wild", "garden_lamp_dead"))

    def turn(found: re.Match) -> str:
        if float(found[2]) < frontier:
            return found[0]
        to = {"hedge_wide": "hedge_wide_wild", "hedge_long": "hedge_long_wild", "garden_lamp": "garden_lamp_dead"}[found[4]]
        return f'{found[1]}{found[2]}{found[3]}{to}")'

    text = re.sub(r'(parent="Props"\]\nposition = Vector2\()(\d+)(, \d+\)\nscript = ExtResource\("prop"\)\nprop = ExtResource\(")(hedge_wide|hedge_long|garden_lamp)"\)', turn, text)
    text = re.sub(r'\[node name="LampLight\d+"[^\n]*\ntexture_filter = 1\nposition = Vector2\((\d+), \d+\)\n[^\[]*?\n\n', lambda m: "" if float(m[1]) > frontier else m[0], text)
    return text.replace("\n[node name=", "\n" + refs + "\n[node name=", 1)


# --- laying it out --------------------------------------------------------------------------------------


def light(name: str, at: tuple[float, float], tint: tuple, reach: float, strength: float, flicker: float = 0.0) -> str:
    return (f'[node name="{name}" type="Marker2D" parent="Decor" groups=["light_spot"]]\nposition = Vector2({at[0]:g}, {at[1]:g})\n'
            f"metadata/light_tint = Color({tint[0]:g}, {tint[1]:g}, {tint[2]:g}, 1)\nmetadata/light_reach = {reach:g}\nmetadata/light_strength = {strength:g}\nmetadata/light_flicker = {flicker:g}\n\n")


def lying(name: str, ref: str, at: tuple[float, float]) -> str:
    return f'[node name="{name}" type="Sprite2D" parent="Lying" groups=["on_floor"]]\ntexture_filter = 1\nposition = Vector2({at[0]:g}, {at[1]:g})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("{ref}")\n\n'


BEDS = {
    "gardens_knot": [("fire", 256, 192, 48, 48), ("frost", 576, 192, 48, 48), ("frost", 256, 384, 48, 48), ("lightning", 576, 384, 48, 48)],
    "rake_lawn": [("fire", 208, 240, 48, 80), ("frost", 688, 336, 48, 80), ("lightning", 448, 400, 80, 48)],
}
GLOW = {"fire": (1.0, 0.52, 0.24), "frost": (0.55, 0.92, 1.0), "lightning": (0.78, 1.0, 0.3)}


def framed(text: str) -> str:
    """PROPOSAL, not a look: the great lawn with its four hedges turned into corners and one landmark at its end."""
    text = text.replace("\n[node name=", "\n" + "".join(f'[ext_resource type="Resource" path="res://content/props/{n}/{n}.tres" id="{n}_new"]\n' for n in ("hedge_long", "garden_statue", "garden_lamp")) + "\n[node name=", 1)
    script = '\nscript = ExtResource("prop")\nprop = ExtResource("%s_new")\n'
    added = [("hedge_long", 112, 192), ("hedge_long", 784, 192), ("hedge_long", 112, 496), ("hedge_long", 784, 496), ("garden_statue", 448, 150), ("garden_lamp", 376, 150), ("garden_lamp", 520, 150)]
    return text.rstrip() + "\n" + "".join(f'\n[node name="New{i}" type="Node2D" parent="Props"]\nposition = Vector2({x}, {y})' + script % kind for i, (kind, x, y) in enumerate(added))


def lay(room: str, look_name: str, look: dict) -> None:
    path = f"content/rooms/gardens/{room}/{room}.tscn"
    text = base(path)
    if room == "rake_lawn" and "framed" in sys.argv:
        text = framed(text)
        BEAM[room] = (6, 54, 380)
    w, h = SIZES[room]
    dice = np.random.default_rng(len(room))
    # The beds' own light, one each: they are what one steers by.
    if room == "rake_lawn":
        text = re.sub(r"light_reach = 110\.0\nmetadata/light_strength = 0\.4", "light_reach = 2.0\nmetadata/light_strength = 0.01", text)
    lights = "".join(light(f"BedLight{i}", (x, y), GLOW[kind], 104 if hx == hy else 130, 0.62) for i, (kind, x, y, hx, hy) in enumerate(BEDS[room]))
    first, last, files = "", "", {}
    if look_name == "shadow":
        files["last_light"] = last_light(room, standing(text), dice)
        first += lying("LastLight", "last_light", (w / 2, h / 2))
        at = BEAM[room][0]
        lights += "".join(light(f"Sun{i}", (x, at + x * SLOPE), (1, 0.66, 0.34), 74, 0.3) for i, x in enumerate(range(170, 640, 78)))
        # And over the open sunlit lawn, wherever a whole patch of it is lit.
        alpha = files["last_light"][..., 3]
        for x in range(380, w - 60, 90):
            for y in range(90, h - 60, 90):
                if alpha[(y - 28) * 2:(y + 28) * 2, (x - 28) * 2:(x + 28) * 2].mean() > 105:
                    lights += light(f"Sunlit{x}_{y}", (x, y), (1, 0.68, 0.36), 92, 0.42)
        if room == "rake_lawn":
            # No lamp stands on the great lawn: the staffs left a lantern burning on every bed.
            files["lantern"], files["lantern_pool"] = lantern(look), lamp_pool(look)
            for i, (x, y) in enumerate([(249, 164), (167, 316), (381, 446), (515, 354), (729, 412), (647, 260)]):
                first += lying(f"LanternPool{i}", "lantern_pool", (x, y))
                last += lying(f"Lantern{i}", "lantern", (x, y - 5))
                lights += light(f"LanternLight{i}", (x, y), look["lamp"], 96, 0.7, 0.06)
    elif look_name == "window":
        files["moon_sheen"] = moon_sheen(w, h, dice)
        first += lying("MoonSheen", "moon_sheen", (w / 2, h / 2))
        spots = [(416, 62, 190, True), (118, 100, 250, False), (714, 100, 250, False)] if room == "gardens_knot" else [(448, 60, 270, True), (322, 60, 250, False), (578, 60, 250, False), (800, 60, 200, False)]
        for i, (x, top, long, him) in enumerate(spots):
            files[f"window_{i}"] = window_light(long, i, him)
            first += lying(f"Window{i}", f"window_{i}", (x, top + long / 2))
            lights += light(f"WindowLight{i}", (x + 2, top + long * 0.4), (1, 0.70, 0.3), 120, 0.4)
    else:
        xs, ys = floor_grid(w, h)
        frontier = (430 if room == "gardens_knot" else 470) + 26 * (noise(h * 2, w * 2, 90, dice) - 0.5) * 2
        depth = np.clip((xs - frontier) / 26, 0, 1)
        patch = noise(h * 2, w * 2, 64, dice)
        chance = depth * np.clip((patch - 0.2) * 3.2, 0.12, 1)
        # Tracks are kept through it by whoever fights here.
        for line in (ys - 292 - 14 * np.sin(xs / 60), xs - 640 - 16 * np.sin(ys / 50) if room == "gardens_knot" else xs - 600 - 20 * np.sin(ys / 60)):
            chance *= 1 - 0.9 * np.exp(-(line / 24) ** 2)
        # Right at the line the scythe stopped the grass stands highest.
        chance = np.where((depth > 0.2) & (xs - frontier < 44), np.maximum(chance, 0.8), chance)
        picture = blank(w, h)
        moss = np.clip((noise(h * 2, w * 2, 46, dice) - 0.25) * 4, 0, 1) * depth
        over(picture, rgb(look["yew"][1]), moss * 0.7)
        over(picture, rgb(look["yew"][0]), depth * np.clip(1 - np.abs(xs - frontier - 14) / 14, 0, 1) * 0.6)
        picture *= 1.0
        for _, x, y, hx, hy in BEDS[room]:
            picture[(np.abs(xs - x) < hx + 5) & (np.abs(ys - y) < hy + 5)] = 0
        for i in range(12):
            sx, sy = dice.uniform(frontier.mean() + 60, w - 70) * 2, dice.uniform(80, h - 70) * 2
            if any(abs(sx / 2 - x) < hx - 4 and abs(sy / 2 - y) < hy - 4 for _, x, y, hx, hy in BEDS[room]):
                continue
            briar(picture, (sx, sy), dice.uniform(2.2, 4.1), int(dice.integers(140, 280)), look, 40 + i, 5.0)
        tufts(picture, chance, look, 5, (12, 40), 7)
        # Pale spires come up through it here and there.
        for i in range(34):
            x, y = int(dice.uniform(frontier.mean() + 40, w - 60) * 2), int(dice.uniform(90, h - 60) * 2)
            if chance[y, x] < 0.5:
                continue
            for k in range(int(dice.integers(26, 44))):
                picture[y - k, x] = (*rgb(look["yew"][2]), 255)
                if k > 11 and k % 3 == 0:
                    side = 1 if k % 2 else -1
                    for dx, dy, tone in ((0, 0, (222, 214, 190)), (1, 0, (222, 214, 190)), (0, 1, (164, 150, 132)), (1, 1, (164, 150, 132)), (2, 1, (120, 110, 100))):
                        picture[y - k + dy, x + side * (1 if k > 28 else 2) + dx - 1] = (*tone, 255)
        # No blade over an open flower.
        for _, x, y, hx, hy in BEDS[room]:
            picture[(np.abs(xs - x) < hx - 14) & (np.abs(ys - y) < hy - 12)] = 0
        text = neglect(text, float(frontier.mean()))
        files["overgrown"] = picture
        last += lying("Overgrown", "overgrown", (w / 2, h / 2))
        for i, (x, y) in enumerate([(560, 120), (700, 250), (500, 470), (740, 440), (640, 300)]):
            lights += light(f"Fireflies{i}", (x, y), (0.98, 0.9, 0.46), 104, 0.46, 0.12)
    refs = ""
    for name, picture in files.items():
        save(picture, ROOMS / room / f"{name}@2x.png")
        refs += f'[ext_resource type="Texture2D" path="res://content/rooms/gardens/{room}/{name}@2x.png" id="{name}"]\n'
    text = text.replace("\n[node name=", "\n" + refs + "\n[node name=", 1).replace("\n\n[ext_resource", "\n[ext_resource", 1) if refs else text
    decor = '[node name="Decor" type="Node2D" parent="."]\n\n'
    text = text.replace(decor, decor + lights)
    under = '[node name="Lying" type="Node2D" parent="."]\nz_index = -2\n\n'
    text = text.replace(under, under + first)
    text = text.replace('[node name="Cover" type="Node2D" parent="."]', last + '[node name="Cover" type="Node2D" parent="."]')
    (ROOT / path).write_text(text)


def ground(folder: str, **spec: object) -> None:
    path = ROOT / f"content/grounds/{folder}/ground.json"
    path.parent.mkdir(exist_ok=True)
    path.write_text(json.dumps(dict(about="Picture round of the gardens' new look (2026-12-25).", **spec), indent="\t") + "\n")


def mix(a: str, b: tuple[int, int, int], t: float) -> str:
    return "#%02x%02x%02x" % tuple(round(p * (1 - t) + q * t) for p, q in zip(rgb(a), b))


def grounds(look: dict) -> None:
    pale, deep = look["rim"], (8, 10, 20)
    for folder, key in (("lawn", "lawn"), ("lawn_light", "light")):
        one, two = look[key]
        ground(folder, base=one, patches=dict(colour=two, scales=[90, 40, 18], above=0.5), speckle=[[mix(one, pale, 0.14), 0.012], [mix(one, deep, 0.35), 0.02]],
               fine=dict(grains=[[mix(one, pale, 0.2), mix(one, deep, 0.35), 0.035]]))
    one, two = look["gravel"]
    ground("raked_gravel", base=one, patches=dict(colour=two, scales=[110, 44, 17], above=0.5), speckle=[[mix(one, pale, 0.25), 0.016], [mix(one, deep, 0.4), 0.02]],
           fine=dict(grains=[[mix(one, pale, 0.25), mix(one, deep, 0.4), 0.03]]))
    ground("garden_kerb", base=look["kerb"], speckle=[[mix(look["kerb"], pale, 0.2), 0.05], [mix(look["kerb"], deep, 0.4), 0.05]])
    edge = json.loads(base("content/edges/garden_edge/edge.json"))
    dark, stone, deepest = look["edge"]
    edge["deep"], edge["lip"]["shades"] = deepest, [dark, mix(stone, pale, 0.18)]
    edge["rock"].update(shades=[dark, stone], strata=deepest, roots=look["yew"][2])
    edge["glow"]["blurs"] = [[6, 0.5], [14, 0.9]]
    (ROOT / "content/edges/garden_edge/edge.json").write_text(json.dumps(edge, indent="\t") + "\n")


def recolour(path: Path, look: dict, dim: float) -> None:
    """A thing of stone or clay in this light: dimmed toward the shade, its lit side in the light's own colour."""
    data = subprocess.run(["git", "show", f"{BASE}:{path.relative_to(ROOT)}"], cwd=ROOT, check=True, capture_output=True).stdout
    path.write_bytes(data)
    picture = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32).copy()
    solid_, dark = picture[..., 3] > 0, np.all(np.abs(picture[..., :3] - OUT) < 3, -1)
    body = solid_ & ~dark
    gone = ~solid_
    # Lit where there is nothing two or three pixels to the west (and, under the moon, above).
    near = np.zeros(body.shape, bool)
    for step in (2, 3, 4):
        near[:, step:] |= gone[:, :-step]
        if look["sun"][1] < -0.5:
            near[step:, :] |= gone[:-step, :]
    warm = body & (picture[..., 0] > 200)
    cold = body & ~warm
    picture[cold, :3] = picture[cold, :3] * dim
    lit = near & cold
    picture[lit, :3] = picture[lit, :3] * 0.35 + np.array(look["rim"], np.float32) * 0.65
    if "blaze" in look:
        # The low sun full on its west side: every fold that faces west, fading round the body.
        for step in range(5, 15):
            face = np.zeros(body.shape, bool)
            face[:, step:] = gone[:, :-step]
            face &= cold & ~near
            near |= face
            much = 0.62 * (1 - (step - 5) / 10)
            picture[face, :3] = picture[face, :3] * (1 - much) + np.array(look["rim"], np.float32) * much * (0.55 + picture[face, :3].mean(-1, keepdims=True) / 200)
    save(picture, path)


def shades(look: dict) -> None:
    for path in sorted(LYING.glob("shade_*@2x.png")):
        data = subprocess.run(["git", "show", f"{BASE}:{path.relative_to(ROOT)}"], cwd=ROOT, check=True, capture_output=True).stdout
        path.write_bytes(data)
        picture = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32).copy()
        picture[picture[..., 3] > 0] = look["dark"]
        save(picture, path)
    for path in sorted(LYING.glob("rake*@2x.png")):
        data = subprocess.run(["git", "show", f"{BASE}:{path.relative_to(ROOT)}"], cwd=ROOT, check=True, capture_output=True).stdout
        path.write_bytes(data)
        picture = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32).copy()
        bright = picture[..., 0] > 200
        picture[bright, :3], picture[~bright, :3] = look["rake"], rgb(look["yew"][0])
        picture[..., 3] *= np.where(bright, 0.5, 0.85)
        save(picture, path)
    live = base("gameplay/feel/cast_shades.gd")
    (ROOT / "gameplay/feel/cast_shades.gd").write_text(live.replace("Color8(48, 28, 78, 112)", "Color8(%d, %d, %d, %d)" % look["dark"]))


def rooms(name: str, look: dict) -> None:
    """The light, the air, the mist and the rim every room of the gardens shares."""
    r, g, b = look["shade"]
    air = (ROOMS / "evening_air.tres")
    text = base("content/rooms/gardens/evening_air.tres")
    kind = "air_glimmer" if name != "shadow" else "air_dust"
    text = re.sub(r'kind = .*', f'kind = &"{kind}"', re.sub(r"rate = .*", f'rate = {look["rate"]}', text))
    air.write_text(re.sub(r"colours = .*", 'colours = Array[StringName]([&"%s", &"%s"])' % look["motes"], text))
    extra, uses = "", ""
    if look["mist"]:
        colour, thick = look["mist"]
        text = base("content/rooms/graveyard/graveyard_mist.tres")
        text = re.sub(r"colour = .*", "colour = Color(%g, %g, %g, 1)" % colour, text)
        text = re.sub(r"thickness = .*", f"thickness = {thick}", re.sub(r"middle = .*", "middle = 0.1", text))
        (ROOMS / "gardens_mist.tres").write_text(text)
        extra += '[ext_resource type="Resource" path="res://content/rooms/gardens/gardens_mist.tres" id="mist"]\n'
        uses += 'mist = ExtResource("mist")\n'
    pictures = [f"rim_{i}" for i in range(3)]
    (ROOMS / "gardens_rim.tres").write_text(
        '[gd_resource type="Resource" script_class="RoomRim" format=3]\n\n[ext_resource type="Script" path="res://core/base/room_rim.gd" id="base"]\n'
        + "".join(f'[ext_resource type="Texture2D" path="res://art/tilesets/gardens/{p}@2x.png" id="{p}"]\n' for p in pictures)
        + '\n[resource]\nscript = ExtResource("base")\nstanding = Array[Texture2D]([' + ", ".join(f'ExtResource("{p}")' for p in pictures) + "])\ngap_least = 0.0\ngap_most = 10.0\nclear = 40.0\nuneven = 8.0\n")
    extra += '[ext_resource type="Resource" path="res://content/rooms/gardens/gardens_rim.tres" id="rim"]\n'
    uses += 'rim = ExtResource("rim")\n'
    for path in sorted(ROOMS.glob("*/*.tres")):
        text = base(str(path.relative_to(ROOT)))
        if "ambient = 1.0" not in text or "evening_air" not in text:
            continue
        text = text.replace("ambient = 1.0", f'ambient = {look["ambient"]}\nbody_lift = {look["lift"]}')
        text = re.sub(r"shade = Color\(.*\)", f"shade = Color({r}, {g}, {b}, 1)", text)
        text = text.replace("\n[resource]\nscript = ExtResource(\"base\")\n", "\n[resource]\nscript = ExtResource(\"base\")\n" + uses, 1).replace("\n\n[resource]", "\n" + extra + "\n[resource]", 1)
        path.write_text(text)


def lamp_light(look: dict) -> None:
    text = base("content/props/garden_lamp/garden_lamp.tres")
    text = text.replace("light_reach = 96.0", "light_reach = 150.0").replace("light_strength = 0.9", "light_strength = 1.0")
    (PROPS / "garden_lamp/garden_lamp.tres").write_text(re.sub(r"light_tint = .*", "light_tint = Color(%g, %g, %g, 1)" % look["lamp"], text))


def main(name: str) -> None:
    look = LOOKS[name]
    grounds(look)
    for i, (prop, (wide, deep)) in enumerate(HEDGES.items()):
        save(hedge(wide, deep, 26, look, 3 + i * 40, name == "window"), PROPS / prop / "tall@2x.png")
        save(hedge(wide, deep, 9, look, 9 + i * 40, name == "window"), PROPS / prop / "low@2x.png")
        # A low hedge here was always so: nothing lies round it.
        old = np.asarray(Image.open(PROPS / prop / "clippings@2x.png").convert("RGBA")).astype(np.float32)
        save(old * 0, PROPS / prop / "clippings@2x.png")
    for i, (tile, w, h) in enumerate((("bed_tall", 96, 160), ("bed_wide", 160, 96), ("bed_square", 96, 96), ("bed_small", 80, 80))):
        save(bed_ring(w, h, look, 60 + i, name == "wild"), TILES / f"{tile}@2x.png")
    save(lamp_pool(look), LYING / "lamp_light@2x.png")
    shades(look)
    recolour(PROPS / "garden_statue/still@2x.png", look, 0.92)
    recolour(PROPS / "garden_lamp/still@2x.png", look, 0.92)
    if name == "window":
        rims = [castle_wall(1, [(60, 44, 74), (176, 52, 100)], 236, look), castle_wall(2, [(48, 50, 96)], 128, look), castle_wall(3, [(40, 36, 80), (112, 36, 80)], 152, look)]
    elif name == "shadow":
        rims = [topiary_rim(i, look, 11 + i) for i in range(3)]
    else:
        rims = [bramble_rim(look, s) for s in (21, 33, 47)]
    for i, rim in enumerate(rims):
        save(rim, TILES / f"rim_{i}@2x.png")
    if name == "wild":
        for prop in ("hedge_wide", "hedge_long"):
            wide, deep = HEDGES[prop]
            second(prop, prop + "_wild", look, {"tall": gone_wild(hedge(wide, deep, 26, look, 5), look, 71 + wide, deep, 26), "low": gone_wild(hedge(wide, deep, 9, look, 5), look, 81 + wide, deep, 9)})
        dead = ivy(PROPS / "garden_lamp/still@2x.png", look, 6, 0.1, 0.62)
        flame = (dead[..., 0] > 190) & (dead[..., 2] < 180)
        dead[flame, :3] = (40, 42, 46)
        second("garden_lamp", "garden_lamp_dead", look, {"still": dead}, True)
        save(ivy(PROPS / "garden_statue/still@2x.png", look, 8, 0.5, 0.56), PROPS / "garden_statue/still@2x.png")
    lamp_light(look)
    rooms(name, look)
    for room in SIZES:
        lay(room, name, look)


if __name__ == "__main__":
    main(sys.argv[1])
