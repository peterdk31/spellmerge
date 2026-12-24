# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Fishing Rod, two directions."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403
from shapes import _FACING as _FACING_OF

SIZE = (170, 140)
CANE = dict(material="Wood", surface="grain")
BRASS = dict(material="Spark")


def _cane(path: list[Point], thick: list[float], rings: list[float]) -> list[Part]:
    """The rod bent along `path`, whipped with brass at `rings` (shares of its length)."""
    line = curve(path)
    out = [limb(path, thick, seed=4, **CANE)]
    for at in rings:
        i = min(len(line) - 2, int(at * (len(line) - 1)))
        (ax, ay), (bx, by) = line[i], line[i + 1]
        n = math.hypot(bx - ax, by - ay) or 1
        ux, uy = (bx - ax) / n, (by - ay) / n
        k = at * (len(thick) - 1)
        r = thick[int(k)] + (thick[min(len(thick) - 1, int(k) + 1)] - thick[int(k)]) * (k - int(k)) + 1.1
        out.append(limb([(ax - uy * r * 0.7 - ux, ay + ux * r * 0.7 - uy), (ax + uy * r * 0.7 - ux, ay - ux * r * 0.7 - uy)], [1.9, 1.9], smooth=False, **BRASS))
    return out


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


# --- the Catch: bent double under everything it ever caught -------------------------------------------

def _bundle(at: Point, k: float = 1.0, turn: float = 0.0) -> list[Part]:
    """A net, and what a week's fishing brought: a boot, a tin, a bone, a starfish, and the wizard's hat."""
    sack = [(-7, 3), (6, 3), (17, 14), (23, 28), (20, 41), (8, 49), (-8, 49), (-21, 40), (-23, 27), (-16, 12)]
    out: list[Part] = []
    # What sticks out: the hat on top of it, a boot at the side.
    out += [mass([(10, 10), (14, 0), (24, -9), (36, -15), (30, -5), (31, 5), (28, 15)], rim=5, lean=0.6, material="Spark"), limb([(5, 7), (18, 14), (33, 20)], [2.8, 3.2, 2.6], material="Spark"), limb([(13, 6), (22, 10), (29, 11)], [2.0, 2.0], material="Fire", seam=False)]
    out += [mass([(-14, 18), (-22, 12), (-29, 16), (-28, 25), (-36, 29), (-38, 35), (-30, 37), (-18, 32)], rim=4, lean=0.7, material="Wood", surface="pores"), limb([(-38, 36), (-30, 38.4), (-22, 35)], [1.7, 1.7], material="Stone")]
    out.append(relit(mass(sack, rim=8, lean=0.9, material="Water"), 0.35, 0.9))
    held = inside(sack)
    # A tin, a starfish, a bone, pressed against the mesh.
    out += turned([box(-6, -8, 6, 8, corner=1.5, bevel=2.0, material="Bone"), box(-6, -3, 6, 3, material="Fire", seam=False)], (0, 0), 0.35, (6, 31))
    star = [(math.cos(i * math.pi / 5 - 1.4) * (9 if i % 2 == 0 else 4), math.sin(i * math.pi / 5 - 1.4) * (9 if i % 2 == 0 else 4)) for i in range(10)]
    out += turned([poly(star, bevel=1.6, material="Fire", surface="pores")], (0, 0), 0.2, (-9, 25))
    out += [limb([(-10, 42), (3, 45)], [1.7, 1.7], material="Bone"), ball((-11, 41), 2.4, 2.0, material="Bone"), ball((4, 45.4), 2.4, 2.0, material="Bone")]
    # The mesh over it all.
    for n in range(-6, 7):
        for s in (-1, 1):
            x = n * 9.0
            out.append(clip(limb([(x - s * 30, -4), (x, 26), (x + s * 30, 54)], [0.75, 0.75], colour="#d4d0e0" if s > 0 else "#a39fb8", seam=False), held))
    out += [limb([(-8, 5), (7, 5)], [2.2, 2.2], **CANE), limb([(0, -4), (0, 4)], [1.3, 1.3], material="Bone")]
    return turned(out, (0, 0), turn, at, k)


