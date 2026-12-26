#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The wrecks the shore's special rooms are made of (content/rooms/README.md, "The shore's special rooms"): the rowing
boat the shop is in, its oars and its anchor, and the ship the sea carried into the jungle, its Spellmerger where the
mast stood. In content/rooms/shore/wrecks/ at 2x detail.

    python3 tools/shore_wreck_art.py [names]    # writes every file, or those named
    python3 tools/shore_wreck_art.py --check    # fails when a file differs from what the rules draw

What lies is part of the ground, as tools/shore_lying_art.py's: baked with the floor, lit from the upper left, never
turned over, no dark outline. What stands (`hull_*`) is drawn from parts, with an outline, on tools/sprite_rules.py.
Python 3.10 and the standard library only.
"""

from __future__ import annotations

import math
import random
import sys
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import graveyard_art as ga  # noqa: E402
import sprite_rules as sr  # noqa: E402
from graveyard_art import strokes  # noqa: E402
from prop_art import mound, spine  # noqa: E402
from shore_paint import RGB, ROOT, Looks, Noise, Point, Sheet, fill, leaf, rgb, run, smooth, stroke  # noqa: E402
from sprite_rules import OUTLINE, PALETTE  # noqa: E402

HERE = ROOT / "content/rooms/shore/wrecks"
# The sand's shades (tools/shore_lying_art.py) and its cool shade.
WHITE, PALE, SAND, GOLD, DEEP = (255, 246, 222), (250, 233, 198), (236, 212, 159), (214, 178, 118), (190, 150, 92)
SHADE: RGB = (62, 58, 112)
# Boards the sea and the sun had for years, dark to light; and the same gone green in the jungle.
SEA_WOOD = tuple(rgb(c) for c in ("#33262b", "#50393a", "#6d4f48", "#8a685a", "#a98672", "#c9aa90"))
SHIP_WOOD = tuple(rgb(c) for c in ("#17181a", "#2a2624", "#40372f", "#57493b", "#70604b", "#8e7d60"))
PAINT = tuple(rgb(c) for c in ("#1f4a5c", "#2f7083", "#5aa0a6"))
IRON = tuple(rgb(c) for c in ("#2b2833", "#4a4654", "#77727f"))
ROPE = tuple(rgb(c) for c in ("#7d6040", "#b08e5e", "#dcc08a"))
CLOTHS = (("#4a3036", "#6b4246", "#8a5c58"), ("#2b3f49", "#3d5a63", "#5f7f82"), ("#54412f", "#7a6040", "#9a8058"))
MOSS = tuple(rgb(c) for c in ("#1b2e22", "#2a4530", "#3f6640", "#5f8a4c", "#8db45c"))

# What stands of the ship is as green and dark as what lies of it.
_GONE_GREEN = {was: now for name, ramp in (("Wood", ("#2a2624", "#57493b", "#8e7d60")), ("Leaf", ("#1b4a34", "#46823e", "#8db45c"))) for was, now in zip(PALETTE[name], ramp)}


def grain(noise: Noise, along: float, across: float, board: int) -> int:
    """A board's shade at a place along and across it, -1, 0 or 1: long streaks of its own."""
    streak = noise.deep(along / 46.0 + board * 7.3, across / 2.6 + board * 3.1, 2)
    return -1 if streak < 0.37 else (1 if streak > 0.66 else 0)


# --- the rowing boat ----------------------------------------------------------------------------

BOAT_W, BOAT_H = 364, 200
# How it lies: a little askew, as a boat does that was dragged up and left.
LIST = math.radians(-2.4)
LONG, BEAM, RAIL = 342.0, 164.0, 13.0
# Its benches, as far from its middle as the shop's goods stand (shore_shop.tscn, 2 pixels a unit).
BENCHES = (-176.0, -80.0, 80.0, 176.0)
BENCH = 25.0


def _half(u: float) -> float:
    """Half the boat's width at the share `u` of its length, -1 its flat stern, 1 its stem."""
    if u >= 0.0:
        return BEAM * max(0.0, 1.0 - u**2.5) ** 0.72
    return BEAM * (1.0 - 0.40 * (-u) ** 2.6)


def _inside(along: float, across: float) -> float:
    """Pixels in from the boat's outline, about (below 0: off it)."""
    u = along / LONG
    if not -1.0 < u < 1.0:
        return -9.0
    half = _half(u)
    # The slope of its side says how much nearer the edge is than straight across.
    slope = (_half(min(0.999, u + 0.01)) - _half(max(-0.999, u - 0.01))) / (0.02 * LONG)
    return min((half - abs(across)) / math.hypot(1.0, slope), along + LONG)


