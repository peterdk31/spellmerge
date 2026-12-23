# The third place, the last boss and the way home

**Status: Proposal, 2026-12-23: awaiting the owner; nothing here is decided.**

This is about what takes the place of the world's two stand-ins ([open-world.md](open-world.md), part C): the third level, "The Lower Vaults", which is the crypt again, and the last gate, which is only a portal home. The pictures are on the branch `shots/claude/third-place-proposal` (not for merging). Names, numbers and card lists are first drafts.

## The choices

| # | Question | Recommended |
| --- | --- | --- |
| 1 | Which third place: the **Candle Cellars**, the **Glass Store** or the **Compost**? | **The Candle Cellars.** It is your idea of 2026-12-22 made into a place: many rooms start black, and you light them |
| 2 | How dark is an unlit room? | **Black** but for eyes, shots, warnings and each player's own small glow, in about half the rooms. The rest start partly lit |
| 3 | What lights a candle? | **Any hit but frost or water, or a wizard walking up to it.** So every build can. Frost and water put it out, and for 3 s its wick only smokes and will not take |
| 4 | Is **the Snuffer** its boss? | **Yes,** as a first sketch |
| 5 | Who waits behind the last gate? | **The Favourite,** as docs/STORY.md already says. New here: it waits at the top of the shaft |
| 6 | When does the Favourite appear? | **Once a world holds three places.** In a first world, of two, the hoist (choice 7) sticks halfway and sets you down on the Landing: today's portal home, with a reason |
| 7 | Why does the way home first lead down? | **The hoist:** the only way up is a lift in the Vaults, and every boss, down there too, holds one of its weights |

## Three places

**A. The Candle Cellars** (pictures 01 to 03). The tower's candle store, which fell through floor after floor and kept its candles. Warm brick, wax and shelves. Many rooms are black until you light their candles, and every one is golden once you have. *Play:* light is something you make, lose and win back.

**B. The Glass Store** (picture 04). Where the wizard's mirrors go when they show something true. Pale, cold and bright, with a long carpet. *Play:* mirrors send shots and beams on at an angle, yours and theirs, until they crack and break. You aim round corners. *Why not first:* reflecting every carrier is real engine work, in the shots' hot loop and in its native twin, and a bounced shot is harder to read.

**C. The Compost** (picture 05). What the tower's kitchen threw out, still growing. Brown and green, giant mushrooms, apple cores, eggshells. *Play:* thickets wall a room off. You burn a way through, and it grows back. *Why not first:* it plays closest to what is there already (vines, burning grass), and after the graveyard's turf it is a second green place.

**Why A.** The crypt is cold stone and the graveyard a cold night, and both keep one light throughout. This one changes as you play. Shots glow by themselves, so bullets read best here. And most of it exists: the hub is already black until it is struck awake, with eyes drawn over the dark, and the fire pit is already lit by fire and put out by water.

B and C stay good for a fourth and a fifth place.

## The Candle Cellars

### What it looks like

| | Reused | New |
| --- | --- | --- |
| Ground | the crypt's broken edge; the ground tool | dark brick, and spilt wax round each candle |
| Light | the spell light; the hub's dark; each wizard's carried glow | a room whose own light rises with each candle lit, until the last one makes it golden |
| Props | crates, barrels | candles in three shapes (tall, fat, a cluster), shelves of candles, a fallen chandelier, stubs |
| Air | the crypt's dust, seen only where there is light | a thread of smoke from a candle just put out |

It is a store room, never a chapel: no altars, no rows of pews, nothing holy.

### How its rooms play

- **You walk in and see eyes.** Every foe's eyes show, in its element's colour, and shut when it blinks. Its warnings, its shots and its hits are drawn at full strength, as anywhere. So you always know what is about to hit you, but not what it is or what stands between you.
- **A candle is a prop with two states,** lit and unlit. One lights a circle of about 150 px. It blocks feet and shots, as a pillar does.
- **Everything lights everything,** as everything hurts everything. A foe's fire bolt lights a candle, and a Rime Crook's frost puts yours out. Only the touch is the wizards' own: a foe that stands at a candle does not light it.
- **Dark is only drawn.** Foes neither see better nor worse in it, so it never decides a hit, and every machine plays the same game.
- **A dark room hides nothing that hurts:** no pits, and each unlit wick has a faint red point, so you can find it.
- **A cleared room lights itself,** and stays lit. Finding the chest and the way out is never a hunt in the dark.
- **Eight fight rooms** to begin with, each one idea: one candle in the middle; a ring of them; a lit half and a dark half; a long black aisle between shelves; a fallen chandelier that lights as one; a crowded corner; two rooms joined by a neck; a room already bright that the foes put out.

