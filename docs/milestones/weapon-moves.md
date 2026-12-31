# New moves for the Katana, the Whip and the Javelin

**Status (2026-12-31): the owner has chosen; three sessions are building, one a weapon.** The Katana's storm is in the game (docs/CARRIERS.md, "Flurry"). What the owner said is in quotes; the rest is Claude's proposal. All numbers are the mockups', not balance. The Flail, asked about later the same day, has its own section at the end.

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

## The Flail

**Status (2026-12-31): the owner chose B, "Overhead smash": "The ball flies over your head, slams down almost four tiles away and is hauled back through enemies." It is in the game (docs/CARRIERS.md, "Smash").** What follows is the plan it was chosen from; its numbers are the mockups', not balance.

The owner: "The flail also feels kinda underwhelming. Any way to spice that one up? Or should it just be removed?" Then, told that today's ball circles by itself and hits the same area as the Scythe: **"Mock up both moves"**: **A,** "a heavy ball drags behind you, and you swing it by moving and turning", and **B,** "the ball smashes down far away and is dragged back". Removing the card stays possible.

### A: wrecking ball (recommended)

1. **What you do.** Hold the button: the ball drops to the floor on a chain a little over two cells long and stays out. By itself it does nothing. Walk and it scrapes along behind you, through whoever follows you. Turn sharply and it shoots past you to the other side, swings wide on its chain, slows and lies still. Let go and it is hauled in.
2. **On a gamepad: both sticks, by one rule.** The chain hangs from the tip of your staff, and only that tip pulls the ball. Walking moves the tip slowly (dragging); turning your aim from one side to the other jerks it (the swing). Walking alone would feel like towing a cart: the ball was hardly ever faster than you. The mouse aims the same way.
3. **The first five seconds.** Press: the ball thuds down a cell in front of you and hits who stands there. Walk off: it scrapes after you, throwing sparks, and the enemies behind you get hit. Turn to look at them: it flies past you into them. That is the whole weapon.
4. **At a glance.** A big spiked ball on a loose chain, a furrow behind it, and a long hook when it swings. With the rule below it goes round once at most, never on and on.
5. **Damage: one number, however fast.** The ball hits while it glows and throws sparks; dull and dark, it does nothing. Plain walking is already enough to make it glow. Turning wins by hitting more enemies, not by hitting harder. Each enemy at most about twice a second.
6. **When to choose it.** When they chase you: running away is how you attack. The Scythe wants you in the middle of them; this wants you to keep moving. It is weak when you stand still.
7. **Cards.** +2 shots: two more balls on their own chains, a little longer and shorter, so they spread as they swing. Reach: a longer chain. Bigger: a bigger ball and a longer chain. Hold: the ball stays out while you use another staff, whose aim then swings it. Echo: a pale ball follows the same path a moment later, at half damage. Nova: eight balls dropped round you and dragged as a bunch; probably too much to read. Elements: the ball glows in their colour and sets who it hits alight, freezes them and so on. On hit: casts from the enemy that was hit.

**Does it turn into "whirling while walking", which was refused?** As filmed, it can. In a small model of the ball, someone who keeps turning the stick can make it circle without end, even standing still, and the loose floor that allows the big swing also allows this. More friction stops the circling but kills the swing. What does work in the model is one rule: **after once round you the ball digs into the floor**, goes dark and only drags until it has come to rest; then the next swing can start. So a swing goes round about once at most, and walking in a wide circle only drags it. The film has no such rule yet; its one swing is itself about once round. If the rule feels made up in the hand, that is a reason to drop A.

### B: overhead smash

