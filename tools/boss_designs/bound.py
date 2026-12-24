# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bound Three, two directions, on the same three heads (which are also the three staffs once the cord snaps)."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (162, 148)
WOOD = dict(material="Wood", surface="grain")
CORD = dict(material="Oil", surface="twist")


def _rope(points, r=3.6, **kw):
    return relit(limb(points, [r, r], **CORD, **kw), 0.0, 0.42)


# --- the heads, each about (0, 0), looking right ----------------------------------------------------

def flare(mood: str = "") -> list[Part]:
    """A charred knot with its fire blown back like a mane."""
    out: list[Part] = []
    mane = [(4, -12), (-2, -24), (-7, -17), (-16, -31), (-17, -19), (-30, -25), (-24, -12), (-35, -8), (-23, -2), (-27, 7), (-14, 8), (0, 6)]
    out.append(relit(mass(mane, rim=5, lean=0.4, smooth=False, material="Fire", seam=False), -0.3, 2.0))
    inner = [(3, -10), (-3, -18), (-8, -12), (-15, -22), (-15, -12), (-24, -14), (-17, -6), (-23, -2), (-12, 3), (0, 4)]
    out.append(mass(inner, rim=2, lean=0, smooth=False, colour="#ffa23c", seam=False))
    core = [(2, -7), (-6, -12), (-9, -7), (-15, -8), (-10, -2), (0, 2)]
    out.append(mass(core, rim=2, lean=0, smooth=False, colour="#fff3a6", seam=False))
    out.append(mass([(-11, -5), (-6, -12), (4, -13), (13, -8), (16, 1), (12, 10), (2, 13), (-8, 9), (-12, 3)], rim=4.5, lean=0.7, seed=4, **WOOD, cracks=[[(-8, 2), (-4, 5), (-5, 9)], [(2, 9), (6, 7)]]))
    # Embers in its cracks.
    out += [limb([(-9, 3), (-5, 6), (-6, 10)], [0.9, 0.5], material="Fire", colour="#ffa23c", seam=False), limb([(3, 11), (7, 8), (11, 9)], [0.8, 0.5], colour="#e0592f", seam=False)]
    lid = None if mood else (0.52, 0.2)
    out += eye((-1, -2), 4.6, 4.6, (0.6, 0.2), lid and (0.18, 0.5), white="#fff3a6", shade="#ffa23c", dazed=mood == "dazed")
    out += eye((9, -1.6), 4.2, 4.6, (0.6, 0.2), lid, white="#fff3a6", shade="#ffa23c", dazed=mood == "dazed")
    return out


def rime(mood: str = "") -> list[Part]:
    """A crook with ice hung in its hook: a cold old bird."""
    out: list[Part] = []
    for a, b, w in (((-6, -13), (-17, -26), 3.4), ((-12, -8), (-25, -15), 3.2), ((-13, 0), (-25, -3), 2.8), ((3, -15), (-4, -29), 3.2)):
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dy)
        px, py = -dy / n * w, dx / n * w
        out.append(poly([(a[0] + px, a[1] + py), b, (a[0] - px, a[1] - py)], material="Ice", surface="streak", bevel=1.4))
    out.append(limb([(-9, 22), (-12, 6), (-9, -9), (4, -15), (15, -9), (17, 3), (12, 9)], [5.0, 5.4, 5.8, 6.0, 5.4, 4.6, 3.6], seed=6, **WOOD))
    # Icicles: a beard under the hook.
    for px, py, long in ((-1, 5, 17), (5, 6, 23), (10.6, 8, 15)):
        out.append(poly([(px - 3.4, py), (px + 3.4, py), (px + 0.6, py + long)], material="Ice", surface="streak", bevel=1.0))
    out.append(mass([(-6, -8), (4, -10), (12, -5), (13, 3), (8, 9), (-2, 9), (-7, 3)], rim=4, lean=0.6, material="Ice", surface="streak"))
    dz = mood == "dazed"
    out += eye((-0.6, -1.4), 4.4, 4.0, (0.5, 0.3), None if dz else (0.42, 0.55), lid_material="Ice", dazed=dz)
    out += eye((8.2, -1.0), 3.8, 3.8, (0.5, 0.3), None if dz else (0.55, 0.42), lid_material="Ice", dazed=dz)
    return out


