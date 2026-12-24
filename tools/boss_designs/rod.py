# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Fishing Rod: a long bending staff, two directions."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (180, 190)
FLOOR = 183.0
CANE = dict(material="Wood", surface="grain")
BRASS = dict(material="Spark")


def _hook(at: Point, k: float = 1.0, turn: float = 0.0) -> list[Part]:
    iron = dict(material="Bone")
    parts = [
        limb([(0, 0), (0, 13), (-1, 20), (-7, 24), (-14, 21), (-15.6, 13)], [2.0, 2.2, 2.4, 2.4, 2.0, 0.7], **iron),
        poly([(-15.6, 12), (-10, 17), (-13.4, 18.6)], bevel=0.7, **iron),
        ring((0, -1), 2.6, 1.0, **iron),
    ]
    return turned(parts, (0, 0), turn, at, k)


def _line(a: Point, b: Point, sag: float = 0.0) -> list[Part]:
    mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + sag)
    return [limb([a, mid, b], [0.55, 0.55], colour="#f4f1ea")]


def _fly(at: Point, turn: float, k: float = 1.0, flip: int = 1) -> list[Part]:
    """A feathered fly."""
    f = flip
    parts = [
        poly([(0, -2.6), (8 * f, -6.4), (17 * f, -4.4), (12 * f, -2.6), (18.6 * f, 0.4), (11 * f, 0.8), (14 * f, 4.0), (6 * f, 3.4), (0, 2.6)], material="Water", bevel=1.1, cracks=[[(1 * f, 0), (12 * f, -2.4)]]),
        ball((-1 * f, 0), 3.2, 2.8, **BRASS),
    ]
    return turned(parts, (0, 0), turn, at, k)


def _bobber(at: Point, r: float, turn: float = 0.0) -> list[Part]:
    parts = [
        limb([(0, -r - 4), (0, r + 3)], [1.3, 1.3], **CANE),
        mass([(r * math.cos(t / 8 * math.pi), r * 1.05 * math.sin(t / 8 * math.pi)) for t in range(16)], rim=r * 0.6, lean=0.7, material="Bone"),
        clip(mass([(r * math.cos(t / 8 * math.pi), r * 1.05 * math.sin(t / 8 * math.pi)) for t in range(16)], rim=r * 0.6, lean=0.7, material="Fire"), lambda x, y: y < -r * 0.05),
    ]
    return turned(parts, (0, 0), turn, at)


def _reel(c: Point, k: float = 1.0) -> list[Part]:
    """A small brass reel on the shaft, its crank out."""
    parts = [limb([(0, 0), (14, 7)], [2.4, 2.2], material="Stone"), ball((15, 8), 4.2, 4.2, material="Bone", glint=True), ball((0, 0), 11.5, 11.5, **BRASS), ball((0, 0), 8.2, 8.2, material="Stone"), ball((0, 0), 3.2, 3.2, glint=True, **BRASS)]
    return turned(parts, (0, 0), 0.0, c, k)


def _grip(line: list[Point]) -> list[Part]:
    """Cork where the hand goes, a rubber foot, brass at both ends."""
    (x, y), _ = along(line, 0.0)
    return [relit(stretch(line, 0.04, 0.26, 8.0, material="Skin", surface="pores"), 0.34, 0.86), limb([(x, y - 3), (x, y + 2)], [8.6, 8.2], material="Stone"), band(line, 0.05, 8.0, 2.0, **BRASS), band(line, 0.27, 7.6, 2.0, **BRASS)]


# --- the Lure: a carved fish on a long staff, its rod's tip a lantern before its mouth -------------------

