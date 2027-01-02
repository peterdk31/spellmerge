# A first playthrough: does a new save get anywhere?

The owner, 2 January 2027: "I think we should focus on getting a fresh save (and more importantly a first playthrough) to feel good. Can you make a pretty mediocre bot, that starts up and plays through the game alone. Is there meaningful progression from run to run? Only focus on the chamber run! Does he go further after spending some Runedust? Did he upgrade his staff? Did that help him? Which starter build?"

So there is now a beginner: a bot with slow hands that builds as somebody new would. It played the chamber run alone, from nothing, hundreds of times. It changes nothing by itself; what was built from it says so under "What there is to find". The bench is [tests/bots/README.md](../../tests/bots/README.md), "The beginner". All figures but those of that section are from main `14b6b551`: the game before the handful and the early chests, the rescue room and the new crypt enemies.

Some rows are **still to come** and say so; they will be filled in here.

## The answers

- **Is there progression from run to run? Hardly.** Over 12 saves of 8 runs a beginner clears 6.0 rooms in its first run and 6.0 in its eighth (5.6 in the first runs of 32 saves, 95% range 4.8 to 6.5). The first boss is room 12, and nobody beat it.
- **Does it go further after spending Runedust? No.** The same saves played without ever spending come out the same: over all eight runs the spender is 0.1 rooms behind, somewhere between 0.5 behind and 0.4 ahead.
- **Why not?** There is little to spend, and little worth buying where it can be spent. Nearly half the runs (46 %) bring home none; a whole save of 8 runs earns 47. The tome, the one place that sells health and damage for good, belongs to the Scribe, who waits in the fourth place. No beginner has been there.
- **Would the hub help if it could be bought? Yes, a lot.** A new save that owns everything the hub sells clears 10.3 rooms in place of 5.6. The tome alone is about half of that.
- **Did it upgrade its staff? Never.** No save sent a staff home or got any Heartwood in 8 runs: both come from beating a boss.
- **Which starter build? The Warden, by far.** It clears 9.5 rooms, the Marksman 6.5, the Brawler 5.6 and the Stormcaller 3.9. Somebody who picks nothing gets the Brawler.
- **Can it be made to climb? Yes.** With the folk found early, some sure Runedust each run, and that Runedust spent on the tome, the later runs go 1.2 rooms further. With an earlier rest and no challenge room as well, 2.2 rooms, and the runs climb steadily. Even then only 1 save in 12 beat the first boss.

## What the owner has decided (2 January 2027)

| About | The owner's words | What the bench says to it |
| --- | --- | --- |
| Hub folk | "It should be its own room. That's how it should be for most of the recues. And when first encountering them in a run, they should give a relevant reward if it makes sense. Like the scribe giving some stats for the run" | Found at the first mini boss, every save frees somebody by its second run (today 3 of 12 in eight runs). By itself that makes no run longer; the reward in the run is new and not measured. |
| Runedust | "The mini boss always drops some" | The first two mini bosses already always drop 8 (`content/meta/drops`). Only about half of a beginner's runs get past the first one (52 of 96), while every trial below laid its pile at the first cleared room, which 95 of 96 reach. So expect less from the same pile at the mini boss. |
| Default build | "Keep the Brawler" | So the first thing a new player meets is the second weakest start. Why it falls so far behind the Warden is the next thing to be measured. |
| The first place's challenge room | "Leave it as it is" | It ends 8 of the 9 first runs that go in, at 93 % health on average. |

## Run by run

Rooms cleared, on average. Every row is the same 12 saves. The last columns compare runs 5 to 8 with the same runs today, and count the saves that beat the first boss, the Old Broom.

| | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | Runs 5 to 8 against today | Beat the Old Broom |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Today | 6.0 | 4.5 | 4.2 | 4.3 | 5.8 | 6.5 | 6.2 | 6.0 | | 0 |
| Today, never spending | 6.0 | 5.2 | 4.9 | 4.6 | 5.7 | 6.2 | 5.3 | 6.1 | -0.3 (-0.8 to 0.2) | 0 |
| Folk found at the mini boss | 6.6 | 5.3 | 5.2 | 3.8 | 5.2 | 5.2 | 4.9 | 6.7 | -0.6 (-1.5 to 0.4) | 0 |
| ... and 15 Runedust a run, spent on the cheapest thing | 6.6 | 6.2 | 5.4 | 5.2 | 5.2 | 7.1 | 6.3 | 6.1 | 0.0 (-0.9 to 1.0) | 0 |
| ... and 8 a run, spent on the tome | 6.6 | 5.6 | 5.2 | 6.9 | 6.2 | 7.8 | 5.9 | 7.9 | 0.8 (0.2 to 1.4) | 0 |
| ... and 15 a run, spent on the tome | 6.6 | 5.8 | 6.1 | 7.8 | 7.1 | 8.4 | 6.1 | 7.8 | 1.2 (0.7 to 1.7) | 0 |
| ... and 30 a run, spent on the tome | 6.6 | 5.8 | 5.4 | 7.1 | 7.0 | 7.4 | 6.9 | 8.2 | 1.2 (0.2 to 2.3) | 2 (runs 4 and 6) |
| All together: 15 on the tome, a rest right behind the mini boss, no challenge room in the first place | 6.7 | 5.6 | 6.0 | 7.5 | 7.8 | 8.7 | 8.3 | 8.6 | 2.2 (1.3 to 3.1) | 1 (run 6) |

- **What it is spent on matters as much as how much there is.** The same 15 a run gave nothing that can be told when the cheapest thing was bought first. The tome gives 10 % health, damage, mana or speed a rank.
- **8, 15 and 30 can't be told apart** with 12 saves, nor can one run number from the next: read the last columns, not the wiggles.
- **Still to come:** the pile without the folk, all together with nothing spent (how much of the 2.2 is the spending), all together with the Warden, the Warden run by run, and folk at the mini boss with the bigger pile dropped by the mini boss itself, which is nearest to what the owner chose.

What a save of 8 runs bought today, most first: Full Purse (1.2 a save), Rich Dead, Lucky Find and Mending Drops at the Runekeeper, then the Armory Kit and a blueprint now and then. The first purchase is before the second run in every save.

## The first run

**The ways to begin, 32 first runs each:**

| | Rooms cleared | Met the first boss | Left the first place | Against today's beginner, save by save |
| --- | --- | --- | --- | --- |
| The beginner, as the game starts (Brawler) | 5.6 (4.8 to 6.5) | 3 % | 0 % | |
| Marksman | 6.5 (5.4 to 7.8) | 16 % | 6 % | 0.9 (-0.1 to 2.0) |
| Stormcaller | 3.9 (3.1 to 4.8) | 6 % | 0 % | -1.7 (-2.7 to -0.7) |
| Warden | 9.5 (8.3 to 10.8) | 41 % | 19 % | 3.8 (2.6 to 5.2) |
| Brawler, owning all the hub sells | 10.3 (8.9 to 11.7) | 53 % | 19 % | 4.7 (3.1 to 6.1) |
| Brawler, owning all of the tome | 8.1 (7.2 to 8.9) | 28 % | 0 % | 2.4 (1.5 to 3.4) |
| Brawler, a rest right behind the first mini boss | 5.9 (5.0 to 6.8) | 3 % | 0 % | 0.3 (-0.3 to 0.9) |

- **The Stormcaller is the trap:** 54 % of the health it loses is to its own spells.
- **In minutes:** a first run lasts 3.4 minutes (the shortest 1.3, the longest 6.5). The first new card comes at 0.7, the first staff at 1.0, the mini boss and the first relic at 2.3, a blueprint at 3.0. The longest stretch with nothing new is 1.0 minute in the middle run and 2.0 in the worst: a first run is short, not empty.
- **Left unused:** 43 coins, and the staff that attacks ends with 4.7 cards in 9.9 places. The cards are not lying in the bag (0.3 a run): it found no more. 19 of 32 runs had a shop on a door and 6 went in.

