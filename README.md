# The Crutch and the Cane: the rework

`fight_part1.mp4` to `fight_part6.mp4`: one whole fight with sound (79 s), a player who keeps at range (a bot with 2000 health, so it never falls; it dodges little).

The film and the stills are from before the last tuning: By the Crook still throws three hooks, the small shots are faster, and the numbers over the players are not the final ones. The table is of the final fight.

| Against a far player who never falls | Before | After |
| --- | --- | --- |
| Health lost in the whole fight, one player: with a careful dash; with none (the middle one of sixteen fights; their mean) | | 176; 163 (198; 176) |
| One player: quiet (nothing coming at them) in the whole fight: with the dash; with none | | 36 %; 29 % |
| Quiet, both standing: the same two | 96 % | 35 %; 28 % |
| Quiet, one left alone (mostly the Cane): the same two | 78 % | 38 %; 31 % |
| Health lost a minute, both standing: the same two | 0 (none) | 170; 163 |
| The same, one left alone (mostly the Cane) | 32 (none) | 138; 124 |
| Length of the fight | 31 s | 75 s |
| Four players: quiet, both standing; one left alone | 94 %; 81 % | 45 %; 44 % |
| Four players: health each loses in the whole fight | | 65 (mean 74) |

After: sixteen fights a number, by `tests/bots/far_fights.gd`, with the factor of the fifth place, 1.8. Before: with the older measure and without that factor, which did not exist yet. Fights differ a great deal: 0 to 578 lost.
