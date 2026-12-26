# The Crutch and the Cane: a boss fight against two

**Asked for by the owner, 2026-12-23:** "Do we have any plans for a boss using a melee skill? Or just regular enemies?", and then a dual boss, of which "one could then be melee". The shape of the fight: a heavy one and a quick one who press you together, and when one falls the other grows stronger.

**Status: built (`content/bosses/crutch/`), from the developer menu only until the castle stands.** The owner turned down the first draft, two staffs in service at the castle's door, on 2026-12-23 ("The theme for the rest of the bosses is that they are thrown out staffs. This should also be the case for this duo boss, so rework it"), and picked the Crutch and the Cane from three pairs on 2026-12-24.

## Who they are

**A crutch and a cane the wizard threw out together, once the leg was better.** *The day the leg healed, the wizard danced all night. They watched from the umbrella stand.* They were the only two who ever carried anybody, and they still go everywhere as a pair. When one falls, the other picks it up and holds it: that is why their spells merge.

| | Its body | Its face | How it fights |
| --- | --- | --- | --- |
| **The Crutch** | two worn uprights out of one leg, an iron collar, a rubber foot, a red pad with a green patch, split at one end with its stuffing coming out | heavy red lids, brows of its own stuffing | heavy, up close |
| **The Cane** | thin dark wood, brass ends, an ice spike in its foot, a white crook with a crack in it | one eye behind a brass-rimmed glass, brows like a stroke of a pen | quick, from range |

**The same white bandage is on both,** and the one left ties the other on with it.

The pairs not chosen: a **Main Hand** and an **Off Hand** (one held in each hand), and a brass sun and a chipped moon, **Day** and **Night** (a set).

## The one idea: when one falls, the other holds it and their spells merge

The first half is a fight against two. Which one you bring down first decides the second half:

| You drop first | Who is left | How it holds it | The last phase |
| --- | --- | --- | --- |
| The Cane | The Crutch | tied across its grip | its swings and its charge let cold shots loose |
| The Crutch | The Cane | carried on its back | its shots carry blows to you |

Each spell of a last phase is one card list, built the way a player builds one: the Crutch's kind of blow (a blade, a flail, a hammer, a charge) and the Cane's bolts, joined by a trigger. What you see on the floor is what your own staff could do with those cards.

**The merge is a scene** (3.4 s, the one left cannot be hurt): the fallen one topples and lies there a moment, then goes up off the floor and turns through the air to the other, who looks at it, leans out and catches it; its light trails behind it. The bandage winds round both, turn by turn; the fallen one's eyes open, furious; a warm and a cold glow come up round them, the two spells' colours; it crouches and holds dead still, and then they burst out together, warm inside, cold round it, and the first merged attack winds up. The one left heals to 70% (the Crutch) or 80% (the Cane) of its health, if it has less.

## Two that work together

1. **One big attack at a time.** Each attack is marked big or small. A big one starts only while the other is not in a big one, and not in the opening after the other's. Then it is the other's turn; one that cannot take its turn (it is dazed, or you are out of its reach) loses it after 7 s.
2. **An opening after every big attack** (1.8 to 2.4 s in the first half, 1.6 to 1.9 s in the last phase; down to 0.7 of that as it is hurt). The Crutch stands still in its own attacks, so this is when to strike.
3. **The Cane covers it.** As the Crutch's opening begins, the Cane sends one short, cold fan at whoever it aims at (1.2 s, its warning counted). It is made only where it ends before the opening does: sidestep it, then strike.
4. **They go for different players.** Each takes the nearest player the other is not after, while there is one. With one player left, both go for that one, and rules 1 to 3 keep it fair.
5. **Their attacks hit each other,** as every enemy's do. The charge fills a stagger meter four times as fast as a plain hit, so the Crutch led through the Cane may daze it. The Cane's shots hurt the Crutch. In a last phase their merged shots may catch the caster itself where one ends right beside it (against a wall, or on a player at its foot), as a player's own spell may: 7 to 60 of its health a fight with the bots.
6. **Nothing starts from off the screen.** An attack starts only with its target within a set reach (at most 300 px for a charge, whose lane shows; 230 px or less for shots). Farther off, it walks up first.

