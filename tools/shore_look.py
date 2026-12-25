#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""PROTOTYPE of the shore's look round (docs/milestones/third-place.md): one of three directions laid over two real
fight rooms, `shore_long` and `jungle_ring`, as data the game shows: a painted floor (in `Lying`), the live surf, a
frame of leaves in front, the room's light, new thickets. Needs numpy and Pillow; to be split into grounds, lying art
and rim art once a direction is picked.

    tools/shore_look.py afterglow|storm|noon [--base REF]   # REF: where the rooms as they were are read from
"""

from __future__ import annotations

import argparse
import io
import json
import math
import random
import re
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from shore_looks_data import LOOKS

ROOT = Path(__file__).resolve().parent.parent
SHORE = ROOT / "content/rooms/shore"
D = 2  # art pixels a world unit


def rgb(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def smooth(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Paint:
    """A picture of a room's floor in the making, with its height for the light."""

    def __init__(self, size: tuple[int, int], look: dict, seed: int) -> None:
        self.w, self.h = size
        self.look = look
        self.seed = seed
        self.y, self.x = np.mgrid[0:self.h * D, 0:self.w * D].astype(np.float32) / D
        self.height = np.zeros_like(self.x)
        self.img = np.zeros((*self.x.shape, 3), np.float32)
        self.grain = np.random.default_rng(seed).random(self.x.shape).astype(np.float32)

    def noise(self, sx: float, sy: float, seed: int, x=None, y=None) -> np.ndarray:
        x = (self.x if x is None else x) / sx
        y = (self.y if y is None else y) / sy
        lat = np.random.default_rng(self.seed * 1000 + seed).random((64, 64)).astype(np.float32)
        xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
        fx, fy = x - xi, y - yi
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        g = lambda a, b: lat[b % 64, a % 64]  # noqa: E731
        top = g(xi, yi) * (1 - fx) + g(xi + 1, yi) * fx
        low = g(xi, yi + 1) * (1 - fx) + g(xi + 1, yi + 1) * fx
        return top * (1 - fy) + low * fy

    def fbm(self, sx: float, sy: float, seed: int, octaves: int = 4) -> np.ndarray:
        out, amp, total = 0.0, 1.0, 0.0
        for i in range(octaves):
            out = out + amp * self.noise(sx / 2 ** i, sy / 2 ** i, seed + 17 * i)
            total += amp
            amp *= 0.5
        return out / total

    def lit(self, strength: float = 1.0) -> np.ndarray:
        gy, gx = np.gradient(self.height, 1.0 / D)
        lx, ly = self.look["light_from"]
        return np.clip((gx * lx + gy * ly) * strength, -1, 1)

    def ramp(self, t: np.ndarray, colours: list[str], rough: float = 0.5, steps: int = 14) -> np.ndarray:
        """`t` (0 to 1) as one of `steps` shades through `colours`, the grain deciding between two."""
        t = np.clip(np.floor(np.clip(t, 0, 1) * steps + 0.5 + (self.grain - 0.5) * rough * 2) / steps, 0, 1)
        cols = np.array([rgb(c) for c in colours])
        at = t * (len(cols) - 1)
        i = np.clip(np.floor(at).astype(int), 0, len(cols) - 2)
        f = (at - i)[..., None]
        return cols[i] * (1 - f) + cols[i + 1] * f

    def mix(self, colour, share) -> None:
        colour = rgb(colour) if isinstance(colour, str) else colour
        self.img += (colour - self.img) * np.clip(share, 0, 1)[..., None]

    def mult(self, colour: str, share) -> None:
        self.img *= 1 - np.clip(share, 0, 1)[..., None] * (1 - rgb(colour) / 255)

    def mask(self, draw) -> np.ndarray:
        m = Image.new("L", (self.w * D, self.h * D), 0)
        draw(ImageDraw.Draw(m))
        return np.asarray(m, np.float32) / 255

    def paste(self, art: Image.Image, at: tuple[float, float], shade: float = 1.0, shadow: tuple[float, float] | None = None) -> None:
        """`art` (2x) with its middle at `at`, a shadow beside it."""
        a = np.asarray(art.convert("RGBA"), np.float32)
        x, y = int(at[0] * D - a.shape[1] / 2), int(at[1] * D - a.shape[0] / 2)
        if shadow is not None:
            self._over(a[..., 3] / 255, x + int(shadow[0] * D), y + int(shadow[1] * D), None)
        self._over(a[..., 3] / 255, x, y, a[..., :3] * shade)

    def _over(self, alpha: np.ndarray, x: int, y: int, colours) -> None:
        h, w = alpha.shape
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.w * D), min(y + h, self.h * D)
        if x1 <= x0 or y1 <= y0:
            return
        part = alpha[y0 - y:y1 - y, x0 - x:x1 - x][..., None]
        spot = self.img[y0:y1, x0:x1]
        if colours is None:
            spot *= 1 - part * (1 - rgb(self.look["cast"]) / 255)
        else:
            spot += (colours[y0 - y:y1 - y, x0 - x:x1 - x] - spot) * part

    def cast(self, art: Image.Image, foot: tuple[float, float], share: float = 1.0, long: float | None = None) -> np.ndarray:
        """Where the shadow of `art`, standing on `foot`, falls along the look's light."""
        a = np.asarray(art.convert("RGBA"))[..., 3] > 127
        sx, sy = self.look["shadow"]
        k = 1.0 if long is None else long
        ys, xs = np.nonzero(a)
        up = (a.shape[0] - ys) / D
        out = np.zeros(self.x.shape, np.float32)
        for ox in (0, 0.5):
            for oy in (0, 0.5):
                px = ((foot[0] + (xs - a.shape[1] / 2) / D + up * sx * k + ox) * D).astype(int)
                py = ((foot[1] + up * sy * k + oy + (xs % 3) * 0.2) * D).astype(int)
                ok = (px >= 0) & (py >= 0) & (px < out.shape[1]) & (py < out.shape[0])
                out[py[ok], px[ok]] = share
        # Close the holes the slant leaves.
        for axis in (0, 1):
            out = np.maximum(out, np.minimum(np.roll(out, 1, axis), np.roll(out, -1, axis)))
        return out

    def shade_by(self, mask: np.ndarray) -> None:
        self.mult(self.look["cast"], mask)

    def picture(self, alpha: np.ndarray | None = None, colours: int = 224) -> Image.Image:
        img = Image.fromarray(np.clip(self.img, 0, 255).astype(np.uint8), "RGB").quantize(colours, dither=Image.Dither.NONE)
        if alpha is None:
            return img
        out = img.convert("RGBA")
        out.putalpha(Image.fromarray((np.clip(alpha, 0, 1) * 255).astype(np.uint8)))
        return out


def line_of(points: list[list[float]], w: int) -> np.ndarray:
    """The height of the open line `points` over every column."""
    pts = sorted(points)
    xs = np.arange(w * D, dtype=np.float32) / D
    return np.interp(xs, [p[0] for p in pts], [p[1] for p in pts]).astype(np.float32)


def open_line(area: dict, h: int) -> list[list[float]]:
    return [p for p in area["points"] if p[1] < h - 20]


def leaf_shape(at, turn: float, long: float, wide: float, cut: int = 0) -> list[tuple[float, float]]:
    """A leaf (art pixels) from its stalk at `at`; `cut` notches a side."""
    c, s = math.cos(turn), math.sin(turn)
    side: list[tuple[float, float]] = []
    n = 14
    for i in range(n + 1):
        t = i / n
        r = wide * math.sin(math.pi * t ** 0.72) ** 0.85
        if cut and i % 2 and 0.15 < t < 0.95:
            r *= 0.45
        side.append((t * long, r))
    out = side + [(x, -r) for x, r in reversed(side)]
    return [((at[0] + x * c - y * s) * D, (at[1] + x * s + y * c) * D) for x, y in out]


def frond_shape(at, turn: float, long: float, droop: float, fingers: int = 15, wide: float = 13.0) -> list[list[tuple[float, float]]]:
    """A palm's leaf as slim fingers off a bent rib."""
    polys, x, y, a = [], at[0], at[1], turn
    step = long / fingers
    rib = [(x * D, y * D)]
    for i in range(fingers):
        t = i / (fingers - 1)
        a += droop / fingers
        x, y = x + math.cos(a) * step, y + math.sin(a) * step
        rib.append((x * D, y * D))
        r = wide * math.sin(math.pi * (0.12 + 0.86 * t)) ** 0.6
        for s in (-1, 1):
            b = a + s * (1.15 - 0.6 * t)
            tip = (x + math.cos(b) * r, y + math.sin(b) * r + 0.12 * r)
            nx, ny = -math.sin(b) * 1.25, math.cos(b) * 1.25
            polys.append([((x + nx) * D, (y + ny) * D), (tip[0] * D, tip[1] * D), ((x - nx) * D, (y - ny) * D)])
    polys.append(rib)
    return polys


