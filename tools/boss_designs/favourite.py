# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Favourite: a mirror that likes what it sees, in a sun of gold, with its gift bow still on."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

FLOOR = 164.0


def _sun(c: Point, spread: float, bent: bool) -> list[Part]:
    """Gold rays, long and short by turns."""
    parts = []
    for i in range(17):
        a = math.pi * (0.86 + 1.28 * i / 16)
        long = (24.0 if i % 2 == 0 else 14.0) * spread
        if bent and i in (3, 9, 14):
            long *= 0.45
        n, s = (math.cos(a), math.sin(a)), 5.4 if i % 2 == 0 else 4.0
        base = (c[0] + n[0] * 27, c[1] + n[1] * 32)
        tip = (base[0] + n[0] * long, base[1] + n[1] * long)
        if bent and i in (5, 12):
            tip = (tip[0] - n[1] * 13, tip[1] + n[0] * 13)
        parts.append(poly([(base[0] - n[1] * s, base[1] + n[0] * s), tip, (base[0] + n[1] * s, base[1] - n[0] * s)], material="Spark", bevel=2.4))
    return parts


def _mirror(c: Point, mood: str) -> list[Part]:
    x, y = c
    glass = [ball(c, 27, 32, material="Spark", glint=True), ball(c, 22.4, 27.4, colour=OUTLINE, seam=False), relit(ball(c, 21.6, 26.6, material="Ice", seam=False), 0.0, 0.93)]
    pale = lambda px, py: -9 < (px - x) + (py - y) * 0.6 + 14 < 0 or 3 < (px - x) + (py - y) * 0.6 + 14 < 6  # noqa: E731
    glass.append(clip(ball(c, 21.6, 26.6, colour="#f4f1ea", seam=False), pale))
    if mood == "cards":
        # Phase two: your cards, seen in it.
        for dx, dy, turn, ink in ((-10, 15, -0.3, "Fire"), (0, 17.5, 0.0, "Leaf"), (10, 15, 0.3, "Mana")):
            card = [box(-5, -7, 5, 7, material="Bone", corner=1.2), box(-3.2, -4.8, 3.2, 1.8, material=ink, seam=False), rod((-2.6, 4.4), (2.6, 4.4), 0.5, colour=OUTLINE, seam=False)]
            glass += turned(card, (0, 0), turn, (x + dx, y + dy), 0.9)
    for side in (-1, 1):
        e = (x + side * 9.6, y - 1)
        if mood == "admire":
            # Eyes shut, chin up: listening to the applause.
            glass.append(limb([(e[0] - 7, y - 1), (e[0], y + 4), (e[0] + 7, y - 1)], [1.3, 1.6, 1.3], colour=OUTLINE, seam=False))
            for k in (-1, 0, 1):
                glass.append(rod((e[0] + k * 4, y + 3 - abs(k)), (e[0] + k * 6.4, y + 7 - abs(k) * 2), 0.6, colour=OUTLINE, seam=False))
        else:
            lid = {"cracked": (0.05, 0.3) if side < 0 else (0.52, 0.3), "cast": (0.2, 0.3)}.get(mood, (0.5, 0.56) if side < 0 else (0.56, 0.5))
            glass += eye(e, 8.4, 8.8, (-0.3, 0.45), lid, lid_material="Void")
            for k in (0, 1, 2):
                glass.append(rod((e[0] + side * (6.6 + k * 0.9), y - 2 - k * 1.6), (e[0] + side * (11.6 + k * 0.6), y - 4 - k * 3.0), 0.9, 0.5, colour=OUTLINE, seam=False))
        lift = 4 if side > 0 and mood != "cracked" else 0
        glass.append(limb([(e[0] - side * 7, y - 11 - lift), (e[0] + side, y - 15 - lift), (e[0] + side * 9, y - 11 - lift * 1.3)], [1.4, 2.2, 1.0], material="Spark"))
    if mood == "cracked":
        for line in ([(3, -26), (6, -14), (1, -8), (12, 2), (9, 12), (20, 17)], [(1, -8), (-9, -14), (-19, -11)], [(9, 12), (-2, 16), (-6, 26)]):
            glass.append(limb([(x + a, y + b) for a, b in line], [0.8, 0.8, 0.6], smooth=False, colour=OUTLINE, seam=False))
        glass.append(poly([(x + 13, y + 3), (x + 20, y + 6), (x + 19, y + 15), (x + 11, y + 11)], colour="#3d2a2e", seam=False))
    return glass


