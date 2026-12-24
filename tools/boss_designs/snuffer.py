# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snuffer: a long staff with a brass bell for a hood, and the night looks out of it."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (180, 184)
FLOOR = 176.0
NIGHT = "#14121f"
EDGE = "#4a1450"


def _night(points: list[Point]) -> list[Part]:
    """The dark that lives in it, with a thin light edge, so it reads on a dark floor."""
    edge = [mass([(x + dx, y + dy) for x, y in points], rim=1.4, colour=EDGE, seam=False) for dx, dy in ((0, 0), (0, -2.8), (-1.4, -1.4), (1.4, -1.4))]
    return edge + [mass([(x, y - 1.4) for x, y in points], rim=1, colour=NIGHT, seam=False)]


def _eyes(x: float, y: float, shut: float) -> list[Part]:
    out: list[Part] = []
    for side in (-1, 1):
        c = (x + side * 11.0, y)
        a, b = (c[0] - 10, y - 9 + 18 * (shut + side * 0.14)), (c[0] + 10, y - 9 + 18 * (shut - side * 0.14))
        for part in (ball(c, 9.4, 9, colour="#a0309a", seam=False), ball(c, 8.2, 7.8, colour="#e08ad8", seam=False), ball((c[0] + 2, c[1] + 2.4), 3.0, 4.0, colour=NIGHT, seam=False), ball((c[0] + 0.6, c[1] + 0.8), 1.0, 1.0, colour="#f4f1ea", seam=False)):
            out.append(clip(part, below(a, b)))
    return out


def _bell(mouth: float) -> list[Part]:
    """The bell about the middle of its mouth, opening to +x; its tip goes back. `mouth` is how much of the
    opening is seen (its half width)."""
    cone = [(0, -38), (-16, -33), (-36, -25), (-56, -17), (-72, -12), (-80, -5), (-77, 3), (-60, 10), (-38, 21), (-16, 32), (0, 38)]
    parts = [relit(mass(cone, rim=8, lean=1.0, wobble=0.05, material="Spark", seed=5, cracks=[[(-40, -8), (-33, -3), (-38, 3)]]), 0.36, 0.8)]
    held = mass(cone, rim=1).test
    soot = [(4, -40), (-12, -36), (-20, -28), (-11, -22), (-25, -14), (-12, -6), (-22, 4), (-11, 11), (-26, 22), (-14, 34), (4, 40)]
    parts.append(clip(relit(mass(soot, rim=3, lean=0.8, material="Oil", seam=False), 0.4, 0.95), lambda px, py: held(px, py) is not None))
    parts += [limb([(-62, -17), (-59, -3), (-61, 11)], [2.4, 2.8, 2.4], material="Stone"), ball((-82, -2), 7.4, 7.2, material="Stone", glint=True)]
    # Wax, from every candle it has ever closed.
    for x, y, long in ((-30, -20, 15), (-42, -14, 20), (-51, -12, 10)):
        parts.append(limb([(x, y - 5), (x - 1, y + long * 0.4), (x - 2, y + long)], [3.0, 2.8, 3.6], material="Bone"))
    return parts + [ball((0, 0), mouth + 6, 41, material="Spark"), ball((1, 0), mouth, 35, colour=NIGHT)]


def _shaft(line: list[Point]) -> list[Part]:
    """A long black iron rod, a purple wrap for the hand, and the ring it hung by for a foot."""
    x, y = line[0]
    return [ring((x, y - 9), 10.5, 5.6, material="Spark"), limb([(x, y - 17), *line[1:]], [5.0, 5.2, 5.2, 5.4], material="Stone"), ball((x, y - 20), 7.4, 5.0, material="Spark", glint=True),
            stretch(line, 0.42, 0.6, 7.0, material="Void", surface="wrap"), band(line, 0.41, 7.4, 1.8, material="Spark"), band(line, 0.61, 7.4, 1.8, material="Spark"), band(line, 0.9, 6.8, 2.2, material="Spark")]


def hood(pose: str = "still") -> list[Part]:
    if pose == "slam":
        # Over the candle it comes, the whole night open under it.
        line = [(48.0, 176.0), (40.0, 138.0), (46.0, 100.0), (74.0, 72.0)]
        at, turn = (112.0, 92.0), 0.95
        head = turned(_bell(20), (0, 0), turn, at, 0.92)
        smoke = _night([(88, 116), (84, 128), (92, 140), (90, 154), (100, 148), (106, 162), (114, 148), (126, 150), (128, 134), (138, 124), (140, 100), (120, 96)])
        return grown(smoke + _shaft(line) + head + _eyes(113, 94, 0.0), 0.96, line[0])
    if pose == "open":
        # Stuck over a candle, and cannot turn: the light leaks out all round.
        line = [(48.0, 176.0), (35.0, 142.0), (44.0, 106.0), (74.0, 94.0), (102.0, 116.0)]
        foot = (112.0, 158.0)
        glow = [ball((foot[0], foot[1] + 4), 48, 13, colour="#ffa23c", seam=False), ball((foot[0], foot[1] + 3), 43, 10, colour="#fff3a6", seam=False)]
        return grown(glow + _shaft(line) + turned(_bell(4), (0, 0), 1.5707, foot, 0.92), 0.96, line[0])
    line = [(66.0, 176.0), (74.0, 140.0), (63.0, 106.0), (74.0, 72.0)]
    at = (98.0, 54.0)
    drip = _night([(86, 74), (84, 90), (91, 102), (87, 114), (96, 124), (100, 108), (108, 104), (111, 116), (117, 100), (120, 74), (104, 66)])
    head = turned(_bell(27), (0, 0), 0.24, at, 0.84)
    return grown(_shaft(line) + drip + head + _eyes(99, 50, 0.22), 0.96, line[0])


