#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The great rune circle's looks (hub awakening HA3, docs/milestones/hub-awakening.md, "The great
rune circle"): the hub's run starter, the biggest rune on the island, drawn at 2x detail from its
own parts, ring by ring. tools/prop_art.py writes its files with every other prop's.

The parts, out from the middle (art pixels; the circle is 272 across, 136 world units):

- a **disc** (radius 77) with a hexagram cut across it and a small ring at its heart;
- an **inner ring** (80 to 82), then a channel of **24 tiny runes** (84 to 96), each a radial
  stroke under a crossbar;
- a **band ring** (99 to 101), then the **six glyphs** (radius 114), each the island's own rune in
  one of the coast's colours (fire, spark, arc, frost, void) and the portal's mana between frost
  and void, a small diamond between each two;
- the **outer ring** (126.5 to 129.5).

Its files (`content/props/rune_circle/`):

- `carving@2x.svg`: asleep, every part cut into the ground: each groove's floor in Stone's shadow
  shade, its lower-right wall in Stone's base (light from the top-left falls in it), a dark outline
  round it: a shade lighter than the dark ground.
- `wake_*@2x.png`: the waking, frames played once (docs/STYLE.md, "Smooth"): a sweep from the
  north (where the Runekeeper's rings come from) round both sides to the south, each glyph, tiny
  rune and stretch of ring lighting in three steps (dim, half, full), the channel darkening under
  the runes as they light; the disc filling with light from its rim inward, each pixel climbing a
  level a frame to its place in the turning bands, the hexagram last. Its last frame is the first
  of the looks it leads into.
- `glyphs@2x.svg` (the six glyphs and the rings, lit), `runes@2x.png` (the tiny runes turning, a
  loop of 12 frames: a rune's spacing a loop) and `disc@2x.png` (the disc's bands of light turning,
  a loop of 12 frames), the portal's palette and its banded swirl as a motif.
- `column_rise@2x.png` (rising, then a loop of light running up it) and `column_sink@2x.png` (its
  light sinking back into the disc, ending clear): a column of light standing in the circle, drawn
  on the floor behind the bodies; `veil_rise@2x.png` and `veil_sink@2x.png`: a few sparks running
  up in front of them, so the wizards in it stand inside the light and still show.
- `flare@2x.png` and `flare_dim@2x.png`: its answer to a hit, awake and asleep: a ring of light
  running out over it in five frames, the sixth clear.
- `rise_motes.svg` (1x): the mote points (the disc and the six glyphs' hearts), never drawn.

Every pixel is a palette colour, fully clear or opaque, and moves by whole pixels; nothing fades.
"""

from __future__ import annotations

import math
import sys
from functools import lru_cache
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from sprite_rules import OUTLINE, PALETTE  # noqa: E402
from staff_art import Canvas  # noqa: E402

# The circle's size in art pixels (2x: 136 world units) and its middle.
SIZE = 272
MID = SIZE / 2.0
WORLD = SIZE // 2

# Radii in art pixels: the rings (middle, half width), the glyphs' and the tiny runes'.
OUTER = (128.0, 1.5)
BAND = (100.0, 1.0)
INNER = (81.0, 1.0)
DISC_RIM = (76.0, 1.0)
DISC = 77.0
GLYPH_AT = 114.0
GLYPH_HALF = 10.5
GLYPH_STROKE = 1.6
CHANNEL = (84.0, 96.0)
RUNES = 24
RUNE_FROM, RUNE_TO, RUNE_BAR = 86.5, 94.0, 2.6
HEX_AT = 68.0
HEART = (13.0, 1.0)

# The six glyphs round the circle, clockwise from the north: their colour (a palette material) and
# their strokes, each a polyline in the glyph's own square (-1 to 1; +y points out of the circle).
GLYPHS: tuple[tuple[str, tuple[tuple[tuple[float, float], ...], ...]], ...] = (
    ("Fire", (((0.0, -1.0), (0.0, 1.0)), ((-0.65, 0.05), (0.0, 0.7), (0.65, 0.05)))),  # the rising
    ("Spark", (((0.0, -1.0), (0.0, 1.0)), ((-0.7, 0.45), (0.7, -0.25)), ((-0.7, -0.6), (-0.25, -0.85)))),  # the bolt
    ("Arc", (((0.0, -1.0), (0.0, 0.0)), ((-0.7, 1.0), (0.0, 0.0), (0.7, 1.0)), ((-0.45, -0.55), (0.45, -0.55)))),  # the fork
    ("Ice", (((0.0, -1.0), (0.0, 1.0)), ((-0.7, -0.45), (0.7, -0.45)), ((-0.7, 0.45), (0.7, 0.45)))),  # the frost
    ("Mana", (((-0.55, -1.0), (-0.55, 1.0), (0.6, 0.4)), ((-0.55, -0.05), (0.6, -0.65)))),  # the hook
    ("Void", (((0.0, -1.0), (0.7, 0.0), (0.0, 1.0), (-0.7, 0.0), (0.0, -1.0)), ((0.0, -0.18), (0.0, 0.18)))),  # the eye
)

# The lit colours of each part: a ramp from its glow round the groove to its brightest heart.
RING_RAMP = (PALETTE["Mana"][1], PALETTE["Ice"][1], PALETTE["Ice"][2])
RUNE_RAMP = (PALETTE["Mana"][1], PALETTE["Mana"][2], PALETTE["Bone"][2])
# The disc's light by level, dark to white-hot (the portal's lens: mana to frost to bone).
DISC_RAMP = (PALETTE["Mana"][0], PALETTE["Mana"][1], PALETTE["Mana"][2], PALETTE["Ice"][1], PALETTE["Ice"][2], PALETTE["Bone"][2])
CARVE_FLOOR = PALETTE["Stone"][0]
CARVE_WALL = PALETTE["Stone"][1]

# The waking (frames), and the loops' frames.
WAKE_FRAMES = 16
SWEEP_FROM, SWEEP_SPAN = 1, 9  # the north lights on frame 1, the south on frame 10
DISC_FROM, DISC_SPAN = 3, 6  # the disc's rim starts on frame 3, its heart on frame 9
HEX_FROM = 12  # the hexagram lights over frames 12 to 14
TURN_FRAMES = 12

# The column of light: its half width, its picture (art pixels) and where its foot stands.
COLUMN_HALF = 56
COLUMN_W, COLUMN_H = 128, 288
COLUMN_FOOT = 56  # its picture's bottom, below the circle's middle (art pixels)
COLUMN_FRAMES = 6
COLUMN_PERIOD = 30  # a streak's dashes repeat this far up (art pixels)

Pixel = tuple[int, int]


# --- geometry ------------------------------------------------------------------------------------


def _polar(x: int, y: int) -> tuple[float, float]:
    """A pixel's distance from the middle and its angle, degrees clockwise from the north."""
    dx, dy = x + 0.5 - MID, y + 0.5 - MID
    return math.hypot(dx, dy), math.degrees(math.atan2(dx, -dy)) % 360.0


def _from_north(angle: float) -> float:
    """How far round from the north an angle is, either way (0 to 180)."""
    return min(angle % 360.0, 360.0 - angle % 360.0)


def _segment(px: float, py: float, a: tuple[float, float], b: tuple[float, float]) -> float:
    ax, ay = a
    bx, by = b
    vx, vy = bx - ax, by - ay
    length = vx * vx + vy * vy
    t = 0.0 if length == 0.0 else max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / length))
    return math.hypot(px - ax - t * vx, py - ay - t * vy)


