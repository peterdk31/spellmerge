# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What the journey's picture is painted with: one canvas of 1280 x 720 art pixels, shapes as masks over it, and the
game's own things (tools/sprite_rules.py) redrawn at any size and stood on it.

A colour is three numbers 0..1. A mask is a whole picture of booleans. Every place is in art pixels, y down."""

from __future__ import annotations

import math
from functools import lru_cache
from typing import Callable, Sequence

import numpy as np

import sprite_rules as sr
from menu_art.draw import blur, dither, grown, hash2, in_polygon, layered_noise, rgb

WIDE, HIGH = 1280, 720
X, Y = np.meshgrid(np.arange(WIDE) + 0.5, np.arange(HIGH) + 0.5)
INK = rgb("#14121f")

Point = tuple[float, float]


def ramp(*colours: str) -> np.ndarray:
    return np.array([rgb(c) for c in colours])


# --- lines and shapes ---------------------------------------------------------------------------


def curve(points: Sequence[Point], step: float = 3.0) -> np.ndarray:
    """A smooth line through `points` (Catmull-Rom), about a point every `step` pixels."""
    p = np.array([points[0], *points, points[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        n = max(2, int(np.hypot(*(c - b)) / step))
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    return np.concatenate([*out, p[-1:]])


def line_y(points: Sequence[Point], rough: float = 0.0, seed: int = 0, scale: float = 9.0) -> np.ndarray:
    """For every column the height of a smooth line through `points` (told left to right), `rough` pixels uneven."""
    c = curve(points, 2.0)
    order = np.argsort(c[:, 0])
    across = np.arange(WIDE) + 0.5
    y = np.interp(across, c[order, 0], c[order, 1])
    return y + rough * 2 * (layered_noise(across / scale, across * 0 + seed, seed, 3) - 0.5)


def inside(points: Sequence[Point] | np.ndarray) -> np.ndarray:
    """The pixels a polygon holds."""
    pts = np.asarray(points, float)
    out = np.zeros((HIGH, WIDE), bool)
    x0, y0 = np.maximum(np.floor(pts.min(0)).astype(int) - 1, 0)
    x1, y1 = np.ceil(pts.max(0)).astype(int) + 2
    if x1 <= 0 or y1 <= 0:
        return out
    box = np.s_[y0:y1, x0:x1]
    out[box] = in_polygon(X[box], Y[box], [tuple(q) for q in pts])
    return out


def oval(cx: float, cy: float, rx: float, ry: float) -> np.ndarray:
    return ((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2 < 1


def along(points: np.ndarray, reach: float) -> tuple[np.ndarray, np.ndarray]:
    """Each pixel's distance to the line `points` (999 where farther than `reach`) and how far along it that is
    (pixels from its start)."""
    far = np.full((HIGH, WIDE), 999.0)
    way = np.zeros((HIGH, WIDE))
    run = 0.0
    for a, b in zip(points[:-1], points[1:]):
        long = float(np.hypot(*(b - a)))
        x0, x1 = int(max(min(a[0], b[0]) - reach, 0)), int(max(max(a[0], b[0]) + reach + 2, 0))
        y0, y1 = int(max(min(a[1], b[1]) - reach, 0)), int(max(max(a[1], b[1]) + reach + 2, 0))
        box = np.s_[y0:y1, x0:x1]
        t = np.clip(((X[box] - a[0]) * (b[0] - a[0]) + (Y[box] - a[1]) * (b[1] - a[1])) / (long * long + 1e-9), 0, 1)
        d = np.hypot(X[box] - a[0] - t * (b[0] - a[0]), Y[box] - a[1] - t * (b[1] - a[1]))
        near = d < far[box]
        far[box] = np.where(near, d, far[box])
        way[box] = np.where(near, run + t * long, way[box])
        run += long
    return far, way


def edge(mask: np.ndarray, dx: int, dy: int) -> np.ndarray:
    """The pixels of `mask` whose neighbour (dx, dy) away is not in it."""
    moved = np.zeros_like(mask)
    h, w = mask.shape
    moved[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)] = mask[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)]
    return mask & ~moved


def shade(level: np.ndarray, colours: np.ndarray, rough: float = 0.55) -> np.ndarray:
    """`level` (0..1) as flat steps of `colours`, dark to light, the borders between two a little dithered."""
    n = len(colours)
    step = np.clip(np.floor(level * n + dither(HIGH, WIDE) * rough), 0, n - 1).astype(int)
    return colours[step]


# --- the canvas ---------------------------------------------------------------------------------


class Canvas:
    """The world as it is painted: `day` as the moon has it, `lamp` how much each lamp's colour falls where, and
    `region` whose place each pixel is."""

    def __init__(self) -> None:
        self.day = np.zeros((HIGH, WIDE, 3))
        self.lamp = np.zeros((HIGH, WIDE, 3))
        self.fire = np.zeros((HIGH, WIDE, 3))
        self.region = np.zeros((HIGH, WIDE), int)
        self.water = np.zeros((HIGH, WIDE), bool)
        self.place = 0

    def lay(self, mask: np.ndarray, colour: np.ndarray, much: float | np.ndarray = 1.0) -> None:
        """`colour` (one, or a picture of them) where `mask` is; `much` of it."""
        colour = np.broadcast_to(colour, (HIGH, WIDE, 3))[mask]
        k = much[mask][:, None] if isinstance(much, np.ndarray) else much
        self.day[mask] = self.day[mask] * (1 - k) + colour * k

    def own(self, mask: np.ndarray) -> None:
        """`mask` is this place's, and dry."""
        self.region[mask] = self.place
        self.water[mask] = False
        self.lamp[mask] = 0
        self.fire[mask] = 0

    def dim(self, mask: np.ndarray, much: float | np.ndarray, toward: str = "#14102a") -> None:
        self.lay(mask, rgb(toward), much)

    def ink_round(self, mask: np.ndarray, colour: np.ndarray = INK) -> None:
        self.lay(grown(mask) & ~mask, colour)

    def stand(self, sprite: np.ndarray, x: float, y: float, tint: Sequence[float] | None = None, flip: bool = False,
              dark: float = 0.0, toward: str = "#1a1536") -> np.ndarray:
        """`sprite` stood with its foot's middle at (x, y); its mask. `tint` multiplies its colours, `dark` of
        `toward` lies over them."""
        if flip:
            sprite = sprite[:, ::-1]
        h, w = sprite.shape[:2]
        left, top = int(round(x - w / 2)), int(round(y - h))
        x0, y0, x1, y1 = max(left, 0), max(top, 0), min(left + w, WIDE), min(top + h, HIGH)
        mask = np.zeros((HIGH, WIDE), bool)
        if x1 <= x0 or y1 <= y0:
            return mask
        part = sprite[y0 - top:y1 - top, x0 - left:x1 - left]
        mask[y0:y1, x0:x1] = part[..., 3] > 0
        self.own(mask)
        colour = part[..., :3][part[..., 3] > 0]
        if tint is not None:
            colour = np.clip(colour * np.array(tint), 0, 1)
        self.day[mask] = colour * (1 - dark) + rgb(toward) * dark
        return mask

    def lit(self, x: float, y: float, reach: float, colour: str, strength: float = 1.0, squash: float = 1.0,
            within: np.ndarray | None = None, halo: float = 0.12) -> None:
        """A lamp at (x, y): its light falls on what is round it, `reach` pixels far, with a soft halo of its own."""
        x0, x1 = int(max(x - reach, 0)), int(min(x + reach + 1, WIDE))
        y0, y1 = int(max(y - reach, 0)), int(min(y + reach + 1, HIGH))
        if x1 <= x0 or y1 <= y0:
            return
        box = np.s_[y0:y1, x0:x1]
        d = np.hypot(X[box] - x, (Y[box] - y) / squash) / reach
        fall = np.clip(1 - d, 0, 1) ** 2
        # Steps, softly dithered: the world's light is cut in bands (docs/STYLE.md).
        fall = np.clip(np.floor(fall * 9 + 0.5 + dither(y1 - y0, x1 - x0) * 0.9) / 9, 0, 1) * 0.75 + fall * 0.25
        if within is not None:
            fall = fall * within[box]
        self.lamp[box] += fall[..., None] * rgb(colour) * strength
        self.fire[box] += np.clip(1 - d * 1.5, 0, 1)[..., None] ** 3 * rgb(colour) * halo * strength

    def burn(self, mask: np.ndarray, colour: np.ndarray) -> None:
        """What shines itself: a flame, a window."""
        self.fire[mask] = np.broadcast_to(colour, (HIGH, WIDE, 3))[mask] - self.day[mask]

    def lamps(self) -> np.ndarray:
        """All the lamps add to `day` (it may be less than nothing only where a flame covers what is there)."""
        return self.day * self.lamp * 2.1 + self.lamp * 0.035 + self.fire


