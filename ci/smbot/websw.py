"""Makes a web export's service worker hand over to a newer build safely.

  python3 -m smbot.websw build/web/index.service.worker.js

Godot writes the worker at each export. It answers from its own cache first, which is right for one
build, but as exported a player who comes back after an update gets the old build:

- it fills its cache through the browser's own (GitHub Pages lets a file be kept a while), so a new
  worker can keep the old build's files under the new build's name, until the next update. Patched, it
  asks the server whether each file changed (`no-cache`: an unchanged one is not sent again);
- asked to take over (`claim`), it does so under every open page of the game, and deletes the files a
  page that plays may still fetch. Patched, it takes over only where the asking page is the only one, and
  answers `busy` otherwise. The page asks before its game starts (`newerWorker`, ci/build/web_shell.html).
  Only pages of its own channel count: the channels (play, nightly, preview) share one cache prefix, so an
  update of one still deletes the others' files, as Godot wrote it, and they download theirs again.

Each pattern must be found exactly once, or the build fails: a new Godot that changes the worker is
seen at once, never shipped half patched.
"""

from __future__ import annotations

import sys
from pathlib import Path

## What Godot 4.7.2 writes, and what takes its place.
CHANGES: tuple[tuple[str, str], ...] = (
    ("cache.addAll(CACHED_FILES)",
     "cache.addAll(CACHED_FILES.map((file) => new Request(file, { cache: 'no-cache' })))"),
    ("await self.fetch(event.request)",
     "await self.fetch(event.request, isCacheable ? { cache: 'no-cache' } : {})"),
    ("if (msg === 'claim') {\n\t\t\tself.skipWaiting().then(() => self.clients.claim());",
     "if (msg === 'claim') {\n"
     "\t\t\tself.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((all) => {\n"
     "\t\t\t\tif (all.some((c) => c.id !== id && c.url.startsWith(self.registration.scope))) {\n"
     "\t\t\t\t\tclient.postMessage('busy');\n"
     "\t\t\t\t\treturn undefined;\n"
     "\t\t\t\t}\n"
     "\t\t\t\treturn self.skipWaiting().then(() => self.clients.claim());\n"
     "\t\t\t});"),
)


def patch(source: str) -> str:
    """The worker with every change made; ValueError unless each pattern is there once."""
    for old, new in CHANGES:
        found = source.count(old)
        if found != 1:
            raise ValueError(f"the web export's service worker holds {old!r} {found} times, not once: a new Godot "
                             "changed it. Update CHANGES in ci/smbot/websw.py from the new index.service.worker.js")
        source = source.replace(old, new)
    return source


def main(argv: list[str] | None = None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    if len(argv) != 1:
        print("usage: python3 -m smbot.websw <export>/index.service.worker.js", file=sys.stderr)
        return 2
    path = Path(argv[0])
    try:
        path.write_text(patch(path.read_text(encoding="utf-8")), encoding="utf-8")
    except ValueError as error:
        print(f"::error::{path}: {error}", file=sys.stderr)
        return 1
    print(f"{path}: hands over to a newer build safely")
    return 0


if __name__ == "__main__":
    sys.exit(main())
