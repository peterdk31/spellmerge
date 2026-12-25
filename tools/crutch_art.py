# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Crutch and the Cane (content/bosses/crutch/; docs/milestones/boss-duo.md): their bodies in loose
parts, each lying across as the other holds it, their eyes and brows and the portrait of the two, drawn at
2x detail by tools/sprite_rules.py.

    python3 tools/crutch_art.py            writes every file
    python3 tools/crutch_art.py --check    says which differ from what the rules draw (exit 1)
    python3 tools/crutch_art.py --places   says each part's `position` and `offset` in its scene

A body is described as an enemy in loose parts is (tools/enemy_parts/__init__.py): world units on a cell
whose middle, (16, 16), is the body's `Sprite` and (16, 30) its foot; both stand far taller than the cell.
Their surfaces are the finish's (tools/boss_designs/finish.py) and those in `_SURFACES`: flat shades,
given once a body stands or lies as it is drawn (`_lit`), so its light is always from the top-left.
"""

from __future__ import annotations

import argparse
import functools
import math
import sys
from collections.abc import Callable
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import enemy_parts  # noqa: E402
import sprite_rules as sr  # noqa: E402
from finish import dressed  # noqa: E402
from shapes import limb, relit  # noqa: E402
from enemy_parts import LoosePart  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Part, Point, ball, box, moved, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

FOLDER = Path(__file__).resolve().parent.parent / "content/bosses/crutch"
# How far past the cell they reach (world units), and their foot.
ROOM = 72
FOOT = (16.0, 30.0)

_WOOD = dict(material="Wood", surface="timber")
_DARK = dict(material="Oil", surface="timber")
_LEATHER = dict(material="Fire", surface="calm")
_BANDAGE = dict(material="Bone", surface="linen")
_STUFFING = dict(material="Bone", surface="linen")
_IVORY = dict(material="Bone", surface="ivory")
_BRASS = dict(material="Spark", surface="calm")
_IRON = dict(material="Stone", surface="calm", bevel=0.9)

# The surfaces of their own: below the first number a part is in its shadow shade, above the second in its light.
_SURFACES: dict[str, tuple[float, float]] = {"linen": (0.2, 2.0), "ivory": (0.24, 0.8), "timber": (0.2, 0.84)}


def _lit(parts: list[Part]) -> list[Part]:
    """`parts`, as they stand in the picture, with their surfaces' shades."""
    return [replace(relit(replace(part), *_SURFACES[part.surface]), surface="") if part.surface in _SURFACES else dressed(part) for part in parts]


def _grain(material: str, *lines: tuple[Point, Point]) -> list[Part]:
    """Long lines of grain, each laid by hand: a rod's own would break into dots where it stands aslant."""
    return [rod(a, b, 0.36, colour=PALETTE[material][0], seam=False) for a, b in lines]


def _cut(name: str, parts: dict[str, LoosePart]) -> enemy_parts.Cut:
    """The loose part `name`, its surfaces given their shades."""
    return enemy_parts.cut(name, {key: replace(part, shapes=_lit(part.shapes)) for key, part in parts.items()})


def _arc(c: Point, r: float, start: float, end: float, n: int) -> list[Point]:
    return [(c[0] + r * math.cos(math.radians(start + (end - start) * i / n)), c[1] + r * math.sin(math.radians(start + (end - start) * i / n))) for i in range(n + 1)]


def _rimmed(sheet: Canvas, colour: str) -> Canvas:
    """`sheet` with a rim of light down its right side, just inside the dark outline: it stands off a dark floor."""
    lit = [row[:] for row in sheet.pixels]
    for y, row in enumerate(sheet.pixels):
        for x in range(2, len(row)):
            if row[x] is None and row[x - 1] == OUTLINE and row[x - 2] not in (None, OUTLINE):
                lit[y][x - 2] = colour
    sheet.pixels = lit
    return sheet


# Each one's rim: the colour of its spells.
_WARM = PALETTE["Fire"][2]
_COLD = PALETTE["Ice"][2]


# --- the Crutch ---------------------------------------------------------------------------------

# The middle of its face, on its pad.
PAD = (16.0, -49.0)


