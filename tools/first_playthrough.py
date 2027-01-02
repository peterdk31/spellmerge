#!/usr/bin/env python3
"""Plays many saves from nothing side by side (tests/bots/first_playthrough.gd) and makes the tables of
docs/milestones/first-playthrough.md.

    tools/first_playthrough.py play --out DIR --saves 1-8 --runs 8 novice never
    tools/first_playthrough.py first 32 [--against DIR]
    tools/first_playthrough_tables.py DIR

`first` is the one to run before and after a change to the game: the beginner's first run on saves 1 to N, and the rooms it
cleared, with their spread. It says where it kept its runs; `--against` that folder also tells the difference, save by save.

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
import time

import first_playthrough_tables as tables

REPO = pathlib.Path(__file__).resolve().parent.parent
SCRIPT = "res://tests/bots/first_playthrough.gd"
LINES = "first_playthrough.jsonl"
JOBS = 4
# A save of ten long runs; past it the game has hung.
TIMEOUT = 5400

# Modifiers that say what they do in a word and suit most of the starter builds.
PLAIN = "faster_casting,bigger,plus_two,homing,pierce"
# Cards that change a spell in a way you can see, most of them on any carrier, and a trigger to begin combining with.
OPENERS = "bigger,plus_two,faster_casting,homing,frost,echo,on_hit"
# The same without +2, which stacks on itself.
TAME = "bigger,faster_casting,homing,frost,echo,on_hit"
# A few that stay few, so one is found twice: all but Homing on any carrier. And the same without +2.
FEW = "bigger,plus_two,faster_casting,homing,echo"
FEW_TAME = "bigger,faster_casting,homing,echo"


def tome(share_bp):
    """`--ranks` for every upgrade of the tome: what one rank gives, in basis points of a wizard's stat."""
    return ",".join(f"{entry}:{share_bp}" for entry in ("vitality", "might", "focus", "stride"))


