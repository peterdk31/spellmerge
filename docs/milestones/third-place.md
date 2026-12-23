# The way home: the beach and jungle, the castle gardens, the castle

**Status: the places and their order are decided by the owner, 2026-12-23. Everything else here is a proposal, awaiting the owner.**

> "We need a beach/jungle for one biome. And then the castle gardens. And the the castle where the wizard who dropped us lives." (the owner, 2026-12-23)

| Level | Place | Boss |
| --- | --- | --- |
| 1 | The Vaults (built) | the Old Broom |
| 2 | The Graveyard (built) | the Last Mourner |
| **3** | **The beach and jungle.** Takes the place of "The Lower Vaults", a stand-in. Planned in full here | *the Castaway* |
| **4** | **The castle gardens.** A sketch | *the Shears* |
| **5** | **The wizard's castle.** The run ends here. A sketch | the Favourite (docs/STORY.md) |

The pictures are on the branch `shots/claude/third-place-proposal` (not for merging). Names, numbers and card lists are first drafts. What is left of this plan's first version is at the end.

## The choices

| # | Question | Recommended |
| --- | --- | --- |
| 1 | Beach and jungle: one place or two? | **One.** You land on the beach and walk inland until it is all jungle |
| 2 | A **tide** that washes over the beach? You had pools of water taken out | **Yes, tried in a test room first.** It brings no new water: a wave passes, and leaves the floor soaked as a water spell does |
| 3 | Is **the Castaway**, a beach parasol left behind on holiday, its boss? | **Yes,** as a first sketch |
| 4 | How does a player get from two places to five? | **One more place each time every boss of a world has fallen,** as the third is earned today |
| 5 | How big are the gardens and the castle? | **About half a place each,** 12 to 16 rooms, so the end of a long run speeds up |
| 6 | The story: is the way home **out through the foot of the cliff**, and up to the castle's front door? | **Yes.** It says why the way home first leads down |

## The beach and jungle

*Working name: the Lost Shore.* Pictures 06 to 08.

### Its own idea: the ground changes

- **In the crypt you use the room's shape. In the graveyard you use up your cover. Here the cover grows back, and the floor will not keep still.**
- **The tide** (beach rooms). Every 20 s or so a line of foam runs up the sand and shows how far the wave will come. Two seconds later the wave follows. It pushes everyone it meets a few steps inland, foes too, washes shots off the sand and puts out fire. Then it is gone, and the sand is soaked for a while.
- **The soaked sand is the game's own.** It is the floor a water spell leaves: lightning runs through it, frost makes ice of it and fire dries it.
- **Thickets** (jungle rooms). A wall of green that blocks feet and shots. Fire burns it down, and the fire spreads along it. Hits wear it down slowly. After some 20 s it sends up shoots, which block nothing, and then it closes again. **Water makes it grow at once.**
- **A thicket never closes on anyone:** it stays shoots while a body stands in it. And every room can be crossed with all its thickets grown, so nobody is ever locked in.
- **The sea is an edge,** like the void round the other places. Nobody swims, and it is no pool to walk round.

### What it looks like

Daylight at last, after two dark places: the reward for getting out of the ground. It darkens again as you walk in.

| | Beach (the first rooms) | Jungle (the deep rooms) |
| --- | --- | --- |
| Ground | pale sand, wet and dark by the sea | moss, roots, trodden paths |
| Light | late sun, long and warm | green shade, with shafts of sun through the leaves |
| Props | palms, driftwood, shells, a sandcastle, a towel somebody left | great trunks with creepers, big leaves, ferns, thickets |
| Air | spray and gulls' shadows | pollen, a leaf now and then |

Rooms in between have both: sand at the bottom, trees at the top.

**Bullets on bright sand** are the risk. Most shots are bright too, and glows show less in the sun. The sand is kept a step darker than a real beach, and BJ1 tests every element on it before any art is made.

### Rooms

Eight fight rooms to begin with, each one idea:

- **Beach:** a long shore with the sea along one side; a spit with sea on both; driftwood that breaks the wave, dry sand behind it.
- **Between:** a slope, sea below and thickets above, where the wave feeds the jungle.
- **Jungle:** a crossroads whose four ways grow shut; a ring of thicket with the foes inside; two paths with a thin green wall between; great trunks to dodge round.

