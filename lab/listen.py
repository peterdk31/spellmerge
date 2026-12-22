# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 listen.py REPO OUT: the whole piece rendered three ways, OUT/full.npz and what it measures."""
import concurrent.futures as cf
import hashlib
import multiprocessing
import sys
import time
from pathlib import Path

import numpy as np

REPO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
sys.path[:0] = [str(REPO / "tools"), str(Path(__file__).parent)]
import full
import sound
from acoustic import analyse, meter, render, score as scores
from acoustic.dsp import RATE


def job(a):
    """One instrument's part, kept by what it is made of, so a changed line renders that line only."""
    t, (made, name) = time.time(), a
    said = repr((made["instruments"][name], scores.played(made, name), scores.loop_samples(made)))
    file = OUT / "stems" / f"{hashlib.sha256(said.encode()).hexdigest()[:20]}.npy"
    if not file.exists():
        file.parent.mkdir(exist_ok=True)
        np.save(file, render._stem(made, name))
    return np.load(file), time.time() - t


if __name__ == "__main__":
    patches = sound.load_patches(REPO)
    made = {who: scores.validate(full.score(who), patches) for who in full.LONE}
    base = made["voice"]
    jobs = [(base, n) for n in base["instruments"]] + [(made[w], "voice") for w in ("three", "cello")]
    with cf.ProcessPoolExecutor(4, mp_context=multiprocessing.get_context("fork")) as pool:
        got = list(pool.map(job, jobs))
    print({f"{n}": round(s, 1) for (_, n), (_, s) in zip(jobs, got)})
    parts = {n: x for (_, n), (x, _) in zip(jobs, got)}
    lone = {"voice": got[0][0], "three": got[-2][0], "cello": got[-1][0]}
    keep = {}
    for who, line in lone.items():
        mine = {**parts, "voice": line}
        render.stems = lambda s, w=None: mine
        out = render.music(made[who])
        if who == "voice":
            level = 10 ** ((-25 - meter.integrated(out["graveyard_rooms"])) / 20)
            keep["fight"] = out["graveyard_rooms_fight"] * level
        keep[who] = out["graveyard_rooms"] * level
    clock = scores.clock(base)
    np.savez(OUT / "full.npz", bars=np.array([clock.at(b * 4) for b in range(53)]), **{k: v.astype("f4") for k, v in keep.items()})
    for k, v in keep.items():
        m = analyse.measure(v, loop=True)
        print(k, {q: round(m[q], 1) for q in ("seconds", "lufs", "peak", "centroid", "top", "seam_db")})
    print("both", round(meter.integrated(keep["voice"] + keep["fight"]), 1))
    print("by section", [(n, round(meter.integrated(keep["voice"][int(clock.at(a * 4) * RATE):int(clock.at(b * 4) * RATE)]), 1))
                         for n, a, b in zip(base["form"], (0, 12, 20, 30, 36, 46), (12, 20, 30, 36, 46, 52))])
    analyse.picture(keep["voice"], OUT / "full.png")
