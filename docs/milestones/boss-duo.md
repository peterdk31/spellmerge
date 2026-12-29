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

**The merge is a scene** (2 s, the one left cannot be hurt): the fallen one topples and lies there a moment, then goes up off the floor and turns through the air to the other, who looks at it, leans out and catches it; its light trails behind it. The bandage winds round both, turn by turn; the fallen one's eyes open, furious; a warm and a cold glow come up round them, the two spells' colours; it crouches and holds dead still, and then they burst out together, warm inside, cold round it, and the first merged attack winds up. The one left heals to 70% (the Crutch) or 80% (the Cane) of its health, if it has less.

## The rework of 2026-12-29: nobody rests

The owner, 2026-12-29: the late bosses, these two among them, "are simply not very difficult. And their attacks are very slow and has too much of a delay between attacks", "I guess for a ranged character they are too easy", "bosses should hit harder"; and how hard: "Clearly harder": "About half the pause between attacks, and always something to dodge, also from far away. A good player still wins on the first or second try with a good staff." The attacks below are that rework's; `tests/bots/far_fights.gd` measured it, against a player who keeps as far off as they can:

| Against a far player who never falls | Before | After |
| --- | --- | --- |
| Health lost in the whole fight, one player: with a careful dash; with none (the middle one of sixteen fights; their mean) | | 176; 163 (198; 176) |
| One player: quiet (nothing coming at them) in the whole fight: with the dash; with none | | 36 %; 29 % |
| Quiet, both standing: the same two | 96 % | 35 %; 28 % |
| Quiet, one left alone (mostly the Cane): the same two | 78 % | 38 %; 31 % |
| Health lost a minute, both standing: the same two | 0 (none) | 170; 163 |
| The same, one left alone (mostly the Cane) | 32 (none) | 138; 124 |
| Length of the fight | 31 s | 75 s |
| Four players: quiet, both standing; one left alone | 94 %; 81 % | 54 %; 47 % |
| Four players: health each loses in the whole fight | | 92 (mean 97); without One Each, Dears 59 (mean 62), with 49 % and 40 % quiet |

(After: sixteen fights a number, by `tests/bots/far_fights.gd`, with the factor of the fifth place, 1.8. Before: with the older measure and without that factor, which did not exist yet. Fights differ a great deal: 0 to 578 lost. The lone Cane's third row, from the north, first came with these numbers: until then it stood on the first row by a mistake in the file. It brought four players' quiet from 48 % to 44 % and cost one player no more. A bot pinned in a corner with the boss on top of it is counted as quiet, while it loses the most.)

