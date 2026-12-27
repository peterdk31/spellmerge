# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Draws the wizard's castle (docs/milestones/wizards-castle.md, CS2): its floors, its walls and what is in them, what
stands and what lies in its halls, and the wizard going by. `python3 tools/castle_art` writes every file and the
`assets.json` of each folder it writes to; `--check` writes nothing and fails when a file differs.

`kit.py` is the brush, `floors.py`, `walls.py`, `things.py`, `lying.py`, `lights.py` (the halls' big lights) and `walker.py` the pieces, `doorstep.py` the
front door's outside, `front_hall.py` the hall behind it, `wax.py` and `post.py` the Wax Room's and the Post Room's,
`hand.py`, `wizard.py` and `ending.py` those of the run's ending (his hand and sleeve, himself from near, the shaft and
his shelves), `bake.py` which file is which. Needs numpy and scipy (the other tools need neither: the game never runs
this, and CI skips its check)."""
