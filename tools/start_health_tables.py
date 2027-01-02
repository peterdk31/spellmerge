#!/usr/bin/env python3
"""The tables of docs/milestones/start-health.md from climbs that tools/first_playthrough.py played.

    tools/start_health_tables.py DIR [--base health_base] [--saves 6]

Only the saves every row has played through are told (at most the first `--saves` of them), so the rows stand on the same
maps; a difference is save by save with its 95% range, and one whose range holds 0 is none that can be told.
"""

from __future__ import annotations

import argparse
import pathlib
import statistics

import first_playthrough_tables as tables

TOME = ("vitality", "might", "focus", "stride")
BLOWS = (50, 75, 100)
# Blows this close together (seconds) are one mistake to the player.
AT_ONCE = 0.5
EARLY = 4


def shared(arms: dict[str, list[dict]], most: int = 0) -> dict[str, list[dict]]:
    """Every row's lines of the saves all rows have played as many runs of."""
    last = max(line["run_number"] for lines in arms.values() for line in lines)
    whole = [{line["save"] for line in lines if line["run_number"] == last} for lines in arms.values()]
    saves = sorted(set.intersection(*whole))
    saves = saves[:most] if most else saves
    return {arm: [line for line in lines if line["save"] in saves] for arm, lines in arms.items()}


def first_ranks(lines: list[dict], ids: tuple[str, ...] = TOME) -> dict[int, int]:
    """By save: the run before which the first rank of `ids` was bought (a save without one is left out)."""
    found: dict[int, int] = {}
    for line in lines:
        if any(row in ids and why == "" for _, row, _, why in line["bought"]):
            found[line["save"]] = min(line["run_number"], found.get(line["save"], line["run_number"]))
    return found


def ranks_at(lines: list[dict], run: int, entry: str) -> float:
    """The mean ranks of `entry` a save has in its run `run`."""
    return statistics.fmean(line["save_after_hub"].get("ranks", {}).get(entry, 0) for line in tables.of_run(lines, run))


def grew(lines: list[dict], runs: range) -> list[float]:
    """Each save's mean of `runs` less its first run."""
    return tables.paired(tables.of_run(lines, *runs), tables.of_run(lines, 1), tables.depth)


def climbs(arms: dict[str, list[dict]], base: str) -> str:
    last = max(line["run_number"] for line in arms[base])
    late = range(last // 2 + 1, last + 1)
    rows = []
    for arm, lines in arms.items():
        runs = [tables.of_run(lines, run) for run in range(1, last + 1)]
        less = [] if arm == base else tables.paired(tables.of_run(lines, *late), tables.of_run(arms[base], *late), tables.depth)
        rows.append([arm, *(f"{statistics.fmean(map(tables.depth, found)):.1f} / {statistics.median(map(tables.depth, found)):.0f}" for found in runs),
                     tables.said(grew(lines, late)), tables.said(tables.climb(lines), 2), tables.said(less)])
    return tables.table(["Row", *(f"Run {run}" for run in range(1, last + 1)), f"Runs {late[0]} to {last} over run 1", "Further a run", f"Runs {late[0]} to {last} against {base}"], rows)


def upgrades(arms: dict[str, list[dict]]) -> str:
    rows = []
    for arm, lines in arms.items():
        saves = {line["save"] for line in lines}
        last = max(line["run_number"] for line in lines)
        first = first_ranks(lines)
        wins = tables.first_wins(lines)
        rows.append([arm, str(len(saves)), f"{statistics.median(first.values()):.0f}" if first else "-",
                     f"{100 * sum(first.get(save, last + 1) > EARLY + 1 for save in saves) / len(saves):.0f}%",
                     " / ".join(f"{ranks_at(lines, run, 'vitality'):.1f}" for run in (3, 5, last)),
                     " / ".join(f"{statistics.fmean(line['began_with'].get('most_health', 0) for line in tables.of_run(lines, run)):.0f}" for run in (1, 3, 5, last)),
                     f"{sum(line['dust'] for line in lines) / len(lines):.0f}", f"{len(wins)}" + (f" (run {', '.join(map(str, wins))})" if wins else ""),
                     tables.said([tables.minutes(line) for line in tables.whole(lines)]), tables.percent(tables.of_run(lines, 1), lambda line: float(line["depth"] < 6))])
    return tables.table(["Row", "Saves", "First rank before run (median)", f"No rank after {EARLY} runs", "Health ranks in run 3 / 5 / last", "Health at the start of run 1 / 3 / 5 / last", "Runedust a run", "Saves past the Old Broom", "Minutes a run", "First runs over before the mini boss's row"], rows)


def bursts(line: dict, place: int = 1) -> list[tuple[float, float]]:
    """A run's blows in its first `place` places as [the blow, all it lost within AT_ONCE from it]."""
    if line["place"] > place:
        return []
    hits = [(blow[0], blow[2]) for blow in line["blows"]]
    return [(amount, sum(other for when, other in hits[at:] if when - since <= AT_ONCE)) for at, (since, amount) in enumerate(hits)]


def blows(lines: list[dict]) -> str:
    """What one blow, and one mistake, take in the first place. A killing blow is told as no more than the health there was."""
    found = [bursts(line) for line in lines]
    every = [hit for run in found for hit in run]
    if not every:
        return "-"
    rows = [["Runs, blows", f"{len([run for run in found if run])}, {len(every)}", ""], ["The hardest", f"{max(one for one, _ in every):.0f}", f"{max(both for _, both in every):.0f}"]]
    for hard in BLOWS:
        rows.append([f"{hard} or more", str(sum(one >= hard for one, _ in every)), f"in {sum(any(both >= hard for _, both in run) for run in found)} runs"])
    return tables.table(["First place only", "One blow", f"All within {AT_ONCE} s"], rows)


def report(folder: pathlib.Path, base: str, most: int) -> str:
    arms = tables.read(folder)
    arms = {base: arms.pop(base), **arms}
    arms = shared(arms, most)
    return "\n\n".join(["Rooms cleared, mean / median", climbs(arms, base), upgrades(arms), blows(arms[base])])


if __name__ == "__main__":
    asked = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    asked.add_argument("folder", type=pathlib.Path)
    asked.add_argument("--base", default="health_base")
    asked.add_argument("--saves", type=int, default=0)
    args = asked.parse_args()
    print(report(args.folder, args.base, args.saves))
