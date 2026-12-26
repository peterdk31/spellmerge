# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The wizard who has just let go (the man of the castle and the ending: a robe and hat the colour of night
with gold stitches, a pale beard; docs/milestones/wizards-castle.md, picture 05) as a body, a hat, an arm and a face, and the
hole in the floor the wizard looks down: the room behind, and the floor's torn edge."""

from __future__ import annotations

import math
from typing import Sequence

import numpy as np

from .draw import OUTLINE, PALETTE, Point, banded, facing, hash2, in_polygon, rgb, segment, value_noise
from .sprite import Layer, Sprite
from .staffs import face_parts

# The picture's shader deepens every colour (squares it) and the hole's light is warm, which would leave Night, the castle's
# cloth, a black grey: his is drawn at its root, its violet raised by what that light takes.
CLOTH = [np.sqrt(shade * np.array([1.3, 1.1, 1.55])) for shade in PALETTE["night"]]
GOLD = PALETTE["spark"]
FACE_SIZE = 2.35
HOLE_RADIUS = 66
# The body below the hole's edge stays behind it; the beard and the hand hang over.
EDGE_HIDES = 63.5
_BEARD_PART = 7


def _tube(layer: Layer, points: Sequence[Point], widths: Sequence[float], colour: np.ndarray, part: int) -> None:
    """A sleeve: a round tube through `points`, its cloth folded."""
    for i in range(len(points) - 1):
        (x0, y0), (x1, y1) = points[i], points[i + 1]
        out, along = segment(layer.x, layer.y, points[i], points[i + 1])
        width = widths[i] + (widths[i + 1] - widths[i]) * along
        dx, dy = x1 - x0, y1 - y0
        nx = (layer.x - x0 - dx * along) / width
        ny = (layer.y - y0 - dy * along) / width
        fold = 0.45 * np.sin((along * np.hypot(dx, dy)) * 0.55 + nx * 2)
        length = np.hypot(dx, dy)
        shaded = colour * np.where(fold > 0.28, 0.82, 1)[..., None]
        normal = facing(nx + fold * dx / length, ny + fold * dy / length, 0.65)
        layer.put(out < width, shaded, normal, part=part)


def _hand(layer: Layer, wrist: Point, angle: float, size: float, spread: float, part: int,
          thumb: int = 1, fingers: Sequence[float] = (8, 9.5, 9, 7)) -> None:
    """An open hand pointing along `angle`: four fingers of two joints, a thumb and the palm, their
    parts numbered from `part`."""
    skin = PALETTE["skin"][2]
    px, py = layer.x - wrist[0], layer.y - wrist[1]
    cs, sn = math.cos(angle), math.sin(angle)
    u = (px * cs + py * sn) / size
    v = (-px * sn + py * cs) / size
    for k, length in enumerate(fingers):
        bend = (k - 1.5) * spread
        base = (3.4, (k - 1.5) * 2.35)
        tip = (base[0] + length * math.cos(bend), base[1] + length * math.sin(bend))
        joint = (base[0] + length * 0.5 * math.cos(bend * 0.6), base[1] + length * 0.5 * math.sin(bend * 0.6))
        for start, end in ((base, joint), (joint, tip)):
            out, along = segment(u, v, start, end)
            across = (v - start[1] - (end[1] - start[1]) * along) / 1.5
            layer.put(out < 1.42, skin, facing(-sn * across, cs * across, 0.75), part=part + k)
    out, _ = segment(u, v, (0, 3.2 * thumb), (4.6, 8.2 * thumb))
    layer.put(out < 1.6, skin, facing(u * 0, (v - 5 * thumb) / 4, 0.7), part=part + 5)
    palm = (u / 5) ** 2 + (v / 4.9) ** 2
    layer.put(palm < 1, skin, facing((u * cs - v * sn) / 6, (u * sn + v * cs) / 6, 0.7), part=part + 4)
    layer.part[(layer.part >= part) & (layer.part < part + 6) & (palm < 1.02)] = part + 4


