# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 video2.py REPO OUT: OUT/graveyard_voice.mp4 from listen.py's render: two minutes with the voice, the
same phrase by the voice, a cello and three singers, then with the fight's layer."""
import subprocess
import sys
from pathlib import Path

import numpy as np

REPO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
sys.path[:0] = [str(REPO / "tools"), str(Path(__file__).parent)]
from acoustic.dsp import RATE
from build import save
from video import card

got = np.load(OUT / "full.npz")
at = lambda bar: int(got["bars"][bar] * RATE)


def cut(x, a, b):
    y = x[at(a):at(b)].astype(float)
    fade = int(1.2 * RATE)
    if a:
        y[:fade // 4] *= np.linspace(0, 1, fade // 4)[:, None]
    y[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
    return y


voice, both = got["voice"], got["voice"] + got["fight"]
SHOWS = [(cut(voice, 0, 28), "", "Two minutes of the piece", "the lone voice, as it would play in a quiet room"),
         (cut(voice, 2, 9), "1", "One voice alone", "the same phrase, three ways"),
         (cut(got["cello"], 2, 9), "2", "A cello instead of the voice", "the same phrase, three ways"),
         (cut(got["three"], 2, 9), "3", "Three singers together", "the same phrase, three ways"),
         (cut(both, 30, 40), "", "In a fight", "a second layer joins: a soft drum and plucked low strings")]
sound, show, t = [], [], 0.0
for k, (y, letter, title, line) in enumerate(SHOWS):
    y = np.concatenate([y, np.zeros((2 * RATE, 2))])
    card(OUT / f"v{k}.png", letter, title, line)
    print(f"{int(t // 60)}:{t % 60:04.1f} {letter} {title} ({len(y) / RATE:.1f} s)")
    sound.append(y), show.append((OUT / f"v{k}.png", len(y) / RATE))
    t += len(y) / RATE
whole = np.concatenate(sound) * 10 ** (4 / 20)
print("peak", np.abs(whole).max())
save(OUT / "voice.wav", whole)
(OUT / "cards2.txt").write_text("".join(f"file '{f.resolve()}'\nduration {s:.3f}\n" for f, s in show) + f"file '{show[-1][0].resolve()}'\n")
subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", str(OUT / "cards2.txt"), "-i", str(OUT / "voice.wav"),
                "-vf", "fps=10,format=yuv420p", "-c:v", "libx264", "-crf", "24", "-g", "50", "-c:a", "aac", "-b:a", "128k", "-t", f"{t:.2f}",
                "-movflags", "+faststart", str(OUT / "graveyard_voice.mp4")], check=True)
