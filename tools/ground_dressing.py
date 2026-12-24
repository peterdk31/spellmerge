#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The dressing of a room's ground (the hub's look, docs/milestones/hub-look.md): flat things lying on
the floor and the light of lamps and fires, painted into the baked floor, so they cost a frame nothing.

    python3 tools/ground_dressing.py content/rooms/hub/hub.shape.json   # write the shape's path area again

A pass of its own after the ground's drawing and outside it (`tools/ground_shape.py`'s `Drawing`, which
the game mirrors, gains nothing for it), part of the magic field's (`tools/magic_field.py`, whose runes
and motes lie over it): a shape file with a `field` and a `dressing` has it painted as its ground is
written. A dressed ground is baked only, never drawn at layout: its room's `.tres` names no
`ground_shape`. `ground_shape.py --check` knows a changed shape file, not a changed drawing of a thing
here; `tools/test_ground_shape.py`, which draws every room again, does.

`dressing` holds:

- `paths`: the ways between places as `[width, [x, y], [x, y], ...]` lines; run on a shape file, this
  tool makes them one rough outline and writes it into the shape's area named `paths` (`points`), so
  they share one material's stones and the game's own drawing knows them as ground;
- `things`: `{"thing": a name of hub_art.FLAT, "at": [x, y], "turn": degrees, "worn": WORN}`, in order;
- `lights`: `{"at", "reach", "colour", "strength"}`: the floor under it is lit in the colour, falling off smoothly
  (STEPS steps, too fine to see). A light may be cold (the shaft from above).

