#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""PROTOTYPE of a picture round (never for main): three looks of the graveyard, each in two rooms.

    python3 tools/graveyard_looks.py [dusk] [bone] [light]

Writes, for each look, copies of `grave_rows` and `boss_mourner` (content/rooms/graveyard/look_<look>_<room>/) with
their floors in the look's colours, one baked picture of the light and the shades over the whole floor, and what
stands along the rim. Every shade is the thing's own picture laid over from its foot, away from the look's light.
Needs numpy and Pillow, which a tool for main may not."""

from __future__ import annotations

import json
import math
import random
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import ground_shape as gs  # noqa: E402
import sprite_rules as sr  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
GRAVES = ROOT / "content/rooms/graveyard"
ROOMS = {"rows": "grave_rows", "mourner": "boss_mourner"}
PROP_ART = {"tombstone_round": "intact", "tombstone_slab": "intact", "tombstone_ring": "intact", "iron_lantern": "post"}
FLAT = ("open_grave", "_lying", "dug_grave")

LOOKS: dict[str, dict] = {
    # A sun that went down behind a wood of dead staffs.
    "dusk": dict(
        turf=("#3d2c49", "#453150", "#503a5a", "#2d2039"), earth=("#3b2f45", "#43364d", "#2b2138", "#4d3f5e"),
        edge=("#2a1c33", "#6d4256"), deep="#0c0712", rock=("#2a1c33", "#3a2540"),
        shade=(0.94, 0.88, 1.0), mist=((0.5, 0.44, 0.7), 0.26, 0.05), lit=(186, 160, 232), lit_a=0.56, dark=(16, 8, 28), dark_a=0.78,
        spot=(0.74, 0.62, 1.0), lantern=None, air=["bone"]),
    # A dead tree in the full moon, its shade over a ground the colour of ash.
    "bone": dict(
        turf=("#3d3d48", "#454550", "#565660", "#2e2e38"), earth=("#38353d", "#403c44", "#2c2a33", "#504b52"),
        edge=("#3a3a42", "#a39fb8"), deep="#08080c", rock=("#26262d", "#3a3a42"),
        shade=(0.96, 0.97, 1.0), mist=((0.86, 0.87, 0.92), 0.3, 0.05), lit=(232, 230, 226), lit_a=0.78, dark=(8, 8, 15), dark_a=0.84,
        spot=(0.92, 0.94, 1.0), lantern=(1.0, 0.2, 0.18), reach=80.0, air=["bone"]),
    # One great staff still holds a light, and every stone's shade runs away from it.
    "light": dict(
        turf=("#26282d", "#2c2e33", "#363a3a", "#1a1c21"), earth=("#2a2828", "#322f2d", "#1f1e20", "#3e3a35"),
        edge=("#15171b", "#4d5748"), deep="#050607", rock=("#15171b", "#1f2422"),
        shade=(0.94, 1.0, 0.97), mist=((0.8, 0.86, 0.76), 0.2, 0.05), lit=(228, 236, 204), lit_a=0.72, dark=(4, 5, 8), dark_a=0.88,
        spot=(0.95, 1.0, 0.82), lantern=(0.86, 1.0, 0.7), reach=70.0, air=["bone", "leaf"]),
}


def rgb(name: str) -> tuple[int, int, int]:
    return tuple(int(name[i:i + 2], 16) for i in (1, 3, 5))  # type: ignore[return-value]


def noise(w: int, h: int, cell: float, seed: int) -> np.ndarray:
    dice = np.random.default_rng(seed)
    gw, gh = int(w / cell) + 3, int(h / cell) + 3
    grid = dice.random((gh, gw))
    y, x = np.mgrid[0:h, 0:w] / cell
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    top = grid[iy, ix] * (1 - fx) + grid[iy, ix + 1] * fx
    low = grid[iy + 1, ix] * (1 - fx) + grid[iy + 1, ix + 1] * fx
    return top * (1 - fy) + low * fy


# --- what stands there -------------------------------------------------------------------------------


def props_of(room: str) -> list[tuple[str, float, float]]:
    text = (GRAVES / room / f"{room}.tscn").read_text()
    found = re.findall(r'\[node name="\w+" type="Node2D" parent="Props"\]\nposition = Vector2\(([\d.-]+), ([\d.-]+)\)\n.*\nprop = ExtResource\("(\w+)"\)', text)
    return [(name, float(x), float(y)) for x, y, name in found]


def outline_of(prop: str) -> tuple[np.ndarray, float]:
    """A prop's standing picture as a mask, and the column of its foot."""
    art = prop.replace("holding_", "broken_") + ("_stuck" if prop.startswith("holding_") else "")
    path = ROOT / "content/props" / art / f"{PROP_ART.get(art, 'still')}@2x.png"
    alpha = np.asarray(Image.open(path).convert("RGBA"))[:, :, 3] > 100
    rows = np.where(alpha.any(1))[0]
    alpha = alpha[: rows[-1] - 3]
    return alpha, alpha.shape[1] / 2


