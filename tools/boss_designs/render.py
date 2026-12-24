# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws the designs' poses to PNGs: render.py <out folder> [design ...], a design being
<module>.<function>.<pose>. Four at a time."""
import importlib
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import shapes  # noqa: E402,F401  (sets the path to sprite_rules)
import sprite_rules as sr  # noqa: E402


def one(job: tuple[str, str]) -> str:
    out, name = job
    module, function, pose = name.split(".")
    m = importlib.import_module(module)
    parts = getattr(m, function)(pose)
    canvas = sr.draw(parts, *getattr(m, "SIZES", {}).get(function, m.SIZE))
    Path(out, name + ".png").write_bytes(canvas.png())
    return f"{name}: {len(parts)} shapes"


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        for said in pool.map(one, [(sys.argv[1], n) for n in sys.argv[2:]]):
            print(said)