## The attacks

Every attack winds up with a lane or a ring on the floor, as wide as it strikes. One that follows you stops 0.35 s before it goes (the Cane 0.3 s). "Held" counts from the start of the warning; "first" is the attack a phase begins with; in a card list, `·` stands before what a trigger casts, or between the casts of a multicast.

### The Crutch

| Attack | Cards | Warning | Held, then opening | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Sweep the Leg** (big, first) | `reach bigger heavy scythe` | 1.1 s, a ring | 3.2 s, 2.2 s | it leans back and spins all round, again and again | step out of the ring |
| **Hobble** (big) | `on_expire plow jolt dash · bigger scythe` | 0.8 s, a lane | 2.6 s, 2.4 s | it rocks from side to side, then a charge that carries you along, and a spin where it ends | step sideways, and not to its end |
| **Kick** (big) | `reach bigger javelin` | 0.7 s, a lane | 3.0 s, 2.2 s | it tips over backwards and drives its foot at you down a line | sidestep, go round it |
| Shove Off (small, close by) | `heavy bigger claws` | 0.5 s | | rakes three times and shoves | do not stay on its toes |

### The Cane

| Attack | Cards | Warning | Held, then opening | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Black Ice** (big, first) | `nova slow curl frost bolt` | 0.8 s | 2.8 s, 1.8 s | it rises and brings its ice spike down: rings of eight that bend as they go | walk with the bend, through a gap |
| **Mind the Step** (big) | `plus_three plus_two linger slow bolt` | 0.7 s | 2.8 s, 1.8 s | a wide fan that hangs in the air, then comes on | go round while it hangs |
| **By the Crook** (big) | `mirror reach bigger chakram` | 0.8 s | 2.4 s, 1.8 s | drawn far back, its crook is thrown out both ways, and comes back | off its line, both times |
| **After You** (covers) | `plus_two frost bolt` | 0.45 s | 1.2 s, 0.8 s | a small bow, and a quick fan of three, cold | one step sideways |
| Tap, Tap (small) | `double · bolt bolt` | 0.45 s | | two shots | keep walking |
| Spry | `teleport` | none, hits nobody | | a blink away from who comes close, every 4.5 s at most | chase it into a corner |

### Last phase: the Crutch, holding the Cane

| Attack | Cards | Held, then opening | How to dodge |
| --- | --- | --- | --- |
| **Sweep the Ice** (first) | `on_cast reach bigger heavy scythe · nova slow frost bolt` | 3.2 s, 1.6 s | out of the ring, then between the eight shots |
| **Slip and Slide** | `on_expire plow jolt dash · nova curl slow frost bolt` | 3.4 s, 1.8 s | sideways, and away from where it stops |
| **Swing the Cane** | `timer reach bigger flail · plus_two slow frost bolt` | 3.4 s, 1.7 s | walk round with the head; the shots leave where it is |
| Shove Off | as before | | |

### Last phase: the Cane, carrying the Crutch

| Attack | Cards | Held, then opening | How to dodge |
| --- | --- | --- | --- |
| **Lend a Leg** (first) | `timer slow bigger bolt · bigger scythe` | 3.2 s, 1.7 s | a slow shot that spins a blade every half second: well off its line, or past it between two spins |
| **Stand Back** | `nova slow on_expire bolt · bigger scythe` | 3.0 s, 1.9 s | eight shots that end in a ring of blades: stand near it, or far out |
| **Knock, Knock** | `plus_two on_expire slow curl bolt · bigger hammer` | 3.4 s, 1.7 s | three bending shots, a blow where each ends: walk against the bend |
| Tap, Tap and Spry | as before | | |

