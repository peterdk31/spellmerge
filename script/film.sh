#!/bin/bash
# film.sh id [args]: one clip
S=/tmp/claude-0/s/399432314058/scratchpad; cd $S/proj; G=$PWD/build/godot/Godot_v4.7.2-stable_linux.x86_64
export ROOM=${ROOM:-arena_12/arena_12}
export XDG_DATA_HOME=$S/runs/$1/data XDG_CONFIG_HOME=$S/runs/$1/config XDG_CACHE_HOME=$S/runs/$1/cache; mkdir -p $XDG_DATA_HOME
timeout -k 10 300 xvfb-run -a --server-args="-screen 0 1280x720x24" $G --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --script res://tests/screenshots/${SCRIPT:-mock_foes}.gd -- "$@" > $S/runs/$1.log 2>&1
