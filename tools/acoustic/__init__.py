# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""The sound engine recipes of version 2 use: physical models of things struck, bowed, sung and
blown, in a room, with a mix (tools/README.md, "Sound"; docs/STYLE.md, "Sound").

`recipe.py`, `score.py`, `lines.py`, `materials.py` and `rooms.py` say what a recipe may ask for
and need only the standard library, so a check runs anywhere. `render.py` and what it uses
(`dsp.py`, `space.py`, `meter.py`; the sources in `struck.py`, `weather.py`, `paint.py`, `blows.py`; the
players in `players.py`, `hands.py`, `cello.py`, `strings.py`, `choir.py`, `crowd.py`) make the sound and need numpy.
"""

# The engine's version: raised by hand whenever a change here changes what a recipe sounds like. It
# is in every version 2 recipe's hash, so the hash test then names every sound to rebake.
ENGINE = 3
