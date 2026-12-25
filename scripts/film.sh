#!/bin/bash
# film.sh <out folder> <bosses>
cd /home/user/spellmerge; S=/tmp/claude-0/s/549288362589/scratchpad
G=/home/user/spellmerge/build/godot/Godot_v4.7.2-stable_linux.x86_64; export XDG_DATA_HOME=$S/godot_data
timeout -k 10 600 $G --headless --path . --import >$S/import.log 2>&1
rm -rf "$S/godot_data/godot/app_userdata/Spellmerge/screenshots"
BOSSES=$2 timeout -k 10 580 xvfb-run -a --server-args="-screen 0 1280x720x24" $G --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --script res://tests/screenshots/shot_zz_finish.gd >$S/film.log 2>&1; echo "exit $?"
mkdir -p $S/film/$1; find $S/godot_data -path '*screenshots*' -name '*.png' -exec cp {} $S/film/$1/ \;
tail -5 $S/film.log; ls $S/film/$1