**How hard one hit is**, of 100 health, before the factor of the fifth place (1.8) and with it: a small shot 4 to 7 (7 to 13), the big one 10 (18), melee 11 to 13 (20 to 23), a slam or a burst seen coming 17 to 19 (31 to 34). Nothing limits what one cast takes (the owner, 2026-12-29: "Don't add custom limits. Attacks should hurt, and if a player is not positioner correctly they shall pay"; until then 45): a ring of 24 shots is born on one spot, and takes 149 at once of who stands on it. Who walks away from the first moment of the warning is out of its middle (of Slip and Slide's by a step aside, for who runs on along the charge is caught up with, up to 85); for that Fetch is warned of for 0.85 s (0.7 before). While both stand, the small shots are not Heavy: that shoved the player into a wall, a second hit nobody saw coming, and was a sixth of all that was lost. **With several players** each of the two turns to whoever it aimed at longest ago (`AIProfile.turns`), so nobody rests far away.

## Two that work together

1. **One presses, one holds the floor.** The Crutch comes for you wherever you are: a leap that lands where you stood, a charge, a sweep. The Cane fills the hall: rows from both walls, rings, fans. Keep far from the one and you are in the other's.
2. **They take turns at the big ones.** A big attack starts only while the other is not in a big one, nor in the short opening after it. One that cannot take its turn loses it after 1.2 s (the Crutch) or 1.5 s (the Cane).
3. **Twice they do one thing together** (`AttackPlan.calls`), each with its own time (22 and 24 s):
   - **A Leg Up:** the Cane comes up to the Crutch, which swings and flings it at you (`on_expire homing overcharge ×2 reach ×2 faster leap · nova slow frost bolt`), and leaps after it.
   - **Mind the Gap:** the Cane's rows come from both sides while the Crutch stamps rows down from the north (`broadside ×3 plus_three ×3 slow reach ×2 bolt`): a grid with holes that walk.
4. **The Cane covers the Crutch.** As the Crutch's opening begins it may send one short, cold fan (once in 10 s at most).
5. **They go for different players.** Each takes the nearest player the other is not after, while there is one.
6. **Their attacks hit each other,** as every enemy's do, but neither turns on the other for it; both resist frost (0.6, the most a boss may), so the other's ice slows them little.

## The attacks

Every attack winds up with a lane or a ring on the floor, as wide as it strikes, and so does what it sets off apart from itself (Hobble's spin at the end of its run, the blades of Lend a Leg and Stand Back, the blows of Knock, Knock: `StrikeRings`, gameplay/actor/README.md), 0.45 s at the least and 0.55 to 0.9 s for what hurts much. One that follows you stops 0.35 s before it goes (the Cane 0.3 s); a leap comes down where you stood as it left the floor. In a card list, `·` stands before what a trigger casts, or between the casts of a multicast. How much each takes is above ("How hard one hit is"). A shot of your own that the Crutch strikes back takes 15 at most.

### The Crutch

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Upsy-Daisy** (big, first) | `on_expire homing overcharge ×2 reach ×2 faster leap · nova slow bolt` | 0.6 s, then the ring it lands in | it crouches, springs off its foot, comes down on you and throws eight slow shots; close by it goes on into Sweep the Leg | out of the ring while it is in the air, then between the shots |
| **Hobble** (big) | `on_expire plow jolt reach ×2 dash · bigger scythe` | 0.65 s, a lane | rocks, charges the length of the room, spins where it ends | sideways, and not to its end |
| **A Leg Up** (big, with the Cane) | `bigger heavy scythe`, then Upsy-Daisy | 0.75 s | swings, throws the Cane, follows it | two rings, one after the other |
| Sweep the Leg | `bigger heavy scythe` | 0.8 s, a ring | leans back and spins all round | step out of the ring |
| Mind Your Toes | `on_cast bigger overcharge hammer · broadside plus_two slow faster bolt` | 0.6 s | rises, holds, stamps: a crater, and a row of three rolls out of it | sideways past the row |
| Shove Off (on its toes) | `heavy bigger claws` | 0.5 s | rakes three times and shoves | do not stay on its toes |

### The Cane

| Attack | Cards | Warning | What it is | How to dodge |
| --- | --- | --- | --- | --- |
| **Mind the Step** (first, every 12 s) | `broadside ×3 plus_three ×2 slow reach ×2 bolt`, planted at both walls | 0.9 s | rows of seven that come from both sides, the one's lanes between the other's | walk through a gap, then the next |
| **Black Ice** (every 9 s) | `nova plus_two slow reach frost bolt`, planted | 0.8 s | rings that open as they go, each turned a little from the last | through a gap |
| **By the Crook** (big) | `reach ×2 bigger ×2 chakram` | 0.7 s | one great hook out and back | aside, both times |
| **One Each, Dears** (two players or more, every 9 s) | `plus_three slow reach ×2 bigger chakram`, three times | about 1 s each, one after the other | four hooks for one of you, then for the next, then for a third, out and back | sideways out of your own, then mind your friends' |
| Tap, Tap, Tap | `plus_two ×2 slow faster bolt` | 0.5 s | fans of five, over and over | one step sideways |
| After You (covers) | `plus_two frost bolt` | 0.45 s | a small bow, and a quick cold fan | one step sideways |
| Spry | `teleport` | hits nobody | a blink away from who comes close, every 4.5 s at most | chase it into a corner |

### Alone: the Crutch, holding the Cane

| Attack | Cards | What it is |
| --- | --- | --- |
| **Black Ice** (first, every 5 s) | `nova plus_three slow reach frost bolt`, planted for 4.4 s | it whirls, plants itself, and rings pour from there while it goes on fighting |
| **Upsy-Daisy**, twice running | as before, `nova slow frost bolt` where it lands | leap, leap, and Sweep the Ice |
| **Sweep the Ice** | `on_cast bigger heavy overcharge ×2 scythe · plus_three plus_two heavy reach frost bolt` | the sweep, and a fan of six out of it |
| **Slip and Slide**, then **Fetch** | `on_expire plow jolt overcharge ×2 reach ×2 dash · nova curl slow frost bolt`; `plus_two reach ×2 bigger chakram` | a charge that ends in a bending ring, then three hooks |

### Alone: the Cane, carrying the Crutch

| Attack | Cards | What it is |
| --- | --- | --- |
| **Mind the Step** (first, every 6.6 s) | quicker rows, for 6 s, that cross the whole hall, and the Crutch's slow row from the north with them | it no longer waits for them: it fights on through its own rows, and no corner of the hall is safe |
| **Upsy-Daisy**, then **Knock, Knock** | the leap, `· bigger pulse`; `plus_two on_expire heavy curl bolt · bigger overcharge hammer` | it comes down on you, then three bending shots with a blow where each ends |
| **Lend a Leg** | `timer heavy bigger reach bolt · bigger overcharge scythe` | a shot that spins a blade every half second |
| **Stand Back** (close by) | `nova heavy on_expire bolt · bigger overcharge scythe` | eight shots that end in a ring of blades |
| **One Each, Dears** (two players or more) | as before | |
| Tap, Tap, Tap | as before | |

**Every attack of either has a way through by walking alone,** from its toes or from its range, with the aim locked as late as it is; the Crutch's with the Cane's fan on top as well: worked out by the solver over the whole floor (`test_crutch_ways.gd`, `WayThrough`). The one exception is Shove Off, the small price of standing on the Crutch's toes. A charge is checked by its lane's width, a leap by its ring against the time it is in the air, and what either ends in from where it stops.

## The intro and the end

**The intro** names them both, over one picture of the two, weary and then furious: "Eleven months I held that wizard up. Eleven!" "And I found the dry side of every puddle, if you please." "Do mind your knees, dear. My friend swings low." The one-line story stands under their name, on two lines where it needs them. In the dark before it, two walk up in step: a rubber foot, a tap.

**The end:** the last one tips over with the other still tied to it, and they lie there together, their eyes shut. Only then is the boss downed, for its coins and for the deeds.

## One player, and four

- **One player:** both are after you, one pressing and one holding the floor. What to learn is which to bring down first.
- **Two to four:** they part, so the group chooses: split and keep them apart, or bring them together so their attacks hit each other. Health grows by 0.7 of itself for each player after the first. The attacks do not change, but for one the Cane has only for two or more: One Each, Dears, a throw for each of three.
- **Numbers:** 1450 health (the Crutch), 1050 (the Cane), set so that a good player alone fights for 60 to 90 s.
- **One blast that would take both** takes the first it strikes; the other is protected, so the merge always comes.

## Where they stand

The castle's front door ([third-place.md](third-place.md)). They do not guard it: they were thrown out of it, and they want to be let back in. It stays shut until every other boss is down, so these two are what you meet as it opens, and they would rather go in before you. That adds a boss before the Favourite and moves none.

They have the castle's front hall (`castle_hall`, 2026-12-26; [wizards-castle.md](wizards-castle.md), CS8a): their umbrella stand as high as a tree, and four chess men to break a charge on. It is the first room behind the cat flap in every run (CS8c), and the developer menu's `duo_trial` alone; `biomes` stays empty, since the run's file names them (`KindRule.foes`).

## General pieces it brought

What was there already: attacks in turn with pauses (`AttackPlan`), a phase with its own staffs, look, music and protected transition, a boss bar with a row for each body, and a burst's payoff that waits for the last piece. The Bound Three are one body, then three foes that know nothing of each other, so they do not cover this.

| Piece | For |
| --- | --- |
| A boss stands with **partners** (`EnemyBase.partners`), who know each other; the payoff (coins, the boss's death) waits for the last | any pair or group |
| A phase that starts **when a partner falls** (`EnemyPhase.partner_falls`), heals up to a share (`heals_to`) and has a cue as its transition ends (`done_cue`) | any phase |
| Attacks that **take turns** with a partner's, one that **covers** a partner's opening, and one made only **within** a reach (`AttackPlan.takes_turn`, `covers`, `within`) | any planned attacks; `within` for a boss alone too |
| Two partners make **one attack together** (`AttackPlan.calls`, `called`, `meets`; `AIJoint`), and never hold a grudge against each other | any pair or group |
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

- **Every attack has a pose of its own,** with the whole body in it, a strike with weight (it squashes, goes past and swings back) and a cue as it lands. The Crutch rocks, leans far back, crouches and springs, rises and stamps; its foot cracks the floor and throws dust. The Cane twirls before Black Ice and After You, swings its crook in By the Crook, and lies far back before it is thrown.
- **Warm is the Crutch's, cold is the Cane's,** in every attack: what each swings leaves an arc of light in its colour (nothing while it stands), and so do its sparks and its light on the floor. A last phase has both. Each has a thin rim of its colour down one side, so that it stands off a dark floor.
- **Dust is crisp** and flies the way of the blow.
- **Loose bandage** hangs from both as a ribbon: it trails, whips round with a swing, and unrolls a little in a wind-up. Stuffing flies from the Crutch's pad when it is hit, chips of ice from the Cane.
- **They act as a pair.** They are found leaning on each other: the Crutch stamps, the floor cracks, they come apart, and only then does the first attack begin (1.7 s). One starts when the other is hit. Where they pass close, the Cane vaults over in a twirl and the Crutch ducks. Between attacks each has three small habits.
- **The end:** both go down in the same dust, still tied together, the glow going out with them.

`tests/screenshots/shot_crutch_moves.gd` films each of these as a strip in the game.

## What it costs

Nothing until they stand: no node, texture or step of theirs is in a run without them, and each body is an item of its own. On the web, four players in four equal panels against the two of them take 41 ms a frame (median; 60 at the 95th percentile), 12.4 ms a tick and 131 draw calls, where `tools/web_budget.py` allows its four-player row 63, 95, 29 and 275. The pick-up played by both at once, again and again, every six seconds, takes no more: 34 and 50 ms, 10.3 ms a tick, 133 draw calls. (Rows made for the measuring and not kept; 2026-12-24.)

The rework of 2026-12-29 costs the same: four players against both last forms at once, more than the game ever has (`4p duo web`, bench/README.md), take 11.4 ms a frame of the game's own work where they took 11.5, and against the two as the fight opens 11.2 where they took 11.1 (no drawing, the mean of three runs of ten seconds each, which differ by 1 to 3 ms).

## Left out for now

A place in any run. (Their hall came with the wizard's castle, CS8a, and their music with its CS10: `audio/music/boss_duo/`, the wizard's dance with the bad leg still in it, a waltz one step short.)