def boat() -> Sheet:
    """A big rowing boat dragged up the beach and sunk to its rail in the sand, seen from above: its painted rail, its
    sides in strakes, its bottom boards running to the stem, four benches and a seat at each end, one board mended in
    fresh wood, sand blown in over its quarter."""
    sheet, noise, drift = Sheet(BOAT_W, BOAT_H), Noise(41), Noise(7)
    cs, sn = math.cos(LIST), math.sin(LIST)

    def place(x: float, y: float) -> tuple[float, float]:
        dx, dy = x + 0.5 - sheet.w / 2, y + 0.5 - sheet.h / 2
        return dx * cs + dy * sn, -dx * sn + dy * cs

    for y in range(sheet.h):
        for x in range(sheet.w):
            along, across = place(x, y)
            deep = _inside(along, across)
            if deep <= 0.0:
                # The noon's short shade under its lower right side, and sand banked against the other.
                if _inside(*place(x - 7, y - 9)) > 0.0:
                    sheet.put(x, y, SHADE, 118)
                elif _inside(*place(x + 7, y + 8)) > 0.0:
                    sheet.put(x, y, WHITE, 170)
                elif _inside(*place(x + 15, y + 16)) > 0.0 and drift.at(x / 40.0, y / 30.0) > 0.42:
                    sheet.put(x, y, GOLD, 90)
                continue
            u, half = along / LONG, _half(along / LONG)
            toward = -1.0 if across < 0.0 else 1.0
            blown = drift.deep(x / 118.0, y / 74.0, 3) + 0.34 * smooth(20.0, 330.0, -along + 1.15 * across) - 0.12 * smooth(0.0, 60.0, deep) - 0.3 * smooth(40.0, -60.0, across)
            if deep < RAIL:
                # The rail: a cap of pale wood between two lines of paint, its lit side toward the light.
                lit = 1 if across < 0.0 else 0
                if deep < 2.6:
                    colour = PAINT[2 if lit else 0]
                elif deep < 5.4:
                    colour = PAINT[1]
                elif deep > RAIL - 2.0:
                    colour = SEA_WOOD[0]
                else:
                    colour = SEA_WOOD[max(2, min(5, 4 + lit + grain(noise, along, deep, 90)))]
                # Rowlocks beside each bench but the stern's.
                for at in BENCHES[1:]:
                    off = abs(along - at + 34.0)
                    if off < 9.0:
                        colour = IRON[1] if off > 4.0 else IRON[0]
                sheet.put(x, y, colour)
                continue
            # Its bottom boards and strakes run with its sides and meet at the stem.
            strake = across / half * 9.0
            board = math.floor(strake)
            seam = (strake - board) * half / 9.0
            side = abs(across) / half > 0.70
            shade = 3 if not side else (2 if toward < 0.0 else 4)
            shade += grain(noise, along, seam, board)
            if board == 2 and -20.0 < along < 128.0:
                shade = min(5, shade + 1)  # the mended board
            joint = (board * 137.0) % 300.0 - 150.0
            if seam < 1.8 or abs(along - joint) < 1.0 or (board == 2 and (abs(along + 20.0) < 1.2 or abs(along - 128.0) < 1.2)):
                shade = 0 if not side else 1
            elif seam < 3.6:
                shade = min(5, shade + 1)
            # Its ribs show up its sides.
            rib = (along + 1000.0) % 64.0
            if side and rib < 12.0:
                shade = 1 if rib > 8.6 else (4 if toward > 0.0 else 3)
            # The rail's own shade falls into the upper left side.
            if _inside(*place(x - 12, y - 16)) < RAIL and across < half * 0.5:
                shade = max(0, shade - 2)
            colour = SEA_WOOD[max(0, min(5, shade))]
            # A deck at the stem and a seat across the stern.
            seat = None
            if u > 0.68:
                seat = (along - 0.68 * LONG, across + 900.0, 60)
            elif u < -0.70:
                seat = (-0.70 * LONG - along, across + 900.0, 40)
            for i, at in enumerate(BENCHES):
                if abs(along - at) < BENCH:
                    seat = (min(along - at, 0.0) + BENCH if along < at else at + BENCH - along, across + 900.0, 20 + i)
                elif at + BENCH <= along < at + BENCH + 9.0 or (0.0 <= at - BENCH - along < 1.5):
                    colour = SEA_WOOD[max(0, min(5, shade - 2))]
            if seat is not None:
                edge, run_along, number = seat
                over = grain(noise, run_along, along, number)
                plank = (along + 1000.0) % 25.0
                shade = 4 + over
                if edge < 2.0:
                    shade = 5 if (along < 0.0) == (number != 40) or number < 40 and edge < 1.0 else 2
                elif plank < 1.6:
                    shade = 1
                if deep < RAIL + 5.0:
                    shade = 1 if toward < 0.0 else 2
                colour = SEA_WOOD[max(0, min(5, shade))]
            # The sand has blown in, thin at its edge.
            if blown > 0.735:
                ripple = math.sin((y * 0.9 + x * 0.2 + 34.0 * noise.at(x / 90.0, y / 60.0)) * math.tau / 13.0)
                colour = PALE if ripple > 0.55 else (GOLD if ripple < -0.62 else SAND)
            elif blown > 0.722:
                colour = DEEP
            sheet.put(x, y, colour)
    dice = random.Random(5)
    spots = [(at / 1.0, side * 80.0) for at in BENCHES for side in (-1.0, 1.0)] + [(-272.0, 0.0), (272.0, 0.0)]
    for i, (along, across) in enumerate(spots):
        _cloth(sheet, sheet.w / 2 + along, sheet.h / 2 + across, tuple(rgb(c) for c in CLOTHS[(i + i // 2 * 2 + i // 6) % 3]), dice)
    # A coil of rope left in the bottom.
    _coil(sheet, sheet.w / 2 + 10.0, sheet.h / 2 - 104.0, 25.0)
    return sheet


def _cloth(sheet: Sheet, cx: float, cy: float, ramp: tuple[RGB, ...], dice: random.Random) -> None:
    """A square of cloth spread for something to be sold on: a border, a fringe at both ends, a fold."""
    turn = dice.uniform(-0.09, 0.09)
    cs, sn = math.cos(turn), math.sin(turn)
    wide, tall = 27.0, 24.0

    def held(x: int, y: int) -> tuple[float, float] | None:
        dx, dy = x + 0.5 - cx, y + 0.5 - cy
        a, b = dx * cs + dy * sn, -dx * sn + dy * cs
        return (a, b) if abs(a) < wide + 0.8 * math.sin(b * 0.4) and abs(b) < tall + (4.0 if math.floor(a / 2.0) % 2 == 0 else 0.0) else None

    for y in range(int(cy) - 36, int(cy) + 40):
        for x in range(int(cx) - 36, int(cx) + 40):
            here = held(x, y)
            if here is None:
                if held(x - 2, y - 3) is not None:
                    sheet.over(x, y, SEA_WOOD[0], 0.55)
                continue
            a, b = here
            shade = 1
            if abs(b) > tall:
                shade = 2
            elif 3.0 < wide - abs(a) < 6.0 or 3.0 < tall - abs(b) < 6.0:
                shade = 2
            elif abs(a * 0.5 + b - 9.0) < 1.2 or wide - abs(a) < 1.0:
                shade = 0
            sheet.put(x, y, ramp[shade])


def _coil(sheet: Sheet, cx: float, cy: float, r: float) -> None:
    """A rope laid down in a coil."""
    for y in range(int(cy - r) - 4, int(cy + r) + 7):
        for x in range(int(cx - r * 1.2) - 4, int(cx + r * 1.2) + 7):
            dx, dy = (x + 0.5 - cx) / 1.18, y + 0.5 - cy
            far = math.hypot(dx, dy)
            if far > r:
                if math.hypot((x - 2.5 - cx) / 1.18, y - 3.5 - cy) < r:
                    sheet.over(x, y, SEA_WOOD[0], 0.6)
                continue
            if far < 5.0:
                sheet.put(x, y, SEA_WOOD[1])
                continue
            lay = (far + math.atan2(dy, dx) / math.tau * 6.6) % 6.6
            twist = (math.atan2(dy, dx) * far / 5.0 + lay * 0.6) % 2.0
            sheet.put(x, y, ROPE[0] if lay < 1.5 else (ROPE[2] if lay < 3.6 and twist < 1.2 else ROPE[1]))


def oars() -> Sheet:
    """Its two oars, laid down side by side and left: long looms, worn grips, blades with their paint going."""
    sheet, noise = Sheet(176, 40), Noise(61)
    for i, (start, end) in enumerate((((14.0, 26.0), (334.0, 38.0)), ((36.0, 60.0), (344.0, 48.0)))):
        turn = math.atan2(end[1] - start[1], end[0] - start[0])
        long = math.dist(start, end)
        blade = 96.0

        def wide(t: float) -> float:
            at = t * long
            if at < 30.0:
                return 3.4
            if at < long - blade:
                return 5.0 - 1.0 * at / long
            into = (at - (long - blade)) / blade
            return 4.0 + 8.6 * smooth(0.0, 0.4, into) - 1.4 * smooth(0.8, 1.0, into)

        held = stroke([start, end], wide)
        held = {(x, y) for x, y in held if (x - start[0]) * math.cos(turn) + (y - start[1]) * math.sin(turn) <= long + 2.0}
        sheet.lay({(x + 5, y + 6) for x, y in held} - held, SHADE, 0.42)
        for x, y in held:
            dx, dy = x + 0.5 - start[0], y + 0.5 - start[1]
            along, across = dx * math.cos(turn) + dy * math.sin(turn), -dx * math.sin(turn) + dy * math.cos(turn)
            half = wide(max(0.0, min(1.0, along / long)))
            shade = 5 if across < -half * 0.35 else (2 if across > half * 0.5 else 4)
            shade += min(0, grain(noise, along, across, i))
            colour = SEA_WOOD[max(1, shade)]
            if long - blade * 0.62 < along < long - 9.0 and noise.at(along / 11.0, across / 5.0 + i * 9.0) > 0.30:
                colour = PAINT[2 if across < -half * 0.3 else (0 if across > half * 0.6 else 1)]
            elif abs(across) < 0.9 and along > long - blade * 0.7:
                colour = SEA_WOOD[2]
            elif 104.0 < along < 122.0:
                colour = rgb("#7a4a35") if across > 0 else rgb("#a06a48")
            sheet.put(x, y, colour)
    return sheet


def anchor() -> Sheet:
    """An anchor half gone in the sand, its rope run out in slack turns."""
    sheet, noise = Sheet(148, 92), Noise(23)
    line = [(8.0 + i * 4.0, 34.0 + 20.0 * math.sin(i * 0.23) + 8.0 * math.sin(i * 0.11 + 1.0)) for i in range(35)]
    rope = stroke(line, lambda t: 3.2)
    sheet.lay({(x + 2, y + 3) for x, y in rope}, SHADE, 0.36)
    for i, (a, b) in enumerate(zip(line, line[1:])):
        for step in range(8):
            t = step / 8
            x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            sheet.dab(x, y, 3.0, ROPE[1])
            if step % 4 == 0:
                sheet.dab(x - 0.6, y - 1.2, 1.5, ROPE[2])
            elif step % 4 == 2:
                sheet.dab(x + 0.8, y + 1.4, 1.1, ROPE[0])
    ex, ey = line[-1]
    crown = (ex + 86.0, ey + 58.0)
    turn = math.atan2(crown[1] - ey, crown[0] - ex)
    along, off = (math.cos(turn), math.sin(turn)), (-math.sin(turn), math.cos(turn))

    def at(run_along: float, across: float) -> Point:
        return crown[0] + along[0] * run_along + off[0] * across, crown[1] + along[1] * run_along + off[1] * across

    shank = stroke([(ex + 6.0, ey + 4.0), crown], lambda t: 4.6 + 1.6 * t)
    arm = stroke([at(-0.0115 * k * k, float(k)) for k in range(-52, 53, 4)], lambda t: 6.4 - 5.4 * abs(2.0 * t - 1.0))
    for side in (-1.0, 1.0):  # its flukes
        arm |= fill([at(-25.0, side * 38.0), at(-36.0, side * 58.0), at(-46.0, side * 46.0), at(-30.0, side * 32.0)])
    stock = stroke([(ex + along[0] * 20 - off[0] * 28, ey + along[1] * 20 - off[1] * 28), (ex + along[0] * 20 + off[0] * 28, ey + along[1] * 20 + off[1] * 28)], lambda t: 3.6)
    eye = {(x, y) for x in range(int(ex) - 12, int(ex) + 14) for y in range(int(ey) - 12, int(ey) + 14) if 4.4 < math.hypot(x + 0.5 - ex, y + 0.5 - ey) < 9.0}
    whole = shank | arm | stock | eye
    bare = {(x, y) for x, y in whole if noise.deep(x / 40.0, y / 26.0, 2) < 0.62}
    sheet.lay({(x + 4, y + 5) for x, y in bare} - bare, SHADE, 0.42)
    for x, y in bare:
        lit, low = (x - 3, y - 3) not in whole, (x + 3, y + 3) not in whole
        rust = noise.at(x / 9.0, y / 7.0) > 0.66
        sheet.put(x, y, rgb("#8a5238") if rust and not low else IRON[2 if lit else (0 if low else 1)])
    return sheet


# --- the ship in the jungle ---------------------------------------------------------------------

SHIP_W, SHIP_H = 316, 252
FRAME = 74.0
SUN_HEART = (255, 236, 156)
SOIL = tuple(rgb(c) for c in ("#0e1614", "#18221c", "#223026"))


def ship() -> Sheet:
    """The bottom of a ship the sea carried far inland, lain there until the jungle came in, seen from above: its long
    boards sprung and gone in places over its frames, its keelson down the middle with the block its mast stood in, moss
    in from its broken ends, and the sun in bars through what is left of its side."""
    sheet, noise, wild, dice = Sheet(SHIP_W, SHIP_H), Noise(83), Noise(19), random.Random(12)
    cx, cy = sheet.w / 2, sheet.h / 2
    wide = 31.0
    count = 13
    ends = [(cx - 268.0 + dice.uniform(-30.0, 26.0), cx + 272.0 + dice.uniform(-30.0, 26.0)) for _ in range(count)]
    # A board's gone pieces: which board, from where, to where.
    gone = {1: (398.0, 506.0), 2: (430.0, 540.0), 4: (84.0, 158.0), 9: (446.0, 540.0), 10: (110.0, 226.0), 11: (150.0, 200.0)}

    def narrow(x: float) -> float:
        """How wide the ship is at `x`, a share: it narrows to both ends, more to its bow (the right)."""
        u = (x - cx) / cx
        return 1.0 - (0.46 if u > 0.0 else 0.30) * abs(u) ** 2.2

    def board_at(x: float, y: float) -> tuple[int, float]:
        # Its boards narrow with it, and bend in to its ends.
        off = (y - cy) / narrow(x) + wide * count / 2.0
        board = math.floor(off / wide)
        return board, off - board * wide

    def held(x: float, y: float) -> bool:
        board, _ = board_at(x, y)
        if not 0 <= board < count:
            return False
        left, right = ends[board]
        notch = 7.0 * math.sin(y * 0.9 + board) + 4.0 * math.sin(y * 2.3)
        if not left + notch < x < right + notch:
            return False
        hole = gone.get(board)
        return hole is None or not hole[0] + notch < x < hole[1] - notch

    def frame_at(x: float, y: float) -> float:
        """Pixels across the frame that lies there, below 0: none."""
        number = math.floor((x - 28.0) / FRAME)
        across = (x - 28.0) - number * FRAME + 6.0 * ((x - cx) / cx) * (abs(y - cy) / cy) ** 2
        long = (wide * count / 2.0) * narrow(x) + 30.0 + 11.0 * math.sin(number * 2.7 + (1.0 if y > cy else 0.0)) + 3.0 * math.sin(x * 0.9)
        return across if 0.0 <= across < 21.0 and number < 8 and abs(y - cy) < long else -1.0

    for y in range(sheet.h):
        for x in range(sheet.w):
            board, seam = board_at(x + 0.5, y + 0.5)
            moss = wild.deep(x / 96.0, y / 70.0, 3) + 0.42 * smooth(0.60, 1.05, max(abs(x - cx) / cx, abs(y - cy) / (cy * narrow(x)) * 0.90))
            across = frame_at(x + 0.5, y + 0.5)
            colour: RGB | None = None
            if held(x + 0.5, y + 0.5):
                shade = 3 + grain(noise, x, seam, board)
                butt = ((x + board * 171.0) % 390.0)
                if seam < 2.0 or butt < 1.6:
                    shade = 0
                elif seam < 4.0:
                    shade += 1
                elif seam > wide - 3.0:
                    shade -= 1
                # The pegs that hold it to each frame.
                peg = (x - 28.0) % FRAME
                if any(math.hypot(peg - 10.0, seam - at) < 2.5 for at in (9.0, 23.0)):
                    shade = 1 if peg + seam > 19.0 else 0
                if moss > 0.66 and seam < 8.0 * smooth(0.62, 0.86, moss) + 2.0:
                    colour = MOSS[1 if seam < 3.0 else 2]
                else:
                    colour = SHIP_WOOD[max(0, min(5, shade))]
            elif across >= 0.0:
                shade = 4 if across < 3.0 else (1 if across > 17.0 else 2 + max(0, grain(noise, y, across, 40)))
                if held(x + 0.5, y - 7.5) or held(x - 5.5, y - 4.5):
                    shade = max(0, shade - 2)
                colour = SHIP_WOOD[shade]
            elif held(x + 0.5, y - 9.5) or held(x - 6.5, y - 5.5) or frame_at(x - 5.5, y - 5.5) >= 0.0:
                if 0 <= board < count and ends[board][0] < x < ends[board][1]:
                    colour = SOIL[0]
                else:
                    sheet.put(x, y, SOIL[0], 130)
            elif 0 <= board < count and ends[board][0] < x < ends[board][1]:
                colour = SOIL[1 if noise.at(x / 13.0, y / 9.0) < 0.6 else 2]
            if colour is not None:
                sheet.put(x, y, colour)
            # Moss in from the ends: cushions, lit on their upper left.
            if moss > 0.80 and colour is not None:
                here = wild.deep(x / 13.0, y / 10.0, 2)
                slope = wild.deep((x + 3) / 13.0, (y + 4) / 10.0, 2) - here
                sheet.put(x, y, MOSS[max(0, min(4, 2 + (1 if slope < -0.05 else 0) - (1 if slope > 0.05 else 0) - (1 if moss < 0.82 else 0)))])
    # The keelson, and the block the mast stood in.
    for y in range(int(cy) - 34, int(cy) + 46):
        for x in range(44, sheet.w - 40):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            end = 7.0 * math.sin(dy * 0.8)
            if abs(dy) < 16.0 and -258.0 + end < dx < 262.0 + end:
                shade = 3 + grain(noise, x, dy, 77)
                if dy < -13.0:
                    shade = 5
                elif dy > 12.0:
                    shade = 1
                elif abs(dy - 1.0) < 1.0 and noise.at(x / 40.0, 3.0) > 0.4:
                    shade = 0
                if abs(abs(dx) - 150.0) < 9.0:
                    sheet.put(x, y, IRON[2 if dy < -12.0 else (0 if dy > 11.0 or abs(abs(dx) - 150.0) > 7.6 else 1)])
                else:
                    sheet.put(x, y, SHIP_WOOD[max(0, min(5, shade))])
            elif 16.0 <= dy < 24.0 and -250.0 < dx < 268.0:
                sheet.over(x, y, SOIL[0], 0.6)
    step = 58.0
    for y in range(int(cy) - 50, int(cy) + 62):
        for x in range(int(cx) - 74, int(cx) + 84):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy

            def block(a: float, b: float) -> float:
                return min(step * 1.22 - abs(a), step * 0.80 - abs(b), (step * 1.66 - abs(a) - abs(b)) * 0.72)

            deep = block(dx, dy)
            if deep <= 0.0:
                if block(dx - 7.0, dy - 9.0) > 0.0:
                    sheet.over(x, y, SOIL[0], 0.62)
                continue
            upper = dx * 0.6 + dy < 0.0
            if deep < 3.0:
                colour = SHIP_WOOD[5 if upper else 1]
            elif 9.0 < deep < 17.0:
                colour = IRON[2 if (deep < 11.0) == upper else (0 if (deep > 15.0) == upper else 1)]
                if (math.atan2(dy, dx) * 9.0) % 2.2 < 0.34:
                    colour = IRON[2]
            else:
                colour = SHIP_WOOD[max(1, min(5, 4 + grain(noise, dx, dy, 55)))]
            sheet.put(x, y, colour)
    # The sun through its broken side: bars as uneven as the gaps they fall through, each of its own width, strength and
    # length, its ends worn away in steps; a rib across them, and leaves of what grows over it, break some.
    leaves = [fill(leaf((x, y), turn, 46.0, 10.0)) for x, y, turn in ((196.0, 150.0, 0.5), (222.0, 176.0, -0.3), (384.0, 372.0, 0.9), (420.0, 168.0, 2.3), (398.0, 190.0, 2.9), (262.0, 330.0, 0.2))]
    shaded = set().union(*leaves)
    bars = ((-8.0, 13.0, 0.55, 0.30, 0.62), (28.0, 30.0, 1.0, 0.02, 0.92), (74.0, 9.0, 0.45, 0.22, 0.66), (96.0, 40.0, 0.9, 0.0, 0.84), (150.0, 20.0, 0.7, 0.12, 1.0), (186.0, 34.0, 1.0, 0.08, 0.80), (238.0, 11.0, 0.5, 0.34, 0.78), (262.0, 24.0, 0.65, 0.26, 0.96))
    for y in range(sheet.h):
        along = (y - 60.0) / (sheet.h - 120.0)
        for x in range(sheet.w):
            dx, dy = abs(x + 0.5 - cx), abs(y + 0.5 - cy)
            on_block = dx < step * 1.22 and dy < step * 0.80 and dx + dy < step * 1.66
            if sheet.pixels[y * sheet.w + x][3] < 255 or on_block or (x, y) in shaded:  # none on the block: the stone on it must be read
                continue
            lean = x + 0.5 - 118.0 - (y - 60.0) * 0.58
            rib = abs(y + 0.5 - 196.0 - (x - 300.0) * 0.10) < 7.0
            for at, wide, strong, start, end in bars:
                edge = min(lean - at, at + wide - lean) + 5.0 * (noise.at(x / 11.0, y / 17.0) - 0.5)
                if edge <= 0.0:
                    continue
                worn = 0.10 * (noise.at(lean / 8.0, at) - 0.5)
                fade = min(1.0, edge / 6.0) * smooth(start + worn, start + worn + 0.22, along) * (1.0 - smooth(end + worn - 0.30, end + worn, along))
                share = 0.36 * strong * fade * (0.25 if rib else 1.0)
                if share > 0.03:
                    sheet.over(x, y, SUN_HEART, math.ceil(share * 14.0) / 14.0 * 0.95)
                break
    return sheet


def mirrored(part: sr.Part, wide: float) -> sr.Part:
    """`part` seen in a mirror standing up in the middle of a picture `wide` units wide, still lit from the upper left."""
    was = part.test

    def test(x: float, y: float) -> sr.Hit | None:
        hit = was(wide - x, y)
        return None if hit is None else replace(hit, normal=(-hit.normal[0], hit.normal[1], hit.normal[2]))

    return replace(part, test=test, box=None if part.box is None else (wide - part.box[2], part.box[1], wide - part.box[0], part.box[3]))


def hull(kind: int) -> object:
    """What still stands of the ship's side, seen from inside: heavy ribs snapped off, planks across them stepping down
    to the break its doorway is, moss on them, a gunport, a vine. `kind` 0 breaks off to the right, 1 to the left."""
    dice = random.Random(70 + kind)
    wood = dict(material="Wood", surface="grain")
    leaf = dict(material="Leaf", surface="pores")
    parts = []
    # From the lowest plank up, each lying over the one under it (a clinker side seen from inside), sprung at its end.
    for i in range(6):
        y = 84.0 - 12.0 * i
        far = (0.0, 0.0, 3.0, 12.0, 32.0, 58.0)[i] + dice.uniform(0.0, 5.0)
        near = (0.0, 1.0, 0.0, 3.0, 6.0, 14.0)[i]
        left, right = 3.0 + near, 117.0 - far
        jag = [(right, y), (right - 5.0, y + 3.4), (right + 2.0, y + 6.0), (right - 6.0, y + 9.0), (right - 2.0, y + 12.6)]
        parts.append(sr.poly([(left, y), *jag, (left, y + 12.6)], bevel=1.1, seed=90 + i + 10 * kind, **wood))
        if i in (2, 3):  # moss along its upper edge, hanging a little
            for at, long in ((left + 16.0 + 24.0 * (i - 2), 22.0), (left + 58.0 - 14.0 * (i - 2), 13.0)):
                drip = [(at + long * k / 14, y + 1.2 + (2.0 + 3.2 * math.sin(k * 1.7 + i) ** 2) * math.sin(math.pi * k / 14)) for k in range(15)]
                parts.append(sr.poly([(at, y - 0.8), *drip, (at + long, y - 0.8)], bevel=0.6, **leaf))
    # A port, its lid gone, the dark of the leaves behind it.
    parts += [sr.box(39.0, 57.0, 57.0, 73.0, bevel=1.0, **wood), sr.box(41.6, 59.6, 54.4, 70.6, colour=OUTLINE)]
    for i, top in enumerate((5.0, 11.0, 22.0, 40.0)):
        x = 13.0 + 27.0 * i + (10.0 if i > 1 else 0.0) - (3.0 if i == 1 else 0.0)
        lean = 3.0 + 2.0 * i
        shape = [(x, 95.0), (x + lean * 0.1, 76.0), (x + lean * 0.5, (95.0 + top) / 2), (x + lean * 1.5, top)]
        parts.append(spine(shape, 6.4, 4.6, seed=40 + i + 7 * kind, **wood))
        parts.append(sr.poly([(x + lean * 1.5 - 4.6, top + 2.0), (x + lean * 1.5 - 2.0, top - 4.0), (x + lean * 1.5 + 0.6, top - 0.4), (x + lean * 1.5 + 3.4, top - 3.0), (x + lean * 1.5 + 4.4, top + 2.0)], bevel=0.6, **wood))
        parts += [sr.ball((x + lean * 0.3, y + 6.0), 1.0, 1.0, colour=OUTLINE, seam=False) for y in (84.0, 72.0, 60.0, 48.0) if y > top + 12.0]
    vine = [(20.0, 6.0), (26.0, 22.0), (22.0, 38.0), (32.0, 52.0), (30.0, 68.0), (24.0, 78.0)]
    parts.append(spine(vine, 1.5, 0.9, seed=3, colour=PALETTE["Leaf"][0], material="Leaf"))
    for (ax, ay), (bx, by) in zip(vine, vine[1:]):
        for t, side in ((0.25, -1.0), (0.75, 1.0)):
            x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            parts.append(sr.poly([(x, y), (x + side * 2.6, y - 2.2), (x + side * 7.2, y + 2.0), (x + side * 3.0, y + 2.6)], bevel=0.5, colour=PALETTE["Leaf"][1], material="Leaf"))
    # The other half is the same ship's from the break on: its planks end toward the doorway too.
    if kind == 1:
        parts = [mirrored(part, 120.0) for part in parts]
    drawn = sr.draw(parts, 120, 100)
    drawn.pixels = [[_GONE_GREEN.get(c, c) if c is not None else None for c in row] for row in drawn.pixels]
    return drawn


# --- what stands on the sand by the boat --------------------------------------------------------

_BLEACHED = {was: now for name, ramp in (("Wood", ("#50393a", "#8a685a", "#c9aa90")), ("Skin", ("#be965c", "#ecd49f", "#fff6de"))) for was, now in zip(PALETTE[name], ramp)}


def _standing(parts: list[sr.Part], w: int, h: int, worn: dict[str, str]) -> object:
    drawn = sr.draw(parts, w, h)
    drawn.pixels = [[worn.get(c, c) if c is not None else None for c in row] for row in drawn.pixels]
    return drawn


def staff_barrel() -> object:
    """A barrel of the staffs the sea brought in, stood on their feet to be sold: a crook, a ring and a claw, each
    leaning its own way."""
    wood = dict(material="Wood", surface="grain")
    parts = []
    for head, x, y, lean in (("ring", 32.0, 27.0, 0.24), ("claw", 22.0, 25.0, -0.24), ("crook", 27.0, 21.0, 0.0)):
        whole = [sr.rod((0.0, 4.0), (0.0, 46.0 - y), 2.1, 2.1, seed=int(x), **wood), *ga._upper(head)]
        parts += ga.about(ga._shift(whole, x, y), (x, 46.0), 0.0, 0.0, lean)
    barrel = [sr.poly([(12.6, 43.0), (11.2, 54.0), (12.8, 66.0), (24.0, 68.6), (35.2, 66.0), (36.8, 54.0), (35.4, 43.0), (30.0, 45.4), (24.0, 46.2), (18.0, 45.4)], bevel=3.0, seed=12, **wood)]
    barrel.append(strokes([[(x + (24.0 - x) * 0.08, 46.4), (x - (24.0 - x) * 0.05, 56.0), (x + (24.0 - x) * 0.06, 67.0)] for x in (16.0, 20.0, 24.4, 28.6, 32.4)], PALETTE["Wood"][0], 0.34))
    for y in (50.4, 62.0):
        barrel.append(spine([(11.4, y - 1.4), (18.0, y + 1.0), (24.0, y + 1.7), (30.0, y + 1.0), (36.6, y - 1.4)], 1.25, 1.25, seed=2, material="Stone"))
    barrel.append(mound(24.0, 71.0, 17.0, 5.0, 0.7, material="Skin"))
    rim = [sr.ball((24.0, 43.4), 11.4, 3.4, colour="#33262b"), sr.ring((24.0, 43.4), 12.0, 10.4, **wood)]
    parts = [*ga._shift(rim[:1], 3.0, 0.0), *parts, *ga._shift(barrel, 3.0, 0.0)]
    return _standing(parts, 56, 72, _BLEACHED)


def oar_flag() -> object:
    """An oar stood in the sand for a signpost, a red pennon knotted to it: somebody sells here."""
    wood = dict(material="Wood", surface="grain")
    parts = [
        sr.rod((21.0, 90.0), (22.6, 30.0), 1.9, 1.9, seed=4, **wood),
        sr.poly([(21.0, 34.0), (19.0, 26.0), (18.8, 10.0), (20.6, 4.6), (25.0, 4.4), (27.2, 10.0), (26.8, 26.0), (24.2, 34.0)], bevel=1.2, seed=8, **wood),
        sr.poly([(18.9, 10.0), (20.6, 4.6), (25.0, 4.4), (27.2, 10.0), (27.0, 17.0), (18.8, 15.4)], bevel=1.0, material="Water"),
        sr.poly([(23.4, 37.0), (31.0, 38.4), (38.0, 36.6), (46.0, 40.0), (39.0, 42.6), (45.0, 47.0), (36.0, 47.4), (30.0, 49.6), (23.2, 48.0)], bevel=1.0, material="Fire", colour="#a8434a"),
        strokes([[(25.0, 41.0), (31.0, 42.4), (38.0, 41.0)], [(25.0, 45.0), (30.0, 46.2), (35.0, 45.0)]], "#7a2f3a", 0.45),
        strokes([[(24.6, 38.0), (31.0, 39.4), (37.6, 37.8)]], "#c9685f", 0.4),
        sr.rod((20.2, 37.2), (24.8, 38.2), 1.3, 1.3, colour="#b08e5e"), sr.rod((20.0, 47.0), (24.6, 48.0), 1.3, 1.3, colour="#b08e5e"),
        mound(21.0, 94.6, 11.0, 6.0, 0.7, material="Skin"),
    ]
    return _standing(parts, 48, 96, _BLEACHED)


def looks() -> Looks:
    """Every file drawn here."""
    return {
        HERE / "boat@2x.png": boat,
        HERE / "oars@2x.png": oars,
        HERE / "anchor@2x.png": anchor,
        HERE / "staff_barrel@2x.png": staff_barrel,  # type: ignore[dict-item]
        HERE / "oar_flag@2x.png": oar_flag,  # type: ignore[dict-item]
        HERE / "ship@2x.png": ship,
        HERE / "hull_a@2x.png": lambda: hull(0),  # type: ignore[dict-item, return-value]
        HERE / "hull_b@2x.png": lambda: hull(1),  # type: ignore[dict-item, return-value]
    }


def main(argv: list[str] | None = None) -> int:
    return run("shore_wreck_art", looks(), __doc__ or "", argv)


if __name__ == "__main__":
    sys.exit(main())
