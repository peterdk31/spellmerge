#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
"""`python3 tools/journey_art [style ...] [--check]`: see the package's docstring."""

import sys
from pathlib import Path

if not __package__:
    # Run as a folder: Python puts the folder itself on the path, where its modules would be found
    # as top-level ones. The package is imported from tools/ instead.
    sys.path[0] = str(Path(__file__).resolve().parents[1])

from journey_art.bake import main  # noqa: E402

sys.exit(main(sys.argv[1:]))