def cast(shade: np.ndarray, mask: np.ndarray, foot_col: float, foot: tuple[float, float], way: tuple[float, float], long: float,
         spread: float = 0.0, strength: float = 1.0, fade: float = 0.0, wide: float = 1.0) -> None:
    """`mask` (a standing picture, its foot at its bottom) laid on the floor from `foot` (px), along `way`, `long` times
    as long as it is tall and `spread` wider at its end; `shade` keeps the darkest."""
    tall, across = mask.shape
    dx, dy = way
    size = math.hypot(dx, dy)
    dx, dy = dx / size, dy / size
    reach = tall * long
    half = across * wide * (1 + spread) / 2 + 2
    ends = [(foot[0] + dx * a * reach + -dy * b * half, foot[1] + dy * a * reach + dx * b * half) for a in (0, 1) for b in (-1, 1)]
    x0, x1 = max(0, int(min(e[0] for e in ends))), min(shade.shape[1], int(max(e[0] for e in ends)) + 2)
    y0, y1 = max(0, int(min(e[1] for e in ends)) - 4), min(shade.shape[0], int(max(e[1] for e in ends)) + 2)
    if x0 >= x1 or y0 >= y1:
        return
    y, x = np.mgrid[y0:y1, x0:x1]
    rx, ry = x + 0.5 - foot[0], y + 0.5 - foot[1]
    along = (rx * dx + ry * dy) / reach
    side = (rx * -dy + ry * dx) * (-1 if dy > 0 else 1)
    u = side / (wide * (1 + spread * np.clip(along, 0, 1))) + foot_col
    v = tall - 1 - along * tall
    ok = (along >= 0) & (along < 1) & (u >= 0) & (u < across)
    hit = np.zeros(ok.shape, bool)
    hit[ok] = mask[v[ok].astype(int).clip(0, tall - 1), u[ok].astype(int)]
    part = shade[y0:y1, x0:x1]
    np.maximum(part, np.where(hit, strength * (1 - fade * np.clip(along, 0, 1)), 0), out=part)


def drawn(parts: list, w: int, h: int) -> np.ndarray:
    canvas = sr.draw(parts, w, h)
    out = np.zeros((canvas.height, canvas.width, 4), np.uint8)
    for y, row in enumerate(canvas.pixels):
        for x, colour in enumerate(row):
            if colour is not None:
                out[y, x] = (*rgb(colour), 255)
    return out


def great_staff(head: str, scale: float, length: float, lean: float, seed: int) -> np.ndarray:
    """A dead staff `length` units tall under its head, its head `scale` times a prop's, its foot the picture's bottom middle."""
    draw, keepsake = ga.HEADS[head]
    wood = ga.WOOD
    r = 2.0 * scale
    head_parts = [sr.moved(p, 0.0, 0.0, scale) for p in [*draw(), *ga._burl((0.0, ga.BURL)), *keepsake()]]
    tall = length + 19 * scale
    w, h = math.ceil(24 * scale + abs(math.sin(lean)) * tall * 1.4) // 2 * 2 + 4, math.ceil(tall) + 4
    parts = [sr.rod((0.0, 0.0), (0.0, length), r * 0.95, r * 1.15, seed=seed, **wood), *head_parts]
    foot = (w / 2, h - 1.0)
    return drawn(ga.about([ga.pa.shifted(p, foot[0], foot[1] - length) for p in parts], foot, 0, 0, lean), w, h)


