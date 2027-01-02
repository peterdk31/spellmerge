#!/usr/bin/env python3
"""Plays many saves from nothing side by side (tests/bots/first_playthrough.gd) and makes the tables of
docs/milestones/first-playthrough.md.

    tools/first_playthrough.py play --out DIR --saves 1-8 --runs 8 novice never
    tools/first_playthrough.py report --out DIR

An arm is a way of playing (ARMS): the same saves are played in each, so two arms meet the same maps. Every save is a process
of its own with its own user folder, JOBS at once; its runs' lines are added to DIR/<arm>.jsonl once it is played through, so
a bench stopped half way goes on where it was: what is there is not played again.
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import os
import pathlib
import random
import shutil
import statistics
import subprocess
import sys
import tempfile
import threading

REPO = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = "res://tests/bots/first_playthrough.gd"
LINES = "first_playthrough.jsonl"
JOBS = 4
# A save of ten long runs; past it the game has hung.
TIMEOUT = 5400

# What each way of playing adds to the beginner who buys what it can and has the default build.
ARMS: dict[str, list[str]] = {
    "novice": [],
    "never": ["--spend=none"],
    "good": ["--player=good"],
    "hands": ["--player=hands"],
    "head": ["--player=head"],
    "marksman": ["--starter=marksman"],
    "stormcaller": ["--starter=stormcaller"],
    "warden": ["--starter=warden"],
    "warden_never": ["--starter=warden", "--spend=none"],
    "good_marksman": ["--player=good", "--starter=marksman"],
    "good_stormcaller": ["--player=good", "--starter=stormcaller"],
    "good_warden": ["--player=good", "--starter=warden"],
    "own_boons": ["--owned=runekeeper"],
    "own_kit": ["--owned=armory"],
    "own_tome": ["--owned=tome"],
    "own_blueprints": ["--owned=blueprint_table"],
    "own_perks": ["--owned=perk_satchel"],
    "own_all": ["--owned=all"],
    "unlocked": ["--owned=unlocked"],
    "good_own_all": ["--player=good", "--owned=all"],
    "good_unlocked": ["--player=good", "--owned=unlocked"],
    "warden_own_all": ["--starter=warden", "--owned=all"],
    "kept": ["--kept=staff"],
    "grown": ["--kept=grown"],
    "cages": ["--trial=cages"],
    "tome_first": ["--trial=cages,tome_first"],
    "tome_dust": ["--trial=cages,tome_first,dust"],
    "rested": ["--trial=rested"],
    "unchallenged": ["--trial=unchallenged"],
    "rested_unchallenged": ["--trial=rested,unchallenged"],
    "tome_dust_only": ["--trial=cages,tome_first,dust", "--spend=tome"],
}


def saves_of(text: str) -> list[int]:
    """`1-4,9` as [1, 2, 3, 4, 9]."""
    found: list[int] = []
    for part in text.split(","):
        first, _, last = part.partition("-")
        found.extend(range(int(first), int(last or first) + 1))
    return found


def read_lines(path: pathlib.Path) -> list[dict]:
    if not path.exists():
        return []
    return [json.loads(line) for line in path.read_text().splitlines() if line.strip()]


def missing(out: pathlib.Path, arm: str, saves: list[int], runs: int) -> list[int]:
    """The saves of `arm` not played `runs` runs deep yet."""
    played: dict[int, int] = {}
    for line in read_lines(out / f"{arm}.jsonl"):
        played[line["save"]] = max(played.get(line["save"], 0), line["run_number"])
    return [save for save in saves if played.get(save, 0) < runs]


def play_save(godot: str, out: pathlib.Path, arm: str, save: int, runs: int, lock: threading.Lock) -> str:
    """Plays one save through in a user folder of its own and adds its lines. What went wrong, or ""."""
    home = tempfile.mkdtemp(prefix=f"first_{arm}_{save}_")
    log = out / "logs" / f"{arm}_{save}.log"
    command = [godot, "--headless", "--fixed-fps", "60", "--path", str(REPO), "--script", SCRIPT, "--", f"--save={save}", f"--runs={runs}", *ARMS[arm]]
    try:
        with log.open("w") as said:
            code = subprocess.run(command, stdout=said, stderr=subprocess.STDOUT, env={**os.environ, "XDG_DATA_HOME": home}, timeout=TIMEOUT, check=False).returncode
        lines = [line for found in pathlib.Path(home).rglob(LINES) for line in read_lines(found)]
    except subprocess.TimeoutExpired:
        return f"{arm} save {save}: no end after {TIMEOUT} s ({log})"
    finally:
        shutil.rmtree(home, ignore_errors=True)
    if code != 0 or len(lines) != runs:
        return f"{arm} save {save}: exit {code}, {len(lines)} of {runs} runs ({log})"
    with lock, (out / f"{arm}.jsonl").open("a") as told:
        # A save played deeper than before is played again from its first run: only the new runs are added.
        had = {line["run_number"] for line in read_lines(out / f"{arm}.jsonl") if line["save"] == save}
        for line in lines:
            if line["run_number"] not in had:
                told.write(json.dumps({"arm": arm, **line}) + "\n")
    return ""


def play(args: argparse.Namespace) -> int:
    out = pathlib.Path(args.out)
    (out / "logs").mkdir(parents=True, exist_ok=True)
    saves = saves_of(args.saves)
    # Save by save over the arms, so a bench stopped early has as many of each.
    todo = [(arm, save) for save in saves for arm in args.arms if save in missing(out, arm, [save], args.runs)]
    lock = threading.Lock()
    wrong = 0
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        for why in pool.map(lambda job: play_save(args.godot, out, job[0], job[1], args.runs, lock), todo):
            if why:
                wrong += 1
                print(why, flush=True)
    print(f"played {len(todo) - wrong} saves, {wrong} went wrong")
    return 1 if wrong else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    does = parser.add_subparsers(dest="does", required=True)
    plays = does.add_parser("play")
    plays.add_argument("arms", nargs="+", choices=list(ARMS))
    plays.add_argument("--out", required=True)
    plays.add_argument("--saves", default="1-8")
    plays.add_argument("--runs", type=int, default=8)
    plays.add_argument("--jobs", type=int, default=JOBS)
    plays.add_argument("--godot", default=str(next(iter(sorted((REPO / "build/godot").glob("Godot_*x86_64"))), "godot")))
    args = parser.parse_args()
    return play(args)


if __name__ == "__main__":
    sys.exit(main())
