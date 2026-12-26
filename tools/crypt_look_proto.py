#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""PROTOTYPE, not for merging: three looks of the crypt, each in two rooms (arena_01, boss_broom).

    python3 tools/crypt_look_proto.py [a b c]

Writes copies of the two rooms (content/rooms/crypt/<room>_<look>/), their ground materials
(content/grounds/crypt_<look>_*) and whole-room pictures: what lies on the floor (baked, `Lying`), what stands along the
north lip and what the slab stands on. The finished look would cut these into pieces a room lays. Needs numpy and Pillow.

- a, "somebody still lights them": one great bank of candles; every shade in the room runs away from it.
- b, "put away": the wall is a rack of worn-out staffs lit from behind; their shades lie combed across the floor.
- c, "the door upstairs": the stairs to the castle, its door left open; one wedge of light down a wine-red runner.
"""

from __future__ import annotations

import json
import math
import re
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CRYPT = ROOT / "content/rooms/crypt"
OUT = "#14121f"
# Stone from its joints to where the light is on it, by look.
STONE = {
    "a": ["#150d0c", "#281814", "#40271d", "#653c27", "#935a33", "#c98a49"],
    "b": ["#170f0a", "#2d1d12", "#4b321e", "#71502f", "#9f7443", "#d0a566"],
    "c": ["#140a12", "#25111d", "#3d1e2d", "#5b3041", "#835064", "#c79a94"],
}
# The floor: its darkest joint, its slabs, its palest dust.
FLOOR = {"a": ("#1f1412", "#5a4238", "#8c6a54"), "b": ("#33241a", "#856549", "#b8926a"), "c": ("#1d0f19", "#573446", "#8a6070")}
SHADE = {"a": "Color(1, 0.84, 0.7, 1)", "b": "Color(1, 0.9, 0.78, 1)", "c": "Color(1, 0.86, 0.92, 1)"}
MIST = {"a": ("Color(0.86, 0.55, 0.36, 1)", 0.12), "b": ("Color(0.93, 0.74, 0.52, 1)", 0.16), "c": ("Color(0.78, 0.5, 0.62, 1)", 0.16)}
AMBIENT = {"a": 0.6, "b": 0.62, "c": 0.58}
LIGHT = {"a": "Color(1, 0.62, 0.26, 1)", "b": "Color(1, 0.76, 0.44, 1)", "c": "Color(1, 0.9, 0.74, 1)"}
# Where the big thing of each room stands (x), its half width, and the wall's foot.
ROOMS = {
    "arena_01": dict(size=(640, 384), foot=42, cx=336, half=124, socket=[160], south=[480], folder=CRYPT, reach=430,
                     pillars=[(176, 160), (464, 160), (176, 256), (464, 256), (304, 192)], heaps=[]),
    "boss_broom": dict(size=(832, 512), foot=38, cx=330, half=172, socket=[576], south=[], folder=CRYPT / "boss_broom", reach=690,
                       pillars=[(440, 184), (232, 288), (600, 264), (392, 376)],
                       heaps=[(176, 152), (664, 136), (168, 408), (688, 400), (416, 88), (118, 236), (714, 260), (268, 452), (544, 440)]),
}
UP = 112  # how far over the room's top the wall's picture reaches (units)


def rgb(name: str) -> np.ndarray:
    return np.array([int(name[i:i + 2], 16) for i in (1, 3, 5)], float)


class Sheet:
    """A picture at 2x, its colours laid over each other by share. Its (0, 0) is the world's (x0, y0)."""

    def __init__(self, w: int, h: int, x0: float = 0, y0: float = 0) -> None:
        self.c, self.a = np.zeros((h * 2, w * 2, 3)), np.zeros((h * 2, w * 2))
        self.y, self.x = np.mgrid[0:h * 2, 0:w * 2].astype(float)
        self.x, self.y = (self.x + 0.5) / 2 + x0, (self.y + 0.5) / 2 + y0

    def over(self, colour, share) -> None:
        colour = rgb(colour) if isinstance(colour, str) else colour
        share = np.clip(np.broadcast_to(np.asarray(share, float), self.a.shape), 0, 1)
        full = share + self.a * (1 - share)
        with np.errstate(all="ignore"):
            mixed = (colour * share[..., None] + self.c * (self.a * (1 - share))[..., None]) / full[..., None]
        self.c = np.where(full[..., None] > 0, mixed, 0)
        self.a = full

    def save(self, path: Path, levels: int = 64) -> None:
        alpha = np.round(self.a * levels) / levels * 255
        colour = np.round(self.c / 4) * 4
        out = np.dstack([colour, alpha]).clip(0, 255).round().astype(np.uint8)
        out[out[..., 3] == 0] = 0
        path.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(out, "RGBA").save(path, optimize=True)


def noise(shape, scale: float, seed: int) -> np.ndarray:
    """Smooth noise, 0 to 1, its hills `scale` pixels apart."""
    dice = np.random.default_rng(seed)
    h, w = shape
    small = dice.random((int(h / scale) + 4, int(w / scale) + 4))
    big = Image.fromarray(small.astype(np.float32)).resize((int(small.shape[1] * scale), int(small.shape[0] * scale)), Image.BICUBIC)
    return np.array(big)[:h, :w].clip(0, 1)


