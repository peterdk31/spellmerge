# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rake: a long springy staff with a crown of tines, that lies in wait for a foot."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (190, 190)
FLOOR = 176.0
WOOD = dict(material="Wood", surface="grain")


def _leaf(at: Point, turn: float, size: float, material: str = "Leaf") -> list[Part]:
    leaf = [mass([(0, 0), (4, -4), (10, -3.4), (15, 0), (10, 3.4), (4, 4)], rim=2, lean=0.6, material=material), rod((0, 0), (12, 0), 0.5, colour=sr.PALETTE[material][0], seam=False)]
    return turned(leaf, (0, 0), turn, at, size)


def _crown(look: Point, dazed: bool, shake: float) -> dict[str, list[Part]]:
    """The head about (0, 0), where the shaft goes in: a wooden block for a face, and nine springy tines fanned over it."""
    tines: list[Part] = []
    for k in (-4, 4, -3, 3, -2, 2, -1, 1, 0):
        a = k * 0.2 + shake * (1 if k % 2 else -1)
        long = 88 - abs(k) * 3.0
        root = (k * 5.4, -36 + abs(k) * 1.2)
        tip = (root[0] + math.sin(a) * (long - 34), root[1] - math.cos(a) * (long - 34))
        if k == 3:  # The one that broke, on the day it was thrown out.
            tip = (root[0] + math.sin(a) * 15, root[1] - math.cos(a) * 15)
            tines.append(limb([root, tip], [2.4, 2.0], material="Stone"))
            continue
        side = 1 if k >= 0 else -1
        claw = (tip[0] + side * 6, tip[1] + 6)
        tines.append(relit(limb([root, ((root[0] + tip[0]) / 2, (root[1] + tip[1]) / 2), tip, claw], [2.7, 2.7, 2.5, 1.1], material="Bone"), 0.42, 0.9))
    out: dict[str, list[Part]] = {
        "tines": tines,
        "bar": [limb([(-33, -52), (-16, -58), (0, -60), (16, -58), (33, -52)], [2.6, 2.8, 2.8, 2.8, 2.6], material="Spark")],
        "leaves": _leaf((-18, -70), -2.2, 1.1) + _leaf((15, -76), -0.7, 1.0, "Fire"),
        "block": [relit(mass([(-28, -31), (-14, -38), (14, -38), (28, -31), (27, -15), (16, -5), (8, 5), (-8, 5), (-16, -5), (-27, -15)], rim=5, lean=0.8, seed=4, cracks=[[(17, -32), (14, -26), (18, -21)]], **WOOD), 0.2, 0.74),
                  limb([(-9, 4), (0, 3), (9, 4)], [3.4, 3.6, 3.4], material="Stone")],
        "eyes": [], "lids": [], "brows": [],
    }
    for side in (-1, 1):
        c = (side * 10.8, -18.0)
        out["eyes"] += eye(c, 9.0, 8.4, look, dazed=dazed)
        if not dazed:
            out["lids"] += lidded(c, 9.0, 8.4, (0.06, 0.44) if side < 0 else (0.44, 0.06), "Wood")
        a, b = ((side * 2.5, -23), (side * 23, -33)) if not dazed else ((side * 4, -32), (side * 21, -29))
        out["brows"].append(limb([a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 1.5), b], [3.4, 3.8, 2.2], material="Oil"))
    return out


def _shaft(line: list[Point]) -> dict[str, list[Part]]:
    """Ash, thin and springy: a red wrap for the hand, a round butt."""
    x, y = line[0]
    return {"shaft": [limb(line, [6.0, 5.4, 5.0, 5.0], seed=9, **WOOD), relit(ball((x, y - 3), 8.6, 7.4, seed=2, **WOOD), 0.25, 0.72), ring((x, y - 3), 3.0, 1.6, material="Spark")],
            "wrap": [stretch(line, 0.44, 0.6, 6.8, material="Fire", surface="wrap"), band(line, 0.43, 7.0, 1.7, material="Spark"), band(line, 0.61, 7.0, 1.7, material="Spark")]}


def crown(pose: str = "still") -> Staff:
    lying = pose == "lying"
    line, at, turn, shake = {
        # Flat in the grass: only a rake somebody left, but for the eyes.
        "lying": ([(10.0, 142.0), (40.0, 144.0), (68.0, 141.0), (96.0, 142.0)], (98.0, 142.0), math.pi / 2 - 0.12, 0.0),
        "smack": ([(56.0, 174.0), (40.0, 138.0), (46.0, 98.0), (78.0, 76.0), (104.0, 92.0)], (106.0, 96.0), 2.34, 0.0),
        "open": ([(84.0, 174.0), (78.0, 144.0), (90.0, 114.0), (82.0, 88.0)], (82.0, 84.0), 0.0, 0.09),
    }.get(pose, ([(92.0, 174.0), (76.0, 146.0), (72.0, 116.0), (84.0, 86.0)], (85.0, 82.0), 0.2, 0.0))
    k = 0.78 if lying else 1.0
    head = _crown((0.2, -0.7) if lying else (0.5, 0.4), pose == "open", shake)
    pieces = _shaft(line) | {name: turned(piece, (0, 0), turn, at, k) for name, piece in head.items()}
    # Only the lying one has grass over it.
    pieces["grass"] = tuft((30, 154), 10, -0.2, 3) + tuft((78, 156), 12, 0.0, 4) + tuft((122, 172), 9, 0.2, 3) if lying else []
    x, y = line[0]
    points = {"foot": (x, y), "ground": (x, y + 5), "grip": along(line, 0.52)[0], "neck": at, "tip": spot((0, -90), turn, at, k), "face": spot((0, -18), turn, at, k)}
    xs, ys = [p[0] for p in line], [p[1] for p in line]
    hits = {"shaft": (min(xs) - 6, min(ys) - 6 if lying else at[1], max(xs) + 6, max(ys) + 6 if lying else y), "head": around(points["face"], 58 * k, 48 * k), "tines": around(spot((0, -62), turn, at, k), 84 * k, 56 * k)}
    staff = Staff(pieces, points, hits)
    return staff if lying else staff.grown(0.82)
