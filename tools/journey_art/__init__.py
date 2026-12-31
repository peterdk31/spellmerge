# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws the journey's pictures (docs/milestones/journey-map.md): `python3 tools/journey_art [style ...] [--check]`.

`plan.py` says where everything lies, once for every style, and `road.py` hands it to the game (`road.json`). Each style is
a folder of its own (`painting/`, `ink/`) whose `draw()` gives the files of `art/journey/<style>/`. `paint.py` (a canvas
and its strokes) and `waiting.py` (who waits on the road) are shared."""