def _bow(x: float, y: float, torn: bool) -> list[Part]:
    """The ribbon it was given in, and will not take off."""
    red = dict(material="Fire")
    parts = []
    for side in (-1, 1):
        if torn and side > 0:
            tail = [(x, y), (x + 14, y + 16), (x + 18, y + 34), (x + 24, y + 31), (x + 26, y + 38), (x + 32, y + 30), (x + 24, y + 12), (x + 6, y - 4)]
        else:
            tail = [(x, y - 3), (x + side * 22, y + 6), (x + side * 37, y + 26), (x + side * 40, y + 50), (x + side * 52, y + 62), (x + side * 41, y + 63), (x + side * 34, y + 71), (x + side * 26, y + 54), (x + side * 21, y + 32), (x + side * 7, y + 14)]
        parts.append(relit(mass(tail, rim=4, lean=0.8, seam=True, cracks=[[(x + side * 12, y + 8), (x + side * 27, y + 26), (x + side * 33, y + 50)]], **red), 0.48, 0.92))
    for side in (-1, 1):
        drop = 12 if torn and side > 0 else 0
        loop = [(x + side * 2, y - 4), (x + side * 16, y - 17 + drop), (x + side * 35, y - 19 + drop), (x + side * 41, y - 4 + drop), (x + side * 35, y + 11 + drop), (x + side * 16, y + 10 + drop), (x + side * 2, y + 5)]
        parts.append(relit(mass(loop, rim=5, lean=0.8, **red), 0.36, 0.86))
        parts.append(mass([(x + side * 14, y - 5 + drop), (x + side * 27, y - 10 + drop), (x + side * 33, y - 4 + drop), (x + side * 27, y + 3 + drop)], rim=2, colour="#8f2d2a", seam=False))
    parts.append(relit(ball((x, y), 9.5, 9.0, **red), 0.3, 0.8))
    parts.append(limb([(x - 3, y - 7), (x - 4, y + 7)], [0.7, 0.7], colour="#8f2d2a", seam=False))
    return parts


def _shaft(points: list[Point], worn: bool) -> list[Part]:
    """White lacquer and gold, chest out; under it, plain wood like everybody's."""
    line = curve(points)
    n = len(line)
    parts = [relit(limb(points, [9.0, 9.8, 8.0, 7.0, 6.4], material="Bone"), 0.34, 0.66)]
    if worn:
        flaked = lambda px, py: math.sin(px * 0.5 + py * 0.23) + math.sin(py * 0.37 - px * 0.2) > 0.35  # noqa: E731
        parts.append(clip(limb(points, [9.0, 9.8, 8.0, 7.0, 6.4], material="Wood", surface="grain", seed=3), flaked))
    # Gold wound round it all the way down.
    for i in range(3, n - 3, 4):
        a, b = line[i], line[min(n - 1, i + 1)]
        if worn and i % 12 == 3:
            continue
        dx, dy = b[0] - a[0], b[1] - a[1]
        size = math.hypot(dx, dy) or 1
        w = 9.6
        parts.append(limb([(a[0] - dy / size * w, a[1] + dx / size * w - 2.4), (a[0], a[1]), (a[0] + dy / size * w, a[1] - dx / size * w + 2.4)], [1.6, 1.9, 1.6], material="Spark"))
        parts[-1] = clip(parts[-1], lambda px, py, h=limb(points, [9.8, 10.6, 8.8, 7.8, 7.2]).test: h(px, py) is not None)
    x, y = points[-1]
    parts += [relit(mass([(x - 8, y - 4), (x + 8, y - 4), (x + 12, y + 4), (x + 20, y + 11), (x - 20, y + 11), (x - 12, y + 4)], rim=3, lean=0.8, smooth=False, material="Spark"), 0.35, 0.8), ball((x, y - 5), 9.6, 4.4, material="Spark", glint=True)]
    return parts


def mirror(pose: str = "still") -> list[Part]:
    x = 90.0
    if pose == "cast":
        head, neck, shaft, spread, turn = (104.0, 54.0), (96.0, 92.0), [(94, 88), (106, 106), (96, 126), (80, 140), (86, 152)], 1.25, 0.2
    elif pose == "admire":
        head, neck, shaft, spread, turn = (80.0, 53.0), (88.0, 92.0), [(86, 88), (106, 106), (101, 126), (86, 140), (90, 152)], 0.9, -0.24
    elif pose == "cracked":
        head, neck, shaft, spread, turn = (102.0, 60.0), (95.0, 96.0), [(93, 92), (84, 110), (94, 126), (86, 140), (90, 152)], 0.9, 0.24
    else:
        head, neck, shaft, spread, turn = (88.0, 53.0), (91.0, 92.0), [(89, 88), (103, 106), (97, 126), (84, 140), (90, 152)], 1.0, -0.06
    torn = pose == "cracked"
    bow = _bow(*neck, torn)
    top = turned(_sun(head, spread, torn) + _mirror(head, {"still": "smug"}.get(pose, pose)), head, turn)
    return turned(bow[:2] + _shaft(shaft, torn) + top + bow[2:], (x, FLOOR), 0.0, (110, 214), 1.18)


