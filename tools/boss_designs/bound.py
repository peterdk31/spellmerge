# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bound Three: three long staffs bound into one, two directions, on the same three heads (which are
also the three staffs once the cord snaps)."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (170, 184)
FLOOR = 178.0
WOOD = dict(material="Wood", surface="grain")
CORD = dict(material="Oil", surface="twist")


def _rope(points: list[Point], r: float) -> Part:
    return relit(limb(points, [r, r], **CORD), 0.0, 0.42)


# --- the heads, each about (0, 0), looking right ----------------------------------------------------
# A head's moods: "" (its own tired look), "fierce" (its turn), "asleep", "dazed"; with "_left" it looks left.

def _look(mood: str, look: Point) -> Point:
    return (-look[0], look[1]) if mood.endswith("left") else look


def _lids(mood: str, rest: tuple[tuple[float, float], tuple[float, float]]) -> list[tuple[float, float] | None]:
    """How far down each eye's lid is: a frown opened wide when it is fierce, shut when it sleeps."""
    if mood == "dazed":
        return [None, None]
    if mood == "asleep":
        return [(1.0, 1.0), (1.0, 1.0)]
    if mood.startswith("fierce"):
        return [(0.0, 0.3), (0.3, 0.0)]
    return list(rest)


def flare_mane(blown: float = 0.0) -> list[Part]:
    """Its fire, blown back like a mane; `blown` (turns) is how far through its flicker."""
    def lick(points: list[Point], far: float) -> list[Point]:
        out = []
        for i, (x, y) in enumerate(points):
            k = far * math.sin(math.tau * blown + i * 2.4) if i % 2 and i < len(points) - 1 else 0.0
            n = math.hypot(x, y) or 1.0
            out.append((x + x / n * k, y + y / n * k))
        return out
    mane = [(4, -12), (-2, -24), (-7, -17), (-16, -31), (-17, -19), (-30, -25), (-24, -12), (-35, -8), (-23, -2), (-27, 7), (-14, 8), (0, 6)]
    inner = [(3, -10), (-3, -18), (-8, -12), (-15, -22), (-15, -12), (-24, -14), (-17, -6), (-23, -2), (-12, 3), (0, 4)]
    core = [(2, -7), (-6, -12), (-9, -7), (-15, -8), (-10, -2), (0, 2)]
    return [
        relit(mass(lick(mane, 4.0), rim=5, lean=0.4, smooth=False, material="Fire", seam=False), -0.3, 2.0),
        mass(lick(inner, 2.6), rim=2, lean=0, smooth=False, colour="#ffa23c", seam=False),
        mass(lick(core, 1.4), rim=2, lean=0, smooth=False, colour="#fff3a6", seam=False),
    ]


def flare(mood: str = "") -> list[Part]:
    """A charred knot with its fire blown back like a mane."""
    return flare_mane() + flare_knot(mood)


def flare_knot(mood: str = "") -> list[Part]:
    """The knot alone, its fire left out."""
    out: list[Part] = []
    out.append(mass([(-11, -5), (-6, -12), (4, -13), (13, -8), (16, 1), (12, 10), (2, 13), (-8, 9), (-12, 3)], rim=4.5, lean=0.7, seed=4, **WOOD, cracks=[[(-8, 2), (-4, 5), (-5, 9)], [(2, 9), (6, 7)]]))
    # Embers in its cracks.
    out += [limb([(-9, 3), (-5, 6), (-6, 10)], [0.9, 0.5], material="Fire", colour="#ffa23c", seam=False), limb([(3, 11), (7, 8), (11, 9)], [0.8, 0.5], colour="#e0592f", seam=False)]
    lids = _lids(mood, ((0.18, 0.5), (0.52, 0.2)))
    out += eye((-1, -2), 4.6, 4.6, _look(mood, (0.6, 0.2)), lids[0], white="#fff3a6", shade="#ffa23c", dazed=mood == "dazed")
    out += eye((9, -1.6), 4.2, 4.6, _look(mood, (0.6, 0.2)), lids[1], white="#fff3a6", shade="#ffa23c", dazed=mood == "dazed")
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
    lids = _lids(mood, ((0.42, 0.55), (0.55, 0.42)))
    out += eye((-0.6, -1.4), 4.4, 4.0, _look(mood, (0.5, 0.3)), lids[0], lid_material="Ice", dazed=dz)
    out += eye((8.2, -1.0), 3.8, 3.8, _look(mood, (0.5, 0.3)), lids[1], lid_material="Ice", dazed=dz)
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
        elif mood == "asleep":
            out.append(limb([(cx - 3.4, 1.0), (cx, 2.0), (cx + 3.4, 1.0)], [0.6, 0.6], colour="#a87a1c", seam=False))
        else:
            wide = 0.6 if mood.startswith("fierce") else 0.0
            pupil = cx + (-1.1 if mood.endswith("left") else 1.1)
            out += [ball((cx, 0.8), 4.0 + wide, 3.2 + wide, colour="#fff3a6" if wide else "#f2c230", seam=False), ball((pupil, 1.0), 1.4, 2.4, colour=OUTLINE, seam=False)]
    out += [ball((-13, 11), 1.6, 1.6, material="Spark", glint=True), ball((14, 12), 1.6, 1.6, material="Spark", glint=True)]
    out += tuft((-10, -20.4), 7, -0.3, 3)
    return out


