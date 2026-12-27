#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Deals work to machines side by side: `deal.sh K/N` reads one run a line, "<weight> <run>", and
# prints the Kth of N shares, longest first. Each run goes to the share that weighs least so far,
# longest first, so the shares are even and every machine that reads the same lines deals the same.
# `deal.sh ""` prints every run. Used by unit_tests.sh (TEST_SLICE) and build.sh (SHOTS_SLICE).
set -euo pipefail
slice="${1:-}"
[[ -n "$slice" ]] || slice=0/1
if [[ ! "$slice" =~ ^[0-9]+/[1-9][0-9]*$ ]] || ((${slice%/*} >= ${slice#*/})); then
  echo "a slice is K/N with K below N, not '$slice'" >&2
  exit 2
fi
LC_ALL=C sort -s -k1,1gr | awk -v mine="${slice%/*}" -v of="${slice#*/}" '
  { least = 0
    for (k = 1; k < of; k++) if (sum[k] + 0 < sum[least] + 0) least = k
    sum[least] += $1
    if (least == mine) { sub(/^[^ ]+ /, ""); print } }'