# What each way of playing adds to the beginner who buys what it can and has the default build.
ARMS: dict[str, list[str]] = {
    "novice": [],
    "never": ["--spend=none"],
    "good": ["--player=good"],
    "hands": ["--player=hands"],
    "head": ["--player=head"],
    "planner": ["--player=planner"],
    # What there is to find: plain modifiers unlocked from the start, a second chest of cards after each of the first three
    # fights, and both; laid as the beginner does and as well as they can be.
    "mods": [f"--built={PLAIN}"],
    "more": ["--early-chests=3"],
    "mods_more": [f"--built={PLAIN}", "--early-chests=3"],
    "planner_mods": ["--player=planner", f"--built={PLAIN}"],
    "planner_more": ["--player=planner", "--early-chests=3"],
    "planner_mods_more": ["--player=planner", f"--built={PLAIN}", "--early-chests=3"],
    # Another handful, and both handfuls with the other starters.
    "mods2": [f"--built={OPENERS}"],
    "mods2_more": [f"--built={OPENERS}", "--early-chests=3"],
    "planner_mods2_more": ["--player=planner", f"--built={OPENERS}", "--early-chests=3"],
    "marksman_mods2_more": ["--starter=marksman", f"--built={OPENERS}", "--early-chests=3"],
    "planner_marksman": ["--player=planner", "--starter=marksman"],
    "planner_marksman_mods2_more": ["--player=planner", "--starter=marksman", f"--built={OPENERS}", "--early-chests=3"],
    "stormcaller_mods2_more": ["--starter=stormcaller", f"--built={OPENERS}", "--early-chests=3"],
    "planner_stormcaller": ["--player=planner", "--starter=stormcaller"],
    "planner_stormcaller_mods2_more": ["--player=planner", "--starter=stormcaller", f"--built={OPENERS}", "--early-chests=3"],
    "warden_mods2_more": ["--starter=warden", f"--built={OPENERS}", "--early-chests=3"],
    "planner_warden": ["--player=planner", "--starter=warden"],
    "planner_warden_mods2_more": ["--player=planner", "--starter=warden", f"--built={OPENERS}", "--early-chests=3"],
    "reader": ["--player=reader"],
    "reader_mods2_more": ["--player=reader", f"--built={OPENERS}", "--early-chests=3"],
    "reader_tame_more": ["--player=reader", f"--built={TAME}", "--early-chests=3"],
    "tame_more": [f"--built={TAME}", "--early-chests=3"],
    "planner_tame_more": ["--player=planner", f"--built={TAME}", "--early-chests=3"],
    "reader_marksman": ["--player=reader", "--starter=marksman"],
    "reader_stormcaller": ["--player=reader", "--starter=stormcaller"],
    "reader_warden": ["--player=reader", "--starter=warden"],
    "reader_more": ["--player=reader", "--early-chests=3"],
    "reader_mods_more": ["--player=reader", f"--built={PLAIN}", "--early-chests=3"],
    "reader_few_more": ["--player=reader", f"--built={FEW}", "--early-chests=3"],
    "reader_few_tame_more": ["--player=reader", f"--built={FEW_TAME}", "--early-chests=3"],
    "planner_few_more": ["--player=planner", f"--built={FEW}", "--early-chests=3"],
    "planner_few_tame_more": ["--player=planner", f"--built={FEW_TAME}", "--early-chests=3"],
    "reader_marksman_few_more": ["--player=reader", "--starter=marksman", f"--built={FEW}", "--early-chests=3"],
    "reader_marksman_few_tame_more": ["--player=reader", "--starter=marksman", f"--built={FEW_TAME}", "--early-chests=3"],
    "reader_stormcaller_few_more": ["--player=reader", "--starter=stormcaller", f"--built={FEW}", "--early-chests=3"],
    "reader_stormcaller_few_tame_more": ["--player=reader", "--starter=stormcaller", f"--built={FEW_TAME}", "--early-chests=3"],
    "reader_warden_few_more": ["--player=reader", "--starter=warden", f"--built={FEW}", "--early-chests=3"],
    "reader_warden_few_tame_more": ["--player=reader", "--starter=warden", f"--built={FEW_TAME}", "--early-chests=3"],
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
    # Folk at the mini boss and a sure pile of Runedust early in every run. 15 is the price of a tome's first rank; `_cheapest`
    # spends as the beginner does, the others on the tome alone.
    "early": ["--early-dust=15"],
    "early_cheapest": ["--trial=cages,tome_first", "--early-dust=15"],
    "early_half": ["--trial=cages,tome_first", "--early-dust=8", "--spend=tome"],
    "early_tome": ["--trial=cages,tome_first", "--early-dust=15", "--spend=tome"],
    "early_double": ["--trial=cages,tome_first", "--early-dust=30", "--spend=tome"],
    "together": ["--trial=cages,tome_first,rested,unchallenged", "--early-dust=15", "--spend=tome"],
    "together_never": ["--trial=cages,tome_first,rested,unchallenged", "--early-dust=15", "--spend=none"],
    "together_warden": ["--trial=cages,tome_first,rested,unchallenged", "--early-dust=15", "--spend=tome", "--starter=warden"],
}

# A climb: run after run of one save with the handful of plain modifiers there from the start, by what a wizard starts with
# and what an upgrade's ranks give. `climb_<name>` is played by the one who reads the numbers, `novice_climb_<name>` by the
# beginner.
CLIMBS = {
    "base": [],
    "health125": ["--health=125"],
    "health150": ["--health=150"],
    "ranks15": [f"--ranks={tome(1500)}"],
    "ranks20": [f"--ranks={tome(2000)}"],
    "health125_ranks15": ["--health=125", f"--ranks={tome(1500)}"],
    "health125_ranks20": ["--health=125", f"--ranks={tome(2000)}"],
    "vitality20": ["--ranks=vitality:2000"],
    "might20": ["--ranks=might:2000"],
    "focus20": ["--ranks=focus:2000"],
    "stride20": ["--ranks=stride:2000"],
    # Starting weak and made strong by the ranks of health: 50 to 150, 75 to 150, 100 to 175.
    "from50": ["--health=50", "--ranks=vitality:5000/5000/10000"],
    "from75": ["--health=75", "--ranks=vitality:3333"],
    "from100": ["--ranks=vitality:2500"],
    # From 50 with a way out: the first rank for 5 at the Runekeeper, and 4 Runedust in a run's first cleared room.
    "from50_sold": ["--health=50", "--ranks=vitality:5000/5000/10000", "--first-rank=vitality:5", "--early-dust=4"],
}
# The game before the handful and the first fights' chests of cards.
ARMS["climb_before"] = ["--player=reader", "--early-chests=0"]
ARMS["novice_climb_before"] = ["--early-chests=0"]
for name, trial in CLIMBS.items():
    ARMS[f"climb_{name}"] = ["--player=reader", f"--built={PLAIN}", *trial]
    ARMS[f"novice_climb_{name}"] = [f"--built={PLAIN}", *trial]
