# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""What struck things are made of: how each material rings (struck.py plays them;
recipe.py checks their names). Data only, standard library only."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Material:
    ratios: tuple[float, ...]  # its first modes, over the lowest
    modes: int  # how many modes ring
    spread: float  # how far apart the modes past `ratios` are, as a share of the last
    uneven: float  # how far a mode strays from its place, as a share
    t60: float  # seconds a mode at 400 Hz takes to die (60 dB)
    damping: float  # how much sooner a higher mode dies (a power of its frequency)
    tilt: float  # how much weaker a higher mode is
    doublet: float = 0.0  # Hz between a mode's two halves: a slow beat
    bend: float = 0.0  # how sharp it starts, as a share
    noise: float = 0.0  # the crumble of the touch, by the ring
    noise_time: float = 0.02


MATERIALS: dict[str, Material] = {
    # Fibres eat the high modes: a knock with a note in it.
    "wood": Material((1.0, 2.57, 4.35, 6.9, 9.6), 10, 0.13, 0.08, 0.16, 0.8, 0.25, noise=0.25, noise_time=0.012),
    # Many crowded modes, all short: a clack with no note.
    "stone": Material((1.0, 1.37, 1.83, 2.21, 2.9, 3.4), 18, 0.11, 0.12, 0.09, 0.5, -0.05, noise=0.5, noise_time=0.03),
    "metal": Material((1.0, 2.01, 2.76, 3.94, 5.4, 7.13, 8.93), 14, 0.12, 0.03, 1.7, 0.45, 0.15, 1.7, noise=0.1),
    # Thick heavy iron: longer and darker.
    "iron": Material((1.0, 1.59, 2.41, 3.32, 4.18, 5.44, 6.8), 14, 0.1, 0.05, 1.1, 0.7, 0.3, 1.2, noise=0.25),
    "coin": Material((1.0, 1.73, 2.33, 3.91, 4.11), 7, 0.2, 0.02, 0.8, 0.5, 0.15, 6.0, noise=0.12, noise_time=0.006),
    "glass": Material((1.0, 2.32, 4.25, 6.63, 9.38), 8, 0.2, 0.02, 0.9, 0.55, 0.45, 1.1, noise=0.06, noise_time=0.006),
    # Glass with water's damping, its high waves running ahead of its low: a crack that chirps down.
    "ice": Material((1.0, 1.51, 2.27, 2.94, 4.1, 5.6), 14, 0.13, 0.09, 0.3, 0.55, 0.1, 2.0, bend=0.16, noise=0.45,
                    noise_time=0.018),
    # Thick old rope: no note, a few dull, crowded modes that are gone at once.
    "cord": Material((1.0, 1.31, 1.74, 2.3, 3.1), 8, 0.2, 0.15, 0.05, 0.6, 0.5, noise=0.6, noise_time=0.012),
    "bone": Material((1.0, 2.2, 3.6, 5.9), 9, 0.17, 0.1, 0.11, 0.55, 0.15, noise=0.35, noise_time=0.01),
    # A thin steel edge held in a hand: bending and twisting modes far from any chord, none the loudest, choked at
    # once. A tick of steel, never a bell.
    "thin_steel": Material((1.0, 1.43, 2.14, 2.76, 3.71, 5.4), 8, 0.27, 0.06, 0.15, 0.3, -0.05, 9.0, noise=0.2, noise_time=0.004),
}