1. **What you do.** Hold the button: the ball is heaved up behind you, flies over your head and slams down almost four cells ahead, hitting all round it. It lies there a moment. Then you haul it back along the floor in under a second, and it shoves aside whoever is in the way. Step sideways meanwhile and its path bends. Then again, about every 1.8 seconds.
2. **At a glance.** A high arc, a crash, a furrow back to you.
3. **When to choose it.** When a group stands a few cells away and you want to stay out of their reach.
4. **Is it something of its own?** As a picture, yes: no other weapon goes over your head. As parts, less so. The slam is the Hammer's, further out, and the Chakram also hits out and back and also comes back to where you now stand. What is left is the weight: the Chakram is light and thin, this is wide, scrapes the floor and pushes. It also comes close to "raise and drop a huge weapon", refused as a general way of fighting; here it is one weapon's own move. And aimed straight up or down the screen, the arc will be hard to see (not mocked up): it shows as little more than the ball growing and its shadow.
5. **Damage: two fixed numbers,** the slam's and a smaller one for the haul.
6. **Cards.** +2 shots: three slams in a fan. Reach: further out. Bigger: a bigger ball and crash. Hold: smash after smash by itself. Echo: a second smash on the same spot a beat later, at half damage. Nova: a ring of eight slams, hauled in together. Elements: on the slam and the haul. On hit: casts from the enemy that was hit.

### Removing it

Small: 1 to 2 PRs (S), and no other card depends on it. But the Favourite (its Loose End) and the Fishing Rod (its Whirl) strike with this very card, so the card, its look and its sounds must stay for them; players only stop finding it. I found no setting that keeps a card for enemies alone, so that would be new. It would touch the three staff recipes that list it (Fine Weapon, Honed Blade, Two Step: each has other weapons in the same slot), its blueprint, its two combos, the tests and bot builds that name it, and saves and runs in which a player already has it. Today's Scythe then covers "all round me" alone.

### What both need

- **Enemies and bosses keep today's whirl** (the owner's rule above), and so does a Flail that no staff holds: one cast by another spell's hit has no one to drag it. So today's code stays beside the new move; the game can already tell a player's staff from an enemy's (`CompiledSpell.foe`, made for the Javelin).
- **The ball cannot go through walls or over pits.** In A the chain may catch on a corner: when it is pulled much too long, the ball hops to you instead of getting stuck.
- **Online play needs nothing new:** where the ball goes follows from the player's steps and aim, which are the inputs already sent. Seen from a client it is as late as the player's own body.
- **The same on every machine:** the ball moves once a tick, by a fixed step, with plus, times and square roots; the staff's angle goes through `DMath`. Its place, its speed, how far round it has gone, the staff's angle and who it struck lately are state, so snapshots have them. The loose chain is only drawn.

| | A: wrecking ball | B: overhead smash |
|---|---|---|
| Size | M to L, 2 to 3 PRs: the ball and its walls; its look and sound; the cards on it | M, 2 PRs: the strike and the haul; its look, sound and the cards on it |
| State | place, speed, staff angle, how far round it has gone, last struck; it lasts as long as the button is held | the phase, where it landed, place, last struck |
| Native kernel | none: one ball a player, a few with cards | none |
| Biggest risk | how it feels: it stands or falls with friction, chain length and the digging in, and has to be tried with a gamepad in hand | that it still feels like the Hammer and the Chakram |

### Recommendation

**A.** It is the only weapon where your feet do the hitting, and it answers "I take too many hits": you deal damage by getting away. B is safer to build and looks good, but its parts exist already. Build A's ball first with its digging in but no cards on it, let the owner play it, and only then do the rest. If it doesn't convince in the hand, B can use the same ball and chain; if neither does, remove the player's card.

### Open questions for the owner (answered: B)

1. A, B, or remove it?
2. If A: should the ball dig in after once round (proposed), or may a player who works for it keep it circling?
3. If A: should letting go haul the ball in at once (proposed), or should it stay lying there until you press again?

### Mockups

On the branch `shots/claude/flail-mockups`: `flail_a_wrecking_ball` and `flail_b_overhead_smash`, each a `.gif` (today's Flail above, held as a player holds it, the new move below) and a `_strip.png`; and `flail_side_by_side.png` (A, B, today's Flail, the Scythe, the Hammer and the Chakram at one scale, and as shadows). In B's fight the player keeps their distance, so today's Flail hardly reaches anyone there. A's GIF starts with the ball already out; the drop at the first press is not shown. The new balls are drawn bigger than today's on purpose. The throwaway script is in `script/`: the ball's motion is `_move_a` in `mock_flail.gd`, without the digging in. It is not game code: it uses the engine's own trigonometry and has no walls.
