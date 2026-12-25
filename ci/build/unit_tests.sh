#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
# Runs the unit tests side by side: ci/build/unit_tests.sh <logs dir> <data dir> [path regex]
# (ci/build/build.sh --tests and tools/ptest.sh run it; it needs $GODOT and the XDG_CONFIG_HOME
# and XDG_CACHE_HOME they set, and an imported project).
#
# Every tests/**/test_*.gd and card test (content/**/test_*.gd; none under fixtures/) is a test file.
# A suite (a script extending tests/support/suite.gd) is run by the host tests/support/run.gd; any
# other test file is a SceneTree script of its own. Each Godot process has a data folder of its own
# (user:// is under $XDG_DATA_HOME), up to TEST_JOBS at once (default: the cores). A file fails on a
# non-zero exit or an ERROR line in its log (but for a suite that says
# `# unit-test-logs-engine-errors`, below).
# - Batches: a Godot start compiles the whole game (seconds), so the suites are run TEST_BATCH
#   (default 24) to a process, in batches by path (the same batches on every run of the same tree);
#   the host starts each file on a fresh game. A file that needs a process of its own says
#   `# unit-test-alone`. A suite whose own count is the engine's errors says
#   `# unit-test-logs-engine-errors`: it runs alone, and an `ERROR:` line in its log does not
#   fail it (a `SCRIPT ERROR:` line still does). A file that fails in its batch (its part, a crash
#   or timeout in it, or an error logged after its end) is run again alone, and fails either way: a
#   failure seen only in a batch is still a failure, with a note in its log (`run_batch`).
# - Fixed frames (`--fixed-fps 60`): every frame is 1/60 s of game time and none waits for the
#   clock, so a test of 600 physics ticks takes what they cost, not 10 s.
# - Shards: a test file with a line `# unit-test-shards: N` runs alone as N processes, each with the
#   user argument `--shard=K/N` (tests/support/suite.gd runs every Nth test method from the Kth).
# - Longest first: the runs are started in the order of their times in the last run
#   (build/unit-test-times.txt, per file; a batch weighs its files' sum; a file with no time yet goes
#   first), so a long one does not start last.
# - Tests that time the machine get no special run: their budgets (tests/support/wall_clock.gd) are
#   measured against a reference workload, so they hold with other tests beside them.
# - Tiers (TEST_TIER=fast|heavy, default every file): a long file is in the heavy tier, by its line
#   `# unit-test-heavy` or `# unit-test-shards: N`, and runs in a process of its own; the others are
#   the fast tier. One tier is for a run by hand (TEST_TIER=fast tools/ptest.sh); the daily build
#   runs both, and a PR's checks run no game tests (the owner, 2026-12-02).
# - Slices (TEST_SLICE=K/N): only the Kth of N even shares of the runs, for N machines side by side
#   (no CI job deals them now, since a PR runs no game tests; kept for a run split by hand).
#   The shares are dealt by the times in ci/build/unit-test-times.txt alone (committed, so every
#   machine deals the same; a run not in it weighs UNTIMED seconds); refresh it now and then from a
#   whole run's build/unit-test-times.txt (the heavy files' lines, "<seconds> <test> <K/N or ->").
# - TEST_LIST=1 runs nothing: it prints the runs it would make, in their order.
# Writes one line per file (per shard) to <logs dir>/unit-results.txt, "PASS|FAIL <seconds> <test>
# <K/N or -> <log>" (a batched file's seconds are its own, without the start), and one log per file
# (<logs dir>/unit-<path>[-shard-K].log, the test's path with "-" for "/":
# unit-tests-core-test_loading.log; a batched file's is the batch's start and its own part). Exits 1
# on a failure.
set -u
cd "$(dirname "$0")/../.."
LOGS="$1"
DATA="$2"
FILTER="${3:-.}"
: "${GODOT:?set GODOT to the pinned Godot}"
JOBS="${TEST_JOBS:-$(nproc)}"
BATCH="${TEST_BATCH:-24}"
TIER="${TEST_TIER:-all}"
SLICE="${TEST_SLICE:-}"
TIMES=build/unit-test-times.txt
SLICE_TIMES=ci/build/unit-test-times.txt
UNTIMED=30
case "$TIER" in all | fast | heavy) ;; *) echo "TEST_TIER is all, fast or heavy, not '$TIER'" >&2; exit 2 ;; esac
if [[ -n "$SLICE" ]] && { [[ ! "$SLICE" =~ ^[0-9]+/[1-9][0-9]*$ ]] || ((${SLICE%/*} >= ${SLICE#*/})); }; then
  echo "TEST_SLICE is K/N with K below N, not '$SLICE'" >&2
  exit 2
