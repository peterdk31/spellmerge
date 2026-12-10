# Body numbers: weight and motion that every thing shares

**Status (2026-12-10): design, for the owner to read.** The owner asked how Spellmerge can make room for emergent, unexpected spells, as Noita does, and chose two directions to design: this one (modifiers change numbers every body shares, and the engine acts on them) and [world-reactions.md](world-reactions.md). Nothing here is built. Numbers are first guesses, to be tuned in play; the decisions that are the owner's are at the end. It changes how knockback is worked out for every spell, so it is the deeper and riskier of the two. An independent review against docs/DESIGN.md and the code (2026-12-10) corrected the first draft.

## Why

In Noita every spell is a body with a speed and a weight, and a modifier only changes those numbers. Nobody wrote "a heavy, fast teleport bolt"; physics plays it out. In Spellmerge a number card counts only where its carrier says it does (`CarrierNumbers`, `StaffCompiler._numbers_count`), and a behaviour does only what was written for it. The table is clear and tested, but it cannot surprise.

Three things in today's code stand in the way:

1. **Weight is only a divisor on shoves.** `Stats.mass` divides a hit's push (`Combat._mass`): a wizard is 1, a tomb cudgel 2, a boss's staffs 2.5, a boss 6. Shots, runes, walls and decoys have no weight.
2. **A push is the card's fixed number, and the last one wins.** A hit sets `_knock = direction * strength / mass` (`combat.gd`), `strength` being the carrier's `hit.knockback` (atom 10, spray 60, swing 140, black hole 160, slam and leap 240, the default 120). Faster, Bigger and Slow never change it; only Heavy does (× 4). And it **replaces** the last push, so two hits never combine.
3. **Things that stand never move.** A wall, a rune and a pool are still shots with speed 0. Faster even "counts" on them in the compiler (they carry the SPEED flag) and does nothing, because 0 × 1.5 is 0: a dead card the builder does not mark. Only the black hole moves (`set_flying`, `move_shot`).

This design gives every thing in the world **a weight**, makes **the cards that change speed and size change how hard a thing pushes**, and adds three rules for what happens when things meet. No card gets a rule of its own.

## The numbers

### Weight

| Thing | Weight |
| --- | --- |
| A wizard, an enemy, a boss | `Stats.mass`, as today |
| A decoy | 1, from its card (today it has no Stats, so 1 already) |
| A shot or a still thing | **new**: its spell's `weight`, the product of its cards' weight factors (1 with none), times its carrier's base weight |
| A portal, a beam, a swing, a slam, a pulse, a spray | no body of its own: a weight factor only, for its push |

**Base weights** (first guesses; they matter only where a thing is pushed or rams): a bolt or an atom 1, a swap 1, a rune 2, a pool 3, a black hole 6, a wall 8. A field has none: it holds shots and is not a thing to push.

### A push

**A hit pushes by its carrier's knockback, times its spell's weight factor, times its spell's speed factor**, divided by the target's weight:

`push = hit.knockback × weight_factor × speed_factor / target_weight`

- `speed_factor` is the spell's compiled speed over its carrier card's own speed: the cards' share, never the shot's live speed. A shot slows from 2.2 to 0.2 of its speed over its life (`SHOT_SPEED_START`, `SHOT_SPEED_END`), and a push read from that would shove eleven times harder at point blank than at range. Read from the cards, a Faster bolt pushes 1.5 times harder wherever it lands, and range changes nothing.
- **With no cards, every push is today's**: both factors are 1. The atom still pushes 10, the spray 60, the swing 140.
- A swing, a slam and a leap have no speed curve; their speed factor is 1, and their weight factor is the caster's cards' (a Heavy swing pushes 4 times, as today).
- **A blast** pushes by its weight factor only.

**The cards' factors** (no new card; three cards change):