**The difference in one line each:** in the crypt you use the room's shape, in the graveyard you use up your cover, in the cellars you choose what is seen.

### Enemies

Already in the game, by adding this place to their `biomes`: **Cinder Rod** (lights candles), **Rime Crook** (puts them out), **Storm Fork, Crypt Mite, Splinter**.

New, each a living staff in a folder of its own:

| Enemy | What it does | Cards | The choice |
| --- | --- | --- | --- |
| **Taper Staff** | A staff with a burning candle for a head. Carries its own light | `fire slow bolt` | It shows you its friends. Break it last? |
| **Douser** | A small brass bell on a stick. Keeps near the others and lets off a ring of water, which puts out what it reaches | `nova slow water bolt` | Break it first, or light the room twice |
| **Tallow Pail** | A bucket of tallow, thrown in lobs. Tallow is oil: any fire sets it off, and burning oil is light | `slow oil lob` | Light the floor, but do not stand on it |
| **Blinker** | Its eyes shut, and open somewhere else. Then three quick bolts | `teleport`, then `triple slow lightning bolt bolt bolt` | Watch for the eyes. In a lit room it is easy |

The Taper and the Douser come first. The other two can follow.

### Its boss: the Snuffer

A tall iron staff under a brass bell as big as a door: the candle snuffer of the tower (picture 03). Two eyes look out from under the rim.

**Its grudge.** For years it put out every light in the tower, every night, one by one. Then the wizard learned to clap. Lore line: *It put out every light, every night. Then came clapping.*

**Its intro:** "It is late." / "Somebody left you on." / "Hold still. This won't take long."

**What makes the fight its own: you fight over the light.** Its hall has eight candles. It puts them out, you light them. **Near a lit candle it is dazzled:** its stagger meter fills twice as fast. So where you light decides where you want it. No attack needs light to be dodged and no phase needs a candle lit, so a dark hall is harder but never stuck.

| Phase | Health | What happens | Attacks |
| --- | --- | --- | --- |
| **1. The Last Round** | 100 to 60% | The hall is lit. It goes from candle to candle and puts them out | **Cap:** it jumps onto the nearest lit candle, bell first, and a ring of slow water bolts goes out from there: `on_expire slow reach leap nova slow water bolt`. **Wax rain:** drops fall where rings show: `skyfall plus_three slow bolt`. **Goodnight:** a fan at you: `plus_two plus_two slow bolt` |
| **2. Lights Out** | 60 to 25% | One breath, and every candle is out. Only its eyes show. They shut, and open elsewhere | **Sparks:** rings of slow fire bolts, which light the candles they reach, so its own magic gives it away: `faster_casting faster_casting nova slow fire bolt`. **The long dark:** curling streams: `nova spiral slow void bolt`. **Cap** as before |
| **3. The Last Candle** | 25 to 0% | It has kept every flame under its bell, and the hall's candles will not take. It glows from inside, settles in the middle, and the bell lifts | **The lamp:** one great beam turning round it like a lighthouse's, the hall's only light: `heavy heavy bigger orbit fire beam`. **Wax rain** between its turns |

**Its end.** The bell tips, every flame goes home at once, and the hall is gold from wall to wall. It stays where it fell, with one small candle lit beside it. Nobody puts that one out.

Every list was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested. Numbers to start from: 1,100 health and 0.7 of that more for each extra player, and the general attack turns the Last Mourner uses.

### What it borrows at first

- **The crypt's special rooms** (shop, Spellmerger, fountain, treasure, puzzles, secrets, seams, walkways), through `MapRules.borrows`, as the graveyard does. They keep their own light.
- **The Bound Three** in its lair, by listing the place.
- **The crypt's music and ambience** (the same files), until it has its own.
- **The level's id** stays `lower_vaults`, because the unlock flag `world_lower_vaults` and saves use it. Only its rules and its shown name change.

### New engine work

| Piece | What is there | What it needs |
| --- | --- | --- |
| **A dark room** | the hub's dark, for the hub alone; eyes drawn over the dark (`Face.lift_eyes`); a room's own light (`RoomBase.ambient`, `shade`) | the same for any room, its light following how many of its candles burn; rooms not yet visited drawn black, not dimmed. Drawn only |
| **With "Dynamic lighting" off** | the hub falls back to a black veil with eyes over it | the same veil, with a hole round each candle and wizard |
| **An attack that seeks a prop** | attacks aim at wizards | an attack may name a prop's kind and state ("the nearest lit candle") |
| **Dazzled near a light** | the stagger meter; its rates by kind of body | a factor while a prop in a named state is near |
| **A phase that sets props** | phases change staffs, looks and adds | a phase may put a room's props of a kind in a state ("all out") |