### Enemies

Already in the game, by adding this place to their `biomes`: **Splinter** (driftwood, by the look of it), **Spitter**, **Storm Fork** (it likes wet sand), **Crypt Mite**.

New, each a living staff in a folder of its own:

| Enemy | What it does | Cards | The choice |
| --- | --- | --- | --- |
| **Paddle** | An oar. Splashes a cone of water, and swats whoever comes close | `water spray`; `bigger hammer` | Stay dry, or let it soak the floor for your lightning |
| **Blowpipe** | A bamboo tube at the back. Draws a line, then one fast dart | `plus_two sniper bolt` | Leave a thicket standing between you |
| **Rain Stick** | Rattles, and rain falls where rings show. Its rain regrows the thickets | `skyfall plus_two slow water bolt` | Break it first, or burn your way again |
| **Long Line** | A fishing rod. Casts a long line that pulls what it hooks | `reach whip` | Break its line of sight before it throws |
| **Coconut Club** | Lobs a coconut that bursts in a ring | `on_expire slow lob nova slow bolt` | Step in, not back |

Paddle, Blowpipe and Rain Stick come first: one for the beach, one for the jungle, one that ties the two together. The others can follow.

### Its boss: the Castaway

A beach parasol as tall as a door, its stripes faded, with half the jungle growing on it (picture 08).

**Its grudge.** The wizard took it on holiday, once, and went home without it. It has kept the spot ever since. Lore line: *Taken on holiday once. The wizard packed in a hurry.*

**Its intro:** "Oh! A ship?" / "No. More of you." / "This is my spot. I put a towel down."

**What makes the fight its own: the parasol.** Open, it stops every shot from its front. It must shut to lunge, and it opens again slowly. So you walk round it, or wait for the lunge and hit it then. Shut, its stagger fills twice as fast.

| Phase | Health | What happens | Attacks |
| --- | --- | --- | --- |
| **1. Low Tide** | 100 to 60% | It guards its towel and turns to face the nearest of you | **Lunge:** it shuts, points and stabs: `bigger reach javelin`. **Sunshade:** it plants itself, catches every shot near it, then lets them all go: `field`. **Twirl:** a spin throws off ribs that come back: `nova plus_two slow return bolt` |
| **2. The Jungle Comes** | 60 to 25% | Thickets shoot up in lanes across the sand, and it walks behind them. Burn them, or go round | **Rain:** `skyfall plus_three slow water bolt`, which regrows them. **Coconuts:** `on_expire slow lob nova slow bolt`. **Lunge** as before, straight through a thicket |
| **3. High Tide** | 25 to 0% | The wave comes every 10 s, from the left and the right in turn, and flattens the thickets. The parasol turns into a sail | **Sailing:** it rides the wave across the hall: `bigger water lumber plow dash`. **Spray:** curling rings: `nova curl slow water bolt`, then `plus_two nova curl slow bolt` |

**Its end.** One last wave lifts it, upside down, and it floats. It sails out over the edge of the picture in its own parasol, looking very pleased, and leaves the towel. In the next run it is back: it forgot the towel.

Numbers to start from: 1,150 health and 0.7 of that more for each extra player, and the general attack turns the Last Mourner uses.

### What it borrows at first

- **The special rooms** (shop, Spellmerger, fountain, treasure, puzzles, secrets, walkways) from the crypt, through `MapRules.borrows`, as the Graveyard did. On the beach they read as caves in the cliff.
- **The Bound Three** in its lair, by listing the place. **Music and ambience** from the Graveyard, until it has its own.
- **The level's id,** `lower_vaults`, stays, because saves and the flag `world_lower_vaults` use it. Only its rules and its shown name change.

### New engine work

| Piece | What is there | What it needs |
| --- | --- | --- |
| **The tide** | the soaked floor; pushes; telegraphs | a line that crosses a room on a clock, warns, pushes, washes shots away and soaks. In the simulation, so it is the same on every machine. **The one big piece** |
| **Rooms that know how deep they stand** | `MapRules` places *kinds* of room by depth | a range of depth on a template too, so beach comes first and jungle last |
| **An open front that stops shots** | props block shots; bodies do not | a body that blocks from one side. The Graveyard's Pallbearer wants the same |
| **A phase that sets props** | phases change staffs, looks and adds | a phase may put a room's props of a kind in a state ("all thickets up") |