**Every attack of either has a way through by walking alone,** from its toes or from its range, with the aim locked as late as it is; the Crutch's big ones with the Cane's Tap, Tap on top as well: worked out by the solver over the whole floor (`test_crutch_ways.gd`, `WayThrough`). The one exception is Shove Off, the small price of standing on the Crutch's toes: from there it takes a dash, and costs about 2 health a rake. A charge is checked by its lane's width, and what it ends in from where it stops. It is why the three round swings warn for 1.1 s: at 0.9 s a player at the Crutch's toes could not always walk out of the ring.

## The intro and the end

**The intro** names them both, over one picture of the two, weary and then furious: "Eleven months I held that wizard up. Eleven!" "And I found the dry side of every puddle, if you please." "Do mind your knees, dear. My friend swings low." The one-line story stands under their name, on two lines where it needs them. In the dark before it, two walk up in step: a rubber foot, a tap.

**The end:** the last one tips over with the other still tied to it, and they lie there together, their eyes shut. Only then is the boss downed, for its coins and for the deeds.

## One player, and four

- **One player:** both are after you, but only one big attack is ever under way, and an opening follows each. What to learn is which to bring down first.
- **Two to four:** they part, so the group chooses: split and keep them apart, or bring them together so their attacks hit each other. Health grows by 0.7 of itself for each player after the first, as the Old Broom's does. The attacks do not change.
- **Numbers:** 540 health (the Crutch), 380 (the Cane), set by the bots' fights below.
- **One blast that would take both** takes the first it strikes; the other is protected, so the merge always comes.

### The bots' fights

Five fights each for 2 and 4 bots that read the shots, six for one alone, in the crypt's arena (`tests/screenshots/shot_boss_fight.gd -- --boss=crutch --read --players=N --seed=11` to `15`, 2026-12-24):

| Players | Won | Seconds, whole fight | Downs, all of them | First to fall |
| --- | --- | --- | --- | --- |
| 1 | 2 of 6 | 64 to 83 (won) | 4 | the Crutch, in all 4 that came so far |
| 2 | 5 of 5 | 100 to 138 | 7 | the Crutch, 5 times |
| 4 | 5 of 5 | 103 to 133 | 9 | the Crutch 4 times, the Cane once |

Two big attacks were never under way at once. The bots strike whoever is nearest, which is why the Crutch is nearly always first.

**Hard enough alone?** The stand-ins were not: in their real bodies the same bot won every fight alone, once without a scratch until the merge. So both got an eighth more health, their blows a sixth more, and the Crutch walks 72 where it walked 62. The same bot, alone, wins two of four against the Old Broom and none of four against the Last Mourner, so this sits beside the Broom. Whether it feels so is for people to say.

## Where they stand

The castle's front door ([third-place.md](third-place.md)). They do not guard it: they were thrown out of it, and they want to be let back in. It stays shut until every other boss is down, so these two are what you meet as it opens, and they would rather go in before you. That adds a boss before the Favourite and moves none.

They have the castle's front hall (`castle_hall`, 2026-12-26; [wizards-castle.md](wizards-castle.md), CS8a): their umbrella stand as high as a tree, and four chess men to break a charge on. Until the castle is in every run (CS8c) it is played in the developer menu's `duo_trial` and `last_place_trial`; `biomes` stays empty, since the run's file names them (`KindRule.foes`).

## General pieces it brought

What was there already: attacks in turn with pauses (`AttackPlan`), a phase with its own staffs, look, music and protected transition, a boss bar with a row for each body, and a burst's payoff that waits for the last piece. The Bound Three are one body, then three foes that know nothing of each other, so they do not cover this.