def _frame() -> list[Part]:
    """Two uprights out of one leg, a grip between them wound in bandage, an iron collar, a rubber foot."""
    return [
        rod((16.0, -4.0), (16.0, 26.0), 4.1, 3.6, **_WOOD),
        *_grain("Wood", ((15.25, 3.0), (15.25, 17.0)), ((17.25, 9.0), (17.25, 22.0))),
        rod((3.4, -42.0), (14.4, 0.0), 3.5, 3.4, **_WOOD),
        *_grain("Wood", ((4.4, -36.0), (7.6, -23.8)), ((10.2, -16.0), (12.8, -6.0))),
        rod((28.6, -42.0), (17.6, 0.0), 3.5, 3.4, **_WOOD),
        *_grain("Wood", ((28.6, -39.0), (24.8, -24.6)), ((22.0, -16.0), (19.6, -7.0))),
        rod((7.0, -20.0), (25.0, -20.0), 2.7, **_WOOD),
        *[rod((11.0 + i * 2.7, -22.6), (11.6 + i * 2.7, -17.4), 1.6, seed=i, **_BANDAGE) for i in range(5)],
        box(10.8, -4.6, 21.2, 2.0, corner=1.0, **_IRON),
        ball((16.0, -1.4), 1.1, 1.1, colour=PALETTE["Stone"][0], seam=False),
        box(11.2, 23.4, 20.8, 30.0, corner=1.8, bevel=1.0, material="Oil", surface="calm"),
        rod((11.8, 26.6), (20.2, 26.6), 0.5, colour=PALETTE["Oil"][0], seam=False),
    ]


def _pad() -> list[Part]:
    """Its red pad: worn, split at one end with the stuffing coming out, a green patch sewn on."""
    x, y = PAD
    return [
        # What comes out of the split.
        ball((x - 23.4, y + 2.6), 3.0, 2.8, **_STUFFING),
        ball((x - 21.0, y + 6.4), 4.4, 3.8, **_STUFFING),
        ball((x - 17.6, y + 9.0), 3.2, 2.6, **_STUFFING),
        poly(
            [(x - 21.0, y - 5.0), (x - 17.0, y - 9.4), (x - 6.0, y - 10.4), (x + 7.0, y - 10.2), (x + 18.0, y - 9.0), (x + 22.4, y - 4.4), (x + 22.6, y + 3.6), (x + 19.0, y + 8.6), (x + 6.0, y + 9.6), (x - 9.0, y + 9.6), (x - 13.4, y + 8.6), (x - 15.6, y + 4.6), (x - 18.6, y + 4.0), (x - 19.4, y + 0.6), (x - 22.4, y - 0.4)],
            bevel=2.4, **_LEATHER,
        ),
        # Where the arm lay on it: rubbed bright.
        poly([(x - 10.0, y - 9.2), (x - 5.0, y - 9.7), (x + 6.0, y - 9.5), (x + 11.0, y - 8.9), (x + 5.0, y - 8.3), (x - 5.0, y - 8.4)], colour=PALETTE["Fire"][2], seam=False),
        # The leather pulled into two folds where it is torn.
        rod((x - 18.0, y + 0.6), (x - 14.4, y - 1.8), 0.45, colour=PALETTE["Fire"][0], seam=False),
        rod((x - 15.4, y + 4.4), (x - 12.2, y + 3.4), 0.45, colour=PALETTE["Fire"][0], seam=False),
        # The patch, with its stitches.
        box(x + 14.0, y - 3.4, x + 21.6, y + 5.0, corner=0.8, bevel=0.6, material="Leaf", surface="calm"),
        *[rod((x + 13.0, y - 1.6 + i * 2.6), (x + 15.4, y - 1.6 + i * 2.6), 0.4, colour=PALETTE["Bone"][1], seam=False) for i in range(3)],
        *[rod((x + 15.6 + i * 2.6, y + 4.0), (x + 15.6 + i * 2.6, y + 6.2), 0.4, colour=PALETTE["Bone"][1], seam=False) for i in range(3)],
    ]


def _tuft() -> list[Part]:
    """A tuft of its stuffing hanging out of the split."""
    x, y = PAD
    return [
        ball((x - 19.6, y + 10.4), 2.6, 3.4, **_STUFFING),
        ball((x - 21.2, y + 13.8), 1.9, 2.3, **_STUFFING),
        ball((x - 19.4, y + 16.4), 1.2, 1.5, **_STUFFING),
    ]