def body() -> Sprite:
    """Shoulders, head and beard, a hand to the mouth: oops."""
    layer = Layer(-84, -90, 170, 190)
    x, y = layer.x, layer.y
    robe = in_polygon(x, y, [(-56, 86), (-51, 50), (-43, 33), (-24, 22), (18, 22), (38, 32), (48, 50), (52, 86)])
    folds = np.sin(x * 0.42 + np.sin(y * 0.05) * 2)
    colour = CLOTH[1] * np.where(folds > 0.55, 0.8, np.where(folds < -0.6, 1.12, 1))[..., None]
    layer.put(robe, colour, facing(x / 52 + folds * 0.4, (y - 60) / 70, 0.65), part=1)
    _tube(layer, [(-42, 40), (-56, 62), (-36, 44)], [12, 12, 9], CLOTH[1], 2)
    layer.mask &= np.hypot(x, y) < EDGE_HIDES
    _head(layer)
    _beard(layer)
    _mouth_and_nose(layer)
    _tube(layer, [(-52, 60), (-45, 44), (-34, 33)], [11.5, 11, 11.5], CLOTH[1], 14)
    cuff = np.hypot((x + 31) / 6, (y - 30.5) / 6) < 1
    layer.put(cuff, GOLD[1], facing((x + 31) / 8, (y - 30) / 8, 0.7), part=15)
    layer.mask &= (np.hypot(x, y) < EDGE_HIDES) | (layer.part == _BEARD_PART)
    _hand(layer, (-25.5, 25.5), -0.62, 1.08, 0.12, 16, thumb=-1, fingers=(9, 10, 9.5, 8))
    return layer.finish((0, 0))


def _head(layer: Layer) -> None:
    """The hair, the head and the cheeks."""
    x, y = layer.x, layer.y
    locks = [((-23, -8), (-33, 20), 6), ((17, -8), (27, 18), 6), ((-22, 2), (-29, 27), 4), ((17, 2), (24, 26), 4)]
    for start, end, width in locks:
        out, along = segment(x, y, start, end)
        normal = facing((x - start[0]) / 10, (y - start[1]) / 40, 0.7)
        layer.put(out < width * (1 - along * 0.45), PALETTE["bone"][1], normal, part=3)
    normal = facing((x + 3) / 22, (y - 1) / 24, 0.7)
    layer.put(((x + 3) / 20.5) ** 2 + ((y - 1) / 21) ** 2 < 1, PALETTE["skin"][2], normal, part=5)
    for cheek_x in (-14, 8):
        cheek = ((x - cheek_x) / 5.4) ** 2 + ((y - 9) / 3.4) ** 2 < 1
        layer.put(cheek, PALETTE["skin"][1] * np.array([1.05, 0.85, 0.85]), normal, part=5)


def _beard(layer: Layer) -> None:
    """Long, hanging over the hole's edge."""
    x, y = layer.x, layer.y
    bone = PALETTE["bone"]
    beard = in_polygon(x, y, [
        (-24, 4), (-19, 11), (-10, 14), (4, 14), (13, 11), (18, 4), (20, 20), (17, 38), (20, 52), (12, 60), (13, 76),
        (3, 70), (-3, 88), (-10, 70), (-18, 75), (-17, 58), (-25, 50), (-21, 36), (-26, 20)])
    strands = np.sin(x * 0.72 + np.sin(y * 0.09 + x * 0.05) * 1.8)
    colour = np.where((strands > 0.62)[..., None], bone[0],
                      np.where((strands < -0.55)[..., None], bone[2], bone[1] * 1.03))
    layer.put(beard, colour, facing(x / 26 + strands * 0.35, y * 0 + 0.12, 0.75), part=_BEARD_PART)


def _mouth_and_nose(layer: Layer) -> None:
    """The open mouth, the moustache over it and the nose."""
    x, y = layer.x, layer.y
    layer.put(((x + 3) / 5.6) ** 2 + ((y - 21.5) / 6.4) ** 2 < 1, OUTLINE, part=9, unlit=True)
    layer.put(((x + 3) / 3.6) ** 2 + ((y - 25) / 2.6) ** 2 < 1, rgb("8f2d2a"), part=9, unlit=True)
    for side in (-1, 1):
        u = (x + 3) * side
        curve = 13.5 + 0.03 * (u - 4) ** 2 - 1.2 * np.sin(u * 0.35)
        wing = (u > -1) & (u < 17) & (abs(y - curve) < 4.3 * (1 - np.clip(u / 17, 0, 1) ** 2))
        layer.put(wing, PALETTE["bone"][2], facing(side * u * 0, (y - 14) / 5, 0.7), part=10)
    nose = ((x + 3) / 6.2) ** 2 + ((y - 7.5) / 5.6) ** 2 < 1
    colour = PALETTE["skin"][1] * np.array([1.12, 0.92, 0.92])
    layer.put(nose, colour, facing((x + 3) / 6.5, (y - 7.5) / 6, 0.55), part=12)


