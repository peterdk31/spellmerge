# Chamber runs: room by room, the next room chosen by its reward (a trial beside the world run)

**Status (2026-12-23): being built.** Planned with the owner on 2026-12-18, its open questions answered the same day ("The owner's answers"). On 2026-12-23 the owner asked for it: "The alternative run mode needs to be revised an also looked at (implemented) tonight"; what that changed is in "Revised on 2026-12-23", which wins where the text below differs. Phase CH. A second kind of run, built **beside** the world run (connected biomes and the open world), playtested against it, and then one of the two is kept (decision 2). The trial changes no DESIGN.md line and none of the world run's rules. Every step leaves the world run's game byte for byte as it was: its pinned maps (`tests/gameplay/run/test_world_pinned.gd`, which hashes every member of a map) are unchanged, and the same inputs play the same world run. One thing both kinds share changes: the replay format moves on once, when the run's kind joins a run's rules (CH1c), so recordings made before it no longer play, as at every format change. Reviewed against the code by a fresh-context agent the same day, twice; its findings are written into the design and the steps.

## What the owner asked (2026-12-18)

> "So I actually think we are on to something with the whole spell system now! The new melee carriers makes for fun builds. However the run structure is kinda slow! Can we brainstorm on other ideas for the core gameplay loop?"

After a brainstorm (an RPG with a roguelike twist, a skill tree, level-ups in the fight: none chosen, see "Not in this plan"):

> "A completely different direction could be more linear runs [...], with choices for the next room type (reward)"

## Owner decisions (2026-12-18)

Answered with the question selector the same day:

1. **The party picks a door by a walk-in vote:** the door the most standing wizards stand at opens after a short count, and every player still gets their own pick of the reward. The vote's rules are proposed below ("The vote"). They are a conflict with DESIGN.md's no-waiting rules for the owner to settle ("Conflicts to settle").
2. **Try it side by side:** the chamber run is built as a second kind of run beside the world run, both are playtested, and then one is kept. The other is removed in a PR of its own ("After the trial").

## The owner's answers (2026-12-18)

The plan's open questions, answered with the question selector the same day:

1. **Foes' card drops in a chamber run: off.** Each room's chest is the card source; foes still drop coins.
2. **The floor's leftovers when the vote passes: left behind.** What is not picked up before the count ends stays in the room the party leaves. (Since 2027-01-02 not Runedust and blueprints: they come along, so that a mini boss really always pays; gameplay/rewards/README.md.)
3. **A downed wizard when the count ends: carried along downed,** revivable in the next room; a revive in progress holds the count.
4. **Choosing the kind of run in the hub: a run switch stone** beside the rune circle, deleted after the trial.

## Revised on 2026-12-23

Read again against the game as it is now. The design holds; these are the changes. The owner was away and had asked for best judgement, so each is Claude's proposal, theirs to overturn in the playtest.

