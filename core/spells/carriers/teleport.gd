class_name CarrierTeleport
extends CarrierMove
## Blinks its caster `ray_length` the way its body walks (along the aim standing, `CarrierMove`), stopping before walls, and strikes the bodies where
## it lands (`&"teleport"`). With homing it blinks to a target instead: one picked at random among
## those within its homing reach, any way round (`CarrierKit.pick_target`), landing at its edge, where
## its landing strike reaches it; with none in reach it does not blink (owner, 2026-11-06).


func id() -> StringName:
	return &"teleport"


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.STEERABLE | CarrierTraits.MOVEMENT | CarrierTraits.GUARD | CarrierTraits.ATTACHED


func numbers() -> int:
	return CarrierNumbers.REACH


func homes_at_once() -> bool:
	return true


## It strikes what is where it landed (rules R4c): each body within its `landing_strike`
## (`Spells._strike_round`) but the one that moved (melee, `CarrierKit.spared`), and with `deflect`
## turns the shots within MOVE_GUARD_REACH.
func on_move_end(spell: CompiledSpell, tag: int, actor: int, at: Vector2, heading: Vector2) -> void:
	if spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0:
		kit.turn_shots_round(actor, tag, at, SpellLimits.MOVE_GUARD_REACH, id())
	kit.strike_round(spell, tag, actor, at, heading, landing_strike(spell), spell.echo_hit if kit.is_echo(spell) else null, kit.spared(spell, kit.body_node(kit.caster_body(actor))))


## SpellLimits.LAND_REACH round where it lands, as many times wider as its size (`radius_scale`: a
## size card, a bigger body), as its landing's cue is drawn (its `radius`; docs/CARRIERS.md, "Size").
func landing_strike(spell: CompiledSpell) -> float:
	return SpellLimits.LAND_REACH * spell.radius_scale


## A homing teleport goes to a target in its homing reach (`CarrierMove._aim_at_target`); one
## without homing goes its way and distance.
func _aim_move(spell: CompiledSpell, _tag: int, actor: int, origin: Vector2, from: Vector2, way: Vector2, distance: float) -> Vector3:
	var aimed: Vector3 = _aim_at_target(spell, actor, from, way, distance)
	way = Vector2(aimed.x, aimed.y)
	distance = aimed.z
	# Where it leaves shows now, as it is aimed (a teleport is over at once); where it lands shows at
	# its end point (`carrier_ended`, `CasterMoves.end`).
	if kit.events != null:
		kit.events.carrier_shown.emit(actor, spell.carrier_card_id, origin, way, distance, spell.tint, spell.look)
	return aimed


func _move_body(_spell: CompiledSpell, tag: int, _actor: int, body: int, _origin: Vector2, _way: Vector2, offset: Vector2, _seconds: float, _chain: int, _prev: int) -> void:
	kit.events.caster_move_requested.emit(body, &"teleport", offset, 0.0, tag)
