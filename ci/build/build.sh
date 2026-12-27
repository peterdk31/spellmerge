#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Builds, smoke-tests and packages the web demo and the Windows and Linux
# builds (docs/PLAN.md, "Daily run", step 6). Used by daily.yml and locally.
#
#   ci/build/build.sh [--version v0.20261017] [--channel nightly] [--commit SHA]
#   ci/build/build.sh --web [--screenshots] [--version V] [--channel preview] [--commit SHA]
#                                 the web build only, zipped into dist/: no unit tests or smoke
#                                 tests (preview.yml; the daily run checks everything). With
#                                 --screenshots it takes them too, for the gallery; a failed
#                                 script only warns, so it never keeps the build back.
#   ci/build/build.sh --only linux,windows [--tests] [--version V] [--channel manual] [--commit SHA]
#                                 only those platforms (web, windows, linux), zipped into dist/:
#                                 no tests unless --tests (the unit tests and the editor smoke
#                                 test before the export), and a Linux export gets its boot smoke
#                                 test. For a build to download by hand (manual-build.yml).
#                                 --web is --only web.
#   ci/build/build.sh --quick     import and editor smoke test only (for development)
#
# Every mode first checks the committed native module (Linux for --quick, Linux and the web for
# --web, all three for a full build): its libraries in native/bin/ and the stamp of the sources
# they were built from (ci/build/native_stamp.sh), and fails without them; NATIVE_BUILD=1 builds
# them from source first (ci/build/native.sh). The exports are checked for it.
# NATIVE=0 leaves it out, for local builds only. Every mode also puts the pinned WebRTC extension in
# addons/webrtc_native/ (ci/build/webrtc.sh), for the editor, the tests and the desktop exports.
#   ci/build/build.sh --quick --tests   the same, then every tests/**/test_*.gd unit test and every card's own test (content/**/test_*.gd)
#   ci/build/build.sh --quick --screenshots   the same, then every tests/screenshots/shot_*.gd
#                                     on a virtual display (xvfb-run, or $DISPLAY without it), up to
#                                     8 at once; PNGs in build/screenshots/, and shots.txt there
#                                     saying which script made each one; with a Vulkan driver, a
#                                     second set of the shader scripts drawn with Vulkan as
#                                     vulkan_<name>.png (SHOTS_VULKAN="shot_a ..." picks them).
#                                     SHOTS_ONLY="shot_a shot_b" runs only those scripts;
#                                     SHOT_JOBS=1 runs them one at a time.
#                                     SHOTS_SLICE=K/N makes only the Kth of N even shares of the
#                                     runs, for N machines side by side (TEST_SLICE for the unit
#                                     tests), dealt by ci/build/shot-times.txt. Every script says how
#                                     long it took ("SHOT TIME: <seconds> <run>"): refresh the
#                                     file from those lines now and then.
#   ci/build/build.sh --quick --clips   the same, then the clip recorder (tests/clips/record.gd)
#                                     on a virtual display; one folder of frames per clip in
#                                     build/clips/ (format: ci/smbot/clips.py), and atlas.json
#                                     from tools/atlas.py. CLIPS_ONLY="id_a id_b" records only
#                                     those clips. A failed recording warns; it never fails.
#
# --screenshots and --clips can be given together.
#
# A full build runs the unit tests and takes the screenshots too, unless --unchecked: build.yml runs
# those on machines of their own beside it (--quick --tests, --quick --screenshots) and releases
# nothing unless they all pass. A --quick run given a --version is stamped with it, as the build is.
#
# Downloads the pinned Godot editor and export templates into $GODOT_CACHE
# (default ~/.cache/pinned-godot) and refuses them if a hash differs. Only
# the checked downloads are cached; Godot is unpacked fresh into build/ on every
# run, so a tampered cache can never supply an unchecked binary.
# Output: dist/ with one zip per platform and SHA256SUMS.
set -euo pipefail

cd "$(dirname "$0")/../.."
# shellcheck source=SCRIPTDIR/godot.env
source ci/build/godot.env
# The game's name (project.godot, the export paths) and slug (the zips), from ci/config.json.
GAME_NAME=$(PYTHONPATH=ci python3 -m smbot.config get game.name)
SLUG=$(PYTHONPATH=ci python3 -m smbot.config get game.slug)
READY_LINE=$(PYTHONPATH=ci python3 -m smbot.config ready)