fi
HOST=tests/support/run.gd
RESULTS="$LOGS/unit-results.txt"
mkdir -p "$LOGS" "$DATA" build
# Godot ignores a relative XDG_DATA_HOME and falls back to ~/.local/share, so every test process
# would share one user:// and clear each other's saves: hand it an absolute path.
DATA="$(cd "$DATA" && pwd)"
touch "$TIMES"

# Whether the test file $1 is a suite: its `extends` reaches tests/support/suite.gd.
is_suite() {
  local file="$1" depth
  for ((depth = 0; depth < 8; depth++)); do
    [[ "$file" == tests/support/suite.gd ]] && return 0
    file=$(grep -m1 -oE '^extends "res://[^"]+"' "$file" 2>/dev/null | sed -E 's|^extends "res://||; s|"$||')
    [[ -n "$file" && -f "$file" ]] || return 1
  done
  return 1
}

# Whether the test file $1 is in the heavy tier: a long file, by its own line.
is_heavy() {
  grep -qE '^# unit-test-(heavy|shards: [0-9]+)' "$1"
}

# Every run of the tier, as "alone <test> <K/N or ->" or "batch - <test> <test> ...".
runs() {
  local test shards k heavy batched=()
  while read -r test; do
    heavy=0
    is_heavy "$test" && heavy=1
    [[ "$TIER" == fast ]] && ((heavy)) && continue
    [[ "$TIER" == heavy ]] && ((!heavy)) && continue
    shards=$(grep -m1 -oE '^# unit-test-shards: [0-9]+' "$test" | grep -oE '[0-9]+$' || true)
    if [[ -n "$shards" ]] && ((shards > 1)); then
      for ((k = 0; k < shards; k++)); do echo "alone $test $k/$shards"; done
    elif ((BATCH > 1 && !heavy)) && is_suite "$test" && ! grep -qE '^# unit-test-(alone|logs-engine-errors)' "$test"; then
      batched+=("$test")
    else
      echo "alone $test -"
    fi
  done < <(find tests content -name 'test_*.gd' -not -path '*/fixtures/*' | { grep -E "$FILTER" || true; } | sort)
  for ((k = 0; k < ${#batched[@]}; k += BATCH)); do
    echo "batch - ${batched[*]:k:BATCH}"
  done
}

# The runs of this machine's slice (every run without TEST_SLICE): the runs dealt longest first, each
# to the share that weighs least so far, by the committed times; the same on every machine.
sliced() {
  if [[ -z "$SLICE" ]]; then
    cat
    return
  fi
  awk -v times="$SLICE_TIMES" -v untimed="$UNTIMED" 'FILENAME == times { took[$2 " " $3] = $1; next }
    { weight = 0
      for (i = 2; i <= NF; i++) {
        if ($1 == "batch" && i == 2) continue
        key = ($1 == "batch") ? $i " -" : $2 " " $3
        weight += (key in took) ? took[key] : untimed
        if ($1 != "batch") break
      }
      print weight, $0 }' "$SLICE_TIMES" - \
    | LC_ALL=C sort -s -k1,1gr \
    | awk -v mine="${SLICE%/*}" -v of="${SLICE#*/}" '
      { least = 0
        for (k = 1; k < of; k++) if (sum[k] + 0 < sum[least] + 0) least = k
        sum[least] += $1
        if (least == mine) { sub(/^[^ ]+ /, ""); print } }'
}

# The runs, longest first by the last times (a batch: its files' sum).
ordered() {
  runs | sliced | awk -v times="$TIMES" 'FILENAME == times { took[$2 " " $3] = $1; next }
    { weight = 0
      for (i = 2; i <= NF; i++) {
        if ($1 == "batch" && i == 2) continue
        key = ($1 == "batch") ? $i " -" : $2 " " $3
        weight += (key in took) ? took[key] : 1e9
        if ($1 != "batch") break
      }
      print weight, $0 }' "$TIMES" - \
    | sort -s -k1,1gr | cut -d' ' -f2-
}

log_of() { # log_of <test> <K/N or ->: the file's log
  local name="unit-${1%.gd}"
  name="${name//\//-}"
  [[ "$2" == - ]] || name+="-shard-${2%/*}"
  echo "$LOGS/$name.log"
}

run_one() { # run_one <test> <K/N or ->: one file alone, into its own log; prints its results line
  local test="$1" shard="$2" status=PASS args=() log data started="$EPOCHREALTIME" suite=0
  log=$(log_of "$test" "$shard")
  data="$DATA/$(basename "$log" .log)"
  if is_suite "$test"; then
    suite=1
    args=(--script "res://$HOST" -- "res://$test")
    [[ "$shard" == - ]] || args+=("--shard=$shard")
  else
    args=(--script "res://$test")
    [[ "$shard" == - ]] || args+=(-- "--shard=$shard")
  fi
  rm -rf "$data" && mkdir -p "$data"
  XDG_DATA_HOME="$data" timeout 900 "$GODOT" --headless --fixed-fps 60 --path . "${args[@]}" \
    >"$log" 2>&1 || status=FAIL
  # A suite that says `# unit-test-logs-engine-errors` counts the engine's own errors itself (the
  # tick's thread guard: each call the engine refuses is one), so an `ERROR:` line does not fail it;
  # a script's error still does, and so do its exit and its end. Only a suite: the host's
  # `SUITE END ... PASS` line is what says such a file loaded and ran to its end.
  if ((suite)) && grep -qE '^# unit-test-logs-engine-errors' "$test"; then
    grep -qE '^SCRIPT ERROR:' "$log" && status=FAIL
  else
    grep -qE '^(SCRIPT )?ERROR:' "$log" && status=FAIL
  fi
  # A suite passes only when the host saw it to its end.
  ((suite)) && ! grep -qF "SUITE END: res://$test PASS " "$log" && status=FAIL
  echo "$status $(awk "BEGIN { printf \"%.1f\", $EPOCHREALTIME - $started }") $test $shard $log"
}

# The rule for a batch: a file's result is its own part of the batch's log. A file whose part failed,
# that was cut off (the process crashed or timed out in it), or after whose end the log has an error
# before the next file starts, is run again alone, and fails either way: alone, with its own log;
# passing alone, with its batch part and a note (a failure seen only in a batch is still a failure).
# A file the batch never reached is run alone, and its result is that. An error before the first
# file (the start, which is the same alone) runs every file alone.
run_batch() { # run_batch <test>...: the suites in one process; prints a results line per file
  local tests=("$@") test log alone ended why
  local name="unit-batch-${tests[0]%.gd}"
  name="${name//\//-}"
  local batch_log="$LOGS/$name.log" data="$DATA/$name" code=0
  rm -rf "$data" && mkdir -p "$data"
  XDG_DATA_HOME="$data" timeout 900 "$GODOT" --headless --fixed-fps 60 --path . --script "res://$HOST" \
    -- "${tests[@]/#/res://}" >"$batch_log" 2>&1 || code=$?
  # Each error outside every file's part, by the file that ended last before it ("-" for the start).
  local stray
  stray=$(awk -v start="SUITE START: " -v end="SUITE END: " '
    BEGIN { last = "-" }
    index($0, start) == 1 { inside = 1; next }
    index($0, end) == 1 { inside = 0; split(substr($0, length(end) + 1), w, " "); last = w[1]; next }
    !inside && /^(SCRIPT )?ERROR:/ { print last }' "$batch_log" | sort -u)
  for test in "${tests[@]}"; do
    log=$(log_of "$test" -)
    # The batch's start (before the first file), then the file's own part.
    awk -v start="SUITE START: " -v file="res://$test" '
      index($0, start) == 1 { begun = 1; mine = ($0 == start file) }
      !begun || mine { print } mine && index($0, "SUITE END: " file " ") == 1 { exit }' "$batch_log" >"$log"
    ended=$(grep -m1 -F "SUITE END: res://$test " "$log" || true)
    why=""
    if grep -qxF -- "-" <<<"$stray"; then
      run_one "$test" -
      echo "UNIT RUNNER: run alone: its batch logged an error before its first file (the batch's log: $batch_log)" >>"$log"
      continue
    elif ! grep -qF "SUITE START: res://$test" "$log"; then
      run_one "$test" -
      echo "UNIT RUNNER: run alone: its batch stopped before it (the batch's log: $batch_log)" >>"$log"
      continue
    elif [[ -z "$ended" ]]; then
      why="the process crashed or timed out in it (exit $code)"
    elif [[ "$ended" != *" PASS "* ]] || grep -qE '^(SCRIPT )?ERROR:' "$log"; then
      why="it failed"
    elif grep -qxF -- "res://$test" <<<"$stray"; then
      why="an error was logged after its end"
    elif [[ "$test" == "${tests[-1]}" ]] && ((code != 0 && code != 1)); then
      why="the process crashed or timed out after its end (exit $code)"
    fi
    if [[ -z "$why" ]]; then
      echo "PASS $(awk -v l="$ended" 'BEGIN { n = split(l, w, " "); printf "%.1f", w[n - 1] / 1000 }') $test - $log"
      continue
    fi
    mv "$log" "$log.batch"
    alone=$(run_one "$test" -)
    if [[ "$alone" == FAIL* ]]; then
      rm -f "$log.batch"
      echo "$alone"
      continue
    fi
    mv "$log.batch" "$log"
    if [[ "$test" == "${tests[0]}" ]]; then
      echo "UNIT RUNNER: in its batch $why, and it passes alone; it was the batch's first file, so" \
        "no file before it left state: look at what differs, or at what it leaves (the batch's log: $batch_log)" >>"$log"
    else
      echo "UNIT RUNNER: in its batch $why, and it passes alone: a file before it left state behind," \
        "or it leaves state the process trips on (the batch's log: $batch_log)" >>"$log"
    fi
    echo "FAIL $(awk -v l="$ended" 'BEGIN { n = split(l, w, " "); printf "%.1f", (n > 1 ? w[n - 1] : 0) / 1000 }') $test - $log"
  done
}

run() { # run alone <test> <K/N or -> | run batch - <test>...
  if [[ "$1" == batch ]]; then
    shift 2
    run_batch "$@"
  else
    run_one "$2" "$3"
  fi
}

if [[ -n "${TEST_LIST:-}" ]]; then
  # Only say which runs this would be (TEST_LIST=1), in their order.
  ordered
  exit 0
fi
export -f is_suite log_of run_one run_batch run
export GODOT LOGS DATA HOST
ordered | xargs -P "$JOBS" -L1 bash -c 'run "$@"' _ >"$RESULTS"

# This run's times, over the last run's (a filtered run keeps the others').
awk -v times="$TIMES" 'FILENAME == times { took[$2 " " $3] = $1; next } { took[$3 " " $4] = $2 }
  END { for (key in took) print took[key], key }' "$TIMES" "$RESULTS" \
  | sort -k1,1gr >"$TIMES.new" && mv "$TIMES.new" "$TIMES"

part=""
[[ "$TIER" == all ]] || part+=", the $TIER tier"
[[ -z "$SLICE" ]] || part+=", slice $SLICE"
echo "$(grep -c '^PASS' "$RESULTS") unit test files passed ($JOBS processes at once, suites $BATCH to a process$part); the longest:"
sort -k2,2gr "$RESULTS" | head -5 | awk '{ printf "  %6.1f s  %s%s\n", $2, $3, ($4 == "-" ? "" : " (shard " $4 ")") }'
! grep -q '^FAIL' "$RESULTS"
