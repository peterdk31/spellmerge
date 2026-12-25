#!/bin/bash
cd /tmp/claude-0/s/822057332840/scratchpad/game
timeout -k 10 250 /home/user/spellmerge/build/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --fixed-fps 60 --script res://tests/screenshots/shot_boss_patterns.gd -- --boss=the_wizard "$@" 2>&1 | grep "PATT\|SCRIPT ERR" | head -20
