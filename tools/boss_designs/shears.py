# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shears: closed, its two handles are one long shaft and its blades one great leaf. Every half has one eye."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (180, 200)
FLOOR = 192.0
SCALE = 0.86


# Where a blade can be hit, pointing up from the pin: Left and Right.
BLADE: dict[int, Box] = {-1: (-16, -82, 2, -14), 1: (-2, -82, 16, -14)}


def _blade(upper: bool) -> list[Part]:
    """One blade along +x from the pin at (0, 0), its cutting edge toward the other."""
    s = 1 if upper else -1
    line = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (113, 3 * s), (60, 3.0 * s), (20, 3.0 * s), (-6, 6 * s)]
    held = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (110, 0), (60, -1.2 * s), (20, -1.2 * s), (-6, 2 * s)]
    parts = [relit(mass(line, rim=4, lean=0.8, material="Bone", cracks=[[(40, -8 * s), (47, -10 * s)], [(70, -5 * s), (75, -6 * s)]]), 0.22 if upper else 0.5, 0.52 if upper else 0.8)]
    # The ground edge, and the hollow along the blade.
    parts.append(clip(mass(line, rim=2, colour="#f4f1ea", seam=False), lambda x, y, h=inside(held): not h(x, y) and x > 14 and y * s > -2))
    parts.append(limb([(24, -9.5 * s), (52, -8.4 * s), (76, -4.6 * s)], [1.7, 1.5, 0.7], colour="#a39fb8", seam=False))
    for x, y, r in ((33, -13 * s, 1.5), (58, -10 * s, 1.1), (82, -3 * s, 1.0)):
        parts.append(ball((x, y), r, r, material="Wood", seam=False))
    return parts


def _sprig(x: float, y: float, turn: float, size: float) -> list[Part]:
    """A cut leaf, its rib down the middle."""
    leaf = relit(mass([(-3, 0), (3, -5.5), (11, -5), (20, 0), (11, 5), (3, 5.5)], rim=2.5, lean=0.7, material="Leaf"), 0.5, 0.95)
    return turned([leaf, rod((0, 0), (15, 0), 0.55, colour="#2f4022", seam=False)], (0, 0), turn, (x, y), size)


def _face(upper: bool, dazed: bool, look: Point, narrow: bool = False) -> dict[str, list[Part]]:
    """The wooden root of a blade with its one eye; the angry brow runs on into the blade."""
    s = 1 if upper else -1
    at = (4.0, -10.0 * s)
    return {"socket": [relit(ball((3, -9 * s), 15, 14, material="Wood", surface="grain", seed=6), 0.2, 0.74)],
            "eye": eye(at, 9.6, 9.2, look, dazed=dazed),
            "lid": [] if dazed else lidded(at, 9.6, 9.2, (0.36, 0.62) if narrow else (0.08, 0.36) if upper else (0.06, 0.2), "Wood"),
            "brow": [limb([(-10, -21), (4, -21), (18, -13)], [2.2, 3.8, 3.0], material="Leaf")] if upper else []}


def _pin(at: Point) -> list[Part]:
    return [ball(at, 6.0, 6.0, material="Spark", glint=True), limb([(at[0] - 3, at[1] + 2), (at[0] + 3, at[1] - 2)], [0.8, 0.8], colour=OUTLINE, seam=False)]


def _handle(line: list[Point], side: int) -> list[Part]:
    """Half of the one long staff it was: round outside, sawn flat and pale inside."""
    parts = [limb(line, [5.4, 5.2, 5.0, 5.4], material="Wood", surface="grain", seed=5 + side)]
    parts.append(limb([(x - side * 3.4, y) for x, y in (along(line, t)[0] for t in (0.06, 0.35, 0.65, 0.92))], [1.7, 1.6, 1.6, 1.7], material="Skin", surface="board", seam=False))
    x, y = line[0]
    return parts + [ball((x + side * 1.5, y - 3), 7.6, 6.0, material="Wood", surface="grain", seed=5)]


def _half(line: list[Point], side: int, open_by: float, dazed: bool, look: Point, narrow: bool = False) -> dict[str, list[Part]]:
    """One handle, and its blade from the pin at its top, pointing up; `side` -1 is Left."""
    upper = side < 0
    turn = -1.5708 + side * open_by
    x, y = line[-1]
    out = {"handle": _handle(line, side), "blade": turned(_blade(upper), (0, 0), turn, (x, y), 0.72)}
    out |= {name: turned(piece, (0, 0), turn, (x, y - 9), 0.98) for name, piece in _face(upper, dazed, look, narrow).items()}
    return {f"{name}_{'left' if side < 0 else 'right'}": piece for name, piece in out.items()}


