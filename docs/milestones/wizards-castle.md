# The wizard's castle

**Status: a proposal, 2026-12-24. The place, its turn as the last one and dark rooms full of eyes are the owner's ideas ([third-place.md](third-place.md)). Everything else here is a first draft for the owner to say yes to.** The open questions are at the end.

> "We need a beach/jungle for one biome. And then the castle gardens. And the the castle where the wizard who dropped us lives." (the owner, 2026-12-23)

The pictures are on the branch `shots/claude/castle-plan` (not for merging). What they fake is in the last section.

| Picture | Shows |
| --- | --- |
| `01_a_dark_hall.png` | a hall with one candle lit: eyes, shots, warnings |
| `02_the_same_hall_lit.png` | the same moment with every candle lit |
| `03_the_foes.png` | the new foes in a row, beside two from today |
| `04_the_favourite_in_three_phases.png` | the last boss: polished, with your cards, scratched |
| `05_the_wizards_room.png` | the last fight, the hole, and a wizard who has not noticed |
| `06_the_rooms.png` | eight fight rooms, the rest room, the mini boss's and the last room, as small maps |

## What it is

**Night, and candles.** Tall windows, red carpet, suits of armour. The staffs here are polished and in use, and they look down on you.

| Place | What you play with |
| --- | --- |
| Vaults | the room's shape |
| Graveyard | cover that you use up |
| Beach and jungle | cover that grows back, and a floor that moves |
| Gardens | where you stand decides what your spell is |
| **Castle** | **what you can see** |

## Your light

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
- **The castle's staffs put them out:** the Feather Duster and the Snuffer, with void spells. Your own void spells do it too.
- **One candle by the door you came in by is lit** when you enter, so no room starts at nothing.
- **When the room is won, every candle lights by itself.** You never search a black room for the way out.
- **Light fades in and out** over about half a second. It never jumps.

### Is it fair?

- **The dark is only drawn.** No rule reads it. The foes see you just as well in light and dark, and so do homing shots. So light helps you, and never them.
- **No hidden harm.** Rooms that start black have no pits, no spikes and nothing that hurts without a warning.
- **Every foe in a dark room has open eyes.** A test holds it for each foe the castle may send, today's too.
- **Pillars and tables** show faintly in your own small light, so you do not walk into them blind.
- **Not every room is dark.** About half of the fight rooms start black. The rest room, the Snuffer's room and the last fight start lit.

### Four players, and players who see colours differently

- **Four players** means four small lights and four pairs of hands. Your ring keeps your player colour over the dark. In the hub's dark all eyes stay plain white, as you decided on 2026-12-04; there nobody is in a fight.
- **Nothing is told by colour alone.** Foes have angry brows and no ring, players a ring and no brows. A lane has a dotted edge and an arrow. A lit candle has a flame, an unlit one has none.
- **A setting, "Dark halls": black or dim.** Dim shows the whole room faintly. It is each machine's own choice, also online, because nothing in the game reads the dark.

### How it is drawn

Nearly all of it is there already. The hub starts in the same near-black.

| Piece | Today |
| --- | --- |
| How dark a room is | a number on each room (`RoomBase.ambient`, `shade`). The hub's dark uses 0.012, picture 01 too |
| A candle that lights and goes out | the fire pit's states: fire lights it, frost or water puts it out. Data only |
| Eyes over the dark | the hub's own (`Face.lift_eyes`) |
| Your small light | every wizard carries one (`carried_lights.gd`), but it did not show in this plan's test hall. CS1 finds out why |
| Pillars that throw a shade | the light has it, 32 at most in view |
| **Lit by a player walking up** | **new, small:** a prop hears anybody who walks near; it must hear players only |
| **Rings and marks on the floor, over the dark** | **new, small:** today they lie under the light, so a black hall would hide them. Lanes already show |
| **Your ring, over the dark** | **new, small** |

**Both renderers.** On a graphics card the light is worked out there. On the web and on OpenGL the processor does it, and is made to look the same. The castle should need no new shader. Only OpenGL was tried here, so CS1 checks the other.

**What it costs.** The same hall with four players, once with 1 candle lit and once with 10, in turns, three times. This was the web's way of drawing, on a 4-core machine with no graphics card.

| | 1 candle | 10 candles |
| --- | --- | --- |
| a whole frame, middle value | 8.8 to 9.3 ms | 9.2 to 10.2 ms |

So nine more lit candles cost 0.4 to 1.4 ms a frame there, with the drawing also done by the processor. **Not measured:** a real graphics card, a web build, and a hall of 24 candles. First rule until CS1 has measured them: at most 12 candles in a room.

