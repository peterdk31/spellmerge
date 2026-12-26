#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The slow light's patterns (core/base/slow_light.gd, gameplay/feel/slow_lights.gd): one picture that repeats
seamlessly both ways, a pattern a channel, bright where the light comes through and dark in the shade.

- **Red, branches:** boughs that fork into twigs with a few leaves, each a soft-edged stroke.
- **Green, clouds:** smooth noise, its values spread evenly, so a look's `open_from` and `open_to` are shares of
  the sky.

Every number comes from the seeds below, so the same rules draw the same picture. It needs numpy, as
tools/menu_art does.

    tools/slow_light_art.py            # writes art/vfx/slow_light.png
    tools/slow_light_art.py --check    # fails when the file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import random
import struct
import sys
import zlib
from pathlib import Path

import numpy as np

SIZE = 512
OUT = Path(__file__).resolve().parent.parent / "art/vfx/slow_light.png"
BRANCH_SEED = 9
CLOUD_SEED = 7
BOUGHS = 5
# How wide a stroke's edge runs from shade to light, in pixels: the shade is soft, as from high above.
SOFT = 7.0


class Shade:
    """How deep in the shade each pixel is (0 to 1), strokes laid over each other and round the edges."""

    def __init__(self) -> None:
        self.depth = np.zeros((SIZE, SIZE))

    def stroke(self, a: tuple[float, float], b: tuple[float, float], wide: float, leaf: bool = False) -> None:
        """A round-ended stroke from `a` to `b`, `wide` across; a `leaf` is that wide in its middle, its ends points."""
        pad = wide / 2 + SOFT
        xs = np.arange(math.floor(min(a[0], b[0]) - pad), math.ceil(max(a[0], b[0]) + pad) + 1)
        ys = np.arange(math.floor(min(a[1], b[1]) - pad), math.ceil(max(a[1], b[1]) + pad) + 1)
        dx, dy = b[0] - a[0], b[1] - a[1]
        px, py = xs[None, :] - a[0], ys[:, None] - a[1]
        along = np.clip((px * dx + py * dy) / max(dx * dx + dy * dy, 1e-6), 0.0, 1.0)
        far = np.hypot(px - along * dx, py - along * dy) - wide / 2 * (np.sin(np.pi * along) if leaf else 1.0)
        t = np.clip(0.5 - far / SOFT, 0.0, 1.0)
        at = np.ix_(ys % SIZE, xs % SIZE)
        self.depth[at] = np.maximum(self.depth[at], t * t * (3.0 - 2.0 * t))


def branches() -> np.ndarray:
    """How open the sky is under the boughs, 0 to 1."""
    dice = random.Random(BRANCH_SEED)
    shade = Shade()

    def bough(at: tuple[float, float], way: float, wide: float, left: float, grown: float = 1.0) -> None:
        while left > 0:
            to = (at[0] + math.cos(way) * 9, at[1] + math.sin(way) * 9)
            shade.stroke(at, to, wide * min(grown, 1.0))
            grown += 0.09
            at = to
            way += dice.uniform(-0.24, 0.24)
            left -= 9
            wide *= 0.965
            if wide > 1.6 and dice.random() < 0.19:
                bough(at, way + dice.choice((-1, 1)) * dice.uniform(0.5, 1.1), wide * 0.62, left * 0.6)
            if wide < 6 and dice.random() < 0.42:
                turn = way + dice.uniform(-1.6, 1.6)
                long = dice.uniform(11, 21)
                tip = (at[0] + math.cos(turn) * long, at[1] + math.sin(turn) * long)
                shade.stroke(at, tip, long * 0.6, True)

    for i in range(BOUGHS):
        start = (dice.random() * SIZE, dice.random() * SIZE)
        bough(start, dice.uniform(0.1, 0.9) + (math.pi if i % 2 else 0.0), 15.0, 430.0, 0.0)
    return 1.0 - shade.depth


def clouds() -> np.ndarray:
    """How open the sky is between the clouds, 0 to 1, every value as common as the next."""
    dice = np.random.default_rng(CLOUD_SEED)
    fx = np.fft.fftfreq(SIZE)[:, None] * SIZE
    fy = np.fft.fftfreq(SIZE)[None, :] * SIZE
    r = np.hypot(fx, fy)
    loud = np.where((r >= 2) & (r < 24), 1.0 / np.maximum(r, 1.0) ** 2.1, 0.0)
    field = np.fft.ifft2(loud * np.exp(2j * np.pi * dice.random((SIZE, SIZE)))).real
    return field.argsort(axis=None).argsort().reshape(SIZE, SIZE) / (SIZE * SIZE - 1)


def png(pixels: np.ndarray) -> bytes:
    """`pixels` (rows, columns, three bytes) as a PNG file."""

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    # Each row less the one above it, which packs the smooth clouds small.
    rows = pixels.astype(np.int16)
    above = np.vstack([np.zeros((1, SIZE, 3), np.int16), rows[:-1]])
    less = ((rows - above) % 256).astype(np.uint8)
    raw = b"".join(b"\x02" + row.tobytes() for row in less)
    head = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def draw() -> np.ndarray:
    # In steps of 4, which nothing shows and which packs smaller.
    channels = [np.round(np.clip(c, 0.0, 1.0) * 63.0) / 63.0 for c in (branches(), clouds())]
    channels.append(np.zeros((SIZE, SIZE)))
    return np.round(np.stack(channels, axis=-1) * 255.0).astype(np.uint8)


def _drawn(data: bytes) -> bytes:
    """The rows a file written by `png` holds (its packing differs between zlib versions)."""
    at, packed = 8, b""
    while at < len(data):
        size, kind = struct.unpack(">I4s", data[at : at + 8])
        if kind == b"IDAT":
            packed += data[at + 8 : at + 8 + size]
        at += size + 12
    return zlib.decompress(packed)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="fail when the file differs")
    args = parser.parse_args()
    data = png(draw())
    if args.check:
        if not OUT.exists() or _drawn(OUT.read_bytes()) != _drawn(data):
            print(f"{OUT.name} is not what tools/slow_light_art.py draws: run it")
            return 1
        return 0
    OUT.write_bytes(data)
    return 0


if __name__ == "__main__":
    sys.exit(main())