# docs/milestones/start-health.md: the same climbs by one who buys the ranks of health first, then the tome's others, and
# saves for them. (By price alone a second rank of health comes after the first of all four.)
HEALTH_FIRST = ["--spend=tome", "--first=vitality,might,focus,stride"]
for name, trial in CLIMBS.items():
    ARMS[f"health_{name}"] = [*ARMS[f"climb_{name}"], *HEALTH_FIRST]
    ARMS[f"novice_health_{name}"] = [*ARMS[f"novice_climb_{name}"], *HEALTH_FIRST]
# What each stat is worth by itself: a first run of a save that owns the tome, its ranks giving this much of each in all
# three together (a stat left out: next to nothing, 1 basis point a rank), from this much health.
STATS = ("vitality", "might", "focus", "stride")
WORTH = {
    "none": {},
    "health50": {"health": 50},
    "health75": {"health": 75},
    "health150": {"health": 150},
    "health175": {"health": 175},
    "might30": {"might": 1000},
    "might60": {"might": 2000},
    "focus30": {"focus": 1000},
    "stride30": {"stride": 1000},
    "top_base": {"vitality": 1000, "might": 1000, "focus": 1000, "stride": 1000},
    "top_from50": {"vitality": 1667, "might": 1000, "focus": 1000, "stride": 1000},
    "top_from100": {"vitality": 2500, "might": 1000, "focus": 1000, "stride": 1000},
    "top_ranks20": {"vitality": 2000, "might": 2000, "focus": 2000, "stride": 2000},
}
for name, gives in WORTH.items():
    ARMS[f"worth_{name}"] = [*ARMS["climb_base"], "--owned=tome", f"--health={gives.get('health', 100)}", "--ranks=" + ",".join(f"{stat}:{gives.get(stat, 1)}" for stat in STATS)]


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
    for arm in args.arms:
        ARMS[arm] = [*ARMS[arm], *args.also]
    return play_arms(args, pathlib.Path(args.out), args.arms, saves_of(args.saves), args.runs)


def first(args: argparse.Namespace) -> int:
    """The beginner's first runs, and what they came to in a few lines. A folder of its own each time: a game changed since
    would otherwise be told by the runs of the one before."""
    # Before the long bench, so a folder mistyped is not found out after it.
    against = first_runs(pathlib.Path(args.against)) if args.against else []
    if args.against and not against:
        print(f"no first runs of the beginner in {args.against}")
        return 1
    out = pathlib.Path(args.out) if args.out else REPO / "build/first_playthrough" / time.strftime("%Y%m%d-%H%M%S")
    wrong = play_arms(args, out, ["novice"], list(range(1, args.count + 1)), 1)
    lines = first_runs(out)
    if lines:
        print(tables.first_runs_told(lines, against))
    print(f"kept in {out}")
    return wrong


def first_runs(folder: pathlib.Path) -> list[dict]:
    return tables.of_run(read_lines(folder / "novice.jsonl"), 1)


def play_arms(args: argparse.Namespace, out: pathlib.Path, arms: list[str], saves: list[int], runs: int) -> int:
    (out / "logs").mkdir(parents=True, exist_ok=True)
    # Save by save over the arms, so a bench stopped early has as many of each.
    todo = [(arm, save) for save in saves for arm in arms if save in missing(out, arm, [save], runs)]
    lock = threading.Lock()
    wrong = 0
    with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
        for why in pool.map(lambda job: play_save(args.godot, out, job[0], job[1], runs, lock), todo):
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
    plays.add_argument("--also", action="append", default=[], help="one more switch for every arm named, as --also=--health=130 (several are fine; a folder of its own, since a row says only its arm)")
    plays.set_defaults(run=play)
    firsts = does.add_parser("first")
    firsts.add_argument("count", nargs="?", type=int, default=32, help="how many saves (1 to N)")
    firsts.add_argument("--out", default="", help="where its runs are kept; a new folder in build/ when left out")
    firsts.add_argument("--against", default="", help="the folder an earlier `first` kept its runs in")
    firsts.set_defaults(run=first)
    for each in (plays, firsts):
        each.add_argument("--jobs", type=int, default=JOBS)
        each.add_argument("--godot", default=str(next(iter(sorted((REPO / "build/godot").glob("Godot_*x86_64"))), "godot")))
    args = parser.parse_args()
    return args.run(args)


if __name__ == "__main__":
    sys.exit(main())