### What I would not do

| Other idea | Why not |
| --- | --- |
| Foes that lose sight of you in the dark | The AI would have to read the light, and then light must be the same on every machine. It would also make lighting candles a mistake |
| A torch that one player carries | One player would do a job instead of casting, and the others would wait on them |
| Candles that burn down | It hurries you, and a dark room is slow and careful play |
| Dark in every room | It stops being special after three rooms |

## Enemies

These staffs were never thrown out. They still have a job. The first question is about that.

Cost is how much of a fight's budget one takes.

| Enemy | Cost, health | Does | Cards | Your choice |
| --- | --- | --- | --- | --- |
| **Candlestick** | 3, 14 | Carries its own light, so it shows you its friends | `fire slow bolt` | Break it first, or leave it: it is the best lamp in the room. Its shots light candles too |
| **Feather Duster** | 3, 12 | Goes from candle to candle and puts them out | `void pulse` | Guard the light, or hunt it down |
| **Polished Cane.** The front line | 3, 18 | Walks right at you. Three quick taps, then a rest | `triple bolt bolt bolt` | Step aside, and hit it in the rest |
| **Halberd** (new) | 4, 28 | Stands among the suits of armour. One very long thrust, along a lane you can see | `reach bigger javelin` | Come close, inside its reach, or keep out of the line |

**From today's game,** by adding the place to their list: Cinder Rod (it lights candles by accident), Rime Crook (it puts them out), Grave Lantern (another lamp).

- **Halberd is new:** the sketch had three foes, and all of them were small and quick. The dark needs one that is slow and big, with a warning you can read across a black hall.
- **It needs one small piece of AI:** the Feather Duster goes for the nearest lit candle. The gardens' Watering Can needs the same with a burnt bed, so it is built once.

## The front door: two at once

Two thrown-out staffs stand at the castle's front door and want to be let back in. It opens when every boss outside the castle is down. **They are the Crutch and the Cane** (your pick of 2026-12-24; [boss-duo.md](boss-duo.md)), built and playable from the developer menu: *The day the leg healed, the wizard danced all night. They watched from the umbrella stand.* For the castle it means one room, a square hall with four pillars, fully lit, laid together with the castle.

## The mini boss: the Snuffer

Lore line: *It put out every light, every night. Then came clapping.*

The wizard learned to clap the lights out, and dropped it. It came back in through a window. It still does its evening round, because nobody told it to stop.

**The room is the round:** twelve candles in a ring, all lit (picture 06).

| Part | What happens |
| --- | --- |
| **The round** | It goes from candle to candle. It lowers its cap over one, waits a moment, and the light is gone |
| **When it is caught** | While it stands over a candle it cannot turn. That is your opening |
| **Attacks** | **Puff,** a wide ring of void, `bigger void pulse`: it hurts, and puts out what it touches. **Smoke,** `nova void slow bolt`. **Cap,** a slow slam, `bigger heavy hammer` |
| **All dark** | With no candle lit it grows bold: it leaves the round and hunts you, and only its two pink eyes show. **Light any candle and it goes straight back to work** |

**Its intro:** three lines at most, written in CS5.

So every candle is a leash. Nothing is lost for good, and you always know what to do. **Alone,** it waits a little longer over each candle. **With four,** it does not go faster; it has more health.

Numbers to start from: 700 health, plus 70% for each extra player.

## The last boss: the Favourite

Lore line: *The wizard's current staff. Never dropped. Not once.*

It is everything you are not: new, polished, and wanted.

**Its intro**

1. "Oh. You are the ones from under the floor."
2. "I have never been dropped. Not once."
3. "Quietly, please. We are working."

| Phase | Health | What happens |
| --- | --- | --- |
| **1. Showing Off** | 100 to 65% | It plays the starter builds, one after another, each one perfectly. You know every one, so you know what comes. Between two builds it stops to be admired: hit it then |
| **2. "I Have That One Too"** | 65 to 25% | The wizard, still writing, holds out something newer without looking up. Now it casts **your** staffs, one player's at a time |
| **3. Scratched** | 25 to 0% | The polish is gone. It throws everything at once, and badly, as you did in your first room: `plus_three plus_two slow bolt`, `on_expire slow lob nova slow bolt`, `nova slow bolt`. Its aim is off, and it stumbles after every throw |

**Its end.** It drops, and lies there. It is the first time it has been on a floor. Then the ending comes, below.

Numbers to start from: 1,600 health, plus 70% for each extra player.

### Casting your cards

