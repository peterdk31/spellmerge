# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Snuffer: a brass bell with the night in it."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (150, 160)
FLOOR = 154.0
NIGHT = "#14121f"


def _dark(points: list[Point]) -> list[Part]:
    """The night that lives in it, with a thin light edge, so it reads on a dark floor."""
    return [mass(points, rim=1.4, colour="#4a1450", seam=False), mass([(x, y - 1.6) for x, y in points], rim=1, colour=NIGHT, seam=False)]


def _smoke(x: float, y: float, long: float, away: float) -> list[Part]:
    """What it stands on: the night runs out from under the rim like smoke, down to one curled end."""
    n = [(x - 36, y), (x - 34, y + long * 0.4), (x - 27, y + long * 0.72), (x - 30 + away, y + long * 0.96), (x - 42 + away, y + long * 0.9), (x - 47 + away, y + long * 0.76), (x - 53 + away, y + long * 0.92), (x - 44 + away, y + long * 1.1), (x - 20 + away, y + long * 1.12), (x + 6, y + long * 0.96), (x + 26, y + long * 0.62), (x + 34, y + long * 0.3), (x + 36, y)]
    puffs = [ball((x + 20 - away * 0.4, y + long * 1.02), 5.0, 4.2, colour="#4a1450", seam=False), ball((x + 20 - away * 0.4, y + long * 1.02 - 1), 4.4, 3.4, colour=NIGHT, seam=False)]
    return [clip(p, lambda px, py: py > y - 2) for p in _dark(n)] + puffs


def _eyes(x: float, y: float, dazed: bool, shut: float = 0.5) -> list[Part]:
    out: list[Part] = []
    for side in (-1, 1):
        c = (x + side * 12.5, y)
        if dazed:
            out += [ball(c, 9, 8.4, colour="#a0309a", seam=False), ball(c, 7.8, 7.2, colour="#e08ad8", seam=False), ring(c, 5.6, 3.8, colour=NIGHT, seam=False), ball(c, 1.6, 1.6, colour=NIGHT, seam=False)]
            continue
        a, b = (c[0] - 9, y - 8.4 + 16.8 * (shut + side * 0.13)), (c[0] + 9, y - 8.4 + 16.8 * (shut - side * 0.13))
        for part in (ball(c, 9, 8.4, colour="#a0309a", seam=False), ball(c, 7.8, 7.2, colour="#e08ad8", seam=False), ball((c[0] + 1, c[1] + 2.6), 2.8, 3.6, colour=NIGHT, seam=False), ball((c[0] - 0.4, c[1] + 1.6), 0.9, 0.9, colour="#f4f1ea", seam=False)):
            out.append(clip(part, below(a, b)))
    return out


def _cap(x: float, y: float) -> list[Part]:
    """A brass bell of a cone, black with soot at its mouth, and the long arm it was held by, sprung
    from its side and swung back over it. (x, y) is the middle of its rim."""
    arm = [(x + 27, y - 20), (x + 48, y - 26), (x + 58, y - 52), (x + 46, y - 84), (x + 16, y - 102), (x - 18, y - 100)]
    cone = [(x - 40, y - 2), (x - 33, y - 16), (x - 27, y - 34), (x - 20, y - 54), (x - 11, y - 70), (x, y - 76), (x + 11, y - 70), (x + 20, y - 54), (x + 27, y - 34), (x + 33, y - 16), (x + 40, y - 2), (x, y + 8)]
    parts = [limb(arm, [6.4, 5.8, 5.4, 5.0, 4.8, 4.6], material="Stone"), ring((x - 32, y - 97), 14, 8, material="Spark"),
             limb([(x + 54, y - 66), (x + 48, y - 80), (x + 36, y - 92)], [6.8, 6.8, 6.6], material="Void", surface="wrap"),
             limb([(x + 22, y - 22), (x + 36, y - 22)], [7.0, 6.0], material="Stone")]
    parts.append(relit(mass(cone, rim=8, lean=1.0, wobble=0.05, material="Spark", seed=5, cracks=[[(x - 20, y - 36), (x - 13, y - 31), (x - 16, y - 24)]]), 0.42, 0.84))
    soot = [(x - 41, y + 2), (x - 32, y - 14), (x - 25, y - 22), (x - 19, y - 14), (x - 11, y - 27), (x - 3, y - 15), (x + 6, y - 24), (x + 12, y - 15), (x + 21, y - 29), (x + 32, y - 14), (x + 41, y + 2), (x, y + 8)]
    held = mass(cone, rim=1).test
    parts.append(clip(relit(mass(soot, rim=3, lean=0.8, material="Oil", seam=False), 0.4, 0.95), lambda px, py: held(px, py) is not None))
    parts += [limb([(x - 13, y - 63), (x, y - 59), (x + 13, y - 63)], [2.6, 3.0, 2.6], material="Stone"), ball((x, y - 80), 7.4, 7.0, material="Stone", glint=True)]
    # Wax, from every candle it has ever closed.
    for dx, top, long, r in ((-15, -52, 22, 4.0), (-6, -58, 13, 3.2), (-22, -38, 15, 3.0)):
        parts.append(limb([(x + dx + 2, y + top), (x + dx - 1, y + top + 10), (x + dx - 3, y + top + 10 + long * 0.6)], [r * 0.8, r * 0.8, r], material="Bone"))
    return parts


