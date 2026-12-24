# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snuffer: a candle snuffer on a long handle, its cone mouth down, and the night looks out under the rim."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (200, 200)
FLOOR = 186.0
NIGHT = "#14121f"
EDGE = "#a0309a"
IRON = dict(material="Stone", surface="speckle")


def _night(points: list[Point]) -> list[Part]:
    """The dark that lives in it, with a thin light edge all round, so it reads on a dark floor."""
    edge = [mass([(x + dx, y + dy) for x, y in points], rim=1, colour=EDGE, seam=False) for dx, dy in ((0, 1.2), (0, -1.2), (-1.2, 0), (1.2, 0))]
    return edge + [mass(points, rim=1, colour=NIGHT, seam=False)]


def _cone(lit: bool, trail: float, look: Point) -> dict[str, list[Part]]:
    """The head about (0, 0), the top of the cone that it hangs by. `trail` is the way the night blows (-1 to 1);
    `lit` has a flame inside it instead."""
    # Straight and plain, as a real one is: no brim, so that it is no hat.
    side = [(-6, 2), (-12, 24), (-22, 50), (-32, 74), (0, 80), (32, 74), (22, 50), (12, 24), (6, 2)]
    held = mass(side, rim=1, smooth=False).test
    soot = [(-36, 80), (-31, 64), (-24, 67), (-18, 54), (-13, 66), (-6, 52), (0, 66), (7, 54), (13, 67), (19, 52), (25, 66), (30, 60), (36, 80), (0, 88)]
    out: dict[str, list[Part]] = {}
    if lit:
        out["night"] = [mass([(-29, 74), (-37, 92), (-22, 103), (0, 106), (22, 103), (37, 92), (29, 74)], rim=1, colour="#ffa23c", seam=False),
                        mass([(-26, 74), (-31, 90), (-18, 99), (0, 101), (18, 99), (31, 90), (26, 74)], rim=1, colour="#fff3a6", seam=False)]
    else:
        t = trail * 26
        out["night"] = _night([(-29, 74), (-35, 90), (-30, 103), (-30 + t * 0.4, 111), (-19 + t * 0.3, 106), (-14 + t * 0.8, 124), (-3 + t * 0.4, 109), (5 + t * 1.3, 134), (12 + t * 0.4, 109), (22 + t * 0.8, 118), (29, 103), (35, 90), (29, 74)])
    out["eyes"] = []
    for s in (-1, 1):
        c = (s * 13.6, 91.0)
        out["eyes"] += eye(c, 10.6, 9.8, look, white="#e08ad8" if not lit else "#f4f1ea", shade="#a0309a" if not lit else "#d4d0e0", dazed=lit)
    out["cone"] = [relit(mass(side, rim=8, lean=1.1, smooth=False, wobble=0.05, material="Bone", seed=5, cracks=[[(-13, 38), (-8, 43), (-11, 50)]]), 0.42, 0.86),
                   clip(relit(mass(soot, rim=3, lean=0.8, material="Oil", seam=False), 0.4, 0.95), lambda px, py: held(px, py) is not None)]
    # A thin rolled rim, and one brass band.
    out["rim"] = [relit(limb([(-32, 74), (-18, 79), (0, 81), (18, 79), (32, 74)], [3.0, 3.4, 3.6, 3.4, 3.0], material="Bone"), 0.3, 0.8),
                  limb([(-13, 27), (0, 30), (13, 27)], [2.4, 2.8, 2.4], material="Spark"), limb([(-6, 6), (0, 8), (6, 6)], [2.6, 3.0, 2.6], material="Stone")]
    # Wax, from every candle it has ever closed.
    out["wax"] = [limb([(x, y), (x - 0.6, y + long * 0.5), (x - 0.6, y + long)], [2.4, 2.2, 3.0], material="Bone") for x, y, long in ((-27, 77, 13), (-20, 79, 7), (25, 77, 10), (-14, 34, 13))]
    return out


def _hung(head: dict[str, list[Part]], turn: float, at: Point, k: float) -> dict[str, list[Part]]:
    """The head on its hinge: a ring in the end of the arm."""
    out = {name: turned(piece, (0, 0), turn, at, k) for name, piece in head.items()}
    out["hinge"] = [ring((at[0], at[1] - 2), 6.4, 3.0, **IRON), ball((at[0], at[1] - 7), 2.6, 2.6, material="Spark")]
    return out


def _shaft(line: list[Point], stop: float) -> dict[str, list[Part]]:
    """Long, thin and black, up to `stop` of its line the part one holds: a purple wrap, brass bands, a ring for a foot."""
    x, y = line[0]
    return {"shaft": [ring((x, y - 9), 10.0, 5.4, material="Spark"), limb([(x, y - 17), *line[1:]], [5.0, 4.8, 4.6, 4.2, 3.8], **IRON), ball((x, y - 20), 7.0, 5.0, material="Spark", glint=True), band(line, stop + 0.12, 6.0, 2.2, material="Spark")],
            "wrap": [stretch(line, stop - 0.12, stop, 6.8, material="Void", surface="wrap"), band(line, stop - 0.13, 7.2, 1.8, material="Spark"), band(line, stop + 0.01, 7.2, 1.8, material="Spark")]}