# --- the beach ----------------------------------------------------------------------------------


def beach(shape: dict, look: dict, props: dict[str, list[tuple[float, float]]]) -> tuple[Image.Image, np.ndarray]:
    w, h = shape["size"]
    c = look["beach"]
    p = Paint((w, h), look, 7)
    x, y = p.x, p.y
    wet_at = line_of(open_line(shape["areas"][0], h), w)
    sea_at = line_of(open_line(shape["areas"][1], h), w)
    # The swash cuts the sand in cusps: rounded bays between points.
    xs = x[0]
    cusp = np.abs(np.sin(xs / 61.0 + 0.9 * np.sin(xs / 170.0))) ** 0.8
    sea_at = sea_at + 9 - 20 * cusp + 4 * p.noise(23, 1, 90)[0]
    wet_at = wet_at + 10 - 26 * cusp + 7 * p.noise(40, 1, 91)[0]
    soft = np.hanning(49) / np.hanning(49).sum()
    sea_at, wet_at = (np.convolve(np.pad(q, 24, mode="edge"), soft, "valid").astype(np.float32) for q in (sea_at, wet_at))
    d = y - sea_at  # in the sea, positive
    damp = smooth(-16, 26, y - wet_at)
    sea = d > 0

    # The sand's own form: long dunes lying along the shore, wind ripples on them, dying out where it is damp.
    dune = p.fbm(210, 74, 1, 3)
    ridge = 1 - np.abs(2 * p.fbm(170, 58, 40, 2) - 1)
    p.height = 30 * dune + 15 * ridge ** 2
    warp = 26 * p.fbm(120, 60, 5, 3) + 5 * p.noise(16, 9, 6)
    ripple = np.sin((y * 0.93 + x * 0.16 + warp) * 2 * np.pi / 6.4)
    where = smooth(0.44, 0.66, p.fbm(130, 52, 9, 3)) * (1 - damp)
    p.height += 0.62 * where * ripple * c.get("ripples", 1.0)
    # Small bars left in the damp sand.
    bars = np.sin((y + 9 * p.fbm(70, 30, 12, 2) + 0.05 * x) * 2 * np.pi / 9.0)
    p.height += 0.5 * smooth(0.45, 0.6, p.fbm(90, 30, 14, 2)) * damp * bars * (~sea)

    ship = Wreck(look, c["wreck_at"], c["wreck_turn"]) if "wreck_at" in c else None
    if ship is not None:
        p.height -= 7 * ship.scour(p)
    light = p.lit(c.get("relief", 0.9))
    tone = 0.5 + 0.42 * light + 0.16 * (dune - 0.5) + 0.05 * (p.grain - 0.5)
    # The light on it: brightest where the look wants the eye.
    fx, fy, fr = c["bright_at"]
    pool = np.exp(-(((x - fx) / fr) ** 2 + ((y - fy) / (fr * 0.55)) ** 2))
    tone += c["bright"] * (pool - 0.35)
    p.img = p.ramp(tone, c["sand"])

    # Damp sand, and the sky lying in it: long still sheets, more of it the nearer the sea.
    p.mix(p.ramp(tone * 0.9, c["damp"]), damp)
    near = smooth(-86, -4, d) * damp
    streak = p.fbm(150, 11, 20, 3) * 0.7 + p.noise(52, 4, 23) * 0.3
    sheet = smooth(0.0, 0.10, streak - 0.86 + 0.52 * near)
    p.mix(p.ramp(0.35 + 0.65 * near + 0.2 * (streak - 0.5), c["mirror"]), sheet * 0.92 * near ** 0.5)
    # The edges of the last few waves, a thin lace each, the nearer the brighter.
    for k, (back, share) in enumerate(((13, 0.95), (31, 0.6), (52, 0.4))):
        lobes = back * (0.55 + 0.75 * p.noise(58, 1, 30 + k)[0]) + 3 * p.noise(9, 1, 35 + k)[0]
        off = d + lobes
        thin = (np.abs(off) < 0.75) & (p.noise(17, 40, 36 + k) > 0.28)
        p.mix(c["foam"], thin * share * 0.8)
        p.mult(c["edge_dark"], ((off > 0.7) & (off < 3.2)) * share * 0.5)

    # The sea: the sand seen through its first feet, then its own dark; light in nets over the shallow part.
    deep = np.clip(d / (h - 26 - sea_at), 0, 1)
    bed = np.sin((y + warp * 0.8 + 0.1 * x) * 2 * np.pi / 7.5) * (1 - deep) * 0.10
    p.mix(p.ramp(deep ** 0.8 + bed + 0.16 * (p.fbm(60, 16, 50, 3) - 0.5), c["sea"], 0.35), sea.astype(np.float32))
    netx, nety = x + 9 * p.noise(24, 14, 51), y + 6 * p.noise(24, 14, 52)
    net = np.minimum(np.abs(p.noise(17, 8, 53, netx, nety) - 0.5), np.abs(p.noise(12, 6, 54, netx, nety) - 0.5))
    p.mix(c["net"], sea * (net < 0.035) * smooth(1.0, 0.25, deep) * c["net_share"])
    if c.get("path"):
        # The low light laid in a road over the water and the wet sand, in short level strokes.
        px, colour, spread = c["path"]
        road = np.exp(-(((x - px - 0.12 * (y - 380)) / spread) ** 2))
        stroke = p.noise(22, 1.6, 60) * 0.6 + p.noise(9, 1.2, 61) * 0.4
        p.mix(colour, (stroke > 1.02 - 0.55 * road) * (sea * 0.9 + (~sea) * sheet * 0.75))

    # Tide pools: dark water in a rim of rocks, the sky in it.
    for px, py, r in c.get("pools", ()):
        q = np.hypot((x - px) / 1.55, y - py) + 5 * (p.noise(13, 9, int(px)) - 0.5) + 2.4 * (p.noise(5, 4, int(py)) - 0.5)
        p.mult(c["edge_dark"], smooth(r + 7, r, q) * 0.8)
        p.mix(p.ramp(np.clip(1 - q / r, 0, 1) * 0.8 + 0.1, c["pool"]), (q < r).astype(np.float32))
        p.mix(c["pool_sky"], (q < r * 0.8) * (p.fbm(30, 5, 71, 2) > 0.58) * 0.8)
        p.mix(c["foam"], (np.abs(q - r) < 0.7) * 0.55)

    # The jungle comes down to the sand: its dark earth, grass and runners thinning out, and its shade over all of it.
    grow = smooth(1.0, 0.0, (y - c["grass_to"] * (0.62 + 0.76 * p.fbm(120, 200, 80, 3))) / 34)
    soil = grow > 0.30 + 0.5 * p.noise(7, 5, 81)
    p.mix(p.ramp(0.45 + 0.6 * (p.fbm(20, 13, 82, 3) - 0.5) + 0.3 * light, c["soil"]), soil * 0.95)
    if ship is not None:
        ship.draw(p)
    wrack(p, c, sea_at, wet_at)
    if "reef" in c:
        reef(p, c, sea)
    if "great_staff" in c:
        great_staff(p, c)
    grass(p, c["grass"], lambda gx, gy: float(grow[int(gy * D), int(gx * D)]), 5200, (30, w - 30, 30, int(c["grass_to"] * 1.7)))
    for kind, art_name, share, long in (("palm", "palm/still@2x.png", 0.85, 1.0), ("beach_rock", "beach_rock/still@2x.png", 0.85, 1.0)):
        art = Image.open(ROOT / "content/props" / art_name)
        for foot in props.get(kind, ()):
            p.shade_by(p.cast(art, (foot[0], foot[1] + (0 if kind == "beach_rock" else 4)), share, long))
    if c.get("canopy"):
        p.shade_by(canopy_shade(p, c["canopy"], w) * c.get("canopy_share", 0.8))
    p.mult(c["edge_dark"], smooth(40, 26, x) * 0.6 + smooth(w - 40, w - 26, x) * 0.6)
    return p.picture(), np.clip((d + 64) / 255, 0, 1)


