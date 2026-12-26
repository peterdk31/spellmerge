# The wizard's castle

**Status, 2026-12-26: designed, not built as a place.** The place, its turn as the last one and dark rooms full of eyes are the owner's ideas ([third-place.md](third-place.md)). On 2026-12-24 the owner chose a fifth place in the world, joined as the gardens are. This page now holds two looks, six fight rooms, the way in, new enemies, the length and the steps. The open questions are at the end.

> "We need a beach/jungle for one biome. And then the castle gardens. And the the castle where the wizard who dropped us lives." (the owner, 2026-12-23)

**Built already,** each alone in the developer menu: the dark test room (`castle_trial`), the pair ([boss-duo.md](boss-duo.md)), the Lightning Rod and its roof ([boss-lightning-rod.md](boss-lightning-rod.md)), and the Favourite in the wizard's room ([boss-favourite.md](boss-favourite.md)). **Not built:** the halls, the enemies, the Snuffer, the ending, and the castle's place in the world.

The pictures are on the branch `shots/claude/castle-design` (not for merging). What they fake is in the last section.

| Picture | Shows |
| --- | --- |
| `01_A_wax_few_candles.png`, `02_A_wax_all_lit.png` | look A, few candles and all lit |
| `03_B_floor_few_candles.png`, `04_B_floor_all_lit.png` | look B, the same |
| `05_kitchen_one_candle.png`, `06_kitchen_all_lit.png` | the Kitchen |
| `07_post_room.png` | the Post Room |
| `08_front_door.png` | the way in from the gardens |
| `09_the_enemies.png` | five new enemies under six of today's, and all of them in black |

The first plan's pictures, on `shots/claude/castle-plan`, are out of date.

## What it is

**A wizard's house at night, seen from the floor.** The wizard is about 190 units tall and you are 30. The wizard has lived here for four hundred years and has never once looked down.

| Place | What you play with |
| --- | --- |
| Vaults | the room's shape |
| Graveyard | cover that you use up |
| Beach and jungle | cover that grows back, and a floor that moves |
| Gardens | where you stand decides what your spell is |
| **Castle** | **what you can see** |

## The look

| | A. Four hundred years of wax | B. The floor nobody looks at |
| --- | --- | --- |
| **The idea** | The wizard puts each new candle on top of the old one. The wax has run over the carpet, the walls and the furniture, in the colour of every age | Everything is the wizard's size. Chequered marble under thick dust, with one clean path swept by a hem. Glasses, a key, letters, a watch and a sock lie where they fell |
| **What moves or watches** | A heap of wax as big as a boss, with an old staff stuck in it. Its eyes open when its candles are lit | The wizard walks past behind the arches with a candle, seen only up to the chest. Somebody lives in the cup, and somebody in the slipper. In the portraits the old staffs are painted over, but their eyes still look out |
| **Lights in the test room** | 9 | 8, three of them the wizard's own candle |
| **Layers** | one painted floor picture, the candles and things on it | the same |

**The owner picked "B, with A's wax room"** (2026-12-26). B is funnier, it tells the story in every room, and its floor is calmer, so shots show better. A is warmer, but a whole place of wax would look the same in every room.

**What each costs: the same.** One player and no foes, drawn in the web's way by the processor alone: a frame took 20.1 to 22.1 ms in A and 20.6 to 22.3 ms in B, with 17 draw calls in each. These numbers only compare A with B. They are from another day than the candles' numbers further down, so do not compare the two. **Not measured:** a graphics card, a web build, four players.

**What the build must add to the pictures:**

