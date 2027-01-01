# Kept staffs: send one home, grow it, and staffs with a trick of their own

**Status (2027-01-01): being built**, a step at a time ("Steps"): KS1 to KS6 are made, with the plan's recommended answers where the owner's are still out ("Open questions for the owner"). It builds on meta progression ([meta-progression.md](meta-progression.md)), chamber runs ([chamber-runs.md](chamber-runs.md)) and the world run. An earlier plan of the same idea (pull request #1969, 2026-12-30) was written before the owner's answers below; this one takes its place and keeps its best part, a unique's power said in one short sentence.

## What the owner asked (2027-01-01)

> "Can you entertain my new idea about keeping and then upgrading your staffs as meta progression. When allowed to keep staffs, unique staffs (that can't be upgraded), but with special abilities could also be introduced. They could make certain builds easier to go for, but truly late game a good upgraded staffs built correctly outperforms all"

## Owner decisions (2027-01-01, through the orchestrator)

1. **How a staff is kept:** "A new sacrifice room will allow you to give it up for the current run and send it to the hub".
2. **What growing costs:** "A new meta currency given after defeating a boss for the second time and onwards". The first time a save beats a boss pays none; every time after does.
3. **How strong it is in the next run:** full damage from the start. "Your staff is exactly as you left it. The early places become easy, and you rush through them to where it gets hard."
4. **The Wellspring is the first unique staff:** not upgradable, and "let it keep it's slots. Staffs can be upgraded to have more than 25 slots".

## In short

- In a run you find a room with a giant slingshot, **the Sendoff**. Put a staff in it and it flies home. You play the rest of the run without it.
- In the hub it hangs on **the rack**, without cards. Each player may take one along into the next run, exactly as it is.
- Bosses this save has beaten before leave **Heartwood**. At the rack you spend it on what the staff should have more of: slots, mana, mana a second, or a shorter recharge.
- **Unique staffs** come from certain bosses. Their numbers never change, and each bends one rule.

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
- **Damage cannot be grown** (question 1). A staff's damage is what it was found with, and strong damage is only found late. So a spare is not worth sending: a spare found at x1.4 stays x1.4 for ever. The staff worth keeping is the one that carries you right now.
- A staff with better numbers also starts higher on the price ladder: the best late staff reaches the same goal for 1364 Heartwood where a plain first one needs 1819.
- You meet the rest of the run, the Wizard too, without it.

**What happens with the cards.** They move to your bag, in order. The staff's name and its sigils go with it. Any staff may be given, also the last one. If your hands would be empty, the room gives you **a walking stick** (4 slots, 100 mana, 10 mana a second, normal damage) and your cards move into it by the same rule that moves cards between staffs today (`CardMove.plan`), with one thing added: the first slot gets a card that casts something by itself and that the stick's mana can pay for, a Bolt if you own none. So nobody leaves the room unable to fight.

**What cannot be sent:** a staff that came from the rack this run. It is home already. The panel says so.

**When it counts.** When the run can no longer go back to before it. A saved run goes on from its last new room, where the staff is in hand again, so the save hangs it on the rack as the next new room is written, or as the run ends, won, lost or given up. Whoever quits before that and goes on finds the staff in hand and can send it again. So nobody can copy a staff by quitting, and none is ever lost.

## A kept staff in a run

- **It is lent.** The rack's staff never leaves the save; the run plays with a copy. Win, die, drop it, give it to a friend: it hangs on the rack afterwards. Whatever a run changes about it ends with the run.
- **One each.** Every player takes at most one along, and one staff goes with one player. Two would leave no reason to look at the staffs a run offers.
- **With the Armory.** It takes the place of your starter build's main staff. The build's cards move into it in order, and the replaced staff goes in your bag. So you start with a strong staff and the same few cards as ever: the missing cards are what keeps a run a run.
- **It cannot be sold.**
- **The rack** has 12 pegs, shared by everyone who plays on the save. When it is full, the Sendoff asks which staff the new one replaces. A staff taken down for another gives back all the Heartwood put into it, and growth can be undone at the rack, so trying something out never costs anything.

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

Four numbers can grow. Each has a fixed ladder; one step takes the staff to the next rung above what it has. The price belongs to the rung, so a better find has less left to pay.

| Number | Rungs, with the price of reaching each |
| --- | --- |
| Slots | 10: 8 · 11: 9 · 12: 10 · 13: 11 · 14: 12 · 15: 14 · 16: 15 · 17: 17 · 18: 19 · 19: 20 · 20: 25 · 21: 25 · 22: 30 · 23: 35 · 24: 35 · 25: 40 · 26: 45 · 27: 50 · 28: 55 · 29: 65 · 30: 70 · 31: 80 · 32: 90 · 33: 100 · 34: 110 · 35: 120 · 36: 135 · 37: 150 · 38: 170 · 39: 190 · 40: 210 |
| Mana | 350: 12 · 400: 15 · 450: 18 · 500: 20 · 560: 30 · 630: 35 · 700: 45 · 780: 55 · 870: 65 · 970: 80 · 1080: 100 · 1200: 125 |
| Mana a second | 50: 11 · 60: 14 · 75: 18 · 95: 20 · 120: 30 · 150: 35 · 185: 45 · 230: 55 · 290: 70 · 360: 85 · 450: 105 · 570: 135 · 720: 165 · 900: 210 |
| Recharge, seconds | 0.5: 14 · 0.4: 19 · 0.3: 25 · 0.25: 40 · 0.2: 55 · 0.15: 75 · 0.1: 105 · 0.05: 145 |

Rungs below these matter only for a staff from the first place. Slots: 5: 5 · 6: 5 · 7: 6 · 8: 6 · 9: 7. Mana: 100: 4 · 150: 5 · 200: 6 · 250: 8 · 300: 9. Mana a second: 10: 3 · 15: 4 · 20: 5 · 25: 6 · 30: 7 · 40: 9. Recharge: 1.0: 5 · 0.8: 7 · 0.6: 10. The ladders are data (`staff_upgrades.tres`), so a price is changed without code. Slots stop at 40 because the panels show at most 40 (the Wellspring's work); the others end where the table does and can be continued in the file.

**What never grows:** damage, wind-up, wait before the first cast, and spread. They are what makes one find different from another.

**How long it takes** to grow a staff to the wand the owner showed (25 slots, 870 mana, about 720 mana a second, 0.1 s recharge):

| You start from | Heartwood | Won runs | Runs that end after the fourth boss |
| --- | --- | --- | --- |
| A plain staff from the first place (6 slots, 120 mana, 12/s, 0.6 s) | 1819 | 7.3 | 26 |
| The first place's best (12, 300, 40/s, 0.3 s) | 1656 | 6.6 | 24 |
| A good one from the third place (13, 330, 45/s, 0.3 s) | 1645 | 6.6 | 23.5 |
| A good late one (15, 400, 50/s, 0.25 s) | 1541 | 6.2 | 22 |
| The best late one (16, 450, 60/s, 0.15 s) | 1364 | 5.5 | 19.5 |

"Won runs" counts whole wins at 250, once every boss has been beaten before; the first wins on the way there pay less.

Every won run buys something you feel: 250 is, for example, five slots and five steps of mana. About half of the whole price is mana a second, which is also what decides whether a big build can keep firing.

**The panel, as built (KS6):** A on a staff in the rack's list opens its page: "Take it along" first, then each number as "now > next" with its price, and the Heartwood there is by its name. A on a number grows it a rung; the number glows gold and sparks rise from the staff on the rack. Its damage is said under the name, "as it was found". B goes back.

**Undoing:** once a staff has grown, its last row makes it as it was found and gives back all the Heartwood spent on it. It asks first. So trying something out never costs anything, and no staff is lost by it.

**What is seen of it:** each row of the rack and the Sendoff says the staff's damage, which never grows, and a gold stone marks a unique one. The menu lies below the rack, and the staff looked at stands lifted on its hook in a light of the player's colour. (With four players the two upper menus still cover part of the rack.)

**Who may:** any player in the hub, for any staff on the rack, also one another player takes along; they hold it as it is now at once. The Heartwood is the save's. A unique staff's page has only "Take it along".

## Unique staffs

Each is fixed: no number grows. Each bends one rule, said in one sentence under its name. Each belongs to a boss. They hang on the rack like any other, once sent home.

| Staff | From | Look | Slots, mana, mana/s, recharge, damage | Its one rule | The build it opens |
| --- | --- | --- | --- | --- | --- |
| **The Wellspring** (being built) | Castaway | A spring welling from its head | 20–24, 800–900, 300–700, short, x0.3–0.5 | None: huge mana, weak hits | Long rows, many small hits |
| **The Besom** ★ | Old Broom | A bound broom head, bristles fanned | 10, 260, 35, 0.4 s, x1.6 | "Cards before a Double or Triple change every spell it casts." | Many carriers at once without paying for each modifier twice |
| **The Last Word** ★ | Last Mourner | A black veil and one candle | 10, 300, 35, 0.4 s, x1.7 | "A foe it kills casts the spell again from where it fell." | Crowd chains |
| **The Conductor** ★ | Lightning Rod | A copper rod, sparks between two prongs | 12, 380, 50, 0.25 s, x2.0 | "Everything it casts is lightning too." | Reactions: each other infusion now makes one alone |
| **The Good Leg** | Crutch | A polished wooden leg with a brass foot | 12, 350, 45, 0.3 s, x1.2 | "Each empty slot makes its spells 25% stronger." | One or two cards, hit hard |
| **The Pair** | Shears | Two blades crossed at a rivet | 12, 380, 50, 0.3 s, x1.3 | "It casts its row from both ends at once." | Two spells at a time |
| **The Long Train** | The Favourite (boss) | A velvet train held up by little hands | 16, 420, 55, 0.3 s, x1.8 | "A trigger carries everything that comes after it." | Deep triggers, whole spells inside spells |
| **The Favourite** (in the game today) | The Wizard | As today, napping | 20, 400, 6, 3 s, x2 | "Its first card is cast along with every spell." | One loved card in everything |

★ built first after the Wellspring (question 4). They cover three bosses far apart (places 1, 2 and 5), and two of the three need little more than what relics can do already.

**How you get one: one rule for all of them** (the Wellspring's own, 20% a pick, made the rule of every unique). From the third place on, one of the three staffs a boss leaves a player is a unique with a chance of 20% (one roll for each offer a player gets, a reroll's too, not one a staff), so about every fifth pick there holds one.

*As built, with the Wellspring alone:* its roll file names the place and the chance, and any boss may leave it. Which of several it is, below, is not built: today each such file would roll a chance of its own.

- Which one: the boss's own, if it has one.
- Else any whose boss this save has beaten before. So the Besom lies in later chests once Old Broom was beaten, and the staffs of the Favourite boss and the Wizard come in later runs.
- The Wellspring is the Castaway's by the table, and the one unique a new save can find at any of those chests, as it is being built now.
- A unique is known by `StaffBase.unique`, nothing else. It is never on the ladders, and the Sendoff sends it like any other.

**How they are made.** No code asks which staff it is. A staff's data gets a list of general rules, each a resource the compiler reads as it reads a relic's graft (`CardGraft`) today:

| Rule | Who uses it | Exists today |
| --- | --- | --- |
| An infusion added to everything cast | The Conductor | Nearly: a relic's graft adds a modifier or a trigger, not yet an infusion |
| A kill casts a copy | The Last Word | Yes, as a relic's graft with a trigger |
| Cards before a multicast reach the whole group | The Besom | No: compiler |
| Strength by empty slots | The Good Leg | No: a small sum when the staff is read |
| The first card joins every group | The Favourite | No: compiler |
| A second cursor from the far end | The Pair | No: compiler, the largest |
| A trigger takes the rest of the row | The Long Train | No: compiler |

The compiler ones wait until the copy cards are merged, since both change the same file.

**Why a grown staff wins in the end.** But for the Wellspring and the Favourite, a unique stops at 10 to 16 slots and 35 to 55 mana a second. A grown one reaches 25 or more slots and 720, with a found x2.4 or x2.6. Until about the third or fourth won run the unique is ahead for the build it fits; after that only its rule is left, and a good row of 25 cards does more than one rule. The Wellspring pays for its slots and mana with about a sixth of a found staff's damage; the Favourite pays with its nap.

## Balance, measured

Main at 7d0afcc09, a chamber run's first place, the fighter bot, two starter builds, each staff holding the same four starting cards; two or three seeds each. Players could not fall, so "90, not beaten" means the time ran out. Seconds to clear:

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
- **Growing it adds at most about half again there, and nothing against a crowd,** because the cards are not there to fill it. Growth pays late, where the row is full. This is the shape wanted: no run is won in the hub.
- **The Wellspring is weaker than the starter staff until it has cards.** With four cards it took from a third longer to twice as long, and the bolts did not beat Old Broom in time. It is a staff to grow into during a run, not an early winner.

**What still makes a run hard** (read from the game's numbers, not played): foes' health grows about 4.1 times from the first place to the last, and a boss of the Castle hits 1.8 times as hard. Found damage grows from x2.0 to x2.6 by then, so a kept staff's lead in damage is gone where it gets hard, and your own health never came from the staff. The balance step measures the later places with full rows before the prices are final.

## Saves, online and several players on one machine

- **On one machine** the rack belongs to the save. Any player may send, take and grow, as any player may spend Runedust today.
- **Online** the host's save is the one that progresses (the owner's answer 9 of 2026-12-15). A guest may take a staff from the host's rack and send one to it. Bringing one's own may come later.
- **Old saves** start with an empty rack and no Heartwood. Bosses they have already beaten are read from the deeds they have done, where a deed says so; those pay from the next time. A boss no deed names counts as not beaten yet.
- **Found Favourites:** a save that found the Favourite keeps it as it does now; it becomes a unique with its rule.
- **Newer saves in an older build:** unknown entries are kept, as the save does today.

What the save gets, in the `[meta]` part:

| Entry | What |
| --- | --- |
| `heartwood` | The number, and which runs' bosses have been paid |
| `beaten` | How often each boss was beaten, by its id |
| `rack` | A list of staffs: an id, the staff's kind, its name, its sigils, its eight numbers as they are now, the numbers it was found with, the Heartwood in it, and which staff of which run it was |

The whole rack is part of what a run starts with (`RunMeta`, in the replay's header), because the Sendoff must know whether it is full. That changes the replay's format number. `RunMeta`'s size limit of 4096 bytes is checked against 12 staffs and raised if needed.

## The rack, as built (KS4)

- It stands in the hub north of the Armory: a long rack with twelve hooks, one a peg of the save's rack. A staff taken along is off its hook, and a pip on the lower board has the colour of the player who took it.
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
| KS4 | **The rack** in the hub and taking one along; the doors offer the Sendoff, not before: until then a staff sent home could not be had again | Question 3; the Wellspring's panels |
| KS5 | **Heartwood:** bosses pay it, the hub shows it | Question 2 |
| KS6 | **Growing:** the ladders and the panel | Questions 1 and 2 |
| KS7 | **The next uniques**, the ones the owner picks. A unique is data already, made with the Wellspring: a roll file with `boss_from` and `boss_chance` (`content/staff_rolls/`), its staff marked `StaffBase.unique`. With the second one come the one chance for all of them and which it is ("How you get one"); a staff's own rule comes with the first that needs one | Question 4 |
| KS8 | **The Besom**, and the Favourite as a unique | Question 4; copy cards |
| KS9 | **Balance:** the later places with full rows, one and four players; prices set | KS6 |
| KS10 | The Good Leg, the Pair, the Long Train, one pull request each | KS7 |

**How the parts stay apart:** the room only sends the event "this staff goes home". The save keeper is the one that writes. The rack is one more place in the hub's menus (`PlaceRow`), the ladders are a data file, and a unique is a folder. None of them knows another.

**What is tested:** a save there and back, also an old, a full and a broken one; a run replayed with a kept staff gives the same state; a staff sent, left, gone on with and sent again arrives once; the last staff sent still leaves a working spell; four players sending at once; the first win over a boss pays none and the second pays; growing and taking down gives back the same Heartwood; each unique against the same row in a plain staff.

## Lines of the vision that change

In [DESIGN.md](../DESIGN.md), when the owner approves:

- **Staffs:** add that one staff a player can be kept between runs, grown in the hub, and that unique staffs bend one rule.
- **"Growing power fantasy: weak at the start, overpowered by the end"**, with "small permanent boosts" across runs: a kept staff is a large one. The line becomes: weak in the first runs; later the early places are quick, and the hard part starts deeper.

## Decided since (2027-01-01, by the orchestrator, for the owner to turn)

- A kept staff is always back on the rack, also after a lost run.
- Its sigils stay on it.
- A friend who joins online takes one from the host's rack in the first version, and brings none of their own.
- The currency's name is Heartwood.
- The Wellspring may be weak at the start of a run.

## Open questions for the owner

Until they are answered, what is recommended is built, in data that is easy to turn.

1. **Can a staff's damage be grown too?** Recommended: no. Then only a strong find has high damage, and giving it up is a real choice. If damage could grow, you would always send a spare and grow it.
2. **Is the speed right?** Recommended: yes, with about six won runs to grow a good late staff to the 25-slot wand you showed. Each won run pays 250 Heartwood.
3. **Where should the Sendoff be?** Recommended: sometimes behind a door in places 2, 3 and 4, and always offered once in the Castle before the last bosses. So everyone who gets far can keep something.
4. **Which unique staffs come first after the Wellspring?** Recommended: three new ones, the Besom (from Old Broom), the Last Word (from the Last Mourner) and the Conductor (from the Lightning Rod). The Favourite staff, today's reward for beating the Wizard, then becomes a unique too: it can't be grown, and it gains a new power: its first card is cast along with every spell.
