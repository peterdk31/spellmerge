# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The wizard as he goes by behind the arches (gameplay/feel/passer.gd): too tall to be seen above his chest. In parts, one
row of a sheet: his body, a slipper; and his long shadow on the hall's floor."""
from __future__ import annotations

import numpy as np
from scipy import ndimage as nd

from .kit import BRASS, INK, IVORY, RED, ROBE_BY_CANDLE as ROBE, Sheet, capsule, hx, moved, noise, oval, polygon, ramp, shades, solid, union, wax
from .walls import HIGH

# His sheet: his body's cell, then his slipper's; where his feet's middle is in the first.
BODY_WIDE, SLIPPER_WIDE = 380, 110
MIDDLE, FLOOR = 220, 358
FLESH = ramp("#5a3028", "#97573c", "#d28e63", "#f0c390", "#ffe6b8")
BEARD = ramp("#6b5a5e", "#a5918c", "#dac6b0", "#f8e8c4")
# The light of the candle he carries on what faces it.
GLOW, WARM = hx("#f0ac54"), hx("#a8602f")


def sheet() -> Sheet:
    whole = Sheet(BODY_WIDE + SLIPPER_WIDE, HIGH)
    whole.paste(_body(), 0, 0)
    whole.paste(_slipper(), BODY_WIDE, 0)
    return whole


def _body() -> Sheet:
    him = Sheet(BODY_WIDE, HIGH)
    x = MIDDLE
    across, yy = him.xx - x, him.yy
    robe = polygon(him.xx, yy, [(x - 52, -20), (x + 58, -20), (x + 84, 120), (x + 128, 300), (x + 142, 344), (x + 110, 352), (x + 70, 338), (x + 30, 352), (x - 14, 340), (x - 52, 351), (x - 86, 338), (x - 74, 200), (x - 60, 80)])
    inside = robe < 0
    folds = np.sin((across - (yy - 60) * 0.10) / (7 + yy / 26)) * 0.5 + np.sin((across - yy * 0.22) / 31) * 0.45 - (across + 20) / 190
    him.put((robe >= 0) & (robe < 2), INK)
    him.put(inside, shades(folds * 0.62 + 0.36 + (robe > -5) * (across < 0) * 0.5, ROBE, (0.0, 0.33, 0.66, 0.98)))
    edge = nd.gaussian_filter(robe, 2)
    him.put(inside & (across < -10) & (edge > -9), WARM)
    him.put(inside & (across < -10) & (robe > -4), GLOW)
    # Its hem, grey with the hall's dust, and gold thread over it, half of it pulled.
    hem = inside & (robe > -13) & (yy > 300)
    him.pixels[hem, :3] = him.pixels[hem, :3] * 0.5 + np.array(hx("#7a6660")) * 0.42
    thread = inside & (np.abs(robe + 22) < 1.6) & (yy > 280) & (noise(HIGH, BODY_WIDE, 9, 3) > 0.42)
    him.put(thread, BRASS[2])
    # A patch, sewn on in a hurry.
    patch = polygon(him.xx, yy, [(x + 40, 236), (x + 74, 230), (x + 80, 268), (x + 44, 272)])
    him.put(patch < 0, RED[1])
    him.put((patch < 0) & (patch > -3) & (np.mod(across + yy, 7) < 3), BRASS[3])
    # His beard, down to his belt.
    beard = polygon(him.xx, yy, [(x - 62, -10), (x + 4, -10), (x - 6, 90), (x - 26, 172), (x - 46, 206), (x - 52, 160), (x - 66, 80)])
    him.put((beard >= 0) & (beard < 2), INK)
    him.put(beard < 0, shades(np.sin((across + yy * 0.18) / 4.2) * 0.35 + 0.55 - (across + 30) / 90, BEARD, (0.2, 0.5, 0.85)))
    # His arm, the candle out before him.
    sleeve = polygon(him.xx, yy, [(x + 22, 60), (x - 30, 96), (x - 104, 142), (x - 112, 164), (x - 92, 232), (x - 66, 236), (x - 30, 190), (x + 34, 150)])
    him.put((sleeve >= 0) & (sleeve < 2), INK)
    him.put(sleeve < 0, shades(np.sin((across * 0.5 + yy) / 9) * 0.4 + 0.4 - (yy - 130) / 260 + (sleeve > -5) * (across < -60) * 0.6, ROBE * 1.14, (0.05, 0.36, 0.7, 1.0)))
    him.put((sleeve < 0) & (sleeve > -4) & (across < -86), GLOW)
    hand = union([np.hypot(across + 124, yy - 156) - 11] + [capsule(across, yy, -122, 150 + i * 6, -141, 152 + i * 6, 3.6, 3) for i in range(4)], 2)
    solid(him, hand, FLESH, 6)
    solid(him, np.minimum(oval(him.xx, yy, x - 146, 146, 31, 7), np.abs(np.hypot(across + 112, yy - 152) - 8) - 2.4), BRASS, 5)
    stick(him, x - 146, 143, 38, 7, 3, True)
    return him