1. **The second level is the Graveyard** ([graveyard.md](graveyard.md)), as it is in the world run since 2026-12-22, not the Deep Vaults of the crypt. Its boss is the Last Mourner, its rest room `grave_rest`, its fights the graveyard's own rooms and foes. Its special rooms come through `MapRules.borrows`: the chamber generator picks templates by `MapRules.rooms_from`, as the biome generator does, and `RoomKind.hosted_as` is resolved inside that rule, so a borrowed or an own room serves alike. Light, shade, air and music follow the room the party stands in already.
2. **The length to start with:** a level is ten rows and its boss: the start (or rest) room, six rows of fights with a breather after the second and the fourth, and the rest room before the boss. CH0's numbers change it if a world run's biome holds clearly more or fewer fights than that. It is one number a level.
3. **Doors differ:** two doors of one room never show the same kind while the row's table has another to give, since a choice between two alike is none.
4. **What the first playable leaves out:** puzzle rooms and the lair join as door kinds once the rest works (since 2026-12-24 every level has a mini boss's room of its own instead: "The mini boss halfway"). Joining a run midway (`JoinGate`, CH1e) comes after the first playable too.
5. **The world run stays the default.** The run switch in the hub starts on the world run, and a chamber run is there to be tried.
6. **Settled after a review against the code,** the same day:
   - **A room's doors follow its template:** at most 3, and never more than its sockets less the entrance, so a graveyard fight (3 sockets) has 2 and a crypt arena of 2 sockets has 1.
   - **The row before the boss is one rest room,** every door of the row before leading to it. Rooms that are no fight may repeat a template freely.
   - **A kind's templates:** the chamber generator's lookup first turns a kind into the kind it is hosted as (`RoomKind.hosted_as`), then asks `MapRules.rooms_from` as it is. `rooms_from` itself does not change.
   - **The rule `run`:** 0 is "the run Flow plays by default" (`run_id_to_play`, the world run), n the registry's nth run by id counted from 1. So the default, the tests and the bench keep their run.
   - **Where a wizard votes:** a zone on the floor just inside the door's lip, not the mouth's rectangle, which lies outside the slab.
   - **The cage** (changed on 2027-01-02: the others wait in a room of their own, [rescue-room.md](rescue-room.md)): the Wright's stands in the first level's boss room, every other folk's in the last level's that cages (the gardens', since the castle came after them).
   - **Changes to a run's rules** (unlocks, pacts, `RunDefinition.copied`) reach each level's `MapRules` as they reach a world's.
   - **Elites' staffs** are counted by the row within the level, as a biome's are by its depth.
   - **The hub's switch is merged only once a chamber run can be played** (after CH1d).
7. **The build order** is made for sessions side by side (the steps' texts below still say what each delivers):

| Order | Steps | Needs |
| --- | --- | --- |
| at once, side by side | **CH0** the baseline; **CH1a + CH1b** the map, the generator and the run's data in one PR, both levels from the start; **CH1c** the run's kind as a rule, and the hub's switch | nothing |
| second | **CH1d** the doors, the vote, the move, the bots' vote; **CH2** the reward kinds and themed chests | CH1a + CH1b |
| third | **CH1e** what the move carries; **CH3** the look and the Y map | CH1d |
| last | **CH4** two levels' end (the cage, the unlock, the summary), **CH5** the comparison | all above |
| the owner | **CH6** the playtest and the choice | CH4 |

## What the trial decides

The owner finds the world run slow. The trial asks one question: **does a run of chambers feel faster and better, with the same spell system and content?** A chamber run has a reward at every room's end and no walking between rooms.

What "slow" means was not pinned down. So the bench measures both kinds of run with the same bots, seeds and content (CH0 for the world run, CH5 for chambers), and the owner's playtest decides:

| Measure | What it shows |
| --- | --- |
| Seconds to the first new card or staff | how soon a build starts to change |
| Build changes a minute (a card, staff, relic or sigil taken, a merge) | how often the build changes |
| Share of time in a fight (a sealed room) against walking, shopping and menus | how much of a run is the fighting the spells are for |
| Fights a level, minutes to the first boss, and a whole run | a run's length |
| Downs and runs lost, by depth | whether the difficulty curve still holds |

A chamber level's length is set from CH0's numbers: about as many fights as a world-run party fights in a biome, so the two kinds are compared on the same amount of fighting, not on one being shorter.

### The world run's numbers (CH0, 2026-12-23)

Measured on the game of commit 70c7f720 (`main`), so without what came after it that night (the graveyard's own shop, Spellmerger, fountain and challenge room among it). The run `crypt`, the Vaults and then the Graveyard; seeds 11 to 15, with one bot and with two. The commands are in [tests/bots/README.md](../../tests/bots/README.md), "The measures of a run". Three ways of playing:

- **as they are:** the bots clear every fight they reach, and die as they do. They never reached the first boss.
- **straight, healed:** they make for the boss, healed every half second. The fewest fights a party can do.
- **clearing, healed:** they clear all they can reach, healed the same. The most.

A figure is the median, with the least and the most. Healed runs say how long a run is, not how hard.

| Measure | as they are, 1 bot | as they are, 2 bots | straight, healed, 1 bot | straight, healed, 2 bots | clearing, healed, 1 bot | clearing, healed, 2 bots |
| --- | --- | --- | --- | --- | --- | --- |
| Runs: lost, still going after an hour | 5, 0 | 5, 0 | 5, 0 | 5, 0 | 4, 1 | 3, 1 (one hung, left out) |
| Seconds to the first new card or staff | 30 (25 to 36) | 26 (24 to 31) | 30 (25 to 36) | 26 (24 to 31) | 30 (25 to 36) | 26 (24 to 29) |
| Build changes a minute, a wizard | 2.45 (1.03 to 2.60) | 0.90 (0.66 to 1.58) | 0.89 (0.74 to 1.08) | 0.57 (0.46 to 0.64) | 1.14 (0.82 to 1.79) | 0.63 (0.53 to 0.91) |
| Share of time in a fight, % | 70 (64 to 87) | 61 (49 to 87) | 59 (54 to 75) | 71 (65 to 82) | 60 (53 to 76) | 64 (53 to 79) |
| Fights before the Vaults' boss | not reached | not reached | 7 (5 to 15) | 7 (5 to 15) | 14 (10 to 19), 4 of 5 | 14 (9 to 19) |
| Minutes to the Vaults' boss | not reached | not reached | 9.0 (3.8 to 16.4) | 6.6 (3.5 to 11.4) | 14.5 (9.7 to 21.8), 4 of 5 | 11.4 (6.3 to 18.5) |
| Fights before the Graveyard's boss | not reached | not reached | 10 (7 to 18) | 10 (7 to 18) | 14 (12 to 18), 3 of 5 | 13 (11 to 19) |
| Minutes to the Graveyard's boss, from the run's start | not reached | not reached | 24.9 (19.9 to 55.7) | 19.6 (13.5 to 38.1) | 48.3 (33.0 to 56.5), 3 of 5 | 31.5 (26.5 to 46.0) |
| Downs a run | 1 (1 to 1) | 7 (2 to 20) | 1 (1 to 1) | 8 (4 to 8) | 1 (0 to 1) | 2 (1 to 6) |
| Runs lost, by the depth of the last down | 3: 3, 5: 1, 6: 1 | 3: 2, 4: 2, 10: 1 | 15: 1, 17: 2, 21: 1, 32: 1 | 15: 1, 17: 2, 21: 1, 32: 1 | 5: 1, 15: 1, 17: 1, 21: 1 | 15: 1, 17: 1, 21: 1 |

- **No run was won,** so there is no length of a whole run. All but one of the healed runs that were lost, were lost at the Last Mourner. The minutes to that boss are the nearest there is.
- **The map holds** 12 to 20 fight rooms in the Vaults and 14 to 22 in the Graveyard (median 18 each).
- **29 of 30 runs:** with two bots, clearing and healed, seed 14 hung at 1427.6 s, twice at the same place, and is in no figure.

**The starting length by these numbers: about eleven rows of fights and a boss a level, not six.** A party meets a level's boss after 7 to 14 fights (straight, clearing), so six is fewer than even the straight way; "Revised", point 2 says when to change it. That is Claude's reading, the owner's to settle.

### The chambers' numbers beside it (CH5, 2026-12-24)

Measured on the combined update at 06e8aee83, with CH0's seeds (11 to 15), bots and hour of game time. Three runs: `chambers` as shipped (six rows of fights a level), `chambers_long` (eleven rows; everything else the same, stretched to the length; content/runs/README.md) and the world run `crypt` again, as the game has changed since CH0. In a chamber run the straight way and the clearing way are one: every row is one room. The world run's bots clear all they can reach, so its healed columns stand beside CH0's "clearing, healed"; its straight way was not played again (CH0: 10 fights and 25 or 20 minutes to the Graveyard's boss).

**Healed: how long a run is.** A figure is the median, with the least and the most.

| Measure | World, 1 bot | Six, 1 bot | Eleven, 1 bot | World, 2 bots | Six, 2 bots | Eleven, 2 bots |
| --- | --- | --- | --- | --- | --- | --- |
| Runs: won, lost, still going after an hour | 0, 4, 1 | 0, 5, 0 | 0, 5, 0 | 0, 2, 3 | 1, 3, 0 (one stuck, left out) | 2, 3, 0 |
| Seconds to the first new card or staff | 30 (27 to 42) | 36 (31 to 65) | 36 (33 to 100) | 26 (24 to 28) | 32 (20 to 50) | 27 (24 to 90) |
| Build changes a minute, a wizard | 1.08 (1.03 to 1.40) | 0.95 (0.62 to 1.15) | 1.01 (0.73 to 1.18) | 0.49 (0.36 to 0.89) | 0.81 (0.78 to 0.87) | 1.00 (0.65 to 1.35) |
| Share of time in a fight, % | 61 (48 to 72) | 88 (87 to 90) | 89 (89 to 90) | 62 (60 to 79) | 89 (88 to 92) | 90 (87 to 91) |
| Fights before the Vaults' boss | 13 (11 to 19) | 6 | 11 | 13 (9 to 19) | 6 | 11 |
| Minutes to the Vaults' boss | 13.7 (10.1 to 21.8) | 4.7 (4.3 to 5.1) | 8.3 (8.0 to 8.5) | 10.7 (6.5 to 18.9) | 3.8 (3.8 to 4.1) | 6.8 (6.2 to 7.0) |
| Fights in the Graveyard before its boss | 17 (14 to 20), 4 of 5 | 6 | 11 | 12 (10 to 20), 3 of 5 | 6 | 11 |
| Minutes to the Graveyard's boss, from the run's start | 53.7 (36.9 to 56.1), 4 of 5 | 14.5 (14.5 to 15.7) | 25.4 (23.3 to 25.9) | 23.9 (22.9 to 38.0), 3 of 5 | 13.2 (12.9 to 13.5) | 20.6 (20.0 to 21.3) |
| Minutes, a run won | none | none | none | none | 21.9 (one run) | 29.4 and 29.8 |
| Cards a wizard picked up or was given before the last boss | 50 (43 to 57), 4 of 5 | 9 (8 to 10) | 19 (9 to 21) | 18 (18 to 30), 3 of 5 | 10 (8 to 10) | 16 (8 to 21) |
| Coins a wizard had left at the last boss | 370 (151 to 526), 4 of 5 | 240 (136 to 278) | 413 (300 to 599) | 470 (302 to 494), 3 of 5 | 284 (258 to 337) | 512 (358 to 685) |
| The last boss's health | 2250 | 2250 | 2250 | 4208 | 4208 | 4208 |

**As they are: how hard it is.** Every run was lost, all in the first level.

| Measure | World, 1 bot | Six, 1 bot | Eleven, 1 bot | World, 2 bots | Six, 2 bots | Eleven, 2 bots |
| --- | --- | --- | --- | --- | --- | --- |
| Runs that met the Vaults' boss | 0 of 5 | 0 of 5 | 0 of 5 | 0 of 5 | 2 of 5 | 1 of 5 |
| Share of time in a fight, % | 70 (66 to 83) | 80 (76 to 91) | 86 (83 to 87) | 74 (57 to 83) | 81 (78 to 84) | 83 (81 to 86) |
| Build changes a minute, a wizard | 1.92 (1.07 to 2.49) | 1.68 (0.86 to 2.02) | 1.15 (0.91 to 1.31) | 0.74 (0.70 to 1.99) | 1.52 (1.15 to 1.95) | 1.91 (1.00 to 2.58) |
| Runs lost, by the depth of the last down | 2: 1, 4: 2, 5: 1, 6: 1 | 2: 1, 4: 1, 5: 1, 7: 2 | 2: 1, 3: 1, 4: 2, 6: 1 | 2: 1, 4: 3, 5: 1 | 5: 1, 7: 1, 8: 1, 10: 2 | 2: 1, 6: 1, 8: 1, 13: 1, 15: 1 |

The Vaults' boss is depth 10 with six rows and 15 with eleven, the last boss 21 and 31.

**What it says:**

- **A chamber run is mostly fighting:** about 9 minutes in 10, against 6 in 10 in the world run (healed). The first new card comes within about 6 seconds of the same time in all three, by the median.
- **Six rows are the short run:** the last boss after 13 to 16 minutes, with about 10 cards. **Eleven rows** come nearest to the world run's fights (22 before the last boss; about 25 for a world pair, about 30 for a wizard alone, both clearing): the last boss after 20 to 26 minutes, with 16 to 19 cards, as many as each of a world pair has (a wizard alone in the world run picks up far more, about 50), sooner than a world run that clears its rooms.
- **Every healed chamber run that was lost was lost at the last boss,** at either length. Healing stops as a wizard goes down, so one bot alone loses at its first down: within 4 minutes of meeting the Last Mourner, whichever the run, and often within half a minute.
- **Coins are left over** in all three: fewest with six rows, and with eleven about as many as in the world run. These are the bots' coins: they keep a reserve and buy little, so a person may well leave fewer.

**What it does not say:** how long the last boss takes a person, or whether the extra cards of eleven rows make it easier. A bot never puts a card it is given on its staffs ("The bosses there, measured", CH4), so both lengths were fought with the hub's cards on their staffs (relics, sigils and merges did count), 8.4 to 8.7 minutes where the boss fell. Five runs a column are few.

**The run left out:** `chambers`, seed 12, two healed bots. Both stood in the Old Broom's hall to the hour's end, three of its dust heaps between them and the door. A wizard steered by hand from there reached the door's floor, so it is the bots' route, not a shut way. Of the three world pairs still going after an hour, all had bots that stood stuck, on bridges mostly, as in CH0; their minutes and cards count only as far as they came.

**Proposed length: eleven rows,** the owner's to settle after playing both. Of the two it is the nearer to the world run's amount of fighting, which is what the trial compares, and it gives about twice the cards of six. Six is the choice if a run of about 20 minutes is worth more than the cards. Eleven fills the 16 rows a level may have (`ChamberRules.MOST_ROWS`), so a third shop or rest there would take a fight's row or a higher limit.

### The mini boss halfway (2026-12-24)

> "In the chamber run, there should be a mini boss when halfway through each biome. So I think we are missing some bosses" (the owner, 2026-12-24)

- **Where:** a level's middle row is one room, a mini boss's, so every party meets it (`ChamberRules.mini_boss_row`, beside the breather rows). The rows, each level the same:

| Row | `chambers` | `chambers_long` |
| --- | --- | --- |
| Start (or rest) | 0 | 0 |
| Fights | 1 to 3 | 1 to 5 |
| Breather | 4 | 6 |
| **Mini boss** | **5** | **7** |
| Fights | 6 | 8 to 10 |
| Breather | 7 | 11 |
| Fights | 8, 9 | 12, 13 |
| Rest | 10 | 14 |
| Boss | 11 | 15 |

- **Why there:** as many fights lie before it as after it, three and three or five and five. The breather comes just before it, so a party reads its sign from a calm room, and can heal and spend for it. The next breather comes one fight after it in the short run, so what it cost is soon mended.
- **What it takes the place of:** nothing in the short run, which is one row longer a level and keeps its six fights. In the long run it is one of the eleven, since 16 rows are the most a level may have.
- **Which one:** the level's biome's own, by data: the first biome a mini boss lists is its home, and until a biome has one, another that lists it stands in (content/bosses/README.md, "A mini boss"). The Bound Three stand in the Graveyard until the Spade is there ([mini-bosses.md](mini-bosses.md)).
- **Its room and door:** one of the lair's rooms (`chamber_mini_boss`, `hosted_as` `lair`), behind no rock. Its sign is a skull with horns in Bone's light: the lair's plain skull has the boss's outline.
- **Its chest:** a rare or very rare relic or staff. A fight's chest is less, the boss's is more (fabled too).
- **The world run** keeps its hidden lair as it was, but for the Bound Three's health, which is one number for both.

**Measured (2026-12-24)** as CH5 was: two bots, healed every half second, seeds 11 to 15, on main at ff1c73c7 without and with the mini boss. A figure is the median, with the least and the most.

| Measure | `chambers` before | with the mini boss | `chambers_long` before | with the mini boss |
| --- | --- | --- | --- | --- |
| Runs: won, lost (each at the last boss) | 0, 5 | 1, 4 | 2, 3 | 2, 3 |
| Fights before each boss, the mini boss's among them | 6 | 7 | 11 | 11 |
| Minutes to the Vaults' mini boss | none | 1.7 (1.5 to 1.8) | none | 2.7 (2.7 to 2.9) |
| Seconds it took | none | 30 (26 to 37) | none | 28 (23 to 29) |
| Minutes to the Vaults' boss | 3.7 (3.6 to 4.1) | 4.4 (4.2 to 4.6) | 6.6 (6.5 to 7.4) | 6.9 (6.6 to 7.5) |
| Minutes to the Graveyard's mini boss | none | 10.2 (9.6 to 11.0) | none | 14.6 (13.6 to 15.1) |
| Seconds it took | none | 35 (30 to 41) | none | 43 (34 to 52) |
| Minutes to the last boss | 12.6 (12.3 to 19.5) | 14.0 (13.4 to 15.2) | 20.3 (19.0 to 20.9) | 20.5 (20.0 to 21.2) |
| Minutes, a run won | none | 21.3 (one run) | 28.4 (27.6 and 29.3) | 28.9 (27.9 and 29.8) |
| Downs at the mini bosses | none | 0 | none | 0 |
| Cards a wizard got before the last boss | 9 (8 to 10) | 11 (6 to 12) | 18 (10 to 21) | 14 (10 to 20) |

- **How much longer a run gets:** about a minute and a half in the short run, by the median way to the last boss. The long run stays as long, since its mini boss takes a fight's place.
- **The Bound Three's health** was 640, and 85, 95 and 130 for the three let loose. At that, two bots took about two minutes at the first and more than two and a half at the second. It is 140, and 19, 21 and 28 now, for the 30 to 45 seconds asked for. Tried alone on four seeds a level: 30% of the old health gave 37 to 45 s and 53 to 71 s, 22% gave 29 to 34 s and 34 to 49 s. No other boss is changed. (200, and 27, 30 and 39, since 2026-12-29: mini-bosses.md.)
- **Falls, not healed in its room:** none in four fights in the Vaults; five in four fights in the Graveyard, each fight won.
- **Its scaling is fair at both rows.** Its health follows the depth as a fight's does (for two bots 313 in the Vaults, 474 in the Graveyard, before the three let loose), and the curve still ends at the last boss, so both bosses keep the health they had. The Graveyard's takes longer for bots, who never put a card they find on a staff; a person's build has grown by then.
- **When the Spade is there,** the Bound Three stand only in the Vaults, and may have a little more: 30% of the old health gave 37 to 45 s there.
- **Not said by this:** how one player alone or four fare. Only pairs of bots were measured.

## What the players see

- The rune circle in the hub starts either kind of run. A **run switch** beside it (a small rune stone any wizard hits; the owner's answer 4) shows which kind and changes it. It exists for the trial only.
- A chamber run starts in a small safe start room with two or three **doors**. Each door shows a **symbol** of the room behind it: a fight that gives a card chest, a themed chest (one element, triggers, melee...), coins, a staff or a relic; or a room of its own (a shop, the Spellmerger, a rest room's fountain, a Rune Hollow, a challenge, a mini boss's lair, a puzzle).
- A wizard walks into a door's mouth to vote for it. A lamp lights there for each wizard, in their hat colour, and a count runs. When it ends, the party fades out and arrives together at the next room's entrance. Nobody walks between rooms; there are no bridges.
- A fight seals as any fight does. Once it is cleared, each player gets their own chest of the room's kind (pick 1 of 3, each player's own), and the next doors light.
- Every few rows comes a breather: a shop, the Spellmerger or a rest room. Halfway through each level is a mini boss, behind every door of the breather before it. The row before the boss is one rest room. After the first boss come a rest room and the second level's rows, then its boss, then the portal home.
- The Y map shows the chambers behind the party, the room it is in and the doors ahead. Nothing can be gone back to.

## The design

### The map: data, made once from the seed

- **A `ChamberMap extends BiomeMap`** (gameplay/run). Everything that reads a room reads it as it reads a biome: room life, fills, scaling, elites, rewards, the folk's cage, the tally, snapshots. The world run's maps stay `BiomeMap`s with not one member more, so their hashes and pins hold. `ChamberMap` adds its doors: a row `door_ends` (from room, from socket, to room). It overrides `neighbours`, `joins_of`, `copy`, `same_as` and `problems` so its doors count as joins wherever joins are read (depths, reach).
- **Levels as biomes:** each room's level is its `room_biomes` entry, as a combined world map's rooms carry their biome. So `biome_of`, `world_biomes()`, the world's unlock (`run.gd`, which also needs the run's `world` and its `bosses_unlock`) and the folk's `first_biome` rule (`FolkCages`) read a chamber map's levels as biomes.
- **Rows of chambers:** row 0 is the start room and the last row of a level is its boss. Each row holds 2 or 3 rooms, each room's doors lead to 2 or 3 rooms of the next row, and every room reaches the boss. Run generation had rows before connected biomes (`RunMap`, removed in CB8), and `KindRule`'s `first_row` and `last_row` still read as rows. **Rows count within a level**: a level's kind table, its `-1` boss line and its `breather_rows` read the level's own rows (row 0 its first room). A level's boss room has doors on to the next level's first row (a rest room); only the last level's boss has none.
- **Where the rooms stand** is the first thing CH1a measures. Rooms must stand at least `PieceLaying.LAY_DISTANCE` plus its `EARLY` apart (about 2100 px then; 1600 side by side and 1040 one above the other since 2026-12-25), so only the party's room and the one it moves to are laid. But a world area that large grows everything sized to it (the room grid, the floor marks' and the mist's masks). There are two ways:
  - (a) rooms at that spacing, the cost measured;
  - (b) rooms sharing a few places, a chamber map's rooms laid by being the party's or the next rather than by distance.

  The spike picks by the numbers. **Picked (CH1a, 2026-12-23): (a)**, rooms 2144 px apart: a run starts as fast as the world run's (about 3 s) with no rule of its own for what is laid, for about 130 MB more memory than the two-biome world; the numbers and the way to (b), should memory matter, are in gameplay/run/README.md, "The chamber map". **Since CH4:** the rule is there (the doors hold every other room) and the rooms stand 672 px apart.
- **A room's template** hosts its kind and has a socket for its entrance and one for each door (a free socket stays lip). The generator picks among the templates with enough sockets; a template stands once a level before any repeat (open-world decision 11's rule, as the biome generator keeps it). The crypt's templates have enough: the special rooms' four sockets each (the start room, which also hosts `rest`, among them), the boss's hall three, the fight arenas two to four (an arena of two stands only for a room of one door).
- **Who makes it:** `ChamberGenerator.generate(definition, content, shapes, sim, players)` (gameplay/run, beside `BiomeGenerator`), a pure function. Its rolls are under its own purposes (`chamber_rows`, `chamber_doors`, `chamber_rooms`, `chamber_fill`, keyed by level, row and room), and it has `rule_problems` of its own.
- **The run's data:** `RunDefinition.chambers: Array[ChamberRules]` (`core/base/`), one a level. Each `ChamberRules` names its level's `MapRules` (the biome, room budget, spawning, the kind table, elites) and adds the rows a level and the doors a room (2 to 3). A run with `chambers` set is a chamber run. These change with it:
  - **Run:** `run_begun` asks the chamber generator, and `_fill_rooms` reads each room's level's `MapRules` from the definition rather than from a `WorldMap` (today it takes the world map, its `spawning`, `room_budget` and `BiomeGenerator.loot_scales`). Every room of a chamber run has loot scale 0, so foes drop no cards (the owner's answer 1).
  - **The registry (`core/`):** `RunDefinition.biome_problems` gains a chamber branch (today a run with no `biomes` is "no biomes", and Flow refuses to start it), and `run_shapes` reads each level's biome.
  - **The kind table by rows:** `ChamberRules.problems` rejects the lines that mean nothing in rows (`off_way`, `dead_end`, `on_top`, `replaces`, `before_end`). A breather row names its kinds in `ChamberRules` (`breather_rows`: a row and its kinds; the row before the boss one `rest` room).
  - **Depth** is the room's row counted from the run's start across every level. Scaling reads it against the room's level's `MapRules` (`scale_depth`, past which the curve stops growing; `elite_depth`), so `chambers.tres` sets each level's `scale_depth` to the run's last row and its `elite_depth` as a run-wide row. The second level gets no world `boss_step` on top, since its rows are already deeper. Run's chamber branch leaves the map's `world_steps` empty, although the run names a `world` for the unlock: with them set, Flow's world scaling would put the boss step (×1.25 in the crypt) on top of the rows.
- **Restoring** a `ChamberMap` needs no snapshot code: a snapshot keeps each object's script and makes an object of that script where the one there differs (`Snapshot`, "Restoring", step 2), and Run's and Flow's `map` members, typed `BiomeMap`, hold the subclass. CH1a's snapshot test holds it.
- **The run** `content/runs/chambers.tres`: the Vaults, the Graveyard, then (since 2026-12-24) the Lost Shore, (since 2026-12-25) the Castle Gardens and (since 2026-12-27) the wizard's castle ([wizards-castle.md](wizards-castle.md), "In the chamber runs"), the same five places as the world run. Which levels a run has, and their order, is the run's `chambers` list and nothing else; the scaling's end (`scale_depth`) is the run's last row.

### Rewards: each reward a room kind

- **A door's reward is the next room's kind.** A fight that gives a card chest is the kind `chamber_cards`; one that gives a staff is `chamber_staff`; then `chamber_coins`, `chamber_relic` and one themed kind a theme (`chamber_fire`, `chamber_triggers`, `chamber_melee`...). Each is a `RoomKind` file that fills with enemies like `fight`, with its own `rewards` table and `icon`. It stands in the fight's templates by a new field (`RoomKind.hosted_as`, `fight`), resolved only by the chamber generator's own lookup (a `RunContent` function it alone calls). `RoomBase.hosts()` and its callers (the biome generator, `RunContent`'s lookups) stay as they are, so no template's `kinds` changes and the world run's lookups are untouched. The existing path does the rest: a cleared room's kind tells `room_rewards_due` (Flow), each player's chest is rolled from that table (no-waiting rule 3), and the door shows the kind's icon. Each kind's weight by row is its `KindRule` in the level's kind table. There is no door table, no new map row and no new event field.
- **Rooms of their own** (shop, Spellmerger, the rest room's fountain, challenge, lair, Rune Hollow, puzzle) keep their kinds and are their own reward, as in the world run.
- **Themed chests are new Rewards work:** the run loop's typed rewards (`RewardType`) were removed (`bcb3b5778`). A themed table's card lines are narrowed as a shop's altars narrow theirs (`ShelfAltar`'s `card_kinds`, an element). That is a field on `RewardEntry` or `RewardTable`, in CH2.
- **This reverses run loop RL3b for chamber runs only.** In the world run an ordinary fight's clear gives nothing, and foes' drops are the reward. In a chamber run every fight's clear gives its kind's chest. The world run keeps RL3b as it is: its `fight` kind names no table.
- **Foes' drops:** coins keep dropping as they do. Foes' cards (about one a player a fight, leaning toward the party's builds) are off in a chamber run (the owner's answer 1), since every room's chest is the card source. That is a loot scale of 0 in `run_room_filled`, no code.
- Selling, rerolls, the Spellmerger, the shop's altars and their prices stay as in the world run.

### Doors

- A door is a prop at its socket's mouth. It is shut while the room's fight is on and lit once the room is cleared, or as the room is entered if it has no fight. Over a lit door stands the next room's icon. The row map's `room_exit` prop of RG4 had a dark and a lit look (`fc3d0f595`); its 32 px art is redrawn at 64 px (@2x, docs/STYLE.md).
- **Doors are Flow's:** a helper `ChamberDoors` (gameplay/flow), as `GatherDoors` is: pure rules on Flow's state (who stands at which door, the count), with Flow moving the bodies and sending the room events. It reads only a `ChamberMap`'s doors; on any other map it does nothing, so a world run never steps it.
- **A boss's portal home** opens only in a room with no doors onward. Today a run whose map has no world joins opens the portal home at every boss room's clear (Flow's `_clear_biome_room`, "a run of one biome"). On a chamber map, the first level's boss lights its doors instead.

### The vote (proposed; decision 1)

- **At a door** is where a wizard's own body stands (as a gather door counts): in a lit door's mouth zone. A seat driving another body counts where its own body is. Only **standing** wizards vote; a downed one does not.
- **The count starts** once at least half of the standing wizards (rounded up) are at lit doors: one of one or two, two of three or four. With two players, one alone starts the count and takes the other along when it ends; that is decision 1's plurality at its sharpest ("Conflicts to settle"). It runs `VOTE_SECONDS`, a number of the room's kind (proposed 8 s after a fight, 20 s in a shop, the Spellmerger or a rest room, where players are busy). When every standing wizard is at a door, it drops to `SETTLE_SECONDS` (proposed 1 s), so one player alone, or a party that agrees, goes at once. Moving between doors does not restart it. Below the quorum it stops, and starts again from the full count.
- **A revive holds it:** while a standing wizard is reviving a downed one (the hold, gameplay/coop), the count does not end. A downed wizard nobody is reviving goes along downed, and can be revived in the next room (the owner's answer 3).
- **When it ends**, the door with the most wizards wins. A tie goes to whichever tied door was stood at first (the earliest tick a wizard stepped into it and stayed), never a roll.
- **Who goes:** every wizard of the party, standing or downed, wherever it is in the room. They go through `MoveFade` (the short fade every far move has) to the next room's **entrance socket**, on clear ground beside it, not its player spawns (`MapTeleport.spot_in` falls back to enemy spawns), and materialize there (`MapTeleport.arrive`). A seat driving another body goes back to its own first; how possession ends on a move is CH1e's, checked against Possess's rules.
- **What stays behind** is ended as the party leaves: bodies a wizard made (a totem's, a stand-in) and shots. Otherwise `PieceLaying` would keep the old room laid round them.
- **Menus are never closed by it:** a wizard in the builder or at an altar moves with the party, its menu still open. An offer lying in the room (a chest not yet taken) does not stay there: it turns into a waiting offer, the unspent icon (no-waiting rule 4). Today a present seat's offer lies in its room until the biome is left, so this is Rewards work in CH1e.
- **What lies on the floor** (coins, cards, keys, a staff an elite dropped; Runedust and blueprints come along since 2027-01-02) as the vote passes is left behind (the owner's answer 2): what is not picked up before the count ends stays in the room the party leaves, never seen again. The count's ring and lamps make the end of the count plain.
- **No command, no menu:** the vote is walking, so `InputFrame` does not change. Its state (the count, the first-stood ticks, which door won) is Flow's, hashed and snapshotted; the view (lamps, the count's ring, the symbols) is told by an event, never read back.

### The run's kind in replays and online

`Flow.run_id_to_play` is Flow's own member today, set only by tests and the pinned bench. A replay's header names no run, so a chamber run's recording would replay as the crypt, and a guest would make the crypt. The run's kind is a setting that changes the game, so it becomes a run's rule (core/sim/README.md, "A run's start"): a `SessionRules` field `run`, the run definition's place among the registry's runs sorted by id, as `RunMeta` names ids by their place. The machine's rules (`SessionRules.machine()`) never take it: the run switch is a prop of the hub's simulation, so its state is Flow's, and Flow says the next run's kind to the frames service as a recording begins, as it says the party's loadout (`Frames.set_party_source`). The replay header and the online start carry it with the other rules (`SessionRules.BYTES` grows by 4), and Flow takes the run's id from it at the run's start. That moves the replay format on (`Replay`'s version), in CH1c. It stays whichever kind of run is kept.

### Joining

*Replaced by the owner on 2026-12-30: a joiner picks a wizard and comes in right away, in a fight too (run-saves.md, "Joining a run that is going"). As it was planned:* `JoinGate` today closes once the first room past the start is entered, so nobody joins a world run later. In a chamber run, a seat may join while the party stands in a cleared room. It arrives with the next move and plays the rooms as they were filled for the party that started (a room's fill is made once, at the run's start, and never scaled again), as a later joiner in the world run plays the map as made.

### Levels, bosses and the run's end

- A level is its rows, its boss last. The boss's room has no bridge mouths, so it opens with no gather door, as a room entered from the void does today, and its intro plays as it does (no-waiting rule 7).
- After the first level's boss its doors light: on to the second level's first row, a rest room (the world run's `rest` kind, a fountain). Its doors lead on into the second level. After the last boss, the portal home ends the run, won (since 2026-12-27 the run's own ending, in the wizard's room). Everyone down: lost, back to the hub, as now.
- **The folk's cage** (until 2027-01-02; now [rescue-room.md](rescue-room.md)) stands in a boss room, which every party passes: one folk a run, as the world run cages one. Only the Wright's `cage_kinds` name the boss room (its `first_biome`: the first level's boss); the other folk name treasure, secret and challenge rooms, which a chamber run may skip or not have. So `ChamberRules` names the kinds a chamber run cages in (`cage_kinds`: the boss), which Run hands `FolkCages` in place of each folk's own, and a folk that is not `first_biome` stands in the last level's boss room (since 2026-12-27 the last level's that cages: the gardens', as the castle's boss begins the ending).
- **The world's unlock** (`world_lower_vaults`; gone since 2026-12-24, every place being in every run) works as in the world run once the levels are biomes and `chambers.tres` names the world's `bosses_unlock` ("The map", above): every level's boss down unlocks it.

## Fit with the design

- **Deep spell building** gets more of the run: a reward every room, and themed chests to steer a build by.
- **An island across a gap** (docs/milestones/across-the-void.md): a chest left there unopened waits as any only if the island was bridged; one never reached is lost.
- **Nobody waits:** menus stay per player and are never closed by a move. The quorum and the count cap how long anyone waits for another (8 s, 20 s in a breather), and one player alone goes at once. But the vote changes what rule 5 means ("Conflicts to settle").
- **One game, the same everywhere:** the map is made once from the seed and kept as state, the vote and the move are state on the tick, the run's id is in the replay header, and doors' looks are view only.
- **Short loops:** no walking between rooms; 3 seconds from death to a new run, unchanged.
- **Readable chaos:** one room at a time keeps the party in one view; the Voronoi split stays for a big room.
- **Small and excellent:** the trial adds a map subclass, a generator, one Flow helper, a door prop, room kinds and data. It changes no area's contract for the world run.

## Conflicts to settle

DESIGN.md is not edited by the trial, since the trial may be deleted. If the owner keeps chamber runs, these lines change in the PR that keeps them:

1. **No-waiting rules 1 and 5.** Today every shared choice by walking is unanimous: a gather door opens when *every* standing wizard is at it, and the row map's exits (RG4) took the party on only when every standing wizard stood in one. A walk-in vote is a plurality with a count. The wizards at the winning door take along those who stood elsewhere or nowhere, so a choice of some is made for the others (rule 1: "No player controls another player's choices"). Proposed wording for rule 5, if kept: "Shared decisions are made by walking: unanimous at a gather door (a boss's gate, a challenge), and at a chamber run's doors by a walk-in vote, the most wizards at a door after a short count."
2. **Run loop RL3b** (an ordinary fight's clear gives nothing): kept for the world run, reversed for chamber runs ("Rewards"). If chamber runs are kept, RL3b and the foes' card drops are decided again with it.
3. **"Meaningful choices"** names foes' drops leaning toward the party's builds. With foes' cards off in a chamber run, the themed chests do that work. The line changes only if chambers are kept and drops stay off.

## What changes for existing features

These rows describe a chamber run. The world run keeps every row as it is.

| Feature | In the world run (kept) | In a chamber run | Step |
| --- | --- | --- | --- |
| The map (`BiomeMap`) | rooms, bridges, runes | **`ChamberMap`**, a subclass: rooms joined by doors; levels as `room_biomes` | CH1a |
| Run's map making (`WorldGenerator`, `BiomeGenerator`) | made from `biomes` and `world` | **new** `ChamberGenerator` when `RunDefinition.chambers` is set | CH1b |
| Run's room fill (`_fill_rooms`) | reads the `WorldMap` | **changed**: reads each room's level's `MapRules` from the definition | CH1b |
| The registry's run checks (`biome_problems`, `validate_runs`, `run_shapes`) | biomes only | **changed**: a chamber branch | CH1b |
| The kind table (`KindRule`) | by depth (bridges) | **kept**, read by row; lines meaningless in rows rejected | CH1b |
| Room templates and their `kinds` | each lists the kinds it hosts | **kept**: a `chamber_*` kind stands in the fight's templates (`RoomKind.hosted_as`, new) | CH1b |
| Bridges, walkways, seams, room gaps | joins of rooms | **none** | CH1a |
| Piece laying near the players (OW10) | lays the rooms round bodies | **kept** or laid by the party's room (the spike's choice); what a wizard leaves behind is ended | CH1a, CH1d |
| Gather doors, the boss's gate, `BossJoins` | gather to open, the boss invites | **none**: the party arrives together; the boss intro as now | CH1d |
| The portal home at a boss (`_clear_biome_room`) | every boss of a one-biome run | **changed**: only in a room with no doors onward | CH1d |
| The far move's fade (`MoveFade`) | teleports, gather doors, portals | **kept**, for the vote's move | CH1d |
| The map's teleport (`MapTeleport`) | to a cleared room | **off**: nothing to go back to | CH1d |
| Joining (`JoinGate`) | closed once the first room is entered | **changed**: a seat may join in a cleared room, arriving with the next move (*since 2026-12-30 right away, anywhere: run-saves.md*) | CH1e |
| A run's rules (`SessionRules`), the replay header, the online start | no run kind | **changed**: the field `run`; the replay format moves on (shared with the world run) | CH1c |
| A present seat's offer left in a room | lies until the biome is left | **changed**: turns into a waiting offer as the party moves | CH1e |
| The held Y map | rooms, kinds, seen rooms | **changed**: the chambers behind, the room, the doors ahead | CH3 |
| The Voronoi camera | splits across rooms | **kept**: splits only within a big room | — |
| One-way seals, room life, waking and sleeping | every fight | **kept** | — |
| A fight's clear | gives nothing (RL3b); foes' drops | **changed**: each player's chest of the room's kind (`chamber_*` kinds) | CH2 |
| Foes' coin drops | the main income | **kept** | — |
| Foes' card drops | about one a player a fight | **off**: loot scale 0 (the owner's answer 1) | CH1b |
| Reward tables | chest rooms, shelf | **new** tables for the `chamber_*` kinds; themed card lines narrowed as an altar's | CH2 |
| Chests, rerolls, the unspent icon | chest rooms | **kept**, every fight room's | CH2 |
| Floor items when the party leaves (Items, Rewards) | stay in their room | **kept**: left behind (the owner's answer 2), but for Runedust and blueprints, which come along | — |
| Shop, Spellmerger, the rest room's fountain | off the way; a rest room between biomes | **kept** as door kinds and breather rows | CH2 |
| Challenge room, the lair, the Rune Hollow, puzzle rooms | special rooms | **kept** as door kinds | CH2 |
| Treasure rooms and keys | behind a key door | **none** (no key doors) | — |
| Gates, secret rooms, secret runes, pocket worlds, rift shards | off the way, come back later | **none** in the trial ("Not in this plan") | — |
| The world of biomes, world joins, `WorldScaling` | levels walked between, a step a join and a boss | **changed**: levels one after another; scaling by row only | CH4 |
| The folk's cage (`FolkCages`, `cage_kinds`) | a room of its kinds | **changed**: the boss rooms | CH4 |
| The world's unlock | every biome's boss down | **kept** (levels are biomes) | CH4 |
| The run's tally and summary | by seat | **kept**; the summary names the run's kind | CH4 |
| Starting a run (`run_requested`, the rune circle, the Armory build) | the world run | **kept**; a run switch beside the circle sets the next run's `run` rule | CH1c |
| Bots (`bench/bots/`) | route through a biome, open chests, buy, merge | **changed**: vote (walk to a door) | CH1d |

## Left to tune in the playtest

- **The numbers:** the count (8 s, 20 s in a breather, 1 s once everyone is at a door), the quorum (half, rounded up), rows a level (from CH0's fights a biome): tuned in the playtest.

## Steps

Each is one PR with its tests, merged before the next.

0. **CH0 the baseline.** The bench plays the world run with the bots on fixed seeds and writes this plan's measures here ("What the trial decides"), before anything changes.
1. **CH1a the spike and the map.** A hand-made `ChamberMap` of three crypt rooms joined only by doors, laid and played, the party moved by a test's hand. It measures where rooms stand ("Where the rooms stand": the world's area, (a) or (b)). `ChamberMap` with `door_ends` and its overrides. Tests: the world run's pinned maps unchanged, a chamber map hashed, copied and snapshotted, its doors as joins, only the party's room and the next laid.
2. **CH1b the generator and the run's data.** `ChamberRules`, `RunDefinition.chambers`, `ChamberGenerator` (fight rooms, breathers and the boss, one to three doors, both levels), Run's choice and its `_fill_rooms` by level, the registry's chamber branch, `content/runs/chambers.tres`, `RoomKind.hosted_as` and the first kind, `chamber_cards` (every fight room one, its chest the card table). Tests: the generator over many seeds (rows reach the boss, templates fit their doors, no repeat before every template stood, the rejected kind lines), the registry's validator quiet on the crypt and on chambers.
3. **CH1c the run's kind as a run's rule.** The `SessionRules` field `run`, Flow taking the run's id from it, the header's bytes and the replay format, the online start, and the run switch in the hub. Kept whichever kind of run is kept. Tests: a recording of each kind replays as its kind, a guest makes the host's kind (`tools/online_pair.sh`), the world run's game unchanged.
   **Done** (2026-12-23). `run` is the run's place among the registry's runs sorted by id, from 1; 0 says none, so a header made by hand never means a kind. No change in `net/`: a guest already plays the host's header. A header's kind is its first run's only; a run from the hub's circle takes Flow's, chosen by hits in that recording. The switch stands south-west of the circle and offers the runs with a `display_name`. Only a hit with damage turns it, once however long a spell goes on hitting (the Runekeeper's rings pass over it). `test_run_switch.gd` plays the whole way: the stone, the circle, a chamber run's first door, and its replay. After the trial go `gameplay/flow/run_switch.gd`, `content/props/run_switch/`, `hud/panels/run_switch_sign.gd`, the event `run_switch_changed`, their tests and screenshot script, and the drawing in `tools/prop_art.py`; `RunKinds` and the rule stay.
4. **CH1d doors, the vote and the move.** Flow's `ChamberDoors` (the quorum, the count, a tie, the revive hold, the move to the entrance socket, what stays behind ended), the door prop (dark, lit, a plain symbol), the portal home only past the last level, the map's teleport off, and the bots' vote. Tests: the vote's rules one by one, determinism and a snapshot mid-count and mid-move, a replay of a chamber run, a bot party from the start room to the boss.
5. **CH1e what the move carries.** A present seat's offers turning waiting as the party moves (Rewards), `JoinGate` letting a seat in at each cleared room, how possession ends on a move (checked against Possess's rules). Tests: an offer left in a room waits, a seat joining mid-run arrives with the next move, a possessed foe left behind.
   **Done (2026-12-23).** Settled while building, each for the owner to overturn:
   - A seat that joins past the start room, whatever the party is doing (a fight, the count, the dark, a boss), waits and arrives with the next move; its panel says so. In the last boss's room, with no move to come, it waits for the run's end. With nobody left playing it comes in at once, where the party was.
   - A player who left comes back the same way, with what it left with.
   - A shop's or the Spellmerger's menu closes as its altar is left behind; the builder, the inventory and an open offer stay open.
   - A foe let go stays alive in the room left. Like any live foe it kept that room awake and laid; since CH4 it rests with its room.
6. **CH2 rewards and room kinds.** The `chamber_*` kinds and their tables, themed card lines (the narrowing field), and the shop, Spellmerger, rest room, challenge and Rune Hollow as door kinds and breather rows (the lair and puzzles later, "Revised", point 4). Tests: each kind's chest per player, a themed chest's cards all of its theme, every breather row where its rule puts it.
7. **CH3 the look and the map.** The symbols over doors, the vote's lamps in hat colours, the count's ring (Smooth: every change over frames), doors lighting as a room clears, the door sound, the Y map's chambers. Screenshots of a room with three lit doors, a vote with two lamps, the Y map. **Done (2026-12-23):** each lit door has a sign on every view, with the symbol, the lamps and the count, kept whole in the picture and clear of the HUD wherever its door is; the Y map shows the way as a line of symbols and the room with what waits behind each door ([gameplay/feel/README.md](../../gameplay/feel/README.md)). **The icons (2026-12-29):** the owner could not tell from the 7 × 7 symbols where a door leads, so the signs and this run's map show a drawn picture of the thing itself (`RoomKind.icon`), with no words, and two crossed staffs where a fight comes first.
8. **CH4 two levels and the end.** The second level after the first boss and its rest room, scaling by row across both, the folk's cages in the boss rooms ("Revised", point 6), the unlock, the summary naming the run's kind. Tests: a whole two-level run by bots; the cage and the unlock with a test meta that is not fully unlocked (bots' metas unlock everything, which cages no folk).
   **Done (2026-12-23).** Settled while building, each for the owner to overturn:
   - Only the party's room is laid, by a rule of the doors and no longer by distance, so the rooms stand 672 px apart instead of 2144 and the run takes about 73 MB less ([gameplay/run/README.md](../../gameplay/run/README.md)).
   - A foe let go rests with the room left, as every sleeping room's foes do, instead of crumbling.
   - Which kinds of room a cage stands in is each level's own (`ChamberRules.cage_kinds`, the boss's).
   - The large map says "No teleport in the chambers".
   - The summary names the run beside its time ("The Chambers · Time 12:34"), for both kinds of run.
   **The bosses there, measured (2026-12-24;** two bots healed all the way, seeds 11 and 23, `tests/bots/playtest.gd`): the Last Mourner is exactly as strong as in the world run, and a chamber wizard comes to it with about half the cards.

   | | Chambers | World run |
   | --- | --- | --- |
   | The Old Broom's health for two (row 10; the first world boss) | 2148 | 2020 |
   | The Last Mourner's health for two (row 21; the second world boss) | 4207 | 4207 |
   | Two bots' damage a second, Old Broom | 10.4, 11.7 | 9.3, 10.9 |
   | Two bots' damage a second, Last Mourner | 7.1 (seed 23; seed 11 fell within 42 s) | 6.6 (seed 11; on seed 23 the pair wandered off and the run was stopped) |
   | Cards a wizard was given by the Last Mourner | 9 to 12 | 19 to 23 |
   | Levels on its cards, relics by then | 0 to 1 and 0 to 1 (seed 11), 6 and 2 to 4 (seed 23) | 0 and 0 to 1 |

   A bot never puts a card it is given on its staffs, so it fights the last boss with the cards it left the hub with (relics and merges do count): the one win of the healed pairs (seed 37, the day before) took 7.5 minutes, 4207 health at about 9 a second, and the pairs above did less, in either run. To fell it in 3 minutes two players need 23 a second. So the bots' time says nothing of what the cards are worth, and one fight of each kind is few: fewer cards is measured, a weaker build is not. (The damage above is all the boss took from any body; the playtest now counts the wizards' side only: 10.7 where the table has 11.7.)
9. **CH5 the comparison.** The bench plays chamber runs on CH0's seeds and bots and writes the measures beside CH0's. **Built (2026-12-24):** "The chambers' numbers beside it", for six rows of fights a level and for eleven (`chambers_long`, a trial run).
10. **CH6 the owner's playtest and the choice.** The owner plays both and keeps one. The removal of the other is planned and done in its own PR ("After the trial").

## After the trial

- **If the world run is kept,** the removal deletes `RunDefinition.chambers`, `ChamberRules`, `ChamberMap`, `ChamberGenerator`, `RoomKind.hosted_as`, Run's and the registry's chamber branches, Flow's `ChamberDoors` and its portal-home and join rules, the door prop, the run switch, the `chamber_*` kinds and tables, `content/runs/chambers.tres`, `chambers_long.tres`, the bots' voting and their tests. What stays, because it is useful to both: the run's kind as a run's rule, offers turning waiting, themed card lines.
- **If chamber runs are kept,** a plan of its own decides what of the world run goes (bridges, gates, pocket worlds, world joins, the map's teleport, the Voronoi split across rooms) and what stays, with the DESIGN.md lines above.

## Not in this plan

- **A skill tree** (raised by the owner on 2026-12-18), **level-ups in the fight** and **persistent progress between runs**: discussed in the brainstorm, not chosen. Each is a plan of its own, for either kind of run.
- **Side doors only a build opens** (a gate's element, a hole a teleport crosses), secret rooms and pocket worlds in a chamber run: after the trial, if chambers are kept.
- **A third level and new biomes:** M6.
