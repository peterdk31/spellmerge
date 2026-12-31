class_name CarrierTraits
extends RefCounted
## A carrier's tags: what kind of thing it is (`Carrier.traits`, a set of these flags), in the words
## a card's needs are written in (`ModifierBase.RULES` "needs", `TriggerBase.NEEDS`): Return
## supports a PROJECTILE, a WAVE, an ARC or one that GRANTS; Skyfall does not support an ATTACHED one. A tag
## is here only because a card (or the AI's summary of a cast, `CastSense`) asks about it. What only
## the engine asks of a carrier is a method of `Carrier` (`shield_on_touch`, `holds_staff`...), and
## which number cards count on it is `CarrierNumbers` (`Carrier.numbers`). Declared once, here:
## everything names a tag as `CarrierTraits.X` (the owner's rework of 2026-11-30, docs/CARRIERS.md).

## A shot flying out on its own, along a path through the world (a bolt, a swap). Return brings it
## back, bounce and `on wall` meet walls with it, plow carries with it, and linger, sticky and
## spiral change its path.
const PROJECTILE: int = 1 << 0
## A line that is there at once (a beam). It turns at walls, waves, grows and pulls as a line.
const RAY: int = 1 << 1
## A thing in the world, apart from its caster, that other cards ride on (a bolt, a rune, a pool, a
## wall, a field, a portal): magnet, growth, zap and orbit work on it.
const OBJECT: int = 1 << 2
## It lasts a while, not over at once: timers tick and `on hurt`, `on recast`, `on near` and
## `on any cast` listen while it lives, and a hold keeps it on. Its `lifetime` counts.
const DURATION: int = 1 << 3
## A ring that goes out all round the point it is cast at, as a shot does (a pulse): return brings
## it back in and ghost takes it through walls. It has no aim: the AI reads it as an area round its caster (`CastSense`). `on near` is armed on it at once: round
## its caster, it is over before they could step away from it (`SpellLasting.NEAR_ARMED_AT_ONCE`).
const WAVE: int = 1 << 4
## It hits things itself, under its own tag (not a totem, a field or a portal): hit
## cards, infusions, `on hit` and `on kill` work on it.
const HIT: int = 1 << 5
## Homing can steer it: turn it, bend it, place it on a target or creep it toward one.
const STEERABLE: int = 1 << 6
## It can stop or turn other shots (its shot, line, sweep, ring or body touches them, or it moves
## its caster, whom its shield then guards): shield, deflect and `on block` work on it.
const GUARD: int = 1 << 7
## It moves its caster (a dash, a teleport, a leap). A hold and a penta do nothing on it. The
## wizard's own cast of it goes the way its body walks, along the aim when it stands
## (`CarrierMove.launch`, owner 2026-11-08).
const MOVEMENT: int = 1 << 8
## It moves its caster along a way over the ground, over time (a dash; not a teleport, over at
## once, nor a leap, in the air). A move's speed curve (`ModifierBase.move_start`), plow's carry
## and `on wall` at a head-on wall count on it (boss plan OB10-OB12).
const TRAVEL: int = 1 << 9
## It stays with the body that casts it, never leaving it (a swing, a slam, a spray's jet, a dash's
## pass, a teleport's landing, a leap's): it never hits that body (`CarrierKit.spared`); anything
## else spares it only until it has left it, a shot over time, a beam along its path (owner,
## 2026-11-06). A copy cast by a point (a Penta's, round its caster) has no such body, so it hits
## the wizard in its way as anything else does (owner, 2026-11-30). Skyfall does nothing on it.
const ATTACHED: int = 1 << 10
## Held, it is cast anew each time it is over (a swing sweeps back, a spray pours on, a pulse goes
## out again), so a hold card adds nothing to it.
const REPEATING: int = 1 << 11
## It grants its cards to the shots it lets go (a field, docs/milestones/field.md). A behaviour a
## field grants a shot names it in its need (`ModifierBase.RULES`); its own shot wears none of them.
const GRANTS: int = 1 << 12
## It makes a body of its own that stays and acts for its caster (a totem). Read by the
## AI's summary (`CastSense.spawns`); a spill does nothing on it.
const MINION: int = 1 << 13
## It opens a way through the world that shots and bodies take (a portal). Read by the AI's summary
## (`CastSense.opens`); orbit and spill do nothing on it.
const GATE: int = 1 << 14
## What it moves is in the air while it lasts (a leap): nothing hurts or meets its caster then, so
## `on hurt` hears nothing on it; and a body in the air casts nothing until it lands (the owner,
## 2026-12-01), so `on any cast` hears nothing on it either.
const AIRBORNE: int = 1 << 15
## It pulls foes in toward it while it lasts and bends and eats the shots that fly near it (a black
## hole, a well of the projectile manager). Read by the AI's summary (`CastSense.pulls`): an enemy
## casts it into a crowd; no card's need names it (docs/milestones/black-hole-carrier.md, BH6).
const WELL: int = 1 << 16
## It is thrown in an arc and lands (a lob): over everything while it flies, it meets nothing on the
## ground until it comes down, so bounce hops it on again where it lands and return throws it back
## to its caster.
const ARC: int = 1 << 17
## It leaves a thing of its own in the world, apart from its caster, that stays a while (a rune, a
## pool, a wall, a field, a portal, a black hole, a totem): Taunt draws the other teams to it
## (`ModifierBase.RULES`).
const STAYS: int = 1 << 18

## What it hits with flies through the world on its own, apart from its caster, and can turn to fly
## at another body (a bolt, a rocket, a swap, a saw disc, each wisp, a chakram's ring, a lob): Chain
## turns it and flies it on to the next foe it can reach (the owner, 2026-12-18: "Chain should always
## chain the current projectile"). Not a black hole (a well that stays), nor what strikes from the
## hand (a swing, a javelin's lunge, a spray's jet).
const FLIES: int = 1 << 19

## It comes down from above onto a spot, its caster's own unless a card says otherwise (a thunderbolt, a
## bell: `CarrierSky`): it meets no wall and flies nowhere, but Chain sends another down on the next foe
## (docs/milestones/thunderbolt.md; the owner, 2026-12-20).
const SKY: int = 1 << 20

## It shuts a place in where it fell (a bell): it neither moves nor grows once it stands, or it would
## run into what is in it and round it, so orbit and growth do nothing on it.
const SHUTS: int = 1 << 22

## What it moves is under the ground while it lasts (a burrow): it is out of reach there and casts nothing, and the
## button that cast it brings it up. So `on hurt`, `on any cast` and `on recast` hear nothing on it
## (`TriggerBase.NEEDS`), nor while it digs itself in, though it can be hurt then.
const UNDER: int = 1 << 21

## It strikes a blow from the hand that holds it (a sweep, a rake, a flail's whirl, a crack, a thrust, a slam, a
## chakram's throw). Nothing of a blow flies on, so a card that steers or sends a shot on does the like with the
## blow itself (`core/spells/blow.gd`): Homing turns it, Chain and Bounce send it on from who it struck.
const BLOW: int = 1 << 23

## Every tag.
const ALL: int = (1 << 24) - 1
