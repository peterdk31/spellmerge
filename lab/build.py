# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 build.py REPO OUT: renders the sketches to OUT/<letter>.wav (levelled as the game's music) and measures them."""
import multiprocessing
import sys
import time
import wave
from pathlib import Path

import numpy as np

REPO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
sys.path[:0] = [str(REPO / "tools"), str(Path(__file__).parent)]
import own
import sketches
import sound
from acoustic import analyse, meter, render, score as scores
from acoustic.dsp import RATE


def save(path, x):
    with wave.open(str(path), "wb") as f:
        f.setnchannels(2), f.setsampwidth(2), f.setframerate(RATE)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    multiprocessing.set_start_method("fork")
    own.register()
    patches = sound.load_patches(REPO)
    OUT.mkdir(exist_ok=True)
    for name in sys.argv[3:] or sketches.SKETCHES:
        t0 = time.time()
        score = scores.validate(sketches.SKETCHES[name], patches)
        parts = render.stems(score)
        whole, render.stems = render.stems, lambda s, w=None: parts
        x = render.music(score)["sketch"]
        render.stems = whole
        x *= 10 ** ((-25.0 - meter.integrated(x)) / 20)
        save(OUT / f"{name}.wav", x)
        analyse.picture(x, OUT / f"{name}.png")
        m = analyse.measure(x)
        print(name, f"{time.time() - t0:.0f}s", {k: round(v, 1) for k, v in m.items()})
        print("  level by 4 s:", [round(meter.momentary_max(x[i:i + 4 * RATE]), 1) for i in range(0, len(x) - RATE, 4 * RATE)])
        for part, y in parts.items():
            print(f"  {part:8} centroid {analyse.measure(y)['centroid']:.0f} Hz")
