# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Crutch and the Cane, the same two with the same parts, only heavier: thicker limbs, a bend, a bigger head."""
from __future__ import annotations
from shapes import *  # noqa: F403

SIZE = (130, 144)
FLOOR = 124.0


def crutch(pose: str = "still") -> list[Part]:
    x = 66.0
    wood = dict(material="Wood", surface="grain")
    parts = [
        # The two posts, bowed out like shoulders, and one thick leg that leans.
        limb([(x - 27, 44), (x - 28, 62), (x - 18, 80), (x - 4, 92)], [7.4, 7.6, 7.2, 7.0], seed=3, **wood),
        limb([(x + 27, 44), (x + 27, 62), (x + 17, 80), (x + 2, 92)], [7.4, 7.6, 7.2, 7.0], seed=8, **wood),
        limb([(x - 1, 88), (x + 1, 104), (x - 3, 118)], [9.0, 8.4, 8.0], seed=5, **wood),
        limb([(x - 30, 69), (x + 30, 67)], [5.6, 5.6], seed=2, **wood),
        limb([(x - 17, 68.6), (x + 15, 67.6)], [7.6, 7.6], material="Bone", surface="wrap"),
        limb([(x + 11, 70), (x + 19, 79), (x + 16, 92)], [3.6, 4.4, 3.0], material="Bone"),
        relit(mass([(x - 15, 86), (x + 13, 85), (x + 11, 101), (x - 11, 101)], rim=3, smooth=False, material="Stone"), 0.0, 0.6),
        ball((x - 7, 93), 1.8, 1.8, material="Bone", glint=True), ball((x + 5, 93), 1.8, 1.8, material="Bone", glint=True),
        limb([(x - 10, 119), (x + 5, 119)], [6.0, 6.0], material="Oil"),
        # The pad: one big sagging cushion.
        relit(mass([(x - 45, 34), (x - 42, 17), (x - 24, 8), (x, 11), (x + 24, 7), (x + 43, 16), (x + 47, 33), (x + 38, 48), (x + 16, 47), (x, 51), (x - 18, 47), (x - 38, 49)], rim=8, lean=0.95, material="Fire"), 0.36, 0.84),
        relit(poly([(x + 28, 20), (x + 44, 24), (x + 41, 42), (x + 27, 39)], material="Leaf", bevel=1.5), 0.3, 0.8),
    ]
    for a, b in (((26, 24), (31, 25)), ((25, 30), (30, 31)), ((24, 36), (29, 37))):
        parts.append(rod((x + a[0], a[1]), (x + b[0], b[1]), 0.8, colour="#f4f1ea", seam=False))
    for side in (-1, 1):
        parts += eye((x - 4 + side * 14.5, 34), 12.0, 10.6, (0.25, 0.2), (0.12, 0.38) if side < 0 else (0.38, 0.12), lid_material="Fire")
        parts.append(relit(limb([(x - 4 + side * 2, 25), (x - 4 + side * 14, 17), (x - 4 + side * 29, 14.6)], [4.6, 5.4, 3.0], material="Bone", surface="twist"), 0.3, 0.7))
    # Its stuffing, all down one side: a beard it would not admit to.
    for px, py, r in ((-46, 38, 8.4), (-41, 49, 7.6), (-49, 53, 6.4), (-44, 62, 5.2), (-49, 69, 3.6)):
        parts.append(ball((x + px, py), r, r * 0.92, material="Bone"))
    return turned(parts, (x, FLOOR), 0.05, (x, FLOOR + 14))


def cane(pose: str = "still") -> list[Part]:
    x = 58.0
    parts = [
        # An old back, bent, thick where it carries the head.
        limb([(x - 6, 58), (x - 13, 76), (x - 6, 94), (x + 2, 112)], [7.4, 7.0, 6.0, 5.0], material="Oil", surface="grain", seed=4),
        limb([(x + 1, 112), (x + 2.6, 121)], [3.0, 1.0], material="Bone"), limb([(x - 1, 106), (x + 1.6, 113)], [7.4, 7.0], material="Spark"),
        limb([(x - 13, 76), (x - 9, 91)], [8.4, 8.0], material="Bone", surface="wrap"),
        poly([(x - 4, 56), (x + 10, 60), (x + 16, 78), (x + 8, 75), (x + 4, 82), (x - 2, 66)], material="Bone", bevel=1.6),
        limb([(x - 14, 57), (x + 3, 58)], [5.6, 5.6], material="Spark"),
        # The crook as a nightcap, twice as heavy, its bob swinging low.
        relit(limb([(x - 12, 40), (x - 16, 22), (x - 2, 7), (x + 20, 7), (x + 34, 20), (x + 36, 36)], [14.0, 13.6, 12.0, 10.0, 8.0, 6.0], material="Bone", surface="twist"), 0.36, 0.72),
        relit(ball((x - 5, 41), 20.0, 17.0, material="Bone"), 0.34, 0.74),
        ball((x + 36, 45), 9.6, 9.2, material="Spark", glint=True),
    ]
    parts += eye((x - 15, 42), 7.4, 7.8, (0.4, 0.1), (0.14, 0.4), lid_material="Bone")
    parts += [ring((x + 4, 42), 12.4, 9.4, material="Spark")] + eye((x + 4, 42), 8.8, 8.8, (0.3, 0.1), (0.34, 0.1), lid_material="Bone")
    parts += [limb([(x - 5, 31), (x - 15, 27), (x - 25, 28)], [3.4, 3.8, 1.8], material="Oil"), limb([(x - 3, 30), (x + 8, 23), (x + 18, 22)], [3.4, 3.8, 1.8], material="Oil")]
    return turned(parts, (x, FLOOR), 0.04, (x, FLOOR + 14))
