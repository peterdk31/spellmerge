# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snuffer, the castle's mini boss (docs/BOSS-DESIGN.md, "the Dead Lantern" as "the Bowed Lamp", which the owner
picked): a street lamp that puts lights out. An iron post bowed under a brass hood of six beaten plates, and under the
hood, where the light was, the dark.

It is drawn once as it stands (`POSE`) and cut into its loose parts (`parts`): the post in six lengths, each hung from
the one below at one of its rings, so it bends as one (`BowedPart`); the dark, its bare crown of flames, its cage and
its hood. `places` says where each hangs, which the scene is held to."""
from __future__ import annotations

from dataclasses import dataclass, field, replace
from functools import cache

import numpy as np
from scipy import ndimage as nd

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
    dents: list[tuple[float, float]] = field(default_factory=lambda: [(0.4, 0.4), (-0.45, 0.3)])
    cracks: bool = False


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


# Its rings: how far up the post (a share), how far out and how thick. All but the first two lie over a joint.
RINGS = ((0.12, 14.5, 5.0), (0.2, 11.5, 2.6), (0.42, 12.5, 3.2), (0.67, 12.5, 3.2), (0.93, 13.0, 4.0))


def post(sheet: Sheet, line: np.ndarray, rings: tuple[int, ...] = (0, 1, 2, 3, 4)) -> None:
    along, across = _along(sheet, line)
    long = float(np.hypot(*np.diff(line, axis=0).T).sum())
    thick = 9.6 - 2.6 * along / long
    shape = np.abs(across) - thick
    solid(sheet, shape, IRON, rim=9, steps=(0.12, 0.42, 0.72, 0.93))
    # Two flutes run up it, as on a lamp post: a dark line and its light edge.
    for at in (-0.28, 0.42):
        flute = np.abs(across / thick - at) < 0.09
        sheet.put(flute & (shape < -1) & (along > 34) & (along < long - 18), IRON[0])
    for share, wide, tall in (RINGS[k] for k in rings):
        ring = np.maximum(np.abs(along - share * long) - tall, np.abs(across) - wide)
        solid(sheet, ring, BRASS, rim=5, steps=(0.02, 0.36, 0.7, 0.92))
    # The cloth for a hand, wound one way.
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


DOWN = [(-22, 14, -46, 44, 12), (-9, 22, -17, 60, 11), (7, 22, 13, 50, 10), (20, 16, 44, 52, 12), (-28, 0, -58, 16, 10), (28, 2, 56, 20, 10)]
UP = [(-22, -18, -44, -62, 14), (-4, -22, -9, -98, 17), (18, -20, 32, -74, 15), (-32, -4, -62, -30, 10), (32, -4, 60, -34, 10)]
FRAMES = 8


def _licking(tongues: list[tuple[float, float, float, float, float]], frame: int) -> list[tuple[float, float, float, float, float]]:
    """The tongues in frame `frame` of FRAMES, which loop: each goes its own way, longer and shorter."""
    out = []
    for k, (x, y, tx, ty, r) in enumerate(tongues):
        turn = 2 * np.pi * (frame / FRAMES + k * 0.37)
        long, aside = 1 + 0.14 * np.sin(turn), 0.16 * np.sin(turn + 1.9)
        dx, dy = (tx - x) * long, (ty - y) * long
        out.append((x, y, x + dx - dy * aside, y + dy + dx * aside, r))
    return out


def dark(sheet: Sheet, at: Point, turn: float, frame: int, crown: bool) -> None:
    """The dark in one frame: what shows under its hood, or the crown of flames that stands up without one."""
    shape = _tongues(sheet, at, turn, _licking(UP if crown else DOWN, frame), 36)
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


def brows(sheet: Sheet, at: Point, rise: float, slant: float) -> None:
    """Two licks of the dark over its eyes: `rise` px up, `slant` px lower at the nose."""
    u, v = _local(sheet, at, 0.0)
    for side in (-1, 1):
        x, y = side * u - 19, v + 19 + rise
        lick = union([capsule(x, y, -12, slant, 1, -2, 2.0, 3.4), capsule(x, y, 1, -2, 16, -5 - slant * 0.4, 3.4, 0.8)], 1.0)
        sheet.put(lick < 1.2, INK)
        sheet.put(lick < 0, NIGHT[4])
        sheet.put((lick < -1.4) & (y < -2), PINK[1])


def cage(sheet: Sheet, at: Point, turn: float) -> None:
    """The lantern's own two arms and its cup, which held a light once."""
    u, v = _local(sheet, at, turn)
    for side in (-1, 1):
        points = [(side * 47, -40), (side * 50, -8), (side * 40, 22), (side * 14, 40)]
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
    if pose.cracks:
        _cracks(sheet, u, v, inside, pose)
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


