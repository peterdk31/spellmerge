# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""A part of the atlas: drawn onto a `Layer` piece by piece (its colours and the way each point
faces), then finished as a `Sprite` with its seams, its outline and the point it turns about."""

from __future__ import annotations

import math
from dataclasses import dataclass

import numpy as np

from .draw import OUTLINE, SCALE, Point, grid, grown

# How far toward the viewer a lit point of the normals atlas faces at least: 0 marks an unlit one.
MIN_FACING = 0.08


@dataclass
class Sprite:
    """A finished part: its colours, its normals as stored (see `finish`), which pixels it covers,
    and its turning point in its own pixels."""

    colour: np.ndarray
    normal: np.ndarray
    cover: np.ndarray
    origin: tuple[float, float]


class Layer:
    """A box of the picture being drawn: what is put later lies over what is there."""

    def __init__(self, x0: float, y0: float, width: float, height: float) -> None:
        self.x0, self.y0 = math.floor(x0), math.floor(y0)
        self.x, self.y = grid(self.x0, self.y0, math.ceil(width), math.ceil(height))
        shape = self.x.shape
        self.mask = np.zeros(shape, bool)
        self.colour = np.zeros(shape + (3,))
        self.normal = np.zeros(shape + (3,))
        self.normal[..., 2] = 1
        self.part = np.zeros(shape, int)
        self.unlit = np.zeros(shape, bool)

    def put(self, mask: np.ndarray, colour: np.ndarray, normal: np.ndarray | None = None,
            part: int = 0, unlit: bool = False) -> None:
        """Draws `colour` (one, or one a point) where `mask` holds. `normal`: the way it faces there
        (None: the viewer). `part`: a seam is drawn where parts of other numbers meet. `unlit`: it
        keeps its colour whatever the light."""
        self.mask |= mask
        colour = np.asarray(colour)
        self.colour[mask] = colour[mask] if colour.ndim == 3 else colour
        if normal is None:
            self.normal[mask] = (0, 0, 1)
        else:
            self.normal[mask] = normal[mask] if normal.ndim == 3 else normal
        self.part[mask] = part
        self.unlit[mask] = unlit

    def seams(self) -> np.ndarray:
        """The pixels of a lower-numbered part beside one of a higher number."""
        seams = np.zeros(self.mask.shape, bool)
        for axis in (0, 1):
            after = tuple(slice(1, None) if i == axis else slice(None) for i in range(2))
            before = tuple(slice(None, -1) if i == axis else slice(None) for i in range(2))
            both = self.mask[after] & self.mask[before]
            seams[after] |= both & (self.part[after] < self.part[before])
            seams[before] |= both & (self.part[before] < self.part[after])
        return seams

    def finish(self, origin: Point, outline: int = 2) -> Sprite:
        """The layer as a sprite turning about `origin` (layout units), its seams dark and `outline`
        pixels of outline round it."""
        colour = np.clip(self.colour, 0, 1).copy()
        lit = self.mask & ~self.unlit
        seams = self.seams()
        colour[seams] = OUTLINE
        lit &= ~seams
        cover = self.mask.copy()
        for _ in range(outline):
            edge = grown(cover) & ~cover
            colour[edge] = OUTLINE
            lit &= ~edge
            cover |= edge
        anchor = ((origin[0] - self.x0) * SCALE, (origin[1] - self.y0) * SCALE)
        return cropped(colour, self.normal, lit, cover, anchor)


def cropped(colour: np.ndarray, normal: np.ndarray, lit: np.ndarray, cover: np.ndarray,
            anchor: tuple[float, float]) -> Sprite:
    """A sprite cut to what it covers. Its normals are stored 0..1 (x and y about 0.5); z is 0 where
    a pixel is not lit."""
    rows, columns = np.where(cover)
    box = (slice(rows.min(), rows.max() + 1), slice(columns.min(), columns.max() + 1))
    stored = np.clip(normal * 0.5 + 0.5, 0, 1)
    stored[..., 2] = np.clip(normal[..., 2], MIN_FACING, 1)
    stored[~lit] = (0.5, 0.5, 0)
    origin = (float(anchor[0] - columns.min()), float(anchor[1] - rows.min()))
    return Sprite(colour[box], stored[box], cover[box], origin)
