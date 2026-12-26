# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The brush the castle's art is drawn with: a sheet of art pixels, shapes as signed distances (below 0: inside), and
the ways to lay one in a ramp of flat shades. No pixel is ever half there, no edge is smoothed.

The castle has shades of its own (docs/STYLE.md, "Rooms go further"): warm, near black, red and candle gold.
"""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

INK = (20, 14, 22)
LIGHT = (-0.5, -0.62, 0.6)


def hx(text: str) -> tuple[int, int, int]:
    text = text.lstrip("#")
    return (int(text[0:2], 16), int(text[2:4], 16), int(text[4:6], 16))


def ramp(*shades: str) -> np.ndarray:
    return np.array([hx(shade) for shade in shades], float)


IVORY = ramp("#5b3a35", "#8c6048", "#bd9366", "#e2c48f", "#f7e6bd")
BRASS = ramp("#3a2618", "#6b4722", "#a3742c", "#d8a848", "#f6e096")
SILVER = ramp("#2a2430", "#4e4756", "#7f7682", "#b5abb0", "#ebe4e0")
WOOD = ramp("#24151b", "#40262a", "#673e37", "#925f45", "#bf885c")
CHINA = ramp("#5e5262", "#93848c", "#c6b7b4", "#e8dccf", "#fff8ea")
ROBE = ramp("#17111f", "#241a30", "#352645", "#4b375f", "#6a507f")
# The same robe by candle light, which takes most of the blue: painted bluer, so it is still the colour of night there.
ROBE_BY_CANDLE = ramp("#140f2c", "#201747", "#322267", "#48318c", "#6a4cb8")
RED = ramp("#2f1018", "#5c1922", "#8f2a2c", "#bd4538", "#e07a55")
PAPER = ramp("#6d5a55", "#9d8573", "#c6ad8c", "#e2cda6", "#f6e8c6")
GREEN = ramp("#1c2a18", "#344a22", "#587230", "#8dab46", "#d3e08a")
# The soup that has gone thick and pale, and the carrots in it.
SOUP = ramp("#22301c", "#3d5524", "#587333", "#73904a", "#d5e39a")
CARROT = ramp("#6b2f12", "#a84f1a", "#d9782a", "#f0a04a", "#fbd08a")
STONE = ramp("#1c141d", "#30232d", "#4a3840", "#6b5455", "#957a70")
IRON = ramp("#130e15", "#221a24", "#372c38", "#54454f", "#83706f")
BOTTLE = ramp("#17302c", "#24483f", "#3a6655", "#5c8a70", "#8fb592")
MOON = ramp("#141a2e", "#24345a", "#456292", "#86a9cc", "#d2e6f0")


class Sheet:
    """`wide` by `high` art pixels, clear."""

    def __init__(self, wide: int, high: int) -> None:
        self.wide, self.high = wide, high
        self.pixels = np.zeros((high, wide, 4))
        self.yy, self.xx = np.mgrid[0:high, 0:wide].astype(float)

    def put(self, mask: np.ndarray, colour: object) -> None:
        mask = mask.astype(bool)
        colour = np.asarray(colour, float)
        self.pixels[mask, :3] = colour if colour.ndim == 1 else colour[mask]
        self.pixels[mask, 3] = 255

    def times(self, mask: np.ndarray, by: object) -> None:
        """What is drawn there, darker or lighter."""
        mask = mask & (self.pixels[..., 3] > 0)
        self.pixels[mask, :3] = np.clip(self.pixels[mask, :3] * np.asarray(by, float), 0, 255)

    def clear(self, mask: np.ndarray) -> None:
        self.pixels[mask] = 0

    def drawn(self) -> np.ndarray:
        return self.pixels[..., 3] > 0

    def outline(self, colour: object = INK) -> None:
        here = self.drawn()
        self.put(nd.binary_dilation(here) & ~here, colour)

    def paste(self, other: "Sheet", x: float, y: float) -> None:
        x, y = int(x), int(y)
        x0, y0, x1, y1 = max(0, x), max(0, y), min(self.wide, x + other.wide), min(self.high, y + other.high)
        if x1 <= x0 or y1 <= y0:
            return
        part = other.pixels[y0 - y : y1 - y, x0 - x : x1 - x]
        here = part[..., 3] > 0
        self.pixels[y0:y1, x0:x1][here] = part[here]

    def rgba(self) -> np.ndarray:
        return np.clip(self.pixels, 0, 255).round().astype(np.uint8)


class Window(Sheet):
    """A part of a sheet, in the sheet's own places: what is drawn on it is drawn there."""

    def __init__(self, sheet: Sheet, x0: float, y0: float, x1: float, y1: float) -> None:
        left, top = sheet.xx[0, 0], sheet.yy[0, 0]
        a, b = int(np.clip(x0 - left, 0, sheet.wide - 3)), int(np.clip(y0 - top, 0, sheet.high - 3))
        c, d = int(np.clip(x1 - left, a + 3, sheet.wide)), int(np.clip(y1 - top, b + 3, sheet.high))
        self.wide, self.high = c - a, d - b
        self.pixels = sheet.pixels[b:d, a:c]
        self.yy, self.xx = sheet.yy[b:d, a:c], sheet.xx[b:d, a:c]


