# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The four living staffs, pointing up and without a face, and the parts of a face (eye, pupil, lid,
brow) the menu puts on them and on the wizard. The staffs are the game's four heads drawn large."""

from __future__ import annotations

import math
from typing import NamedTuple

import numpy as np

from .draw import OUTLINE, PALETTE, PLAYERS, facing, layered_noise, segment, value_noise
from .sprite import Layer, Sprite

UP = -math.pi / 2


class Staff(NamedTuple):
    """One of the four: its head's shape, its player's ramp (0..3), how large it is drawn (layout
    units a world unit) and the style of its eyes."""

    head: str
    ramp: int
    size: float
    eyes: str


STAFFS = {
    "far": Staff("curl", 0, 3.7, "round"),
    "back": Staff("star", 3, 4.1, "narrow"),
    "mid": Staff("moon", 2, 5.6, "heavy"),
    "near": Staff("crystal", 1, 8.2, "wide"),
}

# Where each shaft ends at the head's side, in world units from the grip.
_SHAFT_END = {"curl": 10.4, "crystal": 8, "moon": 9, "star": 13}
# Where each shaft's knots stand: (along it, which side).
_KNOTS = {"star": [(9.6, 1), (3.6, -1)], "crystal": [(4, 1)], "moon": [(5.5, -1)], "curl": [(-6, 1)]}
# The gold wraps of each shaft, from and to along it.
_WRAPS = {
    "curl": [(-2.5, 1.5), (5, 6)],
    "crystal": [(-13, -11.2), (-1.5, 1.2)],
    "moon": [(-3.4, -1.2), (7.6, 9)],
    "star": [(-1.6, 0.8), (-13, -11.6)],
}
_BUTT = -13


def _bend(head: str, u: np.ndarray) -> np.ndarray:
    """How far each shaft strays from straight, along its length."""
    if head == "curl":
        return -0.7 * np.sin(np.pi * np.clip(u / 10, 0, 1))
    if head == "crystal":
        return 0.25 * np.sin(u * 0.5)
    if head == "moon":
        return -0.9 * np.clip((-u - 0.5) / 1.5, 0, 1)
    return 0.6 * np.sin((u + 10) * 0.42) - 0.25


class _Frame:
    """The staff's own places over a layer: u along the shaft toward the head, v across it."""

    def __init__(self, layer: Layer, angle: float, size: float) -> None:
        self.layer = layer
        self.size = size
        self.along = (math.cos(angle), math.sin(angle))
        self.across = (self.along[1], -self.along[0])
        rx, ry = layer.x / size, layer.y / size
        self.u = rx * self.along[0] + ry * self.along[1]
        self.v = rx * self.across[0] + ry * self.across[1]

    def facing(self, nu: np.ndarray, nv: np.ndarray, nz: np.ndarray | float) -> np.ndarray:
        """A surface direction given along and across the staff, as one of the picture."""
        x = nu * self.along[0] + nv * self.across[0]
        y = nu * self.along[1] + nv * self.across[1]
        return facing(x, y, nz)


def staff(which: Staff) -> Layer:
    """A staff, its grip at the layer's middle, pointing up."""
    reach = 24 * which.size
    layer = Layer(-reach, -reach, 2 * reach, 2 * reach)
    frame = _Frame(layer, UP, which.size)
    _shaft(frame, which)
    _HEADS[which.head](frame, PLAYERS[which.ramp])
    return layer


def _shaft(frame: _Frame, which: Staff) -> None:
    layer, u = frame.layer, frame.u
    off = frame.v - _bend(which.head, u)
    half = 1.42 + 0.14 * np.sin(u * 1.7) + 0.12 * value_noise(u * 1.3, u * 0, 3) - 0.03 * np.clip(-u, 0, 9)
    for at, side in _KNOTS[which.head]:
        half = half + np.where(off * side > 0, 0.8 * np.clip(1 - abs(u - at) / 1.2, 0, 1), 0)
    wood = (u >= _BUTT) & (u <= _SHAFT_END[which.head]) & (abs(off) <= half)
    round_across = np.clip(off / half, -1, 1)
    grain = layered_noise(u * 0.55 + 7, round_across * 2.2 + u * 0.03, 5 + which.ramp + 1, 3)
    streak = np.where(grain > 0.6, 1.35, np.where(grain < 0.4, 0.62, 1.0))
    colour = PALETTE["wood"][1] * 1.12 * streak[..., None]
    layer.put(wood, colour, frame.facing(0 * u, round_across * 1.35, 0.6), part=1)
    for start, end in _WRAPS[which.head]:
        band = (u >= start) & (u <= end) & (abs(off) <= half + 0.22)
        wrap = 0.5 + 0.5 * np.sin((u * 3.2 + round_across * 1.2) * 2)
        gold = PALETTE["spark"][1] * (0.78 + 0.3 * (wrap > 0.35))[..., None]
        layer.put(band, gold, frame.facing(0 * u, round_across * 1.3, 0.6), part=2)


