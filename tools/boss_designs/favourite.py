# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Favourite: the one staff the wizard still holds, two directions."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

FLOOR = 213.0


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


def _shaft(line: list[Point], worn: bool) -> list[Part]:
    """White lacquer wound with gold from the neck to a gold foot; under it, plain wood like everybody's."""
    radii = [6.6, 6.8, 7.0, 7.4]
    parts = [relit(limb(line, radii, material="Bone"), 0.34, 0.66)]
    if worn:
        flaked = lambda px, py: math.sin(px * 0.5 + py * 0.23) + math.sin(py * 0.37 - px * 0.2) > 0.3  # noqa: E731
        parts.append(clip(limb(line, radii, material="Wood", surface="grain", seed=3), flaked))
    held = limb(line, [r + 0.9 for r in radii]).test
    for i in range(9):
        if worn and i % 3 == 1:
            continue
        parts.append(clip(band(line, 0.13 + i * 0.085, 9.0, 1.7, 5.0, material="Spark"), lambda px, py: held(px, py) is not None))
    # Where the wizard's hand goes, and its foot, never once put down hard.
    parts += [stretch(line, 0.52, 0.66, 8.2, material="Void", surface="wrap"), band(line, 0.51, 8.6, 2.2, material="Spark"), band(line, 0.67, 8.6, 2.2, material="Spark")]
    x, y = line[0]
    parts += [ball((x, y - 13), 10.4, 5.0, material="Spark", glint=True), relit(mass([(x - 8, y - 11), (x + 8, y - 11), (x + 6, y - 2), (x + 2.4, y + 8), (x, y + 12), (x - 2.4, y + 8), (x - 6, y - 2)], rim=3, lean=0.8, smooth=False, material="Spark"), 0.35, 0.8)]
    return parts


def mirror(pose: str = "still") -> list[Part]:
    """A long white staff, a hand mirror in a gold sun for its head, the gift bow tied under it."""
    line, turn, spread = {
        "cast": ([(78, 201), (86, 168), (92, 134), (104, 100)], 0.22, 1.2),
        "admire": ([(96, 201), (98, 168), (94, 134), (88, 100)], -0.2, 0.9),
        "cracked": ([(84, 201), (98, 168), (88, 134), (100, 102)], 0.28, 0.9),
    }.get(pose, ([(88, 201), (94, 168), (90, 134), (95, 100)], 0.05, 1.0))
    torn = pose == "cracked"
    neck = line[-1]
    head = (neck[0], neck[1] - 42)
    bow = turned(_bow(neck[0], neck[1] - 1, torn), neck, turn * 0.6, None, 0.72)
    top = turned(_sun(head, spread, torn) + _mirror(head, {"still": "smug"}.get(pose, pose)), neck, turn, None, 0.88)
    return bow[:2] + _shaft(line, torn) + top + bow[2:]


# --- the King: the players' own curl, as it would dream of itself ----------------------------------------

VELVET = dict(material="Mana")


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


def _curl(c: Point, limp: bool) -> list[Part]:
    """The great gold curl, sprung from the neck and round the face; undone, it hangs."""
    parts: list[Part] = []
    x, y = c
    if limp:
        line = [(x - 2, y + 40), (x - 32, y + 26), (x - 42, y - 6), (x - 22, y - 38), (x + 16, y - 44), (x + 42, y - 22), (x + 50, y + 8), (x + 46, y + 28)]
        gem = (x + 45, y + 36)
        parts.append(relit(limb(line, [9, 10, 10, 9.6, 8.6, 7.4, 6, 4.6], material="Spark"), 0.36, 0.8))
    else:
        spiral = [(x + math.cos(t) * r, y + math.sin(t) * r) for t, r in ((2.2 + i * 0.36, 43 - i * 0.55) for i in range(16))]
        line = [(x - 1, y + 46), (x - 12, y + 42)] + spiral
        for i in range(3, 13, 2):
            px, py = spiral[i - 1]
            a = math.atan2(py - y, px - x)
            leaf = [mass([(-3, 5), (2, -6), (14, -11), (24, -5), (19, 0), (17, -4), (10, 0), (6, 7)], rim=3, lean=0.6, material="Spark")]
            parts += turned(leaf, (0, 0), a + 0.55, (px + math.cos(a) * 7, py + math.sin(a) * 7), 0.95)
        parts.append(relit(limb(line, [9, 10, 10.4, 10.2, 9.6, 8.8, 7.8, 6.6, 5.0], material="Spark"), 0.36, 0.8))
        parts += [ball(spiral[i], 3.4, 3.4, material="Void", glint=True) for i in (1, 4, 9)]
        gem = spiral[6]
    parts += [ball(gem, 10.6, 10.6, material="Spark"), relit(poly([(gem[0] + math.cos(k * math.pi / 4 + 0.39) * 8.6, gem[1] + math.sin(k * math.pi / 4 + 0.39) * 8.6) for k in range(8)], material="Ice", bevel=4.4), 0.45, 0.66)]
    return parts