VERSION="dev"
CHANNEL="dev"
COMMIT="$(git rev-parse HEAD 2>/dev/null || echo "")"
QUICK=0
UNCHECKED=0
ONLY=""
TESTS=0
SHOTS=0
CLIPS=0
while (($#)); do
  case "$1" in
    --quick)   QUICK=1; shift ;;
    --unchecked) UNCHECKED=1; shift ;;
    --web)     ONLY=web; shift ;;
    --only)    ONLY=$2; shift 2 ;;
    --tests)   TESTS=1; shift ;;
    --screenshots) SHOTS=1; shift ;;
    --clips)   CLIPS=1; shift ;;
    --version) VERSION=$2; shift 2 ;;
    --channel) CHANNEL=$2; shift 2 ;;
    --commit)  COMMIT=$2; shift 2 ;;
    *) echo "unknown option $1" >&2; exit 2 ;;
  esac
done

SHOTS_SLICE="${SHOTS_SLICE:-}"
ci/build/deal.sh "$SHOTS_SLICE" </dev/null || exit 2 # a wrong SHOTS_SLICE

ONLY_PLATFORMS=()
if [[ -n "$ONLY" ]]; then
  IFS=, read -ra ONLY_PLATFORMS <<<"$ONLY"
  for platform in "${ONLY_PLATFORMS[@]}"; do
    [[ "$platform" =~ ^(web|windows|linux)$ ]] || { echo "--only takes web, windows and linux, not '$platform'" >&2; exit 2; }
  done
fi

CACHE="${GODOT_CACHE:-$HOME/.cache/pinned-godot}"
TOOLS="$PWD/build/godot"
# Keep Godot's settings, data and export templates inside build/, not in $HOME.
export XDG_DATA_HOME="$TOOLS/xdg/data" XDG_CONFIG_HOME="$TOOLS/xdg/config" XDG_CACHE_HOME="$TOOLS/xdg/cache"
TEMPLATES_DIR="$XDG_DATA_HOME/godot/export_templates/${GODOT_VERSION}.stable"
BASE_URL="https://github.com/godotengine/godot/releases/download/$GODOT_RELEASE"
EDITOR_ZIP="Godot_v${GODOT_RELEASE}_linux.x86_64.zip"
TEMPLATES_TPZ="Godot_v${GODOT_RELEASE}_export_templates.tpz"
GODOT="$TOOLS/Godot_v${GODOT_RELEASE}_linux.x86_64"

# Budgets from docs/PLAN.md, "Performance": compressed download sizes.
WEB_BUDGET=$(($(PYTHONPATH=ci python3 -m smbot.config budget web_mb) * 1000 * 1000))
DESKTOP_BUDGET=$(($(PYTHONPATH=ci python3 -m smbot.config budget desktop_mb) * 1000 * 1000))
# docs/PLAN.md target: the web build loads in under 10 s (here from a local server, so no
# download). Over it the web smoke test warns with likely fixes; it never fails the build.
WEB_LOAD_WARN=$(PYTHONPATH=ci python3 -m smbot.config budget web_load_s)

step() { printf '\n==> %s\n' "$*"; }

fetch_verified() { # fetch_verified <file> <sha512>
  local file=$1 sum=$2
  if [[ ! -f "$CACHE/$file" ]] || ! echo "$sum  $CACHE/$file" | sha512sum --check --status; then
    curl --fail --location --silent --show-error --retry 3 -o "$CACHE/$file.part" "$BASE_URL/$file"
    mv "$CACHE/$file.part" "$CACHE/$file"
  fi
  echo "$sum  $CACHE/$file" | sha512sum --check --quiet || { echo "hash mismatch for $file" >&2; exit 1; }
}

setup_godot() {
  step "Godot $GODOT_RELEASE (hash-checked)"
  mkdir -p "$CACHE"
  fetch_verified "$EDITOR_ZIP" "$GODOT_EDITOR_SHA512"
  fetch_verified "$TEMPLATES_TPZ" "$GODOT_TEMPLATES_SHA512"
  # Unpacked once per pinned version: a stamp names the archives it came from, so a later run
  # (or a second worktree sharing build/godot) keeps it instead of wiping it while it is in use.
  local stamp="$TOOLS/.installed" want="$GODOT_EDITOR_SHA512 $GODOT_TEMPLATES_SHA512"
  if [[ -x "$GODOT" && -f "$stamp" && "$(cat "$stamp")" == "$want" ]]; then
    "$GODOT" --version
    return
  fi
  rm -rf "$TOOLS" && mkdir -p "$TOOLS" "$TEMPLATES_DIR"
  unzip -oq "$CACHE/$EDITOR_ZIP" -d "$TOOLS"
  unzip -oq "$CACHE/$TEMPLATES_TPZ" -d "$TOOLS"
  mv "$TOOLS/templates/"* "$TEMPLATES_DIR/"
  echo "$want" > "$stamp"
  "$GODOT" --version
}

