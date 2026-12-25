#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The sound room's fixture sounds (docs/milestones/sound.md, section 7), which its tests play: baked by
the sound tool from recipes kept here, never as `.sound.json` files, so `tools/sound.py check` (which
scans audio/ and content/) never sees them.

    tools/sound_fixtures.py bake     # writes tests/sound_room/fixtures/<id>/ (needs ffmpeg and numpy)
    tools/sound_fixtures.py check    # every fixture baked from its recipe as it is now

They are three one-shots, a held loop and a two-layer music track (two held loops of one length). Each
folder is what `sound.py bake` writes for a recipe in it, with the manifest's `prompt` naming the recipe
here instead of a `.sound.json`.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sound  # noqa: E402

FOLDER = Path("tests/sound_room/fixtures")

# Each fixture's recipe by its id. The track's two layers are of one length, so they stay in step.
FIXTURES: dict[str, dict] = {
    "room_whoosh": {
        "version": 2, "kind": "sfx", "family": "combat", "seconds": 0.4, "vary": {"pitch": 0.04, "time": 0.05, "seed": 1},
        "layers": [{"source": "swing", "speed": 30, "thick": 14, "last": 0.3, "lean": 0.4}],
        "notes": "A staff swung past, once."},
    "room_fire_hit": {
        "version": 2, "kind": "sfx", "family": "combat", "seconds": 0.6, "vary": {"pitch": 0.04, "seed": 2},
        "layers": [{"source": "impact", "weight": 0.5, "sharp": 0.4},
                   {"source": "crackle", "rate": [[0, 80], [0.3, 10]], "gain": -6}],
        "master": {"limit": 14},
        "notes": "A blow, and wood breaking in the fire it lit."},
    "room_glass_ping": {
        "version": 2, "kind": "sfx", "family": "big", "seconds": 1.2, "vary": {"pitch": 0.03, "seed": 3},
        "layers": [{"source": "body", "material": "glass", "pitch": 420, "hardness": 0.5},
                   {"source": "push", "from": 140, "to": 70, "gain": -6}],
        "master": {"limit": 10}, "gain": -3,
        "notes": "A thick glass struck and left to ring. 3 dB under its family, for the peak of its strike."},
    "room_hum": {
        "version": 2, "kind": "held", "family": "held", "seconds": 1.0,
        "layers": [{"source": "thrum", "pitch": 100, "rate": 14, "bite": 0.3}],
        "master": {"drive": 4, "limit": 12},
        "notes": "A force held on, as a loop."},
    "room_track_calm": {
        "version": 2, "kind": "held", "family": "held", "seconds": 2.0,
        "layers": [{"source": "strings", "players": 2, "line": "p D3+A3:2"}],
        "notes": "The track's first layer: an open fifth on low strings, bowed once a round."},
    "room_track_pulse": {
        "version": 2, "kind": "held", "family": "held", "seconds": 2.0,
        "layers": [{"source": "drum", "pitch": 70, "line": "[x:0.5]x4"}],
        "master": {"limit": 14}, "gain": -4,
        "notes": "The track's second layer: a low drum on every half second. 4 dB under its family, for its strokes' peaks."},
}


def named(sound_id: str) -> str:
    """Where the fixture's recipe is: its manifest's `prompt`."""
    return f"tools/sound_fixtures.py FIXTURES['{sound_id}']"


def recipe(sound_id: str) -> sound.Recipe:
    """The fixture `sound_id` as the tool's recipe, in its folder under FOLDER."""
    return sound.Recipe(FOLDER / sound_id / f"{sound_id}{sound.SUFFIX}", sound_id, FIXTURES[sound_id])


def bake(root: Path = sound.ROOT, encode: sound.Encoder = sound.ffmpeg_encode,
         say=print) -> list[Path]:
    """Bakes every fixture (`sound.bake`) and names its recipe in its manifest; the files written."""
    written: list[Path] = []
    for sound_id in FIXTURES:
        made = recipe(sound_id)
        entries = root / made.folder / "assets.json"
        before = entries.read_bytes() if entries.is_file() else None
        files = sound.bake(made, root, encode, say)
        manifest = sound.read_json(entries)
        for entry in manifest["assets"]:
            entry["prompt"] = named(sound_id)
        text = (json.dumps(manifest, indent="\t", ensure_ascii=False) + "\n").encode("utf-8")
        entries.write_bytes(text)
        if text == before:
            # The bake wrote it with its own prompt; with the recipe named again it is as it was.
            files = [f for f in files if f != made.folder / "assets.json"]
        written += files
    return written


def check(root: Path = sound.ROOT) -> list[str]:
    """What is out of date, one line each: a fixture's file or manifest entry missing, or its
    `recipe_hash` not its recipe's now. Reads no audio."""
    problems: list[str] = []
    patches = sound.load_patches(root)
    fams = sound.families(root)
    for sound_id in FIXTURES:
        made = recipe(sound_id)
        _, family = sound.checked(made, patches, fams)
        want = sound.recipe_hash(made.data, patches, family)
        entries_path = root / made.folder / "assets.json"
        entries = {e["path"]: e for e in sound.read_json(entries_path).get("assets", [])} if entries_path.is_file() else {}
        held = made.data["kind"] == "held"
        outputs = made.outputs(family) + ([Path(o.as_posix() + ".import") for o in made.outputs(family)] if held
                                          else [made.folder / f"{sound_id}.tres"])
        for out in outputs:
            if not (root / out).is_file():
                problems.append(f"{out}: missing; run tools/sound_fixtures.py bake")
        for out in made.outputs(family):
            entry = entries.get(out.as_posix())
            if entry is None:
                problems.append(f"{out}: no entry in {entries_path.relative_to(root)}; run tools/sound_fixtures.py bake")
            elif entry.get("recipe_hash") != want:
                problems.append(f"{out}: baked from an older {named(sound_id)}; run tools/sound_fixtures.py bake")
            elif entry.get("prompt") != named(sound_id):
                problems.append(f"{out}: its manifest names {entry.get('prompt')!r}, not {named(sound_id)!r}")
    if (root / FOLDER).is_dir():
        for folder in sorted(p for p in (root / FOLDER).iterdir() if p.is_dir()):
            if folder.name not in FIXTURES:
                problems.append(f"{folder.relative_to(root)}: no fixture is named {folder.name} now; remove the folder")
    return problems


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("command", choices=["bake", "check"])
    parser.add_argument("--no-import", action="store_true", help="skip Godot's import after a bake")
    args = parser.parse_args(argv)
    try:
        if args.command == "check":
            problems = check()
            for p in problems:
                print(p)
            print("sound fixtures: " + (f"{len(problems)} problem(s)" if problems else "up to date"))
            return 1 if problems else 0
        written = bake()
        for path in written:
            print(path)
        if written and not args.no_import:
            sound.godot_import()
        return 0
    except (sound.BakeError, sound.SoundError, sound.sound_engine.EngineError) as error:
        print(f"sound fixtures: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