def catch(pose: str = "still") -> list[Part]:
    dz = pose == "open"
    path: list[Point] = [(50, 120), (38, 96), (30, 70), (36, 42), (58, 20), (88, 13), (114, 24), (126, 44)]
    sack_at, swing = (124.0, 52.0), 0.06
    if pose == "pull":
        path = [(58, 122), (40, 102), (26, 80), (18, 54), (24, 30), (42, 14), (62, 14), (76, 24)]
        sack_at, swing = (22.0, 84.0), 0.5
    if dz:
        path = [(50, 120), (42, 98), (38, 72), (48, 46), (70, 32), (96, 34), (114, 52), (120, 78)]
        sack_at = (74.0, 84.0)
    thick = [6.6, 6.2, 5.8, 5.2, 4.4, 3.6, 2.8, 2.0]
    tip = path[-1]
    out: list[Part] = []
    rings = [0.16, 0.34, 0.5, 0.66, 0.82]
    if pose == "still":
        out += _line(tip, (126, 52)) + _bundle(sack_at, 0.98, swing)
    # Its grip, the foot it stands on.
    foot = [relit(limb([(58, 129), (54, 124), (48, 113)], [8.4, 8.2, 7.6], material="Skin", surface="pores"), 0.34, 0.86), limb([(59.6, 130), (57.6, 127)], [8.8, 8.6], material="Stone"), limb([(41, 113), (54, 109)], [2.6, 2.6], **BRASS)]
    out += _cane(path, thick, rings) + foot + [ring((tip[0], tip[1] + 1), 3.4, 1.5, **BRASS)]
    # Its reel: a head as big as a barrel, wound with line, looking out of the spool.
    c = (62.0, 84.0) if not dz else (66.0, 90.0)
    head = [
        limb([(c[0] - 24, c[1] - 6), (c[0] - 31, c[1] - 9)], [4.6, 4.6], material="Stone"),
        ball(c, 27.0, 26.0, **BRASS),
        ball(c, 22.6, 21.6, material="Wood"),
    ]
    held = lambda x, y: ((x - c[0]) / 22.4) ** 2 + ((y - c[1]) / 21.4) ** 2 < 1.0  # noqa: E731
    for n in range(-5, 6):
        y = c[1] + n * 4.3
        head.append(clip(relit(limb([(c[0] - 24, y + 1.5), (c[0], y + 0.4), (c[0] + 24, y - 1.5)], [2.3, 2.4, 2.3], material="Bone"), 0.24 + 0.05 * n, 0.88 + 0.02 * n), held))
    for a in range(8):
        t = a * math.pi / 4 + 0.3
        head.append(ball((c[0] + math.cos(t) * 24.8, c[1] + math.sin(t) * 23.8), 1.3, 1.3, material="Stone", glint=True))
    head += eye((c[0] - 9.0, c[1] - 1), 9.4, 10.6, (0.75, 0.0), None if dz else (0.0, 0.24), lid_material="Skin", dazed=dz)
    head += eye((c[0] + 9.6, c[1]), 8.0, 9.4, (0.75, 0.0), None if dz else (0.24, 0.0), lid_material="Skin", dazed=dz)
    head += _fly((c[0] - 5, c[1] - 15), -0.42, 0.95, -1) + _fly((c[0] + 5, c[1] - 12), 0.12, 0.9, 1)
    # The crank at its back.
    head = [limb([(c[0] - 20, c[1] + 10), (c[0] - 34, c[1] + 16)], [3.2, 2.8], material="Stone"), limb([(c[0] - 33, c[1] + 10), (c[0] - 37, c[1] + 22)], [4.0, 4.4], material="Bone")] + head
    out += turned(head, c, 0.0, (c[0] + 4, c[1] - 1), 1.2)
    if pose == "pull":
        out = _bundle((40, 76), 1.0, 0.3) + out
    if dz:
        out = out + _bundle((104, 82), 1.12, -0.2)
    return sized(out, 0.88, (70, 138))


# --- the Angler: its basket has learned to open by itself ------------------------------------------------

def _weave(shape: list[Point], cx: float, seed: int, smooth: bool = True) -> list[Part]:
    """Wicker: thin willow plaited over and under upright stakes, its shade the whole basket's."""
    held = inside(shape, smooth)
    ys = [y for _, y in shape]
    body = relit(mass(shape, rim=7, lean=0.95, smooth=smooth, material="Oil"), 0.1, 0.62)
    base = body.test

    def test(x: float, y: float) -> Hit | None:
        hit = base(x, y)
        if hit is None:
            return None
        bow = y + ((x - cx) / 40.0) ** 2 * 5.0
        # Pairs of willow, over and under: two lying, two standing, in turn.
        size = 5.0
        col, row = math.floor(x / size), math.floor(bow / size)
        across, along = (bow % size, x % size) if (col + row) % 2 == 0 else (x % size, bow % size)
        level = 0 if hit.normal == _FACING_OF[0] else (2 if hit.normal == _FACING_OF[2] else 1)
        if along < 0.55:
            level -= 2
        elif across % 2.5 < 0.55:
            level -= 1
        elif 1.5 < along < 3.8 and across % 2.5 < 1.3:
            level += 1
        return Hit(_FACING_OF[min(2, max(0, level))], hit.u, hit.v)

    body.test = test
    return [body]