def _cape(x: float, y: float, fling: float, torn: bool) -> list[Part]:
    """A short cloak of night blue velvet with an ermine edge, off its shoulders: the shaft goes on below it."""
    f = fling
    left = [(x - 4, y - 3), (x - 22, y - 1), (x - 31 - f * 0.4, y + 16), (x - 40 - f, y + 40), (x - 25 - f * 0.8, y + 46), (x - 14 - f * 0.5, y + 40), (x - 8, y + 18)]
    right = [(x + 4, y - 3), (x + 22, y - 1), (x + 29 - f * 0.1, y + 16), (x + 36 - f * 0.3, y + 38), (x + 23 - f * 0.2, y + 45), (x + 13, y + 39), (x + 8, y + 18)]
    if torn:
        right = [(x + 4, y - 3), (x + 22, y - 1), (x + 27, y + 12), (x + 22, y + 13), (x + 24, y + 24), (x + 16, y + 17), (x + 10, y + 26), (x + 8, y + 12)]
    out: list[Part] = []
    for side, shape in ((-1, left), (1, right)):
        a, b = shape[1], shape[3]
        out.append(relit(mass(shape, rim=5, lean=0.9, smooth=False, cracks=[[(x + side * 16, y + 6), ((a[0] + b[0]) / 2 - side * 2, y + 24), (b[0] - side * 6, b[1] - 2)]], **VELVET), 0.4, 0.8))
        if torn and side > 0:
            continue
        for k in (0.4, 0.8):
            at = (a[0] + (b[0] - a[0]) * k - side * 5, a[1] + (b[1] - a[1]) * k)
            out.append(poly([(at[0] + math.cos(n * math.pi / 5) * (4.2 if n % 2 == 0 else 1.8), at[1] + math.sin(n * math.pi / 5) * (4.2 if n % 2 == 0 else 1.8)) for n in range(10)], material="Spark", bevel=1.2))
        fur = [shape[6], shape[5], shape[4], shape[3]]
        out.append(relit(limb(fur, [3.6, 4.4, 4.8, 4.4], material="Bone"), 0.34, 0.74))
        edge = curve(fur)
        out += [limb([edge[i], (edge[i][0] - 0.4, edge[i][1] + 3)], [1.3, 0.5], colour=OUTLINE, seam=False) for i in range(3, len(edge) - 1, 5)]
    return out


def _ruff(c: Point, flat: bool) -> list[Part]:
    parts: list[Part] = []
    for i in range(7):
        k = (i - 3) / 3
        drop = k * k * (7 if flat else -3)
        parts.append(relit(ball((c[0] + k * 24, c[1] + drop + (2 if i % 2 else 0)), 6.6, 8.4, material="Bone"), 0.36, 0.76))
        parts.append(ball((c[0] + k * 24, c[1] + drop + 2 + (2 if i % 2 else 0)), 2.4, 3.6, colour="#a39fb8", seam=False))
    return parts


def king(pose: str = "still") -> list[Part]:
    """The gold curl with a powdered face in it, a ruff and a short cloak, on a long white staff."""
    line, turn, fling = {
        "cast": ([(78, 201), (86, 168), (92, 134), (102, 104)], 0.2, 14.0),
        "admire": ([(96, 201), (98, 168), (94, 134), (90, 104)], -0.18, 0.0),
        "undone": ([(84, 201), (98, 168), (88, 134), (98, 106)], 0.2, 0.0),
    }.get(pose, ([(88, 201), (94, 168), (90, 134), (95, 104)], 0.04, 0.0))
    undone = pose == "undone"
    neck = line[-1]
    c = (neck[0], neck[1] - 48)
    head = turned(_curl(c, undone) + turned(_porcelain(c, pose), c, 0.0, None, 0.98), neck, turn, None, 0.87)
    return _shaft(line, undone) + _cape(neck[0], neck[1] + 5, fling, undone) + head + turned(_ruff((neck[0], neck[1] + 1), undone), neck, turn, None, 0.86)


SIZE = (190, 220)