def hat() -> Sprite:
    """The pointed hat, about its brim's middle."""
    layer = Layer(-60, -90, 120, 100)
    tilt = -0.09
    x = layer.x * math.cos(tilt) + layer.y * math.sin(tilt)
    y = -layer.x * math.sin(tilt) + layer.y * math.cos(tilt)
    cone = in_polygon(x, y, [
        (-21, 1), (-17, -17), (-11, -33), (-2, -47), (9, -58), (23, -63), (33, -55), (21, -52), (15, -42), (15, -28),
        (18, -13), (20, 1)])
    crease = np.sin(y * 0.32 + x * 0.12)
    colour = CLOTH[1] * np.where(crease > 0.8, 0.8, 1)[..., None]
    layer.put(cone, colour, facing(x / 20 + 0.1 * crease, crease * 0.35 - 0.05, 0.6), part=2)
    band = cone & (y > -13) & (y < -4)
    layer.put(band, GOLD[1], facing(x / 20, x * 0, 0.6), part=3)
    buckle = (abs(x - 2) < 5.2) & (abs(y + 8.5) < 5.4) & ~((abs(x - 2) < 2.6) & (abs(y + 8.5) < 2.8))
    layer.put(buckle, PALETTE["fire"][1], facing((x - 2) / 9, (y + 8) / 9, 0.7), part=4)
    brim = (x / 40) ** 2 + ((y - 2 - 0.0045 * x * x) / 7.2) ** 2 < 1
    layer.put(brim, CLOTH[1], facing(x / 60, (y - 1) / 9 - 0.1, 0.65), part=5)
    layer.put(brim & (y - 0.0045 * x * x > 5.2), CLOTH[0] * 0.8, facing(x / 60, 0.8, 0.5), part=5)
    seam = y - 2 - 0.0045 * x * x
    layer.put(brim & (abs(seam - 1.6) < 0.7) & (abs(x) < 36) & (x % 5.0 < 3.0), GOLD[1], facing(x / 60, x * 0 + 0.1, 0.8), part=5)
    patch = (abs(x + 7 - 0.12 * y) < 4.2) & (abs(y + 23) < 4.0)
    layer.put(patch, PALETTE["fire"][1], facing(x / 30, x * 0, 0.7), part=6)
    return layer.finish((0, 0))


def arm() -> Sprite:
    """The arm reaching down the hole, its hand open: let go."""
    layer = Layer(-40, -20, 100, 130)
    _tube(layer, [(-8, -6), (12, 12), (19, 37)], [13, 12, 14], CLOTH[1], 1)
    out, _ = segment(layer.x, layer.y, (6.5, 39), (32, 34))
    layer.put(out < 3.6, GOLD[1], facing(layer.x * 0, (layer.y - 37) / 6, 0.7), part=3)
    _hand(layer, (21, 50), 1.42, 1.75, 0.33, 4, thumb=1, fingers=(9, 10.5, 10, 8))
    return layer.finish((0, 0))


def brow() -> Sprite:
    """The wizard's bushy brow, in place of the plain one of the face's parts."""
    layer = Layer(-14, -10, 28, 20)
    x, y = layer.x, layer.y
    tuft = (abs(y + 0.05 * x**2 - 1.5) < 3.0 - 0.018 * x**2) & (abs(x) < 9)
    bone = PALETTE["bone"]
    colour = np.where((np.sin(x * 1.6) > 0.4)[..., None], bone[1], bone[2])
    layer.put(tuft, colour, facing(x * 0, y / 4, 0.7), part=1)
    return layer.finish((0, 0))


def _torn_edge(layer: Layer) -> tuple[np.ndarray, np.ndarray]:
    """Each point's distance from the hole's middle, and the ragged radius of the hole that way."""
    angle = np.arctan2(layer.y, layer.x)
    rag = (HOLE_RADIUS + 2.6 * np.sin(angle * 7 + 1) + 2 * np.sin(angle * 13)
           + 4 * (value_noise(angle * 7 + 30, angle * 0, 4) - 0.5))
    return np.hypot(layer.x, layer.y), rag


