# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The test of question 1: a wizard, face hidden by the hat, walking with each design in one hand."""
from __future__ import annotations
import importlib
from collections.abc import Callable
from shapes import *  # noqa: F403

SIZE = (290, 232)
FLOOR = 222.0
DESIGNS = ("bound.braid", "spade.stoop", "rod.bend", "favourite.king", "rake.crown", "shears.leaf", "snuffer.hood", "rake.comb", "shears.horns", "snuffer.lantern")
# The place for the hand, in its own coordinates, of a design that is not a `Staff` with a grip yet.
HELD: dict[str, Point] = {"rake.crown": (78, 131), "shears.leaf": (83, 146), "snuffer.hood": (69, 123)}
ROBE = dict(material="Void")


def _body(x: float, y: float) -> list[Part]:
    """The robe, the beard and the hat; the free arm hangs."""
    robe = [(x - 17, y - 100), (x + 15, y - 100), (x + 24, y - 60), (x + 38, y - 4), (x + 20, y), (x, y - 3), (x - 24, y), (x - 42, y - 5), (x - 26, y - 58)]
    out = [ball((x + 17, y - 1), 11, 5, material="Oil"), ball((x - 15, y), 11, 5, material="Oil")]
    out.append(relit(limb([(x - 14, y - 92), (x - 32, y - 70), (x - 34, y - 46)], [8, 9, 11], **ROBE), 0.4, 0.8))
    out.append(ball((x - 35, y - 37), 6, 6.6, material="Skin"))
    out.append(relit(mass(robe, rim=9, lean=0.9, cracks=[[(x + 4, y - 50), (x + 10, y - 8)], [(x - 10, y - 46), (x - 18, y - 8)]], **ROBE), 0.4, 0.82))
    out.append(limb([(x - 24, y - 58), (x, y - 54), (x + 22, y - 59)], [2.6, 3, 2.6], material="Oil"))
    out.append(relit(mass([(x - 14, y - 110), (x + 18, y - 110), (x + 19, y - 92), (x + 10, y - 70), (x + 5, y - 58), (x - 2, y - 72), (x - 13, y - 92)], rim=5, lean=0.8, material="Bone"), 0.35, 0.8))
    out.append(ball((x + 9, y - 109), 5.6, 5, material="Skin"))
    out.append(relit(mass([(x - 20, y - 117), (x - 9, y - 142), (x - 16, y - 160), (x - 33, y - 166), (x - 12, y - 171), (x + 8, y - 155), (x + 20, y - 117)], rim=7, lean=0.9, **ROBE), 0.4, 0.82))
    out += [limb([(x - 19, y - 122), (x, y - 119), (x + 19, y - 122)], [3, 3.2, 3], material="Oil"), relit(limb([(x - 39, y - 113), (x, y - 116), (x + 40, y - 110)], [3, 5.6, 3], **ROBE), 0.36, 0.72)]
    return out


def holding(design: str) -> list[Part]:
    module, _, function = design.partition(".")
    made = importlib.import_module(module)
    staff = getattr(made, function)()
    if isinstance(staff, Staff):
        (gx, gy), staff = staff.points["grip"], staff.parts()
    else:
        gx, gy = HELD[design]
    hand = (160.0, FLOOR - (made.FLOOR - gy))
    staff = turned(staff, (0, 0), 0.0, (hand[0] - gx, FLOOR - made.FLOOR))
    x, y = 70.0, FLOOR
    arm = [(x + 14, y - 92), ((x + hand[0]) / 2 + 4, max(y - 78, hand[1] + 8)), (hand[0] - 9, hand[1] + 1)]
    sleeve = [relit(limb(arm, [8, 9.6, 11], **ROBE), 0.4, 0.8)]
    fingers = [limb([(hand[0] - 8, hand[1] - 5 + k * 3.7), (hand[0] + 7, hand[1] - 6 + k * 3.7)], [2.6, 2.4], material="Skin") for k in range(4)]
    return _body(x, y) + staff + [ball((hand[0] - 9, hand[1]), 7, 8, material="Skin")] + sleeve + fingers


def _pose(design: str) -> Callable[..., list[Part]]:
    return lambda pose="still": holding(design)


for _design in DESIGNS:
    globals()[_design.replace(".", "_")] = _pose(_design)