def _local(x: int, y: int, angle: float, radius: float) -> tuple[float, float]:
    """A pixel in the frame of a mark at `angle` and `radius`: along the circle, and out of it."""
    dx, dy = x + 0.5 - MID, y + 0.5 - MID
    a = math.radians(angle)
    out_x, out_y = math.sin(a), -math.cos(a)
    return dx * out_y * -1.0 + dy * out_x, dx * out_x + dy * out_y - radius


def _ring(r: float, ring: tuple[float, float]) -> float | None:
    """How deep in a ring a radius is (0 on its edge, more inside), None outside it."""
    depth = ring[1] - abs(r - ring[0])
    return depth if depth >= 0.0 else None


def _glyph_depth(x: int, y: int, k: int) -> float | None:
    u, v = _local(x, y, k * 60.0, GLYPH_AT)
    if abs(u) > GLYPH_HALF + 3 or abs(v) > GLYPH_HALF + 3:
        return None
    gu, gv = u / GLYPH_HALF, v / GLYPH_HALF
    near = min(_segment(gu, gv, line[i], line[i + 1]) for line in GLYPHS[k][1] for i in range(len(line) - 1))
    depth = GLYPH_STROKE - near * GLYPH_HALF
    return depth if depth >= 0.0 else None


def _diamond_depth(x: int, y: int, k: int) -> float | None:
    u, v = _local(x, y, k * 60.0 + 30.0, GLYPH_AT)
    depth = 3.2 - (abs(u) + abs(v))
    return depth if depth >= 0.0 else None


