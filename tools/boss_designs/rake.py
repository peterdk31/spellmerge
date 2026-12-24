# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Rake: a scorpion. The tines are its legs, the shaft is the tail that smacks you."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (170, 150)
FLOOR = 134.0


def _tine(a: Point, knee: Point, tip: Point, broken: bool = False) -> list[Part]:
    """One springy tine as a leg: out, over its knee, and down to a bent claw."""
    side = 1 if tip[0] > a[0] else -1
    if broken:
        return [limb([a, knee, (knee[0] + side * 4, knee[1] + 7)], [3.6, 3.4, 1.8], material="Spark", surface="streak")]
    return [limb([a, ((a[0] + knee[0]) / 2, (a[1] + knee[1]) / 2 - 3), knee, ((knee[0] + tip[0]) / 2 + side * 3, (knee[1] + tip[1]) / 2 - 2), tip, (tip[0] - side * 5, tip[1] + 3)],
                 [3.8, 3.8, 3.6, 3.2, 2.8, 1.0], material="Spark", surface="streak")]


def _leaf(at: Point, turn: float, size: float, material: str = "Leaf") -> list[Part]:
    leaf = [mass([(0, 0), (4, -4), (10, -3.4), (15, 0), (10, 3.4), (4, 4)], rim=2, lean=0.6, material=material), rod((0, 0), (12, 0), 0.5, colour=sr.PALETTE[material][0], seam=False)]
    return turned(leaf, (0, 0), turn, at, size)


def _head(x: float, y: float, dazed: bool, look: Point) -> list[Part]:
    """The wooden block the tines are bound into: a brow, two eyes and a wire binding for a jaw."""
    out = [relit(mass([(x - 23, y - 14), (x - 10, y - 21), (x + 10, y - 21), (x + 23, y - 14), (x + 24, y + 4), (x + 15, y + 17), (x, y + 20), (x - 15, y + 17), (x - 24, y + 4)], rim=5, lean=0.8, material="Wood", surface="grain", seed=4, cracks=[[(x + 17, y - 14), (x + 14, y - 8), (x + 18, y - 3)]]), 0.2, 0.74)]
    out.append(limb([(x - 19, y + 13), (x, y + 18), (x + 19, y + 13)], [3.2, 3.6, 3.2], material="Spark", surface="wrap"))
    for side in (-1, 1):
        out += eye((x + side * 10.6, y - 1), 8.8, 8.2, look, None if dazed else ((0.1, 0.46) if side < 0 else (0.46, 0.1)), dazed=dazed)
        a, b = (x + side * 2.5, y - 5.5), (x + side * 23, y - 15.5)
        if dazed:
            a, b = (x + side * 4, y - 15), (x + side * 21, y - 12)
        out.append(limb([a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 - 1.5), b], [3.4, 3.8, 2.2], material="Oil"))
    return out


def _tail(points: list[Point]) -> list[Part]:
    """The shaft: thin where it leaves the head, heavy where it hits."""
    line = curve(points)
    end = line[-1]
    n = len(line)
    a, b, c = line[int(n * 0.70)], line[int(n * 0.78)], line[int(n * 0.86)]
    return [limb(points, [5.0, 5.4, 6.0, 7.0, 8.0], material="Wood", surface="grain", seed=9),
            limb([a, b, c], [8.4, 8.8, 9.0], material="Fire", surface="wrap"),
            relit(ball(end, 11.5, 11.0, material="Wood", surface="grain", seed=2, cracks=[[(end[0] - 5, end[1] - 3), (end[0], end[1] + 1), (end[0] - 1, end[1] + 6)]]), 0.25, 0.72),
            ring(end, 4.2, 2.4, material="Spark")]


def _legs(x: float, y: float, lift: float = 0.0) -> list[Part]:
    out: list[Part] = []
    # The far ones first; the third on the right is the broken one.
    for i, (kx, ky, tx, ty) in enumerate(((22, -28, 36, 8), (36, -18, 56, 20), (38, 0, 62, 32), (26, 12, 40, 36))):
        for side in (-1, 1):
            out += _tine((x + side * 13, y + 5 + i * 2), (x + side * kx, y + ky - lift), (x + side * tx, y + ty), broken=side > 0 and i == 1)
    return out


def scorpion(pose: str = "still") -> list[Part]:
    x, y = 84.0, 98.0
    if pose == "lying":
        # Flat in the grass: only a rake somebody left, but for the eyes.
        parts = [limb([(8, 112), (50, 110), (98, 112)], [5.0, 4.6, 5.0], material="Wood", surface="grain", seed=9), limb([(20, 111.6), (36, 110.6)], [5.8, 5.8], material="Fire", surface="wrap"),
                 ball((8, 112), 8, 7.6, material="Wood", surface="grain")]
        for k in range(-4, 5):
            tip = (152 - abs(k) * 5.0, 113 + k * 6.2)
            parts.append(limb([(106, 113 + k * 1.2), (130 - abs(k) * 2, 112 + k * 4.4), tip, (tip[0] + 3, tip[1] - 6)], [2.4, 2.4, 2.2, 1.0], material="Spark", surface="streak"))
        parts += turned(_head(x, y, False, (0.7, -0.3)), (x, y), 0.0, (104, 112), 0.72)
        parts = turned(parts, (0, 0), 0.0, (6, 0))
        return parts + _leaf((126, 96), 0.4, 1.0) + _leaf((132, 128), -0.3, 0.9, "Fire") + tuft((60, 120), 11, 0.0, 4) + tuft((112, 134), 10, 0.2, 4) + tuft((30, 121), 9, -0.2, 3)
    if pose == "open":
        # The smack that missed: bolt upright, trembling to its tines.
        tail = _tail([(x, y - 14), (x + 3, y - 34), (x - 3, y - 52), (x + 3, y - 70), (x, y - 82)])
        return sized(tail + _legs(x, y, -3) + turned(_head(x, y, True, (0, 0)), (x, y), 0.0, None, 1.16) + _leaf((x + 40, y - 6), 0.5, 0.9), 0.87, (x, FLOOR))
    if pose == "smack":
        tail = _tail([(x - 6, y - 12), (x - 34, y - 34), (x - 22, y - 66), (x + 26, y - 62), (x + 66, y + 22)])
        parts = _legs(x, y) + turned(_head(x, y, False, (0.8, 0.5)), (x, y), 0.14, None, 1.16)
        return sized([clip(tail[0], lambda px, py: px < x + 13)] + parts + _tail([(x + 14, y - 72), (x + 34, y - 60), (x + 50, y - 34), (x + 62, y - 6), (x + 68, y + 22)]) + _leaf((x - 46, y - 14), 2.6, 1.0), 0.87, (x, FLOOR))
    tail = _tail([(x + 2, y - 12), (x - 36, y - 28), (x - 40, y - 64), (x - 6, y - 84), (x + 30, y - 58)])
    parts = tail + _legs(x, y) + turned(_head(x, y, False, (0.35, 0.35)), (x, y), 0.0, None, 1.16)
    parts += _leaf((x - 40, y - 16), 2.5, 1.1) + _leaf((x + 28, y - 22), -0.7, 1.1, "Fire") + _leaf((x - 47, y + 10), 1.9, 0.9, "Fire") + _leaf((x + 44, y + 12), 0.8, 1.0)
    return sized(parts, 0.87, (x, FLOOR))