# --- the Dead Lantern: a street lamp that puts lights out -------------------------------------------------

def _cap() -> dict[str, list[Part]]:
    """The bell, mouth down, the middle of its rim at (0, 0)."""
    cone = [(-40, -2), (-33, -14), (-26, -30), (-17, -48), (-8, -60), (0, -64), (8, -60), (17, -48), (26, -30), (33, -14), (40, -2), (0, 6)]
    held = mass(cone, rim=1).test
    soot = [(-41, 2), (-32, -16), (-25, -8), (-17, -20), (-9, -8), (0, -18), (9, -8), (18, -22), (26, -9), (33, -16), (41, 2), (0, 8)]
    return {
        "bell": [relit(mass(cone, rim=8, lean=1.0, wobble=0.05, material="Spark", seed=5, cracks=[[(-18, -32), (-11, -27), (-14, -20)]]), 0.4, 0.82),
                 clip(relit(mass(soot, rim=3, lean=0.8, material="Oil", seam=False), 0.4, 0.95), lambda px, py: held(px, py) is not None),
                 limb([(-11, -52), (0, -49), (11, -52)], [2.6, 3.0, 2.6], material="Stone"), ring((0, -71), 8.4, 4.4, material="Stone"),
                 limb([(-42, -3), (-26, 2), (0, 4), (26, 2), (42, -3)], [4.2, 5.0, 5.2, 5.0, 4.2], material="Spark", surface="streak")],
        "wax": [limb([(x, y), (x - 1, y + long * 0.5), (x - 1, y + long)], [2.8, 2.6, 3.4], material="Bone") for x, y, long in ((-14, -44, 18), (-5, -50, 12), (-31, 3, 12), (24, 3, 8))],
    }


def lantern(pose: str = "still") -> Staff:
    """A tall iron staff with the bell on top like a lamp's hood, and under it, where the light was, the dark.
    To put a candle out it takes its bell off, and then its head is bare."""
    line, turn, shut, cap, tilt = {
        "slam": ([(50.0, 176.0), (42.0, 140.0), (46.0, 108.0), (58.0, 80.0)], 0.25, 0.0, (134.0, 122.0), 0.3),
        "open": ([(54.0, 176.0), (64.0, 142.0), (52.0, 112.0), (46.0, 86.0)], -0.3, 0.0, (128.0, 170.0), 0.06),
    }.get(pose, ([(86.0, 176.0), (80.0, 142.0), (88.0, 110.0), (84.0, 78.0)], -0.1, 0.24, None, 0.0))
    neck = line[-1]
    bare = pose != "still"
    dark = [(-33, -30), (-31, -12), (-20, 0), (-24, 14), (-14, 8), (-9, 22), (-1, 8), (6, 18), (12, 6), (22, 12), (21, -1), (31, -12), (33, -30)]
    if bare:  # Nothing holds it down now: it stands up like a flame that is black.
        dark = [(-24, -34), (-31, -14), (-20, 0), (-24, 14), (-14, 8), (-9, 22), (-1, 8), (6, 18), (12, 6), (22, 12), (21, -1), (31, -16), (26, -34), (27, -52), (16, -42), (9, -66), (0, -46), (-11, -58), (-12, -42), (-25, -50)]
    dazzled = [part for side in (-1, 1) for c in ((side * 11.0, -14.0),) for part in (ball(c, 9.4, 9, colour="#a0309a", seam=False), ball(c, 8.2, 7.8, colour="#e08ad8", seam=False), ring(c, 5.6, 3.8, colour=NIGHT, seam=False), ball(c, 1.6, 1.6, colour=NIGHT, seam=False))]
    head = {
        "dark": _night(dark),
        "eyes": dazzled if pose == "open" else _eyes(0, -14, shut),
        # Two thin arms, from when it was a lantern.
        "arms": [limb([(side * 34, -28), (side * 33, -10), (side * 9, 6)], [2.2, 2.0, 2.4], material="Spark") for side in (-1, 1)],
    }
    held = lambda parts: turned(parts, (0, 0), turn, neck, 0.86)  # noqa: E731
    pieces = {"shaft": _shaft(line)} | {name: held(piece) for name, piece in head.items()}
    if pose == "open":
        x, y = cap
        pieces["glow"] = [ball((x, y + 2), 42, 9, colour="#ffa23c", seam=False), ball((x, y + 1), 38, 7, colour="#fff3a6", seam=False)]
    for name, piece in _cap().items():
        pieces[name] = turned(piece, (0, 0), tilt, cap, 0.86) if bare else held(turned(piece, (0, 0), 0.0, (0, -28)))
    points = {"foot": line[0], "ground": line[0], "grip": along(line, 0.5)[0], "neck": neck, "tip": spot((0, -104), turn, neck, 0.86), "face": spot((0, -14), turn, neck, 0.86)}
    return Staff(pieces, points, {"head": around(points["face"], 60, 60)}).grown(0.86)
