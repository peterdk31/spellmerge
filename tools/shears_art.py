#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Shears's art (content/bosses/shears/), at 2x detail: the picked design (tools/boss_designs/shears.py, "the Closed
Leaf"), standing, taken apart into the pieces the game moves. Every piece is cut to its box
(`BOXES`), which the scene hangs it by.

    tools/shears_art.py            # writes every file, and prints where each piece hangs
    tools/shears_art.py --check    # fails when a file differs from what the design draws
"""
from __future__ import annotations

import argparse
import math
import sys
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "boss_designs"))
import shears  # noqa: E402
import shapes  # noqa: E402  (sets the path to sprite_rules)
import sprite_rules as sr  # noqa: E402
from finish import dressed  # noqa: E402
from sprite_rules import PALETTE  # noqa: E402
from staff_art import Canvas  # noqa: E402

OUT = sr.ROOT / "content/bosses/shears"
DETAIL = 2
SIDES = ("right", "left")
# The box each piece is cut to (left, top, wide, high, in art pixels of the design's canvas): the scene hangs its sprites
# by these, so a piece whose drawing shrinks stays where it is.
BOXES: dict[str, tuple[int, int, int, int]] = {
    "handle_right": (157, 213, 42, 178),
    "blade_right": (174, 80, 40, 158),
    "socket_right": (175, 178, 50, 54),
    "eye_right": (184, 184, 36, 36),
    "lid_right": (184, 186, 12, 28),
    "handle_left": (136, 213, 58, 178),
    "blade_left": (157, 80, 38, 158),
    "socket_left": (145, 176, 50, 52),
    "eye_left": (150, 181, 36, 38),
    "lid_left": (141, 170, 30, 58),
    "wrap": (150, 274, 54, 64),
    "leaves": (139, 225, 86, 38),
    "pin": (172, 212, 22, 22),
}


def standing() -> shapes.Staff:
    return shears.leaf("still")


def eyes(side: str) -> list[list[sr.Part]]:
    """An eye open, narrowed, going round, shut, and looking eight ways (right, then clockwise)."""
    narrow, still = shears.leaf("narrow").pieces, standing().pieces
    ball = still[f"eye_{side}"]
    shut = [ball[0], dressed(replace(ball[1], material="Wood", colour=None, surface="calm"))]
    gazes = [shears.leaf("still", n * math.tau / 8).pieces[f"eye_{side}"] for n in range(8)]
    return [still[f"eye_{side}"], narrow[f"eye_{side}"], shears.leaf("dazed").pieces[f"eye_{side}"], shut, *gazes]


def drawings() -> dict[str, list[list[sr.Part]]]:
    """Every file's frames, as parts on the design's own canvas."""
    pieces = standing().pieces
    out: dict[str, list[list[sr.Part]]] = {}
    for side in SIDES:
        out[f"handle_{side}"] = [pieces[f"handle_{side}"]]
        out[f"blade_{side}"] = [pieces[f"blade_{side}"]]
        out[f"socket_{side}"] = [pieces[f"socket_{side}"]]
        out[f"eye_{side}"] = eyes(side)
        out[f"lid_{side}"] = [pieces[f"lid_{side}"] + pieces[f"brow_{side}"]]
    for name in ("wrap", "leaves", "pin"):
        out[name] = [pieces[name]]
    return out


def cut(name: str, frames: list[list[sr.Part]]) -> tuple[Canvas, tuple[float, float]]:
    """The frames side by side, all cut to the piece's box; and the box's middle, in art pixels of the design's canvas."""
    left, top, w, h = BOXES[name]
    sheet = Canvas(w * len(frames), h)
    for n, parts in enumerate(frames):
        rows = sr.draw(parts, *shears.SIZE).pixels
        part = Canvas(w, h)
        for y, row in enumerate(rows):
            for x, colour in enumerate(row):
                if colour is None:
                    continue
                if not (left <= x < left + w and top <= y < top + h):
                    raise ValueError(f"{name} is drawn outside its box, at {x}, {y}")
                part.pixels[y - top][x - left] = colour
        sheet.blit(part, n * w, 0)
    return sheet, (left + w / 2, top + h / 2)


# The intro portrait: three square frames (BossIntro), how much bigger than its body it is drawn, and where its pin is.
FACE = 96
CLOSE, PIN_AT = 1.9, (45.0, 78.0)


def close_by(parts: list[sr.Part], pin: tuple[float, float]) -> list[sr.Part]:
    return [sr.moved(part, PIN_AT[0] - CLOSE * pin[0], PIN_AT[1] - CLOSE * pin[1], CLOSE) for part in parts]


def portrait() -> Canvas:
    """Closed and calm, narrowed at you, and its eyes alone in the dark."""
    sheet = Canvas(FACE * DETAIL * 3, FACE * DETAIL)
    for n, pose in enumerate(("still", "narrow")):
        staff = shears.leaf(pose)
        parts = [part for piece in staff.pieces.values() for part in piece]
        sheet.blit(sr.draw(close_by(parts, staff.points["neck"]), FACE, FACE), n * FACE * DETAIL, 0)
    staff = shears.leaf("narrow")
    eyes_alone = sr.draw(close_by(staff.pieces["eye_left"] + staff.pieces["eye_right"], staff.points["neck"]), FACE, FACE, outline=False)
    lids = sr.draw(close_by(staff.pieces["lid_left"] + staff.pieces["lid_right"], staff.points["neck"]), FACE, FACE)
    glow = {shade: PALETTE["Spark"][max(1, n)] for n, shade in enumerate(PALETTE["Bone"])}
    for y, row in enumerate(eyes_alone.pixels):
        for x, colour in enumerate(row):
            if colour is not None and lids.pixels[y][x] is None:
                sheet.pixels[y][2 * FACE * DETAIL + x] = glow.get(colour)
    return sheet


def files() -> dict[str, tuple[Canvas, tuple[float, float]]]:
    return {name: cut(name, frames) for name, frames in drawings().items()}


def main() -> int:
    asked = argparse.ArgumentParser(description=__doc__)
    asked.add_argument("--check", action="store_true")
    check = asked.parse_args().check
    points = standing().points
    print("foot", points["foot"], "pin", points["neck"])
    stale = 0
    path, data = OUT / "portrait@2x.png", portrait().png()
    if not check:
        path.write_bytes(data)
    elif not path.exists() or path.read_bytes() != data:
        print(f"{path} is not what the design draws")
        stale += 1
    for name, (sheet, middle) in files().items():
        path = OUT / f"{name}@2x.png"
        data = sheet.png()
        if check:
            if not path.exists() or path.read_bytes() != data:
                print(f"{path} is not what the design draws")
                stale += 1
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        pin = points["neck"]
        print(name, "middle from the pin (art px)", round(middle[0] - pin[0] * DETAIL, 1), round(middle[1] - pin[1] * DETAIL, 1))
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
