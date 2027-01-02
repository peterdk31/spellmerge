#!/usr/bin/env python3
"""The tables of docs/milestones/first-playthrough.md from what tools/first_playthrough.py played.

    tools/first_playthrough_tables.py DIR

Depth is the fights and breathers behind a run as it ended: a place of the chamber run is twelve rows deep, its boss the
last. Means have a 95% range from drawing the SAVES again at random (a save's runs are not independent of one another), and
two ways of playing are compared save by save, as the same save meets the same maps in both.
"""

from __future__ import annotations

import collections
import json
import pathlib
import random
import statistics
import sys
from collections.abc import Callable, Iterable

Line = dict
Value = Callable[[Line], float]
DRAWS = 2000
ROWS_A_PLACE = 12
BOSS_ROW = ROWS_A_PLACE - 1
FIRST_BOSS = "old_broom"
# What the record calls a blow with no foe behind it: a fall or the burn of one gone, and a slain foe's soul.
NAMES = {"nobody": "a fall", "nobody (burn)": "a burn", "?": "a soul", "? (burn)": "a soul (burn)", "itself": "its own spells", "itself (burn)": "its own spells (burn)"}


def depth(line: Line) -> float:
    return float(line["depth"])


def minutes(line: Line) -> float:
    return line["seconds"] / 60.0


def whole(lines: Iterable[Line]) -> list[Line]:
    """The runs that ended by themselves: a bot caught in a stand-off with the last foe says nothing of a run's length."""
    return [line for line in lines if line["outcome"] != "stuck"]


def passed_place(line: Line) -> float:
    """1 when the run left its first place."""
    return 1.0 if line["depth"] > BOSS_ROW else 0.0


def met_boss(line: Line) -> float:
    return 1.0 if line["depth"] >= BOSS_ROW else 0.0


def spread(values: list[float], draws: int = DRAWS) -> tuple[float, float, float]:
    """The mean and its 95% range (the values drawn again with replacement; the same each time)."""
    dice = random.Random(1)
    means = sorted(statistics.fmean(dice.choices(values, k=len(values))) for _ in range(draws))
    return statistics.fmean(values), means[int(draws * 0.025)], means[int(draws * 0.975)]


def said(values: list[float], digits: int = 1) -> str:
    if not values:
        return "-"
    return "{:.{d}f} ({:.{d}f} to {:.{d}f})".format(*spread(values), d=digits)


def by_save(lines: Iterable[Line], value: Value) -> dict[int, float]:
    """Each save's mean of `value`."""
    found: dict[int, list[float]] = collections.defaultdict(list)
    for line in lines:
        found[line["save"]].append(value(line))
    return {save: statistics.fmean(values) for save, values in found.items()}


def paired(one: Iterable[Line], other: Iterable[Line], value: Value) -> list[float]:
    """`one` less `other`, a number for each save both played."""
    first, second = by_save(one, value), by_save(other, value)
    return [first[save] - second[save] for save in sorted(first.keys() & second.keys())]


def climb(lines: Iterable[Line], value: Value = depth) -> list[float]:
    """Each save's slope of `value` over its runs: how much further a run goes than the one before."""
    found: dict[int, list[Line]] = collections.defaultdict(list)
    for line in lines:
        found[line["save"]].append(line)
    return [statistics.linear_regression([line["run_number"] for line in runs], [value(line) for line in runs]).slope for _, runs in sorted(found.items()) if len(runs) > 1]


def first_runs_told(lines: list[Line], against: list[Line]) -> str:
    """The rooms cleared in these first runs with their spread, and against others of the same saves."""
    depths = [depth(line) for line in lines]
    low, middle, high = statistics.quantiles(depths, n=4, method="inclusive") if len(depths) > 1 else depths * 3
    told = [f"Rooms cleared in a first run, {len(lines)} saves: {said(depths)}",
            f"  half of the runs between {low:.1f} and {high:.1f}, the middle one {middle:.1f}, the shortest {min(depths):.0f}, the longest {max(depths):.0f}",
            f"  met the first boss {percent(lines, met_boss)}, left the first place {percent(lines, passed_place)}, a run {said([minutes(line) for line in whole(lines)])} minutes"]
    gaps = paired(lines, against, depth)
    if gaps:
        told.append(f"Against the other folder, {len(gaps)} saves in both: {said(gaps)} rooms further")
    return "\n".join(told)