| Card | Today | With weights |
| --- | --- | --- |
| Heavy | knockback × 4, a slam share, speed × 0.6 | **weight × 4** (so its push is × 4 by the formula, as today, × 0.6 for its slower speed), the slam share, speed × 0.6 |
| Bigger | radius × 1.6, damage × 1.3, speed × 0.85, wind-down × 1.15 | the same, and **weight × 1.6**: a bigger thing pushes harder and is harder to push |
| Faster | speed × 1.5, damage × 0.85 | the same; its speed now pushes harder (× 1.5) and **counts on still things** (rule 3) |
| Slow | speed × 0.3, lifetime × 3 | the same; its push is × 0.3 (a slow shot nudges) |

So Heavy's push changes only by its own speed factor: a Heavy bolt pushes 2.4 times, not 4 (open point 5). `CompiledSpell` gains `weight` beside `speed` and `radius`.

## The rules

### Rule 1: pushes add up

**A push adds to the pushes a body already has**, up to `KNOCK_MAX` (900 px/s), instead of replacing them.

- **One spell's hits on one body in one step are one push** (docs/DESIGN.md: "A step's hits of one spell on one body are one hit"; Combat's merged hits, `combat.gd`). A triple volley's three shots landing in one step push once. Hits of different spells, or of later steps, add.
- **Pulls and pins still replace**: Magnet's and a well's pull (`_take_pull`, the strongest wins) and a Plow's pin set the body's motion as today, and clear the pushes built up. A pull is a hand on a body, and it wins.
- Hex (reversed, × 0.5) and gust (stronger) still act on each push, as today.
- The stagger meter reads shove ÷ mass (`combat.gd`), so pushes that add up daze faster: stagger's shares are re-tuned in the same step.

### Rule 2: what is shoved runs into things

