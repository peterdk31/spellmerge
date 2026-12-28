# Resistances: fire, frost and lightning

**Status:** built. The owner, 2026-12-28, on the table: "Yes, build it"; on the look: "A, the number itself"; on the boss's bar: "Only once you've found out".

The owner, 2026-12-28, on ice holding bosses still: "Leave it! But some bosses should have higher resistance against different elements. So some bosses are harder to freeze and some are not. So that's a new stat for all enemies and players to have. Fire resistance and frost resistance (any more needed for now?)". Then, by choice: "Fire, frost and lightning"; "Shorter effect and less damage"; weaknesses: "Yes, a few obvious ones"; players: "Only the number for now". No rule makes a second freeze shorter than the first ("Leave it").

## The rule

1. Every enemy, boss and player has one number each for fire, frost and lightning; 0 is nothing, above 0 resists, below 0 is a weak spot.
2. The element's effect (burning; slowed and frozen; charged) lasts that share shorter: 0.3 is 30 % shorter, 1 never takes it. A weak spot of 0.25 makes it last 25 % longer.
3. The element's damage goes down by **half** that share, and **never by more than a quarter**. A weak spot counts whole: 0.25 is 25 % more.
4. A hit of several elements is shared equally between them, so a fire and wind shot loses only its fire half. Plain hits, wind, water and void are never touched.
5. It is the same for everything an element does: shots, beams, swings, blasts, pools, burning ticks, sparks and reactions.

Why half, and a quarter at most: the bosses already resist up to 0.6 of a freeze's time and the wizard all of it. As damage that would make a frost staff useless against them. With this rule the wizard still can't be frozen, and a pure frost staff still does three quarters of its damage to him.

| Number | Effect lasts | Damage |
| --- | --- | --- |
| -0.5 | 150 % | 150 % |
| -0.25 | 125 % | 125 % |
| 0.2 | 80 % | 90 % |
| 0.3 | 70 % | 85 % |
| 0.5 | 50 % | 75 % |
| 0.6 | 40 % | 75 % |
| 1 | never | 75 % |

**How it adds up.** The caster's power, a hex and a daze's extra damage are multiplied in as before; then a ward relic takes its share (all of it, as today), then the resistance, then the most one cast may do (the wizard's cap), then health. The stagger meter fills by what was left. A reaction takes the mean of those of its two elements that have a number: Overload, of fire and lightning, half of each. A slam, a touch and a fall are no element's.

**Two older systems are gone.** `resist_burn`, `resist_chill` and `resist_static` became `resist_fire`, `resist_frost` and `resist_lightning`; the Topiary's own `weak_to` (fire, double) became `resist_fire = -0.5`. It is not double any more, but its burn now grows too, in time and in each tick.

## The table

Each number is fire / frost / lightning; `-` is 0. An elite has its enemy's numbers. The dummies have none.

### Enemies (14 of 30 have any)

| Enemy | Fire | Frost | Lightning | Why, from its look |
| --- | --- | --- | --- | --- |
| Cinder Rod | 0.3 | -0.25 | - | it is on fire |
| Fallen Flame | 0.3 | -0.25 | - | it is on fire |
| Torch | 0.3 | -0.25 | - | it is on fire |
| Candelabra | 0.3 | -0.25 | - | three burning candles |
| Rime Crook | -0.25 | 0.3 | - | covered in ice |
| Fallen Frost | -0.25 | 0.3 | - | an ice crystal |
| Snow Globe | -0.25 | 0.5 | - | full of snow |
| Moth Rod | -0.25 | - | - | a moth to a flame |
| Shepherd | -0.25 | 0.2 | - | wool: it burns, and keeps the cold out |
| Storm Fork | - | - | 0.3 | it sparks |
| Fallen Storm | - | - | 0.3 | it sparks |
| Paddle | 0.2 | - | -0.25 | dripping wet |
| Rain Stick | 0.2 | - | -0.25 | full of water |
| Watering Can | 0.2 | - | -0.25 | full of water |
| Topiary | -0.5 | - | - | leaves and twigs |

Nothing: Blowpipe, Bone Husk, Bone Scepter, Crypt Mite, Dibber, Door Knocker, Feather Duster, Grave Lantern, Hoe, Latchkey, Pallbearer, Palm Crook, Parasol, Spitter, Splinter, Tomb Cudgel.

### Mini bosses and what they are made of

| | Fire | Frost | Lightning | Frost today | Why |
| --- | --- | --- | --- | --- | --- |
| The Bound Three | 0.3 | 0.3 | - | 0.3 | a fire staff and an ice staff in one knot |
| Flare Staff | 0.3 | -0.25 | - | 0 | it is on fire |
| Rime Staff | -0.25 | 0.3 | - | 0 | covered in ice |
| Cairn Staff | - | - | - | 0 | a plain stone |
| The Spade | 0.3 | - | - | 0.3 | bare iron and earth: nothing to burn. **Easy to freeze** |
| The Fishing Rod | 0.3 | - | -0.25 | 0.3 | soaked through. **Easy to freeze** |
| The Snuffer | 0.5 | - | - | 0.3 | putting out fire is its work. **Easy to freeze** |
| The Rake | - | 0.3 | - | 0.3 | left out all winter |

### Bosses

| | Fire | Frost | Lightning | Frost today | Why |
| --- | --- | --- | --- | --- | --- |
| The Old Broom | **-0.25** | 0.6 | - | 0.6 | dry straw: it burns, and has no water to freeze. **Hard to freeze** (today it resists fire by 0.3) |
| The Last Mourner | - | 0.6 | - | 0 | a ghost, as cold as its grave. **Hard to freeze** |
| The Castaway | 0.2 | - | **-0.25** | 0.6 | wet from the sea, and made for the sun. **Easy to freeze** |
| The Shears (both halves) | 0.2 | 0.4 | **-0.25** | 0.6 | cold steel, which lightning loves |
| The Lightning Rod | - | 0.2 | 0.6 | 0.4 | lightning is its food |
| The Crutch | 0.3 | - | - | 0.4 | the warm one of the two. **Easy to freeze** |
| The Cane | - | 0.6 | - | 0.6 | the cold one. **Hard to freeze** |
| The Favourite | 0.2 | 0.4 | 0.2 | 0.4 | the wizard's best staff: a little of everything |
| The Wizard | - | 1 | - | 1 | nothing stops him |

## How a player sees it

Pictures from the game, on the branch `shots/claude/resistances` (`numbers.png`, `crowd.png`, `boss_bar.png`).

- **The number itself:** a resisted hit's number is small and dull; a weak spot's is half as big again with the element's sign before it (a flame, a snowflake, a bolt). Nothing is added for a resisted hit, so a crowd gets quieter, not louder. A crowd hit on its weak spot at once: the big numbers are moved up over each other instead of standing on one another. A hit of several elements shows the one that made the difference.
- **The boss's bar, only what was found out:** after the name, a sign for each element it resists (one shield, two from 0.5) or is weak to (arrows). It comes in, eased, with the first hit of the fight that shows it, whoever's it was; an element that does nothing special shows nothing. It is remembered in the save, so the next time that boss comes its known signs stand there from the start. Online, everyone sees what this fight has found while they were there and what their own save knows (one who joins in the middle of a fight sees the rest with the next such hit). Both of a pair keep their own.

None of it rests on colour alone: size, sign and shape say it too. With the damage numbers switched off, an ordinary enemy shows nothing but how long it burns or stays frozen; a boss's bar still does.

**How it is built.** Combat says, round the body's `damaged`, how many times the damage was done and by which elements (`Stats.told_times`, `told_elements`: the view's only, never hashed). `DamageNumbers` makes a kind of number of it (`NUMBER_WEAK`, `NUMBER_RESISTED`), `BossPresence` tells the bar (`boss_elements_told`, `boss_element_struck`), the save keeper remembers (`SaveMeta.BOSS_SIGNS`). Nothing the simulation does reads any of it. The two looks not chosen were a mark beside every number, and a sign over the body.

