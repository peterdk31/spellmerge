#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The Bound Three's body (content/bosses/bound_three/), cut into its loose parts from the design the
owner picked, the Braid (docs/BOSS-DESIGN.md, tools/boss_designs/bound.py): the twisted shaft, a neck
and a head for each of the three, the fire of one, and the cord with its loose ends.

    python3 tools/bound_art.py            # write the pictures and print each part's numbers
    python3 tools/bound_art.py --check    # write nothing, fail when one differs
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "content/bosses/bound_three"
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools/boss_designs"))
import bound  # noqa: E402
import sprite_rules as sr  # noqa: E402
from shapes import Part, along, band, grown, limb, moved, relit  # noqa: E402

GROWN = 0.86
# The shaft from its foot, as the design has it standing still, and where the necks leave it.
AXIS = [(0.0, 0.0), (9.0, -34.0), (1.0, -68.0), (8.0, -98.0)]
TOP = AXIS[-1]
# Each head: where it stands from the top, its size and tilt, and how thick its neck is.
HEADS = {"flare": ((-33.0, -20.0), 0.84, -0.1, 5.2), "rime": ((32.0, -22.0), 0.82, 0.12, 5.2), "cairn": ((-1.0, -44.0), 0.98, 0.04, 6.0)}
# A head's frames, in the order `HeadPart.Look` names them.
MOODS = ("", "left", "fierce", "fierce_left", "dazed", "asleep")
FLAMES = 6
# Where each of the three's own shafts ends, from its foot, once they are apart.
STAFF_TOPS = {"flare": (0.0, -72.0), "rime": (-7.0, -66.0), "cairn": (0.0, -64.0)}
# The cord's windings at each stage, low ones then high ones: it loses them as its health goes.
WINDINGS = ((2, 3), (1, 3), (0, 3), (0, 2), (0, 1))


def _frame(frames: list[list[Part]], width: int, height: int, at: tuple[float, float]) -> tuple[sr.Canvas, tuple[int, int], tuple[float, float]]:
    """`frames` side by side in cells of width x height, what is drawn about (0, 0) standing `at` in each."""
    return sr.strip([[moved(p, at[0], at[1]) for p in parts] for parts in frames], width, height), (width, height), at


def _grown(parts: list[Part], scale: float = GROWN) -> list[Part]:
    return grown(parts, scale, (0.0, 0.0))


def shaft() -> list[Part]:
    foot = [limb([(-1.0, -5.0), (0.0, 1.0)], [8.6, 7.0], material="Stone"), band(AXIS, 0.07, 8.4, 2.0, material="Spark")]
    return _grown(bound._braid(AXIS, 5.2, 4.9, 2.3) + foot)


def neck(name: str) -> list[Part]:
    """From where it leaves the shaft, (0, 0)."""
    to, _, _, r = HEADS[name]
    bend = (to[0] * 0.72, -2.0 + to[1] * (0.2 if name != "cairn" else 0.5))
    return _grown([limb([(0.0, 3.0), bend, to], [6.0, r, r * 0.92], seed=2 + list(HEADS).index(name), **bound.WOOD)])


def head(name: str, parts: list[Part]) -> list[Part]:
    return bound.turned(parts, (0.0, 0.0), HEADS[name][2], None, HEADS[name][1] * GROWN)


def cord(low: int, high: int) -> list[Part]:
    """From the shaft's foot."""
    out: list[Part] = []
    for t, n in ((0.3, low), (0.9, high)):
        out += [relit(band(AXIS, t + 0.036 * k, 9.8, 2.8, 2.0, **bound.CORD), 0.0, 0.42) for k in range(n)]
    x, y = along(AXIS, 0.94)[0]
    out += _knot((x, y)) if high > 1 else []
    return _grown(out)


def _knot(at: tuple[float, float]) -> list[Part]:
    x, y = at
    return [bound._rope([(x - 10, y + 4), (x - 8, y - 5), (x + 1, y - 5), (x + 3, y + 3)], 3.8), bound._rope([(x - 10, y - 1), (x - 3, y + 3), (x + 3, y + 5)], 3.9)]


