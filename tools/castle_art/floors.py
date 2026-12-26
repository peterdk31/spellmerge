# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The castle's floors, in pieces a room lays side by side: each goes on into itself, so a room laid mirrored (its
pieces moved, never flipped) still joins."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .kit import RED, Sheet, apart, chance, hx, noise, ramp

# A chequer's square (art pixels), and the squares of a piece: an even number, so the next piece goes on.
SQUARE, SQUARES = 104, 4
DUST = ramp("#33272c", "#3e3034", "#493a3c", "#564647")
GOLD = ramp("#4a3018", "#7a5324", "#a87a34")


def marble(seed: int) -> Sheet:
    """Four by four squares of marble, red-brown and near black, veined and worn."""
    wide = SQUARE * SQUARES
    sheet = Sheet(wide, wide)
    xx, yy = sheet.xx, sheet.yy
    column, row = np.floor(xx / SQUARE), np.floor(yy / SQUARE)
    pale = np.mod(column + row, 2) > 0
    dark = ramp("#170f16", "#1d131b", "#251822", "#30202a")
    light = ramp("#3a262a", "#452e30", "#523838", "#624542")
    vein = np.abs(noise(wide, wide, 90, seed, 3) - 0.5) * 7
    grain = noise(wide, wide, 14, seed + 1)
    tone = np.clip((0.55 + chance(column, row, np.full_like(row, seed)) * 1.2 + np.clip(1 - vein * 2.4, 0, 1) * 1.5 + (grain - 0.5) * 0.5).astype(int), 0, 3)
    sheet.put(np.ones_like(pale), np.where(pale[..., None], light[tone], dark[tone]))
    along, down = np.mod(xx, SQUARE), np.mod(yy, SQUARE)
    sheet.times((down >= 2) & (down < 3.2) | (along >= 2) & (along < 3.2), 1.2)
    sheet.put((along < 2) | (down < 2), hx("#0f090e"))
    # A corner knocked off here and there.
    worn = noise(wide, wide, 9, seed + 2)
    corner = np.minimum(along, SQUARE - along) + np.minimum(down, SQUARE - down) + (worn - 0.5) * 12
    sheet.put((corner < 13) & (chance(np.round(xx / SQUARE), np.round(yy / SQUARE), np.full_like(row, seed + 5)) > 0.72), hx("#0f090e"))
    return sheet


def marble_row(seed: int) -> Sheet:
    """One row of `marble`'s squares: what is left of a hall's floor under its whole pieces."""
    whole = marble(seed)
    sheet = Sheet(whole.wide, SQUARE)
    sheet.pixels[:] = whole.pixels[:SQUARE]
    return sheet


def tiles() -> Sheet:
    """The kitchen's floor: dark red tiles laid in a bond, some greasy, a few cracked; kept calm, so who stands on it is seen."""
    tile, wide = 72, 432
    sheet = Sheet(wide, wide)
    xx, yy = sheet.xx, sheet.yy
    row = np.floor(yy / tile)
    shifted = np.mod(xx + np.mod(row, 2) * tile / 2, wide)
    column = np.floor(shifted / tile)
    along, down = np.mod(shifted, tile), np.mod(yy, tile)
    red = ramp("#35191c", "#3b1c1f", "#432122", "#4b2726")
    tone = chance(column, row) * 2.1 + noise(wide, wide, 60, 1, 3, wraps=True) * 2.0 - 0.3
    sheet.put(np.ones_like(row, bool), red[np.clip(tone.astype(int), 0, 3)])
    sheet.times((down >= 3) & (down < 4.4) | (along >= 3) & (along < 4.2), 1.1)
    crack = np.abs(along - 36 - np.abs(np.mod(down, 26) - 13) * 0.9 + (down - 36) * 0.4) < 1
    sheet.put(crack & (chance(column + 3, row) > 0.93), hx("#26120f"))
    sheet.put((along < 3) | (down < 3), hx("#221013"))
    return sheet