**Sound:** a dull clink for a resisted hit and a bright hiss for a weak spot would help, once a frame at most. The sounds are another task's; not part of this one.

## What else must know

- **Players** have the three numbers, 0 (`Stats.resist`): state, hashed and in snapshots like the rest. A relic or a card that changes them later writes that array and nothing else. The three ward relics stay full safety.
- **AI:** no enemy or bot chooses a staff by what its target is weak to, so nothing changes. A foe that did would read `Stats.times_of`.
- **Spell atlas:** it holds no enemies; there is no bestiary. Nothing to add.
- **Card texts:** unchanged; none says how much an enemy takes.
- **Tombstones and dug graves** take no status (their stone resists all of it), so an element's hits now do a quarter less to them.
- **Merged hits:** Combat tells the room of a resisting body as the hits it takes least of, so no shot flies past one that still stands. No native kernel counts damage, so none changes.

## Balance

Measured with the bots, `main` against this, the same seeds (2026-12-28).

**A normal run is the same.** Two bots with their usual staffs (one has a frost staff, one a fire staff), kept standing, the first 900 seconds of a chamber run, four seeds (`playtest.gd --run=chambers --players=2 --measure --grown --sturdy=1000 --limit=900`):

| | Before | After | |
| --- | --- | --- | --- |
| The first three levels, or 900 s | 3534 s | 3506 s | -0.8 % |
| Their bosses' fights | 1354 s | 1342 s | -0.9 % |
| Health lost | 26151 | 25263 | -3.4 % |

One seed's health lost moves by up to a fifth either way, so the two bosses that moved most were fought eight times more each by two bots (`shot_boss_fight.gd --players=2 --grown=1 --read`): the Castaway +1 % in time and the same health lost, the Last Mourner -2 % and +3 %.

**A staff of one element feels it, and wins what it won before.** One bot whose attack is all fire, all frost or all lightning, once against each boss whose number changed for it (24 fights): it won 16 before and 18 now, and every one it won before. Frost against those hard to freeze is slower (the Last Mourner 142 to 191 s, the Shears 124 to 165 s, the Old Broom 105 to 114 s); on a weak spot it is quicker (lightning on the Castaway 125 to 95 s, and fire now beats the Old Broom, which it lost to before). One fight each, so a single number says little.

**The web build is as fast.** `tools/web_budget.py`, one run at a time in turns with `main`, nothing else running: "4p apart equal web" (8 runs each) has a median frame of 44.1 ms before and 42.9 ms after, and a tick of 19.5 and 20.0 ms, with single runs between 39 and 54 ms; "4p garden foes web" (3 runs each) 34.7 and 33.1 ms, a tick of 15.2 and 16.2 ms. No difference larger than that spread.
