# Resistances: fire, frost and lightning

**Status:** the stat and the rule are built. The table and the look below wait for the owner.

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

Pictures from the game, on the branch `shots/claude/resistances`. In each a staff of fire hits, then one of frost.

- **A, the number itself (proposed), `ways_a.png`:** a resisted hit's number is small and dull; a weak spot's is half as big again with the element's sign beside it (a flame, a snowflake, a bolt). Nothing is added for a resisted hit, so a crowd gets quieter, not louder. `ways_crowd_a.png` is a staged, packed crowd of 24, all hit at once: the worst case.
- **B, a mark beside the number, `ways_b.png`:** every number keeps its size; a shield after a resisted one, two arrows after a weak one. Exact, but it adds a sign to every such hit.
- **C, a sign over the body, `ways_c.png`:** the element and a shield or arrows over the enemy when it is hit, the numbers as today. It works with the numbers switched off, but covers heads and competes with the stagger bar.
- **The boss's bar, with any of them, `ways_bar.png`:** after the name, a sign for each element it resists (one shield, two from 0.5) or is weak to (arrows).

None of them rests on colour alone: size, sign and shape say it too. With the damage numbers switched off, A and B show nothing on ordinary enemies; their look and how long they stay frozen are what is left.

**Sound:** a dull clink for a resisted hit and a bright hiss for a weak spot would help, once a frame at most. The sounds are another task's; not part of this one.

## What else must know

- **Players** have the three numbers, 0 (`Stats.resist`): state, hashed and in snapshots like the rest. A relic or a card that changes them later writes that array and nothing else. The three ward relics stay full safety.
- **AI:** no enemy or bot chooses a staff by what its target is weak to, so nothing changes. A foe that did would read `Stats.times_of`.
- **Spell atlas:** it holds no enemies; there is no bestiary. Nothing to add.
- **Card texts:** unchanged; none says how much an enemy takes.
- **Tombstones and dug graves** take no status (their stone resists all of it), so an element's hits now do a quarter less to them.
- **Merged hits:** Combat tells the room of a resisting body as the hits it takes least of, so no shot flies past one that still stands. No native kernel counts damage, so none changes.

## Left to do

1. The owner's word on the table and the look.
2. The table into the data, with a test over every enemy; the look; the READMEs.
3. **Balance, not measured yet:** whole runs and boss fights by the bots before and after, with mixed staffs and with one-element staffs. A normal run's length and lost health stay within about 5 %.
4. The web benchmark's 4p rows in turns with `main`.