def lure(pose: str = "still") -> list[Part]:
    dz = pose == "open"
    line: list[Point] = [(66, 176), (59, 142), (67, 108), (76, 78)]
    turn = -0.04
    if pose == "pull":
        line, turn = [(80, 176), (68, 146), (62, 116), (64, 90)], -0.3
    elif dz:
        line, turn = [(60, 176), (62, 146), (74, 118), (86, 98)], 0.36
    at = line[-1]
    out = [limb(line, [6.8, 6.6, 6.4, 6.8], seed=4, **CANE)] + [band(line, t, 7.4, 1.9, **BRASS) for t in (0.44, 0.62, 0.8)] + _grip(line)
    out += _reel(along(line, 0.36)[0])
    # The head, about (0, 0) where the shaft goes in: a pike's jaw cut from driftwood.
    tip = [(-8, -46), (-4, -68), (20, -84), (52, -78), (66, -56)]
    head = [limb(tip, [5.0, 4.4, 3.4, 2.6, 1.8], seed=6, **CANE)] + [band(tip, t, 4.6 - t * 2.4, 1.6, **BRASS) for t in (0.25, 0.5, 0.75)] + [ring((66, -55), 3.4, 1.5, **BRASS)]
    fin = [poly([(-22, -34), (-44, -48), (-37, -34), (-49, -26), (-36, -22), (-45, -8), (-20, -14)], material="Water", bevel=1.6, cracks=[[(-24, -28), (-42, -40)], [(-24, -22), (-42, -22)]])]
    gape = {"still": 0.0, "pull": 0.2, "open": -0.24}[pose]
    jaw = [relit(mass([(-20, -20), (0, -14), (26, -13), (50, -19), (51, -11), (34, 0), (12, 7), (-8, 6), (-20, -4)], rim=5, lean=0.9, seed=9, **CANE), 0.3, 0.8)]
    teeth_low = [p for x, y in ((14, -14), (26, -14), (38, -16)) for p in turned([limb([(0, 3), (0, -4), (-1.6, -9)], [2.0, 1.9, 0.5], material="Bone")], (0, 0), 0.1, (x, y), 0.95)]
    skull = [relit(mass([(-26, -10), (-29, -28), (-20, -46), (-2, -54), (18, -50), (38, -40), (56, -28), (54, -20), (30, -20), (6, -19), (-8, -8)], rim=6, lean=0.9, seed=3, cracks=[[(20, -44), (30, -36)], [(-18, -14), (-12, -22)]], **CANE), 0.26, 0.8)]
    teeth_up = [p for x, y in ((12, -20), (24, -21), (36, -21), (47, -22)) for p in turned([limb([(0, -3), (0, 4), (1.6, 9)], [2.0, 1.9, 0.5], material="Bone")], (0, 0), 0.05, (x, y), 0.95)]
    skull = teeth_up + skull + [limb([(-24, -9), (-10, -9), (2, -17), (28, -19), (55, -20)], [1.6, 1.8, 1.8, 1.8, 1.6], **BRASS)]
    floats: list[Part] = []
    for (x, y, r) in ((20.0, -47.0, 11.0), (-3.0, -44.0, 14.5)):
        floats += _bobber((x, y), r, 0.12)[1:] + eye((x + r * 0.2, y + 1.5), r * 0.64, r * 0.68, (0.6, 0.2), None if dz else ((0.0, 0.26) if r > 13 else (0.24, 0.0)), lid_material="Fire", dazed=dz)
    throat = [mass([(-6, -20), (30, -22), (52, -22), (48, -8), (12, -4)], rim=1, lean=0, colour=OUTLINE)]
    head += fin + throat + turned(teeth_low + jaw, (-14, -10), gape) + skull + floats
    out += turned(head, (0, 0), turn, at, 0.82) + [band(line, 0.95, 9.0, 2.6, **BRASS)]
    if pose == "still":
        end = _put_point((66, -54), turn, at, 0.82)
        out = _line(end, (end[0], end[1] + 24)) + out + _hook((end[0], end[1] + 26), 1.0) + _fly((end[0] - 1, end[1] + 27), 0.5, 0.85, 1) + _fly((end[0] - 1, end[1] + 27), -0.5, 0.85, -1)
    return grown(out, 0.85, line[0])


def _put_point(p: Point, by: float, to: Point, size: float) -> Point:
    """Where `p` of a head drawn about (0, 0) lies once it is turned by `by`, sized and put at `to`."""
    return to[0] + (p[0] * math.cos(by) - p[1] * math.sin(by)) * size, to[1] + (p[0] * math.sin(by) + p[1] * math.cos(by)) * size