- **The castle's own colours:** candle gold and deep red on near-black, warm against black. Cold windows are only small accents. The pictures of B are still too grey and blue, and the marble must get warmer.
- **The floor leads you.** In the pictures it is a little even. A worn strip of red carpet, the swept path, footprints, spills and crumbs lead from one door to the next.
- **Large, clear shadows,** from candles, from the wizard and from whatever moves. The owner likes the levels much better with them.
- **Dust and footprints may not look like a pool or a warning.** They get no bright edge, no ring and no colour of a spell.
- **One rule for the wizard's things: what stands up stops you, and what lies flat does not.** The cup, the slipper, books and candlesticks stand as high as you. They stop bodies and shots, and throw a shadow. Letters, the key, the glasses and the sock lie flat. You walk over them, shots fly over them, and they throw none.
- **Somebody lives in a few of them,** at most one in a room and not in every room. The cup could hold somebody who only talks, the slipper a chest. One slipper in the whole castle could be an ambush, and its eyes would show over the dark like any foe's.

**The wizard's walk.** It happens seldom, and slowly.

1. You feel the steps first: dust falls, and the flames lean.
2. The candle's light comes, with a long shadow that crosses the floor ahead of the wizard.
3. The wizard passes behind the arches, and never notices you.

It is only drawn, and no rule reads it. The walk's candle may not hide a shot or a warning.

**Rules the pictures taught:**

- **Only what can hurt you has eyes over the dark.** The eyes of the pot, the portraits and the cup show only in light. Otherwise you would dodge the furniture.
- **Few flames, and small ones.** In the first try there were too many, and the shots drowned in them.
- **The light is nearly white,** a little warm. A first try with orange light drowned every other colour.
- **Big things must not flash white when they are hit.** The heap of wax did, and it hid everything round it.
- **How dark a room is stays one number** (`RoomBase.ambient`, 0.012 now), so it is easy to change. The owner picked "Black, as in the pictures" (2026-12-26), for about half of the rooms.

## Your light

Built in the dark test room (CS1).

**The rule in one sentence: a hall starts black, and every candle you light is a piece of the room you win back.**

### What you see in the dark

| In the dark | Shown? |
| --- | --- |
| **Eyes,** a foe's and a player's | always, at full brightness, unless a wall, pillar or shelf stands in front |
| **Shots,** everybody's | always. They glow, and light the floor they fly over |
| **Warnings:** lanes, rings, marks on the floor | always, at full brightness |
| **You:** your ring in your colour, and a small light round you | always |
| **What to pick up,** and the doors | always |
| Bodies, pillars, tables, the floor | only in light |

So you always see **what can hurt you**. What the dark hides is which foe it is, and what stands between you.

### The candles

| What touches a candle | If it is out | If it is lit |
| --- | --- | --- |
| **Fire,** anybody's | lights it | nothing |
| **A player who walks up to it** | lights it | nothing |
| **Frost or water,** anybody's | nothing | puts it out |
| **Void,** anybody's | nothing | puts it out |

- **No card is needed.** Walking up is enough, and it costs no time. Fire just lets you do it from a distance.
- **Walking up means stepping close, on your feet.** A player who already stands there when the candle goes out must step away and back. A downed player lights nothing.
- **The castle's staffs put them out:** the Feather Duster and the Snuffer, with void spells, and the Snow Globe, with frost. Your own void spells do it too.
- **One candle by the door you came in by is lit** when you enter, so no room starts at nothing.
- **When the room is won, every candle lights by itself.** You never search a black room for the way out.
- **Light fades in and out** over about half a second. It never jumps.

### Is it fair?

- **The dark is only drawn.** No rule reads it. The foes see you just as well in light and dark, and so do homing shots. So light helps you, and never them.
- **No hidden harm.** Rooms that start black have no pits, no spikes and nothing that hurts without a warning.
- **Every foe in a dark room has open eyes.** A test holds it for each foe the castle may send, today's too.
- **Pillars and tables** show faintly in your own small light, so you do not walk into them blind.
- **Not every room is dark.** Three of the six fight rooms start black. The front hall, the rest room, the Snuffer's room and the last fight start lit.

### Four players, and players who see colours differently