def ends() -> list[Part]:
    """The cord's two loose ends, from its knot."""
    return _grown(bound._ends((0.0, 0.0), 0.0)[:-2])


def staff(name: str) -> list[Part]:
    """One of the three on its own, from its foot: a plain old shaft, a collar of its head's kind, and what is
    left of the cord on it."""
    lean = {"flare": -4.0, "rime": 4.0, "cairn": 1.0}[name]
    axis = [(0.0, 0.0), (lean * 0.4, -26.0), (-lean * 0.6, -50.0), STAFF_TOPS[name]]
    thick = {"flare": 1.0, "rime": 0.95, "cairn": 1.2}[name]
    collar = {"flare": "Oil", "rime": "Ice", "cairn": "Stone"}[name]
    out = [limb(axis, [4.0 * thick, 4.8 * thick, 5.0 * thick, 5.2 * thick], seed=5 + list(HEADS).index(name), **bound.WOOD)]
    out += [limb([(0.0, -4.0), (0.0, 1.0)], [5.4 * thick, 4.4 * thick], material="Stone"), band(axis, 0.1, 5.4 * thick, 1.6, material="Spark")]
    out += [band(axis, 0.86, 6.0 * thick, 2.6, material=collar)]
    out += [relit(band(axis, 0.5 + 0.06 * k, 6.2 * thick, 2.4, 2.0, **bound.CORD), 0.0, 0.42) for k in range(2)]
    x, y = along(axis, 0.52)[0]
    side = -1.0 if name == "flare" else 1.0
    out += [bound._rope([(x + 5 * side, y), (x + 11 * side, y + 6), (x + 9 * side, y + 15)], 1.7)]
    return _grown(out)


def pictures() -> dict[str, tuple[sr.Canvas, tuple[int, int], tuple[float, float]]]:
    out = {
        "shaft": _frame([shaft()], 34, 100, (13.0, 92.0)),
        "cord": _frame([cord(*n) for n in WINDINGS], 34, 100, (13.0, 92.0)),
        "ends": _frame([ends()], 40, 32, (36.0, 10.0)),
        "flare_mane": _frame([head("flare", bound.flare_mane(k / FLAMES)) for k in range(FLAMES)], 40, 40, (32.0, 29.0)),
    }
    cells = {"flare": (28, 26, (12.0, 13.0)), "rime": (40, 46, (21.0, 23.0)), "cairn": (42, 48, (20.0, 28.0))}
    drawn = {"flare": bound.flare_knot, "rime": bound.rime, "cairn": bound.cairn}
    necks = {"flare": (42, 34, (35.0, 25.0)), "rime": (42, 34, (7.0, 25.0)), "cairn": (18, 54, (9.0, 45.0))}
    for name in HEADS:
        out[name + "_head"] = _frame([head(name, drawn[name](mood)) for mood in MOODS], *cells[name])
        out[name + "_neck"] = _frame([neck(name)], *necks[name])
    for name in HEADS:
        out[f"{name}_staff/staff"] = _frame([staff(name)], 34, 78, (17.0, 70.0))
    return out


def main(argv: list[str]) -> int:
    differs = 0
    for name, (canvas, cell, at) in pictures().items():
        path = OUT / f"{name}@2x.png"
        if "--check" in argv:
            if not path.exists() or path.read_bytes() != canvas.png():
                print(f"{path.relative_to(ROOT)} differs from its rules: run tools/bound_art.py")
                differs = 1
            continue
        path.write_bytes(canvas.png())
        # A part's offset puts the middle of its cell round its pivot, in art pixels.
        print(f"{name}: cell {cell}, offset {tuple(round((c / 2 - a) * 2) for c, a in zip(cell, at))}")
    if "--check" not in argv:
        x, y = TOP
        print("necks at", (round(x * GROWN * 2), round(y * GROWN * 2)), "heads at", {n: tuple(round(v * GROWN * 2) for v in h[0]) for n, h in HEADS.items()})
        kx, ky = along(AXIS, 0.94)[0]
        print("staffs' tops at", {n: tuple(round(v * GROWN * 2) for v in at) for n, at in STAFF_TOPS.items()})
        print("ends at", (round((kx - 4) * GROWN * 2), round(ky * GROWN * 2)))
    return differs


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
