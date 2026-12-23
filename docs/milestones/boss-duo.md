# The Door Staff: a boss fight against two

**Asked for by the owner, 2026-12-23:** "Do we have any plans for a boss using a melee skill? Or just regular enemies?", and then a dual boss, of which "one could then be melee". The shape of the fight: a heavy one and a quick one who press you together, and when one falls the other grows stronger.

**Status: a first playable, in rough art** (`content/bosses/door_staff/`; from the developer menu, spawn "The Crossbar"). Pictures: the branch `shots/claude/boss-duo-fight`. Names, looks and numbers are a first draft; nothing here has been picked by the owner.

## Who they are

Two staffs in service at the castle's front door. Neither has ever been dropped, and both are proud of it. As every foe, each is a living staff: a door's bar and a weathervane are only what the wizard uses them for.

| | What it is | Its line of lore |
| --- | --- | --- |
| **The Crossbar** | the beam that bars the door, stood on end: dark wood, iron bands. Slow, wide, melee | *It has held the door for years. Nobody ever tried it.* |
| **The Weathervane** | the gilt vane off the porch roof: thin, quick, casts from range in patterns of cold wind | *It knows which way the wind blows.* |

Together they are **the Door Staff**. Once they have an intro, the Crossbar speaks for both.

They lean on a proposal of [third-place.md](third-place.md) that is not canon yet: *staffs in service*, never dropped. docs/STORY.md says today that a boss is an old staff with a grudge. Theirs would be against you: a dropped staff at the front door is a bad example.

## The one idea: when one falls, the other takes its staff and merges their spells

The first half is a fight against two. Which one you bring down first decides the second half:

| You drop first | Who is left | What it takes | The last phase |
| --- | --- | --- | --- |
| the Weathervane | the Crossbar | the arrow, lashed on top | **The Slammed Door:** its swings and its charge let cold wind loose |
| the Crossbar | the Weathervane | the beam, slung across like a turnstile's arm | **The Revolving Door:** its shots carry blows to you |

Each spell of a last phase is one card list, built the way a player builds one: the heavy one's kind of blow (a blade, a flail, a hammer, a charge) and the quick one's bolts, joined by a trigger. What you see on the floor is what your own staff could do with those cards.

**The merge is a scene** (2.6 s, the one left cannot be hurt): the fallen one breaks apart, a short pause, its arrow or beam lifts off the floor and turns through the air to the other, lands on it with a ring of light, and the first merged attack winds up. The one left heals to 70% (the Crossbar) or 80% (the Weathervane) of its health, if it has less.

## Two that work together

1. **One big attack at a time.** Each attack is marked big or small. A big one starts only while the other is not in a big one, and not in the opening after the other's. Then it is the other's turn; one that cannot take its turn (it is dazed, or you are out of its reach) loses it after 7 s.
2. **An opening after every big attack** (1.8 to 2.4 s in the first half, 1.6 to 1.9 s in the last phase; down to 0.7 of that as it is hurt). The Crossbar stands still in its own attacks, so this is when to strike.
3. **The Weathervane covers it.** As the Crossbar's opening begins, the Weathervane sends one short gust at whoever it aims at (1.2 s, its warning counted). It ends before the opening does: sidestep it, then strike.
4. **They go for different players.** Each takes the nearest player the other is not after, while there is one. With one player left, both go for that one, and rules 1 to 3 keep it fair.
5. **Their attacks hit each other,** as every enemy's do. Slam shut fills a stagger meter four times as fast as a plain hit, so a Crossbar led through the Weathervane may daze it. The Weathervane's shots hurt the Crossbar. In its last form, the blades of *Every door at once* may catch the Weathervane itself where a shot ends right beside it (against a wall, or on a player at its foot), as a player's own spell may; the bots' fights saw 3 to 36 of its health go that way.
6. **Nothing starts from off the screen.** An attack starts only with its target within a set reach (at most 300 px for a charge, whose lane shows; 230 px or less for shots). Farther off, it walks up first.

## The attacks

Every attack winds up with a lane or a ring on the floor, as wide as it strikes. One that follows you stops 0.35 s before it goes (the Weathervane 0.3 s). "Held" counts from the start of the warning; "first" is the attack a phase begins with; in a card list, `·` stands before what a trigger casts, or between the casts of a multicast.

### The Crossbar

| Attack | Cards | Warning | Held, then opening | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Bar the way** (big, first) | `reach bigger heavy scythe` | 0.9 s, a ring | 3.2 s, 2.2 s | it spins all round, again and again | step out of the ring |
| **Slam shut** (big) | `on_expire plow jolt dash · bigger scythe` | 0.8 s, a lane | 2.6 s, 2.4 s | a charge that carries you along, and a spin where it ends | step sideways, and not to its end |
| **Shoot the bolt** (big) | `reach bigger javelin` | 0.7 s, a lane | 3.0 s, 2.2 s | thrusts down a line, the last one thrown | sidestep, go round it |
| Door swat (small, close by) | `heavy bigger claws` | 0.5 s | | rakes three times and shoves | do not stay on its toes |

### The Weathervane