**What it takes: the cards, in their order. Nothing else.** Not your staff's numbers, not your sigils, relics, card levels or boosts. It puts your cards in its own staff, which has plenty of mana. So a copy is never slow, and never stands still because it cannot pay.

**Which staff:** for each player, the one they cast most in phase 1, of those that can hurt something. A staff with only `dash` is not counted. With a tie, the first button's.

**When:** once, as phase 2 starts, for each player in the game at that moment.

| A player who... | Then |
| --- | --- |
| cast nothing that hurts in phase 1 | it plays their starter build |
| is down | their list is made all the same |
| leaves | their turn is dropped |
| joins later | they get no turn in this fight |

**How a list is made ready,** always in this order:

1. **Take out the cards a boss may never use** (below). What stood behind a trigger that goes stays in the row, and is cast by itself.
2. **Check the rest** with `BuildCheck`, the checker the elites' staffs already use (PR #1598), and one new check: at most 12 shots a cast.
3. **If something is wrong, take out one card,** the one whose removal leaves the fewest problems, and check again. With a tie, the last such card in the row.
4. **If nothing is left,** it plays that player's starter build, a bit too well.
5. **Set the damage** (below) **and the speed:** no shot faster than 500 units a second.

| Never used | Cards | Why |
| --- | --- | --- |
| They make the fight long | `mend`, `siphon`, `shield`, `barrier`, `deflect` | A boss that heals or hides is slow, not hard |
| They take over a player | `possess`, `swap` | Losing control is no fun, and in a room with a hole it is worse |
| They fill the room | `wall`, `portal`, `totem` | They stay when the next copy starts |
| They hide it or move it away | `ghost`, `teleport` | You lose your opening |
| They wait for something a boss seldom gets | `on_kill`, `on_hurt`, `on_block` | A copy that does nothing |

This is a mark on the card, not a list in the boss. A test asks that every new card says yes or no.

| A build that would be... | What happens |
| --- | --- |
| **silly:** cards that do nothing, or that hurt their own caster | `BuildCheck` finds it, and the card goes |
| **harmless:** only a dash, only a field | the same, and at the end the starter build |
| **unfair:** hundreds of shots | the limit of 12 shots a cast |
| **unfair:** shots too fast to see | the limit of 500 units a second, the elites' rule |
| **unfair:** one huge hit | the damage is set, below |
| **slow:** too dear for its mana | cannot happen, it is the boss's own staff |

### The damage is the fight's

**One cast takes at most about 14 of a wizard's 100 health, even if all of it hits.** `BuildCheck` already works out how much one cast may take of one body. The copy's damage is multiplied by 14 divided by that, and never by more than 3.

- **A strong build is not punished.** It looks as wild as yours, and hurts like any other boss attack.
- **A weak one stays weaker.** Without the limit of 3, one tiny bolt would hit like a hammer. Many builds meet this limit: 42% of the lists tested below.
- **To be tested in CS7:** pools, beams and other spells that hurt for as long as you stand in them. The sum counts one hit, so they need a limit for each second too.

### How you read it

- **Your cards show in a row over its head,** with a frame in your colour, before its first cast (picture 04). The icons say it without colour.
- **It aims at you, the owner.** If you are down, at whoever is nearest.
- **One staff at a time:** the row shows, half a second passes, then two casts, then a pause to hit it. Then the next player's.
- **Every cast has its warning,** as for any boss.
- **Alone,** you meet your own staff, and between the turns a starter build.

### The same on every machine

- **No dice.** The staff most used, the order of the seats and the order of the cards decide everything.
- **All of it is state:** the count of casts and the finished lists are plain values, saved in a snapshot. A list is made into spells again by the same compiler as every staff.
- **Never in one go.** One check a tick for each list being made, so no frame stands still.

### Does it work with real builds?

Tested with a rough version of the rules above, on lists only. No copy has been fought.

| Lists | Used as they are | Shortened | Nothing left | Cards kept |
| --- | --- | --- | --- | --- |
| **The game's own 285 combo lists** | 81% | 13% | 6% | 95% |
| 1,500 random lists of 4 cards | 16% | 69% | 15% | 64% |
| 1,500 random lists of 6 cards | 7% | 81% | 12% | 60% |
| 1,500 random lists of 10 cards | 2% | 93% | 5% | 52% |