def noise(high: int, wide: int, size: float, seed: int, octaves: int = 1, wraps: bool = False) -> np.ndarray:
    """Smooth noise from 0 to 1; `wraps`: its left side goes on from its right."""
    dice = np.random.default_rng(seed)
    out, most, total = np.zeros((high, wide)), 1.0, 0.0
    for octave in range(octaves):
        grid = max(1.5, size / 2**octave)
        rows = int(high / grid) + 4
        if wraps:
            cols = max(2, round(wide / grid))
            cells = dice.random((rows, cols))
            cells = np.concatenate([cells[:, -2:], cells, cells[:, :3]], axis=1)
            x = np.arange(wide) * cols / wide + 2
        else:
            cells = dice.random((rows, int(wide / grid) + 4))
            x = np.arange(wide) / grid + 1
        y = np.arange(high) / grid + 1
        out += nd.map_coordinates(cells, np.meshgrid(y, x, indexing="ij"), order=1, mode="nearest", prefilter=False) * most
        total += most
        most *= 0.5
    out /= total
    return nd.gaussian_filter(out, 0.8, mode=("nearest", "wrap") if wraps else "nearest")


def chance(*values: np.ndarray) -> np.ndarray:
    """A number from 0 to 1 for each of these whole numbers (a tile's column and row)."""
    total = np.zeros(np.broadcast(*values).shape)
    for value, by in zip(values, (12.9898, 78.233, 37.719)):
        total = total + value * by
    return np.mod(np.sin(total) * 43758.5453, 1)


# ---- Shapes


def union(shapes: list[np.ndarray], soft: float) -> np.ndarray:
    """All of them as one, melted together over `soft` pixels."""
    total = sum(np.exp(np.clip(-shape / soft, -60, 60)) for shape in shapes)
    return -soft * np.log(total + 1e-30)


def capsule(xx: np.ndarray, yy: np.ndarray, x0: float, y0: float, x1: float, y1: float, r0: float, r1: float) -> np.ndarray:
    dx, dy = x1 - x0, y1 - y0
    along = np.clip(((xx - x0) * dx + (yy - y0) * dy) / (dx * dx + dy * dy + 1e-9), 0, 1)
    return np.hypot(xx - x0 - dx * along, yy - y0 - dy * along) - (r0 + (r1 - r0) * along)


def oval(xx: np.ndarray, yy: np.ndarray, x: float, y: float, rx: float, ry: float) -> np.ndarray:
    return (np.hypot((xx - x) / rx, (yy - y) / ry) - 1) * min(rx, ry)


