# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The web build's frame budget: what a frame may cost, and whether an exported build holds it.

  tools/web_budget.py build/web                          every row of BUDGETS, RUNS times
  tools/web_budget.py build/web --only "1p near web" --runs 1

Plays the rows of BUDGETS (of the shipped benchmark's web rows, bench/README.md; `ci/build/build.sh
--web` makes build/web) in a real Chrome: the hub, a run's first room, a large room with nobody to fight,
the common fight (12 foes), four players apart, each in a fight, four together at each of two mini bosses, four together on the beach, four together in the castle gardens and against the gardens' own foes, four on the castle's roof with the Lightning Rod, four with the Shears in two, four
in the wizard's room with the Favourite undone, and four in the castle's Corridor, Kitchen, Wax Room, Post Room and Library and under its table, four fighting
round burning oil, and four at the wizard himself in his night and at the end of it, at the Old Broom in its last phase, and at the Snuffer in its round. It says, a row, each beside its budget:

- the main thread's time a frame, the median and the 95th percentile of the page's whole frame callback
  (the engine and GDScript, without the benchmark's own bots, whose share is named beside it; the
  simulation runs on a thread of its own beside it, and is in it only as far as the frame waits for it);
- the same time's mean over the row's worst second (SECOND_FRAMES in a row): a boss's blow, say, which the
  median never shows (only the Spade's and the Rake's rows have a budget for it);
- the simulation's time a tick, on whichever thread, with the copies it writes the views at its end: a late
  frame carries two or three ticks and waits for all but the last, which this benchmark, one tick a frame,
  never does (bench/README.md);
- the WebGL draw calls a frame.

The exit code is 1 when a row is over, was not measured, or the game wrote an error while it played. A
row played RUNS times gives the median of its runs: one run alone differs by a tenth and more. Every row
and run has a page of its own: a row played after others in one page is not the same row (four players
made 227 draw calls a frame after four other rows, 313 alone).

**The drawing itself is left out** (`PROBE`): a machine without a GPU draws WebGL in software, on the
very cores the game runs on, so the draws are counted and not made, and neither are the clears and copies.
The one draw made is a texture's as it is read back (the game reads its art's pixels so). What is left is the processor's side, which such a machine can tell; a screen's fill is told by
`--census` (bench/README.md), not here.

The draw calls are the same on every machine. The times are this kind of machine's (BUDGETS): compare
two builds on one machine, one after the other, with nothing else running.

Needs Chrome or Chromium on the PATH (or CHROME=path), as tools/web_profile.py does; as root also CI=1
(no sandbox).
"""

from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import statistics
import sys
import tempfile
import time
from dataclasses import dataclass
from pathlib import Path

import web_profile

websmoke = web_profile.websmoke

RUNS: int = 3
## The menu's button that starts what `--benchmark` asked for: heard at READY, SETTLE_SECONDS later.
READY: str = "main menu ready"
SETTLE_SECONDS: float = 2.0
START_KEYS: tuple[str, ...] = ("Down", "Down", "Down", "Enter")
## The benchmark's own lines: a row's measuring begins and ends (heard in the page as they are written,
## `PROBE`), its bots' thinking in each of its frames, its ticks' parts with their whole, a split that was
## not one, all is done.
MEASURING: str = " measuring"
MEASURED: str = " frame:"
BOTS: re.Pattern[str] = re.compile(r" bots thinking \(us by drawn frame\): ([\d ]*)$")
TICK: re.Pattern[str] = re.compile(r" tick parts \(ms a tick over \d+ ticks, total ([\d.]+)\)")
NOT_SPLIT: str = "the wizards stood apart but"
DONE: str = "BENCHMARK DONE"
## A note under its closing table: something went wrong, but for the one that a row was drawn slowly.
NOTE: str = "Note: "
SLOW_NOTE: str = "Note: Speed is"
## An error of the game's on the console's error channel, which carries its warnings too, and a line of the
## page's own as its service worker sets up.
ERROR: str = "ERROR:"
## The fewest frames a row is told by (it measures ten seconds of game, 600 frames).
MIN_FRAMES: int = 300
## The frames of a second of the game: the benchmark steps one tick a frame.
SECOND_FRAMES: int = 60


@dataclass(frozen=True)
class Cost:
    """A frame's cost: the main thread's median and 95th percentile (ms), a tick's (ms; its steps and the views'
    copies), its draw calls, and the main thread's mean over the worst second (ms; a budget may leave it out)."""

    median_ms: float
    p95_ms: float
    tick_ms: float
    draws: float
    worst_second_ms: float = math.inf


## By row: what a frame may cost. Set 2026-12-24 on a 4-core cloud machine: about 15% over the slowest set
## of three runs seen that night for one build, and 10% over the draw calls. That machine's speed drifts:
## one build's hub took 6.8 ms in one set and 9.3 in another. So a time over its budget is a large slip, and
## a small one is told only by playing two builds in turn. Lowered as a change makes a row cheaper; raised
## only with the reason. Later that day the bots' share was taken out of the frames, and out of the rows whose
## bots fight (the median of three runs, median and p95): 1.0 and 1.2 ms of one player's, 3.3 and 6.6 of four
## apart, 2.0 and 2.3 at the Spade (2.2 of its worst second), 5.1 and 6.0 on the beach.
## The four apart were set anew that night on a map of their own (bench/play_frames_runner.gd,
## `FOUR_ROOMS`), by the slower of two sets of three: 48.0 / 68.9 ms, 22.2 a tick, 251 draws.
## The gardens' four foes (2026-12-25): about 15% over the slowest of four runs, 51.0 / 76.4 ms, 22.3 a
## tick, 271 draws (the fastest: 42.4 / 68.8, 18.9). Its draws were set anew 2026-12-26, 10% over the 339 that
## main draws since the gardens' new look draws its foes brighter in the dark (`body_lift`, 35 more); its times are
## as they were.
## The gardens' row (2026-12-25) is set by one set of three: 26.1 / 42.1 ms, 9.8 a tick, 162 draws, the beach
## 27.6 / 41.4, 12.0, 244 beside it.
## The Shears in two was set 2026-12-25 from one set of three: 20.1 / 29.4 ms, 6.1 a tick, 120 draws; 30% over its
## times, for the drift above, and 20% over its draws.
## The castle's Corridor and Kitchen (2026-12-26, every candle lit) are about 15% over the slowest of three sets, and 10
## to 13% over their draws: 32.3 / 46.8 ms, 13.2 a tick, 171 draws and 33.1 / 49.4, 13.0, 187 (the fastest sets: 27.1 /
## 39.9, 11.2 and 28.3 / 42.6, 10.8), the gardens' row 27.4 / 40.8, 9.9 beside them. They have twice its foes, and
## the game's step is their largest cost: with the motes, the light or the props off a frame took 28 to 29 ms, not 31.
## Two rows' draws were set anew 2026-12-26, 9% over what they take; their times are as they were. The start row's
## came down, 52 since a puzzle's board is drawn from one page (gameplay/feel/puzzle_looks.gd; 77 before). The four
## apart's went up, 288: since the 251 above, the statuses on bodies (about 14, once only the views that see one draw
## it), the spell lights (14), and a lamp's halo and the long shades (one each a view).
## The Wax Room and the Post Room (2026-12-26) cost what those two do, beside them on one machine, so they have the
## Corridor's times, and 13% over their own draws (166 and 171).
## Under the Table and the Library (2026-12-26) are 15% over the slower of two sets of three, and 10% over their draws:
## 31.8 / 48.3 ms, 12.4 a tick (184 draws, its floor unbaked by a mistake since mended) and 29.9 / 46.0, 12.5, 164 draws; the
## faster sets 29.2 / 46.6, 11.7, 178 draws and 25.3 / 38.6, 10.8, and the Corridor 30.9 / 45.9, 12.3 and the Kitchen 29.1 / 44.1, 11.5 that day.
## The Snuffer in its round (2026-12-27) is 30% over the slower of two sets of three, as the Shears, and 10% over its
## draws: 19.3 / 28.8 ms, 5.7 a tick, 126 draws; 18.6 / 27.0, 5.3, 126 once the round had its long shades.
## The burning oil (2026-12-27, bench/floor_work.gd) is 15% over the median of three runs and 10% over its draws: 42.4 /
## 61.4 ms, 13.3 a tick, 237 draws (the three: 42.0, 42.4 and 48.0 ms), the beach 25.3 to 27.7 beside it. Little of that is
## the oil: the flames' look takes about 2 ms of it, and the views stand apart more than in the other rows. The flames'
## own drawing is not in it: no draw is made here.
## The wizard's night and Everyone (2026-12-27) took 18.9 / 26.3 ms, 5.8 a tick and 17.5 / 24.9, 5.6 at the most in three runs,
## 114 draws each, on a machine then fast: the king 17.4 / 24.9, 4.9 beside them. So they are set by the king's limits, as much
## higher as the night took more than he, and 10% over their draws.
## Since 2026-12-28 a boss's row plays him at his full pace, past his change into the phase (bench/boss_stand.gd): chilled
## and frozen by the four, most had stood through half of it or more. No limit was changed for it. Over its limit since
## then: the Spade, 120 draws of 117 (116 as it was before; 125 before the ghosts, the clods and his shaft were joined).
## Since 2026-12-29 the wizards of every row are hit as in play, and only lose no health by it: before, each was protected
## and wore the ring of that all the time. The draws were set anew where they came down, 10% over what a row takes (the
## Shears in two 20%, as they were), and none went up. Most came down by the ring and by what was joined since the row was
## set; the oil's and the gardens' foes' (138 of 265 the same hour, 216 of 272) because the four, hit, keep together and
## the views seldom stand apart. The times are as they were. The Spade then took 123 of its 117 with what hits show;
## 117 since the reactions' names and the damage numbers' sizes share their calls.
## The Old Broom in its last phase ("4p broom web", set that night): 16.0 / 21.4 ms, 4.8 a tick, 124 draws at the most in
## three runs, the king 16.3 / 20.6, 4.9 beside them on a machine then fast. So its times are the king's, and its draws
## 10% over its own.
## No limit yet: "4p shears last web" and the two Castaway rows, whose fights are being made anew; they are set with that.
BUDGETS: dict[str, Cost] = {
    "1p hub web": Cost(10.7, 13.5, 3.1, 68),
    "1p start web": Cost(13.5, 20.0, 3.7, 53),
    "1p near web": Cost(17.6, 27.0, 5.5, 50),
    "1p far web": Cost(24.0, 37.8, 9.2, 99),
    "4p apart equal web": Cost(55.2, 79.2, 25.5, 288),
    "4p spade web": Cost(27.0, 40.4, 8.9, 117, 30.8),
    "4p rake web": Cost(27.0, 40.4, 8.9, 123, 30.8),
    # Its draws stand one under their limit (247, measured 2026-12-29): the next two things drawn on the beach take it
    # over, whatever they are; find a draw to save there, not only in the change at hand.
    "4p beach web": Cost(32.9, 50.0, 12.7, 248),
    "4p gardens web": Cost(30.0, 48.4, 11.3, 169),
    "4p roof web": Cost(29.0, 44.0, 7.7, 124),
    "4p garden foes web": Cost(58.7, 87.9, 25.6, 238),
    "4p shears halves web": Cost(26.0, 38.5, 7.9, 136),
    "4p king web": Cost(23.0, 35.0, 7.2, 125),
    "4p wizard night web": Cost(25.0, 37.0, 8.5, 126),
    "4p wizard everyone web": Cost(25.0, 37.0, 8.5, 126),
    "4p corridor web": Cost(37.0, 54.0, 15.2, 169),
    "4p kitchen web": Cost(38.0, 57.0, 15.0, 194),
    "4p wax web": Cost(37.0, 54.0, 15.2, 176),
    "4p post web": Cost(37.0, 54.0, 15.2, 187),
    "4p table web": Cost(37.0, 56.0, 14.5, 173),
    "4p library web": Cost(35.0, 53.0, 14.5, 159),
    "4p snuffer web": Cost(25.1, 37.4, 7.4, 132),
    "4p broom web": Cost(23.0, 35.0, 7.2, 137),
    "4p oil fire web": Cost(49.0, 71.0, 15.3, 152),
}

## Run in the page before the game's own scripts: every frame callback timed and the draw calls
## counted from the console line that begins the measuring to the one that ends it; what draws, clears or
## copies is not made (the module's doc).
PROBE: str = """
(() => {
  const probe = window.__budget = { on: false, frames: [], draws: 0 };
  const log = console.log.bind(console);
  console.log = (...words) => {
    const line = words.join(' ');
    if (line.endsWith(MEASURING)) Object.assign(probe, { on: true, frames: [], draws: 0 });
    else if (line.includes(MEASURED)) probe.on = false;
    log(...words);
  };
  const nextFrame = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = (callback) => nextFrame((now) => {
    const began = performance.now();
    callback(now);
    if (probe.on) probe.frames.push(performance.now() - began);
  });
  const gl = WebGL2RenderingContext.prototype;
  // A texture read back is drawn first and its pixels read after: that one draw is made, or the game's
  // art reads as empty and it plays another game (no colours for its motes, empty texture pages).
  let skipped = null, vertices = null;
  const bindVertexArray = gl.bindVertexArray, readPixels = gl.readPixels;
  gl.bindVertexArray = function (array) { vertices = array; bindVertexArray.call(this, array); };
  gl.readPixels = function (...args) {
    if (skipped) {
      bindVertexArray.call(this, skipped.vertices);
      skipped.draw.apply(this, skipped.args);
      bindVertexArray.call(this, vertices);
      skipped = null;
    }
    readPixels.apply(this, args);
  };
  for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced'])
    {
      const draw = gl[name];
      gl[name] = function (...args) { if (probe.on) probe.draws += 1; skipped = { draw, args, vertices }; };
    }
  for (const name of ['clear', 'blitFramebuffer', 'copyTexSubImage2D', 'generateMipmap'])
    gl[name] = () => {};
})();
""".replace("MEASURING", json.dumps(MEASURING)).replace("MEASURED", json.dumps(MEASURED))
SEEN: str = "JSON.stringify({ frames: window.__budget.frames, draws: window.__budget.draws })"


@dataclass(frozen=True)
class Played:
    """A row played once: the game's cost, and what the bots took of a frame beside it (ms, the mean)."""

    cost: Cost
    bots_ms: float


def played(frames: list[float], bots_us: list[int], draws: int, tick_ms: float) -> Played:
    """What the frames measured cost: their callbacks' times (ms) less the bots' thinking in each (us; the
    benchmark's work on the main thread, not the game's), the draw calls of them all, a tick's ms."""
    games = [frame - bots / 1000.0 for frame, bots in zip(frames, bots_us, strict=True)]
    ranked = sorted(games)
    cost = Cost(statistics.median(ranked), ranked[int((len(ranked) - 1) * 0.95)], tick_ms, draws / len(ranked), worst_second(games))
    return Played(cost, statistics.mean(bots_us) / 1000.0)


def worst_second(frames: list[float]) -> float:
    """The highest mean of any SECOND_FRAMES of `frames` in a row (of all of them, when fewer)."""
    span = min(SECOND_FRAMES, len(frames))
    return max(statistics.fmean(frames[at:at + span]) for at in range(len(frames) - span + 1))


def median_cost(costs: list[Cost]) -> Cost:
    """The median of each figure over a row's runs."""
    return Cost(*(statistics.median(getattr(cost, figure) for cost in costs) for figure in Cost.__dataclass_fields__))


def over(cost: Cost, budget: Cost) -> list[str]:
    """The figures of `cost` past `budget`, by name."""
    return [figure for figure in Cost.__dataclass_fields__ if getattr(cost, figure) > getattr(budget, figure)]


def report(row: str, runs: list[Played]) -> tuple[str, bool]:
    """The line of row `row` played as `runs`, and whether it holds its budget (one with none does)."""
    cost, budget = median_cost([run.cost for run in runs]), BUDGETS.get(row)
    bots_ms = statistics.median(run.bots_ms for run in runs)
    line = f"WEB BUDGET: {row}: median {cost.median_ms:.1f} ms, p95 {cost.p95_ms:.1f} ms, worst second {cost.worst_second_ms:.1f} ms, a tick {cost.tick_ms:.1f} ms, {cost.draws:.0f} draw calls ({len(runs)} runs; the bots' {bots_ms:.1f} ms a frame left out)"
    if budget is None:
        return f"{line}; no budget", True
    past = over(cost, budget)
    second = "" if math.isinf(budget.worst_second_ms) else f", worst second {budget.worst_second_ms:.1f} ms"
    verdict = f"OVER ({', '.join(past)})" if past else "holds"
    return f"{line}; budget {budget.median_ms:.1f} / {budget.p95_ms:.1f} / {budget.tick_ms:.1f} ms, {budget.draws:.0f}{second}: {verdict}", not past


class NotMeasured(Exception):
    """A row that gave no cost to trust, and why."""


def play(build: Path, row: str, timeout: float, binary: str) -> Played:
    """Row `row` played once in a page of its own; NotMeasured when it wrote an error, drew nothing that
    was counted, or was not done in `timeout` seconds."""
    server, url = websmoke.serve(build, ["--benchmark", "--bot-times", f"--only={row}"])
    data_dir = tempfile.mkdtemp(prefix="webbudget-")
    chrome: websmoke.Chrome | None = None
    try:
        chrome = websmoke.Chrome(binary, data_dir)
        target = chrome.send("Target.createTarget", {"url": "about:blank"})["targetId"]
        session = chrome.send("Target.attachToTarget", {"targetId": target, "flatten": True})["sessionId"]
        chrome.send("Runtime.enable", session=session)
        chrome.send("Page.enable", session=session)
        chrome.send("Page.addScriptToEvaluateOnNewDocument", {"source": PROBE}, session=session)
        chrome.send("Page.navigate", {"url": url}, session=session)
        tick_ms, bots_us = _listen(chrome, session, time.monotonic() + timeout)
        seen = json.loads(chrome.send("Runtime.evaluate", {"expression": SEEN}, session=session)["result"]["value"])
    finally:
        if chrome is not None:
            chrome.close()
        server.shutdown()
        shutil.rmtree(data_dir, ignore_errors=True)
    if len(seen["frames"]) < MIN_FRAMES or not seen["draws"]:
        raise NotMeasured(f"{len(seen['frames'])} frames with {seen['draws']} draw calls counted (no such row, or the page draws another way than PROBE hears)")
    if len(bots_us) != len(seen["frames"]):
        raise NotMeasured(f"the bots' thinking told of {len(bots_us)} frames, {len(seen['frames'])} counted")
    return played(seen["frames"], bots_us, seen["draws"], tick_ms)


def _fault(text: str) -> str | None:
    """What the benchmark's closing table says went wrong in it (no bot cast, foes missing, builds refused:
    such a row is cheap because it is broken), else None."""
    return next((line for line in text.splitlines() if line.startswith(NOTE) and not line.startswith(SLOW_NOTE)), None)


def _listen(chrome: websmoke.Chrome, session: str, deadline: float) -> tuple[float, list[int]]:
    """The benchmark started from the menu and heard to its end; a tick's time (ms) and the bots' thinking in
    each frame (us) as it told them."""
    tick_ms: float | None = None
    bots_us: list[int] | None = None
    last = "nothing"
    while time.monotonic() < deadline and (event := web_profile.next_event(chrome, deadline)) is not None:
        params = event.get("params", {})
        if event.get("method") == "Runtime.exceptionThrown":
            raise NotMeasured(f"uncaught exception: {params.get('exceptionDetails', {})}")
        if event.get("method") != "Runtime.consoleAPICalled":
            continue
        last = websmoke._console_text(params)
        if (params.get("type") == "error" and ERROR in last) or NOT_SPLIT in last or _fault(last):
            raise NotMeasured(_fault(last) or last)
        if READY in last:
            time.sleep(SETTLE_SECONDS)
            web_profile.press(chrome, session, list(START_KEYS))
        elif told := TICK.search(last):
            tick_ms = float(told[1])
        elif told := BOTS.search(last):
            bots_us = [int(usec) for usec in told[1].split()]
        elif DONE in last:
            if tick_ms is None or bots_us is None:
                raise NotMeasured("the benchmark told no tick's time, or none of its bots'")
            return tick_ms, bots_us
    raise NotMeasured(f"not done in time; the last line: {last}")


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build", type=Path, help="the exported web build's folder (index.html)")
    ap.add_argument("--only", help="these rows alone (the benchmark's labels, comma separated)")
    ap.add_argument("--runs", type=int, default=RUNS, help=f"times each row is played (default {RUNS})")
    ap.add_argument("--timeout", type=float, default=300.0, help="seconds a run may take")
    args = ap.parse_args(argv)
    if args.runs < 1:
        ap.error("--runs: at least 1")
    binary = os.environ.get("CHROME") or websmoke.find_chrome()
    if binary is None:
        print("web_budget: Chrome or Chromium is not installed", file=sys.stderr)
        return 2
    rows = [name.strip() for name in args.only.split(",")] if args.only else list(BUDGETS)
    holds = True
    for row in rows:
        runs: list[Played] = []
        for _ in range(args.runs):
            try:
                runs.append(play(args.build, row, args.timeout, binary))
            except (NotMeasured, RuntimeError, OSError) as problem:
                print(f"WEB BUDGET: {row}: NOT MEASURED: {problem}")
                holds = False
                break
        if len(runs) == args.runs:
            line, held = report(row, runs)
            print(line)
            holds = holds and held
    return 0 if holds else 1


if __name__ == "__main__":
    sys.exit(main())
