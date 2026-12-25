# film.sh <name> <folder of art> <who>: a scratch copy of the project with that art, imported and filmed there
S=/tmp/claude-0/s/753594124774/scratchpad; R=/home/user/spellmerge; P=$S/copy/$1; mkdir -p "$P" "$S/film/$1" "$S/data/$1"
cd $R && tar c --exclude=./.git --exclude=./build . | tar x -C "$P"; cd "$P" || exit 1
cp "$S/$2/"*@2x.png content/bosses/favourite/
[ "$1" = coil ] && sed -i 's/^const LIT_FROM.*/const LIT_FROM: float = 0.93/; s/^const DARK_UNDER.*/const DARK_UNDER: float = 0.52/' gameplay/actor/coil_part.gd
export XDG_DATA_HOME="$S/data/$1"; G=$R/build/godot/Godot_v4.7.2-stable_linux.x86_64
timeout -k 10 300 $G --headless --path . --import >/dev/null 2>&1
WHO=$3 timeout -k 10 400 xvfb-run -a -s "-screen 0 1280x720x24" $G --path . --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 --script res://tests/screenshots/shot_zz_king.gd > "$S/film_$1.log" 2>&1; echo "$1 $?"
find "$XDG_DATA_HOME" -name "king_*.png" -exec cp {} "$S/film/$1/" \;
