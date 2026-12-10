# Body numbers: weight and motion that every thing shares

**Status (2026-12-10): design, for the owner to read.** The owner asked how Spellmerge can make room for emergent, unexpected spells, as Noita does, and chose two directions to design: this one (modifiers change numbers every body shares, and the engine acts on them) and [world-reactions.md](world-reactions.md). Nothing here is built. Numbers are first guesses, to be tuned in play; the decisions that are the owner's are at the end. It changes every knockback in the game, so it is the deeper and riskier of the two.

## Why

In Noita every spell is a body with a speed and a weight, and a modifier only changes those numbers. Nobody wrote "a heavy, fast teleport bolt"; physics plays it out. In Spellmerge a number card counts only where its carrier says it does (`CarrierNumbers`, `StaffCompiler._numbers_count`), and a behaviour does only what was written for it. The table is clear and tested, but it cannot surprise.

Three things in today's code stand in the way:

1. **Weight is only a divisor on shoves.** `Stats.mass` divides a hit's push (`Combat._mass`); a wizard is 1, a boss 6. Shots, runes, walls and decoys have no weight at all.
2. **A push depends on neither speed nor weight.** A hit sets `_knock = direction * strength / mass` (`combat.gd`): the card's fixed `hit.knockback`, from the hit point to the body's middle. A fast bolt and a slow one push the same. **And it replaces the last push** rather than adding to it, so two hits never combine.
3. **Things that stand never move.** A wall, a rune and a pool are still shots with speed 0. Faster even "counts" on them in the compiler (they have the SPEED flag) and does nothing, because 0 × 1.5 is 0: a dead card the builder does not mark. Only the black hole moves (`set_flying`, `move_shot`).

This design gives every thing in the world **two shared numbers, speed and weight**, and three rules for what they do when things meet. No card gets a rule of its own; the cards that change speed, size or weight now change something everywhere.

## The two numbers

| Thing | Speed | Weight |
| --- | --- | --- |
| A wizard, an enemy, a boss | its velocity (the Mover, today) | `Stats.mass`, today (1, 2, 2.5, 6) |
| A decoy | its velocity (it is an actor) | 1, from its card (today it has no Stats) |
| A shot (bolt/atom, swap, black hole) | its velocity (`_vel`, today) | **new**: the carrier's base weight × the cards' weight factors |
| A still thing (rune, pool, wall, field) | **new**: 0 unless a card or a push gives it one; then it slides and slows to a stop | **new**, as a shot's |
| A portal, a beam, a swing, a slam, a pulse | no body: none of this applies (a swing's and a slam's weight is the caster's, as their knockback is today) | none |

**Base weights** (first guesses): an atom 0.2, a swap 0.3, a rune 1, a pool 1.5, a black hole 3, a wall 4, a field 0 (it holds shots, it is not a thing to push).

**The cards' weight factors** (no new card; three cards change):

| Card | Today | With weights |
| --- | --- | --- |
| Heavy | knockback × 4, a slam share, speed × 0.6 | **weight × 4**, speed × 0.6. Its knockback comes out of the weight (rule 1), so a heavy fast bolt shoves harder than a heavy slow one |
| Bigger | radius × 1.6, damage × 1.3, speed × 0.85 | the same, and **weight × 1.6** (a bigger thing is heavier) |
| Faster, Slow | speed × 1.5, speed × 0.3 | the same, and **now they count on still things** (rule 3) |

A weight is a number of the compiled spell, beside `speed` and `radius` (`CompiledSpell.weight`), and a number of each shot.

## The rules

### Rule 1: a push is speed times weight

**When a thing with a body hits another, it pushes it by its own weight times its speed against it, divided by the other's weight.** Not by a fixed number from the card.

- `push = hitter_weight × closing_speed × PUSH_SCALE / target_weight`, in the hit's direction (the hitter's heading for a shot; from the hit point outward for a blast, as today).
- **A blast** (no speed of its own) pushes by `hit.knockback` as today. A swing, a slam and a leap keep their card's knockback, scaled by the caster's weight (a heavy wizard swings harder). So melee and blasts read as they do now; what changes is everything that flies.
- **Pushes add up**, to a most (`KNOCK_MAX`, 900 px/s), instead of the last one replacing the others. Two shots from two players at one foe shove it twice as far. Combat's `_take_pull` keeps the strongest pull, as today: pulls are not pushes.
- `PUSH_SCALE` is set so that a plain bolt at its usual speed pushes as hard as today's `SpellLimits.KNOCKBACK`: no change for the default case.
- Hex (reversed, × 0.5) and gust (stronger) still act on the push, as today.

### Rule 2: what is shoved hits what it runs into

**A body shoved faster than `RAM_SPEED` (80 px/s) hits the first body, still thing or wall it runs into**: today's slam into a wall (`Combat._check_slam`), for every thing.

