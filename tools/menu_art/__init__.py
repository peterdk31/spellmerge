# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bakes the main menu's picture parts into art/menu/ (run `python3 tools/menu_art`; `--check`
writes nothing and fails when a file differs from what the rules draw):

- `parts@2x.png`, `parts_normals@2x.png`, `parts.json`: the atlas of the things that move (the
  four living staffs and their faces, the wizard, the hole, the watchers in the wall, the loose
  things), its colours, the way each pixel faces (for the menu's own light) and where each part lies;
- `stones.png`, `noise.png`: the tiles the menu's shaders draw the wall and the light with;
- `logo@2x.png`: the name, its two words run into each other.

`still.png` is not drawn here: it is a capture of the running menu's own picture. Needs numpy.

The modules: `draw` (maths, noise, colours), `sprite` (a part being drawn), `staffs`, `wizard`,
`watchers`, `loose`, `tiles`, `logo`, `packer` (the atlas), `png`, and
`bake` (the whole).
"""

import sys
from pathlib import Path

# The art tools this one builds on (sprite_rules, staff_art, redraw_2x, enemy_parts) lie beside it.
_TOOLS = str(Path(__file__).resolve().parents[1])
if _TOOLS not in sys.path:
    sys.path.insert(0, _TOOLS)
