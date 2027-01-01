# The wizard's castle

**Status, 2026-12-27: in every world run, as its fifth place and always the last** (CS8c, below). Once somebody in the party has beaten the Favourite, the wizard himself is the run's last boss ([wizard-boss.md](wizard-boss.md)). Computer players have played it through (CS11, "How hard it is"); what is left is a playtest with the owner. The place, its turn as the last one and dark rooms full of eyes are the owner's ideas ([third-place.md](third-place.md)). On 2026-12-24 the owner chose a fifth place in the world, joined as the gardens are. This page holds two looks, six fight rooms, the way in, new enemies, the length and the steps. The owner has answered every question of the design; the answers are at the end.

> "We need a beach/jungle for one biome. And then the castle gardens. And the the castle where the wizard who dropped us lives." (the owner, 2026-12-23)

**Built,** each alone in the developer menu too: the halls and lit rooms, the five enemies, the pair ([boss-duo.md](boss-duo.md)), the Snuffer in its round (below), the Lightning Rod and its roof ([boss-lightning-rod.md](boss-lightning-rod.md)), the Favourite in the wizard's room ([boss-favourite.md](boss-favourite.md)) and the ending.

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

### Who lives in the cup

The owner, 2026-12-26: "A small character", then "A different one each time", "In a cup you fought around". **Built 2026-12-26** (CS12; [content/lodgers](../../content/lodgers/README.md)).

- **Three of them, one a run, by its seed:** the Stirrer, the Honey Dipper and the Match, each something the wizard threw away. A fourth is a new folder and nothing else.
- **Where:** in a cup of a room you fight in (the Corridor's or the Kitchen's), one of them by the seed. Never in a boss's room, and never in or beside a room where somebody else talks (the Magician, a caged folk).
- **When:** it hides as long as the fight goes on. Once the room is won, two eyes open in the cup, then it peeks. Near somebody it climbs out, greets, talks a while and gives; it ducks from a shot, a blast or somebody who runs at it; when everybody leaves it says goodbye and sinks back. It has no body and stops nothing.
- **What it gives:** each player their own small parcel with a pick of two, as they come near. Nobody waits.
- **Try one:** `stirrer_trial`, `dipper_trial`, `match_trial` in the developer menu's Tools.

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
- **All five are wanted** (the owner, 2026-12-26). The Snow Globe is built last.

## The way in, and the front door

**The way in** (picture 08). The path from the gardens ends at a door so big that its top is out of the picture. By the step lie a doormat that says GO AWAY and the wizard's boots. The staffs do not use the door: they go in by **the cat flap**. It is shut until every boss outside the castle is down. Then it swings up, warm light falls down the steps, and two black shapes stand in it: a crutch and a cane.

This is outdoors, in the gardens' night. It is not a dark hall.

