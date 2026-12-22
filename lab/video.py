# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""python3 video.py REPO OUT: OUT/graveyard_music.mp4 from build.py's files: each sketch, five seconds of
silence, the first twenty seconds of the boss's piece."""
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
sys.path[:0] = [str(REPO / "tools"), str(Path(__file__).parent)]
from acoustic import analyse
from acoustic.dsp import RATE
from build import save

LOUDER = 10 ** (4 / 20)  # all of it 4 dB over the game's level, so a phone or laptop plays it well
SAYS = {"A": ("A far voice", "One voice far off, a low bed, plucked basses like a slow heart, a cello answering"),
        "B": ("The old music box", "A music box that keeps starting the tune, plucked strings, a cello; it stops midway"),
        "C": ("The procession", "Low strings that swell and stop, men's voices, a slow drum, one bell")}
font = lambda size, bold=False: ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/DejaVuSans{'-Bold' if bold else ''}.ttf", size)


def card(path, letter, title, line, dim=False):
    im = Image.new("RGB", (1280, 720), (14, 18, 28))
    d = ImageDraw.Draw(im)
    ink = (110, 120, 140) if dim else (226, 232, 242)
    d.text((640, 250), letter, font=font(200, True), fill=(60, 80, 120) if dim else (120, 165, 235), anchor="mm")
    d.text((640, 440), title, font=font(48, True), fill=ink, anchor="mm")
    d.text((640, 520), line, font=font(24), fill=ink, anchor="mm")
    im.save(path)


if __name__ == "__main__":
    boss = analyse.read(REPO / "audio/music/staff_graveyard/staff_graveyard.ogg")[:20 * RATE].copy()
    boss[-int(1.5 * RATE):] *= np.linspace(1, 0, int(1.5 * RATE))[:, None] ** 2
    sound, show, at = [], [], 0.0
    for name, (title, line) in SAYS.items():
        x = analyse.read(OUT / f"{name}.wav")
        heard = np.nonzero(np.abs(x).max(axis=1) > 10 ** (-58 / 20))[0]
        x = x[:heard[-1]].copy()
        x[-RATE:] *= np.linspace(1, 0, RATE)[:, None]
        parts = [(x, name, title, line, False), (np.zeros((5 * RATE, 2)), name, "silence", "next: the boss's piece", True),
                 (boss, name, "The boss's piece", f"its first 20 seconds, to hear beside {name}", False), (np.zeros((3 * RATE, 2)), "", "", "", True)]
        for k, (y, letter, t, l, dim) in enumerate(parts):
            file = OUT / f"card_{name}{k}.png"
            card(file, letter, t, l, dim)
            print(f"{int(at // 60)}:{at % 60:04.1f}  {letter} {t} ({len(y) / RATE:.1f} s)")
            sound.append(y), show.append((file, len(y) / RATE))
            at += len(y) / RATE
    whole = np.concatenate(sound) * LOUDER
    print("peak", np.abs(whole).max())
    save(OUT / "all.wav", whole)
    (OUT / "cards.txt").write_text("".join(f"file '{f.resolve()}'\nduration {s:.3f}\n" for f, s in show) + f"file '{show[-1][0].resolve()}'\n")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", str(OUT / "cards.txt"), "-i", str(OUT / "all.wav"),
                    "-vf", "fps=10,format=yuv420p", "-c:v", "libx264", "-crf", "24", "-g", "50", "-c:a", "aac", "-b:a", "128k", "-t", f"{at:.2f}",
                    "-movflags", "+faststart", str(OUT / "graveyard_music.mp4")], check=True)
