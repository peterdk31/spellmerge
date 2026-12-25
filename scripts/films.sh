S=/tmp/claude-0/s/753594124774/scratchpad
for a in "$@"; do IFS=: read n f w <<< "$a"; bash $S/film.sh $n $f $w & done; wait