HEADS = {"flare": flare, "rime": rime, "cairn": cairn}


def put(name: str, at: Point, scale: float, turn: float = 0.0, mood: str = "") -> list[Part]:
    return turned(HEADS[name](mood), (0.0, 0.0), turn, at, scale)


def _ends(at: Point, blown: float) -> list[Part]:
    """The cord's two loose ends, flying from its knot."""
    out: list[Part] = []
    x, y = at
    for end in ([(x, y), (x - 12, y - 3 - blown), (x - 22, y + 5 - blown), (x - 34, y + 1 - blown * 1.6)], [(x, y + 3), (x - 9, y + 10), (x - 17, y + 17 - blown), (x - 27, y + 16 - blown)]):
        ex, ey = end[-1]
        out += [rod((ex + 2, ey), (ex - 6, ey + lean), 1.0, 0.4, material="Oil", seam=False) for lean in (-3.4, -1.0, 1.4, 3.8)]
        out.append(_rope(end, 2.7))
    out += [_rope([(x - 6, y + 4), (x - 4, y - 5), (x + 5, y - 5), (x + 7, y + 3)], 3.8), _rope([(x - 6, y - 1), (x + 1, y + 3), (x + 7, y + 5)], 3.9)]
    return out


def _braid(axis: list[Point], wide: float, r: float, turns: float) -> list[Part]:
    """Three shafts wound round each other along `axis`, foot first, each over the next in turn."""
    chunks: list[tuple[float, Part]] = []
    steps = 60
    for strand in range(3):
        shift = strand * 2 * math.pi / 3
        count = int(turns) + 2
        for n in range(-1, count):
            pts = []
            for k in range(9):
                phase = 2 * math.pi * n + math.radians(-112 + 28 * k)
                t = (phase - shift) / (2 * math.pi * turns)
                if 0 <= t <= 1:
                    (x, y), (dx, dy) = along(axis, round(t * steps) / steps)
                    off = math.sin(phase) * wide
                    pts.append((x - dy * off, y + dx * off))
            if len(pts) >= 2:
                chunks.append(((2 * math.pi * n - shift) / turns, limb(pts, [r, r], seed=strand * 3 + 2, **WOOD)))
    return [part for _, part in sorted(chunks, key=lambda c: c[0])]


# --- the Braid: grown into one another ------------------------------------------------------------------

def braid(pose: str = "still") -> list[Part]:
    """One thick twisted staff that parts at the top into three, and whoever's turn it is leans out."""
    dz = "dazed" if pose == "open" else ""
    axis: list[Point] = {"slam": [(70, 172), (64, 138), (72, 104), (86, 78)], "open": [(80, 172), (89, 138), (79, 106), (85, 84)]}.get(pose, [(76, 172), (85, 138), (77, 104), (84, 74)])
    top = axis[-1]
    x, y = top
    if pose == "slam":
        necks = [("flare", (x - 24, y - 26), 0.82, -0.4, 5.4), ("rime", (x + 0, y - 40), 0.8, -0.2, 5.4), ("cairn", (x + 42, y + 14), 1.06, 0.3, 6.4)]
    elif pose == "open":
        necks = [("flare", (x - 30, y - 6), 0.82, 0.5, 5.2), ("rime", (x + 29, y - 2), 0.8, 0.5, 5.2), ("cairn", (x + 1, y - 36), 0.92, -0.25, 5.8)]
    else:
        necks = [("flare", (x - 33, y - 20), 0.84, -0.1, 5.2), ("rime", (x + 32, y - 22), 0.82, 0.12, 5.2), ("cairn", (x - 1, y - 44), 0.98, 0.04, 6.0)]
    out: list[Part] = []
    heads: list[Part] = []
    for i, (name, to, size, turn, r) in enumerate(necks):
        side = to[0] - x
        bend = (x + side * 0.72, y - 2 + (to[1] - y) * (0.2 if name != "cairn" else 0.5))
        out.append(limb([(x + (i - 0.5) * 4 - 2, y + 8), bend, to], [6.0, r, r * 0.92], seed=i + 2, **WOOD))
        heads += put(name, to, size, turn, dz)
    out += _braid(axis, 5.2, 4.9, 2.3)
    foot = axis[0]
    out += [limb([(foot[0] - 1, foot[1] - 5), (foot[0], foot[1] + 1)], [8.6, 7.0], material="Stone"), band(axis, 0.07, 8.4, 2.0, material="Spark")]
    # The cord: three windings, the topmost tied.
    for t, n in ((0.3, 2), (0.9, 3)):
        out += [relit(band(axis, t + 0.036 * k, 9.8, 2.8, 2.0, **CORD), 0.0, 0.42) for k in range(n)]
    knot = along(axis, 0.94)[0]
    return grown(out + heads + _ends((knot[0] - 4, knot[1]), 6 if pose == "slam" else 0), 0.86, foot)


