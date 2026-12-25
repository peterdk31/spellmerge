# The Favourite (the King): the last boss

The wizard's own staff, and the only boss that was never thrown out. Look: "B, the King" (docs/BOSS-DESIGN.md, `favourite.king`). Its place in the story, its lines and the ending: [wizards-castle.md](wizards-castle.md). It is built and tried in the wizard's room, lit, from the developer menu only ("The wizard's room", `king_trial`), until the owner opens the castle.

## The fight

**What makes it different: it casts what you just cast.** Every other boss brings its own spells. In the middle of this fight you bring them. The wizard nearest to it arms it, with their last cast, and can choose what that is.

| Phase | Health | What it does | The opening |
| --- | --- | --- | --- |
| 1. Showing Off | 100 to 65% | Plays the four starter staffs, each perfectly, one at a time | After each it shuts its eyes to be admired: 1.7 s, and every hit counts 1.25 times |
| 2. "I Have That One Too" | 65 to 25% | Holds your spell up, pinned to its cloak, then casts it; its own attacks between | The same, 1.5 s |
| 3. Undone | 25 to 0% | The curl springs open, half the cloak tears off, plain wood shows. The same attacks, all at once and badly; no more copying | It stumbles over its own throw: 1.2 s, hits count 1.25 times |

**Attacks** (player cards only; no new card is needed):

- **The Volley** (the Marksman's staff): `plus_three plus_two fire bolt`, a fan at the one it looks at. Step through a gap.
- **The Bow** (the Brawler's): `bigger heavy hammer`, struck along the floor where its head comes down. A king's bow, and it hits. Step aside; the head lies there for a moment.
- **The Runes** (the Stormcaller's): a pirouette, and `plus_two zap rune` round you. Leave the ring.
- **The Curl** (its own): it winds itself tight and lets go, `nova curl bolt`, a ring of bolts that bend. Walk with the bend.
- **The Copy** (phase 2): the Copycat sigil. It casts the last spell of the closest wizard it can see.
- **Undone:** the volley and the ring thrown wide of the mark, two at a time, and the loose curl swung as a `flail`, the gem on its end.

## Copying, and odd spells

- It copies cards only: never the staff's numbers, sigils or relics.
- What it holds is seen before it is cast: the cards are pinned to its cloak through the wind-up.
- Cards that only make sense in your hand are left out of the copy (healing, shields, walls, portals, teleports, totems, souls, "on kill", "on hurt", "on block"). Every card says so itself, and a test asks each new card.
- What is left must still hurt somebody, and not its caster. If not, it passes that spell over. A wizard who only heals gives it nothing, and it plays an attack of its own.
- One copied cast takes at most about 14 of 100 health from one wizard, however good the build; it fires at most 12 shots, none faster than a bolt can be dodged. A weak spell is made a little stronger, at most three times.
- A copy is never copied back and forth.

## One player and four

- One wizard always chooses what it copies. With four it is the closest one, so somebody can step in with a harmless spell on purpose.
- It turns to another wizard after every attack; no attack asks for a second player.
- Health 60% more a player, damage the same. Its openings are as long for four as for one.

## As built

- **Health is 1250,** and 60% more for each extra player. Dodging bots take 95 s alone, 154 s as two, 109 s as three and 88 s as four. Two are slow because the bots' second player always carries the healing build, so one of them does the hurting; four are just under the 90 s asked for.
- **It hovers** (the Trailing Hem), over the hole too, and keeps 24 px below the lowest wizard: it is so tall that its face would be under the boss bar otherwise.
- **Its end:** it falls over whole, wide-eyed, and lies there for 14 s. The wizard's ending (he picks up a new staff) is not built.
- **The wizard's room** is a first version: boards, a round carpet, the hole, his desk and his back, a bed, two shelves, a staff stand and four candles. He notices nothing.
- **Not here yet:** music and sounds; the runs; the dark.