# --- the game's own things, small ------------------------------------------------------------------


def as_array(pixels: list[list[str | None]]) -> np.ndarray:
    out = np.zeros((len(pixels), len(pixels[0]), 4))
    for y, row in enumerate(pixels):
        for x, colour in enumerate(row):
            if colour is not None:
                out[y, x, :3] = rgb(colour)
                out[y, x, 3] = 1
    return out


def trimmed(sprite: np.ndarray) -> np.ndarray:
    held = sprite[..., 3] > 0
    rows, columns = np.flatnonzero(held.any(1)), np.flatnonzero(held.any(0))
    return sprite[rows[0]:rows[-1] + 1, columns[0]:columns[-1] + 1]


def small(parts: list[sr.Part], wide: float, high: float, scale: float, turn: float = 0.0,
          recolour: dict[str, str] | None = None) -> np.ndarray:
    """The game's own thing drawn from its parts at `scale` of its size, one art pixel its outline still."""
    w, h = math.ceil(wide * scale) + 4, math.ceil(high * scale) + 4
    pad = 0.0 if turn == 0.0 else max(w, h) / 2.0
    moved = [sr.moved(p, 2 + pad, 2 + pad, scale) for p in parts]
    if turn:
        cx, cy = w / 2 + pad, h / 2 + pad
        moved = [sr.moved(sr.moved(p, -cx, -cy), cx, cy, 1.0, turn) for p in moved]
    pixels = sr.draw(moved, math.ceil(w + pad * 2), math.ceil(h + pad * 2)).pixels
    if recolour:
        pixels = [[recolour.get(c, c) if c else None for c in row] for row in pixels]
    return trimmed(as_array(pixels))


