#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The picture the ground's fire is read from (gameplay/feel/ground_fire.gdshader), so a screen on fire costs a few reads a
pixel and no noise is worked out there: `gameplay/feel/ground_fire.png`, a tile of SIZE x SIZE that repeats.

    python3 tools/ground_fire_art.py            # writes it
    python3 tools/ground_fire_art.py --check    # fails when it differs from what the rules draw

Red: a flame's grain, as flame.gdshaderinc's `flame_grain` mixes it, in its two scales (they stream at one speed). Green: the
slow noise that bends it. Blue and alpha: the hearths, a texel a world pixel: how hot the fire is there, and how far under
the place its hearth lies, both 0 to 1 of the fire's height (`TALL`). Python 3.10 and the standard library only.
"""

from __future__ import annotations

import argparse
import random
import struct
import sys
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "gameplay/feel/ground_fire.png"
SIZE = 256
# How far up a hearth's flame reaches (px; the shader's `tall`).
TALL = 13.0
# The hearths' noise: how many across and down the tile, and from and to where in it they burn up to full.
HEARTHS = (38, 37)
BURN = (0.46, 0.76)
# The least there is between them.
LEAST = 0.0


def noise(across: int, down: int, seed: int) -> list[list[float]]:
    """A tile of smooth noise, `across` x `down` lattice points that go on round its sides."""
    dice = random.Random(seed)
    lattice = [[dice.random() for _ in range(across)] for _ in range(down)]

    def line(count: int) -> list[tuple[int, int, float]]:
        found = []
        for at in range(SIZE):
            place = (at + 0.5) / SIZE * count
            low = int(place)
            part = place - low
            found.append((low % count, (low + 1) % count, part * part * (3 - 2 * part)))
        return found

    columns = line(across)
    rows = []
    for top, low, v in line(down):
        mixed = [a + (b - a) * v for a, b in zip(lattice[top], lattice[low])]
        rows.append([mixed[a] + (mixed[b] - mixed[a]) * u for a, b, u in columns])
    return rows


def smooth(low: float, high: float, x: float) -> float:
    x = min(max((x - low) / (high - low), 0.0), 1.0)
    return x * x * (3 - 2 * x)


def picture() -> bytes:
    big, fine, bend = noise(27, 26, 1), noise(55, 49, 2), noise(16, 16, 3)
    fed = [[LEAST + (1 - LEAST) * smooth(*BURN, x) for x in row] for row in noise(*HEARTHS, 4)]
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)
        for x in range(SIZE):
            heat, rise = max((fed[(y + up) % SIZE][x] - up / TALL, -up) for up in range(int(TALL) + 1))
            for value in (big[y][x] * 0.66 + fine[y][x] * 0.34, bend[y][x], heat, -rise / TALL):
                raw.append(min(max(round(value * 255), 0), 255))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    head = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=(__doc__ or "").splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when it differs")
    args = parser.parse_args(argv)
    data = picture()
    if not args.check:
        OUT.write_bytes(data)
    elif not OUT.exists() or OUT.read_bytes() != data:
        print(f"{OUT.relative_to(ROOT)} differs from what tools/ground_fire_art.py draws", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