def _rune_depth(x: int, y: int, turn: float) -> tuple[int, float] | None:
    """The tiny rune a pixel is on with the runes turned `turn` degrees, and how deep."""
    r, angle = _polar(x, y)
    if not CHANNEL[0] <= r <= CHANNEL[1]:
        return None
    step = 360.0 / RUNES
    j = int(math.floor((angle - turn) / step)) % RUNES
    at = (j + 0.5) * step + turn
    u, v = _local(x, y, at, 0.0)
    stem = 1.0 - _segment(u, v, (0.0, RUNE_FROM), (0.0, RUNE_TO - 1.0))
    bar = 1.0 - _segment(u, v, (-RUNE_BAR, RUNE_TO), (RUNE_BAR, RUNE_TO))
    depth = max(stem, bar)
    return (j, depth) if depth >= 0.0 else None


def _hex_depth(x: int, y: int) -> float | None:
    corners = [(MID + HEX_AT * math.sin(math.radians(a)), MID - HEX_AT * math.cos(math.radians(a))) for a in range(0, 360, 60)]
    px, py = x + 0.5, y + 0.5
    near = min(_segment(px, py, corners[i], corners[(i + 2) % 6]) for i in range(6))
    depth = 1.0 - near
    return depth if depth >= 0.0 else None


# --- the parts, found once ---------------------------------------------------------------------


@lru_cache(maxsize=None)
def _parts() -> dict[Pixel, tuple[str, int, float]]:
    """Every pixel cut into the ground: its part (`outer`, `band`, `inner`, `rim`, `glyph`, `diamond`,
    `rune`, `hex`, `heart`), which one (a glyph's or a rune's number, else 0) and how deep in it."""
    found: dict[Pixel, tuple[str, int, float]] = {}
    for y in range(SIZE):
        for x in range(SIZE):
            r, _ = _polar(x, y)
            if r > OUTER[0] + OUTER[1] + 1:
                continue
            hit: tuple[str, int, float] | None = None
            for name, ring in (("outer", OUTER), ("band", BAND), ("inner", INNER), ("rim", DISC_RIM), ("heart", HEART)):
                depth = _ring(r, ring)
                if depth is not None:
                    hit = (name, 0, depth)
            if hit is None and abs(r - GLYPH_AT) <= GLYPH_HALF + 3:
                for k in range(6):
                    depth = _glyph_depth(x, y, k)
                    if depth is None:
                        depth = _diamond_depth(x, y, k)
                        if depth is not None:
                            hit = ("diamond", k, depth)
                    else:
                        hit = ("glyph", k, depth)
                    if hit is not None:
                        break
            if hit is None:
                rune = _rune_depth(x, y, 0.0)
                if rune is not None:
                    hit = ("rune", rune[0], rune[1])
            if hit is None and r < DISC_RIM[0] - 2:
                depth = _hex_depth(x, y)
                if depth is not None:
                    hit = ("hex", 0, depth)
                elif r <= 3.0:
                    hit = ("heart", 0, 1.0)
            if hit is not None:
                found[(x, y)] = hit
    return found