def block(sheet: Sheet, x: float, y: float, wide: float, high: float, turn: float = 0.0, corner: float = 3.0) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """A box round (x, y), and each pixel's place along it and across it."""
    along, across = turned(sheet, x, y, turn)
    qx, qy = np.abs(along) - wide / 2 + corner, np.abs(across) - high / 2 + corner
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - corner, along, across


def turned(sheet: Sheet, x: float, y: float, turn: float) -> tuple[np.ndarray, np.ndarray]:
    dx, dy = sheet.xx - x, sheet.yy - y
    return dx * np.cos(turn) + dy * np.sin(turn), -dx * np.sin(turn) + dy * np.cos(turn)


def polygon(xx: np.ndarray, yy: np.ndarray, points: list[tuple[float, float]]) -> np.ndarray:
    inside = np.zeros(xx.shape, bool)
    for (x0, y0), (x1, y1) in zip(points, points[1:] + points[:1]):
        if y0 == y1:
            continue
        between = (yy >= min(y0, y1)) & (yy < max(y0, y1))
        inside ^= between & (xx < x0 + (yy - y0) * (x1 - x0) / (y1 - y0))
    return apart(inside)


def apart(inside: np.ndarray) -> np.ndarray:
    """How far each pixel is from the edge of `inside`, below 0 in it."""
    return np.where(inside, -nd.distance_transform_edt(inside), nd.distance_transform_edt(~inside))


def moved(mask: np.ndarray, x: int, y: int) -> np.ndarray:
    return nd.shift(mask.astype(float), (y, x), order=0) > 0.5


# ---- Shades


def rounded(shape: np.ndarray, rim: float, height: float | None = None) -> np.ndarray:
    """A height over a shape, rounded over `rim` pixels in from its edge."""
    rise = np.clip(-shape / rim, 0, 1)
    return (height or rim) * np.sqrt(np.clip(1 - (1 - rise) ** 2, 0, 1))


def lit(height: np.ndarray, soft: float) -> np.ndarray:
    gy, gx = np.gradient(nd.gaussian_filter(height, soft))
    return (-gx * LIGHT[0] - gy * LIGHT[1] + LIGHT[2]) / np.sqrt(gx * gx + gy * gy + 1)


def shades(value: np.ndarray, colours: np.ndarray, steps: tuple[float, ...], clean: int = 3) -> np.ndarray:
    at = sum((value > step).astype(int) for step in steps)
    if clean:
        at = nd.median_filter(at, clean)
    return colours[np.clip(at, 0, len(colours) - 1)]


def solid(sheet: Sheet, shape: np.ndarray, colours: np.ndarray, rim: float = 6, steps: tuple[float, ...] = (-0.05, 0.3, 0.68, 0.9), shadow: tuple[int, int] | None = None, lined: bool = True, height: float | None = None, extra: float = 0.0) -> None:
    """A solid thing lit from the upper left, its outline round it. `shadow`: how far its shade falls."""
    if min(shape.shape) < 3:
        return
    inside = shape < 0
    if shadow:
        sheet.times(moved(inside, *shadow) & ~inside, 0.6)
    sheet.put(inside, shades(lit(rounded(shape, rim, height), 0.9) + extra, colours, steps))
    if lined:
        sheet.put(nd.binary_dilation(inside) & ~inside, INK)


def wax(sheet: Sheet, shape: np.ndarray, colours: np.ndarray, rim: float, shadow: tuple[int, int] | None = None, height: float | None = None, steps: tuple[float, ...] = (-0.05, 0.28, 0.62, 0.88)) -> None:
    """Something that ran and set: no outline, a dark seam under it."""
    if min(shape.shape) < 3:
        return
    inside = shape < 0
    if shadow:
        sheet.times(moved(inside, *shadow) & ~inside, 0.6)
    light = lit(rounded(shape, rim, height), 1.1)
    sheet.put(inside, shades(light, colours, steps))
    sheet.put(inside & ~nd.binary_erosion(inside) & (light < 0.45), colours[0] * 0.62)
