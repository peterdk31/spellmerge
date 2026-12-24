# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Spade, two directions."""
from __future__ import annotations
import math
from shapes import *  # noqa: F403

SIZE = (150, 140)
IRON = dict(material="Stone", surface="speckle")
EARTH = dict(material="Oil", surface="pores")


def _earth(points, **kw):
    return relit(mass(points, **EARTH, **kw), 0.3, 0.86)


def _iron(points, **kw):
    return relit(mass(points, rim=5.0, lean=0.75, **IRON, **kw), 0.0, 0.62)


def _flower(at: Point) -> list[Part]:
    """A flower off somebody's grave, the one bright thing on it."""
    petals = [ball((at[0] + math.cos(a) * 5.2, at[1] + math.sin(a) * 5.0), 4.3, 4.1, material="Fire") for a in (0.3, 1.56, 2.8, 4.1, 5.35)]
    return petals + [ball(at, 3.0, 2.9, material="Spark", glint=True)]


# --- the Undertaker: point down, the blade a long face, the treads a hat's brim ----------------------

def undertaker(pose: str = "still") -> list[Part]:
    x = 75.0
    dazed = pose == "open"
    blade = [(x - 32, 58), (x - 33, 74), (x - 30, 92), (x - 20, 112), (x - 6, 128), (x, 133), (x + 6, 128), (x + 20, 112), (x + 30, 92), (x + 33, 74), (x + 32, 58), (x, 54)]
    face = [
        _iron(blade, seed=5, cracks=[[(x + 27, 84), (x + 22, 89), (x + 24, 94)], [(x - 28, 66), (x - 25, 70)]]),
        # Its worn edge.
        clip(mass(blade, rim=2, material="Bone", seam=False), lambda px, py, held=inside([(a + (x - a) * 0.075, b + (84 - b) * 0.05) for a, b in blade]): py > 78 and not held(px, py)),
    ]
    # The ridge a spade is pressed with: a long nose.
    face.append(relit(mass([(x - 5, 56), (x + 5, 56), (x + 5.5, 78), (x + 8, 90), (x + 5, 97), (x - 1, 98), (x - 5, 94), (x - 5, 78)], rim=3.4, lean=0.9, **IRON), 0.0, 0.55))
    # Mud: a moustache and a beard that never comes off.
    beard = [(x - 27, 99), (x - 21, 95), (x - 14, 99), (x - 7, 96), (x, 101), (x + 7, 96), (x + 14, 99), (x + 21, 95), (x + 27, 99), (x + 21, 114), (x + 13, 119), (x + 9, 131), (x + 3, 127), (x, 137), (x - 5, 128), (x - 9, 130), (x - 14, 119), (x - 21, 114)]
    face.append(_earth(beard, rim=4.0, lean=0.6, seed=3))
    for px, py, r in ((x - 15, 108, 1.7), (x + 12, 107, 2.1), (x + 3, 118, 1.5)):
        face.append(ball((px, py), r, r * 0.8, material="Stone"))
    face += tuft((x + 21, 100), 9, 0.7, 3) + tuft((x - 23, 101), 7, -0.7, 3)
    face.append(limb([(x - 8, 118), (x - 15, 126), (x - 11, 133)], [1.0, 0.5], material="Wood"))
    for side in (-1, 1):
        c = (x + side * 16.5, 78.0)
        face.append(relit(mass([(c[0] - 11, 82), (c[0], 85), (c[0] + 11, 82), (c[0] + 7, 92), (c[0], 94), (c[0] - 7, 92)], rim=2.5, lean=0.5, **IRON), 0.0, 0.75))
        face += eye(c, 9.6, 8.0, (0.35, 0.3), None if dazed else ((0.05, 0.2) if side < 0 else (0.5, 0.42)), lid_material="Stone", dazed=dazed)
        # Brows of dried mud, worried down at the outside.
        a, b = (c[0] - side * 10, 64.0 if side < 0 else 71.0), (c[0] + side * 12, 62.0 if side < 0 else 67.0)
        face.append(limb([a, ((a[0] + b[0]) / 2, 61.0 if side < 0 else 67.5), b], [2.8, 3.6, 2.0], material="Oil", surface="pores"))
    # The hat: treads for a brim, the socket and what is left of its shaft for a crown.
    hat = [
        limb([(x - 13, 48), (x - 12, 34), (x - 7, 22), (x + 3, 11)], [14, 12.4, 11.0, 10.2], material="Wood", surface="grain", seed=8, cracks=[[(x - 14, 30), (x - 10, 24)]]),
        limb([(x - 1, 16), (x - 9, 4)], [3.4, 3.0], material="Wood", seed=2),
        limb([(x + 7, 19), (x + 16, 11)], [3.4, 3.0], material="Wood", seed=3),
        limb([(x - 11, 2.8), (x + 3, 3.6), (x + 17.4, 9.4)], [3.4, 3.6, 3.4], material="Wood", surface="grain", seed=4),
        relit(mass([(x - 30, 54), (x - 27.4, 36), (x - 14, 33), (x + 1, 38), (x + 7, 54)], rim=4, lean=0.9, smooth=False, **IRON), 0.0, 0.5),
        ball((x - 20, 40), 1.7, 1.7, material="Spark", glint=True), ball((x - 4, 42), 1.7, 1.7, material="Spark", glint=True),
        limb([(x - 29.6, 48), (x - 12, 50), (x + 6.4, 49)], [4.0, 4.4, 4.0], material="Leaf", surface="wrap"),
        poly([(x + 4, 46), (x + 21, 44), (x + 18, 49), (x + 24, 54), (x + 5, 52)], material="Leaf", bevel=1.0),
        *_flower((x + 7, 47)),
        relit(limb([(x - 44, 52), (x - 34, 57), (x, 58), (x + 34, 56), (x + 45, 49)], [3.6, 4.6, 4.8, 4.6, 3.6], **IRON), 0.12, 0.5),
    ]
    face[0] = tone(face[0], lambda px, py: py < 65, 1)
    if pose == "throw":
        return sized(turned(hat + face, (x, 60), -0.75, (62, 72)), 0.86, (75, 137))
    if dazed:
        hat = turned(hat, (x - 30, 56), 0.34, (x - 27, 60))
        body = turned(face + hat, (x, 60), 0.1, (x + 2, 74))
        return sized(clip_all(body, 130), 0.86, (75, 131))
    return sized(turned(face + hat, (x, 132), 0.09), 0.87, (75, 137))