def cairn(mood: str = "") -> list[Part]:
    """Two boulders on top of each other, two lights in the dark between: a brow and a jaw."""
    stone = dict(material="Stone", surface="speckle")
    out = [
        box(-15, -5, 16, 7, colour=OUTLINE),
        relit(mass([(-18, 5), (-8, 3), (6, 4), (19, 3), (20, 13), (12, 19), (-8, 20), (-19, 15)], rim=5, lean=0.8, seed=7, **stone, cracks=[[(9, 5), (7, 10), (11, 14)]]), 0.0, 0.6),
        relit(mass([(-20, -6), (-18, -16), (-8, -22), (8, -23), (19, -16), (22, -7), (19, -1.6), (4, -3.4), (-10, -1), (-19, -1)], rim=5, lean=0.8, seed=2, **stone, cracks=[[(-10, -20), (-8, -14), (-12, -10)]]), 0.0, 0.6),
    ]
    dz = mood == "dazed"
    for cx in (-5.0, 9.0):
        if dz:
            out += [ring((cx, 1), 3.6, 2.2, colour="#f2c230", seam=False), ball((cx, 1), 0.8, 0.8, colour="#f2c230", seam=False)]
        else:
            out += [ball((cx, 0.8), 4.0, 3.2, colour="#f2c230", seam=False), ball((cx + 1.1, 1.0), 1.4, 2.4, colour=OUTLINE, seam=False)]
    out += [ball((-13, 11), 1.6, 1.6, material="Spark", glint=True), ball((14, 12), 1.6, 1.6, material="Spark", glint=True)]
    out += tuft((-10, -20.4), 7, -0.3, 3)
    return out


HEADS = {"flare": flare, "rime": rime, "cairn": cairn}


def put(name: str, at: Point, scale: float, turn: float = 0.0, mood: str = "") -> list[Part]:
    return turned(HEADS[name](mood), (0.0, 0.0), turn, at, scale)


# --- the Huddle: the cord grown into a body ---------------------------------------------------------

def _body(cx: float, cy: float, wide: float, high: float) -> list[Part]:
    """Rope wound round and round itself, each turn lying on the one below it."""
    out: list[Part] = []
    turns = 4
    for k in range(turns):
        # From the top down; a turn as long as the ball is wide there, the lower the darker.
        y = cy - high + (k + 0.5) * high * 2.0 / turns
        w = wide * math.sqrt(1.0 - 0.72 * ((y - cy) / high) ** 2) - 4.0
        r = high / turns * 1.22
        line = [(cx - w, y + r * 0.7), (cx - w * 0.4, y + r * 0.45), (cx + w * 0.35, y - r * 0.2), (cx + w, y - r * 0.9)]
        coil = relit(limb(line, [r, r * 1.06, r], seed=k, **CORD), 0.05 + 0.09 * k, 0.46 + 0.09 * k)
        out.append(tone(coil, lambda x, y, k=k, w=w: (x - cx) / wide + (k - 1.5) * 0.14 > 0.44 + 0.05 * math.sin(y), 1))
    # One turn the other way, over the rest, and the knot it is tied in.
    out.append(_rope([(cx - wide * 0.52, cy - high * 0.86), (cx - wide * 0.2, cy - high * 0.3), (cx + wide * 0.1, cy + high * 0.3), (cx + wide * 0.42, cy + high * 0.9)], high * 0.19))
    return out + _knot(cx - wide * 0.24, cy - high * 0.3, high / 27)


