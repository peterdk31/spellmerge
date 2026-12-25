# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws every file of art/menu/ this package owns, and writes or checks them."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np

import sprite_rules

from . import logo, loose, packer, png, staffs, tiles, watchers, wizard

FOLDER = Path(sprite_rules.ROOT) / "art/menu"


def draw_all() -> dict[str, np.ndarray | dict]:
    """Every file by its name: a picture's pixels, or parts.json's content."""
    sprites = {}
    for group in (staffs, wizard, watchers, loose):  # the order they are packed in
        sprites.update(group.sprites())
    colours, normals, regions = packer.pack(sprites)
    return {
        "parts@2x.png": colours,
        "parts_normals@2x.png": normals,
        "parts.json": {"faces": staffs.face_sizes(), "parts": regions},
        "stones.png": tiles.stones(),
        "noise.png": tiles.noise(),
        "logo@2x.png": logo.logo(),
    }


def same(path: Path, content: np.ndarray | dict) -> bool:
    """Whether the file at `path` holds these pixels, or this JSON content (however it is packed)."""
    if not path.is_file():
        return False
    if isinstance(content, dict):
        return json.loads(path.read_text(encoding="utf-8")) == content
    return np.array_equal(png.decode(path.read_bytes()), content)


def write(path: Path, content: np.ndarray | dict) -> None:
    if isinstance(content, dict):
        path.write_text(json.dumps(content, indent=1), encoding="utf-8")
    else:
        path.write_bytes(png.encode(content))


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="tools/menu_art", description="Bake the main menu picture's parts.")
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    parser.add_argument("--out", type=Path, default=FOLDER, help="the folder of the files (default: art/menu)")
    args = parser.parse_args(argv)
    drawn = draw_all()
    # A file that already holds what is drawn is left as it is.
    differing = [name for name, content in drawn.items() if not same(args.out / name, content)]
    if args.check:
        for name in differing:
            print(f"{args.out / name}: differs from what tools/menu_art draws")
        return 1 if differing else 0
    args.out.mkdir(parents=True, exist_ok=True)
    for name in differing:
        write(args.out / name, drawn[name])
        print(f"wrote {args.out / name}")
    return 0
