#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Before and after, to listen to: each sound's old files from a git ref, then its files as they are
baked now, in one `.mp4` with the name shown.

    tools/sound_compare.py <id or family ...> --out DIR [--ref origin/main] [--name effects] [--seconds 75]

A sound plays every variant (a loop some seconds of it); a track plays `--seconds` of itself, its
calmest intensity first and every layer for the second half. Old and new are turned up by one gain, so
they are heard as loud beside each other as in the game. Needs numpy and ffmpeg; reads the baked files
only, and writes outside the repository.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np  # noqa: E402

import sound  # noqa: E402
from acoustic import analyse, dsp, meter  # noqa: E402

GAP = 0.45
LOOP_SECONDS = 5.0
VARIANTS_MOST = 4
LOUD = -16.0  # LUFS, of the whole file


def stereo(x: np.ndarray) -> np.ndarray:
    return np.stack([x, x], axis=1) if x.ndim == 1 else x


def faded(x: np.ndarray, seconds: float) -> np.ndarray:
    return dsp.ends(x, min(seconds, len(x) / dsp.RATE / 2))


def files(source: sound.Source, ref: str | None, tmp: Path) -> list[np.ndarray]:
    """The source's audio as it is in the working tree, or as `ref` has it (none it does not have)."""
    folder = source.folder
    if ref is None:
        paths = sorted((sound.ROOT / folder).rglob("*.ogg"))
    else:
        names = subprocess.run(["git", "ls-tree", "-r", "--name-only", ref, folder.as_posix() + "/"], cwd=sound.ROOT, check=True,
                               capture_output=True, text=True).stdout.split()
        paths = []
        for name in sorted(n for n in names if n.endswith(".ogg")):
            path = tmp / name.replace("/", "_")
            path.write_bytes(subprocess.run(["git", "show", f"{ref}:{name}"], cwd=sound.ROOT, check=True, capture_output=True).stdout)
            paths.append(path)
    if isinstance(source, sound.Score):  # in the score's order: the calmest layer first
        order = [out.stem for out in source.outputs()]
        paths.sort(key=lambda p: next((k for k, name in enumerate(order) if p.stem == name or p.stem.endswith("_" + name)), len(order)))
    return [stereo(analyse.read(p)) for p in paths]


def played(source: sound.Source, heard: list[np.ndarray], seconds: float) -> np.ndarray:
    gap = np.zeros((dsp.size_of(GAP), 2))
    if isinstance(source, sound.Score):
        n = min(dsp.size_of(seconds), min(map(len, heard)))
        whole = np.zeros((n, 2))
        for k, layer in enumerate(heard):
            come = np.clip((np.arange(n) - n / 2) / dsp.RATE + 0.5, 0.0, 1.0) if k else np.ones(n)
            whole += layer[:n] * come[:, None]
        return np.concatenate([faded(whole, 2.0), gap, gap])
    if source.data.get("kind") == "held":
        loop = np.concatenate([heard[0]] * (1 + int(LOOP_SECONDS * dsp.RATE / len(heard[0]))))
        return np.concatenate([faded(loop[: dsp.size_of(LOOP_SECONDS)], 0.3), gap])
    return np.concatenate([part for x in heard[:VARIANTS_MOST] for part in (x, gap)])


def video(parts: list[tuple[str, np.ndarray]], path: Path, tmp: Path) -> None:
    audio = np.concatenate([x for _, x in parts])
    audio = audio * dsp.db(LOUD - meter.integrated(audio))
    audio = dsp.limit(audio, 0.89)
    wav = tmp / "all.wav"
    wav.write_bytes(sound.wav_bytes(audio))
    draws, at = [], 0.0
    for k, (title, x) in enumerate(parts):
        end = at + len(x) / dsp.RATE
        card = tmp / f"title_{k}.txt"
        card.write_text(title, encoding="utf-8")
        draws.append(f"drawtext=textfile='{card}':fontcolor={'0x9a93b8' if 'BEFORE' in title else '0xffd27a'}:fontsize=52:"
                     f"x=(w-tw)/2:y=190:line_spacing=18:enable='between(t,{at:.3f},{end:.3f})'")
        at = end
    script = tmp / "filter.txt"
    script.write_text("[0:a]showwaves=s=1280x220:mode=cline:colors=0x6f66a0:r=8,format=yuva420p[w];"
                      "color=c=0x14121f:s=1280x720:r=8[c];[c][w]overlay=0:430:shortest=1," + ",".join(draws) + "[v]", encoding="utf-8")
    subprocess.run([sound.need_ffmpeg(), "-v", "error", "-y", "-i", str(wav), "-filter_complex_script", str(script), "-map", "[v]",
                    "-map", "0:a", "-c:v", "libx264", "-preset", "veryfast", "-crf", "34", "-pix_fmt", "yuv420p", "-c:a", "aac",
                    "-b:a", "192k", "-shortest", "-movflags", "+faststart", str(path)], check=True)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("names", nargs="+", help="recipe or score files, sound or track ids, or a family (music)")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--ref", default="origin/main")
    parser.add_argument("--name", default="before_after")
    parser.add_argument("--seconds", type=float, default=75.0, help="of each track")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    if out == sound.ROOT or sound.ROOT in out.parents:
        print("sound_compare: written outside the repository, never committed", file=sys.stderr)
        return 1
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as name:
        tmp, parts = Path(name), []
        for source in sound.resolve(args.names):
            for word, ref in (("BEFORE", args.ref), ("AFTER", None)):
                heard = files(source, ref, tmp)
                if heard:
                    parts.append((f"{source.id}\n{word}", played(source, heard, args.seconds)))
        video(parts, out / f"{args.name}.mp4", tmp)
    print(out / f"{args.name}.mp4")
    return 0


if __name__ == "__main__":
    sys.exit(main())
