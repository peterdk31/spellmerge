# How easy a chamber run is to steer into a build

The owner, 2026-12-30: "I think we need a way to 'measure' how easy/difficult it is to get a good run going. Atm it is kinda hard to tune into a specific build ie. Getting the cards that I want." This page says how it is today, what a few changes would do, and what I would do. Nothing in the game is changed by it. The bench is `tests/bots/build_odds.gd` ([tests/bots/README.md](../../tests/bots/README.md), "Steering a run into a build").

**The target** (the owner, 2026-12-30): a player who steers toward one build has it working by the end of the second place, the Graveyard, in about 2 of 3 runs. About 9 in 10 is too easy: runs would feel alike. What the owner misses most is certain modifiers and the carrier wanted.

- **A build** is a core (say Bolt, Homing and more shots), cards that support it, and keys worth merging up. **Good** is the core and three supports. There are nine: burning pools, spinning blades, hit and burst (triggers), seeking bolts, the long beam, rolling saws, deep freeze, circling shots (Orbit) and a totem nest.
- **Two players** take the best card for their build from every chest and shop. One also picks the doors for it, from what the signs show; the other goes through any door.

## Today

Everything unlocked, one player, 60 seeds of each build. "± 3" is the standard error: two figures less than about 8 apart may well be the same.

- **Just under the target: 61 % ± 3** of the runs are good by the end of place 2 for the player who steers. Through any door it is 34 % ± 4, so choosing doors is worth 27 points.
- **It depends on the build.** Burning pools 90 %, deep freeze 78 %, hit and burst 77 %, but the builds that hang on one modifier are far below: circling shots 32 %, totem nest 43 %. Spinning blades are at 48 %, seeking bolts at 52 %.
- **It comes late.** 20 % are good by the end of place 1, 80 % by the end of place 3. Half are good by room 19 of 59.
- **Modifiers are the gap, as the owner feels it.** One wanted modifier has been offered by the end of place 2 in 50 % of the runs, one wanted carrier in 76 %. (For any one card of all 105 it is 56 %.)
- **Chests seldom help.** While the build is not great yet, 13 % of the chests hold something for it; a chest of any cards 23 %, a Fire chest 43 %. In 26 % of the door choices one door is clearly better.
- **Shops do the work.** Of the 11 or 12 cards a run gives the build, 6.6 are bought, 1.7 are an elite's and the rest come from chests. The player ends with about 1000 coins unspent.

| good by the end of | place 1 | place 2 | place 3 | place 4 | place 5 |
| --- | --- | --- | --- | --- | --- |
| steers | 20 % | 61 % | 80 % | 87 % | 90 % |
| any door | 5 % | 34 % | 61 % | 71 % | 81 % |

| offered at least once by the end of | place 1 | place 2 | place 3 | place 4 | place 5 |
| --- | --- | --- | --- | --- | --- |
| a modifier the build wants | 30 % | 50 % | 60 % | 67 % | 72 % |
| a carrier the build wants | 51 % | 76 % | 89 % | 93 % | 96 % |

**In a party** a build is harder to get: 52 % ± 5 with two players (24 seeds) and 45 % ± 7 with four (12 seeds), each with a build of its own and a vote on the doors. **With half the coins** picked up it is 57 % ± 3. **A new save** cannot make any of the nine: its few cards hold no build's whole core.

**Why modifiers are hard to find:**

- There are 51 of them, and no door says "modifiers". 38 of the 105 cards have a door with their theme (Fire, melee, elements, triggers); 44 of the 51 modifiers have none. Fire and melee doors come at most once a place.
- Today's build lean (`LootLean`) leans toward modifiers as a kind when the party is short of them, never toward ones that suit it. It also leans toward copies of cards held. That is why making it stronger does not help.
- Pierce, Faster, Reach, Hold and Sniper are among the least seen (43 % to 48 % by the end of a whole run). From the sixth fight on the lean makes simple cards like these four times less likely, but undoing that alone (`simple`, below) changes nothing: there are just too many modifiers for any one to turn up.

## What-ifs

Each changes the run in memory only; the rows from the second bold one down are several together. All figures are the player who steers, but for "through any door".

