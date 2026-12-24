# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shears: closed, its two handles are one long shaft and its blades one great leaf. Every half has one eye."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (180, 200)
FLOOR = 192.0


def _blade(upper: bool) -> list[Part]:
    """One blade along +x from the pin at (0, 0), its cutting edge toward the other."""
    s = 1 if upper else -1
    line = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (113, 3 * s), (60, 3.0 * s), (20, 3.0 * s), (-6, 6 * s)]
    held = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (110, 0), (60, -1.2 * s), (20, -1.2 * s), (-6, 2 * s)]
    parts = [relit(mass(line, rim=4, lean=0.8, material="Bone", cracks=[[(40, -8 * s), (47, -10 * s)], [(70, -5 * s), (75, -6 * s)]]), 0.22 if upper else 0.5, 0.52 if upper else 0.8)]
    # The ground edge, and the hollow along the blade.
    parts.append(clip(mass(line, rim=2, colour="#f4f1ea", seam=False), lambda x, y, h=inside(held): not h(x, y) and x > 14 and y * s > -2))
    parts.append(limb([(24, -9.5 * s), (52, -8.4 * s), (76, -4.6 * s)], [1.7, 1.5, 0.7], colour="#a39fb8", seam=False))
    for x, y, r in ((33, -13 * s, 1.5), (58, -10 * s, 1.1), (82, -3 * s, 1.0)):
        parts.append(ball((x, y), r, r, material="Wood", seam=False))
    return parts


def _sprig(x: float, y: float, turn: float, size: float) -> list[Part]:
    """A cut leaf, its rib down the middle."""
    leaf = relit(mass([(-3, 0), (3, -5.5), (11, -5), (20, 0), (11, 5), (3, 5.5)], rim=2.5, lean=0.7, material="Leaf"), 0.5, 0.95)
    return turned([leaf, rod((0, 0), (15, 0), 0.55, colour="#2f4022", seam=False)], (0, 0), turn, (x, y), size)


def _socket(upper: bool, dazed: bool, look: Point) -> list[Part]:
    """The wooden root of a blade with its one eye; the angry brow runs on into the blade."""
    s = 1 if upper else -1
    at = (4.0, -10.0 * s)
    lid = None if dazed else ((0.08, 0.36) if upper else (0.06, 0.2))
    out = [relit(ball((3, -9 * s), 15, 14, material="Wood", surface="grain", seed=6), 0.2, 0.74)]
    out += eye(at, 9.6, 9.2, look, lid, dazed=dazed)
    if upper:
        out.append(limb([(-10, -21), (4, -21), (18, -13)], [2.2, 3.8, 3.0], material="Leaf"))
    return out


def _pin(at: Point) -> list[Part]:
    return [ball(at, 6.0, 6.0, material="Spark", glint=True), limb([(at[0] - 3, at[1] + 2), (at[0] + 3, at[1] - 2)], [0.8, 0.8], colour=OUTLINE, seam=False)]


def _handle(line: list[Point], side: int) -> list[Part]:
    """Half of the one long staff it was: round outside, sawn flat and pale inside."""
    parts = [limb(line, [5.4, 5.2, 5.0, 5.4], material="Wood", surface="grain", seed=5 + side)]
    parts.append(limb([(x - side * 3.4, y) for x, y in (along(line, t)[0] for t in (0.06, 0.35, 0.65, 0.92))], [1.7, 1.6, 1.6, 1.7], material="Skin", surface="board", seam=False))
    x, y = line[0]
    return parts + [ball((x + side * 1.5, y - 3), 7.6, 6.0, material="Wood", surface="grain", seed=5)]


def _half(line: list[Point], side: int, open_by: float, dazed: bool, look: Point) -> list[Part]:
    """One handle, and its blade from the pin at its top, pointing up; `side` -1 is Left."""
    upper = side < 0
    turn = -1.5708 + side * open_by
    return _handle(line, side) + turned(_blade(upper), (0, 0), turn, line[-1], 0.72) + turned(_socket(upper, dazed, look), (0, 0), turn, (line[-1][0], line[-1][1] - 9), 0.98)


