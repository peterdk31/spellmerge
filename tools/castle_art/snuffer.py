# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snuffer, the castle's mini boss (docs/BOSS-DESIGN.md, "the Dead Lantern", which the owner picked): a street lamp
that puts lights out. An iron post, a brass hood of six beaten plates, and under it, where the light was, the dark."""
from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

from .kit import BRASS, INK, IRON, Sheet, capsule, lit, noise, ramp, rounded, shades, solid, turned, union, wax

SIZE = (400, 392)
NIGHT = ramp("#0b0913", "#14101f", "#1f1730", "#3a2450", "#6a3a78")
PINK = ramp("#5a1c5c", "#9a3a92", "#d873c4", "#f3b2e2", "#fff0fa")
CLOTH = ramp("#24122f", "#3d1f4d", "#5e3170", "#834893", "#ab6cb4")
TALLOW = ramp("#4a3036", "#84604f", "#b8926c", "#dcc096", "#f7e6bd")
PATINA = ramp("#2a1f1a", "#4f3a22", "#7d5c2c", "#ab8038", "#d9b45c")
Point = tuple[float, float]
# How large its head is drawn on its post.
HEAD = 0.86


def _local(sheet: Sheet, at: Point, turn: float) -> tuple[np.ndarray, np.ndarray]:
    """Each pixel's place on the head: x to its right, y down, in its own measure."""
    u, v = turned(sheet, *at, turn)
    return u / HEAD, v / HEAD


@dataclass
class Pose:
    line: list[Point]
    """The post, foot first."""
    head: float = 0.0
    """How the head is turned (radians)."""
    hood: Point = (0.0, 0.0)
    """Where the hood's rim has its middle, about the head's."""
    tip: float = 0.0
    """How the hood is turned, past the head."""
    wide: float = 60.0
    high: float = 104.0
    crook: float = 0.0
    """How far the hood's peak is bent over."""
    look: Point = (0.2, 0.3)
    lids: tuple[float, float] = (0.3, 0.1)
    """How far its eyes are shut (0 to 1), and how much further at the nose (below 0: at the temples, which looks tired)."""
    hinge: bool = False
    bell: tuple[float, float, float] | None = None
    """Where its hood is and how it lies when it is off its head, set down over a candle."""
    size: Point = SIZE
    dents: list[tuple[float, float]] = field(default_factory=lambda: [(0.35, 0.42)])