# --- the Long Bend: one great arc from its foot to its tip, strung like a bow ----------------------------

def bend(pose: str = "still") -> list[Part]:
    dz = pose == "open"
    line: list[Point] = [(62, 176), (52, 142), (46, 106), (50, 68), (72, 32), (106, 20), (134, 36), (142, 62)]
    if pose == "pull":
        line = [(78, 176), (60, 146), (42, 114), (32, 78), (40, 42), (66, 22), (98, 24), (120, 44)]
    elif dz:
        line = [(62, 176), (54, 146), (50, 114), (58, 82), (82, 56), (112, 56), (132, 80), (134, 108)]
    thick = [7.2, 7.0, 6.8, 6.4, 5.4, 4.2, 3.0, 1.9]
    tip = line[-1]
    out = [limb(line, thick, seed=4, **CANE)] + [band(line, t, 7.8 - t * 5.0, 1.9, **BRASS) for t in (0.36, 0.44, 0.62, 0.72, 0.82, 0.91)] + _grip([along(line, k * 0.26)[0] for k in (0, 0.5, 1.0, 1.5, 2.0)])
    out.append(ring((tip[0], tip[1] + 1), 3.6, 1.6, **BRASS))
    # The reel in the crook of it, big as a shield: its face.
    (sx, sy), _ = along(line, 0.5)
    c = (sx + 27, sy + 12)
    seat = [limb([(sx, sy - 4), (c[0] - 12, c[1] - 6)], [5.0, 5.0], material="Stone"), limb([(sx - 2, sy + 16), (c[0] - 12, c[1] + 10)], [4.4, 4.4], material="Stone")]
    r = 26.0
    head = [limb([(c[0] + 14, c[1] + 16), (c[0] + 27, c[1] + 26)], [3.4, 3.0], material="Stone"), limb([(c[0] + 31, c[1] + 19), (c[0] + 25, c[1] + 32)], [4.4, 4.8], material="Bone"), ball(c, r, r, **BRASS), ball(c, r - 4.6, r - 4.6, material="Wood")]
    held = lambda x, y: math.hypot(x - c[0], y - c[1]) < r - 4.8  # noqa: E731
    for n in range(-5, 6):
        y = c[1] + n * 4.3
        head.append(clip(relit(limb([(c[0] - 24, y + 1.5), (c[0], y + 0.4), (c[0] + 24, y - 1.5)], [2.3, 2.4, 2.3], material="Bone"), 0.24 + 0.05 * n, 0.88 + 0.02 * n), held))
    head += [ball((c[0] + math.cos(a * math.pi / 4 + 0.3) * (r - 2.3), c[1] + math.sin(a * math.pi / 4 + 0.3) * (r - 2.3)), 1.3, 1.3, material="Stone", glint=True) for a in range(8)]
    head += eye((c[0] - 9.4, c[1] - 1), 9.0, 10.0, (0.7, 0.1), None if dz else (0.06, 0.34), lid_material="Water", dazed=dz) + eye((c[0] + 9.4, c[1] - 1), 8.4, 9.2, (0.7, 0.1), None if dz else (0.34, 0.06), lid_material="Water", dazed=dz)
    head += _fly((c[0] - 4, c[1] - 12), -0.3, 1.0, -1) + _fly((c[0] + 4, c[1] - 12), 0.3, 1.0, 1)
    if pose == "still":
        # Strung from its tip to its foot like a bow, the hook in the last ring.
        hooked = (tip[0], tip[1] + 34)
        out = _line(tip, hooked) + out + _hook(hooked, 1.05) + _fly((hooked[0] - 1, hooked[1] + 1), 0.5, 0.85, 1) + _fly((hooked[0] - 1, hooked[1] + 1), -0.5, 0.85, -1)
    return grown(out + seat + head, 0.88, line[0])


def hook(pose: str = "still") -> list[Part]:
    return _hook((85, 60), 0.9, -0.25)
