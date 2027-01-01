# Kept staffs: send one home, grow it, and staffs with a trick of their own

**Status (2027-01-01): being built**, a step at a time ("Steps"): KS1 to KS13 and the growing of damage are made; the owner has answered the plan's questions ("Owner decisions"); what Old Broom's staff has built in, the new cards and the other bosses' staffs are answered too. What the Staffsmith builds into a kept staff is [staffsmith.md](staffsmith.md). It builds on meta progression ([meta-progression.md](meta-progression.md)), chamber runs ([chamber-runs.md](chamber-runs.md)) and the world run. An earlier plan of the same idea (pull request #1969, 2026-12-30) was written before the owner's answers below; this one takes its place and keeps its best part, a unique's power said in one short sentence.

## What the owner asked (2027-01-01)

> "Can you entertain my new idea about keeping and then upgrading your staffs as meta progression. When allowed to keep staffs, unique staffs (that can't be upgraded), but with special abilities could also be introduced. They could make certain builds easier to go for, but truly late game a good upgraded staffs built correctly outperforms all"

## Owner decisions (2027-01-01, through the orchestrator)

1. **How a staff is kept:** "A new sacrifice room will allow you to give it up for the current run and send it to the hub".
2. **What growing costs:** "A new meta currency given after defeating a boss for the second time and onwards". The first time a save beats a boss pays none; every time after does.
3. **How strong it is in the next run:** full damage from the start. "Your staff is exactly as you left it. The early places become easy, and you rush through them to where it gets hard."
4. **The Wellspring is the first unique staff:** not upgradable, and "let it keep it's slots. Staffs can be upgraded to have more than 25 slots".

Answers to the plan's questions (2027-01-01, later the same day; all final):

5. **Damage can be grown too:** "Yes, for a lot of Heartwood" ("Any staff can become the best one in the end, if you play long enough").
6. **How long growing takes:** "About 6 won runs" for the other numbers, with the damage on top of that.
7. **The Sendoff stays as built:** "Yes, keep it": sometimes behind a door in places 2, 3 and 4, and in the Castle a door beside the shop.
8. **How often a unique is found:** 1 in 5 for each offer, from the third place, is right for the Wellspring.
9. **Which uniques:** the Last Word and the Good Leg, plus "Think about some more unique effects! A player should get a usable one from the old broom".
10. **What a unique is:** "Maybe it makes sense to not make staffs abilities that unique. Can they just be something like built-in modifiers / infusions?"
11. **A staff that casts from where you dashed, and one whose swings fly:** "Can these just be sigils?"
12. **Reactions that spread to everyone near:** liked.
13. **Not made:** the Besom and the Conductor as first proposed, the Pair, the Long Train ("could I just place the cards before the trigger instead? So I think this idea is useless"), growing pools, every third swing stronger, a staff that stays and fights.
14. **The Charge card:** "Leave it".
15. **Old Broom's staff:** "+2 and Broadside".
16. **New cards:** "Snip, Outbreak, Snip should be 10% health. And a level 3 is 19%". Snip kills what is left at 10% health or less, bosses too; Outbreak spreads reactions to everyone near. A card for the dash (Tumble) was offered and not picked.
17. **Staffs of the other bosses:** all that were offered: the Castaway's parasol (Deflect, Bigger: its Shield does nothing beside a Deflect, the owner the same day), the Lightning Rod's (+2, Fence), the Favourite's crown (+2, Orbit), the Shears' (Mirror, Snip) and the Wizard's (Echo, Faster Casting).
18. **One rule for uniques:** "Can any of the unique staffs be sigils instead? Why do we have two mechanics?" What changes how a staff works is a sigil: the Last Word's and the Good Leg's powers are sigils their bosses leave on them. The other six keep their built-in cards.

## In short