| what-if | id | good by the end of place 2 | weakest build | through any door | a wanted modifier seen by then | a wanted carrier seen by then |
| --- | --- | --- | --- | --- | --- | --- |
| **The game as it is** | `today` | 61 % ± 3 | Circling shots 32 % | 34 % ± 4 | 50 % ± 2 | 76 % ± 2 |
| A door for each of four families of modifiers, one of each a place | `families` | 72 % ± 3 | Circling shots 52 % | 43 % ± 4 | 57 % ± 2 | 76 % ± 2 |
| Modifiers and carriers that work with what the party holds up to four times as likely | `works` | 71 % ± 3 | Circling shots 50 % | 42 % ± 4 | 54 % ± 2 | 76 % ± 2 |
| One door for all modifiers, two a place | `modifiers` | 65 % ± 3 | Circling shots 43 % | 39 % ± 4 | 54 % ± 2 | 77 % ± 2 |
| A door for carriers, two a place | `carriers` | 61 % ± 3 | Circling shots 33 % | 34 % ± 4 | 49 % ± 2 | 78 % ± 2 |
| A shop's altar of modifiers and triggers sells four, not two | `shelves` | 73 % ± 3 | Totem nest 48 % | 50 % ± 4 | 62 % ± 2 | 75 % ± 2 |
| Four choices in a chest, not three | `choices` | 69 % ± 3 | Circling shots 47 % | 43 % ± 4 | 56 % ± 2 | 78 % ± 2 |
| The player names a card; one chest of cards in four holds it | `wish` | 84 % ± 3 | Circling shots 60 % | 64 % ± 5 | 55 % ± 2 | 84 % ± 2 |
| Three reward rerolls at the start, not one | `rerolls` | 65 % ± 3 | Circling shots 48 % | 36 % ± 4 | 51 % ± 2 | 76 % ± 2 |
| A card door shows one card its chest is sure to hold | `named` | 63 % ± 3 | Circling shots 37 % | 34 % ± 4 | 51 % ± 2 | 77 % ± 2 |
| Fight doors drawn again toward what the party holds | `drawn` | 62 % ± 3 | Circling shots 38 % | 34 % ± 4 | 49 % ± 2 | 78 % ± 2 |
| Themed doors twice as likely, three of each a place | `doors` | 61 % ± 3 | Circling shots 32 % | 31 % ± 3 | 48 % ± 2 | 79 % ± 2 |
| Simple cards stay as likely as at the start | `simple` | 61 % ± 3 | Circling shots 33 % | 36 % ± 4 | 50 % ± 2 | 76 % ± 2 |
| Today's build lean three times as strong | `lean` | 59 % ± 3 | Circling shots 27 % | 32 % ± 3 | 48 % ± 2 | 68 % ± 2 |
| **Families and what works** | `works+families` | 77 % ± 2 | Circling shots 55 % | 49 % ± 4 | 62 % ± 1 | 76 % ± 2 |
| Families and the fuller altar | `families+shelves` | 81 % ± 3 | Totem nest 60 % | 56 % ± 4 | 68 % ± 2 | 75 % ± 2 |
| Families, what works and a carriers door | `works+families+carriers` | 78 % ± 2 | Circling shots 63 % | 49 % ± 4 | 60 % ± 2 | 80 % ± 2 |
| One modifiers door and what works | `works+modifiers` | 71 % ± 2 | Circling shots 48 % | 49 % ± 4 | 59 % ± 2 | 76 % ± 2 |
| What works and four choices | `works+choices` | 79 % ± 2 | Circling shots 52 % | 51 % ± 4 | 59 % ± 2 | 78 % ± 2 |
| Four choices, modifiers door, carriers door | `choices+modifiers+carriers` | 74 % ± 3 | Totem nest 58 % | 47 % ± 4 | 58 % ± 2 | 81 % ± 2 |
| What works, both doors, four choices, rerolls | `works+modifiers+carriers+choices+rerolls` | 80 % ± 2 | Circling shots 48 % | 61 % ± 4 | 64 % ± 2 | 83 % ± 2 |
| All of those, the fuller altar and the wish | `works+shelves+wish+modifiers+carriers+choices+rerolls` | 98 % ± 1 | Circling shots 92 % | 93 % ± 3 | 77 % ± 1 | 85 % ± 2 |
- **What a door says matters more than how many doors there are.** One door for all modifiers gives 65 %; four that each say what kind give 72 %, and lift the weakest build from 32 % to 52 %. In a family's chest 17 % to 48 % have something for the build.
- **A door for carriers does nothing.** Its chest helps no more than any other of cards (13 %): there are 31 carriers, a build wants one or two of them, and shops and finished staffs bring them already.
- **More Fire and melee doors do nothing**, nor does a stronger lean of today's kind.
- **Where it gets too easy:** the wish alone is at 84 %, and everything together at 98 %. There two runs of one build end with 86 % of its cards the same, against 64 % today. Families and the fuller altar (81 %) is about as far as I would go.

## What I would do

1. **Four modifier doors, one for each family.** It answers what the owner misses, gives doors more to say, and lands on the target: 72 % ± 3. The families the bench used: *volley* (more shots: Plus Two, Nova, Totem, Echo...), *flight* (how it flies: Homing, Orbit, Return, Bounce...), *might* (power and size: Bigger, Overcharge, Pierce, Chain...) and *trickery* (the rest: Shield, Siphon, Spill, Magnet...).
2. **Play it before adding more.** The bench's player never dies, never doubts and knows its build from the first room, so a person will get less than these figures.
3. **If runs still feel stuck**, the lean toward what works is next (77 % together with the families). The fuller altar gives more (81 %), but every shop room must get two more spots first.

Not worth it alone: a carriers door, more Fire and melee doors, a stronger lean of today's kind, simple cards kept likely, a card shown on the door.

## What it takes for granted

The map, the chests, shops, rerolls and merges are the game's own code. The rest is reckoned:

- Nobody fights: every foe falls and every coin is picked up. A foe's coins are rolled between its fewest and most, and an elite's card by its own rule, with dice of the bench's.
- The Magician is always beaten and gives his chest only. The run's last chest is not counted.
- Starter builds are at their first rank, with nothing bought in the hub.
- Nothing is sold, no altar is rerolled for a reward reroll, and a shop is rerolled at most five times. Cards that foes, folk or relics give now and then are left out.
- Holding a card counts, even if no staff has room for it.
- A player knows what each kind of chest may hold, but not the odds inside it.
- Families here are my own split, and "works together" is the spell compiler's word (nothing wasted). The wish picks the card worth most to the build, also one its chest could not give by itself. The doors drawn again are redrawn among all fights, so that row holds a little more than the lean.
- Which nine builds are asked about moves the figures: more builds that hang on one modifier would lower them.