def silhouette(art: np.ndarray, dark: tuple[int, int, int], mid: tuple[int, int, int], rim: tuple[int, int, int], rim_side: tuple[int, int] = (0, -1), keep: float = 0.16) -> np.ndarray:
    """`art` against the light: nearly one dark, its own shades a breath of it, a lit line where it faces the light."""
    out = art.copy()
    on = art[:, :, 3] > 0
    grey = art[:, :, :3].mean(2) / 255
    for c in range(3):
        out[:, :, c] = np.clip(dark[c] + (mid[c] - dark[c]) * np.clip(grey * 2.2, 0, 1) + art[:, :, c] * keep * 0.3, 0, 255)
    moved = np.zeros_like(on)
    dx, dy = rim_side
    src = np.pad(on, 2)
    moved = src[2 + dy * 2: 2 + dy * 2 + on.shape[0], 2 + dx * 2: 2 + dx * 2 + on.shape[1]]
    out[on & ~moved, :3] = rim
    return out


def paste(under: np.ndarray, over: np.ndarray, x: int, y: int) -> None:
    h, w = over.shape[:2]
    x0, y0, x1, y1 = max(0, x), max(0, y), min(under.shape[1], x + w), min(under.shape[0], y + h)
    if x0 >= x1 or y0 >= y1:
        return
    part, own = under[y0:y1, x0:x1], over[y0 - y:y1 - y, x0 - x:x1 - x]
    on = own[:, :, 3] > 0
    part[on] = own[on]


def great_tree(w: int, h: int, seed: int, dark: tuple, mid: tuple, rim: tuple, ribbon: tuple | None) -> np.ndarray:
    """A dead tree in a picture of `w` x `h` pixels, its foot at the bottom middle, grown branch by branch."""
    img = Image.new("RGBA", (w, h))
    pen, dice, tips = ImageDraw.Draw(img), random.Random(seed), []
    strokes: list[tuple[float, float, float]] = []

    def grow(x: float, y: float, way: float, long: float, r: float, depth: int) -> None:
        turn = dice.uniform(-0.007, 0.007)
        steps = int(long)
        for i in range(steps):
            t = i / steps
            way += turn + dice.gauss(0, 0.035)
            # Branches reach out, then up.
            way += (-math.pi / 2 - way) * (0.006 if depth else 0.02)
            x, y = x + math.cos(way), y + math.sin(way)
            strokes.append((x, y, r * (1 - 0.45 * t)))
            if depth and r > 2 and i > steps * 0.35 and dice.random() < 0.012:
                grow(x, y, way + dice.choice((-1, 1)) * dice.uniform(0.5, 1.0), long * 0.4, r * 0.45, depth + 2)
        if r < 2.6 or depth > 6:
            tips.append((x, y))
            return
        many = 3 if depth == 0 else 2
        for k in range(many):
            off = (k - (many - 1) / 2) * dice.uniform(0.7, 1.05) + dice.uniform(-0.15, 0.15)
            grow(x, y, way + off, long * dice.uniform(0.66, 0.86), r * 0.6, depth + 1)

    foot = (w / 2, h - 2.0)
    grow(*foot, -math.pi / 2 - 0.06, h * 0.24, h * 0.055, 0)
    # The trunk's foot spreads in roots.
    for side in (-1, 1):
        for k in range(3):
            x, y, way = foot[0], foot[1] - h * 0.05, (0.5 + 0.35 * k)
            for i in range(int(h * 0.11)):
                x, y = x + side * math.cos(way), min(foot[1], y + math.sin(way) * 0.8)
                strokes.append((x, y, max(1.0, h * 0.02 * (1 - i / (h * 0.11)))))
    for grow_by, colour, up in ((0.0, dark, 0.0),):
        for x, y, r in strokes:
            r += grow_by
            pen.ellipse((x - r, y - r, x + r, y + r), fill=(*colour, 255))
    for x, y, r in strokes:
        if r > 2.4:
            pen.ellipse((x - r * 0.75, y - r * 0.8, x + r * 0.2, y + r * 0.2), fill=(*mid, 255))
    grain = random.Random(seed + 1)
    for x, y, r in strokes:
        if r > 4 and grain.random() < 0.5:
            at = x + grain.uniform(-0.7, 0.5) * r
            pen.line((at, y, at + grain.uniform(-1, 1), y + grain.uniform(4, 12)), fill=(*dark, 255))
    return np.array(img)


