# The Old Broom, reworked

**Asked for by the owner, 2026-12-23:** "But first, we really need to redo the old broom boss. He needs a complete rework using some of our new features to make the fight better". This replaces the fight of [boss-old-broom.md](boss-old-broom.md) (its two phases and its attacks); who the broom is, its body, its intro's lines, its deeds and its drops stay.

## What makes it its own

The Last Mourner is patterns of light and staffs that stand up. The Old Broom is **one body that sweeps, and the dust it sweeps**. Its hall is full of dust heaps, and what becomes of them is the players' choice all through:

1. **Dust gathers.** Its strokes sweep loose dust up into heaps, near whoever it fights. Walk through a heap and it lies flat; fire makes it burst, a flat one too.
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
| **Sweep** (opens) | `on_wall lumber plow dash · pulse` | 0.8 s, a lane that stays put | 2.2 s, 1.2 s | a charge that carries you to the wall; a ring of dust where a wall stops it | step out of the lane; a pillar stops it |
| Dust flick | `triple · bolt bolt bolt` | a lane at you | 3.6 s, 1.0 s | quick flicks of three | keep walking sideways |
| Brushstroke | `plus_two ×2 · curl · slow · bolt`, two heaps rise | a lane at you | 4 s, 1.2 s | broad strokes of five that bend as they go | walk against the bend |
| Round the edges | `mirror · reach · saw` | a lane | 1.6 s, 1.4 s | two discs that run along the walls, one each way | keep off the walls |
| Swat (between attacks, close by) | `bigger heavy katana` | 0.35 s | | throws you off | don't stand on its bristles |
| Big Sweep (about every 20 s) | `on_wall reach ×2 lumber plow dash · pulse` | the longest | | the Sweep, twice as long | behind a pillar, or out of the lane |

### Phase 2: Under the rug (below 66%)

It beats the floor, the air clears, its brows come down and dust falls off its bristles. Every heap that still stands wakes as a mite, up to five for one player and one more for each other; with the hall tidied only two come, and one more for each other player. More come 7 s after the last has fallen, out of the heaps its strokes gather. A heap walked flat wakes nothing.

| Attack | Cards | Held, then pause |
| --- | --- | --- |
| **Sweep, and back** (opens) | the Sweep twice, aimed anew each time | 4.2 s, 1.4 s |
| Brushstroke, two heaps rise | as before | 4 s, 1.2 s |
| Round the edges and the flick | both, 1.2 s apart | 4 s, 1.4 s |
| Swat, Big Sweep | as before | |

### Phase 3: Spring cleaning (below 33%)

Its bristles catch fire and its music's second layer comes in. No more mites are called, so all eyes are on the lanes and the dust.

| Attack | Cards | Held, then pause |
| --- | --- | --- |
| **Burning Sweep** (opens), two heaps rise | `timer on_wall lumber plow fire dash · slow fire pool · pulse`, twice | 4.2 s, 1.6 s |
| Sparks | `nova · curl · slow · fire · bolt`: rings of embers that bend | 3.6 s, 1.2 s |
| Ember flick, two heaps rise | `triple · fire bolt ×3` | 3.4 s, 1.0 s |
| Swat, Big Sweep | the Big Sweep burns too | |

**A heap that bursts** hurts everybody within its blast, the broom above all: `jolt ×2 fire blast pulse`, so it staggers many times over. For one player two bursts are about enough to daze it; with more players its meter is longer.

## The arena

The hall keeps its shape, its size, its doors and its four pillars. Ten dust heaps lie about it in place of today's few. One that has blown or been kicked flat rises again 20 s later, one at a time, while the fight lasts, or at once when a stroke gathers it. The pillars break as they do now, so shelter runs out.

## The numbers

720 health for one player (900 before) and 0.7 of that more for each other, as before; power 2, 2, 2.2.

MEASURES

## General pieces it added

- **A planned attack that follows locks its aim** (`AIProfile.aim_lock`, which a plan ignored): for every enemy with plans.
- **A room's props may rise again from more than one broken state** (`PropRegrowth.also_broken`).
- **Adds may wake only from props still whole** (`EnemyAdds.whole_only`).
- **A buried part that shares its parent's material is cut at the floor too**, and the face it carries is cut with it and sleeps until it is out (`BodyPart.ground_cut`, `Face.go_under`).