- In a run you find a room with a giant slingshot, **the Sendoff**. Put a staff in it and it flies home. You play the rest of the run without it.
- In the hub it hangs on **the rack**, without cards. Each player may take one along into the next run, exactly as it is.
- Bosses this save has beaten before leave **Heartwood**. At the rack you spend it on what the staff should have more of: slots, mana, mana a second, a shorter recharge, or damage.
- **Unique staffs** come from certain bosses. Their numbers never change, most have cards built in that every spell they cast gets, and two come with a sigil of their own, which goes on any other staff too.

Mockups are on the branch `shots/claude/kept-staffs-rack`: `kept_sendoff.png`, `kept_rack.png`, `kept_icons.png`.

## The Sendoff, the room

**The look.** A clearing in the place you are in, with one prop twice as tall as a player: a slingshot grown from a forked tree, its pouch hanging empty. No foes. You walk to it and a panel asks which of your staffs goes. The staff drops into the pouch, two bands of light from the glass balls draw it down, and they let go: the staff leaves as a comet in its player's colour, and a last small star blinks where it went. Players can send at the same time: each has a pouch lane of their own, and nobody waits.

**What is said.** The panel: "Send it home? It hangs in the hub after this run. You play on without it."

**The door icon.** A slingshot with a staff in its pouch, drawn bold enough to read at the minimap's size (`kept_icons.png` shows it beside today's icons).

**Where it is.**

| Run | Where | How often |
| --- | --- | --- |
| Chamber run | One of the doors, in places 2, 3 and 4, from row 6 to the row before the rest | At most one a place, by weight as the Rune Hollow |
| Chamber run, the Castle | A door beside the shop, in row 5 | Always offered: the last good chance before the three last fights |
| World run | A side room off the way, in biomes 2, 3 and 4 (the last place of it is the castle, which has no side rooms) | In every second one, by chance; at most one a biome |

None in the first place: nothing found there is worth keeping yet, and a new player has enough to learn.

**What giving costs.** This is what makes it a choice and not a free tick:

- Choosing its door means not choosing the card, relic or coins behind the other one.
- A staff with better numbers starts higher on the price ladder: the best late staff reaches the same goal for 1364 Heartwood where a plain first one needs 1819.
- **Its damage counts most of all.** Damage grows too, but dearly: the x2.4 of a good late find is worth 1505 Heartwood, six won runs, against a plain x1. So any staff can become the best in the end, and the one worth keeping today is still the one that carries you right now.
- You meet the rest of the run, the Wizard too, without it.

**What happens with the cards.** They move to your bag, in order. The staff's name and its sigils go with it. Any staff may be given, also the last one. If your hands would be empty, the room gives you **a walking stick** (4 slots, 100 mana, 10 mana a second, normal damage) and your cards move into it by the same rule that moves cards between staffs today (`CardMove.plan`), with one thing added: the first slot gets a card that casts something by itself and that the stick's mana can pay for, a Bolt if you own none. So nobody leaves the room unable to fight.

**What cannot be sent:** a staff that came from the rack this run. It is home already. The panel says so.

**When it counts.** When the run can no longer go back to before it. A saved run goes on from its last new room, where the staff is in hand again, so the save hangs it on the rack as the next new room is written, or as the run ends, won, lost or given up. Whoever quits before that and goes on finds the staff in hand and can send it again. So nobody can copy a staff by quitting, and none is ever lost.

## A kept staff in a run

- **It is lent.** The rack's staff never leaves the save; the run plays with a copy. Win, die, drop it, give it to a friend: it hangs on the rack afterwards. Whatever a run changes about it ends with the run.
- **One each.** Every player takes at most one along, and one staff goes with one player. Two would leave no reason to look at the staffs a run offers.
- **With the Armory.** It takes the place of your starter build's main staff. The build's cards move into it in order, and the replaced staff goes in your bag. So you start with a strong staff and the same few cards as ever: the missing cards are what keeps a run a run.
- **It cannot be sold.**
- **The rack** has 12 pegs for what is sent home (and two for the staffs bosses give), shared by everyone who plays on the save. When it is full, the Sendoff asks which staff the new one replaces. A staff taken down for another gives back all the Heartwood put into it, and growth can be undone at the rack, so trying something out never costs anything.

