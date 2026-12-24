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


def picture(name: str) -> sr.Canvas:
    """The picture of <module>.<function>.<pose>."""
    module, function, pose = name.split(".")
    m = importlib.import_module(module)
    return sr.draw(getattr(m, function)(pose), *m.SIZE)


def one(job: tuple[str, str]) -> str:
    out, name = job
    Path(out, name + ".png").write_bytes(picture(name).png())
    return name


if __name__ == "__main__":
    Path(sys.argv[1]).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        for said in pool.map(one, [(sys.argv[1], n) for n in sys.argv[2:]]):
            print(said)
