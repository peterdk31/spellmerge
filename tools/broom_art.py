#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Old Broom's art (content/bosses/old_broom/), drawn at 2x detail by tools/sprite_rules.py: its
crooked handle, the block that binds its straw and carries its face, the frayed ends of its cord, its
eyes and brows, a still of its bristles (the game draws the moving ones over the same rectangle:
content/bosses/old_broom/bristles.gdshader) and its intro portrait.

    tools/broom_art.py            # writes every file
    tools/broom_art.py --check    # fails when a file differs from what the rules draw
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path
from typing import Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_rules as sr  # noqa: E402
from sprite_rules import OUTLINE, PALETTE, Hit, Part, ball, box, poly, ring, rod  # noqa: E402
from staff_art import Canvas  # noqa: E402

BROOM = sr.ROOT / "content/bosses/old_broom"
Point = tuple[float, float]


def mirror(points: list[Point], axis: float) -> list[Point]:
    return [(2.0 * axis - x, y) for x, y in reversed(points)]


def mirrored(part: Part, axis: float) -> Part:
    """`part` mirrored about x = `axis` (its facing mirrored too)."""

    def test(x: float, y: float) -> Hit | None:
        hit = part.test(2.0 * axis - x, y)
        if hit is None:
            return None
        n = hit.normal
        return Hit((-n[0], n[1], n[2]), hit.u, hit.v)

    return Part(test, part.material, part.surface, part.colour, part.seam, part.glint, [mirror(line, axis) for line in part.cracks], part.seed)


# --- its body -----------------------------------------------------------------------------------

HANDLE_SIZE = (24, 52)
BLOCK_SIZE = (60, 26)
FRAY_SIZE = (12, 20)


def handle() -> list[Part]:
    """Its handle (24x52, bound at its bottom middle): an old branch, never quite straight, worn pale
    where hands held it, a knot, a split bound with a rag of cord, a stone cap with its hanging ring."""
    x = 12.0
    return [
        rod((x - 0.4, 28.0), (x, 54.0), 3.1, 3.5, seed=12, material="Wood", surface="grain", cracks=[[(x - 1.2, 34.0), (x - 0.4, 38.5), (x - 0.9, 41.0)], [(x + 1.2, 43.0), (x + 0.9, 46.5)]]),
        rod((x + 0.9, 18.0), (x - 0.5, 30.0), 2.7, 3.0, seed=15, seam=False, material="Wood", surface="grain", cracks=[[(x + 0.2, 27.4), (x - 0.4, 29.4)]]),
        rod((x + 0.2, 11.4), (x + 0.9, 19.0), 2.5, 2.7, seed=18, seam=False, material="Wood", surface="grain"),
        # The knot, where a twig was once.
        ball((x + 2.9, 31.6), 1.5, 1.9, material="Wood"),
        ball((x + 3.0, 31.6), 0.55, 0.8, colour=PALETTE["Wood"][0], seam=False),
        # The rag of cord round the split, one end loose.
        box(x - 3.2, 19.6, x + 3.8, 25.6, corner=1.0, material="Bone", surface="wrap"),
        rod((x + 3.2, 24.8), (x + 5.2, 28.2), 0.6, 0.4, material="Bone"),
        rod((x + 5.2, 28.2), (x + 4.8, 30.6), 0.45, 0.3, seam=False, material="Bone"),
        # Its cap and its ring.
        ring((x + 0.2, 5.2), 4.1, 2.4, material="Stone", surface="speckle"),
        box(x - 3.0, 8.4, x + 3.4, 12.4, corner=1.1, material="Stone", surface="rivets"),
    ]


def block() -> list[Part]:
    """The block that binds its straw (60x26): a heavy board with worn shoulders, a chipped corner and a
    long split, between two rows of cord, and the socket its handle sits in."""
    shoulders = [(4.4, 23.0), (3.0, 20.0), (3.0, 12.6), (4.6, 9.2), (8.6, 6.8), (22.0, 5.4), (38.0, 5.4), (51.2, 6.8), (54.4, 8.6), (54.8, 10.6), (57.0, 11.6), (57.0, 20.0), (55.6, 23.0)]
    return [
        box(23.0, 0.8, 37.0, 7.6, corner=1.6, material="Bone", surface="wrap"),
        poly(shoulders, bevel=1.1, seed=13, material="Wood", surface="board", cracks=[[(49.6, 7.4), (48.6, 10.2), (50.4, 13.0), (49.2, 15.4)], [(5.4, 16.4), (8.6, 15.6), (10.4, 16.6)], [(29.4, 6.0), (30.2, 8.0), (29.6, 9.4)]]),
        box(2.4, 20.6, 57.6, 24.4, corner=1.5, material="Bone", surface="wrap"),
        box(6.4, 21.0, 9.0, 25.2, corner=0.8, material="Bone"),
        box(47.8, 21.0, 50.6, 25.4, corner=0.8, material="Bone"),
    ]


