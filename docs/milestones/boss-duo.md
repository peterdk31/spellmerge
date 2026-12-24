# The pair: a boss fight against two

**Asked for by the owner, 2026-12-23:** "Do we have any plans for a boss using a melee skill? Or just regular enemies?", and then a dual boss, of which "one could then be melee". The shape of the fight: a heavy one and a quick one who press you together, and when one falls the other grows stronger.

**Status: a plan, and a first playable in stand-in bodies (`content/bosses/pair/`, developer menu only).** The first draft, two staffs in service at the castle's door, was turned down by the owner on 2026-12-23: "The theme for the rest of the bosses is that they are thrown out staffs. This should also be the case for this duo boss, so rework it". The fight's shape stays. Which of the three pairs below they are is for the owner to pick.

## Who they are

**Two staffs the wizard threw out together, once used as a pair, one in each hand.** They still fight as a pair, and neither goes anywhere alone. When one falls, the other picks it up and holds it: that is why their spells merge.

Three pairs to choose from, each in rough art with a wizard for size: `04_three_new_pairs.png` on the branch `shots/claude/boss-duo-plan`.

| | The heavy one | The quick one | Their line of lore | What makes them a pair |
| --- | --- | --- | --- | --- |
| **A (my pick)** | **Main Hand:** a thick shaft with a cracked wooden knob, patched and banded in iron | **Off Hand:** a thin, bent shaft with a curled head, its tip snapped off, round a chipped blue crystal | *Thrown out together. Neither has let go since.* | the same red cloth wound round both grips |
| **B** | **The Crutch:** two uprights under a red pad, patched, its stuffing coming out | **The Cane:** dark, thin, a white crook and brass ends | *The leg got better. Nobody needed them after that.* | the same bandage on both |
| **C** | **Day:** a brass sun with bent and broken rays on a thick shaft | **Night:** a pale, chipped moon on a thin one, a blue drop hanging in it | *One for day, one for night. Then came one for both.* | they were a set |

A is my pick: "one in each hand" is said by their names alone, and one of them holding the other in the last phase explains itself. B is the funniest. C is the easiest to tell apart from afar, but the least like something that was used up.

Below they are **the heavy one** and **the quick one**. Attack names are working names until the pair is chosen.

## The one idea: when one falls, the other holds it and their spells merge

The first half is a fight against two. Which one you bring down first decides the second half:

| You drop first | Who is left | How it holds it | The last phase |
| --- | --- | --- | --- |
| The quick one | The heavy one | lashed across its shaft | its swings and its charge let cold shots loose |
| The heavy one | The quick one | slung low across its shaft | its shots carry blows to you |

Each spell of a last phase is one card list, built the way a player builds one: the heavy one's kind of blow (a blade, a flail, a hammer, a charge) and the quick one's bolts, joined by a trigger. What you see on the floor is what your own staff could do with those cards.

**The merge is a scene** (2.6 s, the one left cannot be hurt): the fallen one topples and lies there a moment, then goes up off the floor and turns through the air to the other, who catches it with a ring of light, and the first merged attack winds up. The one left heals to 70% (the heavy one) or 80% (the quick one) of its health, if it has less.

## Two that work together

1. **One big attack at a time.** Each attack is marked big or small. A big one starts only while the other is not in a big one, and not in the opening after the other's. Then it is the other's turn; one that cannot take its turn (it is dazed, or you are out of its reach) loses it after 7 s.
2. **An opening after every big attack** (1.8 to 2.4 s in the first half, 1.6 to 1.9 s in the last phase; down to 0.7 of that as it is hurt). The heavy one stands still in its own attacks, so this is when to strike.
3. **The quick one covers it.** As the heavy one's opening begins, the quick one sends one short, cold fan at whoever it aims at (1.2 s, its warning counted). It is made only where it ends before the opening does: sidestep it, then strike.
4. **They go for different players.** Each takes the nearest player the other is not after, while there is one. With one player left, both go for that one, and rules 1 to 3 keep it fair.
5. **Their attacks hit each other,** as every enemy's do. The charge fills a stagger meter four times as fast as a plain hit, so a heavy one led through the quick one may daze it. The quick one's shots hurt the heavy one. In a last phase their merged shots may catch the caster itself where one ends right beside it (against a wall, or on a player at its foot), as a player's own spell may: 7 to 60 of its health a fight with the bots.
6. **Nothing starts from off the screen.** An attack starts only with its target within a set reach (at most 300 px for a charge, whose lane shows; 230 px or less for shots). Farther off, it walks up first.

## The attacks

Every attack winds up with a lane or a ring on the floor, as wide as it strikes. One that follows you stops 0.35 s before it goes (the quick one 0.3 s). "Held" counts from the start of the warning; "first" is the attack a phase begins with; in a card list, `·` stands before what a trigger casts, or between the casts of a multicast.

### The heavy one

| Attack | Cards | Warning | Held, then opening | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Round swing** (big, first) | `reach bigger heavy scythe` | 0.9 s, a ring | 3.2 s, 2.2 s | it spins all round, again and again | step out of the ring |
| **Charge** (big) | `on_expire plow jolt dash · bigger scythe` | 0.8 s, a lane | 2.6 s, 2.4 s | a charge that carries you along, and a spin where it ends | step sideways, and not to its end |
| **Thrust** (big) | `reach bigger javelin` | 0.7 s, a lane | 3.0 s, 2.2 s | thrusts down a line, the last one thrown | sidestep, go round it |
| Swat (small, close by) | `heavy bigger claws` | 0.5 s | | rakes three times and shoves | do not stay on its toes |

### The quick one