**A body shoved faster than `SLAM_MIN_SPEED` (60 px/s, today's) runs into the first body or still thing in its way**, as today it runs into a wall.

- **It pushes what it runs into** by their weights, as two bodies meeting: the one hit takes `speed × own / (own + other) × RAM_KEEP` (0.8) along the way, and the rammer keeps the rest of its own. **A ram never passes on more speed than the rammer had**, so a chain loses speed with every body and dies out.
- **Damage only when the shove was armed**, as a slam is today: a Heavy hit or a gusted body (`_slam`, `combat.gd`) arms it, and then both the rammer and the one hit take the slam's damage, each its share by the other's weight. A plain shove pushes and hurts nobody. So Heavy keeps its point: it is what turns a bowling ball into a wrecking ball.
- **Each pair rams once** in 0.5 s, so two bodies left overlapping do not ram each other every step; rams resolve in actor id order.
- **Into a still thing** (a rune, a pool, a wall): it is pushed by its weight (rule 3), and a rune that a body runs into goes off as if the body had walked into it.
- **Whose harm it is**: the caster of the spell that armed the shove, as a slam's is today. Everything hurts everything: a teammate shoved into another teammate pushes both, and an armed shove hurts both.

### Rule 3: still things slide

**A still thing takes motion from its cards and from the pushes it is hit by.** It slides, slows to a stop, and keeps doing what it does standing.

- **From its cards.** Faster gives a still carrier a launch: it slides out along its heading at `SLIDE_SPEED × (speed factor − 1)` (240 px/s for one Faster) and slows to rest over 0.5 s. Slow lengthens its life, as today, and adds no motion. So Faster on a wall, a rune or a pool stops being a silent dead card.
- **From pushes.** A shot or a body that hits a rune, a pool or a wall pushes it by the push formula and the thing's weight: a plain atom (10) barely stirs a wall (8), a Heavy Faster bolt shoves a rune across the room.
- **It stays a still thing.** It keeps its still motion, so a rune's arming, a pool's landing, a wall's solid row (`set_solid` works only on still shots), homing's creep and the still look all stay as they are. The slide is a **timed shot move**, the kind a payload's Recoil gives a shot today (`projectiles.move_shot`), run in the GDScript pass that already runs timed moves, with an ease out. The native kernel's passes do not change.
- **What it does while moving** is what it does standing: a sliding rune goes off when a foe meets it, a sliding pool strikes where it now is, a sliding field catches shots along its way.
- **A wall that moves sweeps bodies** before it: a body its row would overlap is pushed ahead by the wall's speed (and pinned at a room wall, taking a pin's damage if the wall's spell is Heavy). This is new code, not Plow's (Plow works only for carriers with its behaviour), and the body kernel's walk must not count a body the wall is sweeping as walled in. It starts with a spike (BN4).

## The builds it opens

| # | The build, as played | Rules |
| --- | --- | --- |
| 1 | **The bowling ball.** `heavy · faster · bolt` into the front of a crowd: the first foe is shot into the others, and they into the rest, each hurt. | 1, 2 |
| 2 | **The bulldozer.** `faster · faster · wall`: a wall that slides out and sweeps the foes before it into the room's far wall. | 3 |
| 3 | **The mine cart.** `faster · rune`: a rune that slides along the floor until a foe meets it. | 3 |
| 4 | **The puck.** A teammate's Heavy bolts shoot your pool across the room into the crowd. Two players, one moving puddle. | 3 |
| 5 | **Focus fire.** Four players' bolts at one boss: their pushes add up, and a gusted boss is driven into a wall for the slam. | 1, 2 |
| 6 | **The heavy decoy.** `bigger · heavy · decoy`: a decoy foes shoved by your bolts run into and break on. | 2 |
| 7 | **The billiard break.** A black hole that eats your shots, then a Heavy bolt into it: it slides off into the crowd and collapses there. | 3 |

None of these is a rule for a card. Each comes from Faster, Heavy and Bigger on carriers that never asked for them.

## What changes for each card

- **Faster, Slow and Bigger** now change pushes everywhere they count. Faster counts on rune, pool and wall in fact. On decoy, field, portal, spray and teleport it is still dead, and marked so.
- **Heavy** works as today wherever it works (a hit, a blast), and on still things it makes them heavier to push.
- **Plow** keeps its rule. **Magnet and Pull** are pulls, unchanged. **Recoil** is unchanged (open point 6).
- **`test_card_rules.gd`** finds the new uses by itself: it plays every card on every carrier, and Faster on rune, pool and wall now changes a trace.

## Engine work

### In Combat (GDScript)

- The push formula, from the hit's two factors (carried on its `HitProfile`, beside `knockback`).
- `_knock` adds instead of replacing, to `KNOCK_MAX`; pulls and pins clear it.
- `_check_slam` grows into a ram check against bodies and still things, tested only for bodies faster than `SLAM_MIN_SPEED` (the few in flight, not every pair), in actor id order, each pair once in 0.5 s (a small table of recent pairs: simulation state).
- Combat still moves nothing: the Mover takes the knock as today.

### In the projectile manager and the carriers

- **A new per-shot array, `_weight`**, read only in GDScript (at a hit and at a ram). It is simulation state, so `test_native_kernel.gd` (which compares every array) and the state tests see it; the kernel's field list is told it is GDScript's (`check_fields`).
- **A still thing's slide** is a timed shot move in the GDScript pass that runs them today. Whether that pass already runs for still shots, and what a moving still shot does to the rune's freeze and the pool's landing, is checked in BN4's spike before it is built. If it needs the kernel, the kernel's pass mirrors the GDScript to the bit.
- **The wall's sweep**: new code in `wall.gd` and the body kernel's walk (BN4's spike).

### In the compiler

- `CompiledSpell.weight` and each card's `weight_mult`, built as `speed` is. The hit's weight and speed factors are written onto its `HitProfile` there.
- Still carriers' SPEED flag now means something (rule 3).

### Determinism

All of it is plain + − × / on floats, and `sqrt` for a length. The slide's ease is the timed move's own (its maths already in `DMath` where it curves). No chance is rolled.

## What it costs and risks

- **It changes knockback wherever cards change speed or size.** With no cards nothing changes, but Faster and Bigger now push harder, Slow softer, and pushes that add up mean focus fire moves bosses. Stagger is re-tuned with it.
- **Bowling chains** in a packed room: bounded by the ram never passing on more than it had, each pair once in 0.5 s, and only bodies above 60 px/s.
- **Readability.** Things flying into things reads well (it is physical), but a ram's hit-stop and shake must stay small, or a chain shakes the screen for a second.
- **Fair difficulty.** Enemies with Heavy or Faster spells shove players harder, and a player can be shoved into a teammate. Each enemy's cards are checked against the new pushes, and an attack that shoves hard is telegraphed as any attack is (docs/DESIGN.md, "Fair difficulty").
- **Online.** Nothing new on the wire: it is all simulation from the inputs.

## Tests

- `tests/gameplay/combat/test_push_weight.gd`: with no cards every carrier pushes as today; Faster, Slow, Bigger and Heavy scale it; range does not change it; pushes add to `KNOCK_MAX`; one spell's hits in one step push once; a pull clears built pushes; hex and gust still act.
- `tests/gameplay/combat/test_ram.gd`: a body above 60 px/s pushes a body and a still thing; a ram never passes on more than it had; a chain of three dies out; an armed shove hurts both, a plain one hurts nobody; each pair rams once in 0.5 s; actor id order; the harm is the arming caster's.
- `tests/core/test_still_slide.gd`: Faster slides a rune, a pool and a wall and stops them; a rune still arms and goes off while sliding; a pushed rune moves by its weight; a sliding wall sweeps and pins a body, and the body's walk does not treat it as walled in.
- `test_card_rules.gd`, with Faster on rune, pool and wall moved from "counts in name" to "changes a trace".
- The determinism, snapshot and native kernel tests.
- A combo for each build above, in the cards' `combos/` folders.

## The work, in order (one session a step)

1. **BN1, weight**: `CompiledSpell.weight`, the cards' factors, the hit's factors, the shot's `_weight`. No push changes yet.
2. **BN2, pushes from the cards, and pushes that add up**: the formula, `KNOCK_MAX`, one push per spell per step, pulls clearing, stagger re-tuned. Build 5's push.
3. **BN3, the ram**: rule 2. Builds 1, 5 and 6.
4. **BN4, still things slide**: first a spike (timed moves on still shots, the rune's and the pool's states, the wall's sweep and the body kernel), then rule 3. Builds 2, 3, 4 and 7.
5. **BN5, the owner's playtest** on `/preview/`, with the builds above as premade staffs behind the hub's cheat code, and a stress run for the ram's cost in a packed room.

BN1 changes nothing a player sees, so it can merge alone. BN4 does not depend on BN3.

## Open points for the owner

1. **Pushes add up.** Proposed: yes, to a most, one push per spell per step. The other way is today's (the last push wins), which keeps focus fire from moving bosses but keeps two hits from ever combining.
2. **The ram (rule 2).** Proposed: shoved bodies run into bodies and still things, hurting only when armed. The other ways: rams hurt always (stronger, and Heavy's slam is no longer special), or walls only, as today, which gives up the bowling builds. [new-cards.md](new-cards.md) asked this as its open point 5.
3. **Still things slide (rule 3).** Proposed: Faster launches them, and pushes move them. The other way is still things that never move, with Faster marked dead on them in the builder (today it counts in name only).
4. **Bodies pushing each other as they walk.** Not proposed: actors walk through each other today, and making them solid to each other changes every fight's feel. Rule 2 only touches bodies shoved fast.
5. **Heavy's push.** Proposed: Heavy is weight × 4 and its push comes from the formula, so its own speed × 0.6 makes it 2.4 times today's push, not 4. The other way is to drop Heavy's speed cost, or to give it a weight of × 6.7 so it still pushes 4 times.
6. **Recoil from weight.** Proposed: Recoil unchanged. The other way is Recoil kicking its caster by the weight factor of what it casts (a Heavy cast kicks harder): one more card whose meaning comes from the shared numbers.