def table(head: list[str], rows: Iterable[list[str]]) -> str:
    return "\n".join(["| " + " | ".join(head) + " |", "|" + " --- |" * len(head), *("| " + " | ".join(row) + " |" for row in rows)])


def percent(lines: list[Line], value: Value) -> str:
    return f"{100 * statistics.fmean(value(line) for line in lines):.0f}%"


def most(names: Iterable[str], count: int = 3) -> str:
    return ", ".join(f"{name} {times}" for name, times in collections.Counter(names).most_common(count))


def of_run(lines: Iterable[Line], *runs: int) -> list[Line]:
    return [line for line in lines if line["run_number"] in runs]


def by_run(lines: list[Line]) -> str:
    rows = []
    for run in sorted({line["run_number"] for line in lines}):
        found = of_run(lines, run)
        rows.append([str(run), str(len(found)), said([depth(line) for line in found]), percent(found, met_boss), percent(found, passed_place), said([minutes(line) for line in whole(found)]), said([float(line["dust"]) for line in found]), said([float(line["heartwood"]) for line in found]), most(line["ended_in"].get("kind", "") for line in found)])
    return table(["Run", "Saves", "Depth", "Met the first boss", "Left the first place", "Minutes", "Runedust taken", "Heartwood", "Ended in"], rows)


def arms_table(arms: dict[str, list[Line]], runs: tuple[int, ...], against: str) -> str:
    rows = []
    for arm, lines in arms.items():
        found = of_run(lines, *runs)
        if found:
            less = paired(found, of_run(arms.get(against, []), *runs), depth) if arm != against else []
            rows.append([arm, str(len(found)), said(list(by_save(found, depth).values())), percent(found, met_boss), percent(found, passed_place), said([minutes(line) for line in whole(found)]), f"{60 * sum(line['hits'] for line in found) / sum(line['seconds'] for line in found):.1f}", said(less)])
    return table(["Arm", "Runs", "Depth", "Met the first boss", "Left the first place", "Minutes", "Hurt a minute", f"Depth against {against}, save by save"], rows)


def firsts(lines: list[Line]) -> str:
    """When, in minutes of the first run, each new thing came first."""
    rows = []
    for what in ("card", "staff", "relic", "sigil", "chamber_mini_boss", "boss", "blueprint", "folk"):
        # A boss is a room's; the rest is what was found.
        seen = [[new[0] for new in line["news"] if new[1] == what != "boss"] + [room[0] for room in line["rooms"] if room[2] == what] for line in lines]
        when = [min(times) / 60.0 for times in seen if times]
        rows.append([what, f"{len(when)} of {len(lines)}", f"{statistics.median(when):.1f}" if when else "-"])
    gaps = [longest_gap(line) / 60.0 for line in lines]
    rows.append(["longest stretch with nothing new", f"{len(lines)} of {len(lines)}", f"{statistics.median(gaps):.1f} (longest {max(gaps):.1f})"])
    return table(["First", "First runs that had it", "Minutes in (median)"], rows)


def longest_gap(line: Line) -> float:
    """The most seconds of a run with no new thing found, met or rescued."""
    times = [0.0, *sorted(new[0] for new in line["news"]), line["seconds"]]
    return max(late - early for early, late in zip(times, times[1:]))


def hurt(lines: list[Line], count: int = 12) -> str:
    lost: collections.Counter[str] = collections.Counter()
    last: collections.Counter[str] = collections.Counter(NAMES.get(line["ended_by"], line["ended_by"]) for line in lines)
    for line in lines:
        # The rooms' own tallies: the run's `hurt_by` names only the most of them.
        for room in line["toll"]:
            for name, amount in room["by"].items():
                lost[NAMES.get(name, name)] += amount
    total = sum(lost.values()) or 1
    return table(["By", "Share of the health lost", "Runs it ended"], [[name, f"{100 * amount / total:.0f}%", str(last[name])] for name, amount in lost.most_common(count)])