def clip_all(parts: list[Part], floor: float) -> list[Part]:
    return [clip(p, lambda x, y: y < floor) for p in parts]


def heap(cx: float, floor: float, wide: float, high: float, seed: int = 1) -> list[Part]:
    """A heap of dug earth (its own picture; the game's grave and heap stay as they are)."""
    pts = [(cx - wide, floor), (cx - wide * 0.72, floor - high * 0.42), (cx - wide * 0.4, floor - high * 0.62), (cx - wide * 0.1, floor - high), (cx + wide * 0.3, floor - high * 0.8), (cx + wide * 0.62, floor - high * 0.5), (cx + wide * 0.9, floor - high * 0.2), (cx + wide, floor), (cx, floor + 1.5)]
    out = [_earth(pts, rim=high * 0.5, lean=0.9, seed=seed)]
    for a, b, r in ((-0.5, 0.25, 2.2), (0.42, 0.36, 2.6), (0.05, 0.3, 1.6), (0.68, 0.1, 1.5)):
        out.append(ball((cx + wide * a, floor - high * b), r, r * 0.8, material="Stone"))
    return out + tuft((cx - wide * 0.74, floor - high * 0.3), 8, -0.4, 3)


# --- the Walking Grave: point up, a headstone on a mound --------------------------------------------

