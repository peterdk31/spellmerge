# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Favourite, the King: the players' own curl, as it would dream of itself. The one staff the wizard
still holds."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (190, 220)
FLOOR = 213.0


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


VELVET = dict(material="Mana")


def _porcelain(c: Point, mood: str) -> dict[str, list[Part]]:
    """A powdered face, brow up, looking down at you."""
    x, y = c
    out: dict[str, list[Part]] = {"face": [relit(mass([(x - 27, y - 14), (x - 14, y - 25), (x + 12, y - 25), (x + 27, y - 13), (x + 27, y + 6), (x + 14, y + 24), (x, y + 29), (x - 14, y + 24), (x - 27, y + 6)], rim=6, lean=0.8, wobble=0.03, material="Bone"), 0.3, 0.6)], "eyes": [], "lids": [], "brows": []}
    parts = out["eyes"]
    for side in (-1, 1):
        e = (x + side * 12.4, y - 1)
        out["face"].append(ball((x + side * 17, y + 14), 5.4, 3.6, colour="#f5cfa8", seam=False))
        if mood == "admire":
            parts.append(limb([(e[0] - 9, y - 2), (e[0], y + 4), (e[0] + 9, y - 2)], [1.6, 2.0, 1.6], colour=OUTLINE, seam=False))
        else:
            lid = {"cast": (0.24, 0.34), "undone": (0.0, 0.1) if side < 0 else (0.5, 0.4)}.get(mood, (0.5, 0.6) if side < 0 else (0.6, 0.5))
            parts += eye(e, 10.4, 10.0, (0.35, 0.5))
            out["lids"] += lidded(e, 10.4, 10.0, lid, "Void")
        for k in (0, 1, 2):
            out["lids"].append(rod((e[0] + side * (8.4 + k), y - 2 - k * 1.6), (e[0] + side * (14 + k), y - 4 - k * 3.2), 0.9, 0.5, colour=OUTLINE, seam=False))
        up = 6 if side > 0 and mood != "undone" else 0
        out["brows"].append(limb([(x + side * 3, y - 14 - up * 0.3), (x + side * 13, y - 20 - up), (x + side * 24, y - 14 - up)], [2.0, 3.2, 1.2], material="Oil"))
    out["face"].append(ball((x + 9, y + 18), 1.4, 1.4, colour=OUTLINE, seam=False))
    return out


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


def _cape(x: float, y: float, fling: float, torn: bool) -> dict[str, list[Part]]:
    """A short cloak of night blue velvet with an ermine edge, off its shoulders: the shaft goes on
    below it."""
    f = fling
    left = [(x - 4, y - 3), (x - 22, y - 1), (x - 31 - f * 0.4, y + 16), (x - 40 - f, y + 40), (x - 25 - f * 0.8, y + 46), (x - 14 - f * 0.5, y + 40), (x - 8, y + 18)]
    right = [(x + 4, y - 3), (x + 22, y - 1), (x + 29 - f * 0.1, y + 16), (x + 36 - f * 0.3, y + 38), (x + 23 - f * 0.2, y + 45), (x + 13, y + 39), (x + 8, y + 18)]
    if torn:
        right = [(x + 4, y - 3), (x + 22, y - 1), (x + 27, y + 12), (x + 22, y + 13), (x + 24, y + 24), (x + 16, y + 17), (x + 10, y + 26), (x + 8, y + 12)]
    halves: dict[str, list[Part]] = {"cloak_left": [], "cloak_right": []}
    for side, shape, out in ((-1, left, halves["cloak_left"]), (1, right, halves["cloak_right"])):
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
    return halves


def _ruff(c: Point, flat: bool) -> list[Part]:
    parts: list[Part] = []
    for i in range(7):
        k = (i - 3) / 3
        drop = k * k * (7 if flat else -3)
        parts.append(relit(ball((c[0] + k * 24, c[1] + drop + (2 if i % 2 else 0)), 6.6, 8.4, material="Bone"), 0.36, 0.76))
        parts.append(ball((c[0] + k * 24, c[1] + drop + 2 + (2 if i % 2 else 0)), 2.4, 3.6, colour="#a39fb8", seam=False))
    return parts


def king(pose: str = "still") -> Staff:
    """The gold curl with a powdered face in it, a ruff and a short cloak, on a long white staff."""
    line, turn, fling = {
        "cast": ([(78, 201), (86, 168), (92, 134), (102, 104)], 0.2, 14.0),
        "admire": ([(96, 201), (98, 168), (94, 134), (90, 104)], -0.18, 0.0),
        "undone": ([(84, 201), (98, 168), (88, 134), (98, 106)], 0.2, 0.0),
    }.get(pose, ([(88, 201), (94, 168), (90, 134), (95, 104)], 0.04, 0.0))
    undone = pose == "undone"
    neck = line[-1]
    c = (neck[0], neck[1] - 48)
    held = lambda parts, k=0.87: turned(parts, neck, turn, None, k)  # noqa: E731
    pieces = {"shaft": _shaft(line, undone)} | _cape(neck[0], neck[1] + 5, fling, undone)
    pieces |= {"curl": held(_curl(c, undone))} | {name: held(turned(piece, c, 0.0, None, 0.98)) for name, piece in _porcelain(c, pose).items()}
    pieces["ruff"] = held(_ruff((neck[0], neck[1] + 1), undone), 0.86)
    up = lambda dy: spot((0, dy), turn, neck, 0.87)  # noqa: E731
    foot = (line[0][0], FLOOR)
    points = {"foot": foot, "ground": foot, "grip": along(line, 0.62)[0], "neck": neck, "tip": up(-92), "face": up(-48)}
    return Staff(pieces, points, {"shaft": (min(p[0] for p in line) - 8, neck[1], max(p[0] for p in line) + 8, FLOOR), "head": around(up(-48), 100, 96)})
