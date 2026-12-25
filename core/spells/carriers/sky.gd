class_name CarrierSky
extends Carrier
## A carrier that comes down from above onto a spot (`CarrierTraits.SKY`: a thunderbolt, a bell): the one
## place that says where (`_spot`). It has no aim: it always comes down on its caster, and the cards
## round it decide otherwise (docs/milestones/thunderbolt.md; the owner, 2026-12-20, and of the Bell,
## 2026-12-24: "it always just casts on the caster, unless it is using homing"):
## - bare: where its caster stands (`CarrierKit.caster_place`: the wizard's body, a totem's, the
##   shot that cast it, a point), or where that body has it come down (`Spells.set_strike_place`);
## - **Homing** (`CarrierTraits.STEERABLE`, `homes_at_once`): on the nearest foe within its homing
##   reach of that spot; none in reach, the spot itself;
## - **Nova**: each of its firings one strike-width out along its own way (`NOVA_OUT`), a ring round
##   its caster (the owner's exception to "stacked");
## - **Skyfall**: on the floor under the hole (`CarrierKit.on_floor`), after the hole's delay;
## - **+2, +3, Mirror, spread**: every extra one of the same cast comes down on the same spot, at once
##   (within SAME_SPOT): they stack, and are drawn as one;
## - a Penta's points, a totem, an `on hit`: each its own caster, so its own spot.

## How far out a Nova's come down, in radii (two: one strike-width out).
const NOVA_OUT: float = 2.0
## How near two of one cast must come down to stack (pixels).
const SAME_SPOT: float = 0.5


## Only added shots count on it (they stack on its spot): it is not aimed, flies no way and has no
## reach of its own to stretch (but `numbers_with_cards`).
func numbers() -> int:
	return CarrierNumbers.SHOTS


## A reach card stretches its Homing's reach and its Chain's reach (the owner, 2026-12-20;
## docs/milestones/thunderbolt.md): wasted alone, working with one of them.
func numbers_with_cards() -> Dictionary:
	return {CarrierNumbers.REACH: [ModifierBase.Behaviour.HOMING, ModifierBase.Behaviour.CHAIN]}


## A reach card stretches what its other cards reach (`CompiledSpell.reach_scale`, read where it comes down).
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	spell.reach_scale *= mult


## Where it comes down is known at once: a homing one is placed on its target as it is cast.
func homes_at_once() -> bool:
	return true


## Its hits feel like an explosion (`HitProfile.kind`).
func hit_kind() -> StringName:
	return &"burst"


## An enemy's telegraph: a ring as wide as it is, round its feet, for its wind-up (the owner,
## 2026-12-20: "Enemies who cast it have their own wind-up, and that wind-up is the warning"). A
## homing one's spot is picked only as it is cast, and one cast round a ring (a Nova)
## is not on the feet: none.
func landing_radius(spell: CompiledSpell) -> float:
	if spell.homing_range > 0.0 or spell.nova_ways() > 1:
		return 0.0
	return spell.radius


## Where one of `spell` cast from `origin` along `direction` comes down (the class doc).
func _spot(spell: CompiledSpell, actor: int, origin: Vector2, direction: Vector2) -> Vector2:
	if is_finite(kit.floor_now()):
		# Skyfall: on the floor under the hole.
		return kit.on_floor(spell, origin)
	var centre: Vector2 = kit.strike_place(actor, origin)
	if _foe_under(spell, actor, centre) != null and kit.chain_point().is_finite():
		return kit.chain_point()
	return centre + _ring_out(spell, direction)


## The foe a homing one cast at `centre` comes down on (its middle: `CarrierKit.chain_point`), null for
## one that homes on nobody (a Nova's go round their caster).
func _foe_under(spell: CompiledSpell, actor: int, centre: Vector2) -> Node2D:
	if spell.homing_range <= 0.0 or spell.nova_ways() > 1:
		return null
	return kit.chain_target(actor, centre, null, 0, spell.homing_range * spell.reach_scale)


## How far off its caster a Nova's firing along `direction` comes down; ZERO without one.
func _ring_out(spell: CompiledSpell, direction: Vector2) -> Vector2:
	return direction.normalized() * spell.radius * NOVA_OUT if spell.nova_ways() > 1 else Vector2.ZERO