- **Four players** means four small lights and four pairs of hands. Your ring keeps your player colour over the dark. In the hub's dark all eyes stay plain white, as you decided on 2026-12-04; there nobody is in a fight.
- **Nothing is told by colour alone.** Foes have angry brows and no ring, players a ring and no brows. A lane has a dotted edge and an arrow. A lit candle has a flame, an unlit one has none.
- **A setting, "Brighter dark halls", off or on.** On, it shows the whole room faintly. It is each machine's own choice, also online, because nothing in the game reads the dark.

### How it is drawn

All of it is built and in the dark test room.

| Piece | As built |
| --- | --- |
| How dark a room is | a number on each room (`RoomBase.ambient`, `shade`). The hub's dark uses 0.012, picture 01 too |
| A candle that lights and goes out | the hall candle's own states: fire or a player walking up lights it; frost, water or void puts it out |
| Eyes, rings in each player's colour, and landing warnings over the dark | `gameplay/feel/dark_halls.gd` |
| Small foes' lanes | always shown in a dark hall, whatever the setting says |
| Your small light | every wizard carries one (`carried_lights.gd`) |
| Pillars that throw a shade | the light has it, 32 at most in view |

**Both renderers.** On a graphics card the light is worked out there. On the web and on OpenGL the processor does it, and is made to look the same. The castle should need no new shader.

**What it costs.** The same hall with four players, once with 1 candle lit and once with 10, in turns, three times. This was the web's way of drawing, on a 4-core machine with no graphics card.

| | 1 candle | 10 candles |
| --- | --- | --- |
| a whole frame, middle value | 8.8 to 9.3 ms | 9.2 to 10.2 ms |

So nine more lit candles cost 0.4 to 1.4 ms a frame there, with the drawing also done by the processor. **Not measured:** a real graphics card and a web build. The rule: at most 12 candles in a room.

### What I would not do

| Other idea | Why not |
| --- | --- |
| Foes that lose sight of you in the dark | The AI would have to read the light, and then light must be the same on every machine. It would also make lighting candles a mistake |
| A torch that one player carries | One player would do a job instead of casting, and the others would wait on them |
| Candles that burn down | It hurries you, and a dark room is slow and careful play |
| Dark in every room | It stops being special after three rooms |

## Enemies

These staffs were never thrown out. They still have a job in the house. In picture 09 they stand under today's, at the same scale, and once more in black. Each is a staff first: a shaft with one big thing on top, so it is known by its shape alone.

Cost is how much of a fight's budget one takes. Costs, healths and cards are guesses to start from; none has been played.

| Enemy | Cost, health | Its one trick | Cards | Your choice |
| --- | --- | --- | --- | --- |
| **Candelabra** | 4, 20 | Its three flames are its shots. It throws all three, and then it is dark and helpless until they burn again | `plus_two fire slow bolt` | It is the best lamp in the room. Break it now, or let it light your candles first |
| **Feather Duster** | 3, 14 | Whirls from candle to candle and puts them out | `void pulse` | Guard the light, or hunt it down |
| **Door Knocker** | 4, 28 | Knocks three times on the floor, each ring wider than the last. Then it waits for an answer | `bigger pulse`, three in a row | Step back three times, and hit it while it waits |
| **Latchkey** | 3, 16 | Runs straight at you along a lane you can see. If you step aside, it sticks in the wall like a key in a lock | `heavy dash` | Stand with something hard behind you, and move late |
| **Snow Globe.** The big one | 5, 34 | Shakes itself, and snow falls where you stand | `bigger frost lob` | It is slow. Reach it, or keep your candles away from the snow |

- **What changed from the first draft:** the Candlestick got three arms and a reason to be watched. The Polished Cane went, since the boss Cane stands at the door and Rime Crook has the same shape. The Halberd went too: it was a weapon and not a wizard's staff. The Latchkey takes over its long lane.
- **They are bigger than today's,** about 70 units tall against 50. In a room with things of the wizard's size, small ones got lost.
- **From today's game,** by adding the place to their list: Cinder Rod (it lights candles by accident), Rime Crook (it puts them out), Grave Lantern (another lamp).
- **Two small pieces of AI are new:** going for the nearest lit candle (the Feather Duster, and the Snuffer too), and sticking in a wall after a run (the Latchkey).
- If five is too much, the Snow Globe is the one to leave for later.