def doors(lines: list[Line]) -> str:
    """What a room of each kind cost and how many of the runs that entered it ended there."""
    took: dict[str, list[float]] = collections.defaultdict(list)
    ended: collections.Counter[str] = collections.Counter()
    for line in lines:
        rooms = line["rooms"]
        for room, after in zip(rooms, [*rooms[1:], None]):
            took[room[2]].append(room[4] - (after[4] if after else 0.0))
            ended[room[2]] += after is None
    return table(["Room", "Entered", "Health it cost (share)", "Ended there"], [[kind, str(len(costs)), f"{statistics.fmean(costs):.2f}", f"{100 * ended[kind] / len(costs):.0f}%"] for kind, costs in sorted(took.items(), key=lambda entry: -len(entry[1]))])


def deaths(lines: list[Line]) -> str:
    """Whether a lost run died of its last fight alone or of what it had lost before, and what had mended it."""
    lost = [line for line in lines if line["outcome"] == "lost" and line.get("toll")]
    if not lost:
        return "-"
    came = [line["rooms"][-1][4] for line in lost]
    fights = [(line, sum(line["toll"][-1]["by"].values())) for line in lost]
    fought = [room["lost"] for line in lost for room in line["toll"][:-1] if room["lost"] > 0]
    attacks = [max(line["held"]["staffs"], key=lambda staff: staff["shows"]) for line in lost]
    shops = [room for line in lines for room in line["rooms"] if room[2] == "shop"]
    return table(["Of the lost runs", ""], [
        ["Health share coming into the last room (mean)", f"{statistics.fmean(came):.2f}"],
        ["Came into it with less than half", f"{100 * statistics.fmean(share < 0.5 for share in came):.0f}%"],
        ["Came into it with nine tenths or more", f"{100 * statistics.fmean(share >= 0.9 for share in came):.0f}%"],
        ["Health lost in the last room (mean)", f"{statistics.fmean(amount for _, amount in fights):.0f}"],
        ["Health lost in a fight it lived through (mean)", f"{statistics.fmean(fought):.0f}" if fought else "-"],
        ["Health mended in the whole run (mean)", f"{statistics.fmean(sum(room['mended'] for room in line['toll']) for line in lost):.0f}"],
        ["Runs nothing ever mended", f"{100 * statistics.fmean(sum(room['mended'] for room in line['toll']) < 1 for line in lost):.0f}%"],
        ["Runs that passed a shop", f"{100 * statistics.fmean(any(room[2] == 'shop' for room in line['rooms']) for line in lost):.0f}%"],
        ["Coins on coming into a shop (mean)", f"{statistics.fmean(room[5] for room in shops):.0f}" if shops else "-"],
        ["Cards on the staff that attacks at the end, and its slots (mean)", f"{statistics.fmean(len(staff['cards']) for staff in attacks):.1f} of {statistics.fmean(staff['slots'] for staff in attacks):.1f}"],
    ])


def bought(lines: list[Line]) -> str:
    rows: dict[str, list[int]] = collections.defaultdict(list)
    for line in lines:
        for place, row, _price, why in line["bought"]:
            if why == "":
                rows[f"{place}: {row}"].append(line["run_number"])
    saves = len({line["save"] for line in lines})
    return table(["Bought", "Times a save", "Before run (median)"], [[name, f"{len(runs) / saves:.2f}", f"{statistics.median(runs):.0f}"] for name, runs in sorted(rows.items(), key=lambda entry: -len(entry[1]))])


def unused(lines: list[Line]) -> str:
    return table(["Left at the end", "Mean", "Runs with any"], [[name, f"{statistics.fmean(line['held'].get(key, 0) for line in lines):.1f}", percent(lines, lambda line: float(line["held"].get(key, 0) > 0))] for name, key in (("coins", "coins"), ("cards in the bag", "cards_unused"), ("staffs in the bag", "staffs_unused"), ("sigils", "sigils_unused"), ("potions", "potions"))])


def series(name: str, spends: list[Line], keeps: list[Line]) -> list[tuple[str, str]]:
    """Run by run, and against the same saves that never spend."""
    parts = [(f"Run by run, {name}", by_run(spends))] if spends else []
    if spends and keeps:
        later = {line["run_number"] for line in spends} & {line["run_number"] for line in keeps} - {1}
        less = {what: said(paired(of_run(spends, *later), of_run(keeps, *later), value), 2) for what, value in (("rooms", depth), ("of them meet the first boss", met_boss), ("of them leave the first place", passed_place))}
        parts.extend([
            (f"Run by run, {name}, never spending", by_run(keeps)),
            (f"How much further each run goes than the one before, {name}", f"spending {said(climb(spends), 2)}, never spending {said(climb(keeps), 2)}"),
            (f"Spending against never spending, {name}, from the second run on", ", ".join(f"{text} {what}" for what, text in less.items())),
        ])
    return parts