**Older rows, somewhat too low or too high.** Two mistakes of the bot were mended after these were played (below), and they will be played again: 16 to 32 first runs each.

| | Rooms cleared | Against the beginner of the same set |
| --- | --- | --- |
| The good bot | 7.3 (6.6 to 8.1) | 1.5 (0.1 to 2.8) |
| The good bot, owning all | 9.9 (9.3 to 10.4) | 4.0 (3.0 to 5.1) |
| The good bot, everything unlocked | 10.2 (9.6 to 10.8) | 4.6 (3.2 to 6.1) |
| The beginner, everything unlocked | 10.2 (8.2 to 12.4) | 4.6 (2.4 to 6.9) |
| The beginner with the good bot's hands | 8.2 (6.9 to 9.8) | 2.7 (1.2 to 4.4) |
| The beginner, leaving what it finds in the bag | 5.6 (4.4 to 6.7) | 0.0 (-1.3 to 1.2) |
| Owning the Runekeeper's boons | 6.9 (5.9 to 8.0) | 1.1 (0.4 to 1.9) |
| Owning every blueprint | 5.4 (4.6 to 6.3) | -0.4 (-1.4 to 0.5) |
| Owning the Armory Kit | 5.9 (5.2 to 6.7) | 0.0 (-1.1 to 1.1) |
| A kept staff taken along | 6.2 (5.3 to 7.2) | 0.3 (-0.8 to 1.5) |
| A kept staff grown with the 250 Heartwood all eight bosses leave | 6.4 (5.4 to 7.4) | 0.5 (-0.8 to 1.7) |

So a kept staff would not show in a first place either, grown or not; those saves were given the staff, since none earned one. The blueprints and the Armory Kit do nothing that can be measured.

## What there is to find

"The player doesn't get good finds" came first in the list of what to make better, so it was tried. In a first run only 8 kinds of cards could be found, and none of them deepens a spell. **The owner's answer: both** a handful of simple cards there from the start, and more cards in the first rooms. Built so, 2 January 2027:

- **The handful, in every save from the start:** Bigger, +2 (two more shots at full damage), Faster Casting, Homing and Echo. The owner on +2: "Yes, from the start". A save that had built one of them gets its Runedust back, once.
- **The early chests:** in the first place of every chamber run, the fights of the first three rows each leave every player a chest of cards beside the one their door promised (only the one where the door promised cards; none in the rescue room, whose reward is what the folk gives). In every run and not only the first, so the second run is no poorer than the first.

**Played by three heads with the same slow hands**, the Brawler, first runs: the beginner takes the rarer card; *the reader* takes the card that raises the damage the builder shows and lays it as the beginner does; *the planner* takes and lays what shows the most, which is the most the finds could give. Figures are from before the rescue room and the new crypt enemies; the rows were played on commit `7d1ce473`, whose `tools/first_playthrough.py` still has them by name (`reader_few_more`, ...).

| The Brawler | Rooms, mean and median | Against the same head before | Past the Old Broom |
| --- | --- | --- | --- |
| The reader, as it was (32 runs) | 5.3, 5 | | 0 |
| ... the handful and the chests | 6.7, 6 | 1.3 (0.4 to 2.3) | 0 |
| ... the same without +2 | 6.3, 6 | 1.0 (-0.1 to 2.0) | 0 |
| ... Pierce in place of Echo | 6.9, 6 | 1.6 (0.7 to 2.5) | 1 |
| ... seven cards: Frost and On Hit too | 6.5, 6 | 1.2 (0.1 to 2.3) | 0 |