def runner() -> Sheet:
    """A length of the red carpet, trodden threadbare down its middle; its next length goes on from it."""
    wide, high = 416, 184
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    ones = np.ones_like(xx, bool)
    edge = np.minimum(yy, high - 1 - yy)
    pile = noise(high, wide, 5, 11, wraps=True)
    red = ramp("#48161c", "#5a1c21", "#6b2326", "#7d2d2b")
    worn = np.abs(yy - high / 2 + 10 * np.sin(xx / wide * 2 * np.pi)) + (noise(high, wide, 40, 12, 3, wraps=True) - 0.5) * 60
    tone = 1.2 + (pile - 0.5) * 1.6 + (noise(high, wide, 70, 13, 2, wraps=True) - 0.5) * 2.4
    sheet.put(ones, red[np.clip(tone.astype(int), 0, 3)])
    # A figure woven in: diamonds, one inside the other.
    u, v = np.abs(np.mod(xx, 104) - 52) / 52, np.abs(yy - high / 2) / 58
    figure = u + v
    sheet.put((np.abs(figure - 0.92) < 0.05) & (v < 1), GOLD[1])
    sheet.put((figure < 0.62) & (figure > 0.54), GOLD[0])
    sheet.put(figure < 0.2, GOLD[1])
    # Its bands of gold, frayed.
    frayed = noise(high, wide, 6, 14, wraps=True)
    sheet.put((edge >= 14) & (edge < 22) & (frayed > 0.3), GOLD[1])
    sheet.put((edge >= 14) & (edge < 16) & (frayed > 0.45), GOLD[2])
    sheet.put((edge >= 27) & (edge < 30) & (frayed > 0.4), GOLD[0])
    # Threadbare: the threads under the pile show, lying along it.
    bare = worn < 17
    threads = noise(high, wide, 5, 15, wraps=True)[:, ::1] + 0.22 * np.sin(yy * 1.6)
    sheet.put(bare, ramp("#4a2523", "#5a302a")[(threads > 0.5).astype(int)])
    sheet.put(bare & (worn > 15), hx("#38131a"))
    sheet.put((edge < 14) & (edge >= 3), ramp("#3b1218", "#48161c")[(pile > 0.5).astype(int)])
    sheet.times((yy > high - 5), 0.6)
    sheet.times((yy < 2), 1.3)
    return sheet


def runner_end() -> Sheet:
    """Where the carpet ends: its fringe, one half of it chewed."""
    wide, high = 60, 184
    sheet = Sheet(wide, high)
    xx, yy = sheet.xx, sheet.yy
    thread = np.floor(yy / 7)
    long = 14 + chance(thread) * 26
    middle = np.abs(xx - wide / 2)
    sheet.put((middle < 7), RED[1])
    sheet.put((middle < 7) & (middle > 4), GOLD[1])
    sheet.put((middle >= 7) & (middle < 7 + long * 0.55) & (np.mod(yy + (middle * 0.15), 7) < 3), GOLD[1])
    sheet.put((middle >= 7) & (middle < 7 + long * 0.55) & (np.mod(yy + (middle * 0.15), 7) < 1), GOLD[2])
    return sheet


def dust(high: int, seed: int, lies_south: bool) -> Sheet:
    """Dust along a wall, thick at the wall and swept off by a hem at its other side; its next length goes on from it."""
    wide = 416
    sheet = Sheet(wide, high)
    yy = sheet.yy
    depth = (high - 1 - yy) if lies_south else yy
    rim = high * 0.72 + (noise(high, wide, 66, seed, 3, wraps=True) - 0.5) * high * 0.62 + (noise(high, wide, 9, seed + 1, wraps=True) - 0.5) * 5
    shape = depth - rim
    deep = noise(high, wide, 50, seed + 2, 3, wraps=True) * 4.4 - 0.6 + (noise(high, wide, 4, seed + 3, wraps=True) - 0.5) * 0.7
    lies = shape < 0
    sheet.put(lies, DUST[np.clip(deep.astype(int), 0, 3)])
    # Pushed up into a ridge where the hem went by, dark under it.
    ridge = lies & (shape > -4)
    sheet.put(ridge, DUST[3] * (1.12 if not lies_south else 1.24))
    sheet.put(lies & (shape <= -4) & (shape > -8), DUST[0] * 0.92)
    # Thin, further out: grains.
    grains = noise(high, wide, 3, seed + 4, wraps=True)
    sheet.put(~lies & (shape < 26) & (grains > 0.66 + shape / 26 * 0.2), DUST[1])
    return sheet


def heap(wide: int, high: int, seed: int, colours: np.ndarray, grain: float = 0.5) -> Sheet:
    """Something fine spilt on the floor: dust in a corner, flour."""
    sheet = Sheet(wide, high)
    off = np.hypot((sheet.xx - wide / 2) / (wide / 2), (sheet.yy - high / 2) / (high / 2))
    shape = off - 0.72 + (noise(high, wide, 26, seed, 3) - 0.5) * 0.62
    lies = nd.median_filter((shape < 0).astype(np.uint8), 5) > 0
    tone = noise(high, wide, 22, seed + 1, 2) * 3.6 - 0.4 + (noise(high, wide, 3, seed + 2) - 0.5) * grain
    sheet.put(lies, colours[np.clip(tone.astype(int), 0, len(colours) - 1)])
    away = apart(lies)
    sheet.put((away < 0) & (away > -2.5), colours[-1] * 1.1)
    sheet.put((away > 0) & (off < 0.98) & (noise(high, wide, 3, seed + 3) > 0.68), colours[1])
    return sheet