The thicket is nearly all data: a prop's states already change by the element that hits it and by a clock. New is only that it waits while somebody stands in it.

### The steps

A session each.

| Step | What | Needs |
| --- | --- | --- |
| **BJ1** | The tide, one thicket and every element's shots on sand, in a test room with rough art. **You try it before anything else is built** | nothing |
| **BJ2** | Grounds, sea edge, palms, trunks, thickets and the other props; the two lights | choice 1 |
| **BJ3** | Paddle, Blowpipe and Rain Stick | nothing |
| **BJ4** | Rooms by depth; eight fight rooms, a rest room, a boss hall; the third level points at them | BJ1, BJ2, BJ3 |
| **BJ5** | The Castaway's body and look, for you to review alone | choice 3 |
| **BJ6** | The two general pieces for bosses (blocks from the front, sets props) | nothing |
| **BJ7** | The fight, its entrance, intro and end | BJ4, BJ5, BJ6 |
| **BJ8** | Music, sounds, ambience; docs/STORY.md | BJ7 |
| **BJ9** | A playtest and tuning with you; the benchmark | BJ8 |
| Later | Long Line, Coconut Club, special rooms of its own | BJ4 |

**Side by side:** BJ1, BJ3, BJ5 and BJ6 at once, BJ2 too once you have answered. Until the Castaway is ready, the Old Broom can list the place.

## The castle gardens (a sketch)

Picture 09. **Dusk.** Hedges cut dead straight, gravel, stone wizards on plinths. The staffs here still have a job, and would like you off the grass.

**Its idea: the flower beds.** A bed of fire flowers lends fire to every shot that crosses it, yours and theirs. So where you stand decides what your spell is. Hedges make long lanes, and a bed lies across the good ones.

| Enemy | Does |
| --- | --- |
| **Rake** | Lies in the gravel. Step near, and it is up: `on_near rune nova slow bolt` |
| **Watering Can** | Slow shots that follow you: `homing slow water bolt`. It waters the beds, which open wider |
| **Topiary** | A clipped bush that is a bush until you pass it. Turns shots back: `deflect nova bolt` |

**Boss: the Shears.** *Its hedges were perfect. The wizard wanted a view.* It cuts the hall smaller as it goes, hedge by hedge, so your cover ends up on the ground. Two blades: together they turn shots back (`bigger deflect katana`), and apart each flies on its own (`mirror slow bigger chakram`, `nova slow chakram`).

**The new engine work** is a shot that takes an element from the ground it crosses. That is in the shots' hot loop and its native twin, so it gets a plan of its own.

## The wizard's castle (a sketch)

Picture 10. **Night, and candles.** Tall windows, red carpet, suits of armour. The staffs here are polished, in use, and look down on you.

**Its idea: your light.** This is where your idea of dark rooms full of eyes goes. Long halls start black but for eyes, shots and warnings. Fire lights the candles, a wizard who walks up lights them too, and the castle's own staffs put them out.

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

**The wizard is in the room, never fought, and has not noticed.** Picture 10 shows them whole; the hat over the desk would be funnier, and is less to draw.

**It ends as the canon says.** The wizard picks one of you up, says "Huh. Still works.", and drops the Favourite down the hole. I would let it be whoever stands nearest: no vote, and nobody waits. The next run starts at the bottom of that hole.

**The hard part** is a boss that casts from a player's cards, and a limit on what such a list may do. That gets a plan of its own.

## How it fits the game

### From two places to five

A world holds two places at first and a third once a run has downed every boss of its world, won or not (docs/milestones/open-world.md, C). I would keep that rule and repeat it:

| Your world holds | The run ends | Down every boss, and |
| --- | --- | --- |
| **2:** Vaults, Graveyard (a first run) | by the portal home, as today. The way on is a cave, and the tide is in | the tide goes out |
| **3:** and the beach and jungle | by the portal home. The garden gate is locked | the gate is left open |
| **4:** and the gardens | by the portal home. The castle's door is shut | somebody forgets to lock it |
| **5:** and the castle | **behind the last gate, with the Favourite** | that is the ending |