| Piece | For |
| --- | --- |
| A boss stands with **partners** (`EnemyBase.partners`), who know each other; the payoff (coins, the boss's death) waits for the last | any pair or group |
| A phase that starts **when a partner falls** (`EnemyPhase.partner_falls`), heals up to a share (`heals_to`) and has a cue as its transition ends (`done_cue`) | any phase |
| Attacks that **take turns** with a partner's, one that **covers** a partner's opening, and one made only **within** a reach (`AttackPlan.takes_turn`, `covers`, `within`) | any planned attacks; `within` for a boss alone too |
| Partners **part their targets** (`AIProfile.parts_targets`) | any pair or group |
| A body keeps **no farther off** than its planned attacks reach (`AIProfile.attack_reach`), and never stands waiting for a staff only its plans use | every body with planned attacks |
| What a body does **of its own accord**: as its fight opens, while it stands, as its partner is hit, as they pass (`BodyActs`, `ActPlayer`) | any layered body |
| A gesture may **twirl**, gather and **slam**, and strike with a cue (`BodyGesture`); a hit throws a cue from a part (`CreatureLook.hurt_cue`) | any layered body |
| A **ribbon** on a chain of points (`RibbonPart`), the **light a swing leaves** (`SwungTrace`), a part a phase brings **a little at a time** (`PhasedPart`) | any layered body |
| A fight's first attack **waits** (`AIProfile.attack_first`) | every body with planned attacks |
| A part of the body that is **brought** to it from where the partner stood (`PhaseLook.brought`, `BodyPart.taken_up`) | the merge |

All of it is data in the boss's folder; no script knows these two.

## Their bodies

Drawn by `tools/crutch_art.py` in loose parts, four and three, and the one they come to hold; they move by the living staffs' springs (`StaffManner`, the presets `heavy` and `light`), and each wind-up has a gesture of its own (`BodyGesture`), so an attack is told by how the body moves before its warning is read. What they have beside an enemy's look (the loose bandage, the arc of light, the glows, what they do of their own accord) is theirs alone, drawn on them, and is in no run without them. `moments.tres` lists what each can be seen doing.

## Their moves and effects

Asked for by the owner, 2026-12-24: "please build the bosses with a high level of VFX and good animations!" Everything here is drawn only: nothing in the fight waits for it or reads it, and a wind-up ends any of it at once, so no warning is ever hidden.

- **Every attack has a pose of its own,** with the whole body in it, a strike with weight (it squashes, goes past and swings back) and a cue as it lands. The Crutch rocks, leans far back, tips over and kicks; its foot cracks the floor and throws dust. The Cane twirls before Black Ice and After You, and swings its crook in By the Crook.
- **Warm is the Crutch's, cold is the Cane's,** in every attack: what each swings leaves an arc of light in its colour (nothing while it stands), and so do its sparks and its light on the floor. A last phase has both. Each has a thin rim of its colour down one side, so that it stands off a dark floor.
- **Dust is crisp** and flies the way of the blow.
- **Loose bandage** hangs from both as a ribbon: it trails, whips round with a swing, and unrolls a little in a wind-up. Stuffing flies from the Crutch's pad when it is hit, chips of ice from the Cane.
- **They act as a pair.** They are found leaning on each other: the Crutch stamps, the floor cracks, they come apart, and only then does the first attack begin (1.7 s). One starts when the other is hit. Where they pass close, the Cane vaults over in a twirl and the Crutch ducks. Between attacks each has three small habits.
- **The end:** both go down in the same dust, still tied together, the glow going out with them.

`tests/screenshots/shot_crutch_moves.gd` films each of these as a strip in the game.

## What it costs

Nothing until they stand: no node, texture or step of theirs is in a run without them, and each body is an item of its own. On the web, four players in four equal panels against the two of them take 41 ms a frame (median; 60 at the 95th percentile), 12.4 ms a tick and 131 draw calls, where `tools/web_budget.py` allows its four-player row 63, 95, 29 and 275. The pick-up played by both at once, again and again, every six seconds, takes no more: 34 and 50 ms, 10.3 ms a tick, 133 draw calls. (Rows made for the measuring and not kept; 2026-12-24.)

## Left out for now

A place in any run. (Their hall came with the wizard's castle, CS8a, and their music with its CS10: `audio/music/boss_duo/`, the wizard's dance with the bad leg still in it, a waltz one step short.)