def _curl(frame: _Frame, ramp: list[np.ndarray]) -> None:
    """A wooden spiral round a gem."""
    layer, u, v = frame.layer, frame.u, frame.v
    du, dv = u - 10.0, v - 4.4
    out = np.hypot(du, dv)
    turn = (np.arctan2(du, -dv)) % (2 * np.pi)  # 0 at the shaft's end, going on along it
    best = np.full(u.shape, 9.0)  # how far across the spiral's nearest round, -1..1 inside it
    best_round = np.zeros(u.shape)
    turns = 1.75
    for k in range(3):
        along = (turn / (2 * np.pi) + k) / turns
        radius, half_width = 4.4 - 1.8 * along, 1.15 - 0.45 * along
        across = (out - radius) / half_width
        nearer = (along <= 1) & (abs(across) < abs(best))
        best = np.where(nearer, across, best)
        best_round = np.where(nearer, k, best_round)
    spiral = abs(best) <= 1
    inverse = np.where(out > 0, 1 / np.maximum(out, 0.01), 0)
    grain = layered_noise(turn * 3, best * 1.6, 8, 3)
    colour = PALETTE["wood"][1] * 1.12 * np.where(grain > 0.6, 1.3, np.where(grain < 0.4, 0.65, 1))[..., None]
    normal = frame.facing(du * inverse * best * 1.3, dv * inverse * best * 1.3, 0.6)
    layer.put(spiral & (out <= 5.7), colour, normal)
    layer.part[spiral] = np.where(best_round[spiral] == 0, 4, 3)
    gem = out <= 1.95
    bulge = np.sqrt(np.clip(1 - (out / 2) ** 2, 0, 1))
    toward_light = du * frame.along[0] + dv * frame.across[0] + du * frame.along[1] + dv * frame.across[1]
    colour = ramp[2] * (0.75 + 0.35 * (toward_light < 0.2))[..., None]
    layer.put(gem, colour, frame.facing(du / 2, dv / 2, bulge + 0.2), part=5)


def _crystal(frame: _Frame, ramp: list[np.ndarray]) -> None:
    """A pointed crystal held in three wooden claws."""
    layer, u, v = frame.layer, frame.u, frame.v
    wood = PALETTE["wood"][1]
    um = u - 12.3
    reach = np.where(um >= 0, um / 5.6, -um / 3.8)
    wide = abs(v) / 3.9
    crystal = wide + reach <= 1
    flare = 1.1 + np.clip((u - 6.6) / 3, 0, 1) * 2.0
    collar = (u >= 6.6) & (u <= 9.8) & (abs(v) <= flare)
    layer.put(collar, wood * 1.1, frame.facing(0 * u, v / flare * 1.3, 0.6), part=1)
    nu = np.where(um >= 0, 0.6, -0.5)
    nv = np.where(wide < 0.28, 0, np.sign(v) * 1.25)
    lit_side = (v * frame.across[0] + 0 * v < 0)[..., None]
    colour = np.where((wide < 0.28)[..., None], ramp[1] * 1.35, np.where(lit_side, ramp[1] * 1.1, ramp[1] * 0.85))
    ridge = (abs(wide - 0.28) < 0.05) | (abs(um) < 0.18)
    colour = np.where(ridge[..., None], ramp[2] * 1.1, colour)
    layer.put(crystal, colour, frame.facing(nu, nv, 1.3), part=5)
    for side in (-1, 1):
        claw, _ = segment(u, v, (8.4, side * 2.0), (8.4 + 2.4, side * 3.0))
        normal = frame.facing(0 * u, np.full(u.shape, side * 0.6), 0.8)
        layer.put(claw < 0.62, wood * 1.2, normal, part=6)


def _moon(frame: _Frame, ramp: list[np.ndarray]) -> None:
    """A crescent with its horns away from the shaft, cratered."""
    layer, u = frame.layer, frame.u
    du, dv = u - 13.5, frame.v
    out = np.hypot(du, dv)
    crescent = (out <= 4.7) & (np.hypot(du - 2.7, dv) > 3.55)
    bulge = np.sqrt(np.clip(1 - (out / 4.7) ** 2, 0, 1))
    colour = np.repeat((ramp[1] * 1.2)[None, None], u.shape[0], 0).repeat(u.shape[1], 1)
    colour[np.hypot(du - 2.7, dv) < 4.15] = ramp[2]
    for cu, cv, radius in ((-1.9, 2.3, 0.95), (-3.1, -0.6, 0.8), (-1.2, -2.8, 0.75), (-2.6, 1, 0.4)):
        crater = np.hypot(du - cu, dv - cv)
        colour[crater < radius] = ramp[0] * 1.3
        colour[(crater >= radius) & (crater < radius + 0.22)] = ramp[2]
    layer.put(crescent, colour, frame.facing(du / 4.7 * 0.8, dv / 4.7 * 0.8, bulge + 0.35), part=5)