- **Either half alone gained nothing that can be told** (16 runs each: the cards without the chests 0.4, the chests without the cards -1.0, for the beginner): more chests of the same few cards is no find, and good cards that rarely come are none either.
- **Echo rather than Pierce** though the numbers can't tell them apart: Echo does something for all four starters, Pierce nothing for the Brawler's blades. Homing does nothing for the Brawler either; it is in because the owner named it.
- **The most it could give:** the planner with a handful like it cleared 8 to 14 rooms on average over 16 runs, and one run in 32 won the whole run, with six +2 on one Hammer.

| The reader, the other starters (14 runs each) | As it was | The handful and the chests | The same without +2 |
| --- | --- | --- | --- |
| Marksman | 5.2, 5 | 10.4, 8 (3 past the Old Broom) | 5.0, 5 |
| Stormcaller | 3.8, 3 | 4.0, 3 | 4.0, 3 |
| Warden | 9.4, 8 (2 past) | 14.2, 12 (7 past) | 8.8, 9 (1 past) |

- **For the Marksman and the Warden nearly all of it is +2**, for the Brawler little of it is. So the gap between the starters grows.
- **Nothing found helps the Stormcaller:** its totem's katana cuts its own wizard down first. Its first cards are being changed for that reason.

- **The game as it now is**, with the rescue room, the mini bosses' Runedust and the new crypt enemies too: over 16 first runs the reader with the Brawler clears 7.5 rooms (median 6), where the same saves cleared 5.4 (median 5) before all of it. One got past the Old Broom. It brings home 22 Runedust in place of 2.5, finds 4 new kinds of cards in place of 2, and lasts 4.9 minutes in place of 3.3.

## Where the health goes, and what ends a run

| Room (first runs) | Times entered | Health it cost | Ended there |
| --- | --- | --- | --- |
| cards | 38 | 27 % | 13 % |
| coins | 27 | 12 % | 22 % |
| the mini boss | 23 | 51 % | 17 % |
| a staff | 21 | 23 % | 5 % |
| a relic | 14 | 19 % | 21 % |
| a melee room | 11 | 31 % | 36 % |
| the challenge room | 9 | 89 % | 89 % |

- **The room after the mini boss is the worst.** A beginner comes out of the mini boss with 47 % health and the next room is another fight: 10 of the 19 that got there died in it. The rest is one room later. Putting it right behind the mini boss gave only 0.3 rooms more, which could be chance.
- **Who takes the health:** the Bound Three 17 %, the Ember Imps 17 % with their burn, the Rime Crook 12 %, falls 9 %, the Storm Fork 7 %.
- **Is it the bot?** Partly. With the good bot's hands it went 2.7 rooms further (older row), and cards left in the bag cost it nothing, so it is hands more than building. Of the 61 first runs of the four builds that ended in rooms 6 to 9, 19 came into the last room with under half their health and 23 with nine tenths or more. None of those 19 had a fountain or a shop on its last two doors. No share of "a person would have avoided this" is given: I could not count that in a way to be trusted.
- **The ceiling.** A good player at the keys with everything unlocked (the good bot, older row) still clears about 10 rooms. The bots play bosses worse than a person who has learnt them, so this says little about a practised player.

## What a new player sees before the first chamber

1. The title: Play, then "Choose a save", then the start screen.
2. The film: the wizard drops a staff. "Oops." "Home is at the top."
3. The hub, dark, with no words on what to do. Casting at the Runekeeper three times lights the island.
4. The Runekeeper: "There you are. Another one." "This is the Landing. The wizard drops you, you land here." "The Armory is to the west. Pick a build there." "Then everybody stands in the big circle, and off you go." "Climb out if you can. I'd say goodbye, but you'll be back."
5. The Armory, if they go. Else they are a Brawler.
6. The big circle, which starts **the Crypt, the open world run, not the chamber run.**

The chamber run begins only after a spell hits the small gong south-west of the circle. Nobody mentions it but its own sign, and the choice is forgotten each time the game is closed. So a new player doing as they are told never plays what this page is about.

## What I would do

