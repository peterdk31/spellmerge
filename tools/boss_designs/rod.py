# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Fishing Rod, the Long Bend: one great arc from its foot to its tip."""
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


def _line(a: Point, b: Point) -> list[Part]:
    return [limb([a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), b], [0.55, 0.55], colour="#f4f1ea")]


def _fly(at: Point, turn: float, k: float = 1.0, flip: int = 1) -> list[Part]:
    """A feathered fly."""
    f = flip
    parts = [
        poly([(0, -2.6), (8 * f, -6.4), (17 * f, -4.4), (12 * f, -2.6), (18.6 * f, 0.4), (11 * f, 0.8), (14 * f, 4.0), (6 * f, 3.4), (0, 2.6)], material="Water", bevel=1.1, cracks=[[(1 * f, 0), (12 * f, -2.4)]]),
        ball((-1 * f, 0), 3.2, 2.8, **BRASS),
    ]
    return turned(parts, (0, 0), turn, at, k)


def _grip(line: list[Point]) -> list[Part]:
    """Cork where the hand goes, a rubber foot, brass at both ends."""
    (x, y), _ = along(line, 0.0)
    return [relit(stretch(line, 0.04, 0.26, 8.0, material="Skin", surface="pores"), 0.34, 0.86), limb([(x, y - 3), (x, y + 2)], [8.6, 8.2], material="Stone"), band(line, 0.05, 8.0, 2.0, **BRASS), band(line, 0.27, 7.6, 2.0, **BRASS)]


def bend(pose: str = "still") -> Staff:
    """The bend, the line and the reel: a rod that is a staff already."""
    dz = pose == "open"
    line: list[Point] = [(62, 176), (52, 142), (46, 106), (50, 68), (72, 32), (106, 20), (134, 36), (142, 62)]
    if pose == "pull":
        line = [(78, 176), (60, 146), (42, 114), (32, 78), (40, 42), (66, 22), (98, 24), (120, 44)]
    elif dz:
        line = [(62, 176), (54, 146), (50, 114), (58, 82), (82, 56), (112, 56), (132, 80), (134, 108)]
    thick = [7.2, 7.0, 6.8, 6.4, 5.4, 4.2, 3.0, 1.9]
    tip = line[-1]
    # The reel in the crook of it, big as a shield: its face.
    (sx, sy), _ = along(line, 0.5)
    c = (sx + 27, sy + 12)
    r = 26.0
    held = lambda x, y: math.hypot(x - c[0], y - c[1]) < r - 4.8  # noqa: E731
    reel = [ball(c, r, r, **BRASS), ball(c, r - 4.6, r - 4.6, material="Wood")]
    for n in range(-5, 6):
        y = c[1] + n * 4.3
        reel.append(clip(relit(limb([(c[0] - 24, y + 1.5), (c[0], y + 0.4), (c[0] + 24, y - 1.5)], [2.3, 2.4, 2.3], material="Bone"), 0.24 + 0.05 * n, 0.88 + 0.02 * n), held))
    reel += [ball((c[0] + math.cos(a * math.pi / 4 + 0.3) * (r - 2.3), c[1] + math.sin(a * math.pi / 4 + 0.3) * (r - 2.3)), 1.3, 1.3, material="Stone", glint=True) for a in range(8)]
    left, right = (c[0] - 9.4, c[1] - 1), (c[0] + 9.4, c[1] - 1)
    pieces = {
        "rod": [limb(line, thick, seed=4, **CANE)] + [band(line, t, 7.8 - t * 5.0, 1.9, **BRASS) for t in (0.36, 0.44, 0.62, 0.72, 0.82, 0.91)] + _grip([along(line, k * 0.26)[0] for k in (0, 0.5, 1.0, 1.5, 2.0)]) + [ring((tip[0], tip[1] + 1), 3.6, 1.6, **BRASS)],
        "seat": [limb([(sx, sy - 4), (c[0] - 12, c[1] - 6)], [5.0, 5.0], material="Stone"), limb([(sx - 2, sy + 16), (c[0] - 12, c[1] + 10)], [4.4, 4.4], material="Stone")],
        "crank": [limb([(c[0] + 14, c[1] + 16), (c[0] + 27, c[1] + 26)], [3.4, 3.0], material="Stone"), limb([(c[0] + 31, c[1] + 19), (c[0] + 25, c[1] + 32)], [4.4, 4.8], material="Bone")],
        "reel": reel,
        "eyes": eye(left, 9.0, 10.0, (0.7, 0.1), dazed=dz) + eye(right, 8.4, 9.2, (0.7, 0.1), dazed=dz),
        "lids": [] if dz else lidded(left, 9.0, 10.0, (0.06, 0.34), "Water") + lidded(right, 8.4, 9.2, (0.34, 0.06), "Water"),
        "brows": _fly((c[0] - 4, c[1] - 12), -0.3, 1.0, -1) + _fly((c[0] + 4, c[1] - 12), 0.3, 1.0, 1),
    }
    if pose == "still":
        # The line hangs from the tip, behind everything; the hook hangs before it.
        hooked = (tip[0], tip[1] + 34)
        pieces = {"line": _line(tip, hooked)} | pieces | {"hook": _hook(hooked, 1.05) + _fly((hooked[0] - 1, hooked[1] + 1), 0.5, 0.85, 1) + _fly((hooked[0] - 1, hooked[1] + 1), -0.5, 0.85, -1)}
    points = {"foot": line[0], "ground": (line[0][0], line[0][1] + 11), "grip": along(line, 0.2)[0], "neck": (sx, sy), "tip": (tip[0], tip[1] + 1), "reel": c}
    hits = {"shaft": (min(p[0] for p in line[:4]) - 7, sy, line[0][0] + 7, line[0][1]), "reel": around(c, 50, 50)}
    return Staff(pieces, points, hits).grown(0.88)


def hook(pose: str = "still") -> list[Part]:
    return _hook((85, 60), 0.9, -0.25)
