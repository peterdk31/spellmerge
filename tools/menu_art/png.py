# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""8-bit RGB and RGBA PNGs written and read with zlib and numpy alone."""

from __future__ import annotations

import struct
import zlib

import numpy as np

SIGNATURE = b"\x89PNG\r\n\x1a\n"
# The colour type of a PNG by its bytes a pixel.
_COLOUR_TYPES = {3: 2, 4: 6}


def _paeth(left: np.ndarray, up: np.ndarray, corner: np.ndarray) -> np.ndarray:
    guess = left + up - corner
    to_left, to_up, to_corner = abs(guess - left), abs(guess - up), abs(guess - corner)
    return np.where((to_left <= to_up) & (to_left <= to_corner), left, np.where(to_up <= to_corner, up, corner))


def _filtered(pixels: np.ndarray) -> bytes:
    """The rows filtered for packing: each by the PNG filter that leaves it smallest."""
    height, width, per = pixels.shape
    rows = pixels.reshape(height, width * per).astype(np.int16)
    left = np.zeros_like(rows)
    left[:, per:] = rows[:, :-per]
    up = np.zeros_like(rows)
    up[1:] = rows[:-1]
    corner = np.zeros_like(rows)
    corner[1:, per:] = rows[:-1, :-per]
    ways = np.stack([rows, rows - left, rows - up, rows - (left + up) // 2, rows - _paeth(left, up, corner)])
    ways = (ways & 0xFF).astype(np.uint8)
    # The usual measure: the sum of the bytes read as signed.
    costs = np.abs(ways.view(np.int8).astype(np.int32)).sum(axis=2)
    best = costs.argmin(axis=0)
    out = np.empty((height, width * per + 1), np.uint8)
    out[:, 0] = best
    out[:, 1:] = ways[best, np.arange(height)]
    return out.tobytes()


def encode(pixels: np.ndarray) -> bytes:
    """A PNG of `pixels` (rows, columns, 3 or 4; uint8)."""
    height, width, per = pixels.shape
    header = struct.pack(">IIBBBBB", width, height, 8, _COLOUR_TYPES[per], 0, 0, 0)
    chunks = [(b"IHDR", header), (b"IDAT", zlib.compress(_filtered(pixels), 9)), (b"IEND", b"")]
    out = bytearray(SIGNATURE)
    for kind, data in chunks:
        out += struct.pack(">I", len(data)) + kind + data
        out += struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    return bytes(out)


def _unfiltered(kind: int, line: bytearray, above: bytes, per: int) -> None:
    """Turns a filtered row back into its bytes, in place."""
    if kind == 0:
        return
    for i in range(len(line)):
        left = line[i - per] if i >= per else 0
        up = above[i]
        if kind == 1:
            line[i] = (line[i] + left) & 0xFF
        elif kind == 2:
            line[i] = (line[i] + up) & 0xFF
        elif kind == 3:
            line[i] = (line[i] + (left + up) // 2) & 0xFF
        else:
            corner = above[i - per] if i >= per else 0
            guess = left + up - corner
            to_left, to_up, to_corner = abs(guess - left), abs(guess - up), abs(guess - corner)
            if to_left <= to_up and to_left <= to_corner:
                near = left
            else:
                near = up if to_up <= to_corner else corner
            line[i] = (line[i] + near) & 0xFF


def decode(data: bytes) -> np.ndarray:
    """The pixels (rows, columns, 3 or 4) of an 8-bit RGB or RGBA PNG that is not interlaced."""
    if not data.startswith(SIGNATURE):
        raise ValueError("not a PNG")
    at = len(SIGNATURE)
    header = b""
    packed = bytearray()
    while at < len(data):
        (length,) = struct.unpack(">I", data[at:at + 4])
        kind, body = data[at + 4:at + 8], data[at + 8:at + 8 + length]
        at += 12 + length
        if kind == b"IHDR":
            header = body
        elif kind == b"IDAT":
            packed += body
    width, height, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", header)
    pers = {value: key for key, value in _COLOUR_TYPES.items()}
    if depth != 8 or colour not in pers or interlace:
        raise ValueError("only 8-bit RGB and RGBA PNGs without interlacing are read")
    per = pers[colour]
    stride = width * per
    raw = zlib.decompress(bytes(packed))
    above = bytes(stride)
    pixels = bytearray()
    for y in range(height):
        start = y * (stride + 1)
        line = bytearray(raw[start + 1:start + 1 + stride])
        _unfiltered(raw[start], line, above, per)
        above = bytes(line)
        pixels += line
    return np.frombuffer(bytes(pixels), np.uint8).reshape(height, width, per)
