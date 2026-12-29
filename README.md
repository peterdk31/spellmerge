# The Crutch and the Cane: the rework

`fight_part1.mp4` to `fight_part6.mp4`: one whole fight with sound (79 s), a player who keeps at range (a bot with 2000 health, so it never falls; it dodges little).

The film and the stills are from before the last tuning: By the Crook still throws three hooks, the small shots are faster, and the numbers over the players are not the final ones. The table is of the final fight.

| Against a far player | Before | After |
| --- | --- | --- |
| One player: quiet (nothing coming at them), both standing | 96 % | 36 % |
| Quiet, one left alone: mostly the Cane; the Crutch | 78 % | 39 %; 32 % |
| Health lost a minute, both standing: with a careful dash; with none | 0 (none) | 128; 127 |
| The same, one left alone: mostly the Cane; the Crutch | 32 (none) | 121, 134; 202 |
| Length of the fight | 31 s | 81 s |
| Four players: quiet, both standing; one left alone | 94 %; 81 % | 48 %; 49 % |
| Four players: health each loses a minute | 5 | 84; 58 |
| Work a frame, four players, both last forms at once (no drawing) | 11.5 ms | 11.2 to 12.5 ms (three runs) |

"After" is with the factor of place 5 (x1.8, now in main), "before" without it. Sixteen bot fights for one player, eight for four and for the lone Crutch; one fight differs from the next by a third and more.

**Brought down after the first film** (257 a minute without a dash, now 127): the small shots no longer shove the player into walls, a hidden second hit; By the Crook is one great hook where three came back from behind; Shove Off comes less often. The small shots are a little slower and stay longer, so there is less quiet, not more.