def _rim(x: float, y: float) -> list[Part]:
    front = clip(limb([(x - 41, y), (x - 34, y + 11), (x, y + 17), (x + 34, y + 11), (x + 41, y)], [4.2, 5.0, 5.4, 5.0, 4.2], material="Spark", surface="streak"), lambda px, py: True)
    drips = [limb([(x + dx, y + 13), (x + dx, y + 13 + long)], [3.4, r], material="Bone") for dx, long, r in ((-25, 12, 3.4), (-17, 7, 2.6), (22, 9, 3.0))]
    return [front] + drips


def night(pose: str = "still") -> list[Part]:
    x = 66.0
    if pose == "slam":
        # Lifted high, the whole night open under it.
        y = 100.0
        parts = _cap(x, y) + [limb([(x - 41, y), (x - 32, y - 9), (x, y - 14), (x + 32, y - 9), (x + 41, y)], [4, 4, 4, 4, 4], material="Spark")] + [mass([(x - 38, y), (x - 30, y - 8), (x, y - 12), (x + 30, y - 8), (x + 38, y), (x, y + 6)], rim=1, colour=NIGHT, seam=False)] + _smoke(x, y, 34, 4) + turned(_eyes(x, y + 12, False, 0.0), (x, y + 12), 0.0, (x, y + 14), 1.25)
        return sized(turned(parts, (x, y), -0.2, (x + 6, y + 6)), 0.72, (x, FLOOR))
    if pose == "open":
        # Sat over a candle, and cannot turn: the light leaks out all round.
        y = 133.0
        glow = [mass([(x - 50, y + 5), (x - 38, y + 19), (x, y + 25), (x + 38, y + 19), (x + 50, y + 5), (x, y - 12)], rim=1, colour="#ffa23c", seam=False), mass([(x - 46, y + 5), (x - 35, y + 17), (x, y + 22), (x + 35, y + 17), (x + 46, y + 5), (x, y - 12)], rim=1, colour="#fff3a6", seam=False)]
        return sized(glow + _cap(x, y) + _rim(x, y)[:1], 0.72, (x, FLOOR))
    y = 104.0
    parts = _cap(x, y) + _smoke(x, y, 44, 6) + turned(_eyes(x, y + 14, False, 0.22), (x, y + 14), 0.0, (x + 1, y + 17), 1.25)
    # The rim, high in front, pulled down to its eyes.
    parts.append(limb([(x - 41, y - 2), (x - 26, y + 2), (x, y + 3.5), (x + 26, y + 2), (x + 41, y - 2)], [4.6, 5.2, 5.4, 5.2, 4.6], material="Spark", surface="streak"))
    parts += [limb([(x + dx, y + 1), (x + dx, y + 1 + long)], [3.0, r], material="Bone") for dx, long, r in ((-31, 15, 3.4), (29, 10, 3.0), (-1, 7, 2.6))]
    return sized(parts, 0.72, (x, FLOOR))