**Are a run's own rewards still worth it?** Yes, and no foe is scaled to the staff:

- You have four hands, each with its own mana, and brought one staff. Three are still to be found.
- Found damage grows by place, from x2.0 to x2.6. A staff from the Castle beats an early kept one at its own game.
- Every strong staff found is now a question: fight on with it, or send it home?
- Cards and relics are never kept, and sigils only on the staff they were put on.

## Heartwood, the currency

**What it is:** the living core of a fallen staff, a warm amber splinter. Only a staff that has lost to you before lets go of it. It is not Runedust: Runedust grows the hub, Heartwood grows staffs.

| Boss | Heartwood, from the second time |
| --- | --- |
| Old Broom | 10 |
| Last Mourner | 15 |
| Castaway | 20 |
| Shears | 25 |
| Crutch | 30 |
| Lightning Rod | 35 |
| Favourite | 45 |
| Wizard | 70 |
| **A whole won run** | **250** |

- Later bosses pay more, so rushing to the hard part is also what pays best. Beating the first four pays 70, the Castle alone 180.
- A whole win pays all 250 only once the save has beaten every boss. The Wizard is only met by a party that has beaten the Favourite before, so the first run through the Favourite is without the Wizard, and the first win over the Wizard pays the 180 of the seven others (if all were beaten before).
- The party earns it once, for the save, however many play.
- Mini bosses pay none: the owner said bosses, and it keeps the rule easy to remember.
- Pacts add the same share to it as they add to Runedust.
- A first win over a boss says "Beaten for the first time: The Shears. Heartwood from now on" in place of the splinter, and a boss's codex entry says what it pays from the second time (before the pacts' share).
- The hub shows it beside the Runedust, from the first splinter on.
- A run with a dev command pays none, as with Runedust.

## Growing a staff

Five numbers can grow. Each has a fixed ladder; one step takes the staff to the next rung above what it has. The price belongs to the rung, so a better find has less left to pay.

| Number | Rungs, with the price of reaching each |
| --- | --- |
| Slots | 10: 8 · 11: 9 · 12: 10 · 13: 11 · 14: 12 · 15: 14 · 16: 15 · 17: 17 · 18: 19 · 19: 20 · 20: 25 · 21: 25 · 22: 30 · 23: 35 · 24: 35 · 25: 40 · 26: 45 · 27: 50 · 28: 55 · 29: 65 · 30: 70 · 31: 80 · 32: 90 · 33: 100 · 34: 110 · 35: 120 · 36: 135 · 37: 150 · 38: 170 · 39: 190 · 40: 210 |
| Mana | 350: 12 · 400: 15 · 450: 18 · 500: 20 · 560: 30 · 630: 35 · 700: 45 · 780: 55 · 870: 65 · 970: 80 · 1080: 100 · 1200: 125 |
| Mana a second | 50: 11 · 60: 14 · 75: 18 · 95: 20 · 120: 30 · 150: 35 · 185: 45 · 230: 55 · 290: 70 · 360: 85 · 450: 105 · 570: 135 · 720: 165 · 900: 210 |
| Recharge, seconds | 0.5: 14 · 0.4: 19 · 0.3: 25 · 0.25: 40 · 0.2: 55 · 0.15: 75 · 0.1: 105 · 0.05: 145 |
| Damage | x1.2: 100 · x1.4: 130 · x1.6: 165 · x1.8: 205 · x2.0: 250 · x2.2: 300 · x2.4: 355 · x2.6: 415 · x2.8: 480 · x3.0: 550 |

