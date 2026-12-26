# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Where an exported web build's frames go, in a real browser (the owner's report of 2026-12-13:
30 fps in a run on the web).

  tools/web_profile.py build/web --press "main menu ready=Down,Down,Down,Enter" -- --only="1p start web"
  tools/web_profile.py build/web --from "BENCH: play frames" --until "DONE" --out prof.cpuprofile -- --benchmark

Serves an exported web build (`ci/build/build.sh --web`: build/web) as the web smoke test does
(ci/smbot/websmoke.py: its server, its Chrome over the debugging pipe), starts the game with the
arguments after `--` (the benchmark's, `--benchmark`, are in every build), echoes the game's console,
and samples the page's main thread with Chrome's own profiler from the first console line holding
`--from` to the first holding `--until` (default: the whole run, until `--until`, default `DONE`).

It prints the samples' self time by function (JavaScript and the engine's WebAssembly, by the name
the module's name section gives, or `wasm-function[N]` without one), the share the page's main
thread was busy and idle, and the garbage collector's. The engine's WebGL calls are timed on the
main thread only as far as they marshal their arguments: this machine draws WebGL in software in
Chrome's GPU process, which the main thread's profile leaves out, so the busy share is the CPU's,
not the GPU's (docs/NEXT.md, "In a browser, 2026-11-28").

Needs Chrome or Chromium on the PATH (or CHROME=path), as the web smoke test does.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
import tempfile
import time
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ci"))
from smbot import websmoke  # noqa: E402

TOP: int = 40
## How long nothing may be heard before the browser is asked for more (`next_event`).
QUIET_SECONDS: float = 1.0
## Keys `--press` can send: the DevTools key event of each.
KEYS: dict[str, dict] = {
    "Down": {"key": "ArrowDown", "code": "ArrowDown", "windowsVirtualKeyCode": 40},
    "Up": {"key": "ArrowUp", "code": "ArrowUp", "windowsVirtualKeyCode": 38},
    "Enter": {"key": "Enter", "code": "Enter", "windowsVirtualKeyCode": 13, "text": "\r"},
}


def self_times(profile: dict) -> tuple[dict[str, float], float]:
    """Self time in ms by function name (with its script's file), and the profile's span in ms."""
    nodes = {node["id"]: node for node in profile["nodes"]}
    deltas = profile.get("timeDeltas", [])
    by_name: dict[str, float] = defaultdict(float)
    for node_id, delta in zip(profile.get("samples", []), deltas):
        frame = nodes[node_id]["callFrame"]
        name = frame.get("functionName") or "(anonymous)"
        url = frame.get("url", "")
        if url:
            name = f"{name} ({url.rsplit('/', 1)[-1]})"
        by_name[name] += delta / 1000.0
    span = (profile["endTime"] - profile["startTime"]) / 1000.0
    return by_name, span


## WebGL calls that wait for Chrome's GPU process to run every command sent before them: the frame's
## commit (Emscripten's offscreen framebuffer blit reads the context's state with getParameter
## first) is where the main thread waits for the frame's drawing. On this machine that is software
## drawing (SwiftShader), so this share is the GPU's work, not the CPU's.
SYNC_CALLS: frozenset[str] = frozenset({"getParameter", "readPixels", "getError", "finish", "clientWaitSync",
                                        "getBufferSubData"})


def kinds(profile: dict) -> dict[str, float]:
    """Self time in ms by kind: the GPU wait (SYNC_CALLS), the engine's WebAssembly, the page's
    JavaScript (WebGL's bindings and the shell), the browser's own work ((program)), GC and idle."""
    by_name, _ = self_times(profile)
    out: dict[str, float] = defaultdict(float)
    for name, ms in by_name.items():
        bare = name.split(" (", 1)[0]
        if bare in SYNC_CALLS:
            out["gpu wait"] += ms
        elif bare.startswith("wasm-function") or ".wasm" in name:
            out["wasm"] += ms
        elif name in ("(idle)", "(program)", "(garbage collector)"):
            out[name.strip("()")] += ms
        else:
            out["javascript"] += ms
    return out


def report(profile: dict, top: int = TOP) -> list[str]:
    """The lines to print: span, busy, idle, GC, then the top functions by self time."""
    by_name, span = self_times(profile)
    idle = by_name.get("(idle)", 0.0)
    gc = by_name.get("(garbage collector)", 0.0)
    busy = sum(by_name.values()) - idle
    lines = [f"WEB PROFILE: {span:.0f} ms sampled, main thread busy {busy:.0f} ms ({busy * 100 / max(span, 1):.1f}%), "
             f"idle {idle:.0f} ms, gc {gc:.0f} ms"]
    lines.append("WEB PROFILE: by kind (ms): " + ", ".join(f"{kind} {ms:.0f}" for kind, ms in
                                                         sorted(kinds(profile).items(), key=lambda kv: -kv[1])))
    ranked = sorted(((ms, name) for name, ms in by_name.items() if name != "(idle)"), reverse=True)
    for ms, name in ranked[:top]:
        lines.append(f"WEB PROFILE: {ms:9.1f} ms {ms * 100 / max(busy, 1):5.1f}%  {name}")
    return lines


def next_event(chrome: websmoke.Chrome, deadline: float) -> dict | None:
    """The browser's next event, None at `deadline`. `Chrome.poll` waits for new bytes and does not look at
    the messages it read together with the last one, so the lines a page ends on could lie there unheard (a
    benchmark's `BENCHMARK DONE`, 3 of 14 loads on a busy machine). After a quiet QUIET_SECONDS the browser,
    never the page, is asked something: reading its answer brings out all that came before."""
    while (event := chrome.poll(min(deadline, time.monotonic() + QUIET_SECONDS))) is None and time.monotonic() < deadline:
        chrome.send("Browser.getVersion")
    return event


def press(chrome: websmoke.Chrome, session: str, keys: list[str]) -> None:
    """Sends each key down and up, a moment apart (the engine reads one a frame)."""
    for name in keys:
        event = KEYS[name]
        time.sleep(0.5)
        chrome.send("Input.dispatchKeyEvent", {"type": "keyDown", **event}, session=session)
        time.sleep(0.1)
        chrome.send("Input.dispatchKeyEvent", {"type": "keyUp", **{k: v for k, v in event.items() if k != "text"}},
                    session=session)


def run(build: Path, page_args: list[str], start: str | None, until: str, timeout: float,
        out: Path | None, interval_us: int, binary: str, press_at: str | None = None,
        keys: list[str] | None = None, done: str | None = None) -> int:
    server, url = websmoke.serve(build, page_args)
    data_dir = tempfile.mkdtemp(prefix="webprofile-")
    chrome = websmoke.Chrome(binary, data_dir)
    status = 1
    try:
        target = chrome.send("Target.createTarget", {"url": "about:blank"})["targetId"]
        session = chrome.send("Target.attachToTarget", {"targetId": target, "flatten": True})["sessionId"]
        chrome.send("Runtime.enable", session=session)
        chrome.send("Profiler.enable", session=session)
        chrome.send("Profiler.setSamplingInterval", {"interval": interval_us}, session=session)
        profiling = start is None
        if profiling:
            chrome.send("Profiler.start", session=session)
        chrome.send("Page.navigate", {"url": url}, session=session)
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            event = next_event(chrome, deadline)
            if event is None:
                break
            if event.get("method") == "Runtime.exceptionThrown":
                print(f"uncaught: {event['params'].get('exceptionDetails', {})}")
                continue
            if event.get("method") != "Runtime.consoleAPICalled":
                continue
            text = websmoke._console_text(event["params"])
            print(text, flush=True)
            if press_at is not None and press_at in text and keys:
                press(chrome, session, keys)
                press_at = None
            if not profiling and start is not None and start in text:
                chrome.send("Profiler.start", session=session)
                profiling = True
                start = None
                print("WEB PROFILE: started", flush=True)
            elif profiling and until in text:
                profile = chrome.send("Profiler.stop", session=session)["profile"]
                profiling = False
                if out:
                    out.write_text(json.dumps(profile))
                for line in report(profile):
                    print(line)
                status = 0
                if done is None:
                    break
            if status == 0 and done is not None and done in text:
                break
        else:
            print(f"WEB PROFILE: no line holding {until!r} within {timeout:.0f} s")
    finally:
        chrome.close()
        server.shutdown()
        shutil.rmtree(data_dir, ignore_errors=True)
    return status


def main(argv: list[str] | None = None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    page_args: list[str] = []
    if "--" in argv:
        split = argv.index("--")
        argv, page_args = argv[:split], argv[split + 1:]
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("build", type=Path, help="the exported web build's folder (index.html)")
    ap.add_argument("--from", dest="start", help="start sampling at the first console line holding this")
    ap.add_argument("--until", default="DONE", help="stop at the first console line holding this")
    ap.add_argument("--done", help="after sampling, keep echoing the console until a line holds this "
                    "(the run's later lines: `--profile`'s table)")
    ap.add_argument("--timeout", type=float, default=900.0)
    ap.add_argument("--out", type=Path, help="save the profile (.cpuprofile, opens in Chrome's DevTools)")
    ap.add_argument("--interval", type=int, default=500, help="sampling interval in microseconds")
    ap.add_argument("--press", help="at the first console line holding TEXT, send KEYS: TEXT=Down,Enter "
                    "(the web's shell takes --benchmark for the engine's own: the menu's button starts it)")
    args = ap.parse_args(argv)
    binary = os.environ.get("CHROME") or websmoke.find_chrome()
    if binary is None:
        print("web_profile: Chrome or Chromium is not installed", file=sys.stderr)
        return 2
    press_at, keys = None, None
    if args.press:
        press_at, _, names = args.press.rpartition("=")
        keys = [name.strip() for name in names.split(",") if name.strip()]
        unknown = [name for name in keys if name not in KEYS]
        if unknown or not press_at:
            ap.error(f"--press takes TEXT=KEYS, keys from {', '.join(KEYS)}")
    return run(args.build, page_args, args.start, args.until, args.timeout, args.out, args.interval, binary,
               press_at, keys, args.done)


if __name__ == "__main__":
    sys.exit(main())