A thing is drawn at 2x and worn WORN of the way to the floor under it (it lies there for years: it never
shouts beside what stands on the ground); the 1x floor takes every other pixel of it. Only pixels already floor are
painted, and never the edge (`magic_field.inside`). Python 3.10 and the standard library only.
"""

from __future__ import annotations

import bisect
import json
import math
import sys
from pathlib import Path

DETAIL = 2
# How many steps a light falls off in: so many that none is seen (the light is smooth, never rings).
STEPS = 40
# How far a thing's colours are taken toward the floor under it (per cent).
WORN = 34
# The most colours a dressed floor holds, so its picture is an indexed one (`ground_shape.png`: 256).
COLOURS = 250
# What is added to a colour before its nearest is found, by the pixel's place in a 2 x 2 square.
DITHER = (-3, 1, 3, -1)
# The paths' outline: worked out on a grid of this many pixels, wandering by noise.
GRID = 4


def dress(shape: dict, w: int, floor: bytearray, fine_floor: bytearray, free: bytearray, fine_free: bytearray) -> None:
    """Paint the shape's dressing into its floor's RGBA bytes at 1x (`w` wide) and 2x, where `free` is."""
    spec = shape.get("dressing", {})
    for thing in spec.get("things", []):
        _lay(thing, w, floor, fine_floor, free, fine_free)
    for d, image, where in ((1, floor, free), (DETAIL, fine_floor, fine_free)):
        _light(spec.get("lights", []), w * d, d, image, where)


def _lay(thing: dict, w: int, floor: bytearray, fine_floor: bytearray, free: bytearray, fine_free: bytearray) -> None:
    import hub_art
    import sprite_rules as sr

    parts, tw, th = hub_art.FLAT[thing["thing"]]()
    turn = math.radians(float(thing.get("turn", 0)))
    side = math.ceil(math.hypot(tw, th)) + 2
    cs, sn = math.cos(turn), math.sin(turn)
    ox = side / 2 - (tw / 2 * cs - th / 2 * sn)
    oy = side / 2 - (tw / 2 * sn + th / 2 * cs)
    canvas = sr.draw([sr.moved(p, ox, oy, 1.0, turn) for p in parts], side, side)
    x0 = round((float(thing["at"][0]) - side / 2) * DETAIL)
    y0 = round((float(thing["at"][1]) - side / 2) * DETAIL)
    fw = w * DETAIL
    worn = int(thing.get("worn", WORN))
    for y, row in enumerate(canvas.pixels):
        for x, colour in enumerate(row):
            if colour is None:
                continue
            px, py = x0 + x, y0 + y
            if not (0 <= px < fw and 0 <= py < len(fine_free) // fw) or not fine_free[py * fw + px]:
                continue
            rgb = bytes(int(colour[i:i + 2], 16) for i in (1, 3, 5))
            p = (py * fw + px) * 4
            rgb = bytes((rgb[c] * (100 - worn) + fine_floor[p + c] * worn) // 100 for c in range(3))
            fine_floor[p:p + 3] = rgb
            if px % DETAIL == 0 and py % DETAIL == 0:
                q = py // DETAIL * w + px // DETAIL
                if free[q]:
                    floor[q * 4:q * 4 + 3] = rgb


def _light(lights: list[dict], width: int, d: int, image: bytearray, free: bytearray) -> None:
    import ground_shape as gs

    height = len(free) // width
    levels: dict[int, list[tuple[int, float]]] = {}
    tints = []
    for k, light in enumerate(lights):
        reach, (lx, ly) = float(light["reach"]) * d, (float(v) * d for v in light["at"])
        tints.append((gs._rgb(light["colour"]), float(light["strength"])))
        for y in range(max(0, int(ly - reach)), min(height, int(ly + reach) + 1)):
            for x in range(max(0, int(lx - reach)), min(width, int(lx + reach) + 1)):
                p = y * width + x
                if not free[p]:
                    continue
                far = math.hypot(x + 0.5 - lx, y + 0.5 - ly) / reach
                if far >= 1.0:
                    continue
                step = math.floor((1.0 - far * far) ** 2 * STEPS + 0.5)
                if step > 0:
                    levels.setdefault(p, []).append((k, step / STEPS))
    # Each pixel's colour times one plus its lights: light on a thing, never fog over it.
    made: dict[tuple, bytes] = {}
    for p, on in levels.items():
        key = (bytes(image[p * 4:p * 4 + 3]), tuple(on))
        rgb = made.get(key)
        if rgb is None:
            gain = [1.0, 1.0, 1.0]
            for k, share in on:
                tint, strength = tints[k]
                for c in range(3):
                    gain[c] += tint[c] / 255.0 * strength * share
            rgb = made[key] = bytes(min(255, round(key[0][c] * gain[c])) for c in range(3))
        image[p * 4:p * 4 + 3] = rgb


def fewer(image: bytearray, width: int, keep: list[tuple[int, int, int]]) -> None:
    """`image`'s opaque colours brought down to COLOURS: the most used, `keep` among them whatever their
    use; each other pixel takes the nearest of those, dithered (DITHER) so the light's fall-off stays
    smooth."""
    from collections import Counter

    used = Counter(bytes(image[p:p + 3]) for p in range(0, len(image), 4) if image[p + 3] == 255)
    if len(used) <= COLOURS:
        return
    kept = [bytes(c) for c in dict.fromkeys(keep)]
    # The most used of each small box of colours first, so a light's few brightest steps have one too.
    ranked = sorted(used, key=lambda c: (-used[c], c))
    for box in (20, 14, 10, 7):
        for c in ranked:
            if len(kept) >= COLOURS:
                break
            if all(max(abs(c[i] - k[i]) for i in range(3)) >= box for k in kept):
                kept.append(c)
    near: dict[tuple[bytes, int], bytes] = {}
    exact = set(kept)
    by_green = sorted(kept, key=lambda k: (k[1], k))
    greens = [k[1] for k in by_green]
    for p in range(0, len(image), 4):
        if image[p + 3] != 255:
            continue
        c = bytes(image[p:p + 3])
        if c in exact:
            continue
        i = p // 4
        lift = DITHER[(i // width) % 2 * 2 + i % width % 2]
        found = near.get((c, lift))
        if found is None:
            found = near[(c, lift)] = _nearest(by_green, greens, c[0] + lift, c[1] + lift, c[2] + lift)
        image[p:p + 3] = found


def _nearest(by_green: list[bytes], greens: list[int], red: int, green: int, blue: int) -> bytes:
    """The colour of `by_green` (sorted by their `greens`) nearest (red, green, blue), green weighing
    six, red three and blue one; the lowest of those as near. Asked outward from the nearest green, and
    no further than one alone could still be as near."""
    start = bisect.bisect_left(greens, green)
    best, found = 1 << 30, b""
    for way in (range(start, len(by_green)), range(start - 1, -1, -1)):
        for i in way:
            far = (green - greens[i]) ** 2 * 6
            if far > best:
                break
            k = by_green[i]
            far += (red - k[0]) ** 2 * 3 + (blue - k[2]) ** 2
            if far < best or (far == best and k < found):
                best, found = far, k
    return found


def path_points(shape: dict) -> list[list[int]]:
    """The one rough outline round every line of `paths` (its first area's), clockwise on screen."""
    import ground_shape as gs

    w, h = (int(v) // GRID for v in shape["size"])
    lines = shape["dressing"]["paths"]
    inside = bytearray(w * h)
    for gy in range(h):
        for gx in range(w):
            x, y = gx * GRID, gy * GRID
            wander = (gs.fbm2(x, y, [30.0, 12.0], 911) - 0.5) * 26.0
            for width, *points in lines:
                for a, b in zip(points, points[1:]):
                    t, _, length = _along(x, y, a, b)
                    tc = min(1.0, max(0.0, t))
                    if math.hypot(x - a[0] - (b[0] - a[0]) * tc, y - a[1] - (b[1] - a[1]) * tc) < width / 2 + wander:
                        inside[gy * w + gx] = 1
    # The biggest piece's boundary, walked with the drawing's own tracer.
    walk = gs.Drawing.__new__(gs.Drawing)
    walk.w, walk.h, walk.solid = w, h, inside
    best: list[int] = []
    for p in range(w, w * h):
        if inside[p] and not inside[p - w]:
            path = walk._moore(p % w, p // w)
            if len(path) > len(best):
                best = path
    return [[p % w * GRID, p // w * GRID] for p in best[::2]]


def _along(x: float, y: float, a: list, b: list) -> tuple[float, float, float]:
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy) or 1e-9
    return ((x - a[0]) * dx + (y - a[1]) * dy) / (length * length), 0.0, length


def write_paths(path: Path) -> None:
    """Write the path area's `points` again from `dressing.paths`, the rest of the file as it is."""
    text = path.read_text(encoding="utf-8")
    points = json.dumps(path_points(json.loads(text)), separators=(",", ":"))
    start = text.index('"points": ', text.index('"name": "paths"')) + len('"points": ')
    depth = 0
    for end in range(start, len(text)):
        depth += {"[": 1, "]": -1}.get(text[end], 0)
        if depth == 0:
            break
    path.write_text(text[:start] + points + text[end + 1:], encoding="utf-8")


if __name__ == "__main__":
    for name in sys.argv[1:]:
        write_paths(Path(name).resolve())
        print(f"wrote the paths of {name}; now draw it: python3 tools/ground_shape.py {name}")
