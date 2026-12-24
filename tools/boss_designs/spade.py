# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spade, the Stoop: a gravedigger's staff, bent over what it is digging."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (170, 180)
FLOOR = 173.0
IRON = dict(material="Stone", surface="speckle")
WOOD = dict(material="Wood", surface="grain")


def _iron(points: list[Point], **kw: object) -> Part:
    return relit(mass(points, rim=5.0, lean=0.75, **IRON, **kw), 0.0, 0.62)


def _earth(points: list[Point], **kw: object) -> Part:
    return relit(mass(points, material="Oil", surface="pores", **kw), 0.3, 0.86)


def stoop(pose: str = "still") -> Staff:
    """The shaft has bent over like an old back, and the blade hangs from it, looking down at you."""
    line: list[Point] = [(58, 168), (52, 134), (48, 100), (54, 64), (76, 36), (100, 36)]
    at, turn = (100.0, 39.0), -0.14
    if pose == "throw":
        line, at, turn = [(66, 168), (60, 136), (50, 104), (46, 72), (60, 46), (84, 46)], (85.0, 48.0), -0.8
    elif pose == "open":
        line, at, turn = [(58, 168), (50, 140), (46, 114), (56, 92), (82, 84), (106, 98)], (106.0, 102.0), 0.1
    x, y = line[0]
    grip = along(line, 0.49)[0]
    gx, gy = along(line, 0.54)[0]
    pieces = {
        # The long worn shaft, its T grip for a foot.
        "shaft": [limb(line, [5.4, 5.8, 6.0, 6.2], seed=4, cracks=[[along(line, 0.62)[0], along(line, 0.7)[0]]], **WOOD),
                  limb([(x - 15, y + 1), (x, y - 1), (x + 15, y + 1)], [4.8, 5.4, 4.8], seed=6, **WOOD), ball((x - 15, y + 1), 5.4, 5.0, material="Stone"), ball((x + 15, y + 1), 5.4, 5.0, material="Stone")],
        # A rag where the hand goes.
        "rag": [stretch(line, 0.42, 0.56, 7.4, material="Leaf", surface="wrap"), poly([(gx - 3, gy - 2), (gx - 21, gy + 2), (gx - 16, gy + 6), (gx - 24, gy + 14), (gx - 4, gy + 6)], material="Leaf", bevel=1.0)],
        "ferrule": [band(line, 0.9, 6.6, 2.0, material="Stone")],
    }
    pieces |= {name: turned(piece, (0, 0), turn, at, 0.84) for name, piece in _face(pose == "open", pose == "throw").items()}
    points = {"foot": (x, y), "ground": (x, y + 6), "grip": grip, "neck": at, "tip": spot((0, 76), turn, at, 0.84), "face": spot((0, 24), turn, at, 0.84)}
    left, top = (min(p[i] for p in line) - 6 for i in (0, 1))
    return Staff(pieces, points, {"shaft": (left, top + 24, x + 6, y), "neck": (left, top, at[0], top + 24), "blade": around(spot((0, 36), turn, at, 0.84), 52, 60)})


def _face(dazed: bool, awake: bool) -> dict[str, list[Part]]:
    """The blade about its socket, point down: a long face, the mud its beard."""
    blade = [(-31, 6), (-32, 24), (-29, 44), (-18, 62), (0, 76), (18, 62), (29, 44), (32, 24), (31, 6), (0, 2)]
    edge = inside([(a * 0.92, b + (34 - b) * 0.06) for a, b in blade])
    out: dict[str, list[Part]] = {
        "blade": [_iron(blade, seed=5, cracks=[[(26, 34), (21, 39), (23, 45)]]), clip(mass(blade, rim=2, material="Bone", seam=False), lambda x, y: y > 22 and not edge(x, y))],
        "beard": [_earth([(-28, 43), (-20, 38), (-12, 43), (-5, 39), (3, 44), (11, 39), (19, 43), (27, 40), (20, 58), (13, 64), (8, 75), (3, 70), (-1, 83), (-6, 72), (-11, 73), (-15, 62), (-23, 57)], rim=4, lean=0.6, seed=3),
                  ball((-13, 51), 1.8, 1.5, material="Stone"), ball((11, 52), 2.1, 1.7, material="Stone")] + tuft((21, 43), 8, 0.7, 3) + tuft((-23, 45), 7, -0.7, 3),
        "nose": [relit(mass([(-5, 4), (5, 4), (5.5, 24), (8, 35), (5, 41), (-2, 42), (-6, 37), (-5, 24)], rim=3.4, lean=0.9, **IRON), 0.0, 0.55)],
        "eyes": [], "lids": [], "brows": [],
    }
    for side in (-1, 1):
        c = (side * 15.5, 24.0)
        out["eyes"].append(relit(mass([(c[0] - 10, 28), (c[0], 31), (c[0] + 10, 28), (c[0] + 6, 38), (c[0], 40), (c[0] - 6, 38)], rim=2.5, lean=0.5, **IRON), 0.0, 0.75))
        out["eyes"] += eye(c, 9.4, 8.2, (0.3, 0.5), dazed=dazed)
        if not dazed:
            out["lids"] += lidded(c, 9.4, 8.2, ((0.1, 0.24) if side < 0 else (0.24, 0.1)) if awake else ((0.14, 0.3) if side < 0 else (0.52, 0.44)), "Stone")
        up = 3 if side < 0 and not awake else 0
        out["brows"].append(limb([(side * 6, 14 - up), (side * 15, 10 - up), (side * 26, 14 - up)], [2.8, 3.4, 2.0], material="Oil", surface="pores"))
    # Its treads, rolled by boots, and its socket: a hat.
    out["hat"] = [relit(limb([(-42, 0), (-33, 5), (0, 4), (33, 5), (42, 0)], [3.6, 4.8, 4.6, 4.8, 3.6], **IRON), 0.12, 0.5),
                  relit(mass([(-9, -8), (9, -8), (11, 5), (-11, 5)], rim=3, smooth=False, **IRON), 0.0, 0.55), ball((0, -2), 1.8, 1.8, material="Spark", glint=True)]
    return out