Rungs below these matter only for a staff from the first place. Slots: 5: 5 · 6: 5 · 7: 6 · 8: 6 · 9: 7. Mana: 100: 4 · 150: 5 · 200: 6 · 250: 8 · 300: 9. Mana a second: 10: 3 · 15: 4 · 20: 5 · 25: 6 · 30: 7 · 40: 9. Recharge: 1.0: 5 · 0.8: 7 · 0.6: 10. Damage: x0.6: 20 · x0.8: 35 · x1.0: 60. The ladders are data (`staff_upgrades.tres`), so a price is changed without code. Slots stop at 40 because the panels show at most 40 (the Wellspring's work); the others end where the table does and can be continued in the file.

**What never grows:** wind-up, wait before the first cast, and spread. They are what makes one find different from another.

**How long it takes** to grow a staff to the wand the owner showed (25 slots, 870 mana, about 720 mana a second, 0.1 s recharge):

| You start from | Heartwood | Won runs | Runs that end after the fourth boss |
| --- | --- | --- | --- |
| A plain staff from the first place (6 slots, 120 mana, 12/s, 0.6 s) | 1819 | 7.3 | 26 |
| The first place's best (12, 300, 40/s, 0.3 s) | 1656 | 6.6 | 24 |
| A good one from the third place (13, 330, 45/s, 0.3 s) | 1645 | 6.6 | 23.5 |
| A good late one (15, 400, 50/s, 0.25 s) | 1541 | 6.2 | 22 |
| The best late one (16, 450, 60/s, 0.15 s) | 1364 | 5.5 | 19.5 |

"Won runs" counts whole wins at 250, once every boss has been beaten before; the first wins on the way there pay less.

**Damage comes on top of that.** It multiplies every hit, so it is the dearest number: taken from x1 to the best ever found it costs more than the whole table above.

| Damage from | to x2.4, a good late find | to x2.6, the best ever found | to x3.0, the end |
| --- | --- | --- | --- |
| x1.0, a plain staff | 1505 (6.0 won runs) | 1920 (7.7) | 2950 (11.8) |
| x1.6, a good early find | 1110 (4.4) | 1525 (6.1) | 2555 (10.2) |
| x2.4 | – | 415 (1.7) | 1445 (5.8) |
| x2.6 | – | – | 1030 (4.1) |

x3.0 is 25% more than x2.4, and 15% more than any staff found in a run. A plain first staff grown to the owner's wand and x3.0 costs 4769 Heartwood: 19 won runs.

Every won run buys something you feel: 250 is, for example, five slots and five steps of mana. About half of the price without the damage is mana a second, which is also what decides whether a big build can keep firing.

**The panel, as built (KS6):** A on a staff in the rack's list opens its page: "Take it along" first, then each number as "now > next" with its price, and the Heartwood there is by its name. A on a number grows it a rung; the number glows gold and sparks rise from the staff on the rack. B goes back.

**Undoing:** once a staff has grown, its last row makes it as it was found and gives back all the Heartwood spent on it. It asks first. So trying something out never costs anything, and no staff is lost by it.

**What is seen of it:** each row of the rack and the Sendoff says the staff's damage, and a gold stone marks a unique one. The menu lies below the rack, and the staff looked at stands lifted on its hook in a light of the player's colour. (With four players the two upper menus still cover part of the rack.)

**Who may:** any player in the hub, for any staff on the rack, also one another player takes along; they hold it as it is now at once. The Heartwood is the save's. A unique staff's page has only "Take it along".

## Unique staffs

**One rule** (the owner, 2027-01-01: "Can any of the unique staffs be sigils instead? Why do we have two mechanics?"): **everything that changes how a staff works is a sigil; a staff is only its look, its numbers and the cards built into it.**

Built-in cards are modifiers, infusions or a trigger that every spell it casts has. They take no slot, they can't be taken out, and they show on the staff with their own card icons. Its numbers are fixed: nothing of it grows. It hangs on the rack like any other, once sent home.

| Staff | From | What it does | Status |
| --- | --- | --- | --- |
| **The Wellspring** | The third place on | Huge mana, weak hits: 20–24 slots, 800–900 mana, 300–700 a second, damage x0.3–0.5. Nothing built in | In the game |
| **The Last Word** | The Last Mourner; the second place on | Comes with the sigil **Last Word**. 8 slots, 300 mana, 25 a second | In the game |
| **The Broomstick** | Old Broom; the first place on | Built-in +2 and Broadside: a spell that shoots sends three side by side, like a broom's sweep; a swing, a slam or a wall comes three times, as with +2 in a slot; a Pulse or a move takes neither. Its extra shots cost mana, as +2's always do. 7 slots, 250 mana, 22 a second | In the game |
| **Five more bosses' staffs** | The Castaway, the Lightning Rod, the Favourite, the Shears, the Wizard | Built-in Deflect and Bigger; +2 and Fence; +2 and Orbit; Mirror and Snip; Echo and Faster Casting. The first two and the Shears' from the second, fourth and third place on; the Favourite's Crown and the Wizard's Old Hat are in no pick but hang on the rack once their boss falls (below) | In the game |
| **The Good Leg** | The Crutch | Comes with the sigil **Travel Light**. 7 slots, 260 mana, 22 a second | In the game |

**The two sigils they come with.** Each is on its staff as the boss leaves it, and in no chest or shop. It can be taken off and put on any other staff, an upgraded kept one too; the staff without it is a staff with its numbers. It counts among the staff's three sigils, no two the same, and goes home with the staff it is on.

| Sigil | What it does |
| --- | --- |
| **Last Word** | Each kill casts the whole spell again from where the enemy fell, free of mana, and so on from kill to kill until one kills nothing |
| **Travel Light** | Every spell deals 25% more damage for each empty slot of the staff. No limit: one card in 25 slots hits seven times as hard |

With the other sigils: one that casts the staff by itself casts it as they make it; the Staff Souls' ghosts cast it so too; a Copycat's copied spell is cast again by its kills, and is as strong as the staff's own empty slots make it.

**How you get one.** One of the three staffs a boss leaves a player is a unique with a chance of 20% (one roll for each offer a player gets, a reroll's too, not one a staff), so about every fifth pick there holds one. Which one: half the time the fallen boss's own, else any whose place in the run has come, each as likely (`content/staff_rolls/boss.tres`: `rare_chance`, `rare_own`; each unique's roll file: `boss_from`, `boss_of`).

**Straight home.** The Favourite's and the Wizard's falls leave no pick, so the first time a save beats one, its staff hangs on the rack at once (the owner, 2027-01-01: "The first time you beat them, their staff goes straight onto the rack in the hub"; `StaffBase.home_from`, `hud/panels/boss_gifts.gd`). One for the save, which online is the host's. A save that beat them before gets it as it is opened. The run's end says so with the staff's picture, and in the hub it comes down on its hook. These two have hooks of their own (14 in all, 12 for what is sent), so a full rack never keeps one out, and no staff sent home takes their place. Should one not be there, the next fall of its boss brings it back.

A unique is known by `StaffBase.unique`, nothing else. It is never on the ladders, and the Sendoff sends it like any other.

**How they are made.** One mechanism for all built-in cards, no code asks which staff it is: the staff's data lists its built-in cards, and the compiler adds them to every spell as it adds a relic's graft (`StaffBase.built_in`, `CardGraft`; content/wizard/README.md). What a sigil makes of a staff's spells goes the same way, from the sigil's data (`SigilBase.grafts`, `empty_slot_damage`, `StaffShaping`; content/sigils/README.md).

**Two ideas became sigils,** for any staff: one that casts as its holder dashes, from where the dash began (Left Behind, `content/sigils/left_behind/`), and one whose staff's swings send their edge flying, with every shot card in the spell on it (Flying Edge, `content/sigils/flying_edge/`; [CARRIERS.md](../CARRIERS.md), "A strike's flying edge"). **Reactions that spread** become a card, Outbreak (KS9).

**Why a grown staff wins in the end.** A unique's numbers stay what they are. A grown staff reaches 25 or more slots, 720 mana a second and x3.0, and a good row of 25 cards does more than one or two built in. Until about the third or fourth won run the unique is ahead for the build it fits. The Wellspring pays for its slots and mana with about a sixth of a found staff's damage.

## Balance, measured

Measured before damage could grow: "fully grown" is the other four numbers. Main at 7d0afcc09, a chamber run's first place, the fighter bot, two starter builds, each staff holding the same four starting cards; two or three seeds each. Players could not fall, so "90, not beaten" means the time ran out. Seconds to clear:

| Fight | Players | Build | Starter staff (6 slots, x1) | Good found (16 slots, x2.4) | Fully grown (25 slots, x2.4) | Wellspring (22 slots, x0.4) |
| --- | --- | --- | --- | --- | --- | --- |
| One strong foe | 1 | Bolts | 21.8 | 6.3 | 4.6 | 35.7 |
| One strong foe | 1 | Sword | 6.0 | 2.2 | 1.5 | 9.3 |
| One strong foe | 4 | Bolts | 4.2 | 2.3 | 1.6 | 7.7 |
| One strong foe | 4 | Sword | 3.7 | 1.8 | 1.6 | 5.1 |
| A crowd | 1 | Bolts | 3.7 | 1.5 | 1.7 | 7.7 |
| A crowd | 1 | Sword | 2.2 | 1.2 | 1.2 | 4.3 |
| A crowd | 4 | Bolts | 2.5 | 1.8 | 1.6 | 4.1 |
| A crowd | 4 | Sword | 2.2 | 1.5 | 1.6 | 3.0 |
| Old Broom | 1 | Bolts | 90, not beaten | 63.0 | 48.1 | 90, not beaten |
| Old Broom | 1 | Sword | 51.3 | 20.0 | 14.5 | 70.1 |
| Old Broom | 4 | Bolts | 73.5 | 26.2 | 20.7 | 90, not beaten |
| Old Broom | 4 | Sword | 20.9 | 10.2 | 8.0 | 36.3 |

Few seeds and a bot: good for "two or three times", not for a few percent.

- **A kept staff makes the first place 1.8 to 3.5 times as fast alone, and 1.4 to 2.8 times with four** (the good found staff against the starter's). That is what the owner asked for.
- **Growing it, without its damage, adds at most about half again there, and nothing against a crowd,** because the cards are not there to fill it. Growth pays late, where the row is full. This is the shape wanted: no run is won in the hub.
- **The Wellspring is weaker than the starter staff until it has cards.** With four cards it took from a third longer to twice as long, and the bolts did not beat Old Broom in time. It is a staff to grow into during a run, not an early winner.

**What still makes a run hard** (read from the game's numbers, not played): foes' health grows about 4.1 times from the first place to the last, and a boss of the Castle hits 1.8 times as hard. Found damage grows from x2.0 to x2.6 by then, so the lead in damage of a staff kept as found is gone where it gets hard, one grown to x3.0 is 15% ahead there, and your own health never came from the staff. The later places with full rows are not measured.

## Saves, online and several players on one machine

- **On one machine** the rack belongs to the save. Any player may send, take and grow, as any player may spend Runedust today.
- **Online** the host's save is the one that progresses (the owner's answer 9 of 2026-12-15). A guest may take a staff from the host's rack and send one to it. Bringing one's own may come later.
- **Old saves** start with an empty rack and no Heartwood. Bosses they have already beaten are read from the deeds they have done, where a deed says so; those pay from the next time. A boss no deed names counts as not beaten yet.
- **Newer saves in an older build:** unknown entries are kept, as the save does today.

What the save gets, in the `[meta]` part:

| Entry | What |
| --- | --- |
| `heartwood` | The number, and which runs' bosses have been paid |
| `beaten` | How often each boss was beaten, by its id |
| `rack` | A list of staffs: an id, the staff's kind, its name, its sigils, its eight numbers as they are now, the numbers it was found with, the Heartwood in it, and which staff of which run it was |

The whole rack is part of what a run starts with (`RunMeta`, in the replay's header), because the Sendoff must know whether it is full. That changes the replay's format number. `RunMeta`'s size limit of 4096 bytes is checked against 12 staffs and raised if needed.

## The rack, as built (KS4)

- It stands in the hub north of the Armory: a long rack with fourteen hooks, one a peg of the save's rack. A staff taken along is off its hook, and a pip on the lower board has the colour of the player who took it.
- A at it opens the player's own list. A on a staff takes it along, A again hangs it back, and another player's says whose it is. An empty rack says what it is for.
- The staff goes on the player's first hand and takes that staff's cards ("Equip + move cards"); the staff it replaces goes in the bag. Hung back, its cards go back on that staff (what never fitted stays in the bag). Dropped in the hub it hangs on the rack again, so nobody has one twice; in a run it is dropped and given away as any other. Another build picked at the Armory goes into the staff taken along.
- A staff from the rack carries its peg (`ItemStack.peg`) for the whole run, a saved one too. So the Sendoff knows it is home already, and a hub begun anew lays none on the floor beside the one on the rack.

## Steps

One pull request each, each playable by itself. The save and the room hang on no answer.

| Step | What | Waits for |
| --- | --- | --- |
| KS1 | **The save:** `heartwood`, `beaten` and `rack`, read and written strictly; old saves; `RunMeta` and the replay. No screen yet | – |
| KS2 | **The room's look:** the Sendoff as a room kind with its icon, slingshot and idle life, reached only by a dev command | – |
| KS3 | **Sending:** the panel, cards to the bag, the walking stick, the launch; the save keeper hangs the staff on the rack. Reached only by the trial run, whose staffs are not kept | – |
| KS4 | **The rack** in the hub and taking one along; the doors offer the Sendoff, not before: until then a staff sent home could not be had again | The Wellspring's panels |
| KS5 | **Heartwood:** bosses pay it, the hub shows it | – |
| KS6 | **Growing:** the ladders and the panel | – |
| KS6b | **Growing damage,** the fifth ladder | – |
| KS7 | **Built-in cards** on a staff; the Last Word and Old Broom's staff; one shared chance and the pick of which unique an offer holds | – |
| KS8 | **Snip,** a card: a hit that leaves a body with 10%, 15% or 19% of its health (levels 1 to 3) or less takes the rest, a boss's too, but not while a phase by its health is still to come | – |
| KS9 | **Outbreak,** a card: a reaction its hits set off also strikes every other foe within 96, 120 or 144 pixels (levels 1 to 3), each once | – |
| KS10 | **Five more bosses' staffs** | KS7, KS8 |
| KS11 | **The Good Leg** | KS7 |
| KS12 | **Two sigils:** a cast from where a dash began (Left Behind, built); then a swing's edge that flies (Flying Edge, built) | The Hammer's work in `gameplay/melee` |
| KS13 | **One rule:** the Last Word's and the Good Leg's powers are sigils their bosses leave on them | KS11 |

**How the parts stay apart:** the room only sends the event "this staff goes home". The save keeper is the one that writes. The rack is one more place in the hub's menus (`PlaceRow`), the ladders are a data file, and a unique is a folder. None of them knows another.

**What is tested:** a save there and back, also an old, a full and a broken one; a run replayed with a kept staff gives the same state; a staff sent, left, gone on with and sent again arrives once; the last staff sent still leaves a working spell; four players sending at once; the first win over a boss pays none and the second pays; growing and taking down gives back the same Heartwood; each unique against the same row in a plain staff.

## Lines of the vision that change

In [DESIGN.md](../DESIGN.md), when the owner approves:

- **Staffs:** add that one staff a player can be kept between runs, grown in the hub, and that unique staffs have fixed numbers and, most of them, cards built in.
- **"Growing power fantasy: weak at the start, overpowered by the end"**, with "small permanent boosts" across runs: a kept staff is a large one. The line becomes: weak in the first runs; later the early places are quick, and the hard part starts deeper.

## Decided since (2027-01-01, by the orchestrator, for the owner to turn)

- A kept staff is always back on the rack, also after a lost run.
- Its sigils stay on it.
- A friend who joins online takes one from the host's rack in the first version, and brings none of their own.
- The currency's name is Heartwood.
- The Wellspring may be weak at the start of a run.

## Open questions for the owner

The first answers are all under "Owner decisions".

None open.