So the ending comes in a fourth run at the earliest, and three steps before it each open something new. If that is too slow, the gardens and the castle can open together.

**What must change:**

- **One flag for each size.** `WorldRules.bosses_unlock` holds one flag today. `world_lower_vaults` stays the first.
- **The order holds.** Worlds are rolled in four shapes, and two of them (`branching`, `hub`) mix the order. You have now named an order, so only `long` and `loop` stay. In a `loop` the last place has hidden ways back to the first. Here that is the hole in the castle's floor.
- **The last gate moves** from the first place to the last one, once a world holds the castle. This changes part of your decision 14. It still opens when every other boss is down and still brings every standing wizard.
- **Longer runs.** Run length is no rule (decision 15), but the three places now are 20 to 28 rooms each. Hence choice 5.

**The order of work:** the Old Broom's rework, the beach and jungle, the gardens, the castle. Each is worth playing without the next.

### Out from under the ground

**The castle stands on a cliff over the sea.** The hole, the shaft, the Vaults and the Graveyard are all inside that cliff. The shaft is too long and too smooth to climb. So the way home is down to the foot of the cliff, out through a cave to the beach, up through the jungle, across the gardens and in by the front door.

- **It answers docs/STORY.md's open question,** why the way home first leads down: *the only way out is at the bottom.*
- **The light tells it too:** night under the ground, day on the beach, shade in the jungle, dusk in the gardens, night in the castle.

### What docs/STORY.md would say

Not edited here. For the PRs that build each place:

- **Canon 4, "The place",** its first sentence today: "The wizard's tower, and the crypt under it". Proposed: *The wizard's castle on its cliff by the sea, and the crypt inside the cliff: a long shaft down from a hole in the floor of the wizard's room, at the top of the tallest tower, and below it rooms that are not the same from one visit to the next. Home is up, and the shaft cannot be climbed. The only way out is at the bottom.*
- **The Lost Shore (new):** *Where the cave under the Graveyard comes out: a beach nobody visits, and a jungle that would like it back. The wizard came here on holiday once and left most of the luggage.*
- **The Castle Gardens (new):** *Clipped, raked and watered every day by staffs who still have a job, and mean to keep it. The wizard has never looked out of the window.*
- **The Castle (new):** *Where the wizard lives, and everything in use is kept. It is very clean. Nobody here has ever been dropped, and nobody mentions the hole.*
- **Canon 6** gains the Castaway, the Shears and the Snuffer, with the lore lines above.
- **"Not fixed yet"** loses the biomes after the Graveyard, the Lower Vaults and the way down.

## Kept for later

From this plan's first version, all of it still possible:

- **The Candle Cellars** are folded into the castle: the dark rooms, the candles, the Snuffer (pictures 01 to 03).
- **The Glass Store** (picture 04): mirrors that send shots on at an angle. One hall of the castle, some day.
- **The Compost** (picture 05): its thickets are now the jungle's. Giant mushrooms and apple cores could be a corner of the gardens.
- **Two foes:** the Tallow Pail, thrown as oil, and the Blinker, whose eyes shut and open somewhere else.

## What was checked, and what the pictures staged

Every card list above was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested.

The running game drew the pictures, from a throwaway copy: the ground, light, eyes, shots, warnings and HUD are the engine's. A script drew the first-draft art, placed the foes and told them when to cast. It is in `mock_source/` on that branch.

| Picture | Shows | Faked |
| --- | --- | --- |
| `06_beach.png` | A wave half way up the sand; a Paddle's splash, a Long Line, two Splinters | the wave is a still picture: it moves nothing |
| `07_jungle.png` | A thicket wall, burnt through and growing back; a Blowpipe's line, a Rain Stick | the flames and the shoots are props, not states |
| `08_the_castaway.png` | The Castaway on its towel, throwing water; two players | it stands still; no phase is built. The green water on the sand is real: it is what a water spell leaves |
| `09_gardens.png` | A plain bolt goes in over fire flowers, and a fire bolt comes out | the fire bolt and the frost bolt have hidden casters |
| `10_castle.png` | The Favourite before the throne, the wizard beside it | it stands still; the room's light is set by hand |
