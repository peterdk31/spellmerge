# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shears: closed, its two handles are one long shaft and its blades one great leaf. Every half has one eye."""
from __future__ import annotations

from dataclasses import dataclass

from finish import dressed, knot, steel
from shapes import *  # noqa: F403

SIZE = (180, 200)
FLOOR = 192.0
SCALE = 0.86


@dataclass(frozen=True)
class Look:
    """How far its art is calmed: its lids, and how much it carries."""

    lid: float  # The upper lid of both eyes, as a share of the eye's height.
    frown: float  # How much further down that lid comes at the nose.
    leaves: int  # What is left of its own clippings round the pin.
    corded: bool  # Tied with a gardener's red twine where it was sawn, or wrapped in cloth between two brass rings.
    bark: bool  # Its one brow is a ridge of bark, or a seed pod.


LIGHT = Look(lid=0.14, frown=0.06, leaves=4, corded=False, bark=False)
FIRM = Look(lid=0.23, frown=0.1, leaves=2, corded=True, bark=True)
LOOK = LIGHT


# Where a blade can be hit, pointing up from the pin: Left and Right.
BLADE: dict[int, Box] = {-1: (-16, -82, 2, -14), 1: (-2, -82, 16, -14)}


def _blade(upper: bool) -> list[Part]:
    """One blade along +x from the pin at (0, 0), its cutting edge toward the other."""
    s = 1 if upper else -1
    line = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (113, 3 * s), (60, 3.0 * s), (20, 3.0 * s), (-6, 6 * s)]
    held = [(-10, -4 * s), (4, -18 * s), (30, -21 * s), (70, -14 * s), (102, -4 * s), (110, 0), (60, -1.2 * s), (20, -1.2 * s), (-6, 2 * s)]
    nick = inside([(44, -24 * s), (47.5, -16.5 * s), (51, -24 * s)], smooth=False)
    parts = [clip(steel(mass(line, rim=4, material="Bone"), [*line[1:5], (113, -s)], s), lambda x, y: not (upper and nick(x, y)))]
    # The ground edge, and two marks of the stone it was honed on.
    parts.append(clip(mass(line, rim=2, colour="#f4f1ea", seam=False), lambda x, y, h=inside(held): not h(x, y) and x > 14 and y * s > -2))
    for a, b in ((27, 41), (66, 76)):
        y = {27: -9.0, 66: -5.6}[a] * s
        parts.append(rod((a, y), (b, y), 0.42, colour="#a39fb8" if upper else "#f4f1ea", seam=False))
    return parts


def _sprig(x: float, y: float, turn: float, size: float) -> list[Part]:
    """A leaf it cut, straight across, as it cuts everything: one side of its rib in the light."""
    edge = [(-3, 0), (3, -5.5), (11, -5), (20, 0), (11, 5), (3, 5.5)]
    cut = lambda px, py: px < 14.5  # noqa: E731
    leaf = [clip(mass(edge, colour=sr.PALETTE["Leaf"][0]), cut), clip(mass(edge, colour=sr.PALETTE["Leaf"][1], seam=False), lambda px, py: cut(px, py) and py < 0)]
    return turned(leaf, (0, 0), turn, (x, y), size)


def _face(upper: bool, dazed: bool, look: Point, narrow: bool = False) -> dict[str, list[Part]]:
    """The wooden root of a blade with its one eye; the angry brow runs on into the blade."""
    s = 1 if upper else -1
    at = (4.0, -10.0 * s)
    return {"socket": [knot(ball((3, -9 * s), 15, 14, material="Wood", seed=6 + s), at)],
            "eye": eye(at, 9.6, 9.2, look, dazed=dazed) + ([] if dazed else _upper_lid(at, s, 0.4 if narrow else LOOK.lid)),
            "lid": [] if dazed else lidded(at, 9.6, 9.2, (0.08, 0.36) if upper else (0.06, 0.2), "Wood"),
            "brow": [limb([(-10, -21), (4, -21), (18, -13)], [2.2, 3.8, 3.0], material="Oil" if LOOK.bark else "Leaf", surface="calm")] if upper else []}


def _upper_lid(at: Point, s: int, down: float) -> list[Part]:
    """The lid it looks out from under. The blade points along +x, so that is up; the nose is at y 0."""
    x, y = at
    edge = lambda py: x + 9.2 - 18.4 * (down + LOOK.frown * s * (py - y) / 9.6)  # noqa: E731
    lid = clip(ball(at, 10.5, 10.1, material="Wood", surface="calm"), lambda px, py: px > edge(py))
    return [lid, clip(ball(at, 9.6, 9.2, colour=OUTLINE, seam=False), lambda px, py: edge(py) - 0.9 < px <= edge(py))]


def _pin(at: Point) -> list[Part]:
    return [ball(at, 6.0, 6.0, material="Spark", surface="calm"), limb([(at[0] - 3, at[1] + 2), (at[0] + 3, at[1] - 2)], [0.8, 0.8], colour=OUTLINE, seam=False)]


def _handle(line: list[Point], side: int) -> list[Part]:
    """Half of the one long staff it was: round outside, sawn flat and pale inside."""
    parts = [limb(line, [5.4, 5.2, 5.0, 5.4], material="Wood", surface="wood", seed=5 + side)]
    parts.append(limb([(x - side * 3.4, y) for x, y in (along(line, t)[0] for t in (0.06, 0.35, 0.65, 0.92))], [1.7, 1.6, 1.6, 1.7], material="Skin", surface="sawn", seam=False))
    x, y = line[0]
    return parts + [ball((x + side * 1.5, y - 3), 7.6, 6.0, material="Wood", surface="calm")]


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
    for x, y, a, k in ((-13, 10, 2.7, 0.9), (13, 10, 0.4, 0.9), (-8, 14, 2.1, 0.8), (8, 14, 1.0, 0.8))[: LOOK.leaves]:
        parts += _sprig(at[0] + x * 0.6, at[1] + y * 0.6, a, k)
    return parts


def _tie(line: list[Point]) -> list[Part]:
    """What holds the two sawn halves together."""
    if LOOK.corded:
        turns = [band(line, 0.415 + n * 0.031, 9.6, 1.7, material="Fire", surface="calm") for n in range(5)]
        (x, y), _ = along(line, 0.54)
        return [limb([(x + 5, y - 3), (x + 8, y + 5), (x + 6, y + 10)], [1.3, 1.3, 1.0], material="Fire", surface="calm"), *turns]
    cloth = stretch(line, 0.4, 0.56, 10.4, material="Fire", surface="calm")
    folds = [band(line, t, 9.6, 0.4, slant=2.4, colour=sr.PALETTE["Fire"][0], seam=False) for t in (0.44, 0.48, 0.52)]
    return [cloth, *folds] + [band(line, t, 10.8, 1.3, colour=sr.PALETTE["Spark"][0]) for t in (0.395, 0.565)]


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
    pieces["wrap"] = [] if pose == "snip" else _tie(line)
    pieces |= {"leaves": _garland(pin), "pin": _pin(pin)}
    pieces = {name: [dressed(part) for part in turned(piece, about, turn, to, k)] for name, piece in pieces.items()}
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
    pieces = _half(line, side, 0.12, False, (0.3, 0.6)) | {"pin": _pin((px, py))}
    return Staff({name: [dressed(part) for part in piece] for name, piece in pieces.items()}, points, hits).grown(0.9)