def _garland(at: Point) -> list[Part]:
    """What it cut and never shook off, caught round the pin."""
    parts: list[Part] = []
    for x, y, a, k in ((-13, 10, 2.7, 0.9), (13, 10, 0.4, 0.9), (-8, 14, 2.1, 0.8), (8, 14, 1.0, 0.8)):
        parts += _sprig(at[0] + x * 0.6, at[1] + y * 0.6, a, k)
    return parts


def leaf(pose: str = "still") -> list[Part]:
    """Closed: a staff. The two halves lean on each other all the way down."""
    dazed = pose == "open"
    if pose == "snip":
        pin = (78.0, 98.0)
        left, right = [(62.0, 190.0), (58.0, 160.0), (66.0, 128.0), pin], [(84.0, 190.0), (92.0, 160.0), (88.0, 128.0), pin]
        halves = _half(right, 1, 0.62, False, (-0.2, 0.6)) + _half(left, -1, 0.62, False, (-0.2, 0.6))
        return grown(turned(halves + _garland(pin) + _pin(pin), pin, 0.5, (70, 110)), 0.86, (72, 190))
    line = [(80.0, 190.0), (89.0, 158.0), (79.0, 126.0), (86.0, 98.0)]
    pin = line[-1]
    left, right = [[(x + side * 4.6, y) for x, y in line[:-1]] + [pin] for side in (-1, 1)]
    bound = [stretch(line, 0.4, 0.56, 11.0, material="Fire", surface="wrap"), band(line, 0.39, 11.4, 1.8, material="Spark"), band(line, 0.57, 11.4, 1.8, material="Spark")]
    parts = _half(right, 1, 0.03, dazed, (0.3, 0.6)) + _half(left, -1, 0.03, dazed, (0.3, 0.6)) + bound + _garland(pin) + _pin(pin)
    if pose == "open":
        # Beak down in the lawn: the shaft stands on its head.
        parts = [clip(p, lambda x, y: y < 184) for p in turned(parts, pin, 2.7, (96, 119), 0.92)]
        return parts + tuft((130, 186), 12, -0.2, 5) + tuft((144, 186), 10, 0.4, 4)
    return grown(turned(parts, line[0], 0.08, None), 0.86, line[0])


def half(pose: str = "left") -> list[Part]:
    """Phase two: one blade, one eye, one handle: half a staff each. Left hops, and so does Right."""
    side = -1 if pose == "left" else 1
    line = [(84.0, 190.0), (84.0 + side * 7, 160.0), (84.0 + side * 2, 130.0), (86.0, 106.0)]
    return grown(_half(line, side, 0.12, False, (0.3, 0.6)) + _pin(line[-1]), 0.9, line[0])


# --- the Horns: two curved blades like a ram's ----------------------------------------

def _horn(side: int) -> list[Part]:
    """One curved blade from its root at (0, 0), up and out; the ground edge is inside."""
    outer = [(side * 2, 6), (side * 17, -2), (side * 35, -22), (side * 43, -48), (side * 36, -74), (side * 20, -92)]
    inner = [(side * 20, -92), (side * 25, -70), (side * 26, -48), (side * 17, -26), (side * 2, -14), (-side * 4, -6)]
    shape = outer + inner[1:]
    held = inside([(x + side * 3.4, y) for x, y in shape])
    return [relit(mass(shape, rim=5, lean=0.9, material="Bone", cracks=[[(side * 34, -54), (side * 40, -58)]]), 0.25 if side < 0 else 0.45, 0.6 if side < 0 else 0.86),
            clip(mass(shape, rim=1, colour="#f4f1ea", seam=False), lambda x, y: not held(x, y) and y < -12),
            limb([(side * 21, -14), (side * 33, -36), (side * 36, -58)], [1.6, 1.5, 0.7], colour="#a39fb8", seam=False)] + [ball((side * a, b), r, r, material="Wood", seam=False) for a, b, r in ((29, -22, 1.6), (36, -44, 1.2))]


