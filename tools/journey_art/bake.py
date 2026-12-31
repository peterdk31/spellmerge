# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws the files of art/journey/ and the road the game walks, and writes or checks them."""

from __future__ import annotations

import argparse
import importlib
from pathlib import Path

import sprite_rules
from menu_art.bake import same, write

from . import road

ROOT = Path(sprite_rules.ROOT)
ART = ROOT / "art/journey"
ROAD = ROOT / "hud/panels/journey/road.json"
STYLES = ("painting", "ink")


def files(styles: tuple[str, ...] = STYLES) -> dict:
    """Every file by its path: a picture's pixels (uint8), or a JSON file's content."""
    out = {ROAD: road.data()}
    for style in styles:
        for name, content in importlib.import_module(f".{style}.picture", __package__).draw().items():
            out[ART / style / name] = content
    return out


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(prog="tools/journey_art", description="Draw the journey's pictures.")
    parser.add_argument("style", nargs="*", help=f"only these of {', '.join(STYLES)}")
    parser.add_argument("--check", action="store_true", help="write nothing; fail when a file differs")
    args = parser.parse_args(argv)
    for style in args.style:
        if style not in STYLES:
            parser.error(f"no style {style}")
    differing = {path: content for path, content in files(tuple(args.style) or STYLES).items() if not same(path, content)}
    for path, content in differing.items():
        if args.check:
            print(f"{path}: differs from what tools/journey_art draws")
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        write(path, content)
        print(f"wrote {path}")
    return 1 if args.check and differing else 0
