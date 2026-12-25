# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The rooms a sound can be in (space.py builds them; recipe.py checks their names). Data only."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Room:
    seconds: float  # how long it rings (60 dB, the middle of its range)
    gap: float  # seconds before the walls answer
    reflections: int
    early: float  # the share of its energy in the first reflections
    dull: float  # Hz where its high end dies twice as fast as its middle
    low: float  # how much longer its low end rings
    tilt: float  # dB an octave its answer falls above 360 Hz


ROOMS: dict[str, Room] = {
    "close": Room(0.28, 0.004, 7, 0.5, 2200.0, 1.0, 2.0),
    "chamber": Room(0.8, 0.009, 9, 0.35, 2600.0, 1.15, 1.5),
    "crypt": Room(1.7, 0.016, 10, 0.3, 1500.0, 1.3, 2.5),
    "hall": Room(2.6, 0.024, 12, 0.18, 2300.0, 1.25, 1.5),
    "open": Room(1.5, 0.05, 5, 0.25, 900.0, 1.2, 4.0),
}