class Wreck:
    """A ship's bones in the sand: its keel, two rows of broken ribs, a mast and a rag of sail."""

    def __init__(self, look: dict, at: tuple[float, float], turn: float) -> None:
        self.look, self.at, self.turn = look, at, turn

    def to(self, along: float, across: float) -> tuple[float, float]:
        c, s = math.cos(self.turn), math.sin(self.turn)
        return self.at[0] + along * c - across * s, self.at[1] + along * s + across * c

    def beam(self, t: float) -> float:
        """Its half width at `t` (-1 stern, 1 bow)."""
        return 43 * (1 - max(t, 0) ** 2.6) * (0.72 + 0.28 * math.cos(max(-t, 0) * 1.3)) + 1

    def local(self, p: Paint):
        c, s = math.cos(self.turn), math.sin(self.turn)
        x, y = p.x - self.at[0], p.y - self.at[1]
        return x * c + y * s, -x * s + y * c

    def scour(self, p: Paint) -> np.ndarray:
        a, b = self.local(p)
        q = np.hypot(a / 132, b / 50) + 0.12 * (p.fbm(30, 20, 300, 2) - 0.5)
        return smooth(1.05, 0.62, q)

    def draw(self, p: Paint) -> None:
        c = p.look["beach"]
        dark, base, light = c["wood"]
        a, b = self.local(p)
        q = np.hypot(a / 128, b / 47) + 0.16 * (p.fbm(26, 16, 301, 3) - 0.5)
        p.mult(c["edge_dark"], smooth(1.0, 0.55, q) * 0.75)
        p.mix(p.ramp(0.3 + 0.7 * (1 - q), c["pool"]), (q < 0.60) * 0.95)
        p.mix(c["pool_sky"], (q < 0.55) * (p.fbm(36, 5, 302, 2) > 0.57) * 0.75)
        p.mix(c["foam"], (np.abs(q - 0.60) < 0.011) * 0.5)
        rnd = random.Random(5)
        solids: list[tuple[list[tuple[float, float]], float, str]] = []

        def bar(m: tuple[float, float], n: tuple[float, float], r0: float, r1: float, up: float, shade: str) -> None:
            dx, dy = n[0] - m[0], n[1] - m[1]
            z = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / z, dx / z
            solids.append(([(m[0] + nx * r0, m[1] + ny * r0), (n[0] + nx * r1, n[1] + ny * r1), (n[0] - nx * r1, n[1] - ny * r1), (m[0] - nx * r0, m[1] - ny * r0)], up, shade))

        # The keel, seen where the water left it.
        for i in range(12):
            if i not in (4, 5, 9):
                bar(self.to(-122 + i * 20, 0), self.to(-104 + i * 20, 0), 3.4, 3.4, 1, base)
        ribs = []
        for i in range(15):
            t = -0.93 + i * 0.128
            for side in (-1, 1):
                ribs.append((t, side, rnd.random()))
        # The far side first.
        ribs.sort(key=lambda r: self.to(r[0] * 124, r[1] * self.beam(r[0]))[1])
        for t, side, r in ribs:
            if r < 0.10:
                continue
            wide = self.beam(t)
            points = []
            tall = (0.55 + 0.45 * r) * (17 if side < 0 else 13)
            for k in range(6):
                u = k / 5
                ax, ay = self.to(t * 124 + 3 * u, side * wide * (0.42 + 0.58 * math.sin(u * math.pi / 2)))
                points.append((ax, ay - tall * u ** 1.7))
            for k in range(5):
                bar(points[k], points[k + 1], 3.0 - 0.28 * k, 2.8 - 0.28 * k, 3 + tall * (k / 5) ** 1.7, light if k >= 3 else base)
        # Planks still held along the ribs, and one or two sprung.
        for row, t0, t1 in ((0.98, -0.9, -0.2), (0.86, -0.75, 0.25), (-0.95, -0.55, 0.35), (-0.8, -0.9, -0.35)):
            n = 7
            for k in range(n):
                ta, tb = t0 + (t1 - t0) * k / n, t0 + (t1 - t0) * (k + 1) / n
                m, o = self.to(ta * 124, row * self.beam(ta)), self.to(tb * 124, row * self.beam(tb))
                bar((m[0], m[1] - 4), (o[0], o[1] - 4), 2.6, 2.6, 4, base if (k + int(row * 10)) % 3 else dark)
        # The mast, thrown up the beach, its yard across it.
        m, n = self.to(18, -26), c["mast_to"]
        bar(m, n, 4.0, 2.4, 3, base)
        ux, uy = n[0] - m[0], n[1] - m[1]
        mid = (m[0] + ux * 0.72, m[1] + uy * 0.72)
        z = math.hypot(ux, uy)
        bar((mid[0] - uy / z * 40, mid[1] + ux / z * 40), (mid[0] + uy / z * 34, mid[1] - ux / z * 34), 2.2, 1.6, 4, base)
        # Its sail, half under the sand.
        q0 = (mid[0] - uy / z * 34, mid[1] + ux / z * 34)
        cloth = [q0, (mid[0] + uy / z * 26, mid[1] - ux / z * 26), (m[0] + ux * 0.44 + uy / z * 31, m[1] + uy * 0.44 - ux / z * 31), (m[0] + ux * 0.36, m[1] + uy * 0.36), (m[0] + ux * 0.40 - uy / z * 25, m[1] + uy * 0.40 + ux / z * 25)]
        area = p.mask(lambda dr: dr.polygon([(x * D, y * D) for x, y in cloth], fill=255))
        area = area * (p.fbm(13, 11, 305, 3) > 0.34)
        fold = np.sin((p.x * uy / z - p.y * ux / z) / 3.4 + 5 * p.fbm(30, 30, 306, 2))
        p.shade_by(np.roll(np.roll(area, 5, 0), 5, 1) * 0.6 * (1 - area))
        p.mix(p.ramp(0.55 + 0.4 * fold, c["sail"]), area)

        sx, sy = p.look["shadow"]
        shade = np.zeros_like(p.x)
        for poly, up, _ in solids:
            k = up * 1.1
            moved = [(x + sx * k, y + sy * k + up) for x, y in poly]
            shade = np.maximum(shade, p.mask(lambda dr, moved=moved, poly=poly, up=up: (dr.polygon([(x * D, y * D) for x, y in moved], fill=255), dr.polygon([(x * D, (y + up * 0.4) * D) for x, y in poly], fill=255))))
        p.shade_by(shade * 0.85)
        grainy = p.noise(9, 1.2, 310) if abs(math.sin(self.turn)) < 0.7 else p.noise(1.2, 9, 310)
        for poly, up, colour in solids:
            pts = [(x * D, y * D) for x, y in poly]
            out = p.mask(lambda dr: dr.line([*pts, pts[0]], fill=255, width=3))
            fill = p.mask(lambda dr: dr.polygon(pts, fill=255))
            p.mix(p.look["outline"], np.maximum(out, fill))
            p.mix(colour, fill * 1.0)
            p.mix(dark, fill * (grainy > 0.62) * 0.7)
            top = p.mask(lambda dr: dr.line([pts[3], pts[2]] if pts[3][1] < pts[0][1] else [pts[0], pts[1]], fill=255, width=2))
            p.mix(light, top * 0.8)