def _cracks(sheet: Sheet, u: np.ndarray, v: np.ndarray, inside: np.ndarray, pose: Pose) -> None:
    """The brass has split, and what is under it looks out."""
    for path in ([(-8, -2), (-14, -20), (-4, -34), (-16, -52), (-9, -66)], [(-14, -20), (-30, -28), (-34, -42)], [(24, -4), (30, -20), (20, -34)], [(-4, -34), (8, -40)]):
        crack = np.min([capsule(u, v, *a, *b, 2.2, 1.4) for a, b in zip(path, path[1:])], axis=0)
        sheet.put(inside & (crack < 1.4), INK)
        sheet.put(inside & (crack < 0), PINK[1])
        sheet.put(inside & (crack < -1.1), PINK[3])


def _edge_of(sheet: Sheet, of: Sheet) -> None:
    """The outline of what is drawn on `of` alone, white hot with a gold edge inside."""
    shown = of.drawn()
    sheet.put(shown & ~nd.binary_erosion(shown, iterations=5), BRASS[-1])
    sheet.put(shown & ~nd.binary_erosion(shown, iterations=3), ramp("#fff8dc")[0])


def smoke_balls() -> Sheet:
    """Eight frames of a ball of black smoke that rolls over itself, a violet rim round it and an ember in it."""
    side = 32
    out = Sheet(side * FRAMES, side)
    for k in range(FRAMES):
        one, turn = Sheet(side, side), 2 * np.pi * k / FRAMES
        x, y = one.xx - side / 2 + 0.5, one.yy - side / 2 + 0.5
        lumps = [np.hypot(x, y) - 8.0]
        for lump in range(5):
            way = turn / 5 + lump * 2 * np.pi / 5
            far = 5.6 + 1.2 * np.sin(turn + lump * 2.1)
            lumps.append(np.hypot(x - np.cos(way) * far, y - np.sin(way) * far) - 5.4 - 0.9 * np.cos(turn + lump * 1.7))
        ball = union(lumps, 1.0)
        one.put(ball < 1.6, INK)
        one.put(ball < 0, CLOTH[4])
        one.put((ball < 0) & (x + y < -4), PINK[2])
        one.put(ball < -2.0, NIGHT[2])
        one.put(ball < -4.0, NIGHT[0])
        ember = np.hypot(x - np.cos(turn) * 1.2, y - np.sin(turn) * 1.2)
        one.put(ember < 4.0, PINK[1])
        one.put(ember < 2.6, PINK[3])
        one.put(ember < 1.3, PINK[4])
        out.paste(one, k * side, 0)
    return out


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
    return nd.binary_dilation(inside) & ~inside


# ---- Its loose parts

POSE = Pose([(236, 366), (254, 306), (242, 244), (200, 218)], head=-0.36, tip=-0.05, wide=68, high=96, crook=26)
# Where the post is jointed (a share of it), and the ring over each joint, which goes with the length over it.
JOINTS = ((0.0, (0,)), (0.2, (1,)), (0.42, (2,)), (0.545, ()), (0.67, (3,)), (0.82, (4,)), (1.0, ()))
# How far under a joint the length over it reaches, and over it the one under it.
UNDER, OVER = 6.0, 5.0
FACE = (80, 44)
LOOKS = [(x, y) for y in (-1, 0, 1) for x in (-1, 0, 1)]


@dataclass
class Cut:
    picture: Sheet
    pivot: Point
    under: str
    middle: Point
    """Its picture's (a frame's) middle, on the whole drawing."""
    frames: int = 1


def _joint(share: float) -> Point:
    line = curve(POSE.line)
    gone = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    at = share * gone[-1]
    return float(np.round(np.interp(at, gone, line[:, 0]))), float(np.round(np.interp(at, gone, line[:, 1])))


def _on_head(x: float, y: float) -> Point:
    neck, c, s = _joint(1.0), np.cos(POSE.head), np.sin(POSE.head)
    return neck[0] + (x * c - y * s) * HEAD, neck[1] + (x * s + y * c) * HEAD


def _length(k: int) -> Sheet:
    sheet = Sheet(*SIZE)
    line = curve(POSE.line)
    post(sheet, line, JOINTS[k][1])
    along, _ = _along(sheet, line)
    long = float(np.hypot(*np.diff(line, axis=0).T).sum())
    if k > 0:
        sheet.clear(along < JOINTS[k][0] * long - UNDER)
    if k < len(JOINTS) - 2:
        sheet.clear(along > JOINTS[k + 1][0] * long + OVER)
    return sheet