The candle is nearly all data: a prop's states already change by the element that hits it, by a clock and by a body walking into its area. New is only that the last may ask for a wizard. The last three rows are general data, for any enemy.

**To be measured:** a golden room holds some ten lights and their flicker. That is the web build's risk, so step CC1 measures it before any room is drawn.

### The steps

| Step | What | Needs |
| --- | --- | --- |
| **CC1** | The dark room and one candle, in a test room. Its cost on the web. **You try it here, before any room is drawn** | nothing |
| **CC2** | The grounds, candles, shelves and the other props | choice 1 |
| **CC3** | Taper Staff and Douser | nothing |
| **CC4** | Eight fight rooms, a rest and a boss hall; the third level points at them | CC1, CC2, CC3 |
| **CC5** | The Snuffer's body and look, for you to review alone | choice 4 |
| **CC6** | The three general pieces for bosses (seek a prop, dazzled, set props) | CC2 |
| **CC7** | The fight, its entrance, its intro and its end | CC4, CC5, CC6 |
| **CC8** | Music, sounds, ambience; docs/STORY.md | CC7 |
| **CC9** | A playtest and tuning with you; the benchmark | CC8 |
| Later | Tallow Pail, Blinker, special rooms of its own | CC4 |

**Side by side:** CC1, CC2, CC3 and CC5 at once, then CC4 and CC6, then CC7 to CC9 in turn. The place and its boss are two halves: until the Snuffer is ready, the Old Broom can list the place.

## The last boss: the Favourite (a sketch)

**Who.** docs/STORY.md already names it: the wizard's current staff, polished and smug. It was never dropped. That is the whole quarrel.

**Where.** The last gate stands in the Vaults and brings every standing wizard, wherever they are (decision 14). Behind it is the hoist ("Why the way home leads down"). It rises up the shaft with everyone on it, past the Landing and the Runekeeper, who does not look up, and stops at the tower's floor. The arena is that floor, round the hole you were all dropped through. The wizard is there from the knees down, busy with something else.

**What makes the fight its own.** It has whatever you have, but newer.

1. **Showing off.** It fights with the starter builds, one after another, each played perfectly. You know every one of them.
2. **"I have that one too."** It casts one staff of each player's own, in turn, with that player's cards and an extra shine. Its damage is set by the fight and not by your build, so a strong run is not punished.
3. **Scratched.** Its polish is gone, and it throws everything at once and badly, as you did in your first room.

**How it ends.** As written: the wizard picks one of you up, says "Huh. Still works.", and drops the Favourite down the hole. The next run starts at the bottom of that hole, which is why there is always a next run. I would let the wizard pick whoever stands nearest: no vote, and nobody waits.

**What it needs, beyond art:** a boss that casts from a player's list of cards, and a limit on what such a list may do. That limit is the hard part, and gets a plan of its own.

## Why the way home leads down

Home is up, and you can see its light. The Graveyard is below. Three answers that fit the canon:

- **A. The hoist (recommended).** The shaft is too long to climb. Whoever dug the Vaults left a hoist there, the only way up. A hoist needs its weights, and they hang at the ends of their chains, one in every place of the world, the Vaults' own included. Each boss has found a use for one and will not give it up. Free them all and the hoist can rise. *Why:* it is what the game already does. The last gate stands in the first place, opens when every boss is down, and takes everyone. It holds for any number of places, in any order (choice 6 says how a world of two ends). And it is dry: *what goes up needs something heavy to go down.*
- **B. The stairs start at the bottom.** There is a stair to the tower, and as with any stair, you begin at its foot. *Against:* then the last gate should stand in the deepest place, not in the Vaults.
- **C. Down goes round.** The rooms are not the same twice, so fall far enough and you land on the tower's roof. *Against:* funny, but it makes the light you can see from the Vaults a lie.

With A, one line in the canon is enough: *The way up is the diggers' hoist, in the Vaults. It has a weight in every place down here, and somebody is sitting on each.*

## What the pictures staged

The running game drew them, from a throwaway copy: the ground, light, eyes, shots, warnings and HUD are the engine's. A script drew the first-draft art, placed the foes and told them when to cast. It is in `mock_source/` on that branch.

| Picture | Shows | Faked |
| --- | --- | --- |
| `01_cellars_dark.png` | A dark room with one candle lit, seven foes in it | which candle is lit |
| `02_cellars_lit.png` | The same room with every candle lit, and a Taper and a Douser | the room's light, set by hand |
| `03_the_snuffer.png` | The Snuffer between the lit half of its hall and the dark one, two players | it stands still; no phase is built |
| `04_glass_store.png` | The Glass Store: a frost beam meets a mirror | the way on from the mirror, a second caster's warning lane |
| `05_compost.png` | The Compost: fire meets a thicket | the thicket does not burn yet |
