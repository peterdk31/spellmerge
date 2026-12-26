#!/bin/bash
cd /tmp/claude-0/s/822057332840/scratchpad/game
timeout -k 10 230 xvfb-run -a /home/user/spellmerge/build/godot/Godot_v4.7.2-stable_linux.x86_64 --path . --fixed-fps 60 --rendering-method gl_compatibility --script res://tests/screenshots/$1.gd ${@:2} 2>&1 | grep -E "SHOT|SHADER|rror.*(res|hader)|PATTERN|PHASE|^LOG|SCRIPT ERROR|FAILED|night" | head -${LINES_MAX:-25}