def great_staff(p: Paint, c: dict) -> None:
    """A staff longer than any wizard could have held, thrown out before anyone remembers: half under the sand, its
    crook in a pool of its own, its stone still burning."""
    g = c["great_staff"]
    (cx, cy), big = g["crook"], g["round"]
    path: list[tuple[float, float, float]] = []
    pts = g["shaft"]
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        path += [(ax + (bx - ax) * k / 30, ay + (by - ay) * k / 30, 0.0) for k in range(30)]
    n = len(path)
    path = [(x + 1.6 * math.sin(i / 13), y + 1.6 * math.sin(i / 9), 13.5 - 3.5 * i / n) for i, (x, y, _) in enumerate(path)]
    a0 = math.atan2(pts[-1][1] - cy, pts[-1][0] - cx)
    for k in range(121):
        t = k / 120
        r = big * (1 - 0.40 * t ** 1.6)
        path.append((cx + math.cos(a0 - t * 5.0) * r, cy + math.sin(a0 - t * 5.0) * r * 0.92, 10.0 - 5.6 * t))
    q = np.hypot((p.x - cx) / 1.35, p.y - cy - 4) + 9 * (p.fbm(30, 20, 400, 2) - 0.5)
    edge = big * 1.12
    p.mult(c["edge_dark"], smooth(edge + 16, edge, q) * 0.7)
    p.mix(p.ramp(0.9 * (1 - q / edge), c["pool"]), (q < edge).astype(np.float32))
    p.mix(c["pool_sky"], (q < edge) * (p.fbm(44, 5, 401, 2) > 0.58) * 0.7)
    p.mix(c["foam"], (np.abs(q - edge) < 0.8) * 0.5)

    def draw(dr: ImageDraw.ImageDraw, dx: float = 0.0, dy: float = 0.0) -> None:
        for x, y, r in path:
            dr.ellipse([(x + dx - r) * D, (y + dy - r) * D, (x + dx + r) * D, (y + dy + r) * D], fill=255)
    body = p.mask(draw)
    sx, sy = p.look["shadow"]
    shade = np.maximum.reduce([p.mask(lambda dr, k=k: draw(dr, sx * k, sy * k + 4)) for k in (4, 9, 14)])
    # The sand has drifted over its shaft here and there.
    over = (p.fbm(46, 30, 402, 2) > 0.69) & (np.hypot(p.x - cx, p.y - cy) > big * 1.9)
    p.shade_by(shade * (1 - body) * 0.85 * (~over))
    y0, y1 = np.nonzero(body.any(1))[0][[0, -1]] + (-2, 3)
    x0, x1 = np.nonzero(body.any(0))[0][[0, -1]] + (-2, 3)
    y0, x0 = max(y0, 0), max(x0, 0)
    inner = body[y0:y1, x0:x1].copy()
    depth = np.zeros_like(inner)
    for _ in range(27):
        depth += inner
        inner = np.minimum.reduce([inner, np.roll(inner, 1, 0), np.roll(inner, -1, 0), np.roll(inner, 1, 1), np.roll(inner, -1, 1)])
    deep = np.zeros_like(body)
    deep[y0:y1, x0:x1] = depth
    keep = p.height
    p.height = np.sqrt(np.clip(deep * (54 - deep), 0, None)) * 0.36
    lit = p.lit(0.85)
    p.height = keep
    along = p.noise(26, 2.6, 403, p.x * 0.92 + p.y * 0.38, p.y * 0.92 - p.x * 0.38)
    on = body * (~over)
    p.mix(p.ramp(0.46 + 0.42 * lit + 0.26 * (along - 0.5), c["great_wood"]), on)
    p.mix(p.look["outline"], on * ((along > 0.79) | (deep < 2.2)) * 0.85)
    # Bands of old gold round its neck, weed and barnacles below them.
    for i in (n - 4, n - 14, n - 40):
        x, y, r = path[i]
        ux, uy = path[i + 2][0] - path[i - 2][0], path[i + 2][1] - path[i - 2][1]
        z = math.hypot(ux, uy)
        off = np.abs((p.x - x) * ux / z + (p.y - y) * uy / z)
        band = on * (off < 3.0) * (np.hypot(p.x - x, p.y - y) < r + 3)
        p.mix(p.ramp(0.5 + 0.45 * lit, c["gold"]), band)
        p.mix(p.look["outline"], band * (off > 2.2))
    p.mix(p.ramp(p.noise(3, 2, 404), c["weed"]), on * (p.fbm(20, 14, 405, 3) > 0.63) * 0.95)
    # Its stone: facets, white at the heart.
    x, y = p.x - cx, p.y - cy
    s = np.maximum.reduce([np.abs(x * math.cos(k * math.pi / 4 + 0.3) + y * math.sin(k * math.pi / 4 + 0.3)) for k in range(4)])
    p.mix(p.look["outline"], (s < 17.4).astype(np.float32))
    facet = np.floor((np.arctan2(y, x) + math.pi + 0.3) / (math.pi / 4)) % 3 / 3
    p.mix(p.ramp(0.30 + 0.45 * facet + 0.45 * (s < 8) - 0.014 * (x + y), c["stone"]), (s < 15.6).astype(np.float32))


def reef(p: Paint, c: dict, sea: np.ndarray) -> None:
    """A lagoon the tide left behind an arm of reef: clear water in steps of depth, coral heads, a channel to the sea."""
    cx, cy, r = c["reef"]
    q = np.hypot((p.x - cx) / 2.05, p.y - cy) + 22 * (p.fbm(52, 34, 420, 3) - 0.5)
    way = np.abs(p.x - cx - 36 - 14 * np.sin(p.y / 17)) - 9 - 5 * p.noise(12, 12, 421)
    q = np.where(p.y > cy, np.minimum(q, r + way), q)
    q = np.where(sea, r + 40, q)
    p.mult(c["edge_dark"], smooth(r + 13, r, q) * 0.75)
    t = np.clip((r - q) / r, 0, 1)
    p.mix(p.ramp(t * 1.25 + 0.1 * (p.fbm(20, 12, 422, 2) - 0.5), c["sea"][:5], 0.2, 9), (q < r).astype(np.float32))
    nx, ny = p.x + 9 * p.noise(24, 14, 51), p.y + 6 * p.noise(24, 14, 52)
    net = np.abs(p.noise(15, 8, 423, nx, ny) - 0.5) < 0.04
    p.mix(c["net"], (q < r - 1) * net * 0.7)
    p.mix(c["foam"], (np.abs(q - r) < 1.0) * 0.9)
    rnd = random.Random(31)
    for _ in range(46):
        a = rnd.uniform(0, math.tau)
        d = r * rnd.uniform(0.55, 1.05)
        x, y, s = cx + math.cos(a) * d * 2.05, cy + math.sin(a) * d, rnd.uniform(2.5, 8)
        lump = np.hypot(p.x - x, (p.y - y) * 1.25) + 2.2 * (p.noise(4, 4, 424) - 0.5) < s
        p.shade_by(np.roll(np.roll(lump, 4, 0), 4, 1) * 0.55)
        tones = rnd.choice(c["coral"])
        p.mix(p.look["outline"], (np.hypot(p.x - x, (p.y - y) * 1.25) + 2.2 * (p.noise(4, 4, 424) - 0.5) < s + 0.9).astype(np.float32) * 0.8)
        p.mix(p.ramp(0.55 - (p.x - x + p.y - y) / (s * 3.2) + 0.5 * (p.noise(1.8, 1.8, 425) - 0.5), tones), lump.astype(np.float32))


BROKEN = ("broken_crook_lying", "broken_ring_lying", "broken_claw_lying")


def wrack(p: Paint, c: dict, sea_at: np.ndarray, wet_at: np.ndarray) -> None:
    """The lines the tides left: weed, shell, twigs and broken staffs, running along the whole shore."""
    rnd = random.Random(9)
    for n, (back, thick) in enumerate(((16, 1.0), (62, 0.55))):
        base = wet_at - back - 14 * p.noise(74, 1, 100 + n)[0]
        off = np.abs(p.y - base - 2.5 * (p.noise(8, 4, 103 + n) - 0.5))
        bits = (p.noise(3.1, 1.6, 104 + n) * 0.6 + p.noise(11, 4, 105 + n) * 0.6) > 0.55 + off * 0.055 / thick
        band = off < 9 * thick
        p.shade_by(np.roll(bits & band, 2, 0) * 0.5)
        p.mix(p.ramp(p.noise(2.2, 1.4, 107 + n), c["weed"]), (bits & band).astype(np.float32))
        draws = []
        for _ in range(int(150 * thick)):
            x = rnd.uniform(24, p.w - 24)
            y = float(base[int(x * D)]) + rnd.gauss(0, 4)
            a, l = rnd.gauss(0.0, 0.5), rnd.uniform(3, 11)
            draws.append((x, y, a, l, rnd.choice(c["wood"] + [c["shell"]])))
        for x, y, a, l, colour in draws:
            e = (x + math.cos(a) * l, y + math.sin(a) * l)
            m = p.mask(lambda dr: dr.line([(x * D, y * D), (e[0] * D, e[1] * D)], fill=255, width=2))
            p.shade_by(np.roll(m, 2, 0) * 0.6)
            p.mix(colour, m)
        for x, k, flip in c["staffs"] if n == 0 else c["old_staffs"]:
            art = Image.open(ROOT / f"content/props/{BROKEN[k]}/still@2x.png").convert("RGBA")
            if flip:
                art = art.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            p.paste(art, (x, float(base[int(x * D)]) - 3), 1.0, (2, 2))


def grass(p: Paint, colours: list[str], share, count: int, box: tuple[int, int, int, int]) -> None:
    """Blades in tufts, each leaning its own way, the lit ones last."""
    rnd = random.Random(21)
    img = Image.fromarray(np.clip(p.img, 0, 255).astype(np.uint8))
    dr = ImageDraw.Draw(img)
    spots = []
    for _ in range(count):
        x, y = rnd.uniform(box[0], box[1]), rnd.uniform(box[2], box[3])
        if share(x, y) > rnd.uniform(0.22, 1.0):
            spots.append((y, x))
    spots.sort()
    for y, x in spots:
        tone = rnd.random()
        for k in range(rnd.randint(2, 5)):
            a = -math.pi / 2 + rnd.gauss(0.25, 0.55)
            l = rnd.uniform(3, 9.5)
            colour = colours[min(int((tone * 0.75 + k * 0.08) * len(colours)), len(colours) - 1)]
            bx = x + rnd.uniform(-2, 2)
            mid = (bx + math.cos(a) * l * 0.55, y + math.sin(a) * l * 0.55)
            end = (mid[0] + math.cos(a + 0.4) * l * 0.45, mid[1] + math.sin(a + 0.4) * l * 0.4)
            dr.line([(bx * D, y * D), (mid[0] * D, mid[1] * D), (end[0] * D, end[1] * D)], fill=tuple(int(v) for v in rgb(colour)), width=1 if k else 2)
    p.img = np.asarray(img, np.float32).copy()