## The way in, and the front door

**The way in** (picture 08). The path from the gardens ends at a door so big that its top is out of the picture. By the step lie a doormat that says GO AWAY and the wizard's boots. The staffs do not use the door: they go in by **the cat flap**. It is shut until every boss outside the castle is down. Then it swings up, warm light falls down the steps, and two black shapes stand in it: a crutch and a cane.

This is outdoors, in the gardens' night. It is not a dark hall.

**The front hall: two at once.** The two are the Crutch and the Cane (the owner's pick of 2026-12-24; [boss-duo.md](boss-duo.md)): *The day the leg healed, the wizard danced all night. They watched from the umbrella stand.* So the hall holds that umbrella stand, as high as a tree, and the four pillars their fight needs. It is fully lit.

## The mini boss: the Snuffer

Lore line: *It put out every light, every night. Then came clapping.*

The wizard learned to clap the lights out, and dropped it. It came back in through a window. It still does its evening round, because nobody told it to stop.

**The room is the round:** twelve candles in a ring, all lit. Its look is the owner's pick, the brass Dead Lantern ([BOSS-DESIGN.md](../BOSS-DESIGN.md)). It is not built.

| Part | What happens |
| --- | --- |
| **The round** | It goes from candle to candle. It lowers its cap over one, waits a moment, and the light is gone |
| **When it is caught** | While it stands over a candle it cannot turn. That is your opening |
| **Attacks** | **Puff,** a wide ring of void, `bigger void pulse`: it hurts, and puts out what it touches. **Smoke,** `nova void slow bolt`. **Cap,** a slow slam, `bigger heavy hammer` |
| **All dark** | With no candle lit it grows bold: it leaves the round and hunts you, and only its two pink eyes show. **Light any candle and it goes straight back to work** |

So every candle is a leash. Nothing is lost for good, and you always know what to do. **Alone,** it waits a little longer over each candle. **With four,** it does not go faster; it has more health.

Health to start from: 150, about 40 seconds of fight ([mini-bosses.md](mini-bosses.md)). As for every mini boss, only its name and its line show before the fight, and you may walk past its room.

## The boss on the roof: the Lightning Rod

A full boss, and it must be beaten (the owner, 2026-12-24). It is built with its roof: [boss-lightning-rod.md](boss-lightning-rod.md). It is the one time you go outside again, just before the end.

## The last boss: the Favourite

Lore line: *The wizard's current staff. Never dropped. Not once.*

It is everything you are not: new, polished, and wanted. Its intro: "You came up through the carpet. It was a good carpet." "I have never been dropped. Not once." "Quietly, please. We are working." It is built in the wizard's room, and [boss-favourite.md](boss-favourite.md) says how it fights, how it casts your cards and what limits a copy. That page replaces the plan that stood here.

**Its end.** It drops, and lies there. It is the first time it has been on a floor. Then the ending comes, below.

## Rooms and the order

**Thirteen rooms, six of them fights.** That is the smallest castle I would build. The other places have 20 to 28 rooms each.

| Order | Rooms | Must be beaten |
| --- | --- | --- |
| 1 | **The front hall:** the Crutch and the Cane | yes |
| 2 | Three fight rooms | yes |
| 3 | **The Snuffer's round,** off the way | no, you may walk past |
| 4 | Three fight rooms, and a shop off the way | the fights, yes |
| 5 | **The stairs,** and then **the roof** (two rooms): the Lightning Rod | yes |
| 6 | **The Broom Cupboard,** the rest room. One hook on its wall is empty and has a name under it. It is the Old Broom's | |
| 7 | **The wizard's room:** the Favourite | yes |

The shop is borrowed from the crypt, as in the other places, and is lit.

**The six fight rooms,** each with something large that moves or watches:

| Room | Starts | Its idea | What moves or watches |
| --- | --- | --- | --- |
| **The Kitchen** (pictures 05, 06) | lit by its own fire | Four hundred years of washing-up. Leaning towers of plates are your cover. The tap drips drops as big as you, and they put candles out | A pot that has boiled since before anybody remembers. It has eyes, and it follows you with them. Its soup has run across the floor |
| **The Post Room** (picture 07) | black | A wall of parcels, and a landslide of letters nobody opened. New staffs look out of the open boxes, and they are not impressed. In the middle lies a box of straw with four empty places in it. They are shaped like you | The new staffs' eyes. Now and then one more letter comes down the slide |
| **The Wax Room** (pictures 01, 02) | black | Look A in one room. Ledges of old wax to walk round | The old staff in the heap wakes as you light its candles |
| **The Corridor** (pictures 03, 04) | black | A long floor of dust with one clean path | The wizard walks past behind the arches, and the candle lights the room for as long as that takes |
| **Under the Table** | lit | The table's legs are your pillars, and the cloth hangs down all round | A giant hand feels about for a dropped spoon. It hurts nobody |
| **The Library** | lit | Shelves make lanes, and books have fallen across them | A cat asleep on the top shelf. Its tail hangs down and swings |

The wizard and the hand are only drawn, like the wizard at the desk. No rule reads them.

**How small can it be?** The game's own generator was asked for a five-place world with a small last place, eight worlds for each size. The gardens' rooms stood in for the castle's.

| Fight rooms in the last place | Worlds made |
| --- | --- |
| 8 | 8 of 8 |
| **6** | **8 of 8** |
| 4 | 1 of 8 |

So six fits as the game is now, and four would need changes. In six rooms you meet each new enemy at least twice, and no room comes back.

## How long a run gets

| Part | Minutes |
| --- | --- |
| Six fight rooms, everything included | about 3.5 |
| The pair | 1 to 2.3 |
| The Lightning Rod | 1 to 1.9 |
| The Snuffer, if you go there | 0.7 (planned) |
| The Favourite | 1.5 to 2.3 |
| **The castle adds** | **about 8 to 11** |

| Computer players' runs | Four places, measured | With the castle, worked out |
| --- | --- | --- |
| exploring | 49 to 70 min | 57 to 81 min |
| the straight way | 29 min | 37 to 40 min |

People will need longer than computer players. A castle as big as the gardens would have 12 to 19 fight rooms, and add 4 to 8 minutes more. **If runs are too long already, take rooms from the other four places and not from the castle:** one fight room less in each saves about as much as four of the castle's six.

## The castle's place in the world

- **It is the fifth place,** and always the last. It hangs on the gardens in every layout, and has no hidden ways ([third-place.md](third-place.md), "The castle is last in every layout").
- **Its cat flap opens when the four bosses outside are down.** Until then the castle is not laid at all.
- **Inside, the door of the wizard's room opens when the pair and the Lightning Rod are down.** It is an ordinary boss door. It is not the last gate.

## The last gate and the ending

**The last gate opens where the last boss fell** (the owner, 2026-12-25). The older plan made it the door of the wizard's room instead. Both cannot be true.

**My answer: keep the newer rule, with no exception for the castle.** The Favourite is always the last boss to fall, since its door waits for all the others. So the last gate always opens in the wizard's room. **It is the hole in the floor there,** the one you all fell through. As the Favourite falls, the boards round it tear up, and the way out is open.

- There is one gate, one hole and one rule. The code must still learn that the castle has three bosses (CS8b): today it would count only the first.
- After your first win, when the wizard fights too, the last boss to fall is the wizard. The hole opens then instead.
- This room needs its own picture of the torn hole, seen from above.
- In a run without the castle the gate opens as it does today.
- [wizard-boss.md](wizard-boss.md) still calls the door to the Favourite the last gate, in two places. With a yes to question C they change. Its own end, a jump down the hole, already fits.

**The wizard's room** is built: a desk, a bed, too many books, a stand of new staffs, and in the middle of the carpet the hole you fell through. The hole is the one pit in the castle, and the room is always lit. Falling in costs what every pit costs. The boss flies over it.

**Until your first win, the wizard never fights, never turns round and never notices** (question 2 below). Nothing you cast touches wizard, desk or bed. A shot near the desk may turn a page.

**The ending, as [STORY.md](../STORY.md) has it:**

1. The Favourite drops to the floor. Three seconds later the wizard, still writing, feels for it with one hand, and finds **the player who did the most damage in the run** (the owner, 2026-12-24; equal counts go to the lower seat).
2. The wizard looks at you. "Huh. Still works."
3. The wizard drops the Favourite down the hole.
4. The credits roll over it falling. The next run starts at the bottom of the same hole.

- **No vote, and nobody waits.** With a tie, the lowest seat. The others stand round the desk as the picture closes.
- **If all are down** when the Favourite falls (in a run without the wizard's own fight), the run is still won, and the wizard still picks up whoever did the most damage.

## Light and sound

- **Light.** Warm candles against blue night. When the last candle of a hall is lit, it is the prettiest room in the run. That is the reward.
- **Moving things.** Flames lean when a shot passes, wax drips, smoke rises from a candle just put out, dust stirs where somebody runs.
- **Music.** Written as a score and made by the game's own tool. One soft harpsichord line in a black hall, and one more instrument for each few candles lit.
- **Sounds,** from the game's own sound recipes: a match, a puff, steps on stone and in dust, a drip, a pot that mutters.

Nothing comes from other files or other games.

## The steps

**About 13 sessions are left.** Done already: CS1 (the dark test room), CS6 and CS7 (the Favourite, the wizard's look and the copied cards), the pair, and the Lightning Rod. The numbers are kept, since other pages name them.

| Step | What | Sessions | Needs |
| --- | --- | --- | --- |
| **CS2** | The first two rooms as they will look, the Corridor with the wizard's walk and the Kitchen, to play alone: the warm colours, the shadows, the rule for things. Measured on the web, with four players | 2 | nothing |
| **CS3** | The enemies: art, attacks, the two pieces of AI | 2 | your yes to picture 09 |
| **CS4** | The other four fight rooms, the Broom Cupboard, the stairs; tests for open eyes and no pits; eyes, rings and landing warnings eased at a dark hall's edge (below) | 2 | CS2, CS3 |
| **CS5** | The Snuffer: body, room, fight | 1 | CS3 |
| **CS8a** | The front door, the cat flap and the front hall | 1 | CS2 |
| **CS8b** | The castle in the world: always last, on the gardens, its door shut until the four are down, three bosses in one place, a line of rooms in this order. Counted over many worlds | 2 | CS4, CS5, CS8a. **The rules are built** (2026-12-26), tried with borrowed rooms in the run `last_place_trial`; left: the castle's own rooms in its list, and the place in the players' run |
| **CS9** | The ending: the hole tears open, the wizard picks one up, the credits | 1 | CS8b |
| **CS10** | Music and sounds; [STORY.md](../STORY.md) | 1 | CS9 |
| **CS11** | A playtest with you, alone and with four; the benchmark | 1 | CS10 |

CS2 and CS3 can run side by side, and so can CS4, CS5 and CS8a.

**The hard one is CS8b.** Today a place has one boss: the joins take the first boss's room they find (`WorldJoins.begin`), and only one line of a place's table may stand at the end of the way. The castle has three bosses, in a fixed order. As it is, the last gate would open when the pair fell. The world must learn to wait for all three, and the wizard's door for the first two.

**Built, 2026-12-26** (`WorldRules.last_level`, `MapRules.way_kinds`, `KindRule.foes`, `WorldBosses`; gameplay/run/README.md): the run's file says which place is last, the order of its rooms and who each boss is, and no code names the castle. Tried in the developer menu's `last_place_trial`: the four places of today and a last one of 13 rooms in the crypt's halls. The castle's place is then its list in `crypt.tres`. `last_ending = &"own"` is the switch CS9 fills (`Flow._own_ending`); until then the last gate opens.

**For CS4, from CS1's test room.** CS1 is one room alone. Where a dark hall shares a map with lit rooms (`gameplay/feel/dark_halls.gd`):

- The eyes and the players' rings over the dark go on and off at once at the hall's edge. They must fade.
- The landing warnings are raised over the dark in the whole world while a player of this machine stands in a dark hall. With a split screen, a lit room then shows them over its bodies too. They must be raised only in the hall.

## Open questions for the owner

| | Question | I would |
| --- | --- | --- |
| A | Which look: wax everywhere, or the floor nobody looks at? | **Answered, 2026-12-26: "B, with A's wax room".** |
| B | Is a small castle right: six fight rooms and three bosses, 8 to 11 minutes? | **Yes.** It is the end of a long run |
| C | Is the last gate the hole in the wizard's floor, torn open as the Favourite falls? | **Yes** |
| D | The five new enemies: all of them? | **Yes,** and the Snow Globe last |

**The first plan's questions,** from 2026-12-24. All are settled. 1 is settled by your pick of the King, 4 is built as written, and 6 is built: the whole wizard, seen from behind.

| # | Question | I would |
| --- | --- | --- |
| 1 | You said the bosses are thrown-out staffs. The Favourite is the one that was **never dropped**. May it be the exception? | **Yes.** It is thrown out too, in the last second of the game, because you beat it. That makes it the end of your rule and not a break of it. |
| 2 | An older plan ([M2](M2-living-staffs.md)) has the **wizard as the very last boss,** casting with the Favourite. Is the wizard now never fought? | **Answered, 2026-12-24: "After the first win".** Your first win ends as written here, and he notices nothing. In a run after that, he can be fought as the very last boss, after the Favourite. His fight is designed with the owner in [wizard-boss.md](wizard-boss.md) (2026-12-26; in a run with him, the run is won only when he falls); it comes after CS9, and the ending above is made so that it can go on into it |
| 3 | How dark is a dark hall: **black,** with only eyes, shots and warnings, or **dim**? | **Answered, 2026-12-26: "Black, as in the pictures".** A setting makes it brighter for those who want it |
| 4 | Warning lanes of small foes are **off** today unless a player turns them on. In a black hall, always show them? | **Yes, in the dark only.** Without them you would be hit by something you had no way to see |
| 5 | In the ending the wizard picks up **whoever stands nearest the desk.** Is that right, or should it be the one who did the most? | **Answered, 2026-12-24: "Whoever did the most damage".** |
| 6 | Do we see the **whole wizard** from behind, or only a hat over the desk? | **The whole wizard,** never turning until the end. A hand must hold out the new cards and pick you up |

## What was checked, and what the pictures staged

- **The rooms and both looks** are real rooms in the running game, with today's foes really casting. They were a throwaway copy: nothing of them is in the game. Their sources are beside the pictures.
- **The size and the length:** the table of worlds made is measured. The castle's minutes are worked out from computer players' measured times: the bosses' own, and a fight room's from the other places. The Snuffer's is a plan.
- **The renderers:** all pictures were drawn with OpenGL only. CS2 must look at the other one.

| Picture | Faked |
| --- | --- |
| 01 to 07 | A script placed the foes and chose which candles were lit. The foes are today's, since the new ones are not built. The wizard, the pot, the new staffs and everything else that should move stands still, painted on the floor picture |
| 08 | the pair in the flap are two black shapes, painted. The door does not open |
| 09 | put together by a script: today's foes are cut out of the running game, some in the middle of an attack. The new ones are drawings, and none of them moves |
