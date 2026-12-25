class_name CarrierBurrow
extends CarrierMove
## Takes its caster under the ground, steered by its walk, and strikes round where it comes up (`&"burrow"`; the owner,
## 2026-12-24). The move is its body's own (`caster_move_requested` with the mode `burrow`: gameplay/actor, `Tunnel`,
## `FadeAway`): it digs in where it stands and can still be hit, is then out of reach of everything and touches
## nothing, and comes up when its button is let go or its time is up. Walls, pits, the void and props stop it as they
## stop a walk. Where it comes up it strikes every body within its `radius` once, outward, but its own; then its
## `blast` and `on expire` go off, cast by what came up (`CasterMoves.end`).
##
## - **Its time** is its card's `lifetime`, digging in included, and never over `SpellLimits.BURROW_MOST`. Speed and
##   reach cards take it farther in that time, not longer.
## - **Its staff rests** `SpellLimits.BURROW_REST` once it is up, at least, whatever its cards take off its wait.
## - **It has no way of its own**, so homing does nothing on it, and it meets no shot (not a `CarrierTraits.GUARD`).
## - **Under there its caster casts nothing** (`CarrierTraits.UNDER`): what its timer fires waits until it is up.
## - **A shot that casts it** flies on that far instead, as with a leap.
##
## It keeps no rows: the way is its body's (or its shot's).


func id() -> StringName:
	return &"burrow"


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.MOVEMENT | CarrierTraits.ATTACHED | CarrierTraits.UNDER


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED


func required_fields() -> Dictionary:
	return {
		"speed": "A burrow needs a `speed` (how fast it is steered under the ground) above 0.",
		"lifetime": "A burrow needs a `lifetime` (the seconds until it comes up) above 0.",
		"radius": "A burrow needs a `radius` (how far round where it comes up it strikes) above 0.",
	}


func hit_kind() -> StringName:
	return &"burst"


## A reach card takes it farther in the same time (`speed_of`).
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	spell.reach_scale *= mult


## How fast it is steered (px/s), its reach cards counted.
static func speed_of(spell: CompiledSpell) -> float:
	return spell.speed * spell.reach_scale


## The seconds from the cast until it comes up by itself.
static func seconds_of(spell: CompiledSpell) -> float:
	return minf(spell.lifetime, SpellLimits.BURROW_MOST)


func _move_seconds(spell: CompiledSpell) -> float:
	return seconds_of(spell)


func _aim_move(spell: CompiledSpell, _tag: int, _actor: int, _origin: Vector2, _from: Vector2, way: Vector2, _distance: float) -> Vector3:
	return Vector3(way.x, way.y, pass_length(spell))


## Its body is asked last: one that cannot go under answers at once, where it stands.
func _move_body(spell: CompiledSpell, tag: int, actor: int, body: int, origin: Vector2, way: Vector2, offset: Vector2, seconds: float, _chain: int, _prev: int) -> void:
	kit.set_cue_tag(tag)
	kit.events.carrier_shown.emit(actor, spell.carrier_card_id, origin, way, spell.radius, spell.tint, spell.look)
	kit.set_cue_tag(0)
	kit.live_join(spell, tag, SpellRuntime.LC_ACTOR, body, 0, false, seconds, origin, way)
	kit.events.caster_move_requested.emit(body, &"burrow", offset, seconds, tag)


func on_move_end(spell: CompiledSpell, tag: int, actor: int, at: Vector2, heading: Vector2) -> void:
	kit.live_leave(tag, false)
	kit.rest_staff(actor, SpellTag.staff_of(tag), SpellLimits.BURROW_REST)
	kit.strike_round(spell, tag, actor, at, heading, spell.radius, spell.echo_hit if kit.is_echo(spell) else null, kit.spared(spell, kit.body_node(kit.caster_body(actor))))


func landing_strike(spell: CompiledSpell) -> float:
	return spell.radius


## Its caster steers it to its target (`CastSense.steers`).
func steered_reach(spell: CompiledSpell) -> float:
	return speed_of(spell) * maxf(seconds_of(spell) - SpellLimits.BURROW_DIG, 0.0)


## How far it can go at most.
func pass_length(spell: CompiledSpell) -> float:
	return speed_of(spell) * seconds_of(spell)
