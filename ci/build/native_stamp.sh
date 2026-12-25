#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
# SPDX-License-Identifier: GPL-3.0-or-later
#
# The stamp of the native module's sources: one SHA-256 over every file that decides what
# ci/build/native.sh builds (native/src/, SConstruct, build_profile.json, native.sh itself, and the
# pinned Godot and tools in ci/build/godot.env). native.sh writes it to native/bin/sources.sha256
# only when it built all three platforms in one run, followed by the three libraries' own hashes;
# ci/build/build.sh checks both (the stamp is the sources', and the libraries are those built), so a
# change to the module's C++ that comes without its rebuilt libraries fails the build (the owner's
# decision of 2026-11-29: the libraries are committed and CI no longer builds them).
#
#   ci/build/native_stamp.sh          prints the stamp of the sources as they are
set -euo pipefail

cd "$(dirname "$0")/../.."
{
  find native/src -type f \( -name '*.cpp' -o -name '*.h' \) -print0 | LC_ALL=C sort -z | xargs -0 sha256sum
  sha256sum native/SConstruct native/build_profile.json ci/build/native.sh
  grep -E '^(GODOT_|EMSDK_|SCONS_)' ci/build/godot.env
} | sha256sum | cut -d' ' -f1