def fray(side: int) -> list[Part]:
    """The loose ends of the block's cord (12x20, hanging from their top middle)."""
    parts = [
        rod((6.0, 1.4), (6.4, 9.0), 0.8, 0.7, material="Bone"),
        rod((6.4, 9.0), (4.9, 16.2), 0.7, 0.45, seam=False, material="Bone"),
        rod((6.4, 9.0), (7.9, 14.4), 0.55, 0.4, material="Bone"),
        ball((6.3, 8.4), 1.35, 1.2, material="Bone"),
    ]
    return parts if side > 0 else [mirrored(part, 6.0) for part in parts]


# --- its bristles' still ------------------------------------------------------------------------

BRISTLES_SIZE = (160, 100)


def _strand_tone(number: int, layer: int, across: float, down: float, u: float) -> str:
    straw, wood = PALETTE["Spark"], PALETTE["Wood"]
    # Old straw: gold where it catches the light, brown where it is worn (bristles.gdshader's own shades).
    worn = sr._hash(number // 4, layer, 7) % 100 > 45
    ramp = ((wood[1], wood[2] if worn else straw[0], straw[1]), (wood[1], wood[1], wood[2]), (wood[0], wood[0], wood[1]))[layer]
    own = (sr._hash(number, layer, 5) % 1000) / 1000.0
    light = 0.5 + 0.28 * (0.5 - across) + 0.4 * (own - 0.5) - 0.2 * u - 0.3 * max(0.0, down - 0.55) * 2.2 - 0.45 * max(0.0, 0.16 - down) * 6.0
    return ramp[2] if light > 0.74 else (ramp[1] if light > 0.42 else ramp[0])


def _strand(x: float, y: float, layer: int, long: float, top: float, end: float) -> str | None:
    """The colour of the strand of `layer` at `x` (from the middle), `y` down from the block."""
    v = y / long
    if v < 0.0:
        return None
    half = top + (end - 1.5 * layer - top) * v**0.8
    u = x / half
    if abs(u) > 1.0:
        return None
    s = (u * 0.5 + 0.5) * (30.0, 37.0, 43.0)[layer] + 0.35 * v * math.sin(u * 9.0 + layer * 2.0)
    number = math.floor(s)
    own = (sr._hash(number, layer, 9) % 1000) / 1000.0
    down = v / (0.99 - 0.24 * own - 0.08 * max(u, 0.0) + 0.035 * layer)
    if down > 1.0 or abs(s - number - 0.5) > 0.5 - 0.34 * max(0.0, down - 0.62) * 2.6 * (0.4 + own):
        return None
    return _strand_tone(number, layer, s - number, down, u)


def straw(out: Canvas, middle: Point, long: float, top: float, end: float) -> None:
    """Straw bound at `middle` (world units on `out`), `long` down, `top` and `end` half as wide, over
    whatever is there."""
    for ay in range(out.height):
        for ax in range(out.width):
            x, y = (ax + 0.5) / 2.0 - middle[0], (ay + 0.5) / 2.0 - middle[1]
            for layer in range(3):
                tone = _strand(x, y, layer, long, top, end)
                if tone is not None:
                    out.pixels[ay][ax] = tone
                    break


def outlined(out: Canvas) -> None:
    drawn = [[pixel is not None for pixel in row] for row in out.pixels]
    sr.staff_art._outline(out, drawn)


def bristles() -> Canvas:
    """A still of its bristles (160x100, its middle the picture's; bristles.gdshader's own numbers)."""
    out = Canvas(BRISTLES_SIZE[0] * sr.DETAIL, BRISTLES_SIZE[1] * sr.DETAIL)
    straw(out, (80.0, 37.0), 30.0, 23.0, 41.0)
    outlined(out)
    return out


# --- its face -----------------------------------------------------------------------------------

# An eye frame, and its two eyes' middles, in world units.
FACE_SIZE = (36, 12)
EYES_AT = (8.0, 28.0)
SOUR, ANGRY, WILD, DAZED = range(4)


def _eye(look: tuple[int, int], cx: float, inner: float, mood: int, shut: bool) -> list[Part]:
    """One eye, 11x9 world units round `cx` (`inner`: +1 its inner side is right)."""
    white, shade = PALETTE["Bone"][2], PALETTE["Bone"][0]
    cy = 6.0
    wide, high = (5.4, 5.2) if mood == WILD else (5.2, 4.3)
    parts: list[Part] = [ball((cx, cy), wide, high, colour=PALETTE["Bone"][1]), ball((cx - 0.4, cy - 0.3), wide - 0.7, high - 0.6, colour=white, seam=False)]
    if shut:
        parts.append(ball((cx, cy), wide, high, colour=shade, seam=False))
        parts.append(rod((cx - wide + 1.2, cy + 1.0), (cx + wide - 1.2, cy + 1.0), 0.42, colour=OUTLINE, seam=False))
        return parts
    if mood == DAZED:
        # A swirl, seeing nothing; one lid lower than the other.
        parts.append(ring((cx, cy), 3.0, 2.2, colour=OUTLINE, seam=False))
        parts.append(ball((cx + 0.3 * inner, cy), 0.9, 0.9, colour=OUTLINE, seam=False))
        droop = 3.4 if inner > 0 else 2.0
        parts.append(poly([(cx - 6.0, 0.6), (cx + 6.0, 0.6), (cx + 6.0, cy - 4.4 + droop), (cx - 6.0, cy - 4.4 + droop)], colour=shade, seam=False))
        return _within(parts, cx, cy, wide, high)
    size = 1.15 if mood == WILD else 1.8
    px, py = cx + look[0] * 2.2 + 0.4 * inner * (mood != WILD), cy + 0.7 * (mood != WILD) + look[1] * 1.3
    parts.append(ball((px, py), size, size * 1.05, colour=OUTLINE, seam=False))
    parts.append(box(px - size * 0.7, py - size * 0.8, px - size * 0.7 + 0.5, py - size * 0.8 + 0.5, colour=white, seam=False))
    # The lids: heavy at rest, cut down to the middle when it is angry, gone when it is wild.
    if mood != WILD:
        inside, outside = (5.6, 2.6) if mood == ANGRY else (4.0, 4.6)
        left, right = (outside, inside) if inner > 0 else (inside, outside)
        parts.append(poly([(cx - 6.0, 0.6), (cx + 6.0, 0.6), (cx + 6.0, right), (cx - 6.0, left)], colour=shade, seam=False))
        parts.append(rod((cx - 6.0, left), (cx + 6.0, right), 0.3, colour=OUTLINE, seam=False))
        parts.append(rod((cx - 2.6, cy + high - 0.7), (cx + 2.6, cy + high - 0.7), 0.28, colour=shade, seam=False))
    return _within(parts, cx, cy, wide, high)


def _within(parts: list[Part], cx: float, cy: float, wide: float, high: float) -> list[Part]:
    """`parts` where the eye's oval is."""

    def cut(part: Part) -> Part:
        test = part.test
        part.test = lambda x, y: test(x, y) if ((x - cx) / wide) ** 2 + ((y - cy) / high) ** 2 <= 1.0 else None
        return part

    return [cut(part) for part in parts]


def eyes() -> Canvas:
    """Its eyes (a FaceArt sheet): ten columns (nine looks, then the blink) and four rows (sour, angry,
    wild as it burns, dazed)."""
    width, height = FACE_SIZE[0] * sr.DETAIL, FACE_SIZE[1] * sr.DETAIL
    sheet = Canvas(width * 10, height * 4)
    for mood in range(4):
        for column in range(10):
            look = (column % 3 - 1, column // 3 - 1)
            parts = _eye(look, EYES_AT[0], 1.0, mood, column == 9) + _eye(look, EYES_AT[1], -1.0, mood, column == 9)
            sheet.blit(sr.draw(parts, *FACE_SIZE), column * width, mood * height)
    return sheet


# A brow's height at its outer and its inner end and how high it arches, a mood each (Face.Mood):
# neutral, raised, angry, furious, worried.
BROWS = ((3.4, 4.2, 0.5), (1.6, 1.8, 1.0), (2.4, 5.4, 0.0), (1.4, 6.6, -0.4), (5.6, 1.8, 0.4))


def _brow(outer: float, inner: float, arch: float, material: str) -> list[Part]:
    """A bushy brow from x 1 (outer) to 15 (inner), thick at its inner end, tufts out of its top."""

    def top(x: float) -> float:
        t = (x - 1.0) / 14.0
        return max(0.8, outer + (inner - outer) * t - arch * math.sin(t * math.pi))

    xs = [1.0 + 14.0 * i / 10.0 for i in range(11)]
    shape = [(x, top(x)) for x in xs] + [(x, top(x) + 1.4 + 2.2 * (x - 1.0) / 14.0) for x in reversed(xs)]
    parts = [poly(shape, bevel=0.6, material=material, surface="strands")]
    for x, long in ((2.6, 1.0), (5.4, 1.4), (8.6, 1.1), (11.6, 1.6), (13.8, 1.0)):
        y = top(x)
        parts.append(poly([(x - 1.2, y + 0.7), (x - 1.6, max(y - long, 0.6)), (x + 1.0, y + 0.7)], bevel=0.4, seam=False, material=material))
    return parts


def brows() -> Canvas:
    """Its brows: a column a mood, and the eyes' rows (cord at rest and angry, aflame when wild)."""
    width, height = FACE_SIZE[0] * sr.DETAIL, FACE_SIZE[1] * sr.DETAIL
    sheet = Canvas(width * 5, height * 4)
    for row, material in enumerate(("Bone", "Bone", "Fire", "Bone")):
        for mood, (outer, inner, arch) in enumerate(BROWS):
            brow = _brow(outer, inner, arch, material)
            sheet.blit(sr.draw(brow + [mirrored(part, 18.0) for part in brow], *FACE_SIZE), mood * width, row * height)
    return sheet


# --- its portrait -------------------------------------------------------------------------------

PORTRAIT = 96


def _wide_block(top: float) -> list[Part]:
    """Its block as the portrait shows it, from close by: 74 wide, its top at `top`."""
    left, right = 11.0, 85.0
    board = [(left + 2.0, top + 27.0), (left, top + 23.0), (left, top + 9.0), (left + 2.4, top + 4.4), (left + 7.0, top + 1.6), (36.0, top), (60.0, top), (right - 7.6, top + 1.8), (right - 3.6, top + 4.6), (right - 3.2, top + 7.4), (right, top + 8.6), (right, top + 23.0), (right - 2.0, top + 27.0)]
    return [
        poly(board, bevel=1.4, seed=13, material="Wood", surface="board", cracks=[[(76.0, top + 3.0), (74.6, top + 7.0), (77.0, top + 11.0), (75.4, top + 15.0)], [(14.0, top + 17.0), (18.6, top + 16.0), (21.4, top + 17.4)], [(47.0, top + 1.0), (48.4, top + 4.0), (47.6, top + 6.4)]]),
        box(left - 1.0, top + 24.6, right + 1.0, top + 30.0, corner=1.8, material="Bone", surface="wrap"),
        box(16.0, top + 25.0, 19.4, top + 31.2, corner=0.9, material="Bone"),
        box(74.4, top + 25.0, 77.8, top + 31.6, corner=0.9, material="Bone"),
    ]


def _wide_handle(foot: float, up: float, lean: float) -> list[Part]:
    """Its handle over a block whose top is `foot`: up to `up`, its top `lean` aside."""
    high = foot - up

    def at(share: float, aside: float = 0.0) -> Point:
        return (48.0 + lean * share + aside, foot - high * share)

    parts = [
        rod(at(0.0), at(0.62, 0.6), 4.6, 4.0, seed=12, material="Wood", surface="grain", cracks=[[at(0.2, -1.6), at(0.32, -0.6), at(0.4, -1.2)]]),
        rod(at(0.6, 0.6), at(0.84), 4.0, 3.6, seed=15, seam=False, material="Wood", surface="grain"),
        box(40.6, foot - 4.0, 55.4, foot + 2.4, corner=1.8, material="Bone", surface="wrap"),
    ]
    if up > 4.0:
        parts += [ball(at(0.42, 4.4), 2.0, 2.6, material="Wood"), ring(at(1.0), 5.4, 3.0, material="Stone", surface="speckle")]
    return parts


def _wide_eyes(middle: float, mood: int, only: bool = False) -> list[Part]:
    """Its two eyes, twice as big as its body's, their middles at `middle` down; `only` the lit part of
    each (Spark), inside what is seen of the white under its lid."""
    parts: list[Part] = []
    for cx, inner in ((32.0, 1.0), (64.0, -1.0)):
        eye: list[Part] = []
        if only:
            lit = ball((cx, middle), 7.6, 5.6, material="Spark", glint=True)
            under, pupil = lit.test, (cx + 2.4 * inner, middle + 2.4)
            line = lambda x, i=inner, c=cx: middle - 1.4 + i * (x - c) * 0.16  # noqa: E731
            lit.test = lambda x, y, t=under, q=pupil, l=line: t(x, y) if y > l(x) + 1.0 and (x - q[0]) ** 2 + (y - q[1]) ** 2 > 12.0 else None
            parts.append(lit)
            continue
        eye += [ball((cx, middle), 9.4, 7.8, colour=PALETTE["Bone"][1]), ball((cx - 0.6, middle - 0.4), 8.4, 6.9, colour=PALETTE["Bone"][2], seam=False)]
        eye.append(ball((cx + 2.4 * inner, middle + 2.4), 2.7, 2.9, colour=OUTLINE, seam=False))
        eye.append(box(cx + 2.4 * inner - 1.8, middle + 0.6, cx + 2.4 * inner - 0.8, middle + 1.6, colour=PALETTE["Bone"][2], seam=False))
        inside, outside = (3.4, -4.0) if mood == ANGRY else (0.0, -2.8)
        left, right = (outside, inside) if inner > 0 else (inside, outside)
        eye.append(poly([(cx - 11.0, middle - 10.0), (cx + 11.0, middle - 10.0), (cx + 11.0, middle + right), (cx - 11.0, middle + left)], colour=PALETTE["Bone"][0], seam=False))
        eye.append(rod((cx - 11.0, middle + left), (cx + 11.0, middle + right), 0.5, colour=OUTLINE, seam=False))
        parts += _within(eye, cx, middle, 9.4, 7.8)
    return parts


def _wide_brows(middle: float, outer: float, inner: float) -> list[Part]:
    """Its brows over eyes at `middle`: their outer and inner ends this far down from there."""
    shape = [(19.0, middle + outer), (45.0, middle + inner), (45.0, middle + inner + 6.4), (19.0, middle + outer + 2.6)]
    parts = [poly(shape, bevel=1.0, material="Bone", surface="strands")]
    for share, long in ((0.12, 2.0), (0.34, 2.8), (0.56, 2.2), (0.78, 3.2), (0.94, 2.0)):
        x, y = 19.0 + 26.0 * share, middle + outer + (inner - outer) * share
        parts.append(poly([(x - 2.2, y + 1.2), (x - 3.2, y - long), (x + 1.8, y + 1.2)], bevel=0.6, seam=False, material="Bone"))
    return parts + [mirrored(part, 48.0) for part in parts]


def _portrait(parts: list[Part], bound: float) -> Canvas:
    """`parts` over straw bound at `bound` down, that runs out of the picture."""
    out = Canvas(PORTRAIT * sr.DETAIL, PORTRAIT * sr.DETAIL)
    straw(out, (48.0, bound), 50.0, 35.0, 60.0)
    outlined(out)
    out.blit(sr.draw(parts, PORTRAIT, PORTRAIT), 0, 0)
    return out


def portrait() -> Canvas:
    """Its intro portrait (three 96x96 frames, BossIntro): hunched and sour, reared up and furious, and
    the eyes that light in the dark."""
    size = PORTRAIT * sr.DETAIL
    rest, mean = 44.0, 26.0
    frames = [
        _portrait([*_wide_handle(rest, 26.0, -7.0), *_wide_block(rest), *_wide_eyes(rest + 13.6, SOUR), *_wide_brows(rest + 13.6, -9.6, -6.2)], rest + 28.0),
        _portrait([*_wide_handle(mean, 7.6, 3.0), *_wide_block(mean), *_wide_eyes(mean + 14.0, ANGRY), *_wide_brows(mean + 14.0, -15.0, -4.4)], mean + 28.0),
        sr.draw(_wide_eyes(rest + 13.6, SOUR, True), PORTRAIT, PORTRAIT, outline=False),
    ]
    sheet = Canvas(size * len(frames), size)
    for at, frame in enumerate(frames):
        sheet.blit(frame, at * size, 0)
    return sheet


def files() -> dict[Path, Callable[[], Canvas]]:
    return {
        BROOM / "handle@2x.png": lambda: sr.draw(handle(), *HANDLE_SIZE),
        BROOM / "block@2x.png": lambda: sr.draw(block(), *BLOCK_SIZE),
        BROOM / "fray_left@2x.png": lambda: sr.draw(fray(-1), *FRAY_SIZE),
        BROOM / "fray_right@2x.png": lambda: sr.draw(fray(1), *FRAY_SIZE),
        BROOM / "bristles@2x.png": bristles,
        BROOM / "eyes@2x.png": eyes,
        BROOM / "brows@2x.png": brows,
        BROOM / "portrait@2x.png": portrait,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    status = 0
    for path, draw in files().items():
        data = draw().png()
        if not args.check:
            path.write_bytes(data)
            print(f"wrote {path.relative_to(sr.ROOT)}")
        elif not path.exists() or path.read_bytes() != data:
            print(f"{path.relative_to(sr.ROOT)} differs from what tools/broom_art.py draws", file=sys.stderr)
            status = 1
    return status


if __name__ == "__main__":
    sys.exit(main())