def horns(pose: str = "still") -> Staff:
    """Its two handles have wound round each other over the years: a staff with a pair of horns, that clap shut."""
    line, turn, gape = {
        "snip": ([(58.0, 190.0), (52.0, 154.0), (66.0, 122.0), (92.0, 102.0)], 0.95, -0.42),
        "open": ([(66.0, 190.0), (58.0, 156.0), (64.0, 124.0), (90.0, 108.0)], 2.5, 0.1),
    }.get(pose, ([(94.0, 190.0), (84.0, 158.0), (92.0, 126.0), (86.0, 98.0)], -0.06, 0.0))
    dazed = pose == "open"
    neck = line[-1]
    # The handles, wound round each other: the one behind, then the one before, stretch by stretch.
    wound: list[tuple[int, Part]] = []
    steps = 7
    for side in (-1, 1):
        for n in range(steps):
            pts = []
            for j in range(5):
                t = (n + j / 4) / steps
                (x, y), (dx, dy) = along(line, t)
                off = side * math.cos(t * steps * math.pi) * 5.0
                pts.append((x - dy * off, y + dx * off))
            wound.append((int((n % 2 == 0) == (side < 0)), limb(pts, [4.9, 4.9], material="Wood", surface="grain", seed=5 + side)))
    x, y = line[0]
    head: dict[str, list[Part]] = {"horns": [], "sockets": [], "eyes": [], "lids": []}
    for side in (-1, 1):
        head["horns"] += turned(_horn(side), (0, 0), side * gape, (side * 7, -14))
        c = (side * 12.0, -12.0)
        head["sockets"].append(relit(ball(c, 14.5, 14, material="Wood", surface="grain", seed=6), 0.2, 0.74))
        head["eyes"] += eye(c, 9.6, 9.4, (-side * 0.2, 0.5), dazed=dazed)
        if not dazed:
            head["lids"] += lidded(c, 9.6, 9.4, (0.02, 0.4) if side < 0 else (0.4, 0.02), "Wood")
    head["ivy"] = [p for a, b, t, k in ((-16, 2, 2.6, 0.9), (15, 3, 0.5, 0.9), (-7, 7, 2.0, 0.8), (7, 7, 1.1, 0.8)) for p in _sprig(a, b, t, k)] + _pin((0, -2))
    pieces = {"handles": [part for _, part in sorted(wound, key=lambda w: w[0])] + [ball((x - 5, y - 3), 6.6, 5.6, material="Wood", surface="grain", seed=5), ball((x + 5, y - 3), 6.6, 5.6, material="Wood", surface="grain", seed=7)],
              "wrap": [stretch(line, 0.42, 0.58, 10.0, material="Fire", surface="wrap"), band(line, 0.41, 10.4, 1.8, material="Spark"), band(line, 0.59, 10.4, 1.8, material="Spark")]}
    pieces |= {name: turned(piece, (0, 0), turn, neck, 0.88) for name, piece in head.items()}
    # Ivy, all the way up, since it stood still for so long.
    pieces["leaves"] = [p for t, s in ((0.14, 1), (0.28, -1), (0.72, 1), (0.84, -1)) for p in _sprig(along(line, t)[0][0] + s * 6, along(line, t)[0][1], 0.5 if s > 0 else 2.7, 0.7)]
    points = {"foot": line[0], "ground": line[0], "grip": along(line, 0.5)[0], "neck": neck, "tip": spot((-20, -106), turn, neck, 0.88), "face": spot((0, -12), turn, neck, 0.88)}
    return Staff(pieces, points, {"head": around(points["face"], 48, 40)}).grown(0.8)
