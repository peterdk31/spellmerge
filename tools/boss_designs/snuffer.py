# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snuffer, the Dead Lantern: a street lamp that puts lights out. Under its bell, where the light was, sits the dark."""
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


def _shaft(line: list[Point]) -> dict[str, list[Part]]:
    """A long black iron rod, a purple wrap for the hand, and the ring it hung by for a foot."""
    x, y = line[0]
    return {"shaft": [ring((x, y - 9), 10.5, 5.6, material="Spark"), limb([(x, y - 17), *line[1:]], [5.0, 5.2, 5.2, 5.4], material="Stone"), ball((x, y - 20), 7.4, 5.0, material="Spark", glint=True), band(line, 0.9, 6.8, 2.2, material="Spark")],
            "wrap": [stretch(line, 0.42, 0.6, 7.0, material="Void", surface="wrap"), band(line, 0.41, 7.4, 1.8, material="Spark"), band(line, 0.61, 7.4, 1.8, material="Spark")]}


def lantern(pose: str = "still") -> Staff:
    """A tall iron staff with the bell on top like a lamp's hood, and under it, where the light was, the dark.
    To put a candle out it takes its bell off, and then its head is bare."""
    line, turn, shut, cap, tilt = {
        "slam": ([(50.0, 176.0), (42.0, 140.0), (46.0, 108.0), (58.0, 80.0)], 0.25, 0.0, (134.0, 122.0), 0.3),
        "open": ([(54.0, 176.0), (64.0, 142.0), (52.0, 112.0), (46.0, 86.0)], -0.3, 0.0, (128.0, 170.0), 0.06),
    }.get(pose, ([(86.0, 176.0), (80.0, 142.0), (88.0, 110.0), (84.0, 78.0)], -0.1, 0.24, None, 0.0))
    neck = line[-1]
    dark = [(-33, -30), (-31, -12), (-20, 0), (-24, 14), (-14, 8), (-9, 22), (-1, 8), (6, 18), (12, 6), (22, 12), (21, -1), (31, -12), (33, -30)]
    if cap:  # Nothing holds it down now: it stands up like a flame that is black.
        dark = [(-24, -34), (-31, -14), (-20, 0), (-24, 14), (-14, 8), (-9, 22), (-1, 8), (6, 18), (12, 6), (22, 12), (21, -1), (31, -16), (26, -34), (27, -52), (16, -42), (9, -66), (0, -46), (-11, -58), (-12, -42), (-25, -50)]
    dazzled = [part for side in (-1, 1) for c in ((side * 11.0, -14.0),) for part in (ball(c, 9.4, 9, colour="#a0309a", seam=False), ball(c, 8.2, 7.8, colour="#e08ad8", seam=False), ring(c, 5.6, 3.8, colour=NIGHT, seam=False), ball(c, 1.6, 1.6, colour=NIGHT, seam=False))]
    head = {
        "dark": _night(dark),
        "eyes": dazzled if pose == "open" else _eyes(0, -14, shut),
        # Two thin arms, from when it was a lantern.
        "arms": [limb([(side * 34, -28), (side * 33, -10), (side * 9, 6)], [2.2, 2.0, 2.4], material="Spark") for side in (-1, 1)],
    }
    # Where the bell is: on its head, or thrown.
    k = 0.86
    rim, lean = (cap, tilt) if cap else (spot((0, -28), turn, neck, k), turn)
    pieces = _shaft(line) | {name: turned(piece, (0, 0), turn, neck, k) for name, piece in head.items()}
    # The light that leaks out under the bell, once it is stuck over a candle.
    pieces["glow"] = [ball((rim[0], rim[1] + 2), 42, 9, colour="#ffa23c", seam=False), ball((rim[0], rim[1] + 1), 38, 7, colour="#fff3a6", seam=False)] if pose == "open" else []
    pieces |= {name: turned(piece, (0, 0), lean, rim, k) for name, piece in _cap().items()}
    points = {"foot": line[0], "ground": line[0], "grip": along(line, 0.5)[0], "neck": neck, "tip": spot((0, -76), lean, rim, k), "face": spot((0, -14), turn, neck, k), "bell": rim}
    xs, ys = [p[0] for p in line], [p[1] for p in line]
    hits = {"shaft": (min(xs) - 6, min(ys), max(xs) + 6, line[0][1]), "head": turned_box((-32, -62 if cap else -34, 32, 14), turn, neck, k), "bell": turned_box((-36, -64, 36, 6), lean, rim, k)}
    return Staff(pieces, points, hits).grown(0.86)