def standing_tree(tall: np.ndarray, share: float, rim: tuple, ribbon: tuple, seed: int) -> np.ndarray:
    """The tree of `great_tree` at `share` of its size, the moon's line on it and mourners' ribbons in its branches."""
    size = (round(tall.shape[1] * share) // 2 * 2, round(tall.shape[0] * share) // 2 * 2)
    alpha = np.asarray(Image.fromarray(tall[:, :, 3]).resize(size, Image.BOX)) > 70
    art = np.array(Image.fromarray(tall).resize(size, Image.NEAREST))
    art[alpha & (art[:, :, 3] == 0), :3] = tall[tall[:, :, 3] > 0][0][:3]
    art[:, :, 3] = alpha * 255
    src = np.pad(alpha, 1)
    art[alpha & ~src[1:-1, :-2], :3] = rim
    img, dice = Image.fromarray(art), random.Random(seed)
    pen = ImageDraw.Draw(img)
    ys, xs = np.where(alpha & ~src[2:, 1:-1])
    high = [(x, y) for x, y in zip(xs, ys) if y < size[1] * 0.6]
    for x, y in dice.sample(high, 22):
        for side, colour in ((0, ribbon[0]), (3, ribbon[1])):
            px = x + side
            for i in range(dice.randrange(12, 30)):
                px += math.sin(i * 0.35 + x) * 0.5 + 0.2
                pen.point([(px, y + i), (px + 1, y + i)], fill=(*colour, 255))
    return np.array(img)


def fallen_leaves(out: np.ndarray, near: tuple[float, float], many: int, seed: int) -> None:
    """The tree's last leaves, dull red, thick under it and a few everywhere."""
    dice = random.Random(seed)
    h, w = out.shape[:2]
    for i in range(many):
        x, y = (dice.gauss(near[0], w * 0.17), dice.gauss(near[1], h * 0.2)) if i % 5 < 2 else (dice.uniform(0, w), dice.uniform(0, h))
        x, y = int(x) // 1, int(y)
        if not (4 < x < w - 6 and 4 < y < h - 6):
            continue
        tone = dice.choice(((150, 34, 38), (122, 24, 34), (176, 52, 44)))
        for dx, dy, by in ((0, 0, 1), (1, 0, 1), (2, 0, 0.8), (1, 1, 0.7), (2, 1, 0.6), (0, -1, 1), (3, 1, 0.5))[: dice.randrange(4, 8)]:
            dx = dx if i % 2 else 3 - dx
            out[y + dy, x + dx] = (*(c * by for c in tone), 230)


# --- each look ----------------------------------------------------------------------------------------


def lay_shades(look: str, room: str, w: int, h: int, stand: list, sun: tuple[float, float]) -> np.ndarray:
    """How dark each pixel lies in the shade (0 to 1)."""
    shade = np.zeros((h, w), np.float32)
    for name, x, y in props_of(room):
        if any(flat in name for flat in FLAT):
            continue
        mask, col = outline_of(name)
        foot = (x * 2, y * 2 - 2)
        way = (foot[0] - sun[0], foot[1] - sun[1])
        far = math.hypot(*way)
        if look == "dusk":
            cast(shade, mask, col, foot, way, 2.7, 0.35, 1.0, 0.35)
        elif look == "bone":
            cast(shade, mask, col, foot, (0.62, 1.0), 1.7, 0.1, 1.0, 0.2)
        else:
            cast(shade, mask, col, foot, way, 1.2 + far / 300, 0.5 + far / 900, 1.0, 0.45)
    for art, x, y, how in stand:
        mask = art[:, :, 3] > 0
        if how.get("bold"):
            # Twigs throw no shade of their own; what is thick enough throws a whole one.
            pad = np.pad(mask, 2)
            core = np.logical_and.reduce([pad[2 + a:2 + a + mask.shape[0], 2 + b:2 + b + mask.shape[1]] for a in (-1, 1) for b in (-1, 1)])
            pad = np.pad(core, 3)
            mask = np.logical_or.reduce([pad[3 + a:3 + a + mask.shape[0], 3 + b:3 + b + mask.shape[1]] for a in range(-3, 4) for b in range(-3, 4) if a * a + b * b < 11])
        foot = (x, y)
        way = how.get("way") or (foot[0] - sun[0], foot[1] - sun[1])
        cast(shade, mask, mask.shape[1] / 2, foot, way, how["long"], how.get("spread", 0.3), how.get("strength", 1.0), how.get("fade", 0.3), how.get("wide", 1.0))
    return shade


def forest(w: int, door: float, seed: int, big: float) -> list[tuple[np.ndarray, int, int, dict]]:
    """The wood of dead staffs along the north rim: three rows, the farther the paler."""
    dice, out, heads = random.Random(seed), [], list(ga.HEADS)
    kinds: dict = {}
    def one(kind: int, scale: float, length: float, lean: float) -> np.ndarray:
        key = (heads[kind % 6], scale, length, lean)
        if key not in kinds:
            kinds[key] = great_staff(*key, seed=7)
        return kinds[key]
    for row, (scale, length, every, dark, mid, rim) in enumerate((
            (1.0, 40, 26, (66, 42, 96), (82, 54, 112), (138, 100, 172)),
            (1.5, 50, 44, (38, 24, 60), (54, 36, 78), (170, 140, 206)),
            (2.3, 62, 104, (18, 12, 32), (38, 26, 56), (212, 196, 232)))):
        x, k = 130.0 + row * 13, row
        while x < w - 130:
            gap = 46 if row < 2 else 74
            if abs(x / 2 - door) > gap:
                art = silhouette(one(k * 5 + row, scale * (1 + 0.12 * (k % 3) * (row == 2)) * big, length * big, (-0.09, 0.06, 0.02, 0.12, -0.04)[k % 5]), dark, mid, rim)
                out.append((art, int(x), 70 + row * 3, dict(long=(1.6, 2.0, 2.7)[row], spread=0.5, strength=(0.25, 0.6, 1.0)[row], fade=0.35, front=row)))
            k += 1
            x += every * 2 * dice.uniform(0.75, 1.3)
    return out


def sky(w: int, high: int, seed: int) -> np.ndarray:
    """The last light: a band over the rim, ember at the ground, violet, gone into the void above and at both ends."""
    stops = [(0.0, (226, 74, 88)), (0.07, (178, 46, 88)), (0.17, (124, 58, 142)), (0.4, (84, 48, 128)), (0.7, (42, 28, 78)), (1.0, (18, 12, 38))]
    y, x = np.mgrid[0:high, 0:w]
    streak = noise(w, high * 6, 46, seed)[::6][:high] - 0.5
    t = np.clip((high - y) / high + streak * 0.22, 0, 1)
    t = np.floor(t * 26 + ((x // 2 + y // 2) % 2) * 0.5) / 26
    out = np.zeros((high, w, 4), np.float32)
    for c in range(3):
        out[:, :, c] = np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops])
    ends = np.clip((np.minimum(x, w - x) - 150) / 260, 0, 1)
    out[:, :, 3] = 255 * np.clip((1 - t) * 1.5, 0, 1) * ends ** 1.3
    return out.astype(np.uint8)


def build(look: str, short: str) -> None:
    spec, room = LOOKS[look], ROOMS[short]
    new = f"look_{look}_{short}"
    folder = GRAVES / new
    folder.mkdir(exist_ok=True)
    shape = json.loads((GRAVES / room / f"{room}.shape.json").read_text())
    shape["ground"], shape["edge"] = f"look_{look}_turf", f"look_{look}"
    for area in shape["areas"]:
        area["ground"] = f"look_{look}_earth"
    (folder / f"{new}.shape.json").write_text(json.dumps(shape, indent="\t"))
    uw, uh = shape["size"]
    w, h = uw * 2, uh * 2
    door = 416.0 if short == "rows" else 352.0
    behind: list[tuple[np.ndarray, int, int]] = []
    front: list[tuple[np.ndarray, int, int]] = []
    spots: list[tuple[float, float, float, float]] = []
    y, x = np.mgrid[0:h, 0:w]
    grain = np.random.default_rng(3).choice([0.9, 1.0], (h // 2, w // 2)).repeat(2, 0).repeat(2, 1)
    if look == "dusk":
        sun = (w * 0.6, -620.0)
        stand = forest(w, door, 5 if short == "rows" else 9, 1.0)
        shade = lay_shades(look, room, w, h, stand, sun)
        lit = np.clip(1.08 - (y - 60) / (h * 1.02), 0.16, 1) ** 1.25 * np.clip(1.15 - np.abs(x - sun[0]) / (w * 1.05), 0.3, 1)
        # What light comes through between the trunks lies in long slats, all from the one sun.
        turn = (x - sun[0]) / (y - sun[1]) * 900 + 900
        slats = noise(1800, 4, 30, 11)[1][turn.astype(int).clip(0, 1799)] * 0.6 + noise(1800, 4, 85, 12)[1][turn.astype(int).clip(0, 1799)] * 0.4
        lit = lit * (0.22 + 0.95 * np.clip((slats - 0.38) * 4.0, 0, 1))
        strip = sky(w + 120, 250, 6)
        behind.append((strip, w // 2, 76 - 125))
        for art, px, py, how in stand:
            behind.append((art, px, py - art.shape[0] // 2))
        spots = [(uw * f, 46, 120, 0.22) for f in (0.2, 0.42, 0.6, 0.8)]
    elif look == "bone":
        sun = (0.0, 0.0)
        tall = great_tree(1000, 640, 34 if short == "rows" else 21, (24, 23, 32), (52, 50, 60), (188, 186, 196), None)
        tree = standing_tree(tall, 0.4, (188, 186, 196), ((176, 34, 40), (118, 20, 34)), 4)
        tx, ty = (int(w * 0.24), 78) if short == "rows" else (int(w * 0.27), 78)
        stand = [(tall, tx, ty - 4, dict(way=(0.62, 1.0), long=1.35, spread=0.2, strength=0.95, fade=0.2, wide=1.1))]
        shade = lay_shades(look, room, w, h, stand, sun)
        # The moon over the tree: brightest at its foot, and long rents in the cloud lying the way the shades fall.
        rent = noise(w, h, 1, 8) if False else noise(w + h, 4, 110, 8)[1][(x - y * 0.62 + h * 0.62).astype(int).clip(0, w + h - 1)]
        lit = np.clip(1.15 - np.hypot(x - w * 0.42, (y - h * 0.3) * 1.2) / (w * 0.62), 0.08, 1) * (0.45 + 0.75 * np.clip((rent - 0.3) * 2.4, 0, 1))
        front.append((tree, tx, ty - tree.shape[0] // 2))
        spots = [(uw * 0.42, uh * 0.4, 230, 0.2)]
    else:
        sx = int(w * (0.33 if short == "rows" else 0.36))
        staff = great_staff("ring", 4.4, 58.0, 0.13, 5)
        dark = silhouette(staff, (18, 20, 22), (84, 88, 72), (214, 238, 160), (0, 1), 0.5)
        sun = (sx + 40.0, 10.0)
        stand = []
        shade = lay_shades(look, room, w, h, stand, sun)
        far = np.hypot(x - sun[0], (y - sun[1]) * 1.08)
        # It shines through a broken ring, so it goes out in rays.
        turn = np.arctan2(y - sun[1] + 40, x - sun[0]) / math.pi * 1000
        rays = noise(1100, 4, 34, 12)[1][turn.astype(int).clip(0, 1099)] * 0.65 + noise(1100, 4, 90, 13)[1][turn.astype(int).clip(0, 1099)] * 0.35
        rays = np.clip((rays - 0.36) * 4.5, 0, 1)
        lit = np.clip(1.3 / (1 + (far / 470) ** 2) - 0.1, 0, 1) * (1 - (1 - rays) * 0.62 * np.clip(far / 260 - 0.3, 0, 1))
        front.append((dark, sx, 80 - dark.shape[0] // 2))
        # What is left of its light, held in the ring.
        gem = (sx + 32, 80 - dark.shape[0] + 82)
        gy, gx = np.mgrid[0:560, 0:560]
        away = np.hypot(gx - 280, gy - 280) / 280
        halo = np.zeros((560, 560, 4), np.uint8)
        halo[:, :, :3] = spec["lit"]
        halo[:, :, 3] = (np.floor(np.clip(1 - away, 0, 1) ** 2.2 * 24) / 24 * 235).astype(np.uint8)
        behind.append((halo, *gem))
        spots = [(sun[0] / 2, 40, 250, 0.85)]
    lit = np.clip(lit * grain, 0, 1)
    dim = np.clip(shade, 0, 1)
    out = np.zeros((h, w, 4), np.float32)
    la = lit * (1 - dim) * spec["lit_a"]
    # Away from the light the ground falls off by itself; in a shade it is darker still.
    da = np.maximum(dim * spec["dark_a"] * (0.55 + 0.45 * np.clip(lit * 1.6, 0, 1)), (1 - lit) * 0.35)
    da = np.where(dim > 0, np.maximum(da, dim * spec["dark_a"] * 0.6), da)
    full = la + da * (1 - la)
    for c in range(3):
        out[:, :, c] = (spec["lit"][c] * la + spec["dark"][c] * da * (1 - la)) / np.maximum(full, 1e-4)
    out[:, :, 3] = full * 255
    # In steps, so the picture packs small.
    out[:, :, :3] = np.round(out[:, :, :3] / 6) * 6
    out[:, :, 3] = np.round(out[:, :, 3] / 6) * 6
    if look == "bone":
        fallen_leaves(out, (w * 0.4, h * 0.45), 1300 if short == "rows" else 900, 8)
    Image.fromarray(out.astype(np.uint8)).save(folder / "lying@2x.png", optimize=True)

    def flat(things: list, name: str) -> tuple[float, float] | None:
        if not things:
            return None
        x0, y0 = min(px - a.shape[1] // 2 for a, px, _ in things), min(py - a.shape[0] // 2 for a, _, py in things)
        x1, y1 = max(px + a.shape[1] // 2 + 1 for a, px, _ in things), max(py + a.shape[0] // 2 + 1 for a, _, py in things)
        x0, y0, x1, y1 = x0 - x0 % 2, y0 - y0 % 2, x1 + x1 % 2, y1 + y1 % 2
        sheet = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)
        for a, px, py in things:
            paste(sheet, a, px - a.shape[1] // 2 - x0, py - a.shape[0] // 2 - y0)
        Image.fromarray(sheet).save(folder / f"{name}@2x.png", optimize=True)
        return ((x0 + x1) / 4, (y0 + y1) / 4)

    places = {"behind": flat(behind, "behind"), "front": flat(front, "front")}
    scene(look, spec, room, new, folder, (uw, uh), places, spots)


def scene(look: str, spec: dict, room: str, new: str, folder: Path, size: tuple[int, int], places: dict, spots: list) -> None:
    text = (GRAVES / room / f"{room}.tscn").read_text().replace(f"graveyard/{room}/{room}_ground", f"graveyard/{new}/{new}_ground")
    text = re.sub(r"\[gd_scene load_steps=\d+", "[gd_scene", text)
    text = re.sub(r'\[node name="Moon\d".*?\n\n', "", text, flags=re.S)
    if spec["lantern"]:
        text = text.replace("res://content/props/iron_lantern/iron_lantern.tres", f"res://content/props/look_lantern_{look}/look_lantern_{look}.tres")
    if look == "bone":
        text = text.replace('colours = Array[StringName]([&"wood"])', 'colours = Array[StringName]([&"fire"])')
    refs = [f'[ext_resource type="Texture2D" path="res://content/rooms/graveyard/{new}/lying@2x.png" id="look_lying"]']
    refs += [f'[ext_resource type="Texture2D" path="res://content/rooms/graveyard/{new}/{name}@2x.png" id="look_{name}"]' for name, at in places.items() if at]
    text = text.replace('[sub_resource type="Resource" id="leaves"]', "\n".join(refs) + '\n\n[sub_resource type="Resource" id="leaves"]', 1)
    nodes = ""
    for i, (x, y, reach, strength) in enumerate(spots):
        r, g, b = spec["spot"]
        nodes += (f'[node name="LookLight{i}" type="Marker2D" parent="Decor" groups=["light_spot"]]\nposition = Vector2({x:.0f}, {y:.0f})\nmetadata/light_tint = Color({r}, {g}, {b}, 1)\n'
                  f'metadata/light_reach = {reach:.1f}\nmetadata/light_strength = {strength}\nmetadata/light_flicker = 0.0\n\n')
    nodes += ('[node name="Lying" type="Node2D" parent="."]\nz_index = -2\n\n[node name="Look" type="Sprite2D" parent="Lying" groups=["on_floor"]]\ntexture_filter = 1\n'
              f'position = Vector2({size[0] / 2:g}, {size[1] / 2:g})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("look_lying")\n\n')
    for name, at in places.items():
        if at:
            nodes += (f'[node name="Look{name.title()}" type="Sprite2D" parent="."]\nz_index = {-60 if name == "behind" else -1}\ntexture_filter = 1\nposition = Vector2({at[0]:g}, {at[1]:g})\n'
                      f'scale = Vector2(0.5, 0.5)\ntexture = ExtResource("look_{name}")\n\n')
    text = text.replace('[node name="Props" type="Node2D" parent="."]', nodes + '[node name="Props" type="Node2D" parent="."]', 1)
    (folder / f"{new}.tscn").write_text(text)
    res = (GRAVES / room / f"{room}.tres").read_text().replace(f"graveyard/{room}/{room}", f"graveyard/{new}/{new}")
    res = res.replace(f'id = &"{room}"', f'id = &"{new}"').replace("graveyard_mist.tres", f"look_{look}_mist.tres")
    res = re.sub(r"\nshade = .*", "\nshade = Color({}, {}, {}, 1)".format(*spec["shade"]), res)
    (folder / f"{new}.tres").write_text(res)
    import subprocess
    subprocess.run([sys.executable, str(ROOT / "tools/ground_shape.py"), str(folder / f"{new}.shape.json")], check=True)


def shared(look: str) -> None:
    """A look's grounds, edge, mist and lantern."""
    spec = LOOKS[look]
    for kind in ("turf", "earth"):
        data = json.loads((ROOT / f"content/grounds/grave_{kind}/ground.json").read_text())
        base, patch, light, dark = spec[kind]
        data["about"] = f"PROTOTYPE: {look}."
        data["base"], data["patches"]["colour"] = base, patch
        data["speckle"], data["fine"]["grains"] = [[light, 0.02], [dark, 0.03]], [[light, dark, 0.03]]
        folder = ROOT / f"content/grounds/look_{look}_{kind}"
        folder.mkdir(exist_ok=True)
        (folder / "ground.json").write_text(json.dumps(data, indent="\t"))
    edge = json.loads((ROOT / "content/edges/crypt_edge/edge.json").read_text())
    low, high = spec["edge"]
    edge["deep"], edge["lip"]["shades"] = spec["deep"], [low, high]
    edge["lip"]["pebbles"]["shades"] = edge["lip"]["rubble"]["shades"] = [low, spec["rock"][1], high]
    edge["rock"]["shades"], edge["rock"]["strata"] = list(spec["rock"]), spec["deep"]
    folder = ROOT / f"content/edges/look_{look}"
    folder.mkdir(exist_ok=True)
    (folder / "edge.json").write_text(json.dumps(edge, indent="\t"))
    mist = (GRAVES / "graveyard_mist.tres").read_text()
    (r, g, b), thick, middle = spec["mist"]
    mist = re.sub("colour = .*", f"colour = Color({r}, {g}, {b}, 1)", mist)
    mist = re.sub("thickness = .*", f"thickness = {thick}", re.sub("middle = .*", f"middle = {middle}", mist))
    (GRAVES / f"look_{look}_mist.tres").write_text(re.sub("edge_reach = .*", "edge_reach = 56.0", mist))
    if spec["lantern"]:
        name = f"look_lantern_{look}"
        folder = ROOT / "content/props" / name
        folder.mkdir(exist_ok=True)
        flame = np.asarray(Image.open(ROOT / "content/props/iron_lantern/flame@2x.png").convert("RGBA")).astype(np.float32)
        level = flame[:, :, :3].max(2) / 255
        for c in range(3):
            flame[:, :, c] = np.clip(level ** 1.2 * 255 * spec["lantern"][c] + np.clip(level - 0.75, 0, 1) * 3 * 150, 0, 255)
        Image.fromarray(flame.astype(np.uint8)).save(folder / "flame@2x.png")
        text = (ROOT / "content/props/iron_lantern/iron_lantern.tres").read_text().replace("iron_lantern/flame@2x", f"{name}/flame@2x").replace('id = &"iron_lantern"', f'id = &"{name}"')
        text = re.sub("light_tint = .*", "light_tint = Color({}, {}, {}, 1)".format(*spec["lantern"]), text).replace('&"ice"', '&"bone"').replace("light_reach = 128.0", f"light_reach = {spec['reach']}")
        (folder / f"{name}.tres").write_text(re.sub(r' uid="[^"]*"', "", text))


if __name__ == "__main__":
    for look in sys.argv[1:] or list(LOOKS):
        shared(look)
        for short in ROOMS:
            build(look, short)