def scatter(count: int, seed: int, held: np.ndarray, pick: Callable[[np.ndarray], np.ndarray] | None = None) -> np.ndarray:
    """`count` places (x, y) inside `held`, back to front."""
    dice = np.random.default_rng(seed)
    ys, xs = np.nonzero(held)
    if not len(xs):
        return np.zeros((0, 2))
    weights = None
    if pick is not None:
        weights = pick(np.stack([xs, ys], 1))
        weights = weights / weights.sum()
    at = dice.choice(len(xs), min(count, len(xs)), replace=False, p=weights)
    places = np.stack([xs[at], ys[at]], 1)
    return places[np.argsort(places[:, 1])]


# --- surfaces ---------------------------------------------------------------------------------------


def cells(x: np.ndarray, y: np.ndarray, seed: int) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """Uneven cells a unit wide: each point's cell (a number 0..1), how far it is from the cell's border, and where in
    the cell it lies (x, y from its middle)."""
    xi, yi = np.floor(x), np.floor(y)
    first, second = np.full(x.shape, 9.0), np.full(x.shape, 9.0)
    name, ox, oy = np.zeros(x.shape), np.zeros(x.shape), np.zeros(x.shape)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            cx, cy = xi + dx, yi + dy
            px = cx + 0.15 + 0.7 * hash2(cx, cy, seed)
            py = cy + 0.15 + 0.7 * hash2(cx, cy, seed + 1)
            d = np.hypot(x - px, y - py)
            near = d < first
            second = np.where(near, first, np.minimum(second, d))
            name = np.where(near, hash2(cx, cy, seed + 2), name)
            ox, oy = np.where(near, x - px, ox), np.where(near, y - py, oy)
            first = np.where(near, d, first)
    return name, second - first, ox, oy


@lru_cache(maxsize=8)
def leaves(wide: float, high: float, seed: int) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]:
    """`cells` over the whole picture, kept: what is clipped alike shares its leaves."""
    return cells(X / wide, Y / high, seed)


def rock(canvas: Canvas, mask: np.ndarray, colours: np.ndarray, wide: float, high: float, seed: int,
         level: float | np.ndarray = 0.45, crack: float = 0.07) -> None:
    """Broken rock: blocks `wide` by `high`, each with a face of its own, lit from the top left."""
    bend = 6 * (layered_noise(X / 40, Y / 40, seed, 3) - 0.5)
    name, border, ox, oy = cells((X + bend) / wide, (Y + bend) / high, seed)
    light = level + (name - 0.5) * 0.42 - (ox + oy) * 0.36 + (layered_noise(X / 5, Y / 5, seed + 5, 2) - 0.5) * 0.3
    colour = shade(light, colours)
    colour = np.where((border < crack)[..., None], colours[0] * 0.55, colour)
    colour = np.where(((border >= crack) & (border < crack * 2.1) & (ox + oy < 0))[..., None], colours[min(len(colours) - 1, 3)], colour)
    canvas.lay(mask, colour)


def crown(canvas: Canvas, x: float, y: float, rx: float, ry: float, colours: np.ndarray, seed: int, leaf: float = 4.0,
          level: float = 0.5, ink: bool = True) -> np.ndarray:
    """A round of leaves, its middle at (x, y)."""
    x0, x1 = max(int(x - rx - 4), 0), min(int(x + rx + 5), WIDE)
    y0, y1 = max(int(y - ry - 4), 0), min(int(y + ry + 5), HIGH)
    mask = np.zeros((HIGH, WIDE), bool)
    if x1 <= x0 or y1 <= y0:
        return mask
    box = np.s_[y0:y1, x0:x1]
    px, py = (X[box] - x) / rx, (Y[box] - y) / ry
    name, border, ox, oy = cells(X[box] / leaf, Y[box] / (leaf * 0.8), seed)
    ragged = np.hypot(px, py) + (name - 0.5) * 0.24
    held = ragged < 0.96
    light = level - (px * 0.42 + py * 0.62) * 0.62 + (name - 0.5) * 0.3 - (ox + oy) * 0.26
    n = len(colours)
    step = np.clip(np.floor(light * n), 0, n - 1).astype(int)
    colour = colours[step]
    colour[(border < 0.1) & (light < 0.62)] = colours[0]
    mask[box] = held
    canvas.own(mask)
    canvas.day[box] = np.where(held[..., None], colour, canvas.day[box])
    if ink:
        canvas.ink_round(mask, colours[0] * 0.5)
    return mask


def fades(top: np.ndarray | float, foot: np.ndarray | float) -> np.ndarray:
    """0 at `top` and above, 1 at `foot` and below."""
    return np.clip((Y - top) / (np.asarray(foot) - top + 1e-6), 0, 1)
