# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The web build's frame budget: what a frame may cost, and whether an exported build holds it.

  tools/web_budget.py build/web                          every row of BUDGETS, RUNS times
  tools/web_budget.py build/web --only "1p near web" --runs 1

Plays the shipped benchmark's web rows (bench/README.md; `ci/build/build.sh --web` makes build/web) in
a real Chrome and says, a row, the main thread's time a frame (the median and the 95th percentile of
the page's whole frame callback: the engine, GDScript, the tick) and the WebGL draw calls a frame,
each beside its budget; the exit code is 1 when a row is over. The rows: the hub, a run's first room,
a large room with nobody to fight, the common fight (12 foes) and four players apart, each in a
fight. A row played RUNS times gives the median of its runs: one run alone differs by a tenth and more. Every row and run has a page of its
own: a row played after others in one page is not the same row (four players made 227 draw calls a
frame after four other rows, 313 alone).

**The drawing itself is left out** (`PROBE`): a machine without a GPU draws WebGL in software, on the
very cores the game runs on, so the draws, clears and copies are counted and not made. What is left is
the processor's side, which such a machine can tell; a screen's fill is told by `--census`
(bench/README.md), not here.

The draw calls are the same on every machine. The times are this kind of machine's (BUDGETS): compare
two builds on one machine, one after the other, with nothing else running.

Needs Chrome or Chromium on the PATH (or CHROME=path), as tools/web_profile.py does; as root also CI=1
(no sandbox).
"""

from __future__ import annotations

import argparse
import json
import os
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
## The benchmark's own lines: a row's measuring begins and ends, all is done.
MEASURING: str = " measuring"
MEASURED: str = " frame:"
DONE: str = "BENCHMARK DONE"


@dataclass(frozen=True)
class Cost:
    """A frame's cost: the main thread's median and 95th percentile (ms), and its draw calls."""

    median_ms: float
    p95_ms: float
    draws: float


## By row: what a frame may cost. Measured 2026-12-24 on a 4-core cloud machine (7.8 / 10.0 / 76, 11.5 /
## 16.9 / 74, 14.6 / 21.4 / 48, 20.7 / 31.5 / 90 and 51.0 / 67.1 / 358), and about 15% more on the times, which is
## what runs of one build differ by, and 10% on the draw calls. Lowered as a change makes a row cheaper; raised only with the reason.
BUDGETS: dict[str, Cost] = {
    "1p hub web": Cost(9.0, 11.5, 84),
    "1p start web": Cost(13.0, 19.5, 82),
    "1p near web": Cost(17.0, 24.5, 53),
    "1p far web": Cost(24.0, 36.0, 99),
    "4p apart equal web": Cost(58.5, 77.0, 394),
}

## Run in the page before the game's own scripts: every frame callback timed and the draw calls
## counted while `on`; what draws, clears or copies is counted and not made (the module's doc).
PROBE: str = """
(() => {
  const probe = window.__budget = { on: false, frames: [], draws: 0 };
  const nextFrame = window.requestAnimationFrame.bind(window);
  window.requestAnimationFrame = (callback) => nextFrame((now) => {
    const began = performance.now();
    callback(now);
    if (probe.on) probe.frames.push(performance.now() - began);
  });
  const gl = WebGL2RenderingContext.prototype;
  for (const name of ['drawArrays', 'drawElements', 'drawArraysInstanced', 'drawElementsInstanced'])
    gl[name] = () => { if (probe.on) probe.draws += 1; };
  for (const name of ['clear', 'blitFramebuffer', 'copyTexSubImage2D', 'generateMipmap'])
    gl[name] = () => {};
})();
"""
START: str = "Object.assign(window.__budget, { on: true, frames: [], draws: 0 }); 0"
STOP: str = "window.__budget.on = false; JSON.stringify({ frames: window.__budget.frames, draws: window.__budget.draws })"


def cost_of(frames: list[float], draws: int) -> Cost:
    """The cost of the frames measured: their callbacks' times (ms) and the draw calls of them all."""
    ranked = sorted(frames)
    return Cost(statistics.median(ranked), ranked[int((len(ranked) - 1) * 0.95)], draws / len(ranked))