- **A build that makes sense comes through nearly whole.** The random ones are far worse than anybody's staff.
- **Nothing left** is mostly lists of only `teleport`, `swap`, `portal`, `wall`, `field` or `thunderbolt`. Today's checker also turns down a field, as harmless, and a thunderbolt, as hurting its own caster. Real builds with those two deserve a second look in CS7.
- **Time:** one check takes 0.4 to 0.8 ms, and a combo list needs 1.4 checks on average, 34 at most. So a list is ready in about half a second at worst.

## Rooms

Eight fight rooms, each with one idea (picture 06):

| Room | Starts | Its idea |
| --- | --- | --- |
| **The Long Hall** | black | Eyes at the far end, and a candle every few steps. Teaches the rule |
| **The Dining Room** | lit | One long table to walk round. Shots fly over it |
| **The Pillars** | black | Pillars hide the eyes, one row at a time |
| **The Portrait Hall** | black | Eyes on every wall. They are paint, and they do not blink. Real ones do |
| **The Library** | black | Shelves make lanes. Light one lane at a time |
| **The Armoury** | lit | Rows of armour. Some hold a Halberd |
| **The Kitchen** | lit | The fire in the hearth never goes out |
| **The Stairs** | lit | Three wide steps, one gap to go up through |

- **The rest room, the Broom Cupboard.** One hook on the wall is empty and has a name under it. It is the Old Broom's.
- **The special rooms** (shop, fountain and so on) are borrowed from the crypt at first, as the Graveyard did. They are lit.
- Picture 06 draws every room with only the door's candle lit, so that the candles can be told apart.

How many rooms a run gets here is still decided after the playtest, for all places at once.

## The last gate and the ending

**The last gate is the door of the wizard's room.** It opens when the pair at the front door is down, and so every boss outside. The Snuffer need not be: it is a mini boss, and you may walk past its room. The gate brings every standing wizard, as today's does.

**The wizard's room** (picture 05): a desk, a bed, too many books, a stand of new staffs, and in the middle of the carpet the hole you fell through. The hole is the one pit in the castle's own rooms, and the room is always lit. Falling in costs what every pit costs. The boss flies over it.

**Until your first win, the wizard never fights, never turns round and never notices** (question 2 below). Nothing you cast touches wizard, desk or bed. A shot near the desk may turn a page.

**The ending, as [STORY.md](../STORY.md) has it:**

1. The Favourite drops to the floor. Three seconds later the wizard, still writing, feels for it with one hand, and finds **the player who did the most damage in the run** (the owner, 2026-12-24; equal counts go to the lower seat).
2. The wizard looks at you. "Huh. Still works."
3. The wizard drops the Favourite down the hole.
4. The credits roll over it falling. The next run starts at the bottom of the same hole.