def canopy_shade(p: Paint, reach: float, w: int) -> np.ndarray:
    """The shade of the trees behind, as leaves: whole at the top, single fronds at its edge."""
    rnd = random.Random(33)

    def draw(dr: ImageDraw.ImageDraw) -> None:
        x = 0.0
        while x < w:
            down = reach * (0.45 + 0.75 * float(p.noise(130, 1, 120)[0][min(int(x * D), w * D - 1)]))
            dr.rectangle([x * D, 0, (x + 14) * D, down * 0.55 * D], fill=255)
            for _ in range(2):
                a = math.pi / 2 + rnd.gauss(0.45, 0.45)
                for poly in frond_shape((x + rnd.uniform(-8, 8), down * 0.4), a, down * rnd.uniform(0.5, 0.95), rnd.uniform(-0.9, 0.9), 15, rnd.uniform(11, 19)):
                    dr.polygon(poly, fill=255)
            x += 13
    return p.mask(draw)


# --- the jungle -----------------------------------------------------------------------------------


def jungle(shape: dict, look: dict, props: dict[str, list[tuple[float, float]]]) -> Image.Image:
    w, h = shape["size"]
    c = look["jungle"]
    p = Paint((w, h), look, 11)
    x, y = p.x, p.y
    paths = np.zeros_like(x)
    for area in shape["areas"]:
        if "points" in area:
            m = p.mask(lambda dr: dr.polygon([(a * D, b * D) for a, b in area["points"]], fill=255))
        else:
            (cx, cy), (rx, ry) = area["centre"], area["radii"]
            m = (np.hypot((x - cx) / rx, (y - cy) / ry) < 1).astype(np.float32)
        paths = np.maximum(paths, m)
    # Its edge soft and broken: grass runs into it.
    soft = np.asarray(Image.fromarray((paths * 255).astype(np.uint8)).resize((w // 8, h // 8), Image.Resampling.BOX).resize((w * D, h * D), Image.Resampling.BICUBIC), np.float32) / 255
    worn = smooth(0.36, 0.62, soft + 0.42 * (p.fbm(34, 24, 1, 3) - 0.5))

    p.height = 26 * p.fbm(90, 70, 2, 4) + 5 * p.fbm(17, 13, 3, 3)
    cushions = p.noise(15, 11, 4)
    p.height += 5 * smooth(0.45, 0.95, cushions) * (1 - worn) - 6 * worn
    heart = c["heart"]
    roots = root_lines(heart, props, w, h)
    root_h = np.zeros_like(x)
    img = Image.new("L", (w * D, h * D), 0)
    dr = ImageDraw.Draw(img)
    for line in roots:
        for (ax, ay, ar), (bx, by, br) in zip(line, line[1:]):
            for k in range(5):
                r = (ar + (br - ar) * k / 5) * D
                qx, qy = (ax + (bx - ax) * k / 5) * D, (ay + (by - ay) * k / 5) * D
                dr.ellipse([qx - r, qy - r, qx + r, qy + r], fill=255)
    root = np.asarray(img, np.float32) / 255
    # Round: how deep inside the root a pixel lies.
    inner = root.copy()
    depth = np.zeros_like(x)
    for _ in range(9):
        inner = np.minimum.reduce([inner, np.roll(inner, 1, 0), np.roll(inner, -1, 0), np.roll(inner, 1, 1), np.roll(inner, -1, 1)])
        depth += inner
    root_h = np.sqrt(np.clip(depth, 0, 9)) * 1.5
    light = p.lit(0.55)
    tone = 0.42 + 0.34 * light + 0.32 * (p.fbm(110, 80, 7, 3) - 0.5)
    fx, fy, fr = c["bright_at"]
    pool = np.exp(-(((x - fx) / fr) ** 2 + ((y - fy) / (fr * 0.72)) ** 2))
    tone += c["bright"] * (pool - 0.3)
    p.img = p.ramp(tone, c["moss"])
    p.mix(p.ramp(tone + 0.08 * (p.noise(5, 4, 8) - 0.5), c["earth"]), worn)
    # Fallen leaves, thickest beside the ways.
    litter(p, c["leaves"], worn, 2600)
    # Standing water on the way, the canopy's gaps in it.
    q = p.fbm(64, 34, 12, 3) + 0.18 * worn
    water = (q > c["puddles"]) & (root < 0.5) & (np.hypot(x - heart[0], y - heart[1]) > 46)
    rim = (q > c["puddles"] - 0.014) & ~water
    p.mult(look["cast"], rim * 0.55)
    p.mix(p.ramp(0.25 + 0.6 * (q - c["puddles"]) / 0.08, c["pool"]), water.astype(np.float32))
    p.mix(c["pool_sky"], water * (p.fbm(28, 6, 13, 2) > 0.66) * 0.7)
    # The roots: all of them run in to the heart.
    p.shade_by(np.maximum(np.roll(np.roll(root, 6, 0), 5, 1), np.roll(np.roll(root, 3, 0), 2, 1)) * 0.7 * (1 - root))
    keep = p.height
    p.height = root_h
    bark = 0.45 + 0.42 * p.lit(0.8) + 0.25 * (p.noise(4, 3, 15) - 0.5)
    p.height = keep
    p.mix(p.ramp(bark, c["bark"]), root)
    edge = root * (depth < 1.2)
    p.mix(look["outline"], edge * 0.8)
    p.mix(p.ramp(0.5 + 0.8 * light, c["moss"]), root * (p.fbm(22, 16, 16, 3) > 0.56) * (depth > 1) * 0.9)
    stump(p, c, heart)
    grass(p, c["grass"], lambda gx, gy: float((1 - worn[int(gy * D), int(gx * D)]) * (0.35 + 1.1 * (cushions[int(gy * D), int(gx * D)] > 0.62)) * (1 - root[int(gy * D), int(gx * D)])), 4200, (34, w - 34, 34, h - 34))
    for px, py, k, flip in c["staffs"]:
        art = Image.open(ROOT / f"content/props/{BROKEN[k]}/still@2x.png").convert("RGBA")
        p.paste(art.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if flip else art, (px, py), 0.95, (2, 2))
    fungi(p, c)
    for kind in ("great_trunk", "palm"):
        art = Image.open(ROOT / f"content/props/{kind}/still@2x.png")
        for foot in props.get(kind, ()):
            p.shade_by(p.cast(art, (foot[0], foot[1] + 2), 0.75, 0.8))
    # Under the thickets it is dark, so their wall stands on something.
    dark = np.zeros_like(x)
    for tx, ty in props.get("thicket", ()):
        dark = np.maximum(dark, smooth(1.0, 0.35, np.hypot((x - tx - 7) / 34, (y - ty + 4) / 25)))
    p.mult(look["cast"], (dark > 0.25 + 0.4 * p.noise(6, 5, 18)) * 0.62)
    p.mult(look["cast"], smooth(0.36, 0.0, pool) * c.get("gloom", 0.4))
    if c.get("flecks"):
        flecks(p, c, pool)
    return p.picture()


def root_lines(heart, props, w, h) -> list[list[tuple[float, float, float]]]:
    rnd = random.Random(4)
    lines: list[list[tuple[float, float, float]]] = []

    def grow(x, y, a, r, left, wander, fork) -> None:
        line = [(x, y, r)]
        while left > 0 and r > 0.8 and 20 < x < w - 20 and 20 < y < h - 20:
            a += rnd.gauss(0, wander)
            x, y = x + math.cos(a) * 7, y + math.sin(a) * 7
            r *= 0.965
            left -= 7
            line.append((x, y, r))
            if rnd.random() < fork and r > 1.8:
                grow(x, y, a + rnd.choice((-1, 1)) * rnd.uniform(0.4, 0.8), r * 0.62, left * 0.6, wander, fork * 0.5)
        lines.append(line)

    for i in range(11):
        a = i * math.tau / 11 + rnd.uniform(-0.15, 0.15)
        grow(heart[0] + math.cos(a) * 24, heart[1] + math.sin(a) * 18, a, rnd.uniform(4.2, 6.6), rnd.uniform(150, 330), 0.13, 0.075)
    for tx, ty in props.get("great_trunk", ()):
        for i in range(6):
            a = 0.15 + i * (math.pi - 0.3) / 5
            grow(tx + math.cos(a) * 16, ty + 2 + math.sin(a) * 5, a, 5.0, rnd.uniform(50, 120), 0.18, 0.09)
    return lines


def stump(p: Paint, c: dict, at: tuple[float, float]) -> None:
    """The heart of it all: the root of one great staff that took, worn flat, its rings and its sleeping stone."""
    x, y = p.x - at[0], p.y - at[1]
    turn = np.arctan2(y * 1.25, x)
    r = np.hypot(x, y * 1.25) + 2.2 * np.sin(turn * 7 + 1) + 3.0 * (p.noise(9, 8, 19) - 0.5)
    p.shade_by(smooth(44, 30, np.hypot(x - 5, (y - 6) * 1.25)) * 0.8)
    bark = r < 35
    p.mix(p.look["outline"], bark.astype(np.float32))
    p.mix(p.ramp(0.35 - 0.012 * (x + y) + 0.4 * (p.noise(3, 3, 20) - 0.5), c["bark"]), (r < 33.6).astype(np.float32))
    top = r < 27.5
    rings = np.sin(r * 1.55 + 2.0 * p.noise(12, 12, 22))
    p.mix(p.look["outline"], (r < 28.6).astype(np.float32) * 0.9)
    p.mix(p.ramp(0.56 + 0.17 * rings - 0.006 * (x + y), c["heartwood"]), top.astype(np.float32))
    crack = (np.abs(np.sin(turn * 2.5 + 0.6 * np.sin(r / 5))) < 0.045) & (r > 11)
    p.mix(p.look["outline"], (top & crack) * 0.8)
    s = np.maximum.reduce([np.abs(x * math.cos(k * math.pi / 3 + 0.2) + y * 1.2 * math.sin(k * math.pi / 3 + 0.2)) for k in range(3)])
    glow = s < 8.4
    p.mix(p.look["outline"], (s < 10.2).astype(np.float32))
    facet = np.floor((turn + math.pi + 0.2) / (math.pi / 3)) % 3 / 3
    r = s
    p.mix(p.ramp(0.35 + 0.5 * facet + 0.3 * (r < 4) - 0.02 * (x + y), c["stone"]), glow.astype(np.float32))


def litter(p: Paint, colours: list[str], worn: np.ndarray, count: int) -> None:
    rnd = random.Random(8)
    img = Image.fromarray(np.clip(p.img, 0, 255).astype(np.uint8))
    dr = ImageDraw.Draw(img)
    dark = tuple(int(v) for v in rgb(p.look["outline"]))
    clump = p.fbm(60, 44, 24, 2)
    for _ in range(count):
        x, y = rnd.uniform(30, p.w - 30), rnd.uniform(30, p.h - 30)
        i, j = int(y * D), int(x * D)
        near = 1 - abs(float(worn[i, j]) - 0.5) * 1.3
        if rnd.random() > near * 0.5 + (0.75 if clump[i, j] > 0.56 else 0.05):
            continue
        a, l = rnd.uniform(0, math.tau), rnd.uniform(2.6, 6.5)
        shape = leaf_shape((x, y), a, l, l * 0.24)
        dr.polygon([(u + 1, v + 2) for u, v in shape], fill=dark)
        dr.polygon(shape, fill=tuple(int(v) for v in rgb(rnd.choice(colours))))
    p.img = np.asarray(img, np.float32).copy()


def fungi(p: Paint, c: dict) -> None:
    rnd = random.Random(14)
    dark, base, light = c["fungus"]
    for px, py, n in c["fungi"]:
        for _ in range(n):
            x, y, r = px + rnd.gauss(0, 9), py + rnd.gauss(0, 6), rnd.uniform(1.3, 3.6)
            q = np.hypot(p.x - x, (p.y - y) * 1.35)
            p.mult(p.look["cast"], (np.hypot(p.x - x - 1, (p.y - y - 2.2) * 1.35) < r) * 0.7)
            p.mix(dark, (q < r + 0.6).astype(np.float32))
            p.mix(base, (q < r).astype(np.float32))
            p.mix(light, (np.hypot(p.x - x + r * 0.3, p.y - y + r * 0.35) < r * 0.45).astype(np.float32))


def flecks(p: Paint, c: dict, pool: np.ndarray) -> None:
    """The sun through the leaves: hard bright patches cut by leaf edges, close together in the gap."""
    rnd = random.Random(6)
    holes = (p.fbm(40, 30, 200, 2) + 0.55 * pool > c["flecks"])

    def leaves(dr: ImageDraw.ImageDraw) -> None:
        for _ in range(420):
            x, y = rnd.uniform(0, p.w), rnd.uniform(0, p.h)
            if rnd.random() < 0.5:
                for poly in frond_shape((x, y), rnd.uniform(0, math.tau), rnd.uniform(36, 70), rnd.uniform(-0.9, 0.9), 13, rnd.uniform(9, 15)):
                    dr.polygon(poly, fill=255)
            else:
                l = rnd.uniform(18, 34)
                dr.polygon(leaf_shape((x, y), rnd.uniform(0, math.tau), l, l * 0.24, 1), fill=255)
    lit = holes * (1 - p.mask(leaves))
    p.img = np.where(lit[..., None] > 0.5, np.minimum(p.img * rgb(c["sun"]) / 165 + 8, 255), p.img)


# --- what stands in front ---------------------------------------------------------------------------


MARGIN = 80


def fringe(shape: dict, look: dict, c: dict, sockets: list[tuple[float, float]]) -> Image.Image:
    """Leaves in front of it all round the room's edge, black against it: the depth the flat floor has not."""
    w, h = shape["size"]
    img = Image.new("RGBA", ((w + 2 * MARGIN) * D, (h + 2 * MARGIN) * D), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    rnd = random.Random(12)
    sides = c["fringe"]
    for layer, (colour, vein) in enumerate(look["front"]):
        spots = []
        for side, (reach, step) in sides.items():
            long = w if side in "ns" else h
            at = -30.0
            while at < long + 30:
                at += step * rnd.uniform(0.6, 1.4)
                off = 6 + 20 * (2 - layer) / 2 - rnd.uniform(0, 22)
                spot, turn = {
                    "n": ((at, 20 - off), math.pi / 2), "s": ((at, h - 14 + off), -math.pi / 2),
                    "w": ((18 - off, at), 0.0), "e": ((w - 18 + off, at), math.pi),
                }[side]
                spots.append((spot, turn, reach))
        rnd.shuffle(spots)
        for (x, y), turn, reach in spots:
            if any(math.hypot(x - sx, y - sy) < 74 for sx, sy in sockets):
                continue
            a = turn + rnd.gauss(0, 0.55)
            long = reach * rnd.uniform(0.6, 1.15) * (1.15 - 0.15 * layer)
            fill, ribs = tuple(int(v) for v in rgb(colour)) + (255,), tuple(int(v) for v in rgb(vein)) + (255,)
            o = lambda q: [(u + MARGIN * D, v + MARGIN * D) for u, v in q]  # noqa: E731
            if rnd.random() < c.get("palmy", 0.5):
                polys = frond_shape((x, y), a, long * 1.25, rnd.uniform(-0.8, 0.8), 15, long * 0.30)
                for poly in polys[:-1]:
                    dr.polygon(o(poly), fill=fill)
                dr.line(o(polys[-1]), fill=ribs, width=2)
            else:
                dr.polygon(o(leaf_shape((x, y), a, long, long * 0.27, rnd.randint(0, 1))), fill=fill)
                dr.line(o([(x * D, y * D), ((x + math.cos(a) * long * 0.92) * D, (y + math.sin(a) * long * 0.92) * D)]), fill=ribs, width=2)
    return img


def thicket(look: dict, seed: int) -> Image.Image:
    """A thicket's five frames, the last the grown one: a wild tangle with a dark heart, no two leaves of a size, big
    fronds and shoots breaking out of its crown, its foot ragged on the ground."""
    c = look["thicket"]
    fw, fh = 72, 80
    ink = lambda k: tuple(int(q) for q in rgb(c[min(max(k, 0), len(c) - 1)])) + (255,)  # noqa: E731
    strip = Image.new("RGBA", (fw * D * 5, fh * D), (0, 0, 0, 0))
    mid = fw / 2
    for f, grown in enumerate((0.42, 0.58, 0.74, 0.88, 1.0)):
        rnd = random.Random(seed)
        img = Image.new("RGBA", (fw * D, fh * D), (0, 0, 0, 0))
        dr = ImageDraw.Draw(img)

        def blade(x: float, y: float, a: float, l: float, wide: float, k: int, cut: int = 0) -> None:
            dr.polygon(leaf_shape((x, y), a, l, l * wide, cut), fill=ink(k), outline=ink(0))
            dr.line([(x * D, y * D), ((x + math.cos(a) * l * 0.85) * D, (y + math.sin(a) * l * 0.85) * D)], fill=ink(k + 1), width=1)

        # Fronds behind, over its crown.
        for _ in range(3):
            a, l = -math.pi / 2 + rnd.uniform(-1.0, 1.0), rnd.uniform(22, 34) * grown
            for poly in frond_shape((mid + rnd.uniform(-9, 9), fh - 8 - 26 * grown), a, l, rnd.uniform(-1.1, 1.1), 11, 8.5 * grown):
                dr.polygon(poly, fill=ink(2))
        # Its heart, and stalks standing in it.
        heart = [(mid + math.cos(t) * (16.5 + rnd.uniform(-2, 2)), fh - 5 - 19 * grown + math.sin(t) * 19 * grown) for t in (i * math.tau / 16 for i in range(16))]
        dr.polygon([(x * D, min(y, fh - 4) * D) for x, y in heart], fill=ink(0))
        for _ in range(6):
            x = mid + rnd.uniform(-14, 14)
            dr.line([(x * D, (fh - 3) * D), ((x + rnd.uniform(-5, 5)) * D, (fh - 26 * grown) * D)], fill=ink(1), width=3)
        leaves = []
        for _ in range(62):
            u, v = rnd.uniform(-1, 1), rnd.random() ** 0.85
            tall = 44 * (1 - 0.35 * abs(u) ** 2)
            leaves.append((v + rnd.uniform(-0.25, 0.25), mid + u * 16.5 * (1 - 0.15 * v), fh - 8 - v * tall * grown, u, v))
        leaves.sort(key=lambda q: q[0])
        for _, x, y, u, v in leaves:
            a = -math.pi / 2 + u * 1.5 + rnd.gauss(0, 0.6)
            if v < 0.16:
                a = math.pi / 2 - u * 1.2 + rnd.gauss(0, 0.4)
            l = (rnd.uniform(6, 11) if rnd.random() < 0.6 else rnd.uniform(13, 21)) * (0.65 + 0.35 * grown)
            if a > 0 and y + math.sin(a) * l > fh - 1:
                l = max((fh - 1 - y) / max(math.sin(a), 0.2), 3)
            k = 1 + int(min(max(v * 1.02 - 0.18 * u + rnd.gauss(-0.03, 0.13), 0), 0.99) * (len(c) - 2))
            blade(x, y, a, l, rnd.choice((0.18, 0.24, 0.33)), k, rnd.randint(0, 3) == 0)
        # A creeper hanging down its face.
        x, y = mid + rnd.uniform(-10, 10), fh - 40 * grown
        for _ in range(int(9 * grown)):
            nx, ny = x + rnd.gauss(0, 1.7), y + 3.2
            dr.line([(x * D, y * D), (nx * D, ny * D)], fill=ink(1), width=3)
            dr.line([(x * D, y * D), (nx * D, ny * D)], fill=ink(3), width=1)
            x, y = nx, ny
        a = np.asarray(img)[..., 3] > 0
        near = a | np.roll(a, 1, 0) | np.roll(a, -1, 0) | np.roll(a, 1, 1) | np.roll(a, -1, 1)
        out = np.asarray(img).copy()
        out[near & ~a] = (*[int(q) for q in rgb(look["outline"])], 255)
        strip.paste(Image.fromarray(out), (f * fw * D, 0))
    return strip


def recolour(look: dict, ref: str) -> None:
    """The place's plants, rocks and trunks in the look's own colours: a shade for a shade, the drawing kept."""
    was_ = {"Leaf": ("#2f4022", "#5b7233", "#a0ad55"), "Wood": ("#3d2a2e", "#7a4a35", "#b27a4a"), "Stone": ("#2b2840", "#4a4663", "#7a7694")}
    for name in ("palm/still", "palm/still_b", "great_trunk/still", "fern/still", "broad_leaves/still", "beach_rock/still", "beach_rock/still_b"):
        path = ROOT / f"content/props/{name}@2x.png"
        raw = subprocess.run(["git", "show", f"{ref}:{path.relative_to(ROOT)}"], cwd=ROOT, check=True, capture_output=True).stdout
        a = np.asarray(Image.open(io.BytesIO(raw)).convert("RGBA")).copy()
        old = a.copy()
        for material, shades in was_.items():
            for one, other in zip(shades, look["props"].get(material, shades)):
                hit = np.all(np.abs(old[..., :3].astype(int) - rgb(one).astype(int)) < 6, axis=-1)
                a[hit, :3] = rgb(other)
        Image.fromarray(a).save(path, optimize=True)


# --- the data ------------------------------------------------------------------------------------------


def was(ref: str, path: Path) -> str:
    return subprocess.run(["git", "show", f"{ref}:{path.relative_to(ROOT)}"], cwd=ROOT, check=True, capture_output=True, text=True).stdout


def props_of(scene: str) -> dict[str, list[tuple[float, float]]]:
    found: dict[str, list[tuple[float, float]]] = {}
    for at, name in re.findall(r'parent="Props"\]\nposition = Vector2\(([^)]*)\)\nscript = [^\n]*\nprop = ExtResource\("(\w+)"\)', scene):
        x, y = at.split(",")
        found.setdefault(name, []).append((float(x), float(y)))
    return found


def write_import(path: Path) -> None:
    """Imported as any other lying picture is, with no uid of its own yet."""
    other = (SHORE / "lying/ripples@2x.png.import").read_text()
    other = re.sub(r'^uid=.*\n', "", other, flags=re.M)
    other = other.replace("content/rooms/shore/lying/ripples@2x.png", str(path.relative_to(ROOT)))
    other = re.sub(r'ripples@2x\.png-[0-9a-f]+', f"{path.name}-{'0' * 32}", other)
    Path(f"{path}.import").write_text(other)


def room(name: str, look: dict, part: str, ref: str) -> None:
    folder = SHORE / name
    c = look[part]
    shape = json.loads(was(ref, folder / f"{name}.shape.json"))
    scene = was(ref, folder / f"{name}.tscn")
    for prop, spots in c.get("moved", {}).items():
        scene = re.sub(rf'(\[node name="{prop}" [^\n]*\n)position = Vector2\([^)]*\)', rf"\1position = Vector2({spots[0]}, {spots[1]})", scene)
    for prop in c.get("gone", ()):
        scene = re.sub(rf'\[node name="{prop}" [^\n]*\n(?:[^\[\n][^\n]*\n)*\n', "", scene)
    props = props_of(scene)
    sockets = [tuple(float(v) for v in at.split(",")) for at in re.findall(r'\[node name="Socket(?:West|East|North|South)"[^\n]*\nposition = Vector2\(([^)]*)\)', scene)]
    w, h = shape["size"]
    dist = None
    if part == "beach":
        floor, dist = beach(shape, look, props)
    else:
        floor = jungle(shape, look, props)
    pictures = {"painting": floor, "front": fringe(shape, look, c, sockets).quantize(16)}
    if dist is not None:
        pictures["sea"] = sea_map(name, dist, w, h)
    for kind, image in pictures.items():
        path = folder / f"{kind}{'' if kind == 'sea' else '@2x'}.png"
        image.save(path, optimize=True)
        write_import(path)
    (folder / "assets.json").write_text(json.dumps({"assets": [{
        "path": f"content/rooms/shore/{name}/{kind}{'' if kind == 'sea' else '@2x'}.png", "origin": "ai", "author": "Claude", "license": "CC-BY-SA-4.0",
        "tool": "tools/shore_look.py (a prototype of the shore's look round)", "prompt": f"{look['about']} The room's {kind}, drawn by rules from its shape file.", "tier": "good",
    } for kind in pictures]}, indent="\t") + "\n")

    # The scene: what lay on the floor becomes the painting; the surf, the lights and the leaves in front are added.
    scene = re.sub(r'(?:\[node name="[^"]*" type="Sprite2D" parent="Lying"[^\n]*\n(?:[^\[\n][^\n]*\n)*\n)', "", scene)
    scene = re.sub(r'\[node name="(?:Sun|Beam)\d*"[^\n]*\n(?:[^\[\n][^\n]*\n)*\n', "", scene)
    head = [f'[ext_resource type="Texture2D" path="res://content/rooms/shore/{name}/{kind}{"" if kind == "sea" else "@2x"}.png" id="look_{kind}"]' for kind in pictures]
    subs, decor = [], []
    if dist is not None:
        head.append('[ext_resource type="Shader" path="res://content/rooms/shore/surf.gdshader" id="surf"]')
        s = c["surf"]
        lines = ['[sub_resource type="ShaderMaterial" id="surf_look"]', 'shader = ExtResource("surf")', f"shader_parameter/room = Vector2({w}, {h})"]
        lines += [f"shader_parameter/{k} = {colour(v) if isinstance(v, str) else v}" for k, v in s.items()]
        subs.append("\n".join(lines))
        decor.append(f'[node name="Surf" type="Sprite2D" parent="Decor"]\nz_index = -1\ntexture_filter = 2\nmaterial = SubResource("surf_look")\nposition = Vector2({w / 2:g}, {(h + FALLS) / 2:g})\ntexture = ExtResource("look_sea")')
    for n, (x, y, tint, reach, strength, flicker) in enumerate(c["lights"]):
        decor.append(f'[node name="LookLight{n}" type="Marker2D" parent="Decor" groups=["light_spot"]]\nposition = Vector2({x}, {y})\nmetadata/light_tint = {colour(tint)}\nmetadata/light_reach = {float(reach)}\nmetadata/light_strength = {strength}\nmetadata/light_flicker = {flicker}')
    if c.get("shafts"):
        head.append('[ext_resource type="Shader" path="res://content/rooms/shore/shafts.gdshader" id="shafts"]')
        s = c["shafts"]
        subs.append("\n".join(['[sub_resource type="ShaderMaterial" id="shafts_look"]', 'shader = ExtResource("shafts")', f"shader_parameter/room = Vector2({w}, {h})"] + [f"shader_parameter/{k} = {colour(v) if isinstance(v, str) else v}" for k, v in s.items()]))
        decor.append(f'[node name="Shafts" type="Sprite2D" parent="Decor"]\nz_index = 15\nmaterial = SubResource("shafts_look")\nposition = Vector2({w / 2:g}, {h / 2:g})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("look_painting")')
    decor.append(f'[node name="Front" type="Sprite2D" parent="Decor"]\nz_index = 14\ntexture_filter = 1\nposition = Vector2({w / 2:g}, {h / 2:g})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("look_front")')
    lying = f'[node name="Painting" type="Sprite2D" parent="Lying" groups=["on_floor"]]\ntexture_filter = 1\nposition = Vector2({w / 2:g}, {h / 2:g})\nscale = Vector2(0.5, 0.5)\ntexture = ExtResource("look_painting")'
    if 'name="Lying"' not in scene:
        decor.append('[node name="Lying" type="Node2D" parent="."]\nz_index = -2')
    first, rest = scene.split("\n\n", 1)
    at = rest.index("[node ")
    cut = max(rest.rfind("[ext_resource", 0, at), 0)
    cut = rest.index("\n", cut) + 1
    rest = rest[:cut] + "\n".join(head) + "\n" + "".join(f"\n{sub}\n" for sub in subs) + rest[cut:]
    mark = '[node name="Decor" type="Node2D" parent="."]\n\n'
    rest = rest.replace(mark, mark + "\n\n".join(decor + ([lying] if 'name="Lying"' not in scene else [])) + "\n\n")
    if 'name="Lying"' in scene:
        rest = re.sub(r'(\[node name="Lying" [^\n]*\n(?:[^\[\n][^\n]*\n)*\n)', lambda m: m.group(1) + lying + "\n\n", rest)
    (folder / f"{name}.tscn").write_text(first + "\n\n" + rest)

    # The room's own light, air and mist.
    text = was(ref, folder / f"{name}.tres")
    for key, value in c["room"].items():
        text = re.sub(rf"^{key} = .*\n", "", text, flags=re.M)
        text = text.rstrip("\n") + f"\n{key} = {value}\n"
    extra = [f'[ext_resource type="Resource" path="res://content/rooms/shore/{f}" id="look_{i}"]' for i, f in (("air", c["air_file"]), ("mist", c["mist_file"]), ("storm", c.get("storm_file"))) if f]
    text = re.sub(r'^air = .*\n|^mist = .*\n|^weather = .*\n', "", text, flags=re.M)
    at = text.rfind("[ext_resource")
    at = text.index("\n", at) + 1
    text = text[:at] + "".join(e + "\n" for e in extra) + text[at:]
    for key, i, f in (("air", "air", c["air_file"]), ("mist", "mist", c["mist_file"]), ("weather", "storm", c.get("storm_file"))):
        if f:
            text += f'{key} = ExtResource("look_{i}")\n'
    (folder / f"{name}.tres").write_text(text)


FALLS = 64


def sea_map(name: str, dist: np.ndarray, w: int, h: int) -> Image.Image:
    """What the surf's shader reads, a texel a world pixel: how far out to sea, the floor, how far under its lip."""
    out = np.zeros((h + FALLS, w, 3), np.uint8)
    out[:h, :, 0] = (dist[::D, ::D] * 255).astype(np.uint8)
    floor = np.asarray(Image.open(ROOT / f"art/grounds/{name}/{name}_ground_floor@2x.png").convert("RGBA"))[..., 3]
    out[:h, :, 1] = floor[::D, ::D]
    for x in range(w):
        solid = np.nonzero(out[:, x, 1] > 127)[0]
        if len(solid) and 40 < x < w - 40:
            under = np.arange(h + FALLS) - solid[-1]
            out[:, x, 2] = np.clip(under, 0, 255)
    return Image.fromarray(out)


def colour(h: str) -> str:
    return "Color(%.3f, %.3f, %.3f, 1)" % tuple(rgb(h) / 255)


def resources(look: dict) -> None:
    for other in LOOKS.values():
        for name in other["files"]:
            (SHORE / name).unlink(missing_ok=True)
    for name, (script, fields) in look["files"].items():
        body = "\n".join(f"{k} = {v}" for k, v in fields.items())
        (SHORE / name).write_text(f'[gd_resource type="Resource" script_class="{script[1]}" format=3]\n\n[ext_resource type="Script" path="res://core/base/{script[0]}" id="base"]\n\n[resource]\nscript = ExtResource("base")\n{body}\n')


def waters(look: dict) -> None:
    """The tide's wave and the wide soaked sheet in the look's sea."""
    three = look["wave"]
    path = ROOT / "gameplay/feel/tides.gd"
    path.write_text(re.sub(r'const SEA: PackedColorArray = .*', "const SEA: PackedColorArray = [%s]" % ", ".join(f'Color("{c}")' for c in three), path.read_text()))
    path = ROOT / "gameplay/feel/cover_flat.gdshader"
    text = path.read_text()
    for name, c in (("SHEET", three[1]), ("SHEET_LIGHT", three[2])):
        text = re.sub(rf"const vec3 {name} = .*", "const vec3 %s = vec3(%.3f, %.3f, %.3f);" % (name, *(rgb(c) / 255)), text)
    path.write_text(text)


def thickets(look: dict, ref: str) -> None:
    folder = ROOT / "content/props/thicket"
    names = ("thick", "thick_b", "thick_c")
    for n, name in enumerate(names):
        path = folder / f"{name}@2x.png"
        thicket(look, 3 + n * 4).save(path, optimize=True)
        if n:
            source = (folder / "thick@2x.png.import").read_text()
            source = re.sub(r'^uid=.*\n', "", source, flags=re.M).replace("thick@2x.png", f"{name}@2x.png")
            Path(f"{path}.import").write_text(re.sub(r'(@2x\.png-)[0-9a-f]+', rf"\g<1>{str(n) * 32}", source))
    text = was(ref, folder / "thicket.tres")
    line = '[ext_resource type="Texture2D" path="res://content/props/thicket/thick@2x.png" id="thick"]'
    text = text.replace(line, line + "".join(f'\n[ext_resource type="Texture2D" path="res://content/props/thicket/{n}@2x.png" id="{n}"]' for n in names[1:]))
    text = text.replace('texture = ExtResource("thick")\n', 'texture = ExtResource("thick")\nothers = Array[Texture2D]([ExtResource("thick_b"), ExtResource("thick_c")])\n')
    (folder / "thicket.tres").write_text(text)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("look", choices=list(LOOKS))
    parser.add_argument("--base", default="origin/main")
    parser.add_argument("--only", default="")
    args = parser.parse_args()
    look = LOOKS[args.look]
    if args.only in ("", "beach"):
        resources(look)
        thickets(look, args.base)
        recolour(look, args.base)
        waters(look)
    for name, part in (("shore_long", "beach"), ("jungle_ring", "jungle")):
        if args.only in ("", part):
            room(name, look, part, args.base)


if __name__ == "__main__":
    main()
