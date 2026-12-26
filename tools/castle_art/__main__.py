#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""`python3 tools/castle_art [part of a path] [--check]`: see the package's docstring."""

import sys
from pathlib import Path

if not __package__:
    # Run as a folder: the package is imported from tools/, not its modules as top-level ones.
    sys.path[0] = str(Path(__file__).resolve().parents[1])

from castle_art.bake import main  # noqa: E402

sys.exit(main(sys.argv[1:]))