def _around(cut: set[Pixel]) -> set[Pixel]:
    """The pixels touching `cut` (8 ways) that are not in it: its outline."""
    ring: set[Pixel] = set()
    for x, y in cut:
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                p = (x + dx, y + dy)
                if p not in cut and 0 <= p[0] < SIZE and 0 <= p[1] < SIZE:
                    ring.add(p)
    return ring


def _canvas(frames: int = 1, width: int = SIZE, height: int = SIZE) -> Canvas:
    return Canvas(width * frames, height)


# --- asleep: the carving ---------------------------------------------------------------------------


def carving() -> Canvas:
    parts = _parts()
    cut = set(parts)
    canvas = _canvas()
    for x, y in _around(cut):
        canvas.pixels[y][x] = OUTLINE
    for x, y in cut:
        # The groove's lower-right wall catches the light from the top-left; its floor is in shadow.
        canvas.pixels[y][x] = CARVE_WALL if (x + 1, y + 1) not in cut or (x + 1, y) not in cut else CARVE_FLOOR
    return canvas


# --- awake: the glyphs and rings, the tiny runes, the disc -------------------------------------------


def _ramp_of(part: str, k: int) -> tuple[str, str, str]:
    if part in ("glyph", "diamond"):
        return PALETTE[GLYPHS[k][0]]
    if part == "rune":
        return RUNE_RAMP
    return RING_RAMP


def _stage_colour(ramp: tuple[str, str, str], depth: float, stage: int) -> str:
    """A lit groove pixel's colour at a stage of its lighting (1 dim, 2 half, 3 full): its heart
    (a pixel deep or more) a step brighter than its edge."""
    heart = depth >= 1.0
    if stage <= 1:
        return ramp[0]
    if stage == 2:
        return ramp[1] if heart else ramp[0]
    return ramp[2] if heart else ramp[1]


def _sweep_stage(angle: float, frame: int) -> int:
    """How far a part at `angle` has lit by `frame` (0 dark, 1 to 3), the sweep from the north."""
    start = SWEEP_FROM + int(math.floor(_from_north(angle) / 180.0 * SWEEP_SPAN))
    return max(0, min(3, frame - start + 1))


def _part_angle(x: int, y: int, part: str, k: int) -> float:
    """Where a part stands round the circle: a glyph and its diamond lights as one, as a tiny rune
    does; a ring lights pixel by pixel."""
    if part == "glyph":
        return k * 60.0
    if part == "diamond":
        return k * 60.0 + 30.0
    if part == "rune":
        return (k + 0.5) * 360.0 / RUNES
    return _polar(x, y)[1]


GLYPH_LAYER = ("outer", "band", "inner", "glyph", "diamond")