# --- the King: the players' own curl, as it would dream of itself ----------------------------------------

VELVET = dict(material="Mana")


def _curl(c: Point, limp: bool) -> list[Part]:
    """A great gold curl round one stone: a player's staff, seven times as tall."""
    parts: list[Part] = []
    if limp:
        line = [(c[0] - 10, c[1] + 54), (c[0] - 30, c[1] + 24), (c[0] - 22, c[1] - 14), (c[0] + 12, c[1] - 30), (c[0] + 44, c[1] - 12), (c[0] + 58, c[1] + 22), (c[0] + 52, c[1] + 50)]
        parts.append(relit(limb(line, [13, 13, 12.4, 11, 9, 7, 5], material="Spark"), 0.36, 0.8))
        gem = (c[0] + 50, c[1] + 62)
    else:
        spiral = [(c[0] + math.cos(t) * r, c[1] + math.sin(t) * r) for t, r in ((2.3 + i * 0.36, 47 - i * 1.9) for i in range(17))]
        line = [(c[0] - 14, c[1] + 62), (c[0] - 30, c[1] + 48)] + spiral
        # Its leaves, on the outside of the curl, like curls of hair.
        for i in range(3, 13, 2):
            (px, py) = spiral[i - 1]
            a = math.atan2(py - c[1], px - c[0])
            at = (px + math.cos(a) * 9, py + math.sin(a) * 9)
            leaf = [mass([(-3, 5), (2, -6), (14, -11), (24, -5), (19, 0), (17, -4), (10, 0), (6, 7)], rim=3, lean=0.6, material="Spark")]
            parts += turned(leaf, (0, 0), a + 0.55, at, 0.95)
        parts.append(relit(limb(line, [13, 13.4, 13, 12.4, 11.4, 10.2, 8.6, 6.6, 4.6], material="Spark"), 0.36, 0.8))
        gem = c
        for i in (1, 4, 7, 10):
            (px, py) = spiral[i]
            parts += [ball((px, py), 4.0, 4.0, material="Void", glint=True)]
    parts += [ball(gem, 14.6, 14.6, material="Spark"), relit(poly([(gem[0] + math.cos(k * math.pi / 4 + 0.39) * 12, gem[1] + math.sin(k * math.pi / 4 + 0.39) * 12) for k in range(8)], material="Ice", bevel=6.0), 0.45, 0.66)]
    parts.append(poly([(gem[0] - 5, gem[1] - 6), (gem[0] + 1, gem[1] - 7), (gem[0] - 2, gem[1] - 1)], colour="#f4f1ea", seam=False))
    return parts


def _porcelain(c: Point, mood: str) -> list[Part]:
    """A powdered face, brow up, looking down at you."""
    x, y = c
    parts = [relit(mass([(x - 27, y - 14), (x - 14, y - 25), (x + 12, y - 25), (x + 27, y - 13), (x + 27, y + 6), (x + 14, y + 24), (x, y + 29), (x - 14, y + 24), (x - 27, y + 6)], rim=6, lean=0.8, wobble=0.03, material="Bone"), 0.3, 0.6)]
    for side in (-1, 1):
        e = (x + side * 12.4, y - 1)
        parts.append(ball((x + side * 17, y + 14), 5.4, 3.6, colour="#f5cfa8", seam=False))
        if mood == "admire":
            parts.append(limb([(e[0] - 9, y - 2), (e[0], y + 4), (e[0] + 9, y - 2)], [1.6, 2.0, 1.6], colour=OUTLINE, seam=False))
        else:
            lid = {"cast": (0.24, 0.34), "undone": (0.0, 0.1) if side < 0 else (0.5, 0.4)}.get(mood, (0.5, 0.6) if side < 0 else (0.6, 0.5))
            parts += eye(e, 10.4, 10.0, (0.35, 0.5), lid, lid_material="Void")
        for k in (0, 1, 2):
            parts.append(rod((e[0] + side * (8.4 + k), y - 2 - k * 1.6), (e[0] + side * (14 + k), y - 4 - k * 3.2), 0.9, 0.5, colour=OUTLINE, seam=False))
        up = 6 if side > 0 and mood != "undone" else 0
        parts.append(limb([(x + side * 3, y - 14 - up * 0.3), (x + side * 13, y - 20 - up), (x + side * 24, y - 14 - up)], [2.0, 3.2, 1.2], material="Oil"))
    parts.append(ball((x + 9, y + 18), 1.4, 1.4, colour=OUTLINE, seam=False))
    return parts


