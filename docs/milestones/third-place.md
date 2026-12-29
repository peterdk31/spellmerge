# The way home: the beach and jungle, the castle gardens, the castle

**Status: the places, their order and the choices below are decided by the owner, 2026-12-23. The rest (foes, card lists, numbers, the gardens' and the castle's sketches, the story's wording) is a first draft. How the castle is kept last ("The castle is last in every layout") is a proposal.**

> "We need a beach/jungle for one biome. And then the castle gardens. And the the castle where the wizard who dropped us lives." (the owner, 2026-12-23)

| Level | Place | Boss |
| --- | --- | --- |
| 1 | The Vaults (built) | the Old Broom |
| 2 | The Graveyard (built) | the Last Mourner |
| **3** | **The beach and jungle.** Takes the place of "The Lower Vaults", a stand-in. Planned in full here | *the Castaway* |
| **4** | **The castle gardens.** A sketch | *the Shears* |
| **5** | **The wizard's castle.** The run ends here. A sketch | the Favourite (docs/STORY.md) |

This is the usual order, not a promise: some worlds branch (answer 8). The Vaults come first in all of them, and the run ends in the castle.

Every foe and boss below is a living staff, as the Old Broom is: a broom, an oar or a parasol is only what the wizard used it for.

The pictures are on the branch `shots/claude/third-place-proposal` (not for merging). Names, numbers and card lists are first drafts. What is left of this plan's first version is at the end.

## The owner's answers (2026-12-23)

Answered with the question selector.

| # | Question | Answer |
| --- | --- | --- |
| 1 | Beach and jungle: one place or two? | **One place.** You land on the beach and walk inland until it is all jungle |
| 2 | A tide that washes over the beach? | **Yes, tried in a test room first.** It brings no new water: a wave passes, and leaves the floor soaked as a water spell does |
| 3 | Its boss? | **The Castaway,** as a first sketch |
| 4 | How does a player get from two places to five? | **All five at once.** Every run can reach the castle from the start, and nothing is left to unlock |
| 5 | How many rooms in each place? | **Decided after the playtest** of the two kinds of run ([chamber-runs.md](chamber-runs.md)), for both kinds. "I think we need to look at other games in the genre, and decide how many rooms there is in each biome" ("How many rooms", below) |
| 6 | Is the way home out through the foot of the cliff, and up to the castle's front door? | **Yes** |
| 7 | Does the last gate move to the castle? | **Yes.** This changes the end of the run that came with open-world decision 14 (its part C, "The run's end") |
| 8 | Keep only the world layouts that hold the order (`long`, `loop`)? | **No. "Keep all layouts"** |

## The beach and jungle

*Working name: the Lost Shore.* Pictures 06 to 08.

### Its own idea: the ground changes

- **In the crypt you use the room's shape. In the graveyard you use up your cover. Here the cover grows back, and the floor will not keep still.**
- **The tide** (beach rooms). Every 20 s or so a line of foam runs up the sand and shows how far the wave will come. Two seconds later the wave follows. It pushes everyone it meets a few steps inland, foes too, washes shots off the sand and puts out fire. Then it is gone, and the sand is soaked for a while.
- **The soaked sand is the game's own.** The sea draws back from it after some 7 s (`RoomTide.stands`), so the beach is mostly sand. It is the floor a water spell leaves: lightning runs through it, frost makes ice of it and fire dries it.
- **Thickets** (jungle rooms). A wall of green that blocks feet and shots. Fire burns it down, and the fire spreads along it. Hits wear it down slowly. After some 20 s it sends up shoots, which block nothing, and then it closes again. **Water makes it grow at once.**
- **A thicket never closes on anyone:** it stays shoots while a body stands in it. And no spot is ever closed in: every ring and wall of thicket keeps a gap, so nobody is locked in and a downed friend can always be reached.
- **The sea is an edge,** like the void round the other places. Nobody swims, and it is no pool to walk round.

### What it looks like

Daylight at last, after two dark places: the reward for getting out of the ground. It darkens again as you walk in.

- **Beach** (the first rooms): pale sand, dark and gleaming where it is wet, under a noon sun. Palms, driftwood, shells, a sandcastle, a towel somebody left.
- **Jungle** (the deep rooms): moss, roots and trodden paths in green shade, with shafts of sun. Great trunks with creepers, big leaves, ferns, thickets.
- **In between,** rooms have both: sand at the bottom, trees at the top.

**Bright sand** (the owner, 2026-12-24: "Bright, sunny sand"). The sand is pale and warm under a noon sun, darker and gleaming where the wave went back. Light added to pale sand is not seen, so a warning lane there is filled in its colour between dashed dark edges, and the numbers are lightened. The game works out where by itself, from each room's shape and its grounds' colours (`gameplay/feel/ground/ground_glare.gd`): nothing changes on dark ground, and a room of sand and moss is bright on its sand alone. The shots had a look of their own there too (solid, with a dark rim), until the owner, 2026-12-29: "Remove the custom shots on bright backgrounds". A shot looks the same on every ground, and every small shot has a thin dark edge round its core instead (the owner, 2026-12-29: "Thin dark edge everywhere"; core/README.md, "The shot shaders"). Checked by `tests/screenshots/shot_ground_contrast.gd` (every element's bolt, beam and slam, measured) and `shot_sand.gd` (a full fight, the boss).

**White noon, green cave** (the owner, 2026-12-25: they found the place as bland as the gardens, "The beach aswell", and of three directions filmed in the game picked this one). A beach so bright that the shade is a relief, and a jungle so dark that one hole in it is the sun. It keeps the bright, sunny sand of the day before.

- **One landmark a room,** a big simple shape on the floor that no other room has: one great washed-up staff in the wrack, half sunk (a crook on the long shore, a ring on the slope), a wide pool (the spit; the trial room has it too), a boat's keel (the breakwater), a fish's bones (the snags), a raked spiral (the rest), and tally marks round the Castaway's towel. Under the trees it is one shape of sun: a round on a great stump cut level with the ground (the ring), a star (the crossroads), a slash where a giant fell (the trunks), one of the two paths. The giant shadows of a staff, a hat and a leaf that were tried on the sand first are gone (the owner, 2026-12-25: "Remove them").
- **The sea is worked out, not painted:** the surf, the damp sand and the wave's colours come from each room's own shape (`RoomSea`; gameplay/feel/README.md), so any coast has them, mirrored or not. The foam carries a dark line before it, so it is plain on pale sand.
- **What is flat looks flat:** pools, the stump, roots and still water are sunk, in the light from the upper left. What stands has a dark outline.
- **From beach to jungle step by step:** `ambient` goes 1, 0.92 (the slope), 0.68, 0.63, 0.58, 0.53 (the ring), and what fights there is lifted as much more (`body_lift`).
- **Two shapes changed** (the owner said yes to both): the long shore's straight water line is a cove, and its tide comes in as one (`RoomTide.coast`); the ring's even hedge is wild clumps with a wider gap to the south and narrow ones round it.

### Rooms

Eight fight rooms to begin with, each one idea:

- **Beach:** a long shore round a cove; a spit with sea on both; driftwood that breaks the wave, dry sand behind it.
- **Between:** a slope, sea below and thickets above, where the wave feeds the jungle.
- **Jungle:** a crossroads whose four ways grow narrow; a ring of wild thicket with one wide gap and the foes inside; two paths with a thin green wall between; great trunks to dodge round.

### Enemies

Already in the game, by adding this place to their `biomes`: **Splinter** (driftwood, by the look of it), **Spitter**, **Storm Fork** (it likes wet sand), **Crypt Mite**.

New, each in a folder of its own:

| Enemy | What it does | Cards | The choice |
| --- | --- | --- | --- |
| **Paddle** | An oar. Splashes a cone of water, and swats whoever comes close | `water spray`; `overcharge hammer` | Stay dry, or let it soak the floor for your lightning |
| **Blowpipe** | A bamboo tube at the back. Takes aim, then one fast dart | `faster sniper bolt` | Leave a thicket standing between you |
| **Rain Stick** | Rattles, and rain falls where rings show. Its rain regrows the thickets | `on_expire homing water lob`, casting `skyfall plus_two slow water bolt` | Break it first, or burn your way again |
| **Parasol** (done) | Flies at you shut and lying down, stands up, shakes, and gusts as it bursts open: a small relative of the Castaway | `storm pulse` | Get out of its ring while it shakes, above all by a wall |
| **Palm Crook** (done; planned as the Coconut Club) | Slams its coconut on the sand a step before it, where it bursts in a ring | `on_expire bigger hammer nova slow bolt` | Step in, not back |
| **Torch** (done; the owner, 2026-12-24) | Pours a pool of fire, which burns the jungle by the ordinary burning. One a fight room at most | `bigger fire pool` | Stand by a hedge, and let it burn you a way |

Paddle, Blowpipe and Rain Stick come first: one for the beach, one for the jungle, one that ties the two together. The Coconut Club followed as the Palm Crook, the head the owner chose of three, and the Torch with it. (A small fishing rod, the Long Line, was dropped on 2026-12-24: the place's mini boss is that idea done in full, [mini-bosses.md](mini-bosses.md).)

### Its boss: the Castaway

A staff that was made to hold up a beach parasol. It is as tall as a door, its stripes faded, with half the jungle growing on it (picture 08).

**Its grudge.** The wizard took it on holiday, once, told it to guard the towel, went to buy ice cream, and took the boat. It guards the towel still. One-line story: *The wizard told it to guard the towel, went for ice cream, and took the boat.*

**Its intro:** "Did the wizard send you? With the ice cream?" / "Then get your feet off my towel!"

**Reworked on 2026-12-29** (the owner: "not very difficult", "very slow and has too much of a delay between attacks", "it was unclear/not visible what blocked my shots"; then "Smaller, and it breaks" and "Clearly harder"): see "The rework" below, which replaces what it contradicts here.

**What makes the fight its own: the parasol.** Open, it stops shots and beams from its front; swings and anything that lands from above still hit. It turns slowly, so even alone you can get round it. It must shut to lunge, and while it is shut its stagger fills twice as fast. In phase 3 it is a sail, and stops nothing.

| Phase | Health | What happens | Attacks |
| --- | --- | --- | --- |
| **1. Low Tide** | 100 to 60% | It guards its towel and turns, slowly, to the nearest of you | **Lunge:** it shuts, points and stabs: `bigger reach javelin`. **Sunshade:** it plants itself, catches every shot near it, then lets them all go: `field`. **Twirl:** a spin throws off ribs that come back: `nova plus_two slow return bolt` |
| **2. The Jungle Comes** | 60 to 25% | Thickets shoot up in lanes across the sand, and it walks behind them. Burn them, or go round | **Rain:** `skyfall plus_three slow water bolt`, which regrows them. **Coconuts:** `on_expire slow lob nova slow bolt`. **Lunge** as before, straight through a thicket |
| **3. High Tide** | 25 to 0% | The wave comes every 10 s, from the left and the right in turn, and flattens the thickets. The parasol turns into a sail | **Sailing:** it rides the wave across the hall: `bigger water lumber plow dash`. **Spray:** curling rings: `nova curl slow water bolt`, then `plus_two nova curl slow bolt` |

**Its end.** One last wave lifts it, upside down, and it floats. It sails out over the edge of the picture in its own parasol, looking very pleased, and leaves the towel. In the next run it is back: it forgot the towel.

Numbers to start from: 1,150 health and 0.7 of that more for each extra player, and the general attack turns the Last Mourner uses.

**As built (BJ7),** `content/bosses/castaway/castaway.tres`, in its hall `content/rooms/shore/boss_castaway/`; tried from the developer menu (Tools, Trial runs, "The Castaway"):

- **1,200 health** (2026-12-25; 850 before, of a first 1,150): as the last of three it is the longest fight, but for one wizard alone, whom the Last Mourner keeps about as long ("In the world run", below).
- **At Low Tide it stays on its towel.** Its patterns overlap in pairs of its own cards: Sunshade then Ribs (`nova plus_two slow bolt`), Twirl with Ribs through it, Rain with Coconuts, Spray with Curls.
- **The parasol stops its own shots too:** ribs that come home from any side, others from its front (`FrontGuard.catches_own`). Shut, for the lunge, they hit it: no shot spares its caster.
- **The jungle:** four hedges of thickets in a pinwheel round the towel, cut flat until it calls them (a thicket's state `flat`).
- **High Tide:** a wave about every 10 s from the left and the right in turn, over the whole hall; it lays the thickets flat. Sailing starts just before the wave reaches it.
- **Its look:** every wind-up throws up sand, leaves or water of its own and ends in a strike with its own cue; the parasol snaps open and shut with a gust, dents where a shot drums on it, and droops with its leaves falling as it is dazed; the crab scuttles, hops and is thrown up as the parasol opens. It heaves itself out of the sand in three pushes. Sounds from code (`audio/sfx/castaway_*`).
- **The rework (2026-12-29):**
  - **The parasol** is smaller and is pointed: he levels the whole staff at whom he fights, and the open canopy at its end is just what it blocks, 38° to each side. A blocked shot is flung back dead. It has 15% of his health, wears in stages and breaks: he stands dazed for some seconds, then pulls a new one out of the sand. Lunge, Sunshade, Twirl and Rain need it and wait. At High Tide the wind tears it for good, seen and heard: what is left is his sail, in rags, and it stops nothing.
  - **A layer of shots in every phase,** from marks in the room, going on under all he does: **Little Parasols** (Low Tide: two small ones spin and throw spirals against each other), **The Tide Comes In** (the jungle: rows with gaps cross from both sides), and at High Tide the rows with **Broken Ribs**, a wheel in the middle.
  - **Pauses** 0.3 to 0.4 s (0.8 before) and wind-ups 0.55 to 1.1 s. 1,500 health; High Tide from 30%. His rings (Ribs, Twirl, Curls) are warned of for 0.7 s: they are born at the tip of his staff, 40 px over his feet, all 24 shots on one spot, and nothing limits what one cast takes (the owner, 2026-12-29: "Don't add custom limits. Attacks should hurt, and if a player is not positioner correctly they shall pay"; until then 25 at most). Who walks away from the first moment is past that spot; who stands on it takes up to 248. A far player then loses 79 a minute (48 with the limit), one of four 85 (63), by `far_fights` as it is since.
  - **Measured** against a strong player who stays 235 px away (`far_fights`, 4 fights each; before, now): with one player nothing to dodge 71% and 31% of the time (the longest 10.8 and 4.0 s), with four 77% and 29% (29.4 and 5.2 s); shots that land 8% and 43% with one (none before High Tide, before), 37% and 54% with four; health lost a minute by one 3 and 123, with the damage factor of the third place, x1.5 (the Last Mourner takes 28 and the wizard 412 of the same player), of which three quarters in its own blind dashes: walking only it loses 29, and one of four 45; pauses 0.83 and 0.35 s; a fight of 114 and 99 s. `tests/bots/castaway_perfect.gd` walks 14 s unhit through each phase's layers.
- **Measured,** bots that read the shots and step out of a lunge's line, the Old Broom beside it with the same bots:

| Players | Won | Time to beat | Downs a fight | Hits by it a minute, all players | The Old Broom |
| --- | --- | --- | --- | --- | --- |
| 1 (6 fights) | 6 | 69 to 112 s | 0 | 1.8 | 1 of 3 won, 64 to 104 s, about 13 hits a minute with its mites |
| 2 (4) | 4 | 99 to 181 s | 0.2 | 6 | 2 of 2, 131 to 185 s |
| 4 (4) | 4 | 88 to 130 s | 0 | 8 | 2 of 2, 71 to 90 s |

What hurts most is the slow bolts, nearly all of it; then mates' own dashes. The bots read slow rings to the pixel, so for them it is a gentle boss: BJ9 tunes it with you.

**In the world run (2026-12-25).** Each place multiplies its foes' and bosses' health (the bosses' adds' too): 1.5 at the end of the Vaults, 1.88 in the Graveyard, 2.25 on the beach for one player (2.06 where the beach is joined to the Vaults themselves), a tenth more for two and three tenths more for four. The steps between places are `depth_step` and `boss_step` of the world (`content/runs/crypt.tres`), **0.125 each**; they were 0.25 with two places. With the gardens as fourth place they stay so ([castle-gardens.md](castle-gardens.md), "In the world run"). A pocket world, two steps harder than the place it opens in, is now a quarter harder and no longer a half. **The owner has not judged either, nor the two bosses' new health below:** taken for now, to be played.

A fight as healed bots that read the shots play it, each boss at its own place. "Grown" is the staffs a person could have by then, chosen low (`bench/bots/grown_builds.gd`: one to two more cards on the attack staff, one of them merged by the third boss); "hub" is what a bot leaves the hub with and never changes. Means of three fights (grown; the Old Broom two) or two (hub; the Old Broom one, and none with four):

| Boss, place | Players | Seconds, grown | It can be hurt | Damage a second then | Adds' share of all damage | Seconds, hub |
| --- | --- | --- | --- | --- | --- | --- |
| Old Broom, 1 | 1, 2, 4 | 48, 56, 65 | 45, 52, 61 | 22, 37, 71 | 8%, 4%, 3% | 56, 88, not played |
| Last Mourner, 2, before | 1, 2, 4 | 166, 161, 161 | 108, 130, 128 | 18, 27, 58 | 40%, 40%, 34% | 212, 268, 240 |
| **Last Mourner, 2, now** | 1, 2, 4 | **124, 120, 126** | 69, 86, 97 | 21, 31, 57 | 31%, 32%, 32% | 170, 168, 174 |
| Castaway, 3, before | 1, 2, 4 | 88, 94, 84 | 84, 90, 80 | 22, 39, 93 | none | 132, 164, 192 |
| **Castaway, 3, now** | 1, 2, 4 | **110, 131, 135** | 105, 126, 130 | 24, 37, 79 | none | 172, 221, 266 |

"Before" has the new steps and the bosses' old health (two fights each). One fight differs from the next by up to about 40 s.

- **Why the Last Mourner took 7 to 13 minutes:** mostly the bots. In the fights measured on 2026-12-24 they held no premade staff, so the healing bot had no attack at all, and none had a card more than in the hub. What was left was its adds: in its last form a wave of four ring staffs had as much health as it had left itself, and took most of what the wizards dealt.
- **What changed in it:** its own health 1,000 to 750, a holding staff's 60 to 40, a ring staff's 75 to 40. Its attacks are as they were.
- **What it costs:** alone, unhealed and with a grown build, a bot won 4 of 8 fights before and 8 of 8 now. The owner chose "Brutal" for one alone (docs/milestones/graveyard.md).
- **The Castaway,** 850 to 1,200 health, so the last boss is the longest fight. Alone with a grown build the two are about even: a lone bot seldom breaks the staffs that hold the Mourner and waits its two ghost forms out, 30 s each.
- **The Castaway in the chamber runs** has twice the scale he has in the world run, for every number of players. A lone wizard is about as much stronger there (120 to 134 s), a party is not: 155 to 196 s with two, 184 to 213 s with four. So the Shore's level weighs him by the players (`ChamberRules.boss_per_player`, 2026-12-25): 80% with two, 75% with three and four. On two of the same seeds: 146 and 159 s with two (182, 196 before), 150 and 151 s with four (195, 213). The world run is as it was.
- **The Old Broom** is short of the 90 s it was planned for. Not changed.
- **One hit can take a wizard's whole health:** a dense burst that lands from close by counts as one hit, and the Mourner's Last breath and Winding sheet were measured at 102 of a wizard's 100. That is how a lone bot fell though it was healed. Its attacks are not changed: the owner decides.

**A whole run can be finished** (`tests/bots/playtest.gd --direct --sturdy --grown`: the straight way, healed, the staffs growing with each boss). To the last gate and out of it:

| Players | Seed | Minutes | Old Broom, Last Mourner, Castaway, seconds |
| --- | --- | --- | --- |
| 1 (1,000 health) | 5 | 44 | 41, 99, 60 |
| 1 (1,000 health) | 7 | 54 | 58, 74, 86 |
| 4 | 5 | 30 | 53, 110, 152 |
| 4 | 7 | 23 | 57, 95, 142 |

With its own 100 health a lone bot fell to the Mourner in both. The four went down 12 times a run and helped each other up. A bot alone walks far longer than it fights, so its minutes say little of a person's. In another run of seed 5 with four, one bot dithered 40 px from the open last gate and the rest waited in it for good: the bots' way-finding, not the game's.

### What it borrows at first

- **The special rooms** (shop, Spellmerger, fountain, treasure, puzzles, secrets, walkways) from the crypt, through `MapRules.borrows`, as the Graveyard did. On the beach they read as caves in the cliff. *(Since 2026-12-26 it has nine of its own: the shop, the Spellmerger, the fountain, the challenge, three treasure rooms and two secrets; content/rooms/README.md, "The shore's special rooms". The Magician's and the puzzle rooms and the bridges are still borrowed.)*
- **The Fishing Rod** in its lair and halfway in a chamber run ([mini-bosses.md](mini-bosses.md)). **Music and ambience** from the Graveyard, until it has its own.
- **The level's id,** `lower_vaults`, stays, so nothing that names it has to change. Only its rules and its shown name do.

### New engine work

| Piece | What is there | What it needs |
| --- | --- | --- |
| **The tide** | the soaked floor; pushes; telegraphs | a line that crosses a room on a clock, warns, pushes, washes shots away and soaks. In the simulation, so it is the same on every machine. **The biggest piece** |
| **Rooms that know how deep they stand** | `MapRules` places *kinds* of room by depth | a range of depth on a template too (its row, in a chamber run), so beach comes first and jungle last |
| **An open front that stops shots** | a Shield card stops one shot | a body that stops every shot from one side. The Graveyard's Pallbearer could use it |
| **The thicket** | a prop's state changes by element and by clock; a broken prop can come back during a fight | health that fills again as it regrows, fire that spreads to the thicket beside it, and waiting while a body stands in it |
| **A phase that sets props** | phases change staffs, looks and adds | a phase may put a room's props of a kind in a state ("all thickets up") |

### The steps

A session each.

| Step | What | Needs |
| --- | --- | --- |
| **BJ1** | The tide, one thicket and every element's shots on sand, in a test room with rough art. **You try it before any room or real art is made** | nothing |
| **BJ2** | Grounds, sea edge, palms, trunks, thickets and the other props; the two lights | nothing |
| **BJ3** | Paddle, Blowpipe and Rain Stick | nothing |
| **BJ4** | Rooms by depth; eight fight rooms, a rest room, a boss hall; the third level points at them, and every run holds it. *(done 2026-12-24: the third level of `content/runs/crypt.tres`, `chambers.tres` and `chambers_long.tres`, in every run from the first; the Fishing Rod halfway in the chamber runs and in its lair in the world run; the trial run `shore_chambers` is that level alone)* | BJ1, BJ2, BJ3 |
| **BJ5** | The Castaway's body and look, for you to review alone | nothing |
| **BJ6** | The two general pieces for bosses (blocks from the front, sets props): `FrontGuard` with `stops_beams` and more by data, `EnemyPhase.front` and `EnemyPhase.props` (content/bosses/README.md) | nothing |
| **BJ7** | The fight, its entrance, intro and end: built | BJ5, BJ6 |
| **BJ8** | Music, sounds, ambience; docs/STORY.md | BJ7 |
| **BJ9** | A playtest and tuning with you; the benchmark | BJ8 |
| Later | **The AI learns where a hammer lands.** A Hammer strikes only the point under its head, yet the AI presses it at anyone within reach. Measured: the Pallbearer at 16 px, seven swings and no hit; the Paddle's first list, `bigger hammer`, whose head lands about 48 px out, never hit anyone within 30 px, so it swings `overcharge hammer` instead | nothing |
| Later | The mini boss Fishing Rod, special rooms of its own | BJ4 |

Steps that need nothing can run side by side.

## The castle gardens (a sketch)

**The full plan is in [castle-gardens.md](castle-gardens.md) (a proposal); where they differ, that one counts.**

Picture 09. **Dusk.** Hedges cut dead straight, gravel, stone wizards on plinths. The staffs here still have a job, and would like you off the grass.

**Its idea: the flower beds.** A bed of fire flowers lends fire to every shot that crosses it, yours and theirs. So where you stand decides what your spell is. Hedges make long lanes, and a bed lies across the good ones.

| Enemy | Does |
| --- | --- |
| **Hoe** | Walks up to you and hacks: `pull claws` |
| **Watering Can** | Slow shots that follow you: `homing slow water bolt`. It waters the beds, which open wider |
| **Topiary** | A staff with a clipped bush grown round it. Only a bush, until you pass it. Turns shots back: `deflect nova bolt` |

**Boss: the Shears.** *Its hedges were perfect. The wizard wanted a view.* It cuts the hall smaller as it goes, hedge by hedge, so your cover ends up on the ground. Two blades: together they turn shots back (`bigger deflect katana`), and apart each flies on its own (`mirror slow bigger chakram`, `nova slow chakram`).

**The new engine work** is a shot that takes an element from the ground it crosses. That is in the shots' hot loop and its native twin, so it gets a plan of its own.

## The wizard's castle (a sketch)

**The full plan is in [wizards-castle.md](wizards-castle.md) (a proposal); where they differ, that one counts.**

Picture 10. **Night, and candles.** Tall windows, red carpet, suits of armour. The staffs here are polished, in use, and look down on you.

**Its idea: your light.** This is where your idea of dark rooms full of eyes goes. Long halls start black but for eyes, shots and warnings. Fire lights the candles, so does any player who walks up to one, and the castle's own staffs put them out.

| Enemy | Does |
| --- | --- |
| **Candlestick** | Carries its own light and shows you its friends: `fire slow bolt` |
| **Feather Duster** | Puts candles out, and you off your balance: `void pulse` |
| **Polished Cane** | Walks at the front, three quick taps: `triple bolt bolt bolt` |

**Its mini boss: the Snuffer,** the candle snuffer from this plan's first version, on its evening round. *It put out every light, every night. Then came clapping.*

**The last boss: the Favourite,** as docs/STORY.md has it: the wizard's current staff, polished, smug, and never once dropped. **The last gate is the door of the wizard's room.** The hole you all fell through is in the middle of its floor.

1. **Showing off.** It fights with the starter builds, one after another, each played perfectly. You know every one.
2. **"I have that one too."** The wizard, busy at the desk, hands it something newer without looking up. It casts one staff of each player's own, with an extra shine. Its damage is set by the fight and not by your build, so a strong run is not punished.
3. **Scratched.** Its polish is gone. It throws everything at once, and badly, as you did in your first room.

**The wizard is in the room, never fought, and has not noticed.** Picture 10 draws the whole wizard. Only a hat showing over the desk would be funnier, and less to draw.

**It ends as the canon says.** The wizard picks one of you up, says "Huh. Still works.", and drops the Favourite down the hole. I would let it be whoever stands nearest: no vote, and nobody waits. The next run starts at the bottom of that hole.

**The hard part** is a boss that casts from a player's cards, and a limit on what such a list may do. That gets a plan of its own.

## How it fits the game

### All five from the first run

A world holds two places at first today, and a third once a run has downed every boss of its world. That goes: **a run holds every place that is built**, so three when the beach and jungle stands, then four, then five. Until the castle is built, a run ends by the portal home, as now.

**What must change in the open world:**

- **The unlock goes,** in BJ4 and not before, or the stand-in would be in every run. `biomes_held` becomes 0 (all) and `bosses_unlock` empty in `content/runs/crypt.tres`. This replaces decision 18 of [open-world.md](open-world.md) (a world that grows with progress) and the flag `world_lower_vaults`; a save that has the flag simply no longer needs it.
- **The last gate moves** to the castle, once a world holds the castle (answer 7). Until then it is the portal home of the hall the last boss fell in (the owner, 2026-12-25). It still brings every standing wizard.
- **The castle gets a rule of its own,** next.

### The castle is last in every layout

*Proposed; the owner's answers 7 and 8 ask for it.* All four layouts stay, at today's equal weights. Today a layout joins each place onto one earlier in the list, so a `branching` or a `hub` world could hang the castle straight on the Vaults, and it would open as the Old Broom falls. Three rules stop that:

1. **The castle always hangs on the gardens.** Only the other four places take the layout's shape.
2. **Its front door is shut until every other boss is down,** not only the Shears. If the gardens were done early, the party goes back to them by the map's teleport, as to any cleared room. Until then the castle is not laid at all, as a hidden way is not today. Otherwise a wearer of Void Step could walk in across the dark, and a place once reached stays open.
3. **It has no hidden ways.** One opens when the bosses at both its ends are down, and in the castle that is the end of the run. A `loop`'s hidden way home starts from the gardens.

| Layout | The ways on | The places between the Vaults and the castle |
| --- | --- | --- |
| `long` | Vaults, Graveyard, beach and jungle, gardens, castle | in the usual order |
| `loop` | the same, with a hidden way from the gardens to the Vaults | in the usual order |
| `branching` | each hangs on any place before it in the list | partly free: a place opens when the boss it hangs on falls |
| `hub` | all three hang on the Vaults | any order, the party's choice |

So the Graveyard, the beach and jungle, and the gardens may swap. The Vaults and the castle never do.

**Why the gardens:** they hold the front door in the story, and the Vaults have no doorway to spare.

**The Old Broom's hall needs a fourth doorway.** Both boss halls have three today, one of them the way in, so two ways on. That is enough until the gardens join. Then a `hub` (and one `branching` world in six) hangs three places on the Vaults. With no fourth doorway those worlds never fit, and the generator quietly rolls another layout: "keep all layouts" would be broken without a word. (Measured with the gardens in, 2026-12-25: that is how it is now. A fourth doorway alone made 1 hub in 120 worlds, so the places are too big for it; what to do is the owner's to say, [castle-gardens.md](castle-gardens.md), "In the world run".)

**Difficulty.** Decision 16 stays as it is: a place's foes grow by 0.125 for each join between it and the Vaults, and by 0.125 for each boss already down as it is first entered. With every boss beaten before the next place is entered:

| | 1st place | 2nd | 3rd | 4th | Castle |
| --- | --- | --- | --- | --- | --- |
| `long`, `loop` | 1.0 | 1.25 | 1.5 | 1.75 | 2.0 |
| `hub` | 1.0 | 1.25 | 1.38 | 1.5 | 1.75 |
| `branching` | 1.0 | 1.25 | 1.38 to 1.5 | 1.5 to 1.75 | 1.75 to 2.0 |

- **The castle is always the hardest place,** and always entered with four bosses down.
- **A `hub` world ends gentler than a `long` one,** though the party has won as many fights. I would leave it and look at it in the playtest. If it shows, count the castle as four joins deep in every layout, which makes it 2.0 everywhere.
- **No place may be built harder because it is late in the list.** The gardens can be the second place, and the Graveyard the fourth. Every foe's and boss's own numbers are written for a scale of 1, and the scale does the rest.
- **To watch:** a place's scale is fixed as it is first entered. In a `hub`, a party can look into all three middle places after the first boss and hold them at 1.25. That is possible today too, but three places make it worth more.

**What it needs built,** with the castle: a rule in `WorldRules` that the last place listed is the run's end; the generator's parents and hidden ways (`WorldGenerator`); the front door (`WorldJoins`); the last gate's room, and that it waits for every boss but the castle's own. The fourth doorway was to come sooner, with the gardens; it is not built, since it alone does not bring the hub back (above). **To be measured first,** when the gardens join: whether three places of this size fit round one boss's hall, over many seeds and in each layout. A world that does not fit is rolled again, layout and all, up to 16 times, and after that the run does not start. So count how often each layout is really made, not only how often a world is. If `hub` comes out rare, its places must get smaller.

**In a chamber run** (the linear trial) each place is one more level in the list, in the usual order, the castle last. The rooms, foes and bosses are the same ones, so nothing here waits for the choice between the two kinds.

**The order of work:** the Old Broom's rework (another task, already next in line), the beach and jungle, the gardens, the castle. Each is worth playing without the next.

### How many rooms

Decided after the playtest. Until then the open world stays at 20 to 28 rooms a place, and a chamber level at 11 with its boss. To decide from (the other games' numbers are from web search summaries, not checked further):

| | Rooms | In a whole run |
| --- | --- | --- |
| Enter the Gungeon | about 20 a floor, five floors | about 100, much of it optional |
| The Binding of Isaac: Rebirth | 8 to 9 on the first floor, growing to 20 at most | about 130 over eight floors, much of it optional |
| Hades | bosses at chambers 14, 24 and 36, then the Styx | about 40 to 72, nearly all played |
| **Open world,** five places of today's size | 20 to 28 | 100 to 140, much of it optional |
| **Chamber run,** five levels of the trial's length | 11 | 55, all played |

**My proposal for that day** is a curve in both: a gentle start, the most in the middle, a quick end.

| | Vaults | Graveyard | Beach and jungle | Gardens | Castle | Sum |
| --- | --- | --- | --- | --- | --- | --- |
| Open world | 16-20 | 20-24 | 20-24 | 16-20 | 10-14 | about 90 |
| Chamber run | 9 | 11 | 11 | 9 | 7 | 47 |

### Out from under the ground

**The castle stands on a cliff over the sea.** The hole, the shaft, the Vaults and the Graveyard are all inside that cliff. The shaft is too long and too smooth to climb. So the way home, as a rule, is down to the foot of the cliff, out through a cave to the beach, up through the jungle, across the gardens and in by the front door.

- **It answers docs/STORY.md's open question,** why the way home first leads down: *the only ways out are further down.*
- **In a branching world the cliff is full of cracks,** and one from the Vaults may come out on the beach or in the gardens. So no text names the place you came from, and each place's rest room is a cave or a gate that fits any of them.
- **The front door is shut** (proposed above) until every other boss has fallen: the castle opens when it has nobody left to send.
- **The light tells it too,** in the usual order: night under the ground, day on the beach, shade in the jungle, dusk in the gardens, night in the castle.

### What docs/STORY.md would say

Not edited here. For the PRs that build each place:

- **Canon 4, "The place",** its first sentence today: "The wizard's tower, and the crypt under it". Proposed: *The wizard's castle on its cliff by the sea, and the crypt inside the cliff: a long shaft down from a hole in the floor of the wizard's room, at the top of the tallest tower, and below it rooms that are not the same from one visit to the next. Home is up, and the shaft cannot be climbed. The ways out are further down, where the cliff is cracked, and they all come round to the front door.*
- **The Lost Shore (new):** *Where the caves in the cliff come out: a beach nobody visits, and a jungle that would like it back. The wizard came here on holiday once and left most of the luggage.*
- **The Castle Gardens (new):** *Clipped, raked and watered every day by staffs who still have a job, and mean to keep it. The wizard has never once walked in them.*
- **The Castle (new):** *Where the wizard lives, and everything in use is kept. It is very clean. Nobody here has ever been dropped, and nobody mentions the hole.*
- **Canon 6** gains the Castaway, the Shears and the Snuffer, with the lore lines above, and a second kind of foe. Today every foe is a stray, dropped by the wizard. Proposed: *Staffs in service are the ones the wizard still uses, in the gardens and the castle. They have never been dropped, are sure they never will be, and do not want you giving anyone ideas.*
- **"Not fixed yet"** loses the biomes after the Graveyard, the Lower Vaults and the way down.

## Kept for later

- **The Candle Cellars** and the Snuffer are folded into the castle (pictures 01 to 03).
- **The Glass Store** (picture 04), mirrors that send shots on at an angle, could be one hall of the castle.
- **The Compost** (picture 05) gave the jungle its thickets. Its giant mushrooms could be a corner of the gardens.

## What was checked, and what the pictures staged

Every card list above was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested.

The running game drew the pictures, from a throwaway copy. A script drew the first-draft art, placed the foes, which stand still, and told them when to cast. No boss phase is built.

| Picture | Faked |
| --- | --- |
| `06_beach.png` | the wave is a still picture |
| `07_jungle.png` | the flames and the shoots are props, not states |
| `08_the_castaway.png` | nothing more. The green water on the sand is what a water spell really leaves |
| `09_gardens.png` | the bolt that leaves the fire flowers burning, and the frost bolt, have hidden casters |
| `10_castle.png` | the room's light is set by hand |