**The front hall: two at once.** The two are the Crutch and the Cane (the owner's pick of 2026-12-24; [boss-duo.md](boss-duo.md)): *The day the leg healed, the wizard danced all night. They watched from the umbrella stand.* So the hall holds that umbrella stand, as high as a tree, and the four pillars their fight needs. It is fully lit.

## The mini boss: the Snuffer

Lore line: *It put out every light, every night. Then came clapping.*

The wizard learned to clap the lights out, and dropped it. It came back in through a window. It still does its evening round, because nobody told it to stop.

**The room is the round:** twelve candles in a ring, all lit. Its look is the owner's pick, the brass Dead Lantern ([BOSS-DESIGN.md](../BOSS-DESIGN.md)), drawn anew as a bowed lamp-post (below).

| Part | What happens |
| --- | --- |
| **The round** | It goes from candle to candle. It lowers its cap over one, waits a moment, and the light is gone |
| **When it is caught** | While it stands over a candle it cannot turn. That is your opening |
| **Attacks** | **Puff,** a wide ring of void, `bigger void pulse`: it hurts, and puts out what it touches. **Smoke,** `nova void slow bolt`. **Cap,** a slow slam, `bigger heavy hammer` |
| **All dark** | With no candle lit it grows bold: it leaves the round and hunts you, and only its two pink eyes show. **Light any candle and it goes straight back to work** |

So every candle is a leash. Nothing is lost for good, and you always know what to do. **Alone,** it waits a little longer over each candle. **With four,** it does not go faster; it has more health.

As for every mini boss, only its name and its line show before the fight, and you may walk past its room.

### As built (2026-12-26)

`content/bosses/snuffer/`, its room `content/rooms/castle/castle_round/`, its trial run `snuffer_trial` (developer menu, Tools, Trial runs).

- **Its look: the Bowed Lamp** (the owner's pick of three). An iron post in six lengths, bowed over with waiting, a ring at its foot that scrapes over the marble at every step, and a brass hood over a black flame of a head. It sags as it waits, straightens as it lifts its hood, and whips over as it slams. Six moving lengths and not a stiff pole: that is where the weight comes from (`BowedBody`, `BowedPart`, `CapPart`).
- **Snuffing** (`AttackPlan.snuffs`, `Snuffing`): the hood comes off, the crown of its head stands up, the hood comes down over the flame, and the light draws in under it until the whole room's shadows have turned. While the hood is down its bare head takes half as much again: the guard other bosses open too. Alone you get 0.4 s more of it at each candle (`LightSnuff.alone_adds`).
- **It leaves the last four candles it has been to for later,** lit again or not. Players light candles just by walking past, and without this it stood at one candle all fight long.
- **Cap** is three of `bigger`, not one, so the blow reaches as far as the hood is drawn to fall.
- **The second half:** the hood cracks, it works faster, and it has a **Bell** (`homing bell`, the owner's yes): hit from outside, the bell sends out a ring that hurts players too. It waits the bell out, so a player shut in alone loses one candle at most.
- **Its room is a clock without hands,** and the Snuffer is the hand. The numerals are very quiet, so that warnings read over them.
- **Its smoke** is drawn as smoke: Puff's ring is a wheel of black balls with violet rims, and Smoke's shots are the same balls, so both read as things that hit, on the dark floor and in the dark.
- **The first dark is certain** (the orchestrator, 2026-12-26: with bots all twelve never went out by its work alone, so most players would never have met the hunt). As its second half begins its hood cracks, it draws one long breath, the flames lean toward it, and they go out in a round, the hours backwards, in a second and a half. Nothing strikes meanwhile. The wicks smoke violet and take no light for 5.5 s each (the candles' state `stifled`), about four seconds from the last one out; then each wick glints, a red ember, so one sees where to go. Till then only its eyes, and the slam that lights the floor.
- **It is not dark twice running by its doing.** After a dark it puts none out till three shine again (`LightSnuff.rekindled`), and what it casts in the dark puts no candle out (`StaffBase.spares_own`). The hunt ends with the first one lit, as before.
- **All dark,** its eyes open wide and are drawn over the dark. At any candle they are small again.
- **Its death:** it goes out like a candle: its hood sinks over its head, its eyes shut, its post bows to the floor, and the hood lies there, dented. Struck down with its hood over a candle, that swings home first. The twelve light again one by one, as the hours strike.
- **It has no music of its own.**

### Harder (2026-12-29)

The owner: late bosses are too easy, above all from afar, and should hit harder. The Snuffer was quiet for a far player 95 % of the time and dead in 9 s. Now what was light comes back as something thrown:

| Attack | What it does |
| --- | --- |
| **Smoke, as it walks** | Rings of smoke, each a little turned on from the last, while its round goes on (`AttackPlan.walks`). It breathes in before every one, seen and heard, and between two of them it coughs at you: a row of smoke, its shots as far apart up close as from afar. So whoever fights it at arm's length walks out of a ring and comes back in |
| **Leaking light, and the light it took** | The candle it covers leaks rings of small flames from under the hood; as the hood lifts the rest bursts out, twice as quick. Watch which candle it goes to: they come from there (`AttackPlan.snuffs` with staffs) |
| **Cap and sparks** | The slam, and fans of sparks at whoever kept away from it |
| **Puff and cough** | Only for somebody near; in the second half not while the candles throw |
| **The wicks flare up** (second half) | Laid as the twelve go out: the dead candles throw, one hour after another round the dial, about a second each. Each wick glows first; then it throws three fans of flames across, which light what they reach, so the light comes back with the hours struck, in 12 to 15 s, while smoke comes at you from the hours the other way round (`StaffPlant.rounds`, `LightRound`). The Snuffer goes on under it |
| **The hours** (second half) | It strikes the hours at the middle of the dial: a ring of flames that turns one way and one of smoke the other. Only when the candles have done throwing, and soon after. These flames light candles too |
| **Bell** (second half) | As before, and only when the candles have done throwing: each shot that hits a bell rings it (`AttackPlan.after_stands`) |

- **Its smoke spares the candles,** but for the Puff's and the Bell's: they would all be out by the shots alone, and the round is what puts them out.
- **Its flames** are candle flames (gameplay/feel/README.md, "A candle's flame"), dark at the edge so they read on the gold floor.
- **760 health,** the second half from 75 % of it, 72 px a second. A shot takes about 10 of 100, the Puff 18, the slam 27.

**Measured with one strong wizard who stays far** (two builds, four fights; four such wizards in brackets):

| | Before | Now |
| --- | --- | --- |
| Quiet: nothing to dodge | 95 % (97) | 31 % (40) |
| Longest quiet | 8.7 s | 3.7 s, the breath as the twelve go out (6.6) |
| Between two attacks | | 0.28 s (0.18) |
| The fight | 9 s (9) | 29 s (33) |
| Health lost, bars of 100 | 0.0 | 1.0 (0.7); it swings by about one bar with so few fights |

One who dodges at arm's length (60 to 85 px off) loses about 400 health a minute, a quarter of what it was while the smoke poured; standing on the lamp itself as it leaks its light costs far more, as it should.

### Its first numbers (2026-12-26)

**Measured with bots** (`tests/bots/mini_boss_fights.gd --run=snuffer_trial --growth=2.48`), at 220 health and 65% more for each extra player. At 150 a fight took 17 to 29 s, before the first dark was added.

| Players | Fights | Middle | From, to | The first dark lasted | Downed |
| --- | --- | --- | --- | --- | --- |
| one | 8 | 44 s | 25, 87 s | 5 to 20 s | 0 |
| two | 8 | 47 s | 31, 95 s | 4 to 6 s | 0 |
| four | 8 | 40 s | 22, 72 s | 5 to 11 s | 0 |

Bots light candles only by walking past them, without meaning to, so a lone one can be long in the dark: somebody who sees what a candle does is out of it sooner. 23 of the 24 fights had one dark, and one had two.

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

The shop is lit and the castle's own, as every place's is (`castle_shop`, CS8c).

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
| exploring | 49 to 70 min | 57 to 81 min (measured: 80 min for two; below) |
| the straight way | 29 min | 37 to 40 min (measured: 28 min for four, 41 for two, 72 for one; below) |

People will need longer than computer players. A castle as big as the gardens would have 12 to 19 fight rooms, and add 4 to 8 minutes more. **If runs are too long already, take rooms from the other four places and not from the castle:** one fight room less in each saves about as much as four of the castle's six.

## The castle's place in the world

- **It is the fifth place,** and always the last. It hangs on the gardens in every layout, and has no hidden ways ([third-place.md](third-place.md), "The castle is last in every layout").
- **Its cat flap opens when the four bosses outside are down.** Until then the castle is not laid at all.
- **Inside, the door of the wizard's room opens when the pair and the Lightning Rod are down.** It is an ordinary boss door.

## The ending: "He picks one of you up"

**A run with the castle has no last gate** (the owner, 2026-12-26). The Favourite is always the last boss to fall. As it falls, the wizard throws it out and picks up whoever did the most damage, and the run is won.

- **Until the castle is built,** the torn hole stays the way out, in the hall where the last boss fell.
- **Once somebody in the party has won before,** the wizard's own fight starts instead ([wizard-boss.md](wizard-boss.md)). The run is won when the wizard falls.
- **For the code:** the castle's bosses never open a gate. The win comes from the last fight's end. The world must still learn that the castle has three bosses (CS8b), so that the wizard's door waits for the first two.

**The wizard's room** is built: a desk, a bed, too many books, a stand of new staffs, and in the middle of the carpet the hole you fell through. The hole is the one pit in the castle, and the room is always lit. Falling in costs what every pit costs. The boss flies over it.

**Until your first win, the wizard never fights, never turns round and never notices** (question 2 below). Nothing you cast touches wizard, desk or bed. A shot near the desk may turn a page.

**The ending, as [STORY.md](../STORY.md) has it:**

1. The Favourite drops to the floor. Three seconds later the wizard, still writing, feels for it with one hand, and finds **the player who did the most damage in the run** (the owner, 2026-12-24; equal counts go to the lower seat).
2. The wizard looks at you. "Huh. Still works."
3. The wizard drops the Favourite down the hole.
4. The credits roll over it falling. The next run starts at the bottom of the same hole.

- **No vote, and nobody waits.** With a tie, the lowest seat. The others stand round the desk as the picture closes.
- **If all are down** when the Favourite falls (in a run without the wizard's own fight), the run is still won, and the wizard still picks up whoever did the most damage.

**CS9 as built, 2026-12-26** (a minute, `EndingBeats`; the owner approved the storyboard, with the "Oops."). To try: the developer menu's trial "The ending" (`ending_trial`).

1. **It falls** (3 s). The Favourite lies on the carpet; the game still goes. The run is won from this moment. Then the game stands, its panels fade, and split views merge into one picture.
2. **The shadow** of a hand comes over the carpet before there is a hand.
3. **The hand** feels over the carpet, larger than anything there. The sleeve goes up out of the picture. There is one of him: the shadow has taken him off his stool, and his quill still rocks in the ink.
4. **Not that one.** He pats the Favourite three times. It looks up, hopeful. Nothing is heard until he takes the one he came for.
5. **This one.** Finger and thumb close on the one that dealt the most.
6. **Up** with the one he holds, past his cord and his beard, to his face.
7. **"Huh. Still works."** He has you by the stem, fingertip before it and thumb behind, and turns you a little to see both sides. He narrows his eyes; you blink; his brows go up.
8. **Down the hole.** He holds the Favourite over it, and lets go.
9. **The credits,** as it falls past the bricks and the eyes in them, to the hub's own tune.
10. **The bottom:** the crypt, the Runekeeper asleep. A thump. "Oops." He has dropped all of you too, the one he picked last.

- **Whom he takes, when it opens and when it is over** are the game's (`EndingHold`, gameplay/flow/README.md); all that is seen and heard is Feel's (`gameplay/feel/ending/`) and the HUD's (`hud/panels/ending/`).
- **Skipping:** the whole ending is watched once a save. After that `accept` of any one player skips it for all.
- **The credits** name Claude, an AI; peterdk31 for vision and direction; everyone who plays, reports and suggests; Godot; and the licences.
- **The wizard's own fight** (wizard-boss.md) starts in its place in `Flow._open_ending`, for a party that has beaten the Favourite before (`RunDefinition.last_foe`, `last_foe_waits`).
- **His hand, sleeve and face** are drawn by `tools/castle_art` (`hand.py`, `wizard.py`, `ending.py`), in his own colours, Night (docs/STYLE.md).
- **The intro's wizard is the same man** (since 2026-12-26): `art/story/wizard@2x.png`, drawn by `tools/intro_wizard_art.py`.

## Light and sound

- **Light.** Warm candles against blue night. When the last candle of a hall is lit, it is the prettiest room in the run. That is the reward.
- **Moving things.** Flames lean when a shot passes, wax drips, smoke rises from a candle just put out, dust stirs where somebody runs.
- **Music.** Written as a score and made by the game's own tool. One soft harpsichord line in a black hall, and one more instrument for each few candles lit.
- **Sounds,** from the game's own sound recipes: a match, a puff, steps on stone and in dust, a drip, a pot that mutters.

Nothing comes from other files or other games.

## The steps

**About 13 sessions are left.** Done already: CS1 (the dark test room), CS6 and CS7 (the Favourite, the wizard's look and the copied cards), the pair, and the Lightning Rod. The numbers are kept, since other pages name them.

Each step is a branch of its own from the latest main. Steps in one round can run side by side: none touches a file of another.

| Round | Step | What | Its files | Sessions |
| --- | --- | --- | --- | --- |
| 1 | **CS2** | The Corridor with the wizard's walk, and the Kitchen, to play alone. The warm colours, the shadows, the rule for things. Measured on the web with four players. **Built 2026-12-26** (content/rooms/README.md, "The castle's halls"). Left for later: the tap's drops put no candle out yet, nothing looks out of the cup or the slipper, and his steps have no sound | two rooms in `content/rooms/castle/`, their props, `gameplay/feel/`, `tools/castle_art/` | 2 |
| 1 | **CS3** | The five enemies, and the two pieces of AI. **Built 2026-12-26**, in the trial run alone until CS8c | `content/enemies/`, `gameplay/ai/`, a tool of its own for their art | 2 |
| 1 | **CS8b** | The world learns a place with three bosses in a fixed order, always last, its door shut until the four are down. Tried with borrowed rooms, in no run yet. **Done** (2026-12-26, below) | `gameplay/run/`, `gameplay/flow/world_joins.gd`, `core/base/world_rules.gd`, `core/base/map_rules.gd` | 1 |
| 2 | **CS4a** | The Wax Room and the Post Room; what a dark hall needs beside lit rooms (below). **Built 2026-12-26** (content/rooms/README.md, "The castle's Wax Room and Post Room"), with the candle by the door and the wave of candles as a room is won, in every dark hall | their folders and props, `gameplay/feel/dark_halls.gd` | 1 |
| 2 | **CS4b** | Under the Table, the Library, the Broom Cupboard, the stairs. **Built 2026-12-26**, each alone as a trial run (content/rooms/README.md, "The castle's lit rooms"). | their folders and props | 1 |
| 2 | **CS5** | The Snuffer: body, room, fight (built 2026-12-26) | `content/bosses/snuffer/`, its room | 1 |
| 2 | **CS8a** | The front door, the cat flap and the front hall. **Built 2026-12-26** (below) | `content/rooms/castle/castle_doorstep`, `castle_flap_way`, `castle_hall`, `gameplay/feel/last_door.gd` | 1 |
| 2 | **CS9** | The ending: the wizard throws the Favourite out and picks one up; the credits | `gameplay/flow/`, the wizard's room | 1 |
| 3 | **CS8c** | The castle in every world run. Counted over many worlds. **Built 2026-12-26** (below), and in the chamber runs 2026-12-27 ("In the chamber runs") | `content/runs/crypt.tres`, `content/rooms/castle/` | 1 |
| 4 | **CS10** | Music and sounds (what they tell of: [STORY.md](../STORY.md)). **Built 2026-12-26** (below) | `audio/` | 1 |
| 5 | **CS11** | A playtest with you, alone and with four; the benchmark | numbers only | 1 |

**What waits for what**

- CS4a, CS4b and CS8a need CS2 (the art and the rule for things).
- CS5 needs CS2, and CS3 for going to the nearest candle.
- CS9 needs CS8b, since both change how a run knows its bosses.
- CS8c needs all of the rounds before it.

**The hard one is CS8b.** Today a place has one boss: the joins take the first boss's room they find (`WorldJoins.begin`), and only one line of a place's table may stand at the end of the way.

**CS8b as built, 2026-12-26** (`WorldRules.last_level`, `MapRules.way_kinds`, `KindRule.foes`, `WorldBosses`; gameplay/run/README.md): the run's file says which place is last, the order of its rooms and who each boss is, and no code names the castle. The castle is such a list in `crypt.tres` (CS8c). `last_ending = &"own"` ends a run in the wizard's ending in place of the last gate (`Flow._open_ending`, CS9). The last door carries a skull a boss outside it, dark until that boss falls (the owner, 2026-12-26; gameplay/feel/README.md, "The last place's door").

**CS8a as built, 2026-12-26.** The castle's first room is the doorstep, outside. You come to it as to any place, once the boss before it is down, and find the door shut: what waits for the last boss is its cat flap (`RoomSocket.walkway`, `BiomeMap.room_behind`, `WorldJoins.door_room`; gameplay/run/README.md). While it is shut the wizard's cat looks out under it now and then. It opens the first time somebody is there to see it: two knocks from inside, it flies up, light falls down the steps, and the Crutch and the Cane hop into it and look out. Through it is the front hall and their fight. The place's rooms are laid upright, for a door cannot stand on its head.

- **The bosses' skulls** hang over the flap (`FlapWay/Skulls`, in the group `last_door_skulls`), in the picture from the mat with the whole flap: `WorldJoins.tell_door` tells of the flap where there is a doorstep, else of the join into the place.

**CS8c as built, 2026-12-26.** The castle is the fifth place of every world run (`content/runs/crypt.tres`). It stands alone in the developer menu as `wizards_castle_trial`.

- **Its rooms:** the doorstep outside, then the 13 of "Rooms and the order". The order is fixed (`MapRules.way_kinds`); which fight room stands where is rolled. No room comes twice.
- **The Broom Cupboard** is the rest room before the wizard's room (`depth_from`); the doorstep alone is the `rest` that comes first. The Snuffer's round and the shop stand beside the way. The shop is the castle's own, the Lost Property (`castle_shop`): his coat, his books, and what he has lost.
- **Doorways:** the Corridor, the Kitchen, the Wax Room, the Post Room and the roof have one west, one east and one south, the wizard's room one. All rooms are upright, so no way comes in through a picture.
- **The ways between** are the castle's own: short tiled ones (`castle_way_*`), a passage round a corner (`castle_passage`) and the way out onto the roof (`castle_roof_way`). Each has a small warm light, so a black room shows where its ways out are.
- **Foes:** the castle's five, with the strays that suit it (`ember_imp`, `rime_crook`, `grave_lantern`). A fight's budget is 16. Levels step by 0.125 a place, as before.
- **The end:** `last_ending = &"own"`. No gate opens in a run with the castle; the torn hole stays for runs without one.
- **Nobody hangs over the hole** as the ending begins, in a chamber run too: a wizard falling into it, dashing or hovering over it, or down over it as the game stands is stood beside it, and pays nothing (`Actor.stand_off_holes`).
- **A last place that fits nowhere** beside the fourth place has that one place made again, not the whole world (gameplay/run/README.md, "Where it finds no room"). Without it one world in 200 was not made, and the slowest took three times as long.

**Counted over 200 worlds** (`tests/benchmark/last_place_worlds.gd`, seeds 0 to 49, 1000 to 1049, 2000 to 2049 and 3000 to 3049):

| | |
| --- | --- |
| Worlds made, by the rules | 200 of 200 |
| The castle in them, last, reached, with all its rooms | 200 |
| A room twice | never |
| The Snuffer's round, the shop | in all 200 |
| How wide and high the castle lies | 5,200 by 3,900 px in the middle; 8,100 and 5,800 at the most |
| Making a world, four processes side by side | about 2 s in the middle, 4.9 s at the most |

**How long making a world takes, alone on the machine** (`tests/benchmark/world_make.gd --run=crypt --seeds=0-9`, one player):

| | Middle | Mean | Most |
| --- | --- | --- | --- |
| Four places, as before | 1.6 s | 1.5 s | 2.1 s |
| Five places | 1.8 s | 1.7 s | 2.9 s |

The castle adds a seventh to the mean, and a third to the slowest of the ten. A place's tables measure only the rooms it may hold (`GrowthTables`), so the castle's rooms cost the other places nothing.

A world is made on a worker thread while the party stands in the hub (`WorldAhead`), so its time is no stutter. A party that starts sooner waits behind the loading screen for what is left.

**Whole runs, played by computer players** (`tests/bots/playtest.gd --grown --sturdy=1000 --direct --near-shops`: they go straight for the bosses, shop only in the place they are in, and are kept alive with 1,000 health; the last row without `--direct`, exploring: this says how long a run takes and not how hard it is). Game time, 2026-12-27:

| Players | Seed | Whole run | The four bosses outside fell at | In the castle | Of it the Favourite | Fights | Actor ids, most of 1,024 | Errors |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 2 | 6 | 40:31, won | 7:06, 16:10, 22:44, 31:58 | 7:20, and a minute's ending | 2:10 | 56 of 103 | 473 | 0 |
| 4 | 7 | 28:08, won | 6:54, 11:28, 16:22, 19:51 | 7:09, and a minute's ending | 1:59 | 44 of 92 | 496 | 0 |
| 1 | 4 | 71:36, won | 3:36, 19:44, 38:14, 56:32 | 7:03, and a minute's ending | 2:17 | 49 of 92 | 644 | 0 |
| 2, exploring | 8 | 79:57, won | 13:36, 31:54, 48:47, 67:56 | 10:53, and a minute's ending | 3:39 | 83 of 92 | 751 | 0 |

The castle alone (`--run=wizards_castle_trial`, the same computer players): one player 7:07, two 8:24, four 8:59, the ending in it. The pair took 41 to 51 s, the Rod 39 to 40 s, the Snuffer about 20 s.

**Actor ids** (`tests/benchmark/actor_ids.gd`, four players, 24 worlds): 57 to 174 are open as a run begins, about 4 more than with four places. A snapshot is 16.3 MB in the middle and 25.6 MB at the most (15.8 and 24.9 before).

**Online** (`tools/online_room.sh`, two machines of two players): the five-place run started from the hub, 24 of 24 hash checks agreed.

**On the web** (`tools/web_budget.py`, 2026-12-27: main without the castle in its run and this, by turns, alone, two rounds of each): every time holds within its budget in all eight castle rows and in four outside the castle, and no row is steadily slower. Draw calls are over their budget in the Kitchen (214 of 206), the Wax Room (199 of 188), the Post Room (210 of 193) and Under the Table (201 of 196), and as much or nearly so without this step (238, 202, 211 and 198): something merged after those budgets were set costs them, and it is looked into by itself.

### How hard it is, played by computer players (CS11)

2026-12-27, whole runs with grown builds, straight for the bosses (`tests/bots/playtest.gd --measure --grown --direct --near-shops --limit=6000`), seeds 21 to 23. Nothing was tuned for it. They are computer players: they say which foe costs more than another, not how a person fares.

**With their own 100 health from the start** almost nobody sees the castle: of nine runs eight ended at the Old Broom and one at the Last Mourner.

**With their own 100 health from the castle's door on** (healed until there, `--sturdy=1000 --sturdy-until=castle`):

| Players | Won | Downs in the castle | Where the others ended |
| --- | --- | --- | --- |
| 1 | 0 of 3 | | the hall, the Post Room, the roof |
| 2 | 1 of 3 | 5, 9, 22 | the hall, the roof |
| 4 | 3 of 3 | 72, 54, 57 | |
| 2, a Kindred Braid each (`--braided`) | 0 of 3 | 5, 5, 5 | the hall, the roof twice |
| 4, a Kindred Braid each | 3 of 3 | 11, 15, 14 | |

- **Four in a narrow room mostly fall to each other:** without the braid 147 of the four's 183 last blows were a teammate's spell. With it, no downs were, and there are a quarter as many. But the braid lets no mending through either, so a mender in a braided party mends nobody: that may be why two fare no better with it.
- **The foes that decide it are the Lightning Rod and the pair in the hall:** of the 55 last blows of the braided runs the Rod gave 21, the Cane 15, the Favourite 9, the Crutch 4, all others together 6.

**What each boss costs a wizard a minute, by phase** (healed to the end, `--sturdy=1000`, so no down cuts a phase short; braided where there is more than one; two runs each, seeds 21 and 22; the health really lost, burns counted; what helpers, falls and the wizards' own spells took is left out):

| Boss | One | Two | Four |
| --- | --- | --- | --- |
| The Shears, until cut in two, and after | 46, 114 | 103, 85 | 29, 136 |
| The Lightning Rod, phases 1, 2, 3 | 0, 57, 85 | 73, 86, 105 | 7, 127, 130 |
| The Favourite, phases 1, 2, 3 | 45, 15, 22 | 27, 46, 18 | 41, 34, 14 |

- **The Favourite, the last boss, is the gentlest of the three.** Over its whole fight it costs a wizard 26 to 32 health a minute, the Rod 54 to 95, the Shears 90 to 105. Its fight is the castle's longest (114 to 147 s, the Rod's 51 to 56 s).
- **It eases off as it goes, the Rod does not:** at every party size the Favourite's last phase costs less than its first, and the Rod's costs the most. With two runs a party size a single number may well be off by half. In short trials of the castle alone the Favourite's phases cost about the same (31, 24, 24 for four).
- **The boss that costs most in the whole run is the Castaway,** far before the castle: a wizard loses 360 to 1,530 health in its one fight, most of it in the first phase, and 46 to 90 in the Favourite's.

The owner, shown the first numbers on 2026-12-27 (without burns; the Favourite's 38, 29, 14 for four): the Favourite gets "Harder towards the end" (its first phase stays), the Castaway "Leave it", and the odds for one and two players stay (one is meant to be "Brutal").

### In the chamber runs

**Built 2026-12-27**, at the owner's word the same day ("Yes": the castle as the chamber runs' last level). It is the fifth level of `chambers` and `chambers_long`, with the same rooms, foes and bosses, by the chamber runs' own rules: doors, the vote, a chest a fight.

| Row | Room | |
| --- | --- | --- |
| 0 | the doorstep | a rest; its way on is the flap, which stands open |
| 1 | the hall | the Crutch and the Cane |
| 2 to 4 | two fight rooms a row | a choice of doors: the six fight rooms, each once |
| 5 | the wizard's shop, or the Sendoff beside it | the other choice, always both (kept staffs KS4, [kept-staffs.md](kept-staffs.md)) |
| 6 | the round room | the Snuffer, the mini boss halfway |
| 7 | the stairs | |
| 8 | the roof | the Lightning Rod |
| 9 | the broom cupboard | a rest |
| 10 | the wizard's room | the Favourite, then the ending, or the wizard for a party that has beaten the Favourite before |

- **Eleven rows, not twelve,** in both runs: with six fight rooms, a row more would show a room twice.
- **Two doors a row, not three,** for the same reason.
- **Its difficulty goes on from the gardens' by the same line.** The first four levels are exactly as hard as they were (3.55 times at the Shears), and the Favourite stands at 4.15 times in `chambers` and 4.0 in `chambers_long`.
- **The run ends with the Favourite** and the ending (`RunDefinition.ending`), as the world run does, through the same data; the torn hole home is no longer that run's way out.
- **What the two kinds of run share is written once:** each boss room's line and the place's whole table for the world are files of `content/runs/castle/`, which `crypt`, `wizards_castle_trial`, `chambers` and `chambers_long` name.
- **What the chamber rules learned** knows no castle (gameplay/run/README.md, "A chamber run"): a line of a kind with a row of its own says only who stands there; a room with its own way on is left by it; the last level's boss room needs no doorway but the one in.
- **No folk is caged in it:** the cage stood in the last level's boss room, and the ending begins there as the boss falls. It stays with the Shears, where it was (`ChamberRules.cage_kinds` empty in the castle).

**Whole chamber runs, played by computer players** (`tests/bots/playtest.gd --run=chambers --grown --sturdy=1000`, kept alive with 1,000 health, so this says how long a run takes and not how hard it is). Game time, 2026-12-27; no downs and no errors in any:

| Players | Seed | The Shears fell, where the run ended before | Whole run | The castle and its ending | Of it the pair, the Rod, the Favourite |
| --- | --- | --- | --- | --- | --- |
| 1 | 9 | 22:16 | 33:12, won | 10:48 | 1:23, 1:25, 3:18 |
| 2 | 6 | 20:26 | 30:49, won | 10:19 | 2:03, 1:19, 2:52 |
| 4 | 7 | 19:25 | 29:20, won | 9:46 | 2:03, 1:23, 2:44 |

So it adds about ten minutes, a minute of it the ending. The bosses have the fourth step's build before them ("grown" knows four). A lone computer player on seed 4 stopped in the gardens, before and after this step alike: the last foe left was a Topiary asleep, which no spell seeks and which a person wakes by walking past.

**For CS4a, from CS1's test room (both built 2026-12-26).** CS1 was one room alone. Where a dark hall shares a map with lit rooms (`gameplay/feel/dark_halls.gd`):

- The eyes and the players' rings over the dark went on and off at once at the hall's edge. They fade with the dark (`dark_edges.gd`).
- The landing warnings were raised over the dark in the whole world while a player of this machine stood in a dark hall, so with a split screen a lit room showed them over its bodies too. Each is now raised only where it lies in the hall.

**CS10 as built, 2026-12-26** (nobody has listened yet but by measuring; all of it is in the developer menu's Sounds, under New):

- **The castle's piece** (`audio/music/castle_rooms/`): D minor, slow, 73 s round. The low strings breathe in for a bar and out for a bar, and a clock ticks a long way up. Its tune is the hub's, which you woke to where he had dropped you: first in pieces on one plucked line, then whole on a cello; where it went home there, it turns dark here. A fight adds low strings that run, drums and brass.
- **The black halls:** the plucked line and one low string are always heard; the rest comes in as far as the candles are lit (`MusicTrack.by_light`, `hall_candles.gd`), so a won room opens up with its wave of light.
- **The Snuffer** (`boss_snuffer`): twelve ticks a bar, a candle each, and a round for a bassoon and a clarinet. The candles carry it too: in the dark hunt only breath and a low string are left. **The Crutch and the Cane** had none and have `boss_duo`; the Lightning Rod's and the Favourite's stay.
- **Small sounds** (`amb_castle_*`): his steps overhead and behind the arches, a beam, a clock that strikes one, wax, the storm over the stairs; the pot's lid, the tap, the letter, the clock's tick, the bored slipper, the hand's pats and the spoon, the cat; the flap's two knocks as it opens, and the clap after something looked out. A candle that is lit or put out is heard (`candle_lights`, `candle_out`), so a won room is a wave of them.
- **Mended by measuring** (`tools/sound.py measure --sharp`): the Candelabra's and the Feather Duster's warnings swelled up and were heard a third of a second late, now at once and 3 to 4 dB louder; the Snuffer's scrape, all there is of it in the dark, is 6 dB louder; the Latchkey's, the Door Knocker's, the bell's, the hood's, the Crutch's and the hand's dull ones got an edge, and "Oops." is 4 dB louder.
- **Size:** the music adds 5.2 MB, the small sounds 1.5 MB.

## Questions the owner has answered

| | Question | I would |
| --- | --- | --- |
| A | Which look: wax everywhere, or the floor nobody looks at? | **Answered, 2026-12-26: "B, with A's wax room".** |
| B | Is a small castle right: six fight rooms and three bosses, 8 to 11 minutes? | **Answered, 2026-12-26: "Yes".** |
| C | How does a run end once the castle is in? | **Answered, 2026-12-26: "He picks one of you up".** No gate is needed |
| D | The five new enemies: all of them? | **Answered, 2026-12-26: "All five",** the Snow Globe last |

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