def _tail(at: Point, side: float) -> list[Part]:
    """The loose ends of the bandage both of them wear, hanging from `at`."""
    x, y = at
    return [
        poly([(x - 1.4, y), (x + 1.4, y), (x + side * 2.4 + 1.6, y + 8.0), (x + side * 1.6 + 1.4, y + 13.0), (x + side * 1.6, y + 11.4), (x + side * 1.6 - 1.6, y + 12.6), (x + side * 1.6 - 1.2, y + 7.6)], bevel=0.6, **_BANDAGE),
        poly([(x - 1.2, y), (x + 1.2, y), (x - side * 1.6 + 1.0, y + 5.4), (x - side * 2.4 + 0.8, y + 8.0), (x - side * 2.6 - 1.0, y + 7.0), (x - side * 1.6 - 1.4, y + 4.6)], bevel=0.6, **_BANDAGE),
    ]


CRUTCH = {
    "frame": LoosePart(_frame(), FOOT, room=ROOM),
    "tail": LoosePart(_tail((23.6, -18.0), 1.0), (23.5, -18.0), "frame", room=ROOM),
    "pad": LoosePart(_pad(), (16.0, -40.0), "frame", room=ROOM),
    "tuft": LoosePart(_tuft(), (-3.5, -41.0), "pad", room=ROOM),
}

# --- the Cane -----------------------------------------------------------------------------------

HEAD = (16.0, -27.0)


def _shaft() -> list[Part]:
    """Thin dark wood, a brass collar, the same bandage, and an ice spike in a brass foot."""
    return [
        rod((16.0, -20.0), (16.0, 22.0), 2.9, 2.5, **_DARK),
        *_grain("Oil", ((16.25, -13.0), (16.25, -2.0)), ((15.75, 11.0), (15.75, 17.0))),
        poly([(14.4, 24.0), (17.6, 24.0), (16.0, 30.6)], bevel=0.6, **_IVORY),
        box(13.2, 18.6, 18.8, 24.8, corner=0.9, bevel=0.9, **_BRASS),
        *[rod((13.6, 0.4 + i * 2.6), (18.4, 1.4 + i * 2.6), 1.6, seed=i, **_BANDAGE) for i in range(4)],
    ]


def _crook() -> list[Part]:
    """Its white crook: a smooth knob its face is on, curling up and over to a brass cap, chipped."""
    x, y = HEAD
    curl = _arc((x + 9.0, y - 13.0), 9.4, 172.0, 380.0, 11)
    return [
        limb([(x - 0.6, y - 4.0), *curl], [5.4, *(4.2 - 0.1 * i for i in range(12))], smooth=False, **_IVORY),
        ball((x, y), 10.0, 8.4, cracks=[[(x + 6.6, y - 6.0), (x + 5.0, y - 3.6), (x + 7.4, y - 1.6)]], **_IVORY),
        ball((curl[-1][0], curl[-1][1] + 1.6), 4.6, 3.6, **_BRASS),
        box(x - 4.2, y + 6.8, x + 4.2, y + 11.0, corner=0.9, bevel=0.9, **_BRASS),
    ]


CANE = {
    "shaft": LoosePart(_shaft(), FOOT, room=ROOM),
    "tail": LoosePart(_tail((14.6, 8.6), -1.0), (14.5, 8.5), "shaft", room=ROOM),
    "crook": LoosePart(_crook(), (16.0, -17.0), "shaft", room=ROOM),
}

# --- their faces --------------------------------------------------------------------------------


class Look:
    """A face: its frame (world units), its eyes' middles and half sizes (the left, the right), the colour
    of its lids, how far they rest down, whether it wears a glass before its right eye, and its brows."""

    def __init__(self, size: tuple[int, int], at: tuple[Point, Point], eyes: tuple[Point, Point], lid: str, rests: float, glass: bool, brow: Callable[[Point, Point], list[Part]], brows: tuple[tuple[float, float], ...]) -> None:
        self.size, self.at, self.eyes, self.lid, self.rests, self.glass, self.brow, self.brows = size, at, eyes, lid, rests, glass, brow, brows


def _tufts(outer: Point, inner: Point) -> list[Part]:
    """A brow of its own stuffing: bushy, white."""
    parts = []
    for i in range(5):
        t = i / 4.0
        big = 1.5 + 0.8 * math.sin(math.pi * (0.25 + 0.6 * t))
        parts.append(ball((outer[0] + (inner[0] - outer[0]) * t, outer[1] + (inner[1] - outer[1]) * t - 0.5 * (i % 2)), big + 0.5, big, seam=i == 0, **_STUFFING))
    return parts


def _line(outer: Point, inner: Point) -> list[Part]:
    """A brow like a stroke of a pen."""
    return [rod(outer, inner, 0.7, 1.4, material="Oil", surface="calm")]


