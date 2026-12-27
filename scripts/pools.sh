#!/bin/bash
# pools.sh <tree> <out> <display>
S=/tmp/claude-0/s/059613166340/scratchpad; . $S/scenes.sh; F="$F1+film=2+step=2+skip=60"
C="room=castle_corridor+wiz=230,250+stand=150,290;320,240;400,330;270,340;90,240;520,280+$F"
E="room=castle_corridor+wiz=960,310+stand=860,260;1060,350;1000,230;800,360;1120,260;900,400+$F"
P="room=castle_post+wiz=600,290+stand=520,250;690,260;700,420;560,360;860,350;320,400+$F"
R="room=castle_round+wiz=416,290+stand=340,250;490,260;460,370;200,400;640,420;380,330+$F"
SC="$C+name=cor_none+candles=none|$C+name=cor_few+candles=1|$E+name=far_none+candles=none|$P+name=post_none+candles=none|$P+name=post_few+candles=0|$R+name=round_none+candles=none|$R+name=round_few+candles=0,4,8"
cd $1; export XDG_DATA_HOME=$S/$2; mkdir -p $XDG_DATA_HOME
timeout -k 10 300 xvfb-run --server-num=$3 --server-args="-screen 0 1280x720x24" $1/build/godot/Godot_v4.7.2-stable_linux.x86_64 --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --script $S/shotswt/scripts/zz_last_shades.gd -- "--scenes=$SC" > $S/$2.txt 2>&1; echo "exit $?"