- **No vote, and nobody waits.** With a tie, the lowest seat. The others stand round the desk as the picture closes.
- **If all are down** when the Favourite falls (in a run without the wizard's own fight), the run is still won, and the wizard still picks up whoever did the most damage.

## Look, light and sound

- **Look.** Checked stone, red carpet, tall blue windows, white candles. Clean and straight, with nothing broken, unlike every place below.
- **Light.** Warm candles against blue night. When the last candle of a hall is lit, it is the prettiest room in the run. That is the reward.
- **Moving things.** Flames lean when a shot passes, wax drips, smoke rises from a candle just put out, curtains stir.
- **Music.** Written as a score and made by the game's own tool (`tools/sound_score.py`). One soft harpsichord line in a black hall, and one more instrument for each few candles lit. The Favourite's music is grand and exact, and in phase 3 it plays the same notes, late and wrong.
- **Sounds,** from the game's own sound recipes: a match, a puff, steps on stone and on carpet, a pen that never stops writing.

Nothing comes from other files or other games.

## The steps

A session each.

| Step | What | Needs |
| --- | --- | --- |
| **CS1** | **A dark test room you can try:** one black hall, candles by fire, by walking up and put out by void, floor marks, rings and small foes' lanes over the dark, black or dim, rough art, foes from today. Measured with 24 candles, and in a web build | nothing |
| **CS2** | The art: floor, carpet, walls, windows, candles, armour, tables, shelves | your yes to CS1 |
| **CS3** | Candlestick, Feather Duster, Polished Cane and Halberd, with the one piece of AI | your yes to CS1 |
| **CS4** | Eight fight rooms and the rest room; the tests for open eyes, for no pits, and that every room can be walked through. Eyes, rings and landing warnings eased at a dark hall's edge (below) | CS2, CS3 |
| **CS5** | The Snuffer: body, room, fight, intro | CS2, CS3 (going for the nearest candle) |
| **CS6** | The Favourite's three looks and the wizard's, for you to review alone | your answers to questions 1 and 6 |
| **CS7** | **Casting your cards,** in a test room: play any build, and meet it. Every card on every carrier through the rules, and the same on two machines | PR #1598 |
| **CS8** | The castle last in every run: the front door with its hall, the last gate moved, the fifth place | CS4, CS5, the duo boss, and the gardens in every run (CG5) |
| **CS9** | The wizard's room, the whole fight, the ending and the credits | CS6, CS7, CS8 |
| **CS10** | Music, sounds, night air; docs/STORY.md | CS9 |
| **CS11** | A playtest and tuning with you, alone and with four; the benchmark | CS10 |

**For CS4, from CS1's test room.** CS1 is one room alone. Where a dark hall shares a map with lit rooms (`gameplay/feel/dark_halls.gd`):

- The eyes and the players' rings over the dark go on and off at once at the hall's edge. They must fade.
- The landing warnings are raised over the dark in the whole world while a player of this machine stands in a dark hall. With a split screen, a lit room then shows them over its bodies too. They must be raised only in the hall.

CS1 can start now, and CS7 beside it once PR #1598 is merged. They are the two ideas that must be fun before the rest is worth building.

## Open questions for the owner

| # | Question | I would |
| --- | --- | --- |
| 1 | You said the bosses are thrown-out staffs. The Favourite is the one that was **never dropped**. May it be the exception? | **Yes.** It is thrown out too, in the last second of the game, because you beat it. That makes it the end of your rule and not a break of it. If no: see below |
| 2 | An older plan ([M2](M2-living-staffs.md)) has the **wizard as the very last boss,** casting with the Favourite. Is the wizard now never fought? | **Answered, 2026-12-24: "After the first win".** Your first win ends as written here, and he notices nothing. In a run after that, he can be fought as the very last boss, after the Favourite. His fight is designed with the owner in [wizard-boss.md](wizard-boss.md) (2026-12-26; in a run with him, the run is won only when he falls); it comes after CS9, and the ending above is made so that it can go on into it |
| 3 | How dark is a dark hall: **black,** with only eyes, shots and warnings, or **dim**? | **Black,** as in picture 01, with dim as a setting for those who want it |
| 4 | Warning lanes of small foes are **off** today unless a player turns them on. In a black hall, always show them? | **Yes, in the dark only.** Without them you would be hit by something you had no way to see |
| 5 | In the ending the wizard picks up **whoever stands nearest the desk.** Is that right, or should it be the one who did the most? | **Answered, 2026-12-24: "Whoever did the most damage".** |
| 6 | Do we see the **whole wizard** from behind, or only a hat over the desk? | **The whole wizard,** never turning until the end. A hand must hold out the new cards and pick you up |

**If the answer to 1 is no,** the last boss becomes **the Former Favourite:** *It was the favourite. For nine days.* It was thrown out last week, and fights in the wizard's room to prove it was a mistake. The fight stays nearly the same:

- **Phase 1** is the same. The intro gets new lines.
- **Phase 2:** nobody hands it anything. It has watched you all the way up, and says so: "I was all of you first."
- **Phase 3** is the same, with old scratches under the polish.
- **The ending:** a new favourite sleeps on the desk the whole time. The wizard picks you up, and drops the new one down the hole. The Former Favourite watches, and is quite happy.

What it loses is the joke that the smug one has never been dropped. What it costs is one more staff to draw.

## What was checked, and what the pictures staged

- **Every card list** here was compiled by the game's staff compiler: all cards exist and none is wasted. How they play is not tested.
- **The candles' cost** and **the numbers for your cards** are measured, with throwaway tests. All other numbers are guesses to start from.
- **The two renderers:** the pictures were drawn with OpenGL only. The machine this was written on cannot run the other one, so CS1 must look at it.

The running game drew pictures 01 to 05, from a throwaway copy. A script drew the first-draft art, placed the foes, which stand still, and told them when to cast.

| Picture | Faked |
| --- | --- |
| `01_a_dark_hall.png` | the player rings over the dark are drawn by the script. The light round each player is a room light set there by hand: the one they carry did not show in this test, and CS1 must find out why. The Candlestick carries no light here, so that its eyes show |
| `02_the_same_hall_lit.png` | the candles were placed lit; none is lit by anybody |
| `03_the_foes.png` | enlarged; nobody fights |
| `04_the_favourite_in_three_phases.png` | three still foes side by side; the row of cards is drawn on afterwards |
| `05_the_wizards_room.png` | the wizard, the desk and the hole are pictures; no part of the fight is built |
| `06_the_rooms.png` | drawn by a script, not the game. No room is built or walked |