def _ruff(c: Point, wide: float, flat: bool) -> list[Part]:
    parts: list[Part] = []
    for i in range(9):
        k = (i - 4) / 4
        drop = (abs(k) ** 2) * (-4 if not flat else 10)
        parts.append(relit(ball((c[0] + k * wide, c[1] + drop + (3 if i % 2 else 0)), 9.0, 11.0 if not flat else 8.0, material="Bone"), 0.36, 0.76))
        parts.append(ball((c[0] + k * wide, c[1] + drop + 3 + (3 if i % 2 else 0)), 3.4, 5.0, colour="#a39fb8", seam=False))
    return parts


def _cloak(x: float, y: float, fling: float, torn: bool) -> list[list[Part]]:
    """Night blue velvet with an ermine edge: what lies behind the shaft, and the two halves before it."""
    f = FLOOR_KING
    back = [relit(mass([(x - 30, y), (x + 30, y), (x + 44 + fling * 0.5, y + 34), (x + 50 + fling, f - 4), (x, f), (x - 60 - fling, f - 2), (x - 48 - fling * 0.4, y + 32)], rim=5, lean=0.5, smooth=False, **VELVET), 0.62, 2.0)]
    halves = []
    for side in (-1, 1):
        train = 34 if side < 0 else 12
        hem = f + 1
        outer = [(x + side * 8, y - 4), (x + side * 30, y - 2), (x + side * (43 + fling * 0.6), y + 24), (x + side * (50 + fling), y + 52), (x + side * (58 + train + fling), hem - 4)]
        inner = [(x + side * (32 + fling * 0.8), hem), (x + side * (28 + fling * 0.7), y + 52), (x + side * (20 + fling * 0.3), y + 24)]
        shape = outer + inner
        if torn and side > 0:
            shape = [(x + 8, y - 4), (x + 30, y - 2), (x + 41, y + 20), (x + 50, y + 34), (x + 42, y + 36), (x + 45, y + 48), (x + 35, y + 42), (x + 30, y + 54), (x + 26, y + 38), (x + 19, y + 24)]
        cloth = relit(mass(shape, rim=6, lean=0.9, smooth=False, cracks=[[(x + side * 26, y + 8), (x + side * (36 + fling * 0.6), y + 30), (x + side * (44 + fling), hem - 14)]], **VELVET), 0.40, 0.8)
        halves.append(cloth)
        # Gold suns sewn on it.
        if not (torn and side > 0):
            for px, py in ((31, 16), (39, 38), (52 + train * 0.4, 58)):
                at = (x + side * (px + fling * 0.6), y + py)
                halves += [poly([(at[0] + math.cos(k * math.pi / 5) * (4.8 if k % 2 == 0 else 2.0), at[1] + math.sin(k * math.pi / 5) * (4.8 if k % 2 == 0 else 2.0)) for k in range(10)], material="Spark", bevel=1.2)]
            fur = [(x + side * 12, y + 4), (x + side * (21 + fling * 0.3), y + 24), (x + side * (29 + fling * 0.7), y + 48), (x + side * (36 + fling * 0.8), hem - 5), (x + side * (58 + train + fling), hem - 5)]
            halves.append(relit(limb(fur, [5.0, 6.0, 6.6, 7.0, 6.0], material="Bone"), 0.34, 0.74))
            line = curve(fur)
            for i in range(3, len(line) - 1, 5):
                halves.append(limb([line[i], (line[i][0] - 0.6, line[i][1] + 4)], [1.5, 0.6], colour=OUTLINE, seam=False))
    return [back, halves]


FLOOR_KING = 214.0


def king(pose: str = "still") -> list[Part]:
    x, y = 110.0, 142.0
    fling = {"cast": 16.0}.get(pose, 0.0)
    undone = pose == "undone"
    back, halves = _cloak(x, y, fling, undone)
    shaft = _shaft([(x - 2, y), (x + 9, y + 20), (x - 4, y + 42), (x, y + 60)], undone)
    c, face = (x + 3, y - 86), (x - 1, y - 29)
    top = _curl(c, undone) + _ruff((x, y - 1), 41, undone) + _porcelain(face, pose)
    lean = {"cast": 0.16, "admire": -0.16, "undone": 0.12}.get(pose, 0.05)
    return turned(back + shaft + halves + turned(top, (x, y), lean), (x, FLOOR_KING), 0.0, (x + 14, 226), 0.87)


SIZE = (240, 236)
SIZES = {"king": (240, 236), "mirror": (220, 224)}
