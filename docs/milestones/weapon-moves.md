# New moves for the Katana, the Whip and the Javelin

**Status (2026-12-31): the owner has chosen; three sessions are building, one a weapon.** The Katana's storm is in the game (docs/CARRIERS.md, "Flurry"). What the owner said is in quotes; the rest is Claude's proposal. All numbers are the mockups', not balance.

## The owner's answers (2026-12-31)

- Asked for: "I think we need to be clear on WHY a player should choose melee over ranged. And why he should choose eg. Whip or javelin over katana. I just don't see them as doing something differently enough atm".
- Chosen: **"Rebuild the weapons": "Give the Katana, Whip and Javelin completely new moves, size and pace, so they no longer feel like the same swing. You see mockups first."**
- What feels best about melee elsewhere, all four picked: weight, speed and flow, timing, being unstoppable. And: "Please also look at melee weapons from other games".
- Melee's trouble (2026-12-30): "I take too many hits", "It doesn't grow", "Hard to reach foes".
- Refused: bonus rules on a weapon, as **"Too fixed"** and **"Too small"**; four general ways of fighting (raise and drop a huge weapon, each swing a dash through enemies, turn a blow aside, whirl while walking), as grips and as cards; Homing, Bounce, Chain and Pierce on weapons.

**Chosen by the mockups (2026-12-31, question selector):**

- Katana: **"A: Storm of cuts".**
- Javelin, neither of the two: **"Today's. But more like a stab, that stabs everything from the player to the top point."**
- Whip: **"I like B. BUT that is just how the whip should work with the spiral card".** So the plain Whip stays as it is, and Spiral on a Whip makes the waves.
- The Katana's storm as built, slower on crowds than the arc: **"Add it as it is"** ("It looks just like the animation. The Katana becomes better against single enemies, and the Scythe is the one for crowds."). Blast, more than twice as strong on it: **"Keep it strong"**.
- Order: **"All three in a row"**, each into the game as soon as it is done.
- Enemies and bosses keep today's strikes.

## What is built

### Katana A: a storm of cuts (chosen)

1. **What you do.** Hold the button and the blade is too fast to see: thin, straight cuts flash through a patch right in front of you, ten a second, each at another angle, and whoever stands in it is hit again and again. You walk at full speed all the while. Let go and it stops with the burst it is in, within half a second.
2. **At a glance.** A scribble of straight white lines, two and a half cells wide, touching you. No arc anywhere. It never pauses.
3. **When to choose it.** When you want to stand in the middle of them and keep moving; the Whip stops on the first of them, and a Bolt hits one enemy where this hits all in the patch.
4. **Cards.** One cast is a burst of five cuts (half a second), so each card works once a burst, and holding casts burst after burst. +2 shots: two more patches, fanned out. Elements colour the cuts. On hit: casts from the enemy that was cut. Reach: the patch lies further out and is longer. Bigger: longer, thicker cuts. Hold: the storm goes on by itself while you walk and use another staff. Echo: the burst comes again where it was. Nova: a patch on each of eight sides.
5. **Risk of its own.** The Claws are the nearest weapon (three quick rakes a cast). They sweep outward in arcs and stop; this crosses itself and doesn't stop. If the two still feel alike in play, the Claws must change next.
6. **Cost: S to M, 1 to 2 PRs.** A strike along a line exists already (the Javelin's). New: the row of cuts in one cast, a counter for the angle in the state and snapshots, the cuts' look. No new native kernel.

### Javelin: today's, as a stab (the owner's own)

Today's Javelin stays: its size, its reach and its pace are the starting point. It becomes more of a stab, and it hits everything from the player to the spear's point.

### Spiral on a Whip: waves down a rope (chosen)

1. **What you do.** Hold the button and a thick rope lies out in front of you, six cells long. Your hand shakes it, and wave after wave runs from you to its end. Whoever a wave passes is hit and thrown to the side.
2. **At a glance.** A big, rolling snake, two cells from side to side. Everything about it curves and nothing is still.
3. **When to choose it.** When a long corridor of them comes at you; a Bolt takes one line of it, this sweeps it from side to side.
4. **Cards.** +2 shots: three ropes in a fan. On hit: where the wave meets them. Reach: a longer rope. Bigger: higher waves. Hold: it goes on by itself. Echo: a second rope a beat behind. Nova: eight ropes; probably too much to read.
5. **Risk of its own.** It fills the screen when four play.
6. **Cost: L.** New: a hit along a moving curve every tick, which may need a native kernel and its GDScript twin, checked to the bit; and the rule that Spiral works on a Whip.

The points above were written for a Whip that always does this. Now the plain Whip stays as it is, and only the Spiral card brings the waves. What a held button and the other cards do on it is for the building session to settle.

## Enemies and bosses

**They keep today's moves.** The Bone Husk, the Crypt Mite, the Splinter, the Old Broom, the Shears and the Wizard strike with a Katana, the Fishing Rod with a Whip, the Castaway and the Wizard with a Javelin, and their warnings and their fights are built on those strikes.

The game can already do this for reach: a card reaches further in a player's hands than in an enemy's (`wizard_reach`). In the same way the card gets one more line, saying which move a **player's** staff makes. An enemy that copies your spell gets today's strike of the same card, so it is no harder to face. Souls and copies of you use your move.

The price: today's three strikes stay in the code beside the new ones, and the card's text is about yours only.

## Build order

All three in a row, each into the game as soon as it is done: the Katana's storm (with the line that gives players a move of their own), the Javelin's stab, Spiral on a Whip.

**Risks**

- **Triggers.** Ten cuts a second, or waves that never stop, hit far more often than one swing. On hit and the elements must go off once a burst, or once every so often, not on every cut, or the Katana beats everything.
- **Combos and tests.** The cards' tests and combos, and the check of which cards work together, are about today's strikes, and every card has to be played again on what changes.

## Not chosen

- **Katana B, one drawn cut:** a wait with the sword in its sheath, then one line seven cells wide.
- **Javelin A, the pike:** held out four and a half cells, slow, pushing back what its point meets.
- **Javelin B, throw and call:** thrown, left standing, called back through everything between.
- **Whip A, the noose:** a loop that falls round a group, shuts and drags them into a heap.

With the pike went the questions of slower walking and of the name Pike.

## Mockups

On the branch `shots/claude/weapon-moves-plan`: a `.gif` (today's weapon above, the new one below) and a `_strip.png` each for `katana_a_storm`, `whip_b_wave` and the four not chosen, and two pictures side by side. The weapons are drawn stand-ins without sound.

The throwaway script that drew them is there too, in `script/`, for the curves and the timing only: `mock.gd` (`_move_ka` and `_cut` the storm, `_move_wb` and `_wave` the waves) and `mock_arms.gd` (`_ka`, `_wb`: how they are drawn). It is not game code: it uses the engine's own trigonometry and no state, which the simulation may not.
