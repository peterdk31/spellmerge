# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shears: closed, its two handles are one long shaft and its blades one great leaf. Every half has one eye."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (180, 200)
FLOOR = 192.0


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


def _sprig(x: float, y: float, turn: float, size: float, dark: bool = False) -> list[Part]:
    """A cut leaf, its rib down the middle."""
    leaf = relit(mass([(-3, 0), (3, -5.5), (11, -5), (20, 0), (11, 5), (3, 5.5)], rim=2.5, lean=0.7, material="Leaf"), 0.5 if dark else 0.3, 0.95 if dark else 0.72)
    return turned([leaf, rod((0, 0), (15, 0), 0.55, colour="#2f4022", seam=False)], (0, 0), turn, (x, y), size)


def _socket(upper: bool, dazed: bool, look: Point) -> list[Part]:
    """The wooden root of a blade with its one eye; the angry brow runs on into the blade."""
    s = 1 if upper else -1
    at = (4.0, -10.0 * s)
    lid = None if dazed else ((0.08, 0.36) if upper else (0.06, 0.2))
    out = [relit(ball((3, -9 * s), 15, 14, material="Wood", surface="grain", seed=6), 0.2, 0.74)]
    out += eye(at, 9.6, 9.2, look, lid, dazed=dazed)
    if upper:
        out.append(limb([(-10, -21), (4, -21), (18, -13)], [2.2, 3.8, 3.0], material="Leaf"))
    return out


def _pin(at: Point) -> list[Part]:
    return [ball(at, 6.0, 6.0, material="Spark", glint=True), limb([(at[0] - 3, at[1] + 2), (at[0] + 3, at[1] - 2)], [0.8, 0.8], colour=OUTLINE, seam=False)]


def _handle(line: list[Point], side: int) -> list[Part]:
    """Half of the one long staff it was: round outside, sawn flat and pale inside."""
    parts = [limb(line, [5.4, 5.2, 5.0, 5.4], material="Wood", surface="grain", seed=5 + side)]
    parts.append(limb([(x - side * 3.4, y) for x, y in (along(line, t)[0] for t in (0.06, 0.35, 0.65, 0.92))], [1.7, 1.6, 1.6, 1.7], material="Skin", surface="board", seam=False))
    x, y = line[0]
    return parts + [ball((x + side * 1.5, y - 3), 7.6, 6.0, material="Wood", surface="grain", seed=5)]


def _half(line: list[Point], side: int, open_by: float, dazed: bool, look: Point) -> list[Part]:
    """One handle, and its blade from the pin at its top, pointing up; `side` -1 is Left."""
    upper = side < 0
    turn = -1.5708 + side * open_by
    return _handle(line, side) + turned(_blade(upper), (0, 0), turn, line[-1], 0.72) + turned(_socket(upper, dazed, look), (0, 0), turn, (line[-1][0], line[-1][1] - 9), 0.98)


def _garland(at: Point) -> list[Part]:
    """What it cut and never shook off, caught round the pin."""
    parts: list[Part] = []
    for x, y, a, k in ((-13, 10, 2.7, 0.9), (13, 10, 0.4, 0.9), (-8, 14, 2.1, 0.8), (8, 14, 1.0, 0.8)):
        parts += _sprig(at[0] + x * 0.6, at[1] + y * 0.6, a, k, True)
    return parts


def leaf(pose: str = "still") -> list[Part]:
    """Closed: a staff. The two halves lean on each other all the way down."""
    dazed = pose == "open"
    if pose == "snip":
        pin = (78.0, 98.0)
        left, right = [(62.0, 190.0), (58.0, 160.0), (66.0, 128.0), pin], [(84.0, 190.0), (92.0, 160.0), (88.0, 128.0), pin]
        halves = _half(right, 1, 0.62, False, (-0.2, 0.6)) + _half(left, -1, 0.62, False, (-0.2, 0.6))
        return grown(turned(halves + _garland(pin) + _pin(pin), pin, 0.5, (70, 110)), 0.86, (72, 190))
    line = [(80.0, 190.0), (89.0, 158.0), (79.0, 126.0), (86.0, 98.0)]
    pin = line[-1]
    left, right = [[(x + side * 4.6, y) for x, y in line[:-1]] + [pin] for side in (-1, 1)]
    bound = [stretch(line, 0.4, 0.56, 11.0, material="Fire", surface="wrap"), band(line, 0.39, 11.4, 1.8, material="Spark"), band(line, 0.57, 11.4, 1.8, material="Spark")]
    parts = _half(right, 1, 0.03, dazed, (0.3, 0.6)) + _half(left, -1, 0.03, dazed, (0.3, 0.6)) + bound + _garland(pin) + _pin(pin)
    if pose == "open":
        # Beak down in the lawn: the shaft stands on its head.
        parts = [clip(p, lambda x, y: y < 184) for p in turned(parts, pin, 2.7, (96, 119), 0.92)]
        return parts + tuft((130, 186), 12, -0.2, 5) + tuft((144, 186), 10, 0.4, 4)
    return grown(turned(parts, line[0], 0.08, None), 0.86, line[0])


def half(pose: str = "left") -> list[Part]:
    """Phase two: one blade, one eye, one handle: half a staff each. Left hops, and so does Right."""
    side = -1 if pose == "left" else 1
    line = [(84.0, 190.0), (84.0 + side * 7, 160.0), (84.0 + side * 2, 130.0), (86.0, 106.0)]
    return grown(_half(line, side, 0.12, False, (0.3, 0.6)) + _pin(line[-1]), 0.9, line[0])
