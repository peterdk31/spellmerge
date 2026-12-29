# The Old Broom, reworked

**Asked for by the owner, 2026-12-23:** "But first, we really need to redo the old broom boss. He needs a complete rework using some of our new features to make the fight better". This replaces the fight of [boss-old-broom.md](boss-old-broom.md) (its two phases and its attacks); who the broom is, its body, its intro's lines, its deeds and its drops stay.

## What makes it its own

The Last Mourner is patterns of light and staffs that stand up. The Old Broom is **one body that sweeps, and the dust it sweeps**. Its hall is full of dust heaps, and what becomes of them is the players' choice all through:

1. **Dust gathers.** Its strokes sweep loose dust up into heaps, near whoever it fights. Walk through a heap and it lies flat (whoever walks: the broom's own Sweeps flatten what they cross as well); fire makes it burst, a flat one too.
2. **Dust bites.** In phase 2 every heap still standing wakes as a mite. So kicking heaps flat in phase 1 means fewer mites. A mite that came out of a heap leaves its dust where it dies.
3. **Dust burns.** In phase 3 its bristles are on fire, and it cannot stop sweeping. Each heap it sweeps through bursts under it, hurts it and fills its stagger meter. So: stand behind the dust, let it come, step aside.

Nothing here needs a fire build. The burning broom lights its own dust.

**Left out on purpose:** oil (a second thing that burns, beside dust, only muddles what to watch), hovering and vanishing (the Mourner's), black holes, portals, a circle of adds, lent elements. Nothing holds it unhurt: this is the first boss, and a hit on it should always count.

## The entrance

It sleeps in the middle of its hall, sunk in the floor to its handle, a heap of its own sweepings against it, like any broom somebody left there. A wizard comes within 120 px: it shudders, the ground breaks, the dust runs in to it, and it heaves itself up, eyes shut until it is out (3 s, untouchable meanwhile). Then its two lines, its bar and its music, as before.

## The phases

Every Sweep has a lane on the floor, exactly as wide and as long as it strikes, and no wider than its bristles (the owner's complaint of 2026-11-18). Until this rework it was half as wide again: the check measured the bristles in the pixels of the 2x art, twice what the world shows. A lane that follows you stops following 0.3 s before it goes; in phase 1 none follows during a wind-up. One attack at a time, with a pause after each; the pauses shrink to 0.6 of themselves as its health runs out.

### Phase 1: Tidying up (from full health)

| Attack | Cards | Warning | Held, then pause | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Swept Rows** (opens, then the Sweep at once) | `broadside ×4 · plus_two · plus_three · slow · reach ×2 · (void) · bolt` | 1.6 s, a track where each shot will fly | 8.4 s, 0.8 s | a row of six shots from the left, a row of six from the right (below) | stand between two tracks; one step |
| Sweep | `on_wall lumber plow dash · pulse` | 0.8 s, a lane that stays put | 2.2 s, 1.2 s | a charge that carries you to the wall; a ring of dust where a wall stops it | step out of the lane; a pillar stops it |
| Dust flick (less often: weight 0.6) | `triple · bolt bolt bolt` | a lane at you | 3.6 s, 1.0 s | quick flicks of three | keep walking sideways |
| Brushstroke | `plus_two ×2 · curl · slow · bolt`, two heaps rise | a lane at you | 4 s, 1.2 s | broad strokes of five that bend as they go | walk against the bend |
| Round the edges | `mirror · reach · saw` | a lane | 1.6 s, 1.4 s | two discs that run along the walls, one each way | keep off the walls |
| **Settling Dust** (after his opening, then goes on; since 2026-12-29) | `plus_two · nova · slow · reach ×2 · bolt` | 1.2 s | under the others | every 5 s a thin, slow ring of dust from the hall's middle, its shots where the last one's gaps were | stand between two of its shots, and step over for the next |
| Swat (between attacks, close by) | `bigger heavy katana` | 0.35 s | | throws you off | don't stand on its bristles |
| Big Sweep (about every 20 s) | `on_wall reach ×2 lumber plow dash · pulse` | the longest | | the Sweep, twice as long | behind a pillar, or out of the lane |

**Why the dust settles** (2026-12-29: "I guess for a ranged character they are too easy", the owner, with "The first place's bosses stay gentle"): with four players he goes for one at a time, and whoever kept away had nothing to dodge for up to 20 s. Now it is 14 s, and that is his opening, where the rows come alone; from then on 9 s at the most, in each form. The four have nothing to dodge for 65 % of the fight (71), one alone 59 % (58) and 9 s at the longest. The dust goes on under all three forms, and is drawn like any attack (four times as likely; in the last form it has a clock, first at 13 s, so the Big Sweep keeps its turn). When an attack of two staffs (the rows; round the edges with the flick) needs its hand it ends, until it is drawn again. Nothing else of him is changed, and a shot of a ring takes about 2 of 100 health.

### Phase 2: Under the rug (below 66%)

It beats the floor, the air clears, its brows come down and dust falls off its bristles. Every heap that still stands wakes as a mite, up to five for one player and one more for each other; with the hall tidied only two come, and one more for each other player. More come 7 s after the last has fallen, out of the heaps its strokes gather (or round it, with none whole). A heap walked flat wakes nothing.

| Attack | Cards | Held, then pause |
| --- | --- | --- |
| **Sweep, and back** (opens) | the Sweep there and back, as often as fits (two or three), aimed anew each time | 4.2 s, 1.4 s |
| Brushstroke, two heaps rise | as before | 4 s, 1.2 s |
| Round the edges and the flick | both, 1.2 s apart | 4 s, 1.4 s |
| **Swept Rows** (after 9 s, then every 18 s) | seven a row | 5.2 s, 1 s |
| Swat, Big Sweep | as before | |

### Phase 3: Spring cleaning (below 33%)

Its bristles catch fire and its music's second layer comes in. No more mites are called, so all eyes are on the lanes and the dust.

| Attack | Cards | Held, then pause |
| --- | --- | --- |
| **Swept Rows** (opens), then at once a Burning Sweep through the last of them | seven a row | 5 s, 0.3 s |
| **Burning Sweep**, two heaps rise | `timer on_wall lumber plow fire dash · slow fire pool · pulse`, two or three of them | 4.2 s, 1.6 s |
| Sparks | `nova · curl · slow · fire · bolt`: rings of embers that bend | 3.6 s, 1.2 s |
| Ember flick, two heaps rise (less often: weight 0.6) | `triple · fire bolt ×3` | 3.4 s, 1.0 s |
| Big Sweep, burning | with the attacks now, no run-up first: its lane follows, then stays put | 3 s, 1.4 s |
| Swat | as before, between attacks | |

### Swept Rows

The owner, 2026-12-28: "I also like the pattern i saw from the wizard, where multiple parallel bullets fly towards (but offset a bit) another row of multiple parallel bullets (in a different color) from the other side. I think an earlier boss needs to cast this pattern. Players should learn early that this is a bullethell game and learn how to dodge".

He sweeps a row of shots across his hall from the left, and one from the right, a little lower, that fly through each other. It is the first pattern a player meets, so it is a **lesson**:

- **It comes first, and alone.** The fight opens with it: one row from each side, and he does nothing else until they have flown. No mite is awake. Then comes the Sweep he is known by. Later in the phase it is drawn half as often as the rest.
- **It is always seen.** Nothing breaks the rows of phase 1: his stagger meter does not fill while they are under way (`AttackPlan.takes_stagger`), though every hit hurts him as ever. Without that a strong player alone broke them in five fights of six, before they flew. A freeze still holds them back a moment. Those of phases 2 and 3 can be broken like any cast.
- **It is shown.** A track runs out along the way of every shot as he draws back, as wide as it strikes, and stays until the shot has gone by. 1.6 s in phase 1, 1.1 s after it.
- **There is room.** Six shots a row, 71 px apart, in phase 1; seven, 57 px apart, after it. A shot strikes 7.5 px either side.
- **Two colours, two shapes** (for whoever cannot tell the colours apart): round gold orbs from the left, violet stars with four points from the right.
- **It hurts little**: 5 a shot. The pillars stop the shots, so there is shelter too.
- **Then harder.** In phase 2 it comes while the mites are awake. Phase 3 opens with it, and a Burning Sweep, whose lane everybody knows by then, comes through the last of the rows.

The gold rows stay dust in phase 3: fire shots would burst every heap they cross.

What steps back for it: the Sweep opens phases 1 and 3 no more (it is second), the flicks of both are drawn 0.6 as often, and in phase 2 a clock keeps the rows rare enough for every other attack to have its turn. His health is as it was.

The rows are the same in shares of the hall however a world lays it (its marks: `StaffPlant.marks`). `test_old_broom_rows.gd` checks the order, the warnings, the room between shots and the starts in all four layings; `tests/bots/broom_perfect.gd` finds a walk with no hit and no dash.

Measured with it and without it, 2026-12-28 (the bots of "The numbers", six fights alone, four with two, four with four; every fight was won):

| Players | Seconds, before | Seconds, now | By phase, before | By phase, now | Health a wizard lost by phase, before | Now | Falls, before and now |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 44 | 47 | 14, 17, 13 | 11, 21, 16 | 1, 8, 8 | 0, 5, 8 | 0, 0 |
| 2 | 46 | 45 | 13, 18, 15 | 11, 18, 16 | 3, 14, 11 | 0, 15, 4 | 0, 0 |
| 4 | 51 | 48 | 12, 18, 21 | 12, 20, 16 | 0, 9, 20 | 1, 9, 9 | 0, 0 |

So the fight is as long and no harder; the bots read shots better than a new player does. On the web, four players in his last phase (`4p broom web`, three runs each by turns): 20.8 ms a frame before, 21.8 with the rows coming all the while, 134 draw calls both; one run differs from the next by a tenth.

**A heap that bursts** hurts everybody within its blast, the broom above all: `jolt ×2 fire blast pulse`, so it staggers many times over. For one player two bursts are about enough to daze it; with more players its meter is longer.

## How it looks

The owner, 2026-12-23: "The old broom should get new VFX / animations to look much much better!" All of it is drawn only.

- **The body** (`tools/broom_art.py`, `content/bosses/old_broom/bristles.gdshader`): a crooked handle, a worn block with the face in it, a frayed binding, and bristles that are strands on springs: they trail a sweep, whip through at its end, splay when pressed and settle.
- **The face** is sour at rest, sets itself for an attack, goes round-eyed and loose when he staggers, and is lit when he burns.
- **Each attack has its own wind-up**: he rears back for a Sweep and farther, quivering, for the Big Sweep; swings up for a flick; rocks for a Brushstroke; stretches tall for Round the edges; shakes himself for Dust everywhere; and turns through a Swat.
- **The Swept Rows**: he leans right back to the side a row comes from, straw quivering, and throws himself across as it leaves. The tracks are drawn over the floor in broken strokes of bristles, dust rolling at their fronts; dust jumps up where each shot sets off and settles over its track behind it. The sound is one long, wide draw of straw that grows (`broom_rows`).
- **Dust is his element**: it rolls before the bristles, puffs as he comes down, and a brushstroke lies where he swept, never wider than the lane.
- **The dust heaps matter, and look it**: high pale mounds with bristles and a bone sticking out, as wide as they are touched. They hop when he comes down near them, all of them as he pounds the floor before they wake, and embers glow in them once he burns.
- **Spring cleaning**: the fire takes his bristles strand by strand and lights the hall, his strokes are scorched with cooling embers, and a dust heap he sweeps through goes up in a flash of embers and soot.
- **His end**: the binding lets go, the straw is thrown up and drifts down glowing, and the handle stands a moment, creaks and topples.

## The arena

The hall keeps its shape, its size, its doors and its four pillars. Nine dust heaps lie in the drifts round the swept ring in place of today's few. One that has blown or been flattened rises again 20 s later while the fight lasts, never two at the same instant, or at once when a stroke gathers it. The pillars break as they do now, so shelter runs out.

## The numbers

720 health for one player (900 before) and 0.7 of that more for each other, as before; power 2, 2, 2.2.

Played by bots that read the shots and the lanes, in its hall (`tests/screenshots/shot_boss_fight.gd -- --boss=old_broom --room=boss_broom --read --players=N --seed=S`), 2026-12-23:

| Players | Seeds | Won, before | Won, now | Seconds, before | Seconds, now | Downs a fight, before | Downs a fight, now |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1-6 | 2 of 6 | 4 of 6 | 60-114 | 52-93 | 0.7 | 0.3 |
| 2 | 1-4 | 2 of 4 | 3 of 4 | 127-214 | 152-173 | 3.5 | 1.3 |
| 4 | 1-4 | 4 of 4 | 4 of 4 | 103-135 | 78-111 | 1.8 | 1.3 |

Hits a minute, all wizards together, by what hit (one player, two, four):

| | Before | Now |
| --- | --- | --- |
| Bolts (flicks, strokes, sparks) | 4.1, 7.6, 8.9 | 1.9, 4.0, 6.3 |
| Discs | none | 4.6, 4.8, 10.6 |
| Sweeps themselves | 1.2, 2.4, 4.6 | 0.7, 1.0, 1.5 |
| Fire on the floor | 0.5, 1.3, 4.9 | 1.0, 2.3, 0.9 |
| Swat | none | 0.4, 2.0, 2.1 |
| Mites | 0.1, 2.2, 2.0 | 1.0, 3.3, 2.8 |

By the attack under way, now (every hit taken meanwhile, the mites' and the wizards' own on each other too): discs with the flick 3.6, 7.2, 9.6; Burning Sweep 2.5, 2.1, 6.0; Brushstroke 1.6, 2.4, 8.0; Dust flick 1.2, 2.0, 9.3; discs 0.9, 0.7, 3.2; Sweep, and back 0.5, 3.5, 7.1; Ember flick 0.2, 2.5, 3.0; Sparks 0.2, 0.3, 2.0; the Sweep 0, 0.7, 6.8; the Big Sweep 0, 1.5, 2.9.

The dust and its own fire take up to 110 of its 720 health alone. The discs are what hits most: the bots stand near the walls, which is where they run.

## General pieces it added

- **A planned attack that follows locks its aim** (`AIProfile.aim_lock`, which a plan ignored): for every enemy with plans.
- **A room's props may rise again from more than one broken state** (`PropRegrowth.also_broken`).
- **Adds may wake only from props still whole** (`EnemyAdds.whole_only`).
- **An attack over in mid wind-up sees it out** where its profile locks its aim, so the lane never swings at the last.
- **Something may lie heaped against a body in the ground** (`GroundPassage.mound`), sinking as the ground breaks.
- **A buried part that shares its parent's material is cut at the floor too**, and the face it carries is cut with it and sleeps until it is out (`BodyPart.ground_cut`, `Face.go_under`).
- **Bodies of strands, sweeping bodies, gestures and toppling parts** (`BrushBody`, `BodySweep`, `BodyGesture`, `BodyPart.topples`; gameplay/actor/README.md), and a second cue for a death (`EnemyBase.death_cue`).
- **An attack may take less stagger, or none, while it is under way** (`AttackPlan.takes_stagger`).
- **An attack may name the one right after it** (`AttackPlan.then`), with no draw: the rows, then the Sweep.
- **A row of shots may show its ways first** (`SweptLook`, gameplay/ai/swept_look.gd), and a gesture may be done the way a planted staff casts (`BodyGesture.goes_its_way`).
