# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spade: a gravedigger's staff, two directions."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (170, 180)
FLOOR = 173.0
IRON = dict(material="Stone", surface="speckle")
WOOD = dict(material="Wood", surface="grain")


def _iron(points: list[Point], **kw: object) -> Part:
    return relit(mass(points, rim=5.0, lean=0.75, **IRON, **kw), 0.0, 0.62)


def _earth(points: list[Point], **kw: object) -> Part:
    return relit(mass(points, material="Oil", surface="pores", **kw), 0.3, 0.86)


def _blade(dazed: bool, awake: bool) -> list[Part]:
    """The blade about (0, 0), where its socket holds the shaft; its point up, a face in it, a tally on it."""
    blade = [(-31, -4), (-32, -26), (-29, -46), (-18, -64), (0, -77), (18, -64), (29, -46), (32, -26), (31, -4), (0, 0)]
    out = [
        _iron(blade, seed=5, cracks=[[(25, -48), (19, -43), (22, -36), (18, -32)]]),
        clip(mass(blade, rim=2, material="Bone", seam=False), lambda x, y, held=inside([(a * 0.92, b + (-34 - b) * 0.07) for a, b in blade]): y < -42 and not held(x, y)),
    ]
    for k in range(2):
        for i in range(4):
            out.append(rod((-11 + k * 13 + i * 2.5, -60), (-11.6 + k * 13 + i * 2.5, -53), 0.55, colour=OUTLINE, seam=False))
        out.append(rod((-13 + k * 13, -54), (-2 + k * 13, -59), 0.55, colour=OUTLINE, seam=False))
    # Its treads, rolled by boots: shoulders.
    out.append(relit(limb([(-41, 2), (-33, -4), (0, -2), (33, -4), (41, 3)], [3.4, 4.8, 4.4, 4.8, 3.4], **IRON), 0.12, 0.5))
    for side in (-1, 1):
        c = (side * 14.0, -29.0)
        lid = None if dazed else ((0.1, 0.24) if side < 0 else (0.24, 0.1)) if awake else ((0.40, 0.54) if side < 0 else (0.54, 0.40))
        out.append(relit(mass([(c[0] - 11, -25), (c[0], -22), (c[0] + 11, -25), (c[0] + 7, -15), (c[0], -13), (c[0] - 7, -15)], rim=2.5, lean=0.5, **IRON), 0.0, 0.75))
        out += eye(c, 10.0, 8.8, (0.35, 0.45), lid, lid_material="Stone", dazed=dazed)
        a, b = (side * 5, -41.5 + (3.5 if awake else 0)), (side * 25, -38.5 - (3.5 if awake else 0))
        out.append(limb([a, ((a[0] + b[0]) / 2, -43.5), b], [2.8, 3.4, 2.0], material="Oil", surface="pores"))
    # Mud it never washes off: a moustache, and a beard down over the socket.
    out.append(_earth([(-29, -10), (-20, -15), (-11, -11), (0, -16), (11, -11), (20, -15), (29, -10), (22, 3), (13, 7), (8, 19), (2, 14), (-3, 24), (-8, 13), (-14, 8), (-22, 3)], rim=4, lean=0.6, seed=3))
    out += [ball((-13, -3), 1.8, 1.5, material="Stone"), ball((10, -1), 2.1, 1.7, material="Stone"), limb([(4, 8), (10, 15), (7, 22)], [1.0, 0.5], material="Wood")]
    return out + tuft((22, -8), 8, 0.7, 3) + tuft((-23, -7), 7, -0.7, 3)


def _handle(line: list[Point]) -> list[Part]:
    """The long worn shaft, foot first: its T for a foot, a rag where the hand goes."""
    (x, y), _ = along(line, 0.0)
    out = [limb(line, [5.4, 5.8, 6.0, 6.2], seed=4, cracks=[[along(line, 0.62)[0], along(line, 0.7)[0]]], **WOOD)]
    out += [limb([(x - 15, y + 1), (x, y - 1), (x + 15, y + 1)], [4.8, 5.4, 4.8], seed=6, **WOOD), ball((x - 15, y + 1), 5.4, 5.0, material="Stone"), ball((x + 15, y + 1), 5.4, 5.0, material="Stone")]
    out.append(stretch(line, 0.42, 0.56, 7.4, material="Leaf", surface="wrap"))
    (gx, gy), _ = along(line, 0.54)
    out.append(poly([(gx - 3, gy - 2), (gx - 21, gy + 2), (gx - 16, gy + 6), (gx - 24, gy + 14), (gx - 4, gy + 6)], material="Leaf", bevel=1.0))
    out.append(band(line, 0.9, 6.6, 2.0, material="Stone"))
    return out


def _lantern(at: Point, swing: float = 0.0) -> list[Part]:
    """The light it digs by."""
    parts = [
        ring((0, 4), 3.4, 2.0, material="Stone"), poly([(-7, 13), (0, 7), (7, 13)], material="Stone", bevel=1.4),
        box(-6, 13, 6, 28, bevel=1.4, corner=1.0, material="Water"), box(-3, 16, 3, 26, colour="#c4f6f2", seam=False),
        rod((0, 13), (0, 28), 0.7, colour=OUTLINE, seam=False), box(-8, 27, 8, 31.5, bevel=1.2, corner=1.0, material="Stone"),
    ]
    return turned(parts, (0, 0), swing, at, 0.95)