| Attack | Cards | Warning | Held, then opening | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Four winds** (big, first) | `nova slow curl frost bolt` | 0.8 s | 2.8 s, 1.8 s | rings of eight that bend as they go | walk with the bend, through a gap |
| **Weather front** (big) | `plus_three plus_two linger slow bolt` | 0.7 s | 2.8 s, 1.8 s | a wide fan that hangs in the air, then comes on | go round while it hangs |
| **Gilt points** (big) | `mirror reach bigger chakram` | 0.8 s | 2.4 s, 1.8 s | blades out both ways, and back | off its line, both times |
| **Draught** (covers) | `plus_two frost bolt` | 0.45 s | 1.2 s, 0.8 s | a quick fan of three, cold | one step sideways |
| Peck (small) | `double · bolt bolt` | 0.45 s | | two shots | keep walking |
| Turn with the wind | `teleport` | none, hits nobody | | a blink away from who comes close, every 4.5 s at most | chase it into a corner |

### Last phase: the Slammed Door (the Crossbar with the arrow)

| Attack | Cards | Held, then opening | How to dodge |
| --- | --- | --- | --- |
| **Bar the wind** (first) | `on_cast reach bigger heavy scythe · nova slow frost bolt` | 3.2 s, 1.6 s | out of the ring, then between the eight shots |
| **Slam in a storm** | `on_expire plow jolt dash · nova curl slow frost bolt` | 3.4 s, 1.8 s | sideways, and away from where it stops |
| **Swing on the wind** | `timer reach bigger flail · plus_two slow frost bolt` | 3.4 s, 1.7 s | walk round with the head; the shots leave where it is |
| Door swat | as before | | |

### Last phase: the Revolving Door (the Weathervane with the beam)

| Attack | Cards | Held, then opening | How to dodge |
| --- | --- | --- | --- |
| **Revolving door** (first) | `timer slow bigger bolt · bigger scythe` | 3.2 s, 1.7 s | a slow shot that spins a blade every half second: well off its line, or past it between two spins |
| **Every door at once** | `nova slow on_expire bolt · bigger scythe` | 3.0 s, 1.9 s | eight shots that end in a ring of blades: stand near it, or far out |
| **Turnstile** | `plus_two on_expire slow curl bolt · bigger hammer` | 3.4 s, 1.7 s | three bending shots, a blow where each ends: walk against the bend |
| Peck, Turn with the wind | as before | | |

## One player, and four

- **One player:** both are after you, but only one big attack is ever under way, and an opening follows each. What to learn is which to bring down first.
- **Two to four:** they part, so the group chooses: split and keep them apart, or bring them together so their attacks hit each other. Health grows by 0.7 of itself for each player after the first, as the Old Broom's does. The attacks do not change.
- **Numbers:** 480 health (the Crossbar), 340 (the Weathervane), set by the bots' fights below.
- **Both down in the same moment:** the fight is won, with no last phase.

### The bots' fights

Five fights each for 1, 2 and 4 bots that read the shots, in the crypt's arena (`tests/screenshots/shot_boss_fight.gd -- --boss=door_staff --read --players=N --seed=11` to `15`, 2026-12-23):

| Players | Won | Seconds, whole fight | Downs, all five fights | First to fall |
| --- | --- | --- | --- | --- |
| 1 | 5 of 5 | 59 to 87 | 0 | the Crossbar, 5 times |
| 2 | 5 of 5 | 101 to 128 | 5 | the Crossbar, 5 times |
| 4 | 5 of 5 | 89 to 130 | 3 | the Crossbar 3 times, the Weathervane twice |

Two big attacks were never under way at once, and nothing big or covering was made for 7 s at most. The bots go for the nearest foe, which is the Crossbar most often; a person may choose. A bot alone lost 36 to 100 of its health: whether it is too easy or too hard is for people to say.

## Where they stand

The castle's front door ([third-place.md](third-place.md)): it stays shut until every other boss is down, so these two are what you meet as it opens. That adds a boss before the Favourite and moves none; the Snuffer stays the castle's mini boss. **I would keep them there:** no other place has a door worth guarding, and two at once is a late lesson.

Until the castle is built they stand in no run (`biomes` empty) and are played from the developer menu, in whatever room you are in. There is no hall of their own yet: a plain square one with four pillars to break a charge comes with the castle.

## General pieces it brought

What was there already: attacks in turn with pauses (`AttackPlan`), a phase with its own staffs, look, music and protected transition, a boss bar with a row for each body, and a burst's payoff that waits for the last piece. The Bound Three are one body, then three foes that know nothing of each other, so they do not cover this.

| Piece | For |
| --- | --- |
| A boss stands with **partners** (`EnemyBase.partners`), who know each other; the payoff (coins, the boss's death) waits for the last | any pair or group |
| A phase that starts **when a partner falls** (`EnemyPhase.partner_falls`), heals up to a share (`heals_to`) and has a cue as its transition ends (`done_cue`) | any phase |
| Attacks that **take turns** with a partner's, one that **covers** a partner's opening, and one made only **within** a reach (`AttackPlan.takes_turn`, `covers`, `within`) | any planned attacks; `within` for a boss alone too |
| Partners **part their targets** (`AIProfile.parts_targets`) | any pair or group |
| A body keeps **no farther off** than its planned attacks reach (`AIProfile.attack_reach`), and never stands waiting for a staff only its plans use | every body with planned attacks |
| A part of the body that is **brought** to it from where the partner fell (`PhaseLook.brought`) | the merge |

All of it is data in the boss's folder; no script knows these two.

## Left out for now

Final art, an intro (it needs a portrait), a hall, music of their own (they are silent but for their sounds), and a place in any run.