def grave(pose: str = "still") -> list[Part]:
    x = 82.0
    dazed = pose == "open"
    blade = [(x - 33, 84), (x - 33, 58), (x - 30, 38), (x - 18, 18), (x - 2, 7), (x + 15, 17), (x + 28, 37), (x + 32, 58), (x + 33, 84), (x, 88)]
    head = [
        limb([(x, 80), (x + 1, 104)], [9, 8], material="Stone", surface="rivets"),
        _iron(blade, seed=5, cracks=[[(x + 25, 34), (x + 19, 40), (x + 22, 46), (x + 18, 50)]]),
        clip(mass(blade, rim=2, material="Bone", seam=False), lambda px, py, held=inside([(a + (x - a) * 0.085, b + (60 - b) * 0.07) for a, b in blade]): py < 40 and not held(px, py)),
    ]
    # What it keeps count of: five strokes a grave-dozen.
    for k in range(3):
        for i in range(4):
            sx = x - 17 + k * 14 + i * 2.6
            head.append(rod((sx, 25), (sx - 0.6, 33), 0.55, colour=OUTLINE, seam=False))
        if k < 2:
            head.append(rod((x - 19 + k * 14, 32), (x - 7 + k * 14, 26), 0.55, colour=OUTLINE, seam=False))
    # Shoulders: its treads, rolled by boots.
    head.append(relit(limb([(x - 42, 90), (x - 34, 84), (x, 86), (x + 34, 84), (x + 42, 91)], [3.6, 5.0, 4.6, 5.0, 3.6], **IRON), 0.12, 0.5))
    for side in (-1, 1):
        c = (x + side * 14.5, 55.0)
        head.append(relit(mass([(c[0] - 11, 59), (c[0], 62), (c[0] + 11, 59), (c[0] + 7, 69), (c[0], 71), (c[0] - 7, 69)], rim=2.5, lean=0.5, **IRON), 0.0, 0.75))
        head += eye(c, 10.0, 8.6, (-0.3, 0.6), None if dazed else ((0.44, 0.58) if side < 0 else (0.58, 0.44)), lid_material="Stone", dazed=dazed)
        a, b = (c[0] - side * 9, 42.0), (c[0] + side * 12, 46.0)
        head.append(limb([a, ((a[0] + b[0]) / 2, 40.6), b], [2.8, 3.4, 2.0], material="Oil", surface="pores"))
    drip = [(x - 31, 76), (x - 22, 71), (x - 12, 75), (x, 70), (x + 12, 75), (x + 22, 71), (x + 31, 76), (x + 32, 88), (x - 32, 88)]
    head.append(_earth(drip, rim=4, lean=0.6, seed=3))
    handle = [
        limb([(48, 122), (30, 112), (18, 94), (17, 74)], [5.0, 4.6, 4.2, 4.0], material="Wood", surface="grain", seed=4),
        limb([(17, 76), (8, 68), (7, 58)], [3.4, 3.0], material="Wood"), limb([(17, 76), (26, 69), (28, 60)], [3.4, 3.0], material="Wood"),
        limb([(5, 56), (17, 53.4), (30, 57)], [3.4, 3.8, 3.4], material="Wood", surface="grain"),
        limb([(12.4, 90), (24, 86)], [4.2, 4.2], material="Leaf", surface="wrap"),
        poly([(13, 86), (2, 92), (6, 95), (1, 102), (14, 95)], material="Leaf", bevel=1.0),
    ]
    mound = [_earth([(18, 136), (22, 124), (34, 112), (44, 100), (54, 90), (68, 92), (82, 95), (98, 92), (112, 92), (122, 104), (134, 116), (144, 128), (146, 136), (82, 138)], rim=9, lean=0.95, seed=9)]
    for px, py, r in ((52, 112, 3.4), (96, 104, 2.6), (118, 118, 4.0), (76, 122, 2.4), (38, 128, 2.6), (104, 128, 3.0)):
        mound.append(ball((px, py), r, r * 0.8, material="Stone", surface="speckle"))
    # A bone, a root, a peg with its string: other people's plots.
    mound += [limb([(62, 108), (72, 113)], [1.5, 1.5], material="Bone"), ball((61, 107), 2.1, 1.7, material="Bone"), ball((73, 113.6), 2.1, 1.7, material="Bone"),
              limb([(126, 122), (134, 112), (131, 104), (137, 99)], [1.5, 0.6], material="Wood"), limb([(30, 120), (24, 116), (25, 109)], [1.3, 0.6], material="Wood")]
    mound += tuft((48, 100), 10, -0.4, 4) + tuft((112, 97), 11, 0.4, 4) + tuft((90, 134), 7, 0.0, 3) + tuft((140, 126), 8, 0.5, 3)
    if dazed:
        # The mound has slid off: a thin crooked shaft, and the big head hanging from it.
        neck = [limb([(60, 134), (66, 112), (60, 96), (70, 82)], [4.4, 4.2, 4.2, 4.6], material="Wood", surface="grain", seed=4), limb([(56, 112), (72, 110)], [3.8, 3.8], material="Leaf", surface="wrap")]
        return sized(neck + turned(head, (x, 90), 0.62, (70, 84)) + heap(74, 137, 60, 17, 4), 0.84, (75, 137))
    if pose == "throw":
        return sized(handle + turned(head, (x, 96), -0.38, (76, 98)) + mound, 0.84, (75, 137))
    return sized(handle + turned(head, (x, 100), -0.1) + mound, 0.84, (75, 137))