def _star(frame: _Frame, ramp: list[np.ndarray]) -> None:
    """An upright four-point star with a gold spark at its heart, however the staff points."""
    layer, size = frame.layer, frame.size
    cx, cy = frame.along[0] * 15.4 * size, frame.along[1] * 15.4 * size
    dx, dy = (layer.x - cx) / size, (layer.y - cy) / size
    ax, ay = abs(dx) / 6.0, abs(dy) / 5.6
    points = ax**0.6 + ay**0.6 <= 1
    sx, sy = np.sign(dx), np.sign(dy)
    lit_facet = np.where(ax >= ay, sy < 0, sx < 0)
    colour = np.where(lit_facet[..., None], ramp[2] * 1.02, ramp[1] * 0.95)
    layer.put(points, colour, facing(sx * 0.5, sy * 0.5, 1.0), part=5)
    out = np.hypot(dx, dy)
    bulge = np.sqrt(np.clip(1 - (out / 1.5) ** 2, 0, 1))
    layer.put(out <= 1.5, PALETTE["spark"][1], facing(dx / 1.5, dy / 1.5, bulge + 0.3), part=6)


_HEADS = {"curl": _curl, "crystal": _crystal, "moon": _moon, "star": _star}


def face_parts(tag: str, size: float, style: str, skin: list[np.ndarray]) -> dict[str, Sprite]:
    """The eye, pupil, lid and brow of a face of `size` (as a staff's), its lid and brow in `skin`."""
    size = size * 0.84
    reach = 6 * size
    half_width, half_height = (2.75, 3.8) if style == "wide" else (2.45, 3.35)
    heavy_outline = 2 if size > 2.5 else 1
    bone = PALETTE["bone"]

    def blank() -> tuple[Layer, np.ndarray, np.ndarray]:
        layer = Layer(-reach, -reach, 2 * reach, 2 * reach)
        return layer, layer.x / size, layer.y / size

    layer, x, y = blank()
    ball = (x / half_width) ** 2 + (y / half_height) ** 2 <= 1
    layer.put(ball, bone[2], part=1, unlit=True)
    layer.put(ball & (x * 0.7 + y * 0.5 > 1.55), bone[1], part=1, unlit=True)
    eye = layer.finish((0, 0), heavy_outline)

    pupil_radius = 1.3 if style != "wide" else 0.95
    layer, x, y = blank()
    layer.put(np.hypot(x, y * 0.88) <= pupil_radius, OUTLINE, part=1, unlit=True)
    layer.put(np.hypot(x + 0.42, y + 0.5) <= 0.42, bone[2], part=1, unlit=True)
    pupil = layer.finish((0, 0), 0)

    layer, x, y = blank()
    ball = (x / half_width) ** 2 + (y / half_height) ** 2 <= 1
    normal = facing(x / half_width * 0.8, y / half_height * 0.8, 0.6)
    layer.put(ball, skin[1], normal, part=1)
    layer.put(ball & (y > half_height * 0.8), OUTLINE, part=2, unlit=True)
    lid = layer.finish((0, -half_height * size), 0)  # hangs from the eye's top

    layer, x, y = blank()
    arch = (abs(y + 0.08 * x * x) < 0.62 - 0.05 * abs(x)) & (abs(x) < 2.3)
    layer.put(arch, skin[1] * 1.15, facing(x * 0, y, 0.6), part=1)
    brow = layer.finish((0, 0), heavy_outline)
    return {f"eye_{tag}": eye, f"pupil_{tag}": pupil, f"lid_{tag}": lid, f"brow_{tag}": brow}


def sprites() -> dict[str, Sprite]:
    """Each staff and its face's parts."""
    out: dict[str, Sprite] = {}
    for tag, which in STAFFS.items():
        layer = staff(which)
        out[f"staff_{tag}"] = layer.finish((0, 0), 2 if which.size > 3 else 1)
        out.update(face_parts(tag, which.size, which.eyes, PALETTE["wood"]))
    return out


def face_sizes() -> dict[str, float]:
    """Each staff's face size, which parts.json tells the menu."""
    return {tag: which.size * 2 for tag, which in STAFFS.items()}
