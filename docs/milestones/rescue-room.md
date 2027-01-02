# The rescue room: somebody caged, and what they give

The owner, 2 January 2027, on a beginner who seldom got anybody home and gained nothing from run to run ([first-playthrough.md](first-playthrough.md)):

- Where to find the people for the hub: "It should be its own room. That's how it should be for most of the recues. And when first encountering them in a run, they should give a relevant reward if it makes sense. Like the scribe giving some stats for the run"

Everything below that is not in quotes is the builder's choice, and says why.

## The room

- **Its door** shows a living staff behind bars. Nothing else in the game does.
- **When:** in the Vaults (the first place), row 2 or 3 by the run's seed, before the mini boss. Row 1 is left alone, so the first choice of a first run is about a card. Only while somebody is left to free for the party's save, and one a run.
- **Always offered, never forced:** every room of the row before has a door to it and at least one other. Passed by, it is there again next run, with the same folk in it.
- **What is in it:** the Gaol. A cage twice a wizard's height stands chained on a round floor in a shaft of light, and the folk itself is in it, holding the bars and now and then starting back. Over the north wall a row of empty cages hangs in the dark, a bar bent out of each: others were here before.
- **A fight, no harder than any of its row.** Somebody locked up with nobody watching reads as a gift lying about, and with no fight the room would be the best door for nothing. Until the guards are down no spell opens the cage, or stray shots would do it in the first seconds and nobody would see it. Then whoever is in it throws themselves at the bars and calls out, and one spell of a player's breaks it, any spell cast at it from close by, a dash or a shield too: the cap jumps off, the bars fly and bounce, the chains fall slack. They step out, shake themselves, speak, hand over the gift and go home in a beam.
- **No chest.** What the folk gives is the reward.
- **Everybody home: the room is gone** from the maps, and its row is rolled as before. (A use for it then is only proposed, below.)

## Who waits where

| Folk | Where, in a chamber run | Why |
| --- | --- | --- |
| the Scribe, the Binder, the Archivist, the Steward, in that order | the rescue room | the Scribe first: the tome is the one place that makes every later run stronger |
| the Wright | the first boss's room, until the others are home; then the rescue room | "most of the rescues": the Wright was made as what the first boss gives, and is a good one. But nobody who can't down that boss is kept from them for good |

A run can therefore free two: one in the rescue room, and the Wright. A world run's cages stand where they did, one a run, with no guards.

## The gifts

For the rest of the run, for the whole party, in a world run too. The folk says one line, a sign says what it was, and a gift that is worn is seen going to each player.

| Folk | Gives | Says | The sign |
| --- | --- | --- | --- |
| the Scribe | 10 % health, damage, mana and speed | Hold still, I'm writing you down as stronger. There. | +10% health, damage, mana, speed |
| the Binder | each player picks one of three cards, at level 2 | Nobody does that for free. Take this and we're even. | Pick a level 2 card |
| the Archivist | one more choice in every chest | Shh! Look under the false bottom. Every chest has one. | 1 more choice in every chest |
| the Steward | two healing potions a player, before the mini boss | Oh good. I packed for you too. Weeks ago, but still. | Healing potions for everyone |
| the Wright | each player picks one of three relics | Took you long enough. Here, I had time to make something. | Pick a relic |

A gift is data on the folk (`FolkGift`), so a new folk brings its own. The run holds who gave (`Sim.gifts`), so a saved run and a snapshot have it too, and a wizard that joins later gets the Scribe's and the Archivist's. What is laid by the cage is for those there.

## The hub

A beginner spent their Runedust on the cheapest thing and gained nothing, so the newly raised place had to be seen. The owner, 2027-01-02: "The Scribe calls you over": "The prices stay. The Scribe waves and the place glows until you've bought something there." So a folk **waves and hops in a shaft of light**: from the coast, while its islet waits to be raised, until a player comes up to it; and at its place, until the save has bought something there, once a save, and a save that had bought there before never sees it. Every folk whose place sells something does it (the Scribe's tome, the Binder's pacts, the Steward's perks, the Wright's blueprints once one is found); the Archivist's sells nothing. Out of the picture, it waves from its edge with an arrowhead to it: the tome's islet is out of it from where a wizard lands. Nothing says what to buy.

## What it did to a first playthrough

Bots that play as a beginner does (`play novice`), 32 fresh saves, their first run, before both changes (the room, and every mini boss's Runedust) and after:

| First run | Before | After |
| --- | --- | --- |
| Rooms cleared (mean) | 5.6 (4.8 to 6.5) | 6.0 (5.1 to 6.9) |
| Met the first boss | 3% | 9% |
| Minutes | 3.4 | 3.6 |
| Somebody freed | 1 of 32 | 12 of 32 |

The room was offered in 31 of the 32, entered in 15, and 12 of those freed who was in it. Two died in it, having come in with 21% and 7% of their health; one could not open the cage, which is why any spell cast at it from close by opens it now. That the runs got longer is within the noise (0.4 rooms, -0.4 to 1.2): what changed is who comes home.

These are of a build just before the cage was drawn anew and before Runedust had to be picked up, so no Runedust is given here.

Twelve fresh saves of eight runs each, before and after, with the Runedust picked up:

| Over eight runs | Before | After |
| --- | --- | --- |
| Saves that freed somebody (first in, median) | 3 of 12 (run 6) | 12 of 12 (run 2) |
| Folk home after eight runs (mean) | 0.2 | 3.9 |
| Saves that bought a rank at the tome | 0 of 12 | 8 of 12 (the first before run 3 to 6) |
| Runedust a save | 49 | 105 |
| Rooms cleared, all runs | 5.5 (4.9 to 6.0) | 6.5 (5.9 to 7.0) |
| Met the first boss | 4% | 14% |
| Beat the first boss | 0 of 96 | 0 of 96 |

| Rooms cleared in run | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Before | 6.0 | 4.5 | 4.2 | 4.3 | 5.8 | 6.5 | 6.2 | 6.1 |
| After | 6.4 | 6.6 | 5.8 | 6.3 | 5.5 | 6.5 | 6.3 | 8.2 |

Somebody comes home in every save and the tome gets used. Runs are a room longer, but they do not get longer from run to run for certain (0.15 rooms a run, -0.06 to 0.37), and no bot has beaten the first boss. The room was entered 52 times and ended 10% of those runs.

## For the owner to decide

1. **The rescue room once everybody is home.** Proposed, not built: now and then a stray staff that is no hub folk, freed for a staff or a card. Today the room is simply gone.
2. **A little Runedust beside the gift.** Proposed, not built: 5, lying by the cage once it is broken. A first rank at the tome costs 15, so three freed give one even to somebody who never downs a mini boss (15 each). Against it: the gift is already why one picks that door, and Runedust for the mini boss is easier to remember as the one rule.
3. **The folk's words** are all new and the builder's.

## Where it is

`content/room_kinds/rescue.tres`, `content/rooms/crypt/crypt_rescue/`, `content/runs/chambers.tres` (`rescue_from`, `rescue_to`), `gameplay/run` (`ChamberGenerator`, `FolkCages`, `CagedFolk`), `core/base/folk_gift.gd`, `gameplay/rewards` (what is laid), `gameplay/feel` (`folk_beams.gd`, `hub_folk.gd`), `content/props/folk_cage`. Tests: `tests/gameplay/flow/test_rescue_room.gd`, `tests/gameplay/run/test_folk_cages.gd`, `test_chamber_generator.gd`, `tests/gameplay/feel/test_hub_folk.gd`; pictures `tests/screenshots/shot_rescue_room.gd`, `shot_hub_folk.gd`.
