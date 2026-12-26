# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The loose things that went down the hole with them: spell cards with the game's own icons, an
open book, a slipper, a teacup and two shards of ice."""

from __future__ import annotations

from pathlib import Path

import numpy as np

import redraw_2x
import sprite_rules

from .draw import OUTLINE, PALETTE, facing, in_polygon, rgb
from .sprite import Layer, Sprite

SPELLS = Path(sprite_rules.ROOT) / "content/spells"
# The cards that fall: (the spell's folder, its colour).
CARDS = [("elements/fire", "fire"), ("elements/frost", "ice"), ("elements/lightning", "arc"),
         ("elements/void", "void"), ("carriers/bolt", "spark"), ("modifiers/chain", "spark")]
CARD_SIZE = 1.05


def icon(spell: str) -> np.ndarray:
    """A spell's 2x icon as colours and cover, 0..1 (rows, columns, 4)."""
    canvas = redraw_2x.read_svg((SPELLS / spell / "icon@2x.svg").read_text(encoding="utf-8"))
    out = np.zeros((canvas.height, canvas.width, 4))
    for y, row in enumerate(canvas.pixels):
        for x, pixel in enumerate(row):
            if pixel:
                out[y, x, :3] = rgb(pixel)
                out[y, x, 3] = 1
    return out


def card(spell: str, material: str) -> Sprite:
    """A spell card: its frame, its picture's field, the spell's icon and a line of writing."""
    layer = Layer(-16, -18, 32, 36)
    u, v = layer.x / CARD_SIZE, layer.y / CARD_SIZE
    ramp = PALETTE[material]
    face = (abs(u) <= 10) & (abs(v) <= 13)
    frame = face & ((abs(u) > 8.7) | (abs(v) > 11.7))
    layer.put(face, rgb("241f38"), part=1, unlit=True)
    layer.put(face & (abs(v + 2) < 7.6) & (abs(u) < 7.6), ramp[0] * 0.8, part=1, unlit=True)
    layer.put(frame, ramp[2], part=1, unlit=True)
    layer.put(face & (abs(v - 8.6) < 1) & (abs(u) < 5), PALETTE["bone"][0], part=1, unlit=True)
    picture = icon(spell)
    side = picture.shape[0]
    row = np.floor((v + 2 + 7.5) / 15 * side).astype(int)
    column = np.floor((u + 7.5) / 15 * side).astype(int)
    within = (row >= 0) & (column >= 0) & (row < side) & (column < side)
    row, column = np.clip(row, 0, side - 1), np.clip(column, 0, side - 1)
    drawn = within & (picture[row, column, 3] > 0.5) & face
    layer.put(drawn, picture[row, column, :3], part=1, unlit=True)
    return layer.finish((0, 0), 1)


def book() -> Sprite:
    """An open book, its pages up."""
    layer = Layer(-34, -24, 68, 48)
    y = layer.y
    for side in (-1, 1):
        x = layer.x * side
        cover = in_polygon(x, y, [(0, -13), (27, -17), (28, 13), (0, 17)])
        normal = facing(side * x * 0 + side * 0.3, y * 0 + 0.1, 0.8)
        layer.put(cover, PALETTE["fire"][0] * 1.15, normal, part=1)
        page = in_polygon(x, y, [(0, -12), (12, -17), (25, -15), (25, 9), (12, 8), (0, 14)])
        writing = (np.sin((y + 0.16 * x) * 1.9) > 0.55) & (x > 4) & (x < 21)
        colour = np.where(writing[..., None], PALETTE["bone"][0], PALETTE["bone"][2])
        layer.put(page, colour, facing(side * (x - 12) / 26, y * 0 - 0.1, 0.8), part=2)
    return layer.finish((0, 0))


def slipper() -> Sprite:
    """One of the wizard's slippers, red wherever they are drawn, its toe curled up."""
    layer = Layer(-32, -26, 64, 48)
    x, y = layer.x, layer.y
    shoe = in_polygon(x, y, [
        (-25, 3), (-24, 11), (14, 12), (24, 6), (27, -3), (24, -12), (18, -13), (20, -6), (16, -1), (4, -3),
        (-6, -9), (-24, -8)])
    layer.put(shoe, PALETTE["fire"][1], facing(x / 40, (y - 2) / 11, 0.6), part=1)
    layer.put(shoe & (y > 8), PALETTE["wood"][1], facing(x * 0, x * 0 + 0.6, x * 0 + 0.6), part=2)
    lining = ((x + 15) / 9) ** 2 + ((y + 7) / 3.6) ** 2 < 1
    layer.put(lining, PALETTE["bone"][1], facing(x * 0, x * 0 - 0.4, x * 0 + 0.8), part=3)
    layer.put(((x + 15) / 6.5) ** 2 + ((y + 6.5) / 2) ** 2 < 1, OUTLINE, part=3, unlit=True)
    pompom = np.hypot(x - 19, y + 15) < 4.2
    layer.put(pompom, PALETTE["spark"][1], facing((x - 19) / 5, (y + 15) / 5, 0.6), part=4)
    return layer.finish((0, 0))


def cup() -> Sprite:
    """A teacup."""
    layer = Layer(-20, -18, 40, 36)
    x, y = layer.x, layer.y
    ring = np.hypot((x - 12) / 6.5, y / 6)
    layer.put((ring < 1) & (ring > 0.55), PALETTE["bone"][1], facing((x - 12) / 7, y / 7, x * 0 + 0.6), part=1)
    bowl = in_polygon(x, y, [(-12, -9), (11, -9), (8, 6), (3, 11), (-4, 11), (-9, 6)])
    layer.put(bowl, PALETTE["bone"][2], facing(x / 13, y / 20, 0.6), part=2)
    layer.put(bowl & (abs(y + 3) < 1.6), PALETTE["mana"][1], facing(x / 13, y * 0, 0.6), part=2)
    layer.put((x / 11.6) ** 2 + ((y + 9) / 2.8) ** 2 < 1, PALETTE["wood"][0], part=3, unlit=True)
    return layer.finish((0, 0))


def shard(length: float, width: float) -> Sprite:
    """A shard of ice, longer ahead of its middle than behind."""
    layer = Layer(-14, -8, 28, 16)
    u, v = layer.x, layer.y
    splinter = np.where(u > 0, u / length, -u / (length * 0.6)) + abs(v) / width <= 1
    ice = PALETTE["ice"]
    layer.put(splinter & (v <= 0), ice[2], part=1, unlit=True)
    layer.put(splinter & (v > 0), ice[1], part=1, unlit=True)
    layer.put(splinter & (v > width * 0.4), ice[0] * 1.3, part=1, unlit=True)
    return layer.finish((0, 0), 1)


def sprites() -> dict[str, Sprite]:
    """Every loose thing."""
    out = {f"card_{k}": card(spell, material) for k, (spell, material) in enumerate(CARDS)}
    out["book"] = book()
    out["slipper"] = slipper()
    out["cup"] = cup()
    for k, (length, width) in enumerate([(11, 3.6), (7.5, 2.6)]):
        out[f"shard_{k}"] = shard(length, width)
    return out