# --- the Sheaf: carried off under one arm ----------------------------------------------------------------

def sheaf(pose: str = "still") -> list[Part]:
    """Three straight old staffs of three lengths, side by side, one cord wound round them all the way down."""
    dz = "dazed" if pose == "open" else ""
    lean = {"slam": 0.5, "open": -0.16}.get(pose, 0.17)
    lifts = {"slam": (0.0, 0.0, -10.0)}.get(pose, (0.0, 0.0, 0.0))
    foot = 174.0
    x = 80.0
    staffs = (("rime", x + 11, 84.0, 0.84, lifts[0], 5.0), ("flare", x - 11, 62.0, 0.88, lifts[1], 5.0), ("cairn", x, 32.0, 1.02, lifts[2], 6.0))
    out: list[Part] = []
    heads: list[Part] = []
    for i, (name, sx, top, size, lift, r) in enumerate(staffs):
        out.append(limb([(sx * 0.4 + x * 0.6, foot - abs(sx - x) * 0.5), (sx, 130), (sx + (sx - x) * 0.25, top + lift)], [r * 0.9, r, r * 0.95], seed=i * 3 + 2, cracks=[[(sx - 1, 130), (sx + 1, 118)]], **WOOD))
        away = {"rime": 14, "flare": -10, "cairn": 0}[name]
        heads += put(name, (sx + away, top + lift - 6), size, {"rime": 0.2, "flare": -0.12, "cairn": 0.0}[name], dz)
    axis = [(x, foot), (x, 100.0)]
    out.append(limb([(x, foot - 4), (x, foot + 1)], [8.4, 6.6], material="Stone"))
    if pose != "open":
        for k in range(9):
            y = 148 - k * 5.0
            w = 13.0 + k * 0.4
            out.append(_rope([(x - w, y + 3.4), (x, y + 1), (x + w, y - 3.4)], 2.3))
    else:
        for k in range(4):
            y = 146 - k * 5.0
            out.append(_rope([(x - 12, y + 3), (x, y + 1), (x + 12, y - 3)], 2.3))
    parts = out + heads + _ends((x - 5, 101 if pose != "open" else 124), 5 if pose == "slam" else 0)
    return grown(turned(parts, (x, foot), lean, (x - {"slam": 20, "open": -6}.get(pose, 8), foot)), 0.85, (x - {"slam": 20, "open": -6}.get(pose, 8), foot))


def apart(pose: str = "still") -> list[Part]:
    """After the cord: the three alone, each a whole staff."""
    out: list[Part] = []
    for name, x, top in (("flare", 36.0, 74.0), ("rime", 80.0, 66.0), ("cairn", 128.0, 78.0)):
        lean = {"flare": -4, "rime": 5, "cairn": 0}[name]
        out += [limb([(x + lean, FLOOR - 5), (x - lean * 0.5, 128), (x, top + 8)], [3.6, 4.6, 5.0], seed=4, **WOOD)]
        out += put(name, (x + (2 if name != "rime" else 8), top), 0.86)
        out += [_rope([(x - 6, 124), (x + 6, 122)], 2.2), _rope([(x - 6, 129), (x + 6, 127)], 2.2), _rope([(x + 5, 126), (x + 12, 132), (x + 9, 141)], 1.5)]
    return out