def curve(points: list[Point], steps: int = 14) -> np.ndarray:
    p = np.array([points[0], *points, points[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3))
    return np.array([*out, p[-1]])


def _along(sheet: Sheet, line: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Each pixel's distance along a bent line, and across it."""
    best = np.full(sheet.xx.shape, 1e9)
    along, across, gone = np.zeros_like(best), np.zeros_like(best), 0.0
    for a, b in zip(line, line[1:]):
        d = b - a
        long = float(np.hypot(*d)) or 1e-9
        u = np.clip(((sheet.xx - a[0]) * d[0] + (sheet.yy - a[1]) * d[1]) / long, 0, long)
        side = ((sheet.xx - a[0]) * d[1] - (sheet.yy - a[1]) * d[0]) / long
        off = np.hypot(sheet.xx - a[0] - d[0] * u / long, sheet.yy - a[1] - d[1] * u / long)
        near = off < best
        best = np.where(near, off, best)
        along, across = np.where(near, gone + u, along), np.where(near, side, across)
        gone += long
    return along, np.where(across < 0, -best, best)


def post(sheet: Sheet, line: np.ndarray) -> None:
    along, across = _along(sheet, line)
    long = float(np.hypot(*np.diff(line, axis=0).T).sum())
    thick = 9.6 - 2.6 * along / long
    shape = np.abs(across) - thick
    solid(sheet, shape, IRON, rim=9, steps=(0.12, 0.42, 0.72, 0.93))
    # Two flutes run up it, as on a lamp post: a dark line and its light edge.
    for at in (-0.28, 0.42):
        flute = np.abs(across / thick - at) < 0.09
        sheet.put(flute & (shape < -1) & (along > 34) & (along < long - 18), IRON[0])
    for share, wide, tall in ((0.12, 14.5, 5.0), (0.2, 11.5, 2.6), (0.42, 12.5, 3.2), (0.67, 12.5, 3.2), (0.93, 13.0, 4.0)):
        ring = np.maximum(np.abs(along - share * long) - tall, np.abs(across) - wide)
        solid(sheet, ring, BRASS, rim=5, steps=(0.02, 0.36, 0.7, 0.92))
    # The cloth for a hand, wound one way, its end hanging.
    wrap = np.maximum(np.abs(along - 0.545 * long) - 0.105 * long, np.abs(across) - 11.6)
    solid(sheet, wrap, CLOTH, rim=9, steps=(0.12, 0.4, 0.74, 0.96))
    fold = np.mod(along + across * 0.55, 8.5) < 1.5
    sheet.put(fold & (wrap < -1), CLOTH[0])
    foot = line[0]
    ring = np.abs(np.hypot(sheet.xx - foot[0], sheet.yy - foot[1] - 1) - 14.5) - 4.0
    solid(sheet, ring, BRASS, rim=4, steps=(0.0, 0.34, 0.68, 0.9))


def _tongues(sheet: Sheet, at: Point, turn: float, tongues: list[tuple[float, float, float, float, float]], core: float) -> np.ndarray:
    """The dark: a round heart and its tongues, each a bent, tapering lick (x, y, tip x, tip y, root)."""
    u, v = _local(sheet, at, turn)
    parts = [np.hypot(u / 1.15, v) - core]
    for x, y, tx, ty, r in tongues:
        mx, my = (x + tx) / 2 + (ty - y) * 0.12, (y + ty) / 2 - (tx - x) * 0.12
        parts += [capsule(u, v, x, y, mx, my, r, r * 0.62), capsule(u, v, mx, my, tx, ty, r * 0.62, 0.6)]
    return union(parts, 3.0)


def dark(sheet: Sheet, at: Point, turn: float, bare: bool) -> None:
    down = [(-22, 14, -46, 44, 12), (-9, 22, -17, 60, 11), (7, 22, 13, 50, 10), (20, 16, 44, 52, 12), (-28, 0, -58, 16, 10), (28, 2, 56, 20, 10)]
    up = [(-22, -18, -44, -62, 14), (-4, -22, -9, -98, 17), (18, -20, 32, -74, 15), (-32, -4, -62, -30, 10), (32, -4, 60, -34, 10)]
    shape = _tongues(sheet, at, turn, down + (up if bare else []), 36)
    # Its edge is what little light it has not eaten yet.
    sheet.put(shape < 3.4, INK)
    sheet.put(shape < 2.2, NIGHT[4])
    sheet.put(shape < 0.2, NIGHT[3])
    sheet.put(shape < -2.4, NIGHT[1])
    u, v = _local(sheet, at, turn)
    drift = noise(sheet.high, sheet.wide, 26, 5, 2)
    sheet.put((shape < -8) & (np.abs(np.mod(v * 0.09 + drift * 5 + u * 0.02, 1.0) - 0.5) < 0.06), NIGHT[2])
    sheet.put((shape < -12) & (np.hypot(u / 1.5, v + 2) < 20), NIGHT[0])


def eyes(sheet: Sheet, at: Point, turn: float, look: Point, lids: tuple[float, float]) -> None:
    """Two pink eyes, like the last embers of a wick."""
    u, v = _local(sheet, at, turn)
    for side in (-1, 1):
        x, y = u - side * 19, v
        ball = np.hypot(x / 15.0, y / 14.0) - 1
        brow = y - (-14 + 28 * (lids[0] - side * x / 15.0 * lids[1]))
        seen = (ball < 0) & (brow > 0)
        sheet.put((ball < 0.14) & (brow > -2), NIGHT[0])
        sheet.put(seen, PINK[1])
        sheet.put(seen & (np.hypot((x + 1) / 13, (y + 1) / 12) < 1), PINK[2])
        sheet.put(seen & (np.hypot((x + 4) / 9.5, (y + 3) / 9) < 1), PINK[3])
        pupil = np.hypot((x - look[0] * 8) / 4.6, (y - look[1] * 8) / 7.4) < 1
        sheet.put(seen & pupil, NIGHT[0])
        sheet.put(seen & (np.hypot(x - look[0] * 8 + 2.6, y - look[1] * 8 + 4) < 2.2), PINK[4])


def cage(sheet: Sheet, at: Point, turn: float, bare: bool) -> None:
    """The lantern's own two arms and its cup, which held a light once."""
    u, v = _local(sheet, at, turn)
    for side in (-1, 1):
        points = [(side * 47, -34 if not bare else -40), (side * 50, -8), (side * 40, 22), (side * 14, 40)]
        line = curve(points, 8)
        arm = union([capsule(u, v, *a, *b, 3.2, 3.2) for a, b in zip(line, line[1:])], 0.8)
        solid(sheet, arm, BRASS, rim=3.4, steps=(-0.02, 0.32, 0.66, 0.9))
    cup = np.maximum(np.abs(u) - (18 - (v - 38) * 0.55), np.abs(v - 45) - 7)
    solid(sheet, cup, BRASS, rim=6, steps=(0.02, 0.36, 0.7, 0.92))


def hood(sheet: Sheet, at: Point, turn: float, pose: Pose) -> None:
    """Six beaten plates of old brass, soot licked up over the rim, one dent, and wax off every candle it ever sat on."""
    u, v = _local(sheet, at, turn)
    up = np.clip(-v / pose.high, 0, 1.02)
    u = u - pose.crook * up**2.4
    half = pose.wide * np.clip(1 - up**1.35, 0, 1) ** 0.9 * (0.86 + 0.14 * np.exp(-up * 9)) + 5 * np.sqrt(np.clip(1.02 - up, 0, 1))
    body = np.maximum(np.maximum(np.abs(u) - half, -v - pose.high), v - 5)
    share = np.clip(u / np.maximum(half, 1), -0.999, 0.999)
    angle = np.arcsin(share) / np.pi + 0.5
    plate = np.floor(angle * 5.0)
    middle = ((plate + 0.5) / 5.0 - 0.5) * np.pi
    c, s = np.cos(turn), np.sin(turn)
    # Each plate faces one way: flat, with a hard edge to the next.
    nx, ny = np.sin(middle) * 0.92, -0.38
    light = (nx * c - ny * s) * -0.55 + (nx * s + ny * c) * -0.62 + np.cos(middle) * 0.5
    beaten = noise(sheet.high, sheet.wide, 17, 23)
    light = light + (beaten > 0.62) * 0.0 + (up - 0.35) * 0.22
    inside = body < 0
    sheet.put(inside, shades(light, PATINA, (0.12, 0.42, 0.74, 1.02), 0))
    seam = np.abs(np.mod(angle * 5.0 + 0.5, 1.0) - 0.5) * half * 0.62
    ridge = inside & (up < 0.93)
    sheet.put(ridge & (seam < 0.9), PATINA[0])
    sheet.put(ridge & (seam >= 0.9) & (seam < 2.0) & (share < 0.2) & (np.mod(angle * 5, 1.0) < 0.5), PATINA[4])
    for x, y in pose.dents:
        dent = np.hypot((share - x) * 34, (up - y) * 58)
        sheet.put(inside & (dent < 9), PATINA[1])
        sheet.put(inside & (dent < 9) & (share - x > 0.09), PATINA[3])
    # A chased band half way up, and rivets under it.
    belt = np.abs(-v - pose.high * 0.56 - share**2 * -5) - 4.0
    sheet.put(inside & (belt < 1.3), INK)
    sheet.put(inside & (belt < 0), shades(light + 0.16, BRASS, (0.12, 0.42, 0.76, 1.02), 0))
    # Soot: a tongue for each flame it has eaten.
    lick = 0.13 + 0.13 * np.abs(np.sin(angle * 15.7 + 0.6)) ** 0.7 + 0.05 * np.sin(angle * 41)
    sheet.put(inside & (up < lick), shades(light, ramp("#120d14", "#1f161c", "#33241f"), (0.3, 0.8), 0))
    sheet.put(inside & (up >= lick) & (up < lick + 0.025), PATINA[1])
    edge = _rim_of(body)
    sheet.put(edge, INK)
    # The rim, rolled and thick, sagging toward you.
    sag = v - 7 * (1 - np.clip(u / pose.wide, -1.2, 1.2) ** 2)
    rim = np.maximum(np.abs(sag) - 6.2, np.abs(u) - pose.wide - 9)
    rim = np.maximum(rim, np.hypot(np.maximum(np.abs(u) - pose.wide - 3, 0), sag) - 6.2)
    solid(sheet, rim, BRASS, rim=6, steps=(0.05, 0.38, 0.72, 0.93))
    nick = (np.abs(u - pose.wide * 0.52 - sag * 0.4) < 2.4) & (sag > 1.5) & (rim < 1)
    sheet.put(nick, INK)
    # The knob and ring it was carried by.
    knob = np.hypot(u, v + pose.high + 4) - 9
    solid(sheet, knob, BRASS, rim=8)
    ring = np.abs(np.hypot(u, v + pose.high + 23) - 10.5) - 3.0
    solid(sheet, ring, IRON, rim=3, steps=(0.0, 0.36, 0.7, 0.92))
    _drips(sheet, u, v, pose, at)


def _drips(sheet: Sheet, u: np.ndarray, v: np.ndarray, pose: Pose, at: Point) -> None:
    """Wax off every candle it ever sat on: a cap of it round the knob, run down in fingers, and what hangs off the rim."""
    peak = 0.0  # (The bend is already in `u`.)
    cap = [np.hypot((u - peak) / 1.5, v + pose.high - 5) - 8]
    for turn, long, r in ((-0.5, 34, 4.6), (-0.2, 58, 5.6), (0.08, 26, 4.4), (0.4, 44, 4.8), (0.7, 20, 4.0)):
        ex, ey = turn * long * 0.92 - peak * long / pose.high * 0.9 + peak, -pose.high + 6 + long
        cap += [capsule(u, v, peak + turn * 12, -pose.high + 4, ex, ey, r * 0.8, r * 0.72), np.hypot(u - ex, v - ey) - r]
    _wax(sheet, union(cap, 2.2))
    hang = []
    for x, long, r in ((-0.93, 9, 3.6), (-0.8, 24, 4.4), (-0.66, 12, 3.6), (0.62, 8, 3.4), (0.75, 17, 4.0)):
        px = x * pose.wide
        hang += [np.hypot((u - px) / 1.7, v - 2) - 4, capsule(u, v, px, 2, px, 4 + long, r * 0.85, r * 0.7), np.hypot(u - px, v - 4 - long) - r]
    _wax(sheet, union(hang, 1.6))


def _wax(sheet: Sheet, shape: np.ndarray) -> None:
    sheet.put((shape >= 0) & (shape < 1.7), INK)
    wax(sheet, shape, TALLOW, 5, steps=(0.0, 0.3, 0.72, 0.95))


def _rim_of(shape: np.ndarray) -> np.ndarray:
    inside = shape < 0
    from scipy import ndimage as nd

    return nd.binary_dilation(inside) & ~inside


def _hinge(sheet: Sheet, at: Point, turn: float) -> None:
    u, v = _local(sheet, at, turn)
    solid(sheet, np.hypot(u, v) - 9.5, BRASS, rim=8)
    sheet.put(np.hypot(u, v) < 3.2, INK)


def drawn(pose: Pose) -> Sheet:
    sheet = Sheet(*pose.size)
    line = curve(pose.line)
    post(sheet, line)
    neck = line[-1]
    c, s = np.cos(pose.head), np.sin(pose.head)
    put = lambda x, y: (neck[0] + (x * c - y * s) * HEAD, neck[1] + (x * s + y * c) * HEAD)  # noqa: E731
    heart = put(0, -48)
    dark(sheet, heart, pose.head, (pose.bell is not None))
    eyes(sheet, put(0, -46), pose.head, pose.look, pose.lids)
    cage(sheet, heart, pose.head, (pose.bell is not None))
    if pose.hinge:
        pivot = put(-52, -80)
        t = pose.head + pose.tip
        rim = (pivot[0] + 60 * HEAD * np.cos(t), pivot[1] + 60 * HEAD * np.sin(t))
        hood(sheet, rim, t, pose)
        _hinge(sheet, pivot, t)
    elif pose.bell:
        hood(sheet, pose.bell[:2], pose.bell[2], pose)
    else:
        hood(sheet, put(pose.hood[0], pose.hood[1] - 72), pose.head + pose.tip, pose)
    return sheet


DRAFTS = {
    "a_lantern": Pose([(196, 366), (187, 318), (201, 262), (195, 214)], head=-0.08, lids=(0.3, 0.1)),
    "b_bowed": Pose([(236, 366), (254, 306), (242, 244), (200, 218)], head=-0.36, tip=-0.05, wide=68, high=96, crook=26, look=(-0.4, 0.45), lids=(0.36, -0.1), dents=[(0.4, 0.4), (-0.45, 0.3)]),
    "c_hinge": Pose([(190, 366), (178, 316), (197, 262), (200, 214)], head=0.06, tip=-0.52, wide=57, high=100, hinge=True, look=(0.3, 0.2), lids=(0.1, 0.14)),
    "a_snuff": Pose([(150, 366), (166, 316), (146, 262), (156, 214)], head=0.1, lids=(0.0, 0.0), look=(0.7, 0.3), bell=(400, 262, 0.05), size=(560, 392)),
    "b_snuff": Pose([(130, 366), (106, 306), (134, 244), (200, 232)], head=0.62, wide=68, high=96, crook=26, lids=(0.0, 0.0), look=(0.6, 0.5), dents=[(0.4, 0.4), (-0.45, 0.3)], bell=(400, 262, -0.06), size=(560, 392)),
    "c_snuff": Pose([(170, 366), (140, 306), (180, 240), (290, 236)], head=0.42, tip=-0.12, wide=57, high=100, hinge=True, look=(0.5, 0.6), lids=(0.0, 0.0), size=(560, 392)),
}