def whole_saves(arms: dict[str, list[Line]], against: str = "novice") -> str:
    """Every arm played more than one run deep: all its runs, and save by save against `against`."""
    rows = []
    for arm, lines in arms.items():
        if max((line["run_number"] for line in lines), default=1) < 2:
            continue
        saves = {line["save"] for line in lines}
        less = said(paired(lines, arms.get(against, []), depth), 2) if arm != against else "-"
        freed = [[line["run_number"] for line in lines if line["save"] == save and line["folk"]] for save in saves]
        first = [min(runs) for runs in freed if runs]
        rows.append([arm, str(len(saves)), said(list(by_save(lines, depth).values())), less, said(climb(lines), 2), percent(lines, met_boss), percent(lines, passed_place), f"{sum(line['dust'] for line in lines) / len(saves):.0f}", f"{sum(map(len, freed)) / len(saves):.1f}", f"{len(first)} of {len(saves)}" + (f" (run {statistics.median(first):.0f})" if first else "")])
    return table(["Arm", "Saves", "Depth, all runs", f"Against {against}", "Further a run", "Met the first boss", "Left the first place", "Runedust a save", "Folk a save", "Saves that freed one (first, median)"], rows) if rows else "-"


def first_wins(lines: list[Line], boss: str = FIRST_BOSS) -> list[int]:
    """The run in which each save that ever beat `boss` first did."""
    found: dict[int, int] = {}
    for line in lines:
        if boss in line["beaten"]:
            found[line["save"]] = min(line["run_number"], found.get(line["save"], line["run_number"]))
    return sorted(found.values())


def curves(arms: dict[str, list[Line]], against: str = "novice") -> str:
    """The mean depth of each run, an arm a row; its later half of runs against the same runs of `against`; and when the first boss first fell."""
    deep = {arm: lines for arm, lines in arms.items() if max((line["run_number"] for line in lines), default=1) > 1}
    if not deep:
        return "-"
    last = max(line["run_number"] for lines in deep.values() for line in lines)
    late = range(last // 2 + 1, last + 1)
    rows = []
    for arm, lines in deep.items():
        means = [[depth(line) for line in of_run(lines, run)] for run in range(1, last + 1)]
        wins = first_wins(lines)
        rows.append([arm, *(f"{statistics.fmean(found):.1f}" if found else "-" for found in means), said(climb(lines), 2), "-" if arm == against else said(paired(of_run(lines, *late), of_run(arms.get(against, []), *late), depth)), f"{len(wins)} of {len({line['save'] for line in lines})}" + (f" (run {', '.join(map(str, wins))})" if wins else "")])
    return table(["Arm", *(f"Run {run}" for run in range(1, last + 1)), "Further a run", f"Runs {late[0]} to {late[-1]} against {against}", "Saves that beat the first boss"], rows)


def report(arms: dict[str, list[Line]]) -> str:
    novice = arms.get("novice", [])
    parts = []
    for spends, keeps in (("novice", "never"), ("warden", "warden_never")):
        parts.extend(series(spends, arms.get(spends, []), arms.get(keeps, [])))
    parts.append(("The curves", curves(arms)))
    parts.append(("Whole saves", whole_saves(arms)))
    parts.append(("First runs", arms_table(arms, (1,), "novice")))
    first = of_run(novice, 1)
    if not first:
        return "\n\n".join(f"## {title}\n\n{text}" for title, text in parts)
    parts.extend([("What a first run is like", firsts(first)), ("What hurts in a first run", hurt(first)), ("What it died of", deaths(novice)), ("Rooms of every run", doors(novice)), ("Bought", bought(novice)), ("Left unused", unused(novice))])
    return "\n\n".join(f"## {title}\n\n{text}" for title, text in parts)


def read(folder: pathlib.Path) -> dict[str, list[Line]]:
    return {path.stem: [json.loads(line) for line in path.read_text().splitlines()] for path in sorted(folder.glob("*.jsonl"))}


if __name__ == "__main__":
    print(report(read(pathlib.Path(sys.argv[1]))))