# The native module (native/README.md): every build has it (owner, 2026-11-02). Its libraries are
# committed (owner, 2026-11-29): the platforms this run needs must be in native/bin/, built from the
# sources native/ holds now (the stamp, ci/build/native_stamp.sh), before the import, so the
# editor, the tests and the exports load them; NATIVE_BUILD=1 builds them first (Windows needs
# MinGW-w64, see ci/build/native.sh). The tests that compare it with the GDScript must then find it
# (SPELLMERGE_NATIVE=required), and the exports are checked for it (`check_native_export`).
# NATIVE=0 builds without it, for a local look at the GDScript only; CI never sets it.
declare -A NATIVE_LIBS=(
  [linux]=native/bin/libspellmerge.linux.template_release.x86_64.so
  [web]=native/bin/libspellmerge.web.template_release.wasm32.wasm
  [windows]=native/bin/libspellmerge.windows.template_release.x86_64.dll
)
setup_native() { # setup_native <platform...>
  if [[ "${NATIVE:-1}" == 0 ]]; then
    [[ -z "${CI:-}" ]] || { echo "::error::NATIVE=0 is for local builds only: every CI build has the native module"; exit 1; }
    step "Native module: off (NATIVE=0, local only)"
    # The .gdextension is committed: set aside for this run only, and put back when it ends.
    if [[ -f native/spellmerge.gdextension ]]; then
      mv native/spellmerge.gdextension native/spellmerge.gdextension.off
      trap 'mv -f native/spellmerge.gdextension.off native/spellmerge.gdextension' EXIT
    fi
    return
  fi
  [[ -f native/spellmerge.gdextension.off && ! -f native/spellmerge.gdextension ]] \
    && mv native/spellmerge.gdextension.off native/spellmerge.gdextension
  # The libraries are committed (the owner's decision of 2026-11-29); NATIVE_BUILD=1 builds them
  # here from source first, for whoever changes the module's C++ and commits what it builds.
  if [[ "${NATIVE_BUILD:-0}" == 1 ]]; then
    step "Native module: built ($*)"
    ci/build/native.sh "$@" || { echo "::error::the native module did not build (ci/build/native.sh $*)"; exit 1; }
  else
    step "Native module: the committed libraries ($*)"
  fi
  local platform
  for platform in "$@"; do
    [[ -f "${NATIVE_LIBS[$platform]}" ]] || { echo "::error::no native library for $platform (${NATIVE_LIBS[$platform]}): run ci/build/native.sh linux web windows and commit native/bin/"; exit 1; }
  done
  local stamp; stamp=$(ci/build/native_stamp.sh)
  [[ "$(head -1 native/bin/sources.sha256 2>/dev/null)" == "$stamp" ]] \
    && tail -n +2 native/bin/sources.sha256 | sha256sum --check --quiet --strict - || {
    echo "::error::the committed native libraries were built from other sources than native/ holds now: run ci/build/native.sh linux web windows and commit native/bin/ and native/spellmerge.gdextension"
    exit 1
  }
  grep -q '^linux' native/spellmerge.gdextension && export SPELLMERGE_NATIVE=required
  return 0
}

# check_native_export <platform> <export dir>: the export carries the platform's native library.
check_native_export() {
  [[ "${NATIVE:-1}" == 0 ]] && return 0
  local lib; lib=$(basename "${NATIVE_LIBS[$1]}")
  [[ -f "$2/$lib" ]] || { echo "::error::the $1 export has no native module ($lib in $2)"; exit 1; }
}

# The WebRTC extension (docs/milestones/netcode-spike.md, S3): the pinned release, put in
# addons/webrtc_native/ before the import, so the editor, the tests and the Linux and Windows
# exports have WebRTC. ci/build/webrtc.sh knows the release (its files, its libraries' licenses,
# its notice); here only its folder is known. The tests must then find it
# (SPELLMERGE_WEBRTC=required, tests/net/test_net_webrtc.gd), and each export is checked
# (`check_webrtc_export`): a desktop one carries its library, a web one nothing of it (the browser
# has its own). The platform runs say whether an exported build loaded it (REPLAY BUILD,
# tools/platform_hashes.py).
WEBRTC_DIR=addons/webrtc_native
setup_webrtc() {
  step "WebRTC extension"
  ci/build/webrtc.sh || { echo "::error::the WebRTC extension could not be set up (ci/build/webrtc.sh)"; exit 1; }
  export SPELLMERGE_WEBRTC=required
}