Ordered by how much I expect each to help a first playthrough. What the owner has settled is above and not repeated. **Each is the owner's to decide**, and each can be tried again with the same saves: `tools/first_playthrough.py first 32 --against` the folder of before.

1. **Say what to buy first.** The Scribe's tome is worth 1.2 rooms where the cheapest thing is worth nothing. Let the freed Scribe say so, show the tome's upgrades before the blueprints, or have its first rank cost less than a blueprint. Checked by giving the beginner the hub's advice: runs 5 to 8 should go from today's 6.1 to about 7.
2. **A bigger pile at the first mini boss than today's 8.** It already always drops, so the owner's answer changes nothing by itself here. With 20, about half the runs would bring home a rank of the tome. The row "folk at the mini boss with a bigger pile there" is playing.
3. **The chamber run without the gong:** the circle starts it, or the Runekeeper tells of the gong, and the choice is remembered. The bench can't measure this; it decides whether a new player meets the chamber run at all.
4. **The Stormcaller warns of its own spells:** a line on its stand, or its first room shows its totem hurting its owner. Checked by its share of self-harm (54 %), though the bot learns nothing from a warning: only a changed kit would show.
5. **A rest right behind the mini boss.** Its effect alone can't be told from chance (0.3, from -0.3 to 0.9); in the row with all together it is part of the 2.2. Cheap, but last for that reason.

## What looked wrong on the way

- Four of the Pathfinder's perks (Pocket Key, Lucky Start, Cartographer, Dowsing Rod) do nothing useful in a chamber run, and still cost Runedust.
- The Rune Hollow pays the most Runedust (20, twice for one player) and ends the run of 15 of the 17 beginners who go in over 8 runs.
- Places with nothing to buy: before a folk is freed the hub has the Runekeeper, the blueprint table and the Armory, and after a run with no Runedust nothing there can be paid.
- The hub buys without the wizard standing at the place: the bench asks as the menu does, so it doesn't count the walk.
- Every barrier was lost at each chamber door (Warded Start did nothing): mended in #2043, before these figures.
- An attack whose target was gone asked where nobody stood (save 31, run 1, Marksman): mended in #2045, after them.
- One of the 224 first runs of the main table ended in a stand-off of bot and foe (save 16 with the Warden, `arena_18`). It counts for the rooms, not for the minutes.

## How it was measured

- **The beginner** plays through its seat's input and the HUD's commands only, as every bot. Its brain sees later than the good bot's, dodges about half of what it could and rests after casts; its stick is late, its aim wanders, and now and then it stands still. It puts a found card where the builder finds nothing wrong, takes the door it has seen least, goes to a fountain when hurt and buys a potion, and in the hub buys the cheapest thing until it can pay for nothing. The numbers are in `bench/bots/novice_profile.tres` and `novice.gd`.
- **Dumber than any person:** it learns nothing from one run to the next, sees no pattern in a boss, and reads no card. A person's own learning is progression too, and none of it is in these curves.
- **Better than a person:** it always knows where every foe is, never panics, and never forgets a card.
- **The seeds:** run 3 of save 7 is the same maps in every row, so rows are compared save by save. The ranges come from drawing the saves again at random. A range that holds 0 means: can't tell.
- **The trials** change the loaded content of the bench's own process, never the game. The pile lies at the wizard's feet as the first room is cleared.
- **"Owning" a place** means a new save given all its upgrades at once, which shows the most it could ever do.
- **Two mistakes of mine, both mended, and everything in the main tables played again.** The beginner took shops for fountains and never bought a potion; and in about one of five rests it walked past a full fountain, because its memory was wiped at each door. The good bot has the second mistake still, so its rows are somewhat too low; it gets a change of its own, since tests are pinned to how it plays.
- **The good bot with the Warden and the Stormcaller is left out:** it hugs the mini boss with a build meant to stand off, which tells of the bot and not of the build.

Every run's record is on the branch `shots/claude/first-playthrough` (`data/`), with two pictures of a first run.