def median_cost(costs: list[Cost]) -> Cost:
    """The median of each figure over a row's runs."""
    return Cost(*(statistics.median(getattr(cost, figure) for cost in costs) for figure in Cost.__dataclass_fields__))


def over(cost: Cost, budget: Cost) -> list[str]:
    """The figures of `cost` past `budget`, by name."""
    return [figure for figure in Cost.__dataclass_fields__ if getattr(cost, figure) > getattr(budget, figure)]


def report(row: str, costs: list[Cost]) -> tuple[str, bool]:
    """The line of row `row` played as `costs`, and whether it holds its budget (one with none does)."""
    cost, budget = median_cost(costs), BUDGETS.get(row)
    line = f"WEB BUDGET: {row}: median {cost.median_ms:.1f} ms, p95 {cost.p95_ms:.1f} ms, {cost.draws:.0f} draw calls ({len(costs)} runs)"
    if budget is None:
        return f"{line}; no budget", True
    past = over(cost, budget)
    verdict = f"OVER ({', '.join(past)})" if past else "holds"
    return f"{line}; budget {budget.median_ms:.1f} / {budget.p95_ms:.1f} ms, {budget.draws:.0f}: {verdict}", not past


def play(build: Path, row: str, timeout: float, binary: str) -> Cost | None:
    """Row `row` played once in a page of its own; None when it was not measured in `timeout` seconds."""
    server, url = websmoke.serve(build, ["--benchmark", f"--only={row}"])
    data_dir = tempfile.mkdtemp(prefix="webbudget-")
    chrome = websmoke.Chrome(binary, data_dir)
    measuring = False
    try:
        target = chrome.send("Target.createTarget", {"url": "about:blank"})["targetId"]
        session = chrome.send("Target.attachToTarget", {"targetId": target, "flatten": True})["sessionId"]
        chrome.send("Runtime.enable", session=session)
        chrome.send("Page.enable", session=session)
        chrome.send("Page.addScriptToEvaluateOnNewDocument", {"source": PROBE}, session=session)
        chrome.send("Page.navigate", {"url": url}, session=session)
        deadline = time.monotonic() + timeout
        while (event := chrome.poll(deadline)) is not None:
            if event.get("method") != "Runtime.consoleAPICalled":
                continue
            text = websmoke._console_text(event["params"])
            if READY in text:
                time.sleep(SETTLE_SECONDS)
                web_profile.press(chrome, session, list(START_KEYS))
            elif text.endswith(MEASURING):
                measuring = True
                chrome.send("Runtime.evaluate", {"expression": START}, session=session)
            elif measuring and MEASURED in text:
                seen = json.loads(chrome.send("Runtime.evaluate", {"expression": STOP}, session=session)["result"]["value"])
                return cost_of(seen["frames"], seen["draws"]) if seen["frames"] else None
            elif DONE in text:
                break
    finally:
        chrome.close()
        server.shutdown()
        shutil.rmtree(data_dir, ignore_errors=True)
    return None


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build", type=Path, help="the exported web build's folder (index.html)")
    ap.add_argument("--only", help="these rows alone (the benchmark's labels, comma separated)")
    ap.add_argument("--runs", type=int, default=RUNS, help=f"times each row is played (default {RUNS})")
    ap.add_argument("--timeout", type=float, default=300.0, help="seconds a run may take")
    args = ap.parse_args(argv)
    binary = os.environ.get("CHROME") or websmoke.find_chrome()
    if binary is None:
        print("web_budget: Chrome or Chromium is not installed", file=sys.stderr)
        return 2
    rows = [name.strip() for name in args.only.split(",")] if args.only else list(BUDGETS)
    holds = True
    for row in rows:
        costs = [cost for _ in range(args.runs) if (cost := play(args.build, row, args.timeout, binary)) is not None]
        if len(costs) < args.runs:
            print(f"WEB BUDGET: {row}: measured {len(costs)} of {args.runs} runs (no such row, or past --timeout)")
            holds = False
        if costs:
            line, held = report(row, costs)
            print(line)
            holds = holds and held
    return 0 if holds else 1


if __name__ == "__main__":
    sys.exit(main())