def _knot(cx: float, cy: float, k: float) -> list[Part]:
    """A fat granny knot, its two frayed ends hanging."""
    out: list[Part] = []
    # Both ends blown back, the way it leans from.
    for end in ([(cx - 5 * k, cy), (cx - 16 * k, cy - 3 * k), (cx - 25 * k, cy + 5 * k), (cx - 36 * k, cy + 1 * k)], [(cx - 4 * k, cy + 4 * k), (cx - 13 * k, cy + 10 * k), (cx - 21 * k, cy + 19 * k), (cx - 30 * k, cy + 19 * k)]):
        x, y = end[-1]
        for lean in (-4.0, -1.2, 1.6, 4.4):
            out.append(rod((x + 2 * k, y), (x - 7 * k, y + lean * k), 1.1 * k, 0.5 * k, material="Oil", seam=False))
        out.append(_rope(end, 2.9 * k))
    out += [_rope([(cx - 7 * k, cy + 5 * k), (cx - 5 * k, cy - 6 * k), (cx + 5 * k, cy - 7 * k), (cx + 8 * k, cy + 2 * k)], 4.4 * k), _rope([(cx - 6 * k, cy - 2 * k), (cx + 1 * k, cy + 4 * k), (cx + 8 * k, cy + 6 * k)], 4.6 * k)]
    return out


def huddle(pose: str = "still") -> list[Part]:
    dz = "dazed" if pose == "open" else ""
    cx, cy = 74.0, 92.0
    legs = []
    for a, b, c, tip in (((58, 108), (46, 122), (38, 134), "Fire"), ((90, 108), (104, 120), (113, 134), "Ice"), ((74, 112), (76, 124), (74, 136), "Stone")):
        legs += [limb([a, b, c], [6.0, 5.2, 4.0], seed=3, **WOOD), ball((c[0], c[1] - 1), 4.6, 3.6, material=tip, glint=True)]
    if pose == "slam":
        # Its own turn: the stone head comes down, the two others are thrown back.
        back = [limb([(60, 74), (44, 58), (32, 42)], [6, 5.2, 5], seed=2, **WOOD)] + put("flare", (30, 32), 0.92, -0.35)
        back += [limb([(78, 70), (76, 50), (68, 36)], [6, 5.2, 5], seed=5, **WOOD)] + put("rime", (66, 24), 0.82, -0.3)
        front = [limb([(86, 78), (106, 66), (124, 78), (126, 96)], [8, 7.4, 7, 7], seed=9, **WOOD)] + put("cairn", (124, 116), 1.12, 0.22)
        return sized(legs + back + _body(cx, cy, 34, 27) + front, 0.86, (75, 138))
    if pose == "open":
        # Pulled so tight that the heads knock together.
        tight = [limb([(62, 78), (52, 62), (54, 50)], [6, 5, 5], **WOOD)] + put("flare", (52, 44), 0.9, 0.3, dz)
        tight += [limb([(88, 78), (100, 64), (98, 52)], [6, 5, 5], **WOOD)] + put("rime", (96, 48), 0.86, -0.2, dz)
        return sized(legs + tight + _body(cx, cy + 4, 27, 24) + [limb([(74, 78), (74, 66)], [7, 7], **WOOD)] + put("cairn", (75, 58), 0.95, -0.12, dz), 0.86, (75, 138))
    back = [limb([(58, 78), (42, 64), (34, 44)], [6.4, 5.4, 5], seed=2, **WOOD)] + put("flare", (36, 34), 1.0, -0.06)
    back += [limb([(90, 76), (104, 60), (102, 42)], [6.4, 5.4, 5], seed=5, **WOOD)] + put("rime", (108, 40), 1.0, 0.1)
    front = [limb([(74, 84), (72, 72), (74, 60)], [8, 7.4, 7], seed=9, **WOOD)] + put("cairn", (76, 50), 1.05, 0.05)
    return sized(legs + back + front[:1] + _body(cx, cy, 34, 27) + front[1:], 0.86, (75, 138))


# --- the Wheel: they take turns -----------------------------------------------------------------------