| Attack | Cards | Warning | Held, then opening | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Ring** (big, first) | `nova slow curl frost bolt` | 0.8 s | 2.8 s, 1.8 s | rings of eight that bend as they go | walk with the bend, through a gap |
| **Hanging fan** (big) | `plus_three plus_two linger slow bolt` | 0.7 s | 2.8 s, 1.8 s | a wide fan that hangs in the air, then comes on | go round while it hangs |
| **There and back** (big) | `mirror reach bigger chakram` | 0.8 s | 2.4 s, 1.8 s | blades out both ways, and back | off its line, both times |
| **Cover shot** (covers) | `plus_two frost bolt` | 0.45 s | 1.2 s, 0.8 s | a quick fan of three, cold | one step sideways |
| Peck (small) | `double · bolt bolt` | 0.45 s | | two shots | keep walking |
| Blink | `teleport` | none, hits nobody | | a blink away from who comes close, every 4.5 s at most | chase it into a corner |

### Last phase: the heavy one, holding the quick one

| Attack | Cards | Held, then opening | How to dodge |
| --- | --- | --- | --- |
| **Cold swing** (first) | `on_cast reach bigger heavy scythe · nova slow frost bolt` | 3.2 s, 1.6 s | out of the ring, then between the eight shots |
| **Cold charge** | `on_expire plow jolt dash · nova curl slow frost bolt` | 3.4 s, 1.8 s | sideways, and away from where it stops |
| **Cold flail** | `timer reach bigger flail · plus_two slow frost bolt` | 3.4 s, 1.7 s | walk round with the head; the shots leave where it is |
| Swat | as before | | |

### Last phase: the quick one, holding the heavy one

| Attack | Cards | Held, then opening | How to dodge |
| --- | --- | --- | --- |
| **Spinning shot** (first) | `timer slow bigger bolt · bigger scythe` | 3.2 s, 1.7 s | a slow shot that spins a blade every half second: well off its line, or past it between two spins |
| **Ring of blades** | `nova slow on_expire bolt · bigger scythe` | 3.0 s, 1.9 s | eight shots that end in a ring of blades: stand near it, or far out |
| **Three blows** | `plus_two on_expire slow curl bolt · bigger hammer` | 3.4 s, 1.7 s | three bending shots, a blow where each ends: walk against the bend |
| Peck, Blink | as before | | |

## One player, and four

- **One player:** both are after you, but only one big attack is ever under way, and an opening follows each. What to learn is which to bring down first.
- **Two to four:** they part, so the group chooses: split and keep them apart, or bring them together so their attacks hit each other. Health grows by 0.7 of itself for each player after the first, as the Old Broom's does. The attacks do not change.
- **Numbers:** 480 health (the heavy one), 340 (the quick one), set by the bots' fights below.
- **One blast that would take both** takes the first it strikes; the other is protected, so the merge always comes.

### The bots' fights

Five fights each for 1, 2 and 4 bots that read the shots, in the crypt's arena (`tests/screenshots/shot_boss_fight.gd -- --boss=pair --read --players=N --seed=11` to `15`, 2026-12-23):

| Players | Won | Seconds, whole fight | Downs, all five fights | First to fall |
| --- | --- | --- | --- | --- |
| 1 | 5 of 5 | 59 to 87 | 0 | The heavy one, 5 times |
| 2 | 5 of 5 | 101 to 128 | 5 | The heavy one, 5 times |
| 4 | 5 of 5 | 89 to 130 | 3 | The heavy one 3 times, the quick one twice |

Two big attacks were never under way at once, and nothing big or covering was made for 7 s at most. The bots go for the nearest foe, which is the heavy one most often; a person may choose. A bot alone lost 36 to 100 of its health: whether it is too easy or too hard is for people to say.

## Where they stand

The castle's front door ([third-place.md](third-place.md)). They do not guard it: they were thrown out of it, and they want to be let back in. It stays shut until every other boss is down, so these two are what you meet as it opens, and they would rather go in before you. That adds a boss before the Favourite and moves none.

Until the castle is built they stand in no run (`biomes` empty) and are played from the developer menu, in whatever room you are in. A hall of their own, a plain square one with four pillars to break a charge, comes with the castle.

## General pieces it brought

What was there already: attacks in turn with pauses (`AttackPlan`), a phase with its own staffs, look, music and protected transition, a boss bar with a row for each body, and a burst's payoff that waits for the last piece. The Bound Three are one body, then three foes that know nothing of each other, so they do not cover this.

| Piece | For |
| --- | --- |
| A boss stands with **partners** (`EnemyBase.partners`), who know each other; the payoff (coins, the boss's death) waits for the last | any pair or group |
| A phase that starts **when a partner falls** (`EnemyPhase.partner_falls`), heals up to a share (`heals_to`) and has a cue as its transition ends (`done_cue`) | any phase |
| Attacks that **take turns** with a partner's, one that **covers** a partner's opening, and one made only **within** a reach (`AttackPlan.takes_turn`, `covers`, `within`) | any planned attacks; `within` for a boss alone too |
| Partners **part their targets** (`AIProfile.parts_targets`) | any pair or group |
| A body keeps **no farther off** than its planned attacks reach (`AIProfile.attack_reach`), and never stands waiting for a staff only its plans use | every body with planned attacks |
| A part of the body that is **brought** to it from where the partner stood (`PhaseLook.brought`, `BodyPart.taken_up`) | the merge |

All of it is data in the boss's folder; no script knows these two.

## Left out for now

Final art, an intro (it needs a portrait), a hall, music of their own (they are silent but for their sounds), and a place in any run.
