"""Two small changes to a web export's Emscripten glue, each one statement: it draws straight to its
canvas, and it plays a sound from the samples it already holds.

  python3 -m smbot.webswap build/web/index.js

**Straight to the canvas**, with no offscreen framebuffer (the owner's request of 2026-12-14: "try the
custom web template too").

Godot 4.7's web display server makes its WebGL 2 context with `explicitSwapControl` (and links
with `-sOFFSCREEN_FRAMEBUFFER=1`), so Emscripten draws every frame into an offscreen framebuffer and,
at `emscripten_webgl_commit_frame`, blits it to the canvas, reading the context's state with
synchronous `getParameter` calls first; the canvas's own context is made with
`preserveDrawingBuffer` too. In headless Chromium (software WebGL) those reads were 7 to 8 % of
the main thread (about 4 ms a frame in the hub, 7 ms in a run's fight), and without them the
benchmark's `1p far web` frame was about 5 % shorter (93.4 to 96.3 ms against 89.8 to 90.3 ms;
`1p hub web` the same within the noise). The engine draws on the main thread and presents once a
frame, so the browser's own swap at the end of the frame does the same job.

The change is the smallest that turns it off: one statement of the exported Emscripten glue, where
the context is made, sets `explicitSwapControl` to false in place of asking for the offscreen back
buffer. The engine's later `emscripten_webgl_commit_frame` then returns -3 and does nothing; the
engine ignores its result.

**The sound's samples used again** (the owner, 1 January 2027, asked "May we add a fix, so the same copy
is used again?": "Yes, only that"). Godot's `Sample.getAudioBuffer` copies all of a sound's samples, twice,
on the main thread every time it is played. An `AudioBuffer` may feed any number of sources at once, each
with its own rate and volume, and nothing in the glue writes to one once it is registered: a changed stream
is registered with a new one, and a source that plays keeps its own hold of the old. So the sample's own
buffer is handed out. One with other channels than the sample says (Godot 4.7.2 makes none) is still copied
into the channels asked for, and a sample freed still raises as it did.

No template is rebuilt. Each pattern must be found exactly once, or the build fails: a new Godot or
Emscripten that changes the glue is seen at once, never shipped half patched.
"""

from __future__ import annotations

import sys
from pathlib import Path

## Emscripten 4.0.20's `emscripten_webgl_do_create_context` (Godot 4.7.2's web templates): the
## offscreen back buffer asked for whenever the engine asks for explicit swap control.
OFFSCREEN_ASK: str = ("if(contextAttributes.explicitSwapControl&&!contextAttributes.renderViaOffscreenBackBuffer)"
                      "{contextAttributes.renderViaOffscreenBackBuffer=true}")
## What takes its place: the browser swaps at the end of the frame; no offscreen framebuffer, no blit.
IMPLICIT_SWAP: str = "contextAttributes.explicitSwapControl=false;"

## What `Sample` of Godot 4.7.2's web audio library hands a source that starts: a copy, made each time.
COPIED_SAMPLES: str = "getAudioBuffer(){return this._duplicateAudioBuffer()}"
## What takes its place: the sample's own buffer, when it has the channels the copy would have.
SHARED_SAMPLES: str = ("getAudioBuffer(){const held=this._audioBuffer;"
                       "return held!=null&&held.numberOfChannels===this.numberOfChannels?held:this._duplicateAudioBuffer()}")


def patch(source: str) -> str:
    """The glue with both changes made; ValueError unless what each replaces is there once."""
    return share_samples(draw_straight(source))


def share_samples(source: str) -> str:
    """The glue with a sound played from the samples held; ValueError unless the copy is there once."""
    found = source.count(COPIED_SAMPLES)
    if found != 1:
        raise ValueError(f"the web export's glue holds the audio sample's copy {found} times, not once: a new Godot "
                         "changed it. Update COPIED_SAMPLES in ci/smbot/webswap.py from the new index.js (getAudioBuffer "
                         "of its class Sample), or drop the change if the engine no longer copies a sound to play it")
    return source.replace(COPIED_SAMPLES, SHARED_SAMPLES)


def draw_straight(source: str) -> str:
    """The glue with the offscreen back buffer turned off; ValueError unless the ask is there once."""
    found = source.count(OFFSCREEN_ASK)
    if found != 1:
        raise ValueError(f"the web export's Emscripten glue holds the offscreen framebuffer's ask {found} times, "
                         "not once: a new Godot or Emscripten changed it. Update OFFSCREEN_ASK in ci/smbot/webswap.py "
                         "from the new index.js, or drop the patch if the engine no longer asks for explicit swap control")
    return source.replace(OFFSCREEN_ASK, IMPLICIT_SWAP)


def main(argv: list[str] | None = None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) != 1:
        print("usage: python3 -m smbot.webswap <export>/index.js", file=sys.stderr)
        return 2
    path = Path(argv[0])
    try:
        path.write_text(patch(path.read_text(encoding="utf-8")), encoding="utf-8")
    except ValueError as error:
        print(f"::error::{path}: {error}", file=sys.stderr)
        return 1
    print(f"{path}: drawn straight to the canvas (no offscreen framebuffer), sounds played from the samples held")
    return 0


if __name__ == "__main__":
    sys.exit(main())