# check_webrtc_export <platform> <export dir>
check_webrtc_export() {
  local platform=$1 dir=$2 lib found=0
  if [[ "$platform" == web ]]; then
    [[ -f "$dir/index.pck" ]] || { echo "::error::the web export in $dir has no index.pck to check"; exit 1; }
    if grep -q -a "$(basename "$WEBRTC_DIR")" "$dir/index.pck"; then
      echo "::error::the web export in $dir packs the WebRTC extension (export_presets.cfg must exclude addons/*)"
      exit 1
    fi
    return 0
  fi
  # The platform's release library, whatever the release names it.
  for lib in "$WEBRTC_DIR"/lib/*."$platform".template_release.*; do
    [[ -f "$lib" && -f "$dir/$(basename "$lib")" ]] && found=1
  done
  ((found)) || { echo "::error::the $platform export in $dir has no WebRTC extension ($WEBRTC_DIR/lib/*.$platform.template_release.*)"; exit 1; }
}

# install_webrtc_notices <export dir>: the extension's licenses and its notice go out with it.
install_webrtc_notices() {
  rm -rf "$1/licenses/webrtc-native" && mkdir -p "$1/licenses"
  cp -r "$WEBRTC_DIR/notices" "$1/licenses/webrtc-native"
}

# Runs Godot and fails if it exits non-zero or logs any error.
godot_checked() { # godot_checked <log name> <args...>
  local log="build/logs/$1.log"; shift
  local status=0
  "$@" >"$log" 2>&1 || status=$?
  cat "$log"
  if ((status != 0)); then
    echo "::error::$(basename "$log" .log) exited with status $status"
    return 1
  fi
  if grep -nE '^(SCRIPT )?ERROR:' "$log"; then
    echo "::error::$(basename "$log" .log) logged errors (see above)"
    return 1
  fi
}

reset_build_info() {
  echo '{ "version": "dev", "channel": "dev", "commit": "" }' > core/base/build_info.json
}

stamp() {
  step "Stamping build info: $VERSION $CHANNEL ${COMMIT:0:7}"
  printf '{ "version": "%s", "channel": "%s", "commit": "%s" }\n' "$VERSION" "$CHANNEL" "$COMMIT" \
    > core/base/build_info.json
}

import_and_smoke() {
  step "Importing"
  godot_checked import "$GODOT" --headless --path . --import

  step "Boot smoke test (editor)"
  godot_checked smoke-editor "$GODOT" --headless --path . --script res://tests/smoke/boot_smoke.gd
}

# The unit tests side by side (ci/build/unit_tests.sh: fixed frames, shards, the longest first, a
# timed test that fails among the others run again alone), each failure's log after.
unit_tests() {
  step "Unit tests"
  local results="build/logs/unit-results.txt" failed=() status test shard log what
  rm -rf build/test-runs "$results"
  GODOT="$GODOT" ci/build/unit_tests.sh build/logs build/test-runs || true
  if [[ ! -s "$results" ]]; then
    echo "::error::the unit tests did not run (no $results)"
    return 1
  fi
  while read -r status _ test shard log; do
    [[ "$status" == FAIL ]] || continue
    what="$test"
    [[ "$shard" == - ]] || what+=" (shard $shard)"
    failed+=("$what")
    step "Failed: $what"
    cat "$log"
  done < <(sort -k3 "$results")
  if ((${#failed[@]})); then
    echo "::error::${#failed[@]} unit test run(s) failed: ${failed[*]}"
    return 1
  fi
  step "All unit tests passed"
}

# This machine's runs of the screenshots (all of them without SHOTS_SLICE), longest first: "gl
# <script>" for every script, "vulkan <script>" for those of the second set, and "shaders -", the
# check of every shader. A run with no time in shot-times.txt yet weighs an average one's.
shot_runs() {
  local script wanted times=ci/build/shot-times.txt
  {
    find tests/screenshots -name 'shot_*.gd' 2>/dev/null | sort | sed 's/^/gl /'
    for wanted in ${SHOTS_VULKAN:-shot_flashes shot_carrier_looks shot_spell_light shot_atmosphere_mist shot_atmosphere_shadows shot_motes shot_baked_floors shot_boss_intro shot_benchmark}; do
      script="tests/screenshots/$wanted.gd"
      if [[ -f "$script" ]]; then echo "vulkan $script"; fi
    done
    echo "shaders -"
  } | awk -v times="$times" 'FILENAME == times { took[$2 " " $3] = $1; next }
      { print (($0 in took) ? took[$0] : 100), $0 }' "$times" - \
    | ci/build/deal.sh "$SHOTS_SLICE"
}

# Each shot script saves PNGs to user://screenshots/ (scripts may only write to user://),
# which is Godot's data folder for the project under $XDG_DATA_HOME; every script gets a data
# folder of its own, so up to SHOT_JOBS of them (default: the cores, at most 8) run at once,
# each on its own virtual display (`--auto-servernum` started several at once can pick the same
# number, so each job is given one). --fixed-fps makes each frame 1/60 s of game time however
# slow it is to draw, so a script sees the same game whether it runs alone or beside seven others.
screenshots() {
  step "Screenshots (virtual display)"
  local virtual=1
  if ! command -v xvfb-run >/dev/null; then
    if [[ -n "${CI:-}" ]]; then
      echo "::error::xvfb-run is not installed (sudo apt-get install xvfb)"
      return 1
    elif [[ -z "${DISPLAY:-}" ]]; then
      echo "warning: xvfb-run is not installed and there is no display, so no screenshots were taken"
      return 0
    fi
    echo "xvfb-run is not installed, so the screenshots are drawn on the display $DISPLAY"
    virtual=0
  fi
  local runs="$PWD/build/screenshot-runs" script display=() failed=()
  local cores; cores=$(nproc)
  local parallel="${SHOT_JOBS:-$((cores < 8 ? cores : 8))}"
  rm -rf build/screenshots "$runs" && mkdir -p build/screenshots "$runs"
  : > build/screenshots/shots.txt
  local all=() vulkan=() shaders=0 kind dealt
  dealt=$(shot_runs) || { echo "::error::the screenshots' runs could not be dealt"; return 1; }
  while read -r kind script; do
    case "$kind" in
      gl) all+=("$script") ;;
      vulkan) vulkan+=("$script") ;;
      shaders) shaders=1 ;;
    esac
  done <<< "$dealt"
  # The gallery in the web's renderer (Compatibility, OpenGL), every script (of this slice).
  shot_set gl_compatibility opengl3 "" 100 "${all[@]}"
  # A second set in the desktop builds' renderer (Mobile, Vulkan; lavapipe on a runner), so a
  # drawing bug only the desktop shows is seen (the owner, 2026-11-22, D1): the scripts that show
  # the shaders, saved as vulkan_<name>.png beside the gallery's own. Needs a Vulkan driver.
  if compgen -G "/usr/share/vulkan/icd.d/*.json" >/dev/null; then
    shot_set mobile vulkan vulkan_ 200 "${vulkan[@]}"
  else
    echo "::warning::no Vulkan driver (sudo apt-get install mesa-vulkan-drivers), so no Vulkan screenshots were taken"
  fi
  ls -l build/screenshots
  if ((shaders)); then
    display=()
    ((virtual)) && display=(xvfb-run --auto-servernum --server-args="-screen 0 1280x720x24")
    renderer_shaders "${display[@]}" || failed+=("tests/smoke/renderer_shaders.gd")
  fi
  if ((${#failed[@]})); then
    echo "::error::${#failed[@]} screenshot script(s) failed: ${failed[*]}"
    return 1
  fi
}

# One set of screenshots: shot_set <rendering method> <driver> <file prefix> <first display number>
# <scripts...>. Runs up to $parallel at once (the caller's), each with a data folder of its own under
# $runs, copies their PNGs to build/screenshots/ as <prefix><name>.png and lists them in shots.txt; a
# script that fails is added to the caller's `failed`. SHOTS_ONLY narrows it as it does the gallery.
shot_set() {
  local method="$1" driver="$2" prefix="$3" first="$4" script name png count=0 ran=()
  shift 4
  for script in "$@"; do
    name=$(basename "$script" .gd)
    if [[ -n "${SHOTS_ONLY:-}" && " $SHOTS_ONLY " != *" $name "* ]]; then continue; fi
    ran+=("$script")
    count=$((count + 1))
    while (($(jobs -rp | wc -l) >= parallel)); do wait -n || true; done
    if ((virtual)); then
      display=(xvfb-run --server-num=$((first + count)) --server-args="-screen 0 1280x720x24")
    fi
    (
      started=$SECONDS
      XDG_DATA_HOME="$runs/$prefix$name" godot_checked "shot-$prefix$name" "${display[@]}" "$GODOT" --path . \
      --rendering-method "$method" --rendering-driver "$driver" --audio-driver Dummy --fixed-fps 60 --script "res://$script" \
      || touch "$runs/$prefix$name.failed"
      echo "SHOT TIME: $((SECONDS - started)) $([[ "$driver" == vulkan ]] && echo vulkan || echo gl) $script"
    ) &
  done
  wait
  for script in "${ran[@]}"; do
    name=$(basename "$script" .gd)
    [[ -f "$runs/$prefix$name.failed" ]] && failed+=("$script ($method)")
    for png in "$runs/$prefix$name/godot/app_userdata/$GAME_NAME/screenshots"/*.png; do
      [[ -f "$png" ]] || continue
      cp "$png" "build/screenshots/$prefix$(basename "$png")"
      echo "$name $prefix$(basename "$png")" >> build/screenshots/shots.txt
    done
  done
}

# Every shader compiled and drawn by both renderers (D1, 2026-11-22): the web's (Compatibility,
# OpenGL) and the desktop builds' (Mobile, Vulkan; lavapipe on a runner, `mesa-vulkan-drivers`).
# Without a Vulkan driver the Vulkan pass only warns. The arguments are the display to draw on.
renderer_shaders() {
  local status=0 data="$PWD/build/renderer-shaders"
  rm -rf "$data" && mkdir -p "$data"
  XDG_DATA_HOME="$data" godot_checked renderer-shaders-gl "$@" "$GODOT" --path . --rendering-method gl_compatibility \
    --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --script res://tests/smoke/renderer_shaders.gd \
    -- --expect=gl_compatibility || status=1
  if compgen -G "/usr/share/vulkan/icd.d/*.json" >/dev/null; then
    XDG_DATA_HOME="$data" godot_checked renderer-shaders-vulkan "$@" "$GODOT" --path . --rendering-method mobile \
      --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --script res://tests/smoke/renderer_shaders.gd \
      -- --expect=mobile || status=1
  else
    echo "::warning::no Vulkan driver (sudo apt-get install mesa-vulkan-drivers), so the shaders were not checked on Vulkan"
  fi
  return $status
}

# The recorder saves one folder per clip to user://clips/ (the format is in ci/smbot/clips.py);
# the ids to record are its user arguments, none meaning every clip. The clips are build output
# for the atlas and the PR comments, so a recorder that fails or is missing only warns.
clips() {
  step "Clips (virtual display)"
  rm -rf build/clips && mkdir -p build/clips
  if [[ ! -f tests/clips/record.gd ]]; then
    echo "warning: there is no tests/clips/record.gd yet, so no clips were recorded"
    return 0
  fi
  if ! command -v xvfb-run >/dev/null; then
    echo "::warning::xvfb-run is not installed (sudo apt-get install xvfb), so no clips were recorded"
    return 0
  fi
  local saved="$XDG_DATA_HOME/godot/app_userdata/$GAME_NAME/clips" id words=() ids=()
  read -ra words <<<"${CLIPS_ONLY:-}"
  for id in "${words[@]}"; do
    if [[ "$id" =~ ^[a-z0-9_]{1,60}$ ]]; then ids+=("$id"); else echo "skipping clip id '$id'"; fi
  done
  if [[ -n "${CLIPS_ONLY:-}" && ${#ids[@]} -eq 0 ]]; then
    echo "no valid clip ids in CLIPS_ONLY, so no clips were recorded"
    return 0
  fi
  rm -rf "$saved"
  godot_checked clips timeout 1500 xvfb-run --auto-servernum --server-args="-screen 0 1280x720x24" \
    "$GODOT" --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --script res://tests/clips/record.gd \
    -- "${ids[@]}" \
    || echo "::warning::the clip recorder failed (build/logs/clips.log); the clips it saved are kept"
  if [[ -d "$saved" ]]; then
    cp -r "$saved"/. build/clips/
  fi
  if [[ -f tools/atlas.py ]]; then
    python3 tools/atlas.py build/clips/atlas.json \
      || echo "::warning::tools/atlas.py failed, so the atlas lists the clips without their descriptions"
  fi
  echo "$(find build/clips -name meta.json | wc -l) clip(s) in build/clips"
}

export_preset() { # export_preset <preset>: a release export to the preset's export_path
  local preset="$1" out name="${1,,}"
  step "Exporting $preset"
  out=$(sed -n "/^name=\"$preset\"\$/,/^export_path=/s/^export_path=\"\(.*\)\"\$/\1/p" export_presets.cfg)
  rm -rf "$(dirname "$out")"
  mkdir -p "$(dirname "$out")"
  godot_checked "export-${name// /-}" "$GODOT" --headless --path . --export-release "$preset" "$out"
  [[ -s "$out" ]] || { echo "::error::$preset export produced no $out"; exit 1; }
  local platform
  case "$preset" in
    Web*) platform=web ;;
    Windows*) platform=windows ;;
    Linux*) platform=linux ;;
    *) echo "::error::no platform known for the preset $preset"; exit 1 ;;
  esac
  check_native_export "$platform" "$(dirname "$out")"
  check_webrtc_export "$platform" "$(dirname "$out")"
  [[ "$platform" == web ]] || install_webrtc_notices "$(dirname "$out")"
  # The web export draws straight to its canvas, with no offscreen framebuffer and its per-frame
  # blit (ci/smbot/webswap.py; the owner's request of 2026-12-14).
  if [[ "$platform" == web ]]; then
    PYTHONPATH=ci python3 -m smbot.webswap "${out%.html}.js"
    PYTHONPATH=ci python3 -m smbot.websw "${out%.html}.service.worker.js"  # a newer build takes over safely
  fi
}

# check_native_loaded <linux|web>: the exported test runs say the native module ran (the timing
# and stress runners print `BENCH: native module loaded` / `on`), and none says it did not.
check_native_loaded() {
  [[ "${NATIVE:-1}" == 0 ]] && return 0
  local logs=(build/logs/*-"$1".log)
  if grep -l -E "BENCH: native module (not built|off)" "${logs[@]}" 2>/dev/null; then
    echo "::error::an exported $1 test run ran without the native module (logs above)"
    exit 1
  fi
  grep -q -E "BENCH: native module (loaded|on)" "${logs[@]}" 2>/dev/null \
    || { echo "::error::no exported $1 test run said the native module ran (BENCH: native module ...)"; exit 1; }
}

export_all() {
  local preset
  for preset in Web Windows Linux; do
    export_preset "$preset"
  done

  step "Boot smoke test (exported Linux build)"
  godot_checked smoke-linux build/linux/"$GAME_NAME".x86_64 --headless --quit-after 300

  # The shipped presets leave tests/ out; "Linux Test" is the Linux preset with tests, never
  # packaged. An exported build can't run a --script, so the game starts each test runner on its
  # user argument. The runs are the game's own (tests/build.json, which the bot maintains:
  # for Spellmerge the 4-bot test, the stress run and the projectile timing); none skips this.
  local runs name arg label linux_ok web_ok web_timeout
  runs=$(PYTHONPATH=ci python3 -m smbot.config runs)
  if [[ -n "$runs" ]]; then
    rm -rf build/linux-test && mkdir -p build/linux-test
    godot_checked export-linux-test "$GODOT" --headless --path . --export-release "Linux Test" build/linux-test/"$GAME_NAME".x86_64
    [[ -s build/linux-test/"$GAME_NAME".x86_64 ]] || { echo "::error::Linux Test export produced no binary"; exit 1; }
    check_webrtc_export linux build/linux-test
    while IFS=$'\t' read -r name arg label linux_ok web_ok web_timeout; do
      step "$label (exported Linux build with tests)"
      # Drawn on the main thread: --headless has a stand-in renderer whose texture table is not safe
      # from the export's render thread, so it reports leaked textures at exit (never in a real window).
      godot_checked "$name-linux" timeout 300 build/linux-test/"$GAME_NAME".x86_64 --headless --render-thread safe -- "$arg"
      grep -q -- "$linux_ok" "build/logs/$name-linux.log" \
        || { echo "::error::$label did not print '$linux_ok' in the Linux Test export"; exit 1; }
    done <<<"$runs"
    check_native_loaded linux
    # The Windows preset with tests: not run here, but kept with the other two for the daily run's
    # platforms job, which plays the same replays in all three, Windows on a Windows runner
    # (.github/workflows/platforms.yml, online-ready N8).
    export_preset "Windows Test"
  fi

  step "Boot smoke test (web build in headless Chrome)"
  local status=0
  PYTHONPATH=ci python3 -m smbot.websmoke build/web --expect "$READY_LINE" --warn-load "$WEB_LOAD_WARN" \
    --screenshot build/logs/web.png || status=$?
  if ((status == 2)) && [[ -z "${CI:-}" ]]; then
    echo "warning: Chrome is not installed, so the web build was not smoke-tested"
    return 0
  elif ((status != 0)); then
    return 1
  fi

  # "Web Test" is the Web preset with tests/, never zipped or deployed. The game reads the run's
  # argument from the page's start config, which websmoke fills in. The logs go to build/logs like
  # the Linux ones, so the Daily log can quote them (smbot.summary).
  [[ -n "$runs" ]] || return 0
  rm -rf build/web-test && mkdir -p build/web-test
  godot_checked export-web-test "$GODOT" --headless --path . --export-release "Web Test" build/web-test/index.html
  [[ -s build/web-test/index.html ]] || { echo "::error::Web Test export produced no index.html"; exit 1; }
  PYTHONPATH=ci python3 -m smbot.webswap build/web-test/index.js
  PYTHONPATH=ci python3 -m smbot.websw build/web-test/index.service.worker.js
  check_webrtc_export web build/web-test
  while IFS=$'\t' read -r name arg label linux_ok web_ok web_timeout; do
    step "$label (exported web build with tests, headless Chrome)"
    PYTHONPATH=ci python3 -m smbot.websmoke build/web-test --page-args="$arg" --expect "$web_ok" \
      --timeout "$web_timeout" 2>&1 | tee "build/logs/$name-web.log"
  done <<<"$runs"
  check_native_loaded web
}

zip_dir() { # zip_dir <dir> <zip>: sorted entries, fixed timestamps, file modes kept
  python3 - "$1" "$2" <<'PY'
import os, sys, zipfile
src, out = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
    for root, dirs, files in os.walk(src):
        dirs.sort()
        for name in sorted(files):
            path = os.path.join(root, name)
            info = zipfile.ZipInfo(os.path.relpath(path, src), date_time=(2026, 1, 1, 0, 0, 0))
            info.external_attr = (os.stat(path).st_mode & 0o777 | 0o100000) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with open(path, "rb") as fh:
                zf.writestr(info, fh.read())
PY
}

package() { # package [platform...]: zips build/<platform> into dist/ (default: all three)
  local platforms=("$@") name platform
  ((${#platforms[@]})) || platforms=(web windows linux)
  step "Packaging"
  rm -rf dist && mkdir -p dist
  for platform in "${platforms[@]}"; do
    name="$SLUG-$platform-$VERSION.zip"
    zip_dir "build/$platform" "dist/$name"
  done
  (cd dist && sha256sum ./*.zip | sed 's| \./| |' > SHA256SUMS)
  cat dist/SHA256SUMS

  # Budgets warn, with likely fixes; they never fail the build (docs/PLAN.md, "Gates are sparse").
  step "Size budgets"
  local size
  for platform in "${platforms[@]}"; do
    [[ "$platform" == web ]] || continue
    size=$(stat -c %s "dist/$SLUG-web-$VERSION.zip")
    echo "web: $((size / 1000)) kB of $((WEB_BUDGET / 1000)) kB"
    ((size <= WEB_BUDGET)) || echo "::warning::web download is over its $((WEB_BUDGET / 1000000)) MB budget (tests/build.json). Not a failure. Likely fixes: big textures or sounds added recently (art/manifest.json, audio/manifest.json), content the Web preset could leave out (export_presets.cfg, exclude_filter), uncompressed imports"
  done
  for platform in "${platforms[@]}"; do
    [[ "$platform" == web ]] && continue
    size=$(stat -c %s "dist/$SLUG-$platform-$VERSION.zip")
    echo "$platform: $((size / 1000)) kB of $((DESKTOP_BUDGET / 1000)) kB"
    ((size <= DESKTOP_BUDGET)) || echo "::warning::$platform download is over its $((DESKTOP_BUDGET / 1000000)) MB budget (tests/build.json). Not a failure. Likely fixes: big textures or sounds added recently, uncompressed imports, test or source files the export should exclude"
  done
}

mkdir -p build
touch build/.gdignore # keeps Godot from importing the exported files as game assets
setup_godot
mkdir -p build/logs
if ((QUICK)); then
  if [[ "$VERSION" != dev ]]; then
    stamp
    trap reset_build_info EXIT
  fi
  setup_native linux
  setup_webrtc
  import_and_smoke
  ((TESTS)) && unit_tests
  ((SHOTS)) && screenshots
  ((CLIPS)) && clips
  step "Quick check passed"
  exit 0
fi
stamp
trap reset_build_info EXIT
if ((${#ONLY_PLATFORMS[@]})); then
  # Linux too: the editor that imports and exports here runs on Linux, and it fails on an extension
  # with no library for its own platform.
  setup_native $(printf '%s\n' linux "${ONLY_PLATFORMS[@]}" | sort -u)
  setup_webrtc
  if ((TESTS)); then
    import_and_smoke
    unit_tests
  else
    step "Importing"
    godot_checked import "$GODOT" --headless --path . --import
  fi
  declare -A PRESETS=([web]=Web [windows]=Windows [linux]=Linux)
  for platform in "${ONLY_PLATFORMS[@]}"; do
    export_preset "${PRESETS[$platform]}"
  done
  if [[ " ${ONLY_PLATFORMS[*]} " == *" linux "* ]]; then
    step "Boot smoke test (exported Linux build)"
    godot_checked smoke-linux build/linux/"$GAME_NAME".x86_64 --headless --quit-after 300
  fi
  package "${ONLY_PLATFORMS[@]}"
  if ((SHOTS)) && ! screenshots; then
    echo "::warning::some screenshots failed; the build goes out without them (the daily run fails on them)"
  fi
  step "Done: dist/ (${ONLY_PLATFORMS[*]}$( ((TESTS)) || echo ", unchecked"))"
  exit 0
fi
setup_native linux web windows
setup_webrtc
import_and_smoke
if ((!UNCHECKED)); then
  unit_tests
  screenshots
fi
export_all
package
step "Done: dist/"