def room() -> Sprite:
    """The lit room seen through the hole: rafters, a hanging lamp and the end of a bookcase."""
    layer = Layer(-90, -90, 180, 180)
    out, rag = _torn_edge(layer)
    x, y = layer.x / HOLE_RADIUS, layer.y / HOLE_RADIUS
    brightness = np.clip(1.08 - 0.62 * np.hypot(x - 0.35, y + 0.35), 0, 1)
    b = banded(brightness, 7, 0.7)[..., None]
    colour = rgb("a8522c") * (1 - b) + rgb("ffeeb2") * b * 1.04
    for rafter in (-1.02, -0.5, 0.06, 0.6, 1.12):
        off = abs(x * 0.96 - 0.28 * y - rafter)
        colour = np.where((off < 0.055)[..., None], rgb("9a4e2b") * (0.62 + 0.5 * b), colour)
        colour = np.where(((off >= 0.055) & (off < 0.068))[..., None], rgb("ffe9a8") * 0.98, colour)
    beam = abs(y + 0.42 - 0.2 * x)
    colour = np.where((beam < 0.075)[..., None], rgb("7d3f25") * (0.7 + 0.55 * b), colour)
    lamp = np.hypot(x - 0.52, y + 0.5)
    colour = np.where((lamp < 0.17)[..., None], rgb("fffbe0"), colour)
    colour = np.where((abs(lamp - 0.185) < 0.02)[..., None], rgb("7a4a35"), colour)
    bookcase = (x < -0.55) & (y > -0.45)
    shelf = ((y + 0.45) % 0.34) < 0.05
    book = np.floor((x + 1.2) / 0.075)
    covers = np.array([PALETTE["fire"][1], PALETTE["leaf"][1], PALETTE["void"][1], PALETTE["bone"][0],
                       PALETTE["water"][1]])
    pick = (hash2(book, np.floor((y + 0.45) / 0.34), 2) * 5).astype(int) % 5
    shelves = np.where(shelf[..., None], PALETTE["wood"][1], covers[pick] * (0.75 + 0.4 * b))
    colour = np.where(bookcase[..., None], shelves, colour)
    layer.put(out < rag, colour, part=1, unlit=True)
    return layer.finish((0, 0), 0)


def rim() -> Sprite:
    """The torn floor round the hole: broken planks and the carpet's frayed edge."""
    layer = Layer(-92, -92, 184, 184)
    x, y = layer.x, layer.y
    out, rag = _torn_edge(layer)
    angle = np.arctan2(y, x)
    across_planks = (x * 0.96 - y * 0.28) / 11
    plank = np.floor(across_planks)
    edge = (out >= rag - 3) & (out < rag + 8 + 3 * hash2(plank, plank * 0, 5))
    shade = hash2(plank, plank * 0, 3)
    normal = facing(-x / out * 0.5, -y / out * 0.5, 0.8)
    layer.put(edge, PALETTE["wood"][2] * (0.75 + 0.45 * shade)[..., None], normal, part=1)
    layer.put(edge & (across_planks % 1 < 0.08), OUTLINE, part=1, unlit=True)
    carpet = (out >= rag - 6.5 + 2 * np.sin(angle * 31)) & (out < rag - 1)
    layer.put(carpet, PALETTE["fire"][0] * 1.15, facing(-x / out * 0.3, -y / out * 0.3, 0.8), part=3)
    stripe = carpet & (np.sin(angle * 62) > 0.2) & (out < rag - 3.4)
    layer.put(stripe, PALETTE["spark"][1], facing(x * 0, x * 0, x * 0 + 1), part=3)
    return layer.finish((0, 0), 1)


def sprites() -> dict[str, Sprite]:
    """The wizard's parts and the hole's."""
    out = {"wizard": body(), "hat": hat(), "arm": arm()}
    out.update(face_parts("wizard", FACE_SIZE, "wide", PALETTE["skin"]))
    out["brow_wizard"] = brow()  # keeps the plain brow's place in the atlas' order
    out["room"] = room()
    out["rim"] = rim()
    return out