def _fallen() -> list[Part]:
    """The wheel fallen flat: its hub run out, two heads on the floor and the stone one on top of it all."""
    out = [limb([(74, 116), (56, 104), (40, 108), (30, 120)], [8, 8, 7, 6], seed=3, **WOOD), limb([(78, 116), (94, 102), (110, 106), (118, 116)], [8, 8, 7, 6], seed=4, **WOOD)]
    out += put("flare", (34, 122), 0.92, -0.75, "dazed") + put("rime", (124, 118), 0.92, 0.7, "dazed")
    for k, (y, w) in enumerate(((112, 24), (120, 30), (128, 34))):
        out.append(relit(limb([(74 - w, y + 1), (74, y + 3), (74 + w, y - 1)], [5.0, 5.4, 5.0], seed=k, **CORD), 0.05 + 0.06 * k, 0.44 + 0.06 * k))
    out.append(_rope([(48, 130), (34, 135), (24, 131), (14, 134)], 3.2))
    out += [limb([(74, 112), (80, 98), (76, 86)], [8, 7.4, 7], seed=5, **WOOD)] + put("cairn", (76, 78), 1.0, 0.24, "dazed")
    return sized(out, 0.86, (75, 138))


def wheel(pose: str = "still") -> list[Part]:
    dz = "dazed" if pose == "open" else ""
    if pose == "open":
        return _fallen()
    cx, cy = 74.0, 78.0
    order, first = ["flare", "rime", "cairn"], {"still": -1.25, "open": -0.72}.get(pose, 0.55)
    if pose == "slam":
        order = ["cairn", "flare", "rime"]
    arms: list[Part] = []
    heads: list[Part] = []
    for i, name in enumerate(order):
        a = first + i * 2 * math.pi / 3
        # Each arm swept back against the turn, so a still picture already rolls.
        def at(r: float, late: float, a: float = a) -> Point:
            return cx + math.cos(a - late) * r, cy + math.sin(a - late) * r
        lively = i == 0
        out_to = 49 if lively else 47
        arms.append(limb([at(6, 1.6), at(21, 1.15), at(34, 0.62), at(out_to - 6, 0.1)], [8.0, 8.4, 7.4, 6.0], seed=i + 3, **WOOD))
        for r, late in ((25, 0.98), (29.4, 0.8)):
            p, q = at(r - 6.4, late + 0.24), at(r + 6.4, late - 0.18)
            arms.append(_rope([p, q], 2.7))
        heads += put(name, at(out_to, 0.0), 1.36 if lively else 0.86, (0.3 if pose == "slam" and lively else 0.0) + (0.5 if dz else 0.0), dz)
    # The hub: the cord coiled flat like a snail, its loose end flying behind the turn.
    hub: list[Part] = []
    coil = [(cx + math.cos(t) * (21 - t * 1.18), cy + math.sin(t) * (21 - t * 1.18)) for t in [n * 0.32 for n in range(52)]]
    tail = [(cx + 21, cy), (cx + 25, cy + 14), (cx + 17, cy + 28), (cx + 21, cy + 38)] if pose != "open" else [(cx + 21, cy), (cx + 26, cy + 14), (cx + 25, cy + 26), (cx + 26, cy + 38)]
    for lean in (-4.0, -1.2, 1.6, 4.4):
        hub.append(rod((tail[-1][0], tail[-1][1] - 2), (tail[-1][0] + lean + 1, tail[-1][1] + 7), 1.1, 0.5, material="Oil", seam=False))
    hub.append(_rope(tail, 3.4))
    hub.append(relit(ball((cx, cy), 21, 21, material="Oil"), 0.9, 2.0))
    for k in range(0, 51, 6):
        hub.append(relit(limb(coil[k:k + 8], [4.3, 4.3], smooth=False, **CORD), 0.3, 0.78))
    return sized(arms + hub + heads, 0.86, (75, 138))


def apart(pose: str = "still") -> list[Part]:
    """After the cord: the three alone."""
    out: list[Part] = []
    for name, x in (("flare", 38.0), ("rime", 80.0), ("cairn", 132.0)):
        lean = {"flare": -5, "rime": 6, "cairn": 0}[name]
        out += [limb([(x + lean, 134), (x - lean * 0.4, 112), (x, 90)], [3.4, 4.6, 5.0], seed=4, **WOOD)]
        out += put(name, (x + (2 if name != "rime" else 8), 80 if name != "rime" else 76), 0.88)
        out += [_rope([(x - 6, 104), (x + 6, 102)], 2.4), _rope([(x - 6, 109), (x + 6, 107)], 2.4), _rope([(x + 5, 106), (x + 12, 112), (x + 9, 121)], 1.5)]
    return out
