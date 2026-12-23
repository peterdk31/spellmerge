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

It sleeps in the middle of its hall, sunk to its binding in a great heap of its own sweepings, like any broom somebody left there. A wizard comes within 120 px: it shudders, the dust runs in to it, and it heaves itself up out of the heap (about 3 s, untouchable meanwhile). Then its two lines, its bar and its music, as before.

## The phases

Every Sweep has a lane on the floor, exactly as wide and as long as it strikes (the owner's complaint of 2026-11-18). A lane that follows you stops following before it goes. One attack at a time, with a pause after each; the pauses shrink to 0.6 of themselves as its health runs out.

### Phase 1: Tidying up (from full health)

| Attack | Cards | Warning | Held, then pause | What it is | How to dodge |
| --- | --- | --- | --- | --- | --- |
| **Sweep** (opens) | `on_wall bigger lumber plow dash · pulse` | 0.8 s, a lane that stays put | 2.2 s, 1.2 s | a charge that carries you to the wall; a ring of dust where a wall stops it | step out of the lane; a pillar stops it |
| Dust flick | `triple · bolt bolt bolt` | 0.5 s | 3.6 s, 1.0 s | three quick flicks at you | keep walking sideways |
| Brushstroke | `plus_two ×2 · curl · slow · bolt`, two heaps rise | 0.7 s | 4 s, 1.2 s | broad strokes of five that bend as they go | walk against the bend |
| Round the edges | `mirror · lumber · saw` | 0.9 s | 1.6 s, 1.4 s | two discs of dust that run along the walls, one each way | keep off the walls |
| Swat (between attacks, close by) | `bigger heavy katana` | 0.35 s | | throws you off | don't stand on its bristles |
| Big Sweep (about every 20 s) | `on_wall reach ×2 bigger lumber plow dash · pulse` | 1.2 s, from the hall's end | | the Sweep, twice as long | behind a pillar, or out of the lane |

### Phase 2: Under the rug (below 66%)

It beats the floor, the air clears, and every heap that still stands wakes as a mite (two at least, for one player; one more for each other player). More come while it lasts, out of the heaps its strokes gather.

| Attack | Cards | Warning | Held, then pause |
| --- | --- | --- | --- |
| **Sweep, and back** (opens) | the Sweep twice, aimed anew each time | 0.7 s each, the lane follows, then stays put for the last 0.3 s | 4.2 s, 1.4 s |
| Brushstroke | as before | 0.7 s | 4 s, 1.2 s |
| Round the edges and the flick | both, 1.2 s apart | 0.9 and 0.5 s | 4 s, 1.4 s |
| Swat, Big Sweep | as before | | |

### Phase 3: Spring cleaning (below 33%)

Its bristles catch fire. The mites it called crumble, so all eyes are on the lanes and the dust.

| Attack | Cards | Warning | Held, then pause |
| --- | --- | --- | --- |
| **Burning Sweep** (opens), two heaps rise | `timer on_wall bigger lumber plow fire dash · slow fire pool · pulse`, twice | 0.7 s each, as above | 4.2 s, 1.6 s |
| Sparks | `nova · curl · slow · fire · bolt`: rings of embers that bend | 0.8 s | 3.6 s, 1.2 s |
| Ember flick, two heaps rise | `triple · fire bolt ×3` | 0.5 s | 3.4 s, 1.0 s |
| Swat, Big Sweep | as before | | |

**A heap that bursts** hurts everybody within about 40 px, the broom above all: its blast staggers fourfold (Jolt). About four of them daze it for the meter's 2 s.

## The arena

The hall keeps its shape, its size, its doors and its four pillars. About eight dust heaps lie in the drifts round the swept ring in place of today's few; they rise again where they lay while the fight lasts, one at a time by the clock, or when a stroke gathers them. The pillars break as they do now, so shelter runs out.

## The numbers to start from

900 health for one player and 0.7 of that more for each other, as now; power 2, 2, 2.2. **Aim:** an ordinary crypt build beats it alone in 90 to 150 s, more often than not; four players in 150 to 210 s with a few downs. Each attack is measured (hits a minute) before and after, by bots, at 1, 2 and 4 players.

## General pieces it needs

- **A planned attack that follows can lock its aim** (`AIProfile.aim_lock`, which a plan ignores today): the lane follows, then stays put for the last part of the wind-up. For every enemy with plans.
- **A room's props may rise again from more than one broken state** (`PropRegrowth`): dust is swept up from a flat heap as from a burnt one.
- **An entrance for a body with a face of eyes and brows**, if the one built for a body of light does not do already.