def _slipper() -> Sheet:
    """One slipper, its toe curled up to a bell. Its sole's middle: (60, FLOOR)."""
    shoe = Sheet(SLIPPER_WIDE, HIGH)
    x, y = 60, FLOOR
    shape = union([np.hypot((shoe.xx - x) / 2.1, shoe.yy - y + 8) - 13, capsule(shoe.xx, shoe.yy, x - 24, y - 6, x - 40, y - 14, 7, 5), capsule(shoe.xx, shoe.yy, x - 40, y - 14, x - 36, y - 30, 5, 3.5)], 4)
    solid(shoe, shape, RED, 8)
    solid(shoe, np.hypot(shoe.xx - x + 35, shoe.yy - y + 33) - 5, BRASS, 4)
    return shoe


def stick(on: Sheet, x: float, y: float, high: float, half: float, seed: int, burns: bool) -> None:
    """A candle standing at (x, y), wax run down it. `burns`: its top aglow (its flame is a piece of its own)."""
    dice = np.random.default_rng(seed)
    across = on.xx - x
    top = y - high
    here = (np.abs(across) <= half) & (on.yy <= y) & (on.yy >= top + np.sin(across * 0.9 + seed) * 1.2)
    light = 1 - ((across + half * 0.45) / half * 0.75) ** 2 - across / half * 0.18
    glow = np.clip(1 - (on.yy - top) / 30, 0, 1) * (0.45 if burns else 0.0)
    on.put(here, shades(light + glow, IVORY if burns else IVORY * 0.86, (0.1, 0.45, 0.75, 1.02), 0))
    rim = here & ~nd.binary_erosion(here, np.ones((1, 3)))
    on.put(rim & (across > 0), IVORY[0])
    on.put(rim & (across < 0), IVORY[1])
    for _ in range(int(dice.integers(2, 5))):
        run = x + dice.uniform(-half, half)
        wax(on, capsule(on.xx, on.yy, run, top + 2, run, top + dice.uniform(0.2, 0.75) * high, 1.6, 2.6), IVORY, 2.6)
    on.put((np.abs(across) <= 1) & (on.yy < top + 1) & (on.yy > top - 5), INK)
    if not burns:
        on.put((np.abs(across) <= 1) & (on.yy < top - 3) & (on.yy > top - 6), hx("#e0592f"))


def shadow() -> Sheet:
    """His shadow, long over the floor: his feet in its first row, his hat's bent tip in its last. Flat black."""
    wide, high = 300, 430
    cast = Sheet(wide, high)
    xx, yy = cast.xx, cast.yy
    x = 150.0
    body = polygon(xx, yy, [(x - 54, 0), (x + 54, 0), (x + 50, 90), (x + 36, 200), (x + 24, 246), (x - 26, 246), (x - 40, 190), (x - 52, 90)])
    head = oval(xx, yy, x - 2, 268, 24, 30)
    brim = oval(xx, yy, x, 288, 70, 9)
    hat = polygon(xx, yy, [(x - 40, 288), (x + 40, 288), (x + 26, 350), (x + 34, 392), (x + 62, 424), (x + 22, 408), (x - 6, 360)])
    arm = capsule(xx, yy, x - 30, 176, x - 96, 150, 20, 12)
    beard = polygon(xx, yy, [(x - 24, 276), (x + 14, 276), (x - 20, 190), (x - 34, 180)])
    candle = np.minimum(capsule(xx, yy, x - 104, 142, x - 104, 196, 6, 6), oval(xx, yy, x - 104, 142, 26, 6))
    flame = oval(xx, yy, x - 104, 214, 6, 13)
    whole = np.min([body, head, brim, hat, arm, beard, candle, flame], axis=0) + np.sin(yy / 11) * 1.2
    cast.put((whole < 0) & (yy >= 0), hx("#080408"))
    return cast