def _garland(at: Point) -> list[Part]:
    """What it cut and never shook off, caught round the pin."""
    parts: list[Part] = []
    for x, y, a, k in ((-13, 10, 2.7, 0.9), (13, 10, 0.4, 0.9), (-8, 14, 2.1, 0.8), (8, 14, 1.0, 0.8)):
        parts += _sprig(at[0] + x * 0.6, at[1] + y * 0.6, a, k)
    return parts


def leaf(pose: str = "still", gaze: float | None = None) -> Staff:
    """Closed: a staff. The two halves lean on each other all the way down. `narrow` and `dazed` are `still` with its
    eyes so. `gaze`: the way both eyes look (radians, the picture's own)."""
    if pose == "snip":
        line = [(72.0, 190.0), (75.0, 160.0), (77.0, 128.0), (78.0, 98.0)]
        gape, look = 0.62, (-0.2, 0.6)
        left, right = [(62.0, 190.0), (58.0, 160.0), (66.0, 128.0), line[-1]], [(84.0, 190.0), (92.0, 160.0), (88.0, 128.0), line[-1]]
    else:
        line = [(80.0, 190.0), (89.0, 158.0), (79.0, 126.0), (86.0, 98.0)]
        gape, look = 0.03, (0.3, 0.6)
        left, right = [[(x + side * 4.6, y) for x, y in line[:-1]] + [line[-1]] for side in (-1, 1)]
    pin = line[-1]
    # Beak down in the lawn, the shaft stands on its head.
    about, turn, to, k = {"snip": (pin, 0.5, (70.0, 110.0), 1.0), "open": (pin, 2.7, (96.0, 124.0), SCALE)}.get(pose, (line[0], 0.08, line[0], 1.0))
    dazed, narrow = pose in ("open", "dazed"), pose == "narrow"
    looks = {side: look if gaze is None else spot((1.15, 0.0), gaze - turn + 1.5708 - side * gape, (0.0, 0.0)) for side in (-1, 1)}
    pieces = _half(right, 1, gape, dazed, looks[1], narrow) | _half(left, -1, gape, dazed, looks[-1], narrow)
    # The wrap ties the handles together, so it is off while they are apart.
    pieces["wrap"] = [] if pose == "snip" else [stretch(line, 0.4, 0.56, 11.0, material="Fire", surface="wrap"), band(line, 0.39, 11.4, 1.8, material="Spark"), band(line, 0.57, 11.4, 1.8, material="Spark")]
    pieces |= {"leaves": _garland(pin), "pin": _pin(pin)}
    pieces = {name: turned(piece, about, turn, to, k) for name, piece in pieces.items()}
    pieces["grass"] = []
    place = lambda p: spot((p[0] - about[0], p[1] - about[1]), turn, to, k)  # noqa: E731
    points = {"foot": place(line[0]), "grip": place(along(line, 0.48)[0]), "neck": place(pin), "tip": place((pin[0], pin[1] - 80)), "face": place((pin[0], pin[1] - 11))}
    fx, fy = points["foot"]
    points["ground"] = (fx, fy + 3)
    if pose == "open":
        pieces = {name: [clip(part, lambda x, y: y < 184) for part in piece] for name, piece in pieces.items()}
        pieces["grass"] = tuft((130, 186), 12, -0.2, 5) + tuft((144, 186), 10, 0.4, 4)
        points["ground"] = (points["tip"][0], 184.0)
    ends = [points["foot"], points["neck"]]
    left_x, top, right_x, low = min(p[0] for p in ends), min(p[1] for p in ends), max(p[0] for p in ends), max(p[1] for p in ends)
    hits = {"shaft": (left_x - 9, top, right_x + 9, low), "face": turned_box((-22, -28, 22, 6), turn, points["neck"], k)}
    for name, side in (("blade_left", -1), ("blade_right", 1)):
        hits[name] = turned_box(BLADE[side], turn + side * gape, points["neck"], k)
    staff = Staff(pieces, points, hits)
    return staff if pose == "open" else staff.grown(SCALE)


def half(pose: str = "left") -> Staff:
    """Phase two: one blade, one eye, one handle: half a staff each. Left hops, and so does Right."""
    side = -1 if pose == "left" else 1
    line = [(84.0, 190.0), (84.0 + side * 7, 160.0), (84.0 + side * 2, 130.0), (86.0, 106.0)]
    (x, y), (px, py) = line[0], line[-1]
    points = {"foot": (x, y), "ground": (x, y + 3), "grip": along(line, 0.48)[0], "neck": (px, py), "tip": spot((0, -80), side * 0.12, (px, py)), "face": spot((side * 10, -13), side * 0.12, (px, py))}
    hits = {"shaft": (min(p[0] for p in line) - 6, py, max(p[0] for p in line) + 6, y), "face": around(points["face"], 30, 30), f"blade_{pose}": turned_box(BLADE[side], side * 0.12, (px, py))}
    return Staff(_half(line, side, 0.12, False, (0.3, 0.6)) | {"pin": _pin((px, py))}, points, hits).grown(0.9)