def angler(pose: str = "still") -> list[Part]:
    dz = pose == "open"
    gape = {"still": 0.0, "pull": -0.22, "open": 0.30}[pose]
    out: list[Part] = []
    # The rod grows out of its back and hangs its lure before its own mouth.
    if pose == "pull":
        path: list[Point] = [(20, 128), (12, 100), (12, 66), (30, 34), (62, 16), (100, 18), (134, 40)]
    elif dz:
        path = [(20, 128), (12, 104), (16, 76), (36, 52), (66, 34), (110, 44), (134, 82)]
    else:
        path = [(20, 128), (10, 98), (12, 62), (32, 28), (66, 10), (102, 10), (130, 28)]
    thick = [6.4, 6.0, 5.6, 4.8, 3.8, 2.8, 1.8]
    tip = path[-1]
    out += _cane(path, thick, [0.2, 0.38, 0.55, 0.72, 0.88])
    out += [relit(limb([(23, 129), (20, 122), (15, 111)], [7.6, 7.6, 7.0], material="Skin", surface="pores"), 0.34, 0.86), limb([(8.6, 111), (22, 108)], [2.6, 2.6], **BRASS)]
    out += [ring((tip[0], tip[1] + 1), 3.4, 1.5, **BRASS)]
    # The basket: a jaw, and in its dark what it has had.
    jaw = [(24, 96), (34, 92), (74, 93), (112, 86), (121, 90), (119, 108), (108, 126), (86, 135), (52, 136), (32, 129), (24, 112)]
    throat = [(28, 78), (60, 66), (112, 66), (117, 92), (76, 102), (28, 100)]
    out.append(mass(throat, rim=1, lean=0, colour=OUTLINE))
    if not dz:
        out += [ball((50, 84), 2.2, 1.9, colour="#d4d0e0", seam=False), ball((58, 83), 2.2, 1.9, colour="#d4d0e0", seam=False), ball((50.7, 84.2), 0.9, 1.2, colour=OUTLINE, seam=False), ball((58.7, 83.2), 0.9, 1.2, colour=OUTLINE, seam=False)]
        out += [mass([(72, 98), (74, 84), (82, 82), (85, 90), (94, 92), (94, 99)], rim=3, material="Wood", surface="pores"), limb([(97, 96), (102, 84)], [1.6, 1.6], material="Bone"), ball((102.6, 82), 2.4, 2.1, material="Bone")]
    out += _weave(jaw, 72, 3)
    # Teeth: hooks along its rim, points up.
    for x, y in ((38, 93), (52, 94), (67, 94.6), (82, 93), (97, 90), (111, 87)):
        out += turned([limb([(0, 3), (0, -3), (-1.6, -8)], [1.8, 1.8, 0.5], material="Bone")], (0, 0), 0.1, (x, y), 1.1)
    out.append(relit(limb([(24, 97), (48, 97), (76, 98), (100, 94), (121, 88)], [3.4, 3.6, 3.6, 3.6, 3.2], material="Skin", surface="twist"), 0.36, 0.8))
    out += [limb([(66, 100), (67, 134)], [3.4, 3.2], material="Oil"), box(62.6, 106, 71.4, 114, corner=1.4, bevel=1.2, **BRASS), box(65, 108, 69, 112, colour=OUTLINE, seam=False)]
    # The lid: its brow, with two floats for eyes.
    lid_shape = [(24, 80), (26, 68), (40, 56), (68, 49), (98, 48), (116, 56), (121, 67), (112, 71), (76, 75), (42, 82), (30, 86)]
    lid = _weave(lid_shape, 72, 5)
    for x, y in ((44, 81), (58, 78), (73, 75.4), (88, 73.6), (103, 71.6)):
        lid += turned([limb([(0, -1), (0, 3), (1.6, 7.4)], [1.8, 1.8, 0.5], material="Bone")], (0, 0), 0.05, (x, y), 1.1)
    lid.append(relit(limb([(27, 84), (48, 80), (76, 75), (102, 71), (120, 66)], [3.4, 3.6, 3.6, 3.6, 3.2], material="Skin", surface="twist"), 0.36, 0.8))
    for x, y, r in ((62.0, 45.0, 15.0), (95.0, 44.0, 12.0)):
        lid += _bobber((x, y), r, 0.12)[1:]
        lid += eye((x + r * 0.22, y + 1.5), r * 0.62, r * 0.66, (0.55, 0.25), None if dz else ((0.0, 0.26) if r > 13 else (0.24, 0.0)), lid_material="Fire", dazed=dz)
    lid += _fly((50, 58), -2.6 + math.pi, 0.95, -1)
    out += turned(lid, (28, 88), gape * 0.8)
    # Its reel for an ear.
    out += [ball((27, 90), 11.4, 11.4, **BRASS), ball((27, 90), 8.0, 8.0, material="Stone"), ball((27, 90), 3.0, 3.0, glint=True, **BRASS), limb([(27, 90), (17, 97)], [1.9, 1.7], material="Stone"), ball((15.6, 98), 3.6, 3.6, material="Bone", glint=True)]
    # In its other poses the line runs to what it hooked: the game draws that.
    if pose == "still":
        lure = (tip[0] + 1, 66.0)
        out = _line((tip[0], tip[1] + 2), lure) + out + _hook(lure, 1.15) + _fly((lure[0] - 1, lure[1] + 1), 0.5, 0.8, 1) + _fly((lure[0] - 1, lure[1] + 1), -0.5, 0.8, -1)
    return sized(out, 0.88, (70, 138))


def hook(pose: str = "still") -> list[Part]:
    return _hook((85, 60), 0.9, -0.25)