def _glyphs_into(canvas: Canvas, ox: int, frame: int | None) -> None:
    """The glyphs and the rings lit (frame None: at rest, all full) at `ox` across the canvas."""
    parts = _parts()
    lit: dict[Pixel, tuple[str, int, float, int]] = {}
    for (x, y), (part, k, depth) in parts.items():
        if part not in GLYPH_LAYER:
            continue
        stage = 3 if frame is None else _sweep_stage(_part_angle(x, y, part, k), frame)
        if stage:
            lit[(x, y)] = (part, k, depth, stage)
    full = {p for p, v in lit.items() if v[3] == 3}
    # The glow round each fully lit groove, in its ramp's dark shade, on the carving's outline.
    for x, y in _around(full):
        if (x, y) in parts:
            continue
        near = next(((parts[q][0], parts[q][1]) for q in ((x + dx, y + dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) if q in full), None)
        if near is not None:
            canvas.pixels[y][ox + x] = _ramp_of(*near)[0]
    for (x, y), (part, k, depth, stage) in lit.items():
        canvas.pixels[y][ox + x] = _stage_colour(_ramp_of(part, k), depth, stage)


def glyphs() -> Canvas:
    canvas = _canvas()
    _glyphs_into(canvas, 0, None)
    return canvas


def _runes_into(canvas: Canvas, ox: int, turn: float, frame: int | None) -> None:
    """The channel of tiny runes, turned `turn` degrees, lit (frame None: at rest, all full; the
    waking lights them where they are carved, so it never turns)."""
    channel: set[Pixel] = set()
    on: dict[Pixel, tuple[int, float]] = {}
    for y in range(SIZE):
        for x in range(SIZE):
            r, angle = _polar(x, y)
            if not CHANNEL[0] - 0.5 <= r <= CHANNEL[1] + 0.5:
                continue
            if frame is not None and _sweep_stage(angle, frame) == 0:
                continue
            channel.add((x, y))
            rune = _rune_depth(x, y, turn)
            if rune is not None:
                on[(x, y)] = rune
    staged = {p: (3 if frame is None else _sweep_stage((j + 0.5) * 360.0 / RUNES + turn, frame)) for p, (j, _) in on.items()}
    glow = _around({p for p, s in staged.items() if s == 3})
    for x, y in channel:
        # The channel's floor goes dark under the runes as they light.
        canvas.pixels[y][ox + x] = RUNE_RAMP[0] if (x, y) in glow else OUTLINE
    for (x, y), (j, depth) in on.items():
        stage = staged[(x, y)]
        if stage:
            canvas.pixels[y][ox + x] = _stage_colour(RUNE_RAMP, depth, stage)


def runes() -> Canvas:
    canvas = _canvas(TURN_FRAMES)
    step = 360.0 / RUNES / TURN_FRAMES
    for f in range(TURN_FRAMES):
        _runes_into(canvas, f * SIZE, f * step, None)
    return canvas


def _disc_level(r: float, angle: float, phase: float) -> int:
    """The disc's light at a pixel with its bands turned by `phase` (0 to 2 is a loop): a bright
    heart, and three arms of a step brighter swirling out to the rim."""
    rn = r / DISC
    base = 1.0 + 3.2 * (1.0 - rn) ** 1.4
    # Six bands a turn (an even count, so the swirl closes on itself): three bright arms.
    s = rn * 4.0 + angle / 360.0 * 6.0 - phase
    arm = 1 if int(math.floor(s)) % 2 == 0 else 0
    if r < 6.0:
        return len(DISC_RAMP) - 1
    return max(0, min(len(DISC_RAMP) - 1, int(round(base)) + arm))


def _disc_into(canvas: Canvas, ox: int, phase: float, frame: int | None) -> None:
    """The disc's light, its bands turned `phase`; during the waking (`frame`) each pixel climbs a
    level a frame from when the fill reaches it, the rim first; the hexagram and the heart last."""
    parts = _parts()
    for y in range(SIZE):
        for x in range(SIZE):
            r, angle = _polar(x, y)
            if r > DISC:
                continue
            part = parts.get((x, y), ("", 0, 0.0))[0]
            if part in ("hex", "heart") and r < DISC_RIM[0] - 2:
                levels = [PALETTE["Ice"][1], PALETTE["Ice"][2], PALETTE["Bone"][2]]
                step = 2 if frame is None else frame - HEX_FROM
                if step >= 0:
                    canvas.pixels[y][ox + x] = levels[min(step, 2)]
                    continue
            if part == "rim":
                want = 3
            else:
                want = _disc_level(r, angle, phase)
            if frame is not None:
                start = DISC_FROM + int(math.floor((1.0 - r / DISC) * DISC_SPAN))
                if frame < start:
                    continue
                want = min(want, frame - start)
            canvas.pixels[y][ox + x] = DISC_RAMP[want]


def disc() -> Canvas:
    canvas = _canvas(TURN_FRAMES)
    for f in range(TURN_FRAMES):
        _disc_into(canvas, f * SIZE, 2.0 * f / TURN_FRAMES, None)
    return canvas


# --- the waking ------------------------------------------------------------------------------------


def wake_glyphs() -> Canvas:
    canvas = _canvas(WAKE_FRAMES)
    for f in range(WAKE_FRAMES):
        _glyphs_into(canvas, f * SIZE, f)
    return canvas


def wake_runes() -> Canvas:
    canvas = _canvas(WAKE_FRAMES)
    for f in range(WAKE_FRAMES):
        _runes_into(canvas, f * SIZE, 0.0, f)
    return canvas


def wake_disc() -> Canvas:
    canvas = _canvas(WAKE_FRAMES)
    for f in range(WAKE_FRAMES):
        _disc_into(canvas, f * SIZE, 0.0, f)
    return canvas


# --- the column of light -------------------------------------------------------------------------
#
# Two layers: the pillar itself, on the floor behind the bodies (streaks a pixel apart, brightest in
# the middle, its light running up it in long dashes, thinning toward a ragged top), and a veil of
# sparks in front of them (few, short), so the wizards in it stand inside the light and still show.


def _streaks(spacing: int, front: bool) -> list[tuple[int, str, int, int]]:
    """The column's streaks, two pixels wide, mirrored about its middle: where across (its left
    pixel, from the picture's left), its colour, where its dashes start in their period, and how
    high it reaches (art pixels above its foot)."""
    found: list[tuple[int, str, int, int]] = []
    mid = COLUMN_W // 2
    for k in range(-COLUMN_HALF, COLUMN_HALF + 1):
        x = -1 + spacing * k + (spacing // 2 if front else 0)
        if x < -COLUMN_HALF or x + 1 >= COLUMN_HALF:
            continue
        # The same on both sides: a streak and its mirror share a key.
        key = abs(2 * x + 2)
        edge = key >= 2 * COLUMN_HALF - 8
        middle = key < COLUMN_HALF * 0.9
        n = key // (2 * spacing)
        if front:
            colour = PALETTE["Bone"][2] if n % 2 == 0 else PALETTE["Ice"][2]
        else:
            colour = PALETTE["Ice"][1] if edge else (PALETTE["Ice"][2] if middle else (PALETTE["Mana"][2] if n % 3 == 1 else PALETTE["Ice"][1]))
        phase = (key * 13 + (7 if x < 0 else 0)) % COLUMN_PERIOD
        # Highest in the middle, a ragged top: each streak its own reach.
        reach = COLUMN_H - 12 - ((key * 37) % 40) - key * key // (4 * COLUMN_HALF)
        if front:
            reach = int(reach * 0.8)
        found.append((mid + x, colour, phase, reach))
    return found


def _foot(dx: int) -> int:
    """How far above the picture's bottom a streak at `dx` from the middle starts: on the disc's
    near rim, so the column stands on the circle as a drum of light."""
    return COLUMN_FOOT - int(round(math.sqrt(max(0.0, COLUMN_HALF * COLUMN_HALF - dx * dx))))


def _column_into(canvas: Canvas, ox: int, height_share: float, run: int, front: bool) -> None:
    """The column (or its veil) at `height_share` of its height, its dashes run `run` pixels up."""
    mid = COLUMN_W // 2
    for left, colour, phase, reach in _streaks(6 if front else 3, front):
        foot = _foot(left - mid) + (10 if front else 0)
        top = int(round(reach * height_share))
        for up in range(top):
            dash = (up + phase - run) % COLUMN_PERIOD
            if front:
                length = 4
            else:
                # Long dashes low down, shorter higher up: the column thins as it rises.
                length = max(6, COLUMN_PERIOD - 2 - up * 24 // max(reach, 1))
            if dash >= length:
                continue
            # The brightest light at the dash's head, where it runs.
            shade = PALETTE["Bone"][2] if not front and dash >= length - 3 and up < reach * 0.7 else colour
            y = COLUMN_H - 1 - foot - up
            if 0 <= y < COLUMN_H:
                for dx in (0, 1):
                    canvas.pixels[y][ox + left + dx] = shade


def _rise(front: bool) -> Canvas:
    canvas = _canvas(COLUMN_FRAMES * 2, COLUMN_W, COLUMN_H)
    for f in range(COLUMN_FRAMES):
        _column_into(canvas, f * COLUMN_W, (f + 1) / COLUMN_FRAMES, 0, front)
    for f in range(COLUMN_FRAMES):
        _column_into(canvas, (COLUMN_FRAMES + f) * COLUMN_W, 1.0, f * COLUMN_PERIOD // COLUMN_FRAMES, front)
    return canvas


def _sink(front: bool) -> Canvas:
    canvas = _canvas(COLUMN_FRAMES + 1, COLUMN_W, COLUMN_H)
    for f in range(COLUMN_FRAMES):
        _column_into(canvas, f * COLUMN_W, (COLUMN_FRAMES - f) / COLUMN_FRAMES, 0, front)
    return canvas


def column_rise() -> Canvas:
    """The pillar rising over its first frames (a sixth of its height a frame), then its light
    running up it, a loop of COLUMN_FRAMES frames."""
    return _rise(False)


def column_sink() -> Canvas:
    """The pillar's light sinking back into the disc, a sixth a frame, the last frame clear."""
    return _sink(False)


def veil_rise() -> Canvas:
    """The veil of sparks in front of the bodies, rising and running as the pillar does."""
    return _rise(True)


def veil_sink() -> Canvas:
    """The veil sinking with the pillar."""
    return _sink(True)


# --- the flare: its answer to a hit ---------------------------------------------------------------

FLARE_FRAMES = 6
FLARE_RADII = (74.0, 86.0, 98.0, 110.0, 122.0)


def _flare(colours: tuple[str, ...]) -> Canvas:
    """A ring of light running out from the disc's rim to the outer ring, a frame a step (two pixels
    thick, in `colours` by frame, cooling as it goes), its last frame clear: a hit answered, nothing
    changed."""
    canvas = _canvas(FLARE_FRAMES)
    for f, radius in enumerate(FLARE_RADII):
        for y in range(SIZE):
            for x in range(SIZE):
                r, _ = _polar(x, y)
                if abs(r - radius) <= 1.0:
                    canvas.pixels[y][f * SIZE + x] = colours[f]
    return canvas


def flare() -> Canvas:
    """Awake: white-hot to frost to mana."""
    return _flare((PALETTE["Bone"][2], PALETTE["Bone"][2], PALETTE["Ice"][2], PALETTE["Ice"][1], PALETTE["Mana"][2]))


def flare_dim() -> Canvas:
    """Asleep: a faint stir through the carving, in its stone and the night's mana."""
    return _flare((PALETTE["Stone"][2], PALETTE["Stone"][2], PALETTE["Stone"][1], PALETTE["Mana"][1], PALETTE["Mana"][0]))


# --- the mote points -------------------------------------------------------------------------------


def mote_points() -> list[tuple[int, int]]:
    """Where its motes rise from, a world pixel each: scattered over the disc (a jittered lattice,
    never a grid) and the six glyphs' hearts."""
    points: set[tuple[int, int]] = set()
    half = WORLD / 2.0
    for gy in range(-36, 37, 6):
        for gx in range(-36, 37, 6):
            jx = ((gx * 7 + gy * 13) % 5) - 2
            jy = ((gx * 11 + gy * 3) % 5) - 2
            x, y = gx + jx, gy + jy
            if x * x + y * y <= 34 * 34:
                points.add((int(half + x), int(half + y)))
    for k in range(6):
        a = math.radians(k * 60.0)
        points.add((int(half + 57 * math.sin(a)), int(half - 57 * math.cos(a))))
    return sorted(points)