- Into a wall: the slam damage, as today.
- **Into a body**: both take `damage = weight × speed × RAM_SCALE` (each its share by the other's weight), and the one hit is pushed on by rule 1 with the rammer's weight and speed; the rammer keeps 0.4 of its speed. A shoved foe into a crowd is a bowling ball; the crowd's members can hit others in turn while they are faster than 80 px/s.
- **Into a still thing** (a rune, a wall, a pool): it is pushed by rule 1, and a rune or a pool that is hit by a body goes off as it would if the body had walked into it.
- **Whose harm it is**: the caster of the spell that shoved it, as a Plow's pin is today. Its kills count for that caster's `on kill`.
- Everything hurts everything: a teammate shoved into another teammate hurts both.

### Rule 3: still things slide

**A still thing takes speed from two places: its cards, and the pushes it is hit by.** It slides and slows to a stop by a drag (`SLIDE_DRAG`, 600 px/s²), and while it moves, it is a body by rules 1 and 2.

- **From its cards.** A still carrier's speed is 0 today. With weights, Faster gives it a launch: it slides out from where it is cast at `SLIDE_SPEED × (speed factor − 1)` (first guess 240 px/s for one Faster) and comes to rest. Slow does nothing to a still thing's motion (it lengthens its life, as today). So Faster on a wall, a rune or a pool stops being the silent dead card it is now.
- **From pushes.** A rune, a pool or a wall that a shot or a body hits is pushed by rule 1 (by its weight: an atom barely moves a wall, a heavy bolt shoves a rune).
- **A wall that moves carries bodies** before it, as a Plow does (`core/spells/plow.gd`), and pins them at a wall. A Faster wall is a bulldozer.
- **What a still thing does while moving** is what it does standing: a sliding rune still goes off when a foe meets it, a sliding pool strikes where it now is, a sliding field catches shots along its way.
- **The motion is the speed curve** shots already have (`speed_start`, `speed_end`, `speed_ease`), from its launch speed to 0, so the native kernel already runs it: a still thing that slides is set flying, as the black hole is (`set_flying`).

## The builds it opens

| # | The build, as played | Rule |
| --- | --- | --- |
| 1 | **The bowling ball.** `heavy · faster · bolt` into the front of a crowd: the first foe is shot into the others, and they into the rest. | 1, 2 |
| 2 | **The bulldozer.** `faster · wall`: a wall that slides out and pushes every foe before it into the room's far wall. | 3 |
| 3 | **The mine cart.** `faster · rune`: a rune that slides along the floor until a foe meets it. | 3 |
| 4 | **The puck.** A teammate's heavy bolts shoot your pool across the room into the crowd. Two players, one moving puddle. | 1, 3 |
| 5 | **Focus fire.** Four players' bolts at one boss: their pushes add up, and the boss is driven into a wall for the slam. | 1, 2 |
| 6 | **The heavy decoy.** `bigger · heavy · decoy`: a decoy the foes cannot shove aside; their own bolts bounce off it, and a foe shot into it takes the hit. | 1, 2 |
| 7 | **The billiard break.** A black hole that eats your shots, then a heavy bolt into it: it slides off into the crowd and collapses there. | 1, 3 |

None of these is a rule for a card. Each comes from Faster, Heavy and Bigger on carriers that never asked for them.

## What changes for each card

- **Every number card counts somewhere new**, and none goes dead. Faster now counts on rune, pool and wall in fact, not only in the compiler. On decoy, field, portal, spray and teleport it is still dead, and marked so.
- **Heavy** works on every carrier that makes a body or a shot (by its weight), and on a blast as today. On a carrier with neither (a portal, a field) it does nothing unless a blast is on it, as today (`ModifierBase.RULES`, "or_cards").
- **Plow** keeps its rule (it carries bodies ahead of a dash or a shot), and a sliding wall uses it.
- **Recoil** pushes its caster by the weight of what it casts: a heavy bolt kicks harder (rule 1 run backward).
- **Magnet and Pull**: pulls, not pushes; unchanged.
- **`test_card_rules.gd`** finds the new uses by itself: it plays every card on every carrier, and a card that now changes a trace is no longer listed as wasted.

## Engine work

### In Combat (GDScript)

- `_knock` adds instead of replacing, to `KNOCK_MAX`. Rule 1's push from the hit's weight and closing speed.
- `_check_slam` grows into a ram check against bodies and still things, not only walls: the bodies already in the actor table (`places`, `velocities`, `radii`) are tested against each other only while one is faster than `RAM_SPEED`, so the cost is the few bodies in flight, not every pair.
- Combat still moves nothing: the Mover takes the knock as today.

### In the projectile manager

- **A new per-shot array, `_weight`.** Read only at a hit (to work out the push) and at a ram, both in GDScript, so **the native kernel needs no change** for rule 1: the kernel's field list (`shot_kernel.cpp`) is for what its passes read. `check_fields` is told the array is GDScript's.
- **Still things that slide** use the speed curve and `set_flying`, which the kernel already runs (`pass_common`, the curve pass). No new native pass.
- **A pushed still thing** is moved by `move_shot`, as a black hole is pulled today.
- New state: `_weight` and each still thing's slide are simulation state, hashed and snapshotted by default. `test_state_walked.gd`, the determinism tests and `test_native_kernel.gd` (which compares every array, `_weight` included) cover them.

### In the compiler

- `CompiledSpell.weight`, built as `speed` is (each card's `weight_mult`). `CarrierNumbers` gains `WEIGHT` on carriers with a body or a shot.
- Still carriers that slide: their SPEED flag now means something (rule 3). The compiler change is small; the mismatch it fixes is today's.

### Determinism

All of it is plain + − × / on floats, and `sqrt` for a length: no trig, no `pow`, nothing that differs between platforms (core/sim/README.md, "Maths"). No chance is rolled.

## What it costs and risks

- **It changes every knockback.** This is the biggest risk. `PUSH_SCALE` is set so the plain case is unchanged, but a fast heavy bolt shoves far harder than today, and pushes that add up mean focus fire moves bosses. The stagger meter reads shove ÷ mass (`combat.gd`), so stronger pushes daze faster: stagger's shares are re-tuned in the same step.
- **Bowling chains** can run long in a packed room. Bounded: a ram costs the rammer 0.6 of its speed, and only bodies above 80 px/s ram.
- **Readability.** Things flying into things reads well (it is physical), but a crowd scattering needs the hit-stop and the shake to stay small for rams, or a bowling chain shakes the screen for a second.
- **Fair difficulty.** Enemies with heavy or fast spells shove players harder too. Their cards are checked: an enemy that shoves a player into another player should be telegraphed as any attack is.
- **Online.** Nothing new on the wire: it is all simulation from the inputs.

## Tests

- `tests/gameplay/combat/test_push_weight.gd`: a push is weight × closing speed ÷ the target's weight; a plain bolt pushes as hard as today; pushes add to `KNOCK_MAX`; hex and gust still change it; a blast and a swing keep their card's knockback.
- `tests/gameplay/combat/test_ram.gd`: a body above 80 px/s hits a body, a still thing and a wall; both take their shares; the harm is the shover's caster's; a chain of three; a body below 80 px/s rams nothing.
- `tests/core/test_still_slide.gd`: Faster on a rune, a pool and a wall slides it and stops it; a pushed rune moves by its weight; a sliding rune goes off when met; a sliding wall carries and pins a body.
- `test_card_rules.gd`, as above, with Faster on rune, pool and wall moved from "counts in name" to "changes a trace".
- The determinism, snapshot and native kernel tests.
- A combo for each build above, in the cards' `combos/` folders.

## The work, in order (one session a step)

1. **BN1, weight**: `CompiledSpell.weight`, the shot's `_weight`, the actors' weights (the decoy's), Heavy and Bigger moved onto it. No behaviour changes yet: every push is still today's.
2. **BN2, pushes from weight, and pushes that add up**: rule 1, `PUSH_SCALE`, `KNOCK_MAX`, stagger re-tuned. Builds 5 and, with BN3, 1.
3. **BN3, the ram**: rule 2 against bodies, still things and walls. Builds 1 and 6.
4. **BN4, still things slide**: rule 3, Faster's launch, pushed runes and pools, the wall that plows. Builds 2, 3, 4 and 7.
5. **BN5, the owner's playtest** on `/preview/`, with the builds above as premade staffs behind the hub's cheat code, and a stress run to check the ram's cost in a packed room.

BN1 changes nothing a player sees, so it can merge alone. BN4 can be built before BN3 (a sliding wall plows without rams).

## Open points for the owner

1. **Pushes add up.** Proposed: yes, to a most. The other way is today's (the last push wins), which keeps focus fire from moving bosses but keeps two hits from ever combining.
2. **The ram (rule 2).** Proposed: shoved bodies hit bodies, still things and walls. The other way is walls only (today's slam), which keeps knockback as it is and gives up the bowling builds. [new-cards.md](new-cards.md) asked this as its open point 5.
3. **Still things slide (rule 3).** Proposed: Faster launches them, and pushes move them. The other way is still things that never move, with Faster marked dead on them in the builder (today it counts in name only).
4. **Do bodies push each other when they walk?** Not proposed: actors walk through each other today, and making them solid to each other is a change to every fight's feel. Rule 2 only touches bodies shoved fast.
5. **Heavy's meaning.** Proposed: Heavy is weight × 4, and its knockback comes from the weight. The other way is to keep Heavy as it is and give weight to a new card, which leaves today's Heavy builds untouched.
