# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws the designs' poses to PNGs: render.py [--pieces] <out folder> <module>.<function>.<pose> ...
With --pieces, each loose part of a `Staff` becomes a picture of its own on the same canvas, and its
points and hit boxes are printed, in world units from its foot (y down)."""
import importlib
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shapes  # noqa: E402  (sets the path to sprite_rules)
import sprite_rules as sr  # noqa: E402


def made(name: str) -> tuple[shapes.Staff | list[sr.Part], tuple[int, int]]:
    """What <module>.<function>.<pose> draws, and its canvas."""
    module, function, pose = name.split(".")
    m = importlib.import_module(module)
    return getattr(m, function)(pose), m.SIZE


def picture(name: str) -> sr.Canvas:
    drawn, size = made(name)
    return sr.draw(drawn.parts() if isinstance(drawn, shapes.Staff) else drawn, *size)


def one(job: tuple[str, str, bool]) -> str:
    out, name, pieces = job
    drawn, size = made(name)
    if not pieces or not isinstance(drawn, shapes.Staff):
        Path(out, name + ".png").write_bytes(picture(name).png())
        return name
    for i, (piece, parts) in enumerate(drawn.pieces.items()):
        if parts:
            Path(out, f"{name}.{i:02}_{piece}.png").write_bytes(sr.draw(parts, *size).png())
    fx, fy = drawn.points["foot"]
    near = lambda values: ", ".join(str(round(v - (fx, fy)[i % 2])) for i, v in enumerate(values))  # noqa: E731
    return "\n".join([name, f"  pieces: {' '.join(drawn.pieces)}"] + [f"  {kind} {key}: ({near(v)})" for kind, group in (("point", drawn.points), ("hit", drawn.hits)) for key, v in group.items()])


if __name__ == "__main__":
    split = "--pieces" in sys.argv
    folder, *names = [a for a in sys.argv[1:] if a != "--pieces"]
    Path(folder).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        for said in pool.map(one, [(folder, n, split) for n in names]):
            print(said)