def smooth(a: float, b: float, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def stepped(v, steps: int, seed: int, rough: float = 0.6):
    """`v` in `steps` steps, their edges broken by grain two pixels big: light as the art draws it."""
    dice = np.random.default_rng(seed)
    h, w = v.shape
    grain = np.kron(dice.random((h // 2 + 1, w // 2 + 1)), np.ones((2, 2)))[:h, :w]
    return np.floor(v * steps + 0.5 + (grain - 0.5) * rough) / steps


# --- masonry ----------------------------------------------------------------------------------------


def masonry(s: Sheet, course: float = 11, wide: float = 24, seed: int = 1) -> np.ndarray:
    """How light each pixel of a wall of dressed blocks is by itself (about 0 to 1)."""
    dice = np.random.default_rng(seed)
    row = np.floor(s.y / course).astype(int)
    v = s.y - row * course
    level = np.zeros_like(s.x)
    for r in np.unique(row):
        inside = row == r
        cuts = [s.x.min() - dice.uniform(0, wide)]
        while cuts[-1] < s.x.max():
            cuts.append(cuts[-1] + wide * dice.uniform(0.65, 1.35))
        cuts = np.array(cuts)
        at = np.searchsorted(cuts, s.x[inside]) - 1
        tone = dice.uniform(-0.09, 0.09, len(cuts) + 1)[at]
        u = s.x[inside] - cuts[at]
        left = cuts[np.minimum(at + 1, len(cuts) - 1)] - s.x[inside]
        w = v[inside]
        value = 0.5 + tone
        value = np.where(w < 1.5, value + 0.16, value)
        value = np.where(u < 1.0, value + 0.08, value)
        value = np.where(w > course - 2, value - 0.14, value)
        value = np.where((w > course - 1) | (left < 0.8), 0.06, value)
        level[inside] = value
    pits = np.kron(dice.random((s.x.shape[0] // 2 + 1, s.x.shape[1] // 2 + 1)), np.ones((2, 2)))[:s.x.shape[0], :s.x.shape[1]]
    return np.where(pits > 0.965, level - 0.12, level) + (noise(s.x.shape, 60, seed + 5) - 0.5) * 0.1


def paint(s: Sheet, look: str, level: np.ndarray, where: np.ndarray, ramp: list[str] | None = None) -> None:
    colours = np.array([rgb(c) for c in (ramp or STONE[look])])
    index = np.clip(np.floor(level * len(colours)), 0, len(colours) - 1).astype(int)
    s.over(colours[index], where.astype(float))


def outline(s: Sheet, where: np.ndarray, colour: str = OUT) -> None:
    grown = where.copy()
    for ax, by in ((0, 1), (0, -1), (1, 1), (1, -1)):
        grown |= np.roll(where, by, ax)
    s.over(colour, (grown & ~where).astype(float))


def broken_top(s: Sheet, high: float, low: float, seed: int, course: float = 11, wide: float = 22) -> np.ndarray:
    """The height (y) at which a ruined wall ends, by column, in whole blocks."""
    dice = np.random.default_rng(seed)
    xs = s.x[0]
    top, x, at = np.zeros_like(xs), xs[0], high
    while x < xs[-1]:
        w = wide * dice.uniform(0.6, 1.4)
        at = min(low, max(high, at + course * dice.choice([-1, 0, 0, 1])))
        top[(xs >= x) & (xs < x + w)] = np.floor(at / course) * course
        x += w
    return np.broadcast_to(top, s.x.shape)


def arch(s: Sheet, cx: float, half: float, spring: float, foot: float) -> np.ndarray:
    """How far inside a round-headed opening a pixel is (units; below 0 outside)."""
    head = half - np.hypot(s.x - cx, s.y - spring)
    leg = np.minimum(half - np.abs(s.x - cx), foot - s.y)
    return np.where(s.y < spring, head, leg)


def voussoirs(s: Sheet, look: str, cx: float, half: float, spring: float, foot: float, deep: float, lit) -> None:
    """The dressed stones round an arch."""
    inside = arch(s, cx, half, spring, foot)
    ring = (inside <= 0) & (inside > -deep) & (s.y < foot)
    angle = np.where(s.y < spring, np.arctan2(s.y - spring, s.x - cx) * half / 9, s.y / 10)
    joint = (angle % 1.0) < 0.12
    level = np.where(joint, 0.12, 0.62 - 0.03 * (-inside) + ((np.floor(angle) * 7919) % 5) * 0.02) * lit
    paint(s, look, level, ring)
    s.over(OUT, (np.abs(inside + deep) < 0.5) & (s.y < foot))


def stood_on(room: dict, look: str) -> Sheet:
    """What the slab stands on: a row of vaults going down into the dark under its south lip."""
    w, h = room["size"]
    name = room["name"]
    solid = np.array(Image.open(ROOT / f"art/grounds/{name}/{name}_ground_floor@2x.png").convert("RGBA"))[..., 3] > 0
    lip = h - solid[::-1].argmax(0) / 2
    lip[~solid.any(0)] = 0
    s = Sheet(w, 110, 0, h - 70)
    xs, raw = s.x[0], lip
    bay_of = np.floor((xs - 74) / 58).astype(int)
    lip = np.array([np.median(raw[bay_of == b]) for b in bay_of])
    down = s.y - lip[None, :]
    keep = (xs > 74) & (xs < w - 74)
    for at in room["south"]:
        keep &= np.abs(xs - at) > 40
    where = (s.y > raw[None, :]) & (down < 74) & keep[None, :]
    bay = 58.0
    u = (s.x - 74) % bay - bay / 2
    opening = np.where(down < 34, 21 - np.hypot(u, down - 34), 21 - np.abs(u))
    level = masonry(s, 10, 20, 41) * (0.75 - down / 120)
    paint(s, look, level, where & (opening <= 0))
    ring = (opening <= 0) & (opening > -4) & (down < 60)
    paint(s, look, np.where(np.abs(opening) < 1, 0.1, 0.62) * (1 - down / 90), where & ring)
    glow = np.clip(1 - np.hypot(u, (down - 50) * 0.8) / 30, 0, 1)
    s.over(STONE[look][0], where & (opening > 0))
    s.over(STONE[look][3], where * (opening > 0) * stepped(glow, 5, 3) * 0.55)
    s.a *= stepped(1 - smooth(34, 74, down), 8, 9)
    return s


# --- a: the bank of candles -------------------------------------------------------------------------


def candle(s: Sheet, x: float, foot: float, tall: float, r: float, bright: float) -> None:
    left, right, top = x - r, x + r, foot - tall
    body = (s.x > left) & (s.x < right) & (s.y > top) & (s.y < foot)
    u = (s.x - x) / r
    ramp = ["#7a4a35", "#b27a4a", "#e0b070", "#f7dc9c", "#fff3cf"]
    glow = 0.95 - 0.5 * (s.y - top) / max(tall, 1) - 0.18 * np.abs(u + 0.3)
    outline(s, body, "#2a1712")
    paint(s, "a", np.clip(glow, 0, 0.99) * bright, body, ramp)


def bank(room: dict) -> tuple[Sheet, list]:
    """The wall with its great niche, and the bank of candles before it on its steps."""
    w, foot, cx, half = room["size"][0], room["foot"], room["cx"], room["half"]
    s = Sheet(w, UP + 80, 0, -UP)
    dice = np.random.default_rng(7)
    far = np.hypot((s.x - cx) / 1.7, s.y - (foot - 34))
    lit = 0.34 + 0.95 * np.clip(1 - far / (half * 1.05), 0, 1) ** 1.2
    top = broken_top(s, -58, -14, 5)
    rise = np.abs(s.x - cx) < half + 22
    top = np.where(rise, np.minimum(top, -44 - half * 0.34), top)
    where = (s.y > top) & (s.y < foot) & (s.x > 46) & (s.x < w - 46)
    for at in room["socket"]:
        where &= np.abs(s.x - at) > 44
    paint(s, "a", masonry(s, 11, 24, 3) * lit, where)
    outline(s, where)
    # Three niches behind the bank, black with its soot, the middle one greatest.
    for dx, hw, spring in ((0, half * 0.34, -26), (-half * 0.72, half * 0.24, -12), (half * 0.72, half * 0.24, -12)):
        inside = arch(s, cx + dx, hw, spring, foot)
        s.over("#1a0e0c", inside > 0)
        s.over("#7a3516", (inside > 0) * stepped(np.clip(1 - np.hypot(s.x - cx - dx, s.y - foot + 14) / (hw * 2.1), 0, 1), 6, 4) * 0.9)
        voussoirs(s, "a", cx + dx, hw, spring, foot, 7, np.clip(lit * 1.1, 0, 1.3))
        soot = np.clip(1 - np.hypot((s.x - cx - dx) / hw, (s.y - spring + hw + 10) / 34), 0, 1)
        s.over("#120a0a", where * stepped(soot, 5, 6) * 0.7)
    # Its steps, wax run down over them.
    flames = []
    for step, (hw, y0, y1) in enumerate(((half * 0.72, -12, 6), (half * 0.88, 4, 22), (half * 1.02, 20, foot + 4))):
        tread = (np.abs(s.x - cx) < hw) & (s.y >= y0) & (s.y < y1)
        level = np.where(s.y < y0 + 7, 0.86, 0.46 - (s.y - y0 - 7) * 0.012) + (noise(s.x.shape, 7, 20 + step) - 0.5) * 0.2
        level = np.where(np.abs(s.y - y0 - 7) < 0.6, 0.98, level)
        paint(s, "a", level * (1.06 - 0.35 * np.abs(s.x - cx) / hw), tread)
        outline(s, tread)
        for _ in range(int(hw / 7)):
            wx, long, ww = cx + dice.uniform(-hw + 5, hw - 5), dice.uniform(6, 14), dice.uniform(1.2, 3.2)
            run = (np.abs(s.x - wx) < ww * (1 - 0.4 * (s.y - y0 - 4) / long)) & (s.y > y0 + 4) & (s.y < y0 + 5 + long)
            s.over("#d9ab72", run)
            s.over("#f3dba6", run & (s.x < wx - ww * 0.1))
        x = cx - hw + 7
        while x < cx + hw - 6:
            r = dice.choice([2.0, 2.4, 3.0, 3.8], p=[0.3, 0.35, 0.25, 0.1])
            tall = dice.uniform(6, 15) + (2 - step) * 3 + 8 * max(0, 1 - abs(x - cx) / (hw * 0.6))
            fy = y0 + dice.uniform(3.5, 7)
            unlit = dice.random() < 0.14
            candle(s, x, fy, tall, r, 0.62 if unlit else 1.0)
            if not unlit:
                flames.append((x, fy - tall + 0.5))
            x += r * 2 + dice.uniform(1.0, 6.5)
    return s, flames


def fan(room: dict) -> Sheet:
    """The bank's light over the floor, and every standing thing's shade running away from it."""
    w, h = room["size"]
    s = Sheet(w, h)
    cx, cy, half, reach = room["cx"], room["foot"] - 18.0, room["half"], room["reach"]
    d = np.hypot(np.maximum(np.abs(s.x - cx) - half * 0.7, 0), s.y - cy)
    angle = np.arctan2(s.y - cy, s.x - cx)
    rays = np.interp(angle, np.linspace(-0.4, math.pi + 0.4, 60), np.convolve(np.random.default_rng(3).random(62), np.ones(3) / 3, "valid"))
    light = np.clip(1 - d / reach, 0, 1) ** 1.25 * (0.82 + 0.3 * rays)
    shade = np.zeros_like(light)
    for things, r, most in ((room["pillars"], 13.0, 9.0), (room["heaps"], 15.0, 0.0)):
        for px, py in things:
            py -= 4
            far = math.hypot(px - cx, py - cy)
            long = most or 64 / far
            ux, uy = (px - cx) / far, (py - cy) / far
            along = (s.x - cx) * ux + (s.y - cy) * uy
            across = np.abs(-(s.x - cx) * uy + (s.y - cy) * ux)
            past = along / far
            edge = 1 - smooth(-1.0 - 5 * np.maximum(past - 1, 0), 1.0 + 5 * np.maximum(past - 1, 0), across - r * past)
            shade = np.maximum(shade, edge * (along > far) * np.clip(1 - (past - 1) / long, 0, 1) ** 0.7)
    light = stepped(np.clip(light, 0, 1), 12, 2)
    shade = stepped(shade, 10, 8, 0.5)
    s.over("#0d0608", 0.62 * (1 - light) ** 1.5)
    s.over("#f0904a", 0.36 * light * (1 - shade))
    s.over("#ffd08c", 0.38 * np.clip(light - 0.55, 0, 1) * 2 * (1 - shade))
    s.over("#120709", 0.60 * shade * np.clip(0.35 + light * 1.4, 0, 1))
    # Wax run out over the floor before it.
    pools = smooth(0.62, 0.68, noise(s.x.shape, 26, 71) + 0.42 * np.clip(1 - (s.y - room["foot"]) / 22, -3, 1) * (np.abs(s.x - cx) < half) - 0.12)
    s.over("#c08a55", pools * (np.abs(s.x - cx) < half) * 0.5)
    return s


# --- b: the staffs put away -------------------------------------------------------------------------

HEADS = ("orb", "crook", "moon", "fork", "star", "none")


def head(s, kind: str, x, y, r: float) -> np.ndarray:
    """Where a staff's head is, its middle at (x, y)."""
    u, v = s.x - x, s.y - y
    d = np.hypot(u, v)
    if kind == "orb":
        return (d < r * 0.72) | ((np.abs(d - r * 0.95) < r * 0.16) & (v > -r * 0.3))
    if kind == "crook":
        return (np.abs(d - r * 0.75) < r * 0.27) & ~((u > 0) & (v > 0))
    if kind == "moon":
        return (d < r) & (np.hypot(u, v + r * 0.6) > r * 0.8)
    if kind == "fork":
        return (np.abs(np.abs(u) - r * 0.65) < r * 0.24) & (v < r * 0.5) & (v > -r) | (np.abs(v - r * 0.45) < r * 0.24) & (np.abs(u) < r * 0.8)
    if kind == "star":
        return (np.abs(u) * np.abs(v) < r * r * 0.07) & (d < r * 1.1)
    return d < r * 0.32


# How far each bay's light reaches, a share of the room.
LONG = {640: (0.62, 0.82, 1.0, 0.72, 0.9), 832: (0.66, 0.86, 1.0, 0.92, 0.84, 0.6)}


def bays_of(room: dict) -> list[tuple[float, float]]:
    """The rack's bays along the wall: where each one's middle is, and half its width."""
    w = room["size"][0]
    if w == 640:
        return [(80, 24), (250, 40), (342, 40), (434, 40), (536, 46)]
    return [(112, 42), (212, 48), (320, 48), (428, 48), (668, 44), (752, 24)]


def staffs_of(cx: float, half: float, seed: int) -> list[tuple[float, float, str, float]]:
    """The staffs in one bay: each one's place, its lean, its head and how tall it is."""
    dice, found, x = np.random.default_rng(seed), [], cx - half + 8
    while x < cx + half - 6:
        if dice.random() > 0.16:
            found.append((x, dice.uniform(-0.05, 0.05), str(dice.choice(HEADS)), dice.uniform(0.74, 1.0)))
        x += dice.uniform(11, 15)
    return found


def rack(room: dict) -> tuple[Sheet, list]:
    """The wall as one rack of old staffs, a lamp's light behind them, a tag on each."""
    w, foot = room["size"][0], room["foot"]
    s = Sheet(w, UP + 80, 0, -UP)
    dice = np.random.default_rng(9)
    where = (s.y > broken_top(s, -76, -56, 15)) & (s.y < foot) & (s.x > 46) & (s.x < w - 46)
    for at in room["socket"]:
        where &= np.abs(s.x - at) > 44
    paint(s, "b", masonry(s, 11, 24, 13) * 0.72, where)
    outline(s, where)
    wood = ["#1b1009", "#35200f", "#553619", "#7d5427", "#a87a3d"]
    for number, (cx, half) in enumerate(bays_of(room)):
        spring = -62 + half
        inside = arch(s, cx, half, spring, foot - 2)
        voussoirs(s, "b", cx, half, spring, foot - 2, 6, 1.0)
        s.over("#5a3510", inside > 0)
        glow = np.clip(1 - np.hypot((s.x - cx) / half * 0.8, (s.y - foot + 34) / 74), 0, 1)
        s.over("#f0a63a", (inside > 0) * stepped(glow ** 0.7, 7, number) * 0.95)
        s.over("#ffe9a8", (inside > 0) * stepped(np.clip(glow * 1.7 - 0.75, 0, 1), 6, number + 9) * 0.95)
        for x, lean, kind, tall in staffs_of(cx, half, 100 + number + w):
            top = foot - 8 - 74 * tall
            top = max(top, spring - math.sqrt(max(half * half - (x - cx) ** 2, 0)) + 13)
            shaft = (np.abs(s.x - x - (s.y - foot) * lean) < 1.7) & (s.y > top + 4) & (s.y < foot - 7)
            hx = x + (top - foot) * lean
            whole = shaft | head(s, kind, hx, top, 6.2)
            tone = np.where(s.x < x + (s.y - foot) * lean - 0.6, 0.72, 0.42) + (noise(s.x.shape, 6, 3) - 0.5) * 0.3
            outline(s, whole, "#1b1009")
            paint(s, "b", tone, whole, wood)
            if dice.random() < 0.6:
                ty = top + dice.uniform(18, 26)
                tag = (np.abs(s.x - x - 3.2) < 2.4) & (np.abs(s.y - ty) < 3.6)
                outline(s, tag, "#3a2714")
                s.over("#ecd9a8", tag)
        # The rails that hold them, brass gone green at their ends.
        for y, deep in ((foot - 42, 4), (foot - 10, 10)):
            rail = (inside > 0) & (s.y > y) & (s.y < y + deep)
            paint(s, "b", 0.75 - (s.y - y) / deep * 0.45 + (noise(s.x.shape, 5, 8) - 0.5) * 0.2, rail, wood)
            s.over("#1b1009", (inside > 0) & ((np.abs(s.y - y) < 0.5) | (np.abs(s.y - y - deep) < 0.5)))
            for side in (-1, 1):
                knob = np.hypot(s.x - cx - side * (half - 4), s.y - y - deep / 2) < 3
                s.over("#1f7a68", knob)
                s.over("#6fdcc0", np.hypot(s.x - cx - side * (half - 4) + 1, s.y - y - deep / 2 + 1) < 1.1)
    return s, []


def combed(room: dict) -> Sheet:
    """The lamplight that comes between the staffs, and their shades lying long across the floor."""
    w, h = room["size"]
    s = Sheet(w, h)
    foot = room["foot"] - 4.0
    total, shade = np.zeros_like(s.x), np.zeros_like(s.x)
    for number, (cx, half) in enumerate(bays_of(room)):
        long = (h - 96) * (LONG[w][number])
        t = (s.y - foot) / long
        spread = 1 + 0.42 * np.clip(t, 0, 2)
        u = (s.x - cx) / spread
        rim = 1.0 - 0.20 * (np.abs(u) / half) ** 2.4
        lit = smooth(0, 2.5 + 5 * np.clip(t, 0, 1), (half - np.abs(u)) * spread) * smooth(0, 0.02, rim - t) * (t > 0) * (1 - 0.42 * np.clip(t, 0, 1))
        total = np.maximum(total, lit)
        flat = Sheet.__new__(Sheet)
        # The rack's own picture, laid down on the floor: across by the spread, down by how high it stands.
        flat.x, flat.y = cx + u, foot - t * 82
        dark = np.zeros_like(s.x, bool)
        for x, lean, kind, tall in staffs_of(cx, half, 100 + number + w):
            top = foot - 74 * tall
            dark |= (np.abs(flat.x - x - (flat.y - foot) * lean) < 2.0) & (flat.y > top + 4)
            dark |= head(flat, kind, x + (top - foot) * lean, top, 5.4)
        dark |= np.abs(flat.y - foot + 38) < 1.3
        shade = np.maximum(shade, dark * (lit > 0.02) * (1 - 0.45 * np.clip(t, 0, 1)))
    for things, r, high in ((room["pillars"], 12.0, 96.0), (room["heaps"], 15.0, 26.0)):
        for px, py in things:
            t = (s.y - py + 6) / high
            wide = r * (1 + 0.2 * t) * np.where(t > 0.88, 1.25, np.where(t < 0.08, 1.15, 1.0)) if high > 50 else r * np.sqrt(np.clip(1 - t ** 2, 0, 1))
            shade = np.maximum(shade, (np.abs(s.x - px) < wide) * (t > 0) * (t < 1) * (1.35 - 0.45 * np.clip(t, 0, 1)))
    s.over("#120a06", 0.64 * (1 - total) ** 1.2)
    s.over("#ffc478", 0.47 * stepped(total, 12, 4) * (1 - np.clip(shade, 0, 1)))
    s.over("#180d08", 0.46 * shade)
    return s


# --- c: the door upstairs ---------------------------------------------------------------------------


def stairs(room: dict) -> tuple[Sheet, list]:
    """The stairs up to the castle's door, which somebody left open."""
    w, foot, cx = room["size"][0], room["foot"], room["cx"]
    big = 1.0 if w == 640 else 1.35
    s = Sheet(w, UP + 80, 0, -UP)
    half, rise, door = 50 * big, 62, 21 * big
    far = np.hypot((s.x - cx) / 1.3, s.y + 26)
    lit = 0.42 + 0.75 * np.clip(1 - far / (105 * big), 0, 1)
    top = broken_top(s, -52, -14, 25)
    top = np.where(np.abs(s.x - cx) < half + 26, -96, top)
    where = (s.y > top) & (s.y < foot) & (s.x > 46) & (s.x < w - 46)
    for at in room["socket"]:
        where &= np.abs(s.x - at) > 44
    paint(s, "c", masonry(s, 11, 24, 23) * lit, where)
    outline(s, where)
    # Blind arches along the rest of the wall, a dead lamp's hook in each.
    x = 82.0
    while x < w - 70:
        if abs(x - cx) > half + 48 and all(abs(x - at) > 72 for at in room["socket"]):
            inside = arch(s, x, 20, 8, foot)
            s.over("#170b14", inside > 0)
            s.over("#3d1e2d", (inside > 0) * stepped(np.clip((s.y - 4) / 60, 0, 1), 5, 2) * 0.7)
            voussoirs(s, "c", x, 20, 8, foot, 5, 0.85)
        x += 54
    # The door: light, and its leaf swung back.
    head_y, sill = foot - rise - 22 * big, foot - rise
    inside = arch(s, cx, door, head_y, sill)
    voussoirs(s, "c", cx, door, head_y, sill, 8, 1.35)
    s.over("#ffdf9e", inside > 0)
    s.over("#fffbe6", (inside > 0) * stepped(np.clip(1 - np.hypot((s.x - cx) / door, (s.y - sill + 6) / (30 * big)), 0, 1) ** 0.6, 7, 6))
    leaf = (inside > 0) & (s.x > cx + door * 0.45)
    planks = np.where((s.x * 0.28) % 1 < 0.14, 0.15, 0.5) + (noise(s.x.shape, 7, 4) - 0.5) * 0.3
    paint(s, "c", planks, leaf, ["#1c0d0c", "#3a1f15", "#5c3620", "#8a5a34", "#c08a50"])
    s.over(OUT, (inside > 0) & (np.abs(s.x - cx - door * 0.45) < 0.8))
    # The steps, each wider and nearer; the runner over their middle.
    steps = 7
    for i in range(steps):
        y0, y1 = foot - rise + rise * i / steps, foot - rise + rise * (i + 1) / steps
        hw = half * (0.62 + 0.38 * (i + 1) / steps)
        tread = (np.abs(s.x - cx) < hw) & (s.y >= y0) & (s.y < y1 + (4 if i == steps - 1 else 0))
        beam = np.clip(1 - np.abs(s.x - cx) / (hw * 0.95), 0, 1)
        level = np.where(s.y < y0 + (y1 - y0) * 0.56, 0.62, 0.30) + 0.34 * stepped(beam, 6, i) + (noise(s.x.shape, 8, 30 + i) - 0.5) * 0.12
        paint(s, "c", level, tread)
        s.over(OUT, tread & (s.y > y1 - 0.8))
        cloth = tread & (np.abs(s.x - cx) < 17 * big)
        paint(s, "c", np.where(s.y < y0 + (y1 - y0) * 0.56, 0.8, 0.42) + (noise(s.x.shape, 6, 50) - 0.5) * 0.15, cloth, ["#3f0d1c", "#5e1626", "#862834", "#a8443e"])
        s.over("#b98a42", cloth & (np.abs(np.abs(s.x - cx) - 14.5 * big) < 1.0))
    for side in (-1, 1):
        cheek = (np.abs(s.x - cx - side * (half + 7)) < 7) & (s.y > foot - rise * 0.75) & (s.y < foot + 4)
        paint(s, "c", np.where(s.y < foot - rise * 0.75 + 5, 0.95, 0.5 - 0.12 * side * np.sign(s.x - cx - side * (half + 7))), cheek)
        outline(s, cheek)
    return s, []


def wedge(room: dict) -> Sheet:
    """The runner down the room, and the open door's light lying along it."""
    w, h = room["size"]
    s = Sheet(w, h)
    big = 1.0 if w == 640 else 1.35
    cx, foot = room["cx"], room["foot"]
    end = h - 58 if w == 640 else 262
    # The runner: worn through down its middle, its end in threads.
    fray = end + 7 * noise(s.x.shape, 4, 61)
    cloth = (np.abs(s.x - cx) < 17 * big + 1.4 * (noise(s.x.shape, 5, 62) - 0.5)) & (s.y > foot - 6) & (s.y < fray)
    worn = smooth(0.74, 0.86, noise(s.x.shape, 17, 63) + 0.16 * (np.abs(s.x - cx) < 9 * big))
    weave = 0.52 + 0.1 * (((s.x * 2 + s.y * 2) // 3) % 2) + (noise(s.x.shape, 9, 64) - 0.5) * 0.4
    before = s.a.copy()
    paint(s, "c", weave, cloth, ["#3f0d1c", "#5e1626", "#76202c", "#8e2e34"])
    s.over("#a87a3a", (noise(s.x.shape, 7, 66) > 0.3) & cloth & (np.abs(np.abs(s.x - cx) - 14 * big) < 1.1))
    s.a = np.where(cloth, 0.96 * (1 - 0.55 * worn), before)
    # The light: hard edged by the door, softer the farther it falls.
    long = h - foot - 40.0
    t = (s.y - foot) / long
    door = 21 * big
    left, right = cx - door - 74 * big * t, cx + door * 0.45 + 46 * big * t
    soft = 2 + 9 * np.clip(t, 0, 1.2)
    lit = smooth(0, soft, s.x - left) * smooth(0, soft, right - s.x) * (t > -0.1) * np.clip(1.06 - 0.5 * t, 0, 1)
    spill = np.clip(1 - np.hypot((s.x - cx) / 1.25, s.y - foot) / (h * 0.95), 0, 1) ** 1.3
    shade = np.zeros_like(lit)
    sx, sy = cx, foot - 90.0
    for things, r, most in ((room["pillars"], 12.5, 1.5), (room["heaps"], 15.0, 0.0)):
        for px, py in things:
            py -= 4
            far = math.hypot(px - sx, py - sy)
            long = most or 64 / far
            ux, uy = (px - sx) / far, (py - sy) / far
            along = (s.x - sx) * ux + (s.y - sy) * uy
            across = np.abs(-(s.x - sx) * uy + (s.y - sy) * ux)
            past = along / far
            edge = 1 - smooth(-1 - 4 * np.maximum(past - 1, 0), 1 + 4 * np.maximum(past - 1, 0), across - r * past)
            shade = np.maximum(shade, edge * (along > far) * np.clip(1 - (past - 1) / long, 0, 1) ** 0.6)
    s.over("#0b0410", 0.60 * (1 - np.maximum(lit, spill * 0.75)) ** 1.1)
    s.over("#e08a78", 0.24 * stepped(spill, 8, 3) * (1 - shade))
    s.over("#ffe7b4", np.where(cloth, 0.26, 0.52) * stepped(np.clip(lit, 0, 1), 12, 5) * (1 - shade))
    s.over("#12060f", 0.55 * shade * np.clip(0.45 + lit + spill * 1.4, 0, 1))
    return s


# --- the rooms --------------------------------------------------------------------------------------


def toned(colour: str, look: str) -> str:
    """The crypt floor's cool `colour` in this look's stone, as light as it was."""
    names = {"stone.shadow": "#2b2840", "stone.base": "#4a4663", "stone.light": "#7a7694", "bone.shadow": "#a39fb8"}
    if colour in names:
        colour = names[colour]
    if not colour.startswith("#"):
        return colour
    v = float(rgb(colour) @ [0.3, 0.55, 0.15])
    stops = [0, 42, 74, 125]
    low, middle, high = (rgb(c) for c in FLOOR[look])
    ramp = np.array([low * 0.5, low, middle, high])
    return "#" + "".join(f"{round(float(np.interp(v, stops, ramp[:, i]))):02x}" for i in range(3))


def grounds(look: str) -> None:
    for name in ("flagstone", "setts", "dust", "swept"):
        text = (ROOT / f"content/grounds/{name}/ground.json").read_text()
        text = re.sub(r'"(#[0-9a-f]{6}|(?:stone|bone)\.(?:shadow|base|light))"', lambda m: f'"{toned(m[1], look)}"', text)
        path = ROOT / f"content/grounds/crypt_{look}_{name}/ground.json"
        path.parent.mkdir(exist_ok=True)
        path.write_text(text)


def edge(look: str) -> None:
    text = (ROOT / "content/edges/crypt_edge/edge.json").read_text()
    text = re.sub(r'"(#[0-9a-f]{6}|(?:stone|bone)\.(?:shadow|base|light))"', lambda m: f'"{toned(m[1], look)}"', text)
    path = ROOT / f"content/edges/crypt_{look}_edge/edge.json"
    path.parent.mkdir(exist_ok=True)
    path.write_text(text)


def write_room(name: str, look: str) -> None:
    room = dict(ROOMS[name], name=name)
    new = f"{name}_{look}"
    folder = CRYPT / new
    folder.mkdir(exist_ok=True)
    here = f"res://content/rooms/crypt/{new}"
    old = "res://" + str(room["folder"].relative_to(ROOT))
    shape = re.sub(r'"ground": "(\w+)"', rf'"ground": "crypt_{look}_\1"', (room["folder"] / f"{name}.shape.json").read_text())
    (folder / f"{new}.shape.json").write_text(shape.replace('"crypt_edge"', f'"crypt_{look}_edge"'))
    w, h = room["size"]
    wall, flames = {"a": bank, "b": rack, "c": stairs}[look](room)
    floor = {"a": fan, "b": combed, "c": wedge}[look](room)
    under = stood_on(room, look)
    pictures = {"wall": (wall, w / 2, (80 - UP) / 2), "light": (floor, w / 2, h / 2), "under": (under, w / 2, h - 70 + 55)}
    for part, (sheet, _x, _y) in pictures.items():
        sheet.save(folder / f"{part}@2x.png")
    # The scene: the room's own, its scattered lights and shaft gone.
    text = (room["folder"] / f"{name}.tscn").read_text()
    text = re.sub(r' uid="uid://\w+"', "", text)
    text = text.replace(f"{old}/{name}_ground.tscn", f"{here}/{new}_ground.tscn")
    keep = {"a": ("Candles5", "Candles6") if w == 640 else ("Candles9", "Candles10"), "b": (), "c": ("Candles3", "Candles4", "Candles5", "Candles6") if w == 640 else ("Candles5", "Candles7", "Candles9", "Candles10")}[look]
    blocks = re.split(r"\n(?=\[)", text)
    out = []
    for block in blocks:
        first = block.split("\n", 1)[0]
        lamp = re.search(r"(Candles\d+)", first)
        if lamp and lamp[1] not in keep:
            continue
        if re.search(r'name="(Beam|FallenColumn|Look2|Look4|Rubble3|Rubble5|Skull1)"', first):
            continue
        out.append(block)
    parts = "".join(f'[ext_resource type="Texture2D" path="{here}/{part}@2x.png" id="look_{part}"]\n' for part in pictures)
    parts += '[ext_resource type="SpriteFrames" path="res://content/rooms/crypt/decals/flame_frames.tres" id="look_flame"]\n'
    out.insert(1, parts.rstrip())
    def sprite(part: str, parent: str, group: str = "") -> str:
        _sheet, x, y = pictures[part]
        return f'[node name="Look{part.title()}" type="Sprite2D" parent="{parent}"{group}]\ntexture_filter = 1\nposition = Vector2({x}, {y})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("look_{part}")\n'
    more = ['[node name="Lying" type="Node2D" parent="."]\nz_index = -2\n', sprite("light", "Lying", ' groups=["on_floor"]'),
            '[node name="Rim0" type="Node2D" parent="."]\nz_index = -2\n', sprite("under", "Rim0"), sprite("wall", "Rim0")]
    for i, (x, y) in enumerate(flames):
        more.append(f'[node name="Flame{i}" type="AnimatedSprite2D" parent="Rim0"]\ntexture_filter = 1\nposition = Vector2({x:.1f}, {y:.1f})\nscale = Vector2(0.5, 0.5)\n'
                    f'sprite_frames = ExtResource("look_flame")\nautoplay = "default"\nframe = {i * 5 % 6}\nspeed_scale = {0.8 + i * 7 % 9 / 20}\ncentered = false\noffset = Vector2(-8, -18)\n')
    cx, foot, half = room["cx"], room["foot"], room["half"]
    spots = {
        "a": [(cx - half * 0.6, foot - 10, 170, 0.8), (cx, foot - 14, 230, 0.9), (cx + half * 0.6, foot - 10, 170, 0.8)],
        "b": [(x, foot - 12, 120, 0.75) for x, _half in bays_of(room)],
        "c": [(cx, foot - 60, 130, 0.9), (cx, foot + 40, 150, 0.6), (cx - 14, foot + 150, 130, 0.4)],
    }[look]
    for i, (x, y, reach, strong) in enumerate(spots):
        more.append(f'[node name="Glow{i}" type="Marker2D" parent="Rim0" groups=["light_spot"]]\nposition = Vector2({x:.0f}, {y:.0f})\nmetadata/light_tint = {LIGHT[look]}\n'
                    f'metadata/light_reach = {reach}.0\nmetadata/light_strength = {strong}\nmetadata/light_flicker = {0.12 if look == "a" else 0.0}\n')
    at = next(i for i, block in enumerate(out) if block.startswith('[node name="Decor"'))
    out[at:at] = [m.rstrip() + "\n" for m in more]
    text = "\n".join(out)
    text = re.sub(r"load_steps=\d+ ", "", text, count=1)
    (folder / f"{new}.tscn").write_text(text)
    mist = re.sub(r"colour = .*", f"colour = {MIST[look][0]}", (CRYPT / "crypt_mist.tres").read_text())
    mist = re.sub(r"thickness = .*", f"thickness = {MIST[look][1]}", mist)
    (folder / "mist.tres").write_text(re.sub(r' uid="uid://\w+"', "", mist))
    data = (room["folder"] / f"{name}.tres").read_text()
    data = re.sub(r' uid="uid://\w+"', "", data).replace(f"{old}/{name}.", f"{here}/{new}.")
    data = re.sub(r"res://[\w/]*(crypt|boss)_mist\.tres", f"{here}/mist.tres", data)
    data = re.sub(r"rim = .*\n", "", data)
    data = re.sub(r'\[ext_resource [^\n]*crypt_rim[^\n]*\n', "", data)
    data = data.replace(f'id = &"{name}"', f'id = &"{new}"')
    data = re.sub(r"ambient = .*", f"ambient = {AMBIENT[look]}", data)
    data = re.sub(r"shade = .*", f"shade = {SHADE[look]}", data)
    (folder / f"{new}.tres").write_text(data)
    subprocess.run([sys.executable, str(ROOT / "tools/ground_shape.py"), str(folder / f"{new}.shape.json")], check=True)
    # The 2x grounds are read as pictures, as every room's are.
    old_name, new_name = f"{name}_ground", f"{new}_ground"
    for part in ("floor@2x", "under@2x", "floor", "glow"):
        source = ROOT / f"art/grounds/{name}/{old_name}_{part}.png.import"
        kept = re.sub(r"uid=.*\n", "", source.read_text()).replace(f"grounds/{name}/{old_name}", f"grounds/{new}/{new_name}")
        kept = re.sub(r"path=.*\n|dest_files=.*\n", "", kept)
        (ROOT / f"art/grounds/{new}/{new_name}_{part}.png.import").write_text(kept)


if __name__ == "__main__":
    for a_look in sys.argv[1:] or ["a", "b", "c"]:
        grounds(a_look)
        edge(a_look)
        for a_room in ROOMS:
            write_room(a_room, a_look)