# How high a brow's outer and inner end are, a mood each (Face.Mood): neutral, raised, angry, furious, worried.
OLD = Look((34, 20), ((9.4, 12.0), (24.6, 12.0)), ((6.2, 5.8), (6.2, 5.8)), PALETTE["Fire"][0], 2.6, False, _tufts, ((4.4, 4.8), (3.0, 2.8), (3.6, 7.0), (2.8, 8.4), (7.0, 3.2)))
FINE = Look((24, 16), ((7.4, 9.6), (17.0, 9.6)), ((3.8, 4.0), (4.2, 4.2)), PALETTE["Bone"][0], 1.5, True, _line, ((3.6, 3.8), (2.2, 1.6), (2.6, 5.2), (2.0, 6.2), (5.0, 2.4)))
CALM, ANGRY, DAZED, SHUT = range(4)


def _in_oval(parts: list[Part], c: Point, r: Point) -> list[Part]:
    """`parts` where the oval at `c` is."""

    def cut(part: Part) -> Part:
        test = part.test
        part.test = lambda x, y: test(x, y) if ((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 <= 1.0 else None
        return part

    return [cut(part) for part in parts]


def _eye(face: Look, side: int, look: tuple[int, int], mood: int) -> list[Part]:
    """One eye (`side` 0: the left), looking `look`."""
    (cx, cy), (wide, high) = face.at[side], face.eyes[side]
    inward = 1.0 if side == 0 else -1.0
    parts: list[Part] = [ball((cx, cy), wide, high, colour=PALETTE["Bone"][1]), ball((cx - 0.4, cy + 0.5), wide - 0.6, high - 0.7, colour=PALETTE["Bone"][2], seam=False)]
    if mood == SHUT:
        parts += [ball((cx, cy), wide, high, colour=face.lid, seam=False), rod((cx - wide + 1.0, cy + high * 0.35), (cx + wide - 1.0, cy + high * 0.35), 0.6, colour=OUTLINE, seam=False)]
    elif mood == DAZED:
        small = min(wide, high) * 0.5
        parts += [rod((cx - small, cy - small), (cx + small, cy + small), 0.7, colour=OUTLINE, seam=False), rod((cx - small, cy + small), (cx + small, cy - small), 0.7, colour=OUTLINE, seam=False)]
    else:
        size = min(wide, high) * 0.42
        px, py = cx + look[0] * (wide - size - 0.9) + inward * 0.4, cy + 0.7 + look[1] * (high - size - 1.3)
        parts += [ball((px, py), size, size * 1.1, colour=OUTLINE, seam=False), box(px - size * 0.7, py - size * 0.8, px - size * 0.7 + 1.0, py - size * 0.8 + 1.0, colour=PALETTE["Bone"][2], seam=False)]
        slant = high * 0.12 if mood == CALM else high * 0.42
        outer, inner = cy - high + face.rests - slant * 0.6, cy - high + face.rests + slant
        left, right = (outer, inner) if side == 0 else (inner, outer)
        parts += [poly([(cx - 9.0, -2.0), (cx + 9.0, -2.0), (cx + 9.0, right), (cx - 9.0, left)], colour=face.lid, seam=False), rod((cx - 9.0, left), (cx + 9.0, right), 0.5, colour=OUTLINE, seam=False)]
    out = _in_oval(parts, (cx, cy), (wide, high))
    if face.glass and side == 1:
        out.append(ring((cx, cy), wide + 1.4, wide + 0.1, **_BRASS))
    return out


def _eyes(face: Look, look: tuple[int, int], mood: int) -> list[Part]:
    return _eye(face, 0, look, mood) + _eye(face, 1, look, mood)


def _brows(face: Look, mood: int) -> list[Part]:
    outer, inner = face.brows[mood]
    (left, _), (right, _) = face.at
    wide = face.eyes[0][0]
    return face.brow((left - wide + 0.6, outer), (left + wide - 0.8, inner)) + face.brow((right + wide - 0.6, outer), (right - wide + 0.8, inner))


def _sheet(face: Look, columns: int, rows: int, drawn: Callable[[int, int], list[Part]]) -> Canvas:
    width, height = face.size[0] * sr.DETAIL, face.size[1] * sr.DETAIL
    sheet = Canvas(width * columns, height * rows)
    for row in range(rows):
        for column in range(columns):
            sheet.blit(sr.draw(_lit(drawn(column, row)), *face.size), column * width, row * height)
    return sheet


def eyes(face: Look) -> Canvas:
    """The eyes (a FaceArt sheet): ten columns (nine looks, then the blink), a row for calm, angry, dazed."""
    return _sheet(face, 10, 3, lambda column, row: _eyes(face, (column % 3 - 1, column // 3 - 1), SHUT if column == 9 else row))


def brows(face: Look) -> Canvas:
    return _sheet(face, 5, 1, lambda column, _row: _brows(face, column))


def _asleep(parts: dict[str, LoosePart], name: str, face: Look, middle: Point) -> Canvas:
    """The part its face is on with its eyes shut, as it goes when its body dies (`BodyPart.last_texture`)."""
    part = parts[name]
    return _cut(name, {**parts, name: LoosePart(part.shapes + _worn(face, middle, SHUT, 0), part.pivot, part.under, part.room)}).picture


# --- one holding the other ----------------------------------------------------------------------


def _worn(face: Look, middle: Point, mood: int, brow: int) -> list[Part]:
    """The face over the body part whose face's middle is `middle`."""
    return [moved(part, middle[0] - face.size[0] / 2.0, middle[1] - face.size[1] / 2.0 - 1.0) for part in _eyes(face, (0, 0), mood) + _brows(face, brow)]


def _whole(parts: dict[str, LoosePart], names: list[str]) -> list[Part]:
    return [shape for name in names for shape in parts[name].shapes]


# A held one's frames (`PhasedPart`): its eyes shut as it is picked up, half open, then awake and furious.
WAKES = ((SHUT, 0), (CALM, 1), (ANGRY, 3))


def _across(shapes: list[Part], face: Look, middle: Point, size: float, long: int, height: int) -> Canvas:
    """`shapes`, a body, lying with its top to the right and its foot at the left, a frame for each of WAKES."""
    sheet = Canvas(long * sr.DETAIL * len(WAKES), height * sr.DETAIL)
    for at, (mood, brow) in enumerate(WAKES):
        lying = [moved(part, 2.0 + FOOT[1] * size, height / 2.0 - FOOT[0] * size, size, math.pi / 2.0) for part in shapes + _worn(face, middle, mood, brow)]
        sheet.blit(sr.draw(_lit(lying), long, height), at * long * sr.DETAIL, 0)
    return sheet


def held_cane() -> Canvas:
    """The Cane as the Crutch wears it: larger than it walked."""
    return _rimmed(_across(_whole(CANE, ["shaft", "crook"]), FINE, HEAD, 1.25, 108, 64), _COLD)


def held_crutch() -> Canvas:
    """The Crutch as the Cane carries it."""
    return _rimmed(_across(_whole(CRUTCH, ["frame", "tuft", "pad"]), OLD, PAD, 1.0, 92, 56), _WARM)


# How often the bandage goes round the two, and the frames it is wound in.
ROUNDS = 6
WINDING = 18


def wound(wide: float, high: float) -> Canvas:
    """The bandage wound round the two where they cross, `wide` and `high` (world units) each way: a strip that
    ends with all of it on, its rounds laid across each other one after another."""
    width, height = int(wide * 2.0) + 8, int(high * 2.0) + 8
    sheet = Canvas(width * sr.DETAIL * WINDING, height * sr.DETAIL)
    for frame in range(1, WINDING):
        shapes: list[Part] = []
        for turn in range(ROUNDS):
            share = min(max((frame / (WINDING - 1)) * ROUNDS - turn, 0.0), 1.0)
            if share <= 0.0:
                continue
            up = -1.0 if turn % 2 else 1.0
            y = height / 2.0 + (turn - (ROUNDS - 1) / 2.0) * (high * 1.1 / ROUNDS)
            start, end = (width / 2.0 - up * wide, y - high * 0.42), (width / 2.0 + up * wide, y + high * 0.42)
            shapes.append(rod(start, (start[0] + (end[0] - start[0]) * share, start[1] + (end[1] - start[1]) * share), 1.9, seed=turn, **_BANDAGE))
        sheet.blit(sr.draw(_lit(shapes), width, height), frame * width * sr.DETAIL, 0)
    return sheet


# --- their portrait -----------------------------------------------------------------------------

PORTRAIT = 96
CLOSE = 1.75


def _portrait(mood: int, brow: int, lift: float) -> tuple[list[Part], list[Part]]:
    """The two of them, the Cane before the Crutch, and their eyes alone, the Cane's body dark before the Crutch's."""
    old, fine = (55.0, 27.0 - lift), (24.0, 82.0 - lift * 0.5)

    def put(shapes: list[Part], middle: Point, at: Point) -> list[Part]:
        return [moved(part, at[0] - middle[0] * CLOSE, at[1] - middle[1] * CLOSE, CLOSE) for part in shapes]

    both = put(_whole(CRUTCH, ["frame", "tuft", "pad"]) + _worn(OLD, PAD, mood, brow), PAD, old)
    cane = put(_whole(CANE, ["shaft", "crook"]), HEAD, fine)
    both += cane + put(_worn(FINE, HEAD, mood, brow), HEAD, fine)
    lit = put(_worn_eyes(OLD, PAD, mood), PAD, old) + [replace(part, colour=OUTLINE) for part in cane] + put(_worn_eyes(FINE, HEAD, mood), HEAD, fine)
    return both, lit


def _worn_eyes(face: Look, middle: Point, mood: int) -> list[Part]:
    return [moved(part, middle[0] - face.size[0] / 2.0, middle[1] - face.size[1] / 2.0 - 1.0) for part in _eyes(face, (0, 0), mood)]


def portrait() -> Canvas:
    """Their intro portrait (three 96x96 frames, BossIntro): weary, furious, and the eyes that light in the dark."""
    size = PORTRAIT * sr.DETAIL
    sheet = Canvas(size * 3, size)
    rest, lit = _portrait(CALM, 0, 0.0)
    whole = sr.draw(_lit(rest), PORTRAIT, PORTRAIT)
    sheet.blit(whole, 0, 0)
    sheet.blit(sr.draw(_lit(_portrait(ANGRY, 3, 5.0)[0]), PORTRAIT, PORTRAIT), size, 0)
    glow = {PALETTE["Bone"][2]: PALETTE["Spark"][2], PALETTE["Bone"][1]: PALETTE["Spark"][1]}
    seen = sr.draw(_lit(lit), PORTRAIT, PORTRAIT, outline=False)
    for y in range(size):
        for x in range(size):
            if seen.pixels[y][x] in glow and whole.pixels[y][x] == seen.pixels[y][x]:
                sheet.pixels[y][x + size * 2] = glow[seen.pixels[y][x]]
    return sheet


@functools.cache
def files() -> dict[Path, Callable[[], Canvas]]:
    """Each file and what draws it, once however often it is asked."""
    drawn: dict[Path, Callable[[], Canvas]] = {}
    for folder, parts, rim in ((FOLDER, CRUTCH, _WARM), (FOLDER / "cane", CANE, _COLD)):
        for name in parts:
            drawn[folder / f"{name}@2x.png"] = lambda n=name, p=parts, c=rim: _rimmed(_cut(n, p).picture, c)
    drawn |= {
        FOLDER / "held_cane@2x.png": held_cane,
        FOLDER / "wound@2x.png": lambda: wound(15.0, 9.0),
        FOLDER / "cane/wound@2x.png": lambda: wound(8.0, 11.0),
        FOLDER / "pad_asleep@2x.png": lambda: _rimmed(_asleep(CRUTCH, "pad", OLD, PAD), _WARM),
        FOLDER / "eyes@2x.png": lambda: eyes(OLD),
        FOLDER / "brows@2x.png": lambda: brows(OLD),
        FOLDER / "portrait@2x.png": portrait,
        FOLDER / "cane/held_crutch@2x.png": held_crutch,
        FOLDER / "cane/crook_asleep@2x.png": lambda: _rimmed(_asleep(CANE, "crook", FINE, HEAD), _COLD),
        FOLDER / "cane/eyes@2x.png": lambda: eyes(FINE),
        FOLDER / "cane/brows@2x.png": lambda: brows(FINE),
    }
    return {path: functools.cache(draw) for path, draw in drawn.items()}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Draws the Crutch and the Cane.")
    parser.add_argument("--check", action="store_true", help="say which files differ, write none")
    parser.add_argument("--places", action="store_true", help="say where each part is in its scene")
    args = parser.parse_args(argv)
    if args.places:
        for parts in (CRUTCH, CANE):
            for name in parts:
                one = _cut(name, parts)
                print(name, "position", one.position, "offset", one.offset)
        return 0
    stale = 0
    for path, draw in files().items():
        png = draw().png()
        if path.exists() and path.read_bytes() == png:
            continue
        if args.check:
            print(f"differs: {path}")
            stale = 1
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(png)
        print(f"wrote {path}")
    return stale


if __name__ == "__main__":
    sys.exit(main())