# --- the Gravedigger: the blade held high ----------------------------------------------------------------

def gravedigger(pose: str = "still") -> list[Part]:
    line: list[Point] = [(74, 168), (84, 134), (76, 102), (84, 72)]
    turn, swing = 0.08, 0.0
    if pose == "throw":
        line, turn, swing = [(52, 168), (64, 138), (72, 112), (92, 88)], 0.62, -0.5
    elif pose == "open":
        line, turn, swing = [(70, 168), (62, 136), (76, 108), (76, 80)], -0.42, 0.3
    top = line[-1]
    head = turned(_blade(pose == "open", pose == "throw"), (0, 0), turn, top, 0.84)
    hook = (top[0] - 33 * math.cos(turn), top[1] - 33 * math.sin(turn) + 4) if pose != "open" else (top[0] + 32 * math.cos(turn), top[1] + 32 * math.sin(turn) + 4)
    return grown(_handle(line) + _lantern(hook, swing) + head, 0.92, line[0])


# --- the Stoop: bent over what it is digging --------------------------------------------------------------

def stoop(pose: str = "still") -> list[Part]:
    """The shaft has bent over like an old back, and the blade hangs from it, looking down at you."""
    line: list[Point] = [(58, 168), (52, 134), (48, 100), (54, 64), (76, 36), (100, 36)]
    at, turn = (100.0, 39.0), 2.86
    if pose == "throw":
        line, at, turn = [(66, 168), (60, 136), (50, 104), (46, 72), (60, 46), (84, 46)], (85.0, 48.0), 2.2
    elif pose == "open":
        line, at, turn = [(58, 168), (50, 140), (46, 112), (58, 82), (84, 70), (106, 84)], (106.0, 88.0), 3.1
    # The face stays the right way up for whoever it looks at.
    face = _hung(pose == "open", pose == "throw")
    return _handle(line) + turned(face, (0, 0), turn - 3.0, at, 0.84)


def _hung(dazed: bool, awake: bool) -> list[Part]:
    """The blade point down: a long face, the mud its beard."""
    blade = [(-31, 6), (-32, 24), (-29, 44), (-18, 62), (0, 76), (18, 62), (29, 44), (32, 24), (31, 6), (0, 2)]
    out = [_iron(blade, seed=5, cracks=[[(26, 34), (21, 39), (23, 45)]])]
    out.append(clip(mass(blade, rim=2, material="Bone", seam=False), lambda x, y, held=inside([(a * 0.92, b + (34 - b) * 0.06) for a, b in blade]): y > 22 and not held(x, y)))
    out.append(_earth([(-28, 43), (-20, 38), (-12, 43), (-5, 39), (3, 44), (11, 39), (19, 43), (27, 40), (20, 58), (13, 64), (8, 75), (3, 70), (-1, 83), (-6, 72), (-11, 73), (-15, 62), (-23, 57)], rim=4, lean=0.6, seed=3))
    out += [ball((-13, 51), 1.8, 1.5, material="Stone"), ball((11, 52), 2.1, 1.7, material="Stone")] + tuft((21, 43), 8, 0.7, 3) + tuft((-23, 45), 7, -0.7, 3)
    out.append(relit(mass([(-5, 4), (5, 4), (5.5, 24), (8, 35), (5, 41), (-2, 42), (-6, 37), (-5, 24)], rim=3.4, lean=0.9, **IRON), 0.0, 0.55))
    for side in (-1, 1):
        c = (side * 15.5, 24.0)
        lid = None if dazed else ((0.1, 0.24) if side < 0 else (0.24, 0.1)) if awake else ((0.14, 0.3) if side < 0 else (0.52, 0.44))
        out.append(relit(mass([(c[0] - 10, 28), (c[0], 31), (c[0] + 10, 28), (c[0] + 6, 38), (c[0], 40), (c[0] - 6, 38)], rim=2.5, lean=0.5, **IRON), 0.0, 0.75))
        out += eye(c, 9.4, 8.2, (0.3, 0.5), lid, lid_material="Stone", dazed=dazed)
        up = 3 if side < 0 and not awake else 0
        out.append(limb([(side * 6, 14 - up), (side * 15, 10 - up), (side * 26, 14 - up)], [2.8, 3.4, 2.0], material="Oil", surface="pores"))
    out.append(relit(limb([(-42, 0), (-33, 5), (0, 4), (33, 5), (42, 0)], [3.6, 4.8, 4.6, 4.8, 3.6], **IRON), 0.12, 0.5))
    out.append(relit(mass([(-9, -8), (9, -8), (11, 5), (-11, 5)], rim=3, smooth=False, **IRON), 0.0, 0.55))
    return out + [ball((0, -2), 1.8, 1.8, material="Spark", glint=True)]