def _staff(line: list[Point], pieces: dict[str, list[Part]], grip: float, turn: float, at: Point, k: float, size: float) -> Staff:
    x, y = line[0]
    points = {"foot": (x, y), "ground": (x, y), "grip": along(line, grip)[0], "neck": at, "tip": spot((0, 84), turn, at, k), "face": spot((0, 91), turn, at, k)}
    xs, ys = [p[0] for p in line], [p[1] for p in line]
    hits = {"shaft": (min(xs) - 5, min(ys) - 4, x + 8, y), "cone": turned_box((-28, 4, 28, 78), turn, at, k), "face": turned_box((-34, 76, 34, 106), turn, at, k)}
    return Staff(pieces, points, hits).grown(size)


def swan(pose: str = "still") -> Staff:
    """The Swan Neck: the snuffer out of a church. Its neck reaches over, and the cone hangs from it, straight down."""
    line, turn, trail = {
        "slam": ([(52.0, 186.0), (36.0, 146.0), (40.0, 98.0), (72.0, 54.0), (112.0, 44.0), (134.0, 58.0)], -0.06, -1.0),
        "open": ([(56.0, 186.0), (40.0, 150.0), (42.0, 112.0), (66.0, 78.0), (104.0, 72.0), (126.0, 88.0)], 0.16, 0.0),
    }.get(pose, ([(66.0, 186.0), (56.0, 142.0), (62.0, 92.0), (64.0, 46.0), (94.0, 20.0), (124.0, 40.0)], 0.07, -0.8))
    at, k, lit = (line[-1][0], line[-1][1] + 5), 0.92, pose == "open"
    pieces = _shaft(line, 0.4)
    # A smith's curl under the bend, and a leaf of brass on it.
    c, (dx, dy) = along(line, 0.66)
    pieces["scroll"] = turned([limb([(0, 0), (16, 3), (22, 15), (13, 23), (5, 17), (10, 12)], [3.6, 3.4, 3.2, 3.0, 2.6, 2.2], **IRON), ball((10, 13), 3.4, 3.4, material="Spark", glint=True)], (0, 0), math.atan2(dy, dx) + 1.35, c, 0.9)
    pieces |= _hung(_cone(lit, trail, (0.3, 0.45)), turn, at, k)
    return _staff(line, pieces, 0.33, turn, at, k, 0.9)


def _candle(burning: float) -> list[Part]:
    """The one candle it never puts out, in a brass dish about (0, 0), under it the end of the beam."""
    out = [mass([(-7, -1), (-7.5, -20), (-3, -22), (2, -20), (7, -21), (7.5, -1)], rim=3, material="Bone"), limb([(-6, -19), (-7.5, -12), (-7, -5)], [2.2, 2.0, 2.8], material="Bone"),
           limb([(-13, -4), (0, 1), (13, -4)], [2.4, 3.6, 2.4], material="Spark"), limb([(0, -21), (0.6, -26)], [0.9, 0.7], colour=OUTLINE, seam=False)]
    h = 15 * burning
    if burning:
        out += [mass([(0, -24 - h * 1.5), (h * 0.45, -24 - h * 0.6), (h * 0.36, -24), (0, -22.5), (-h * 0.36, -24), (-h * 0.45, -24 - h * 0.5)], rim=1, colour="#ffa23c"), ball((0, -24 - h * 0.28), h * 0.2, h * 0.34, colour="#fff3a6", seam=False)]
    return out


def keeper(pose: str = "still") -> Staff:
    """The Keeper: a beam across the shaft like a pair of scales. On the one end the cone; on the other the one candle it keeps."""
    line, beam, turn, trail, burning = {
        "slam": ([(66.0, 186.0), (54.0, 148.0), (58.0, 112.0), (78.0, 76.0)], [(42.0, 60.0), (78.0, 70.0), (122.0, 74.0)], 0.0, -1.0, 1.5),
        "open": ([(70.0, 186.0), (56.0, 154.0), (60.0, 118.0), (76.0, 86.0)], [(38.0, 68.0), (76.0, 80.0), (122.0, 98.0)], 0.14, 0.0, 0.7),
    }.get(pose, ([(78.0, 186.0), (70.0, 142.0), (80.0, 98.0), (74.0, 50.0)], [(36.0, 46.0), (74.0, 41.0), (120.0, 50.0)], 0.04, -0.7, 1.0))
    at, k, lit = (beam[-1][0], beam[-1][1] + 8), 0.84, pose == "open"
    pieces = _shaft(line, 0.5)
    mx, my = beam[1]
    pieces["beam"] = [limb(beam, [3.4, 5.4, 3.6], **IRON), ball((mx, my), 8.4, 8.0, material="Spark", glint=True), ring((mx, my - 12), 5.2, 2.6, material="Spark")]
    pieces["candle"] = turned(_candle(burning), (0, 0), 0.0, (beam[0][0], beam[0][1] - 2), 1.0)
    pieces |= _hung(_cone(lit, trail, (-0.45, -0.1) if pose == "still" else (0.2, 0.5)), turn, at, k)
    return _staff(line, pieces, 0.43, turn, at, k, 0.83)