def _framed(frames: list[Sheet], pivot: Point, under: str) -> Cut:
    """The frames side by side, cut to what any of them shows, on even sizes."""
    shown = np.any([one.drawn() for one in frames], axis=0)
    rows, columns = np.flatnonzero(shown.any(axis=1)), np.flatnonzero(shown.any(axis=0))
    x0, x1, y0, y1 = columns[0], columns[-1] + 1, rows[0], rows[-1] + 1
    x1, y1 = x1 + (x1 - x0) % 2, y1 + (y1 - y0) % 2
    strip = Sheet((x1 - x0) * len(frames), y1 - y0)
    for k, one in enumerate(frames):
        strip.pixels[:, k * (x1 - x0) : (k + 1) * (x1 - x0)] = one.pixels[y0:y1, x0:x1]
    return Cut(strip, pivot, under, ((x0 + x1) / 2, (y0 + y1) / 2), len(frames))


@cache
def parts() -> dict[str, Cut]:
    """Its loose parts, each by its file's name, those under others first."""
    out: dict[str, Cut] = {}
    for k in range(len(JOINTS) - 1):
        out[f"post_{k + 1}"] = _framed([_length(k)], _joint(JOINTS[k][0]), f"post_{k}" if k else "")
    neck, heart = _joint(1.0), _on_head(0, -48)
    pivot = (round(heart[0]), round(heart[1]))

    def licks(crown: bool) -> list[Sheet]:
        frames = [Sheet(*SIZE) for _ in range(FRAMES)]
        for k, one in enumerate(frames):
            dark(one, heart, POSE.head, k, crown)
        return frames

    out["dark"] = _framed(licks(False), neck, f"post_{len(JOINTS) - 1}")
    out["crown"] = _framed(licks(True), pivot, "dark")
    arms = Sheet(*SIZE)
    cage(arms, heart, POSE.head)
    out["cage"] = _framed([arms], neck, "dark")
    rim = _on_head(POSE.hood[0], POSE.hood[1] - 72)
    whole, cracked = Sheet(*SIZE), Sheet(*SIZE)
    hood(whole, rim, POSE.head + POSE.tip, POSE)
    hood(cracked, rim, POSE.head + POSE.tip, replace(POSE, cracks=True))
    fallen, edge = Sheet(*SIZE), Sheet(*SIZE)
    hood(fallen, rim, POSE.head + POSE.tip, replace(POSE, cracks=True, dents=[*POSE.dents, (0.05, 0.3), (0.12, 0.36), (0.2, 0.31), (0.1, 0.24)]))
    _edge_of(edge, whole)
    for name, one in (("hood", whole), ("hood_cracked", cracked), ("hood_fallen", fallen), ("hood_edge", edge)):
        out[name] = _framed([one], (round(rim[0]), round(rim[1])), "dark")
    return out


def places() -> dict[str, dict[str, object]]:
    """Each part's node: its place on the part it hangs from (that one's art pixels), and its picture's offset."""
    out: dict[str, dict[str, object]] = {}
    for name, cut in parts().items():
        above = parts()[cut.under].pivot if cut.under else cut.pivot
        out[name] = {
            "position": [cut.pivot[0] - above[0], cut.pivot[1] - above[1]],
            "offset": [cut.middle[0] - cut.pivot[0], cut.middle[1] - cut.pivot[1]],
            "frames": cut.frames,
            "under": cut.under,
        }
    return out


def face_eyes() -> Sheet:
    """Its eyes as a `Face` shows them (`FaceArt`): nine looks and a blink; tired, bold, dazed, wide awake."""
    wide, high = FACE
    out = Sheet(wide * 10, high * 4)
    for row, lids in enumerate(((0.34, -0.1), (0.14, 0.24), (0.06, -0.24), (-0.1, 0.0))):
        for column in range(10):
            one = Sheet(wide, high)
            if column == 9:
                eyes(one, (wide / 2, high / 2), 0.0, (0, 0), (0.93, 0.0))
            else:
                x, y = LOOKS[column]
                eyes(one, (wide / 2, high / 2), 0.0, (0.75 * x, 0.6 * y) if row != 2 else (0.25 * x, 0.2 * y), lids)
            out.paste(one, column * wide, row * high)
    return out


def face_brows() -> Sheet:
    """Its brows, a column a mood: resting, raised, angry, furious, worried."""
    wide, high = FACE
    out = Sheet(wide * 5, high)
    for column, (rise, slant) in enumerate(((0, -1), (4, -2), (-1, 4), (-3, 8), (2, -7))):
        one = Sheet(wide, high)
        brows(one, (wide / 2, high - 9), rise, slant)
        out.paste(one, column * wide, 0)
    return out
