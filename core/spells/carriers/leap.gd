class_name CarrierLeap
extends CarrierMove
## Jumps its caster `ray_length` the way its body walks (along the aim standing, `CarrierMove`), over
## the floor, and strikes round where it lands (`&"leap"`; the owner, 2026-11-30). The jump takes its
## distance at its `speed` (as a dash's time), and for that long what it moves is in the air: out of
## reach of everything, and touching nothing (its body's owner keeps that, `caster_move_requested`
## with the mode `leap`: gameplay/actor). It crosses holes and bodies; a wall stops it, and it lands
## there. With homing it lands on a target instead, at its edge, as a homing teleport does
## (`CarrierMove._aim_at_target`). Where it lands it strikes every body within its `radius` once,
## outward, but the one that jumped (melee, `CarrierKit.spared`); then its `blast` and `on expire` go
## off, cast by what jumped (`CasterMoves.end`). It meets no shot (not a `CarrierTraits.GUARD`: nothing
## reaches what is in the air, so a shield, a deflect and `on block` do nothing on it), and `on hurt`
## hears nothing on it (`CarrierTraits.AIRBORNE`). What it moves casts nothing until it lands (the
## owner, 2026-12-01; `SpellRuntime.body_in_air`): a press waits, and so do its own timer's payloads,
## which leave as it lands, after its strike, blast and `on expire`; `on any cast` hears nothing on it.
##
## It keeps no rows: the move is its body's (or its shot's), and its end point is `CasterMoves`'.


func id() -> StringName:
	return &"leap"


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.MOVEMENT | CarrierTraits.ATTACHED | CarrierTraits.AIRBORNE


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED


func homes_at_once() -> bool:
	return true


func holds_staff() -> bool:
	return true


func required_fields() -> Dictionary:
	return {
		"ray_length": "A leap needs a `ray_length` (how far it jumps) above 0.",
		"speed": "A leap needs a `speed` (its distance at that speed is its time in the air) above 0.",
		"radius": "A leap needs a `radius` (how far round its landing it strikes) above 0.",
	}


func hit_kind() -> StringName:
	return &"burst"


func _move_seconds(spell: CompiledSpell) -> float:
	return CasterMoves.move_seconds(spell.ray_length, spell.speed, spell.lifetime)


func _aim_move(spell: CompiledSpell, _tag: int, actor: int, _origin: Vector2, from: Vector2, way: Vector2, distance: float) -> Vector3:
	return _aim_at_target(spell, actor, from, way, distance)


## The body jumps: its owner moves it and keeps it in the air for the move's time (the mode `leap`).
## Its look is its card's cues: `shown_cue` where it leaves the floor, `end_cue` where it lands
## (`carrier_ended`, `CasterMoves.end`), as wide as it strikes. It lasts its time in the air, so its
## timers tick from the body it moves (their payloads wait for the landing, as all that body casts).
func _move_body(spell: CompiledSpell, tag: int, actor: int, body: int, origin: Vector2, way: Vector2, offset: Vector2, seconds: float, _chain: int, _prev: int) -> void:
	kit.events.caster_move_requested.emit(body, &"leap", offset, seconds, tag)
	kit.set_cue_tag(tag)
	kit.events.carrier_shown.emit(actor, spell.carrier_card_id, origin, way, spell.radius, spell.tint, spell.look)
	kit.set_cue_tag(0)
	kit.live_join(spell, tag, SpellRuntime.LC_ACTOR, body, 0, false, seconds, origin, way)


## It strikes round where it landed, as wide as its card's `radius` (`CarrierKit.strike_round`: each
## body once, outward from the landing, a wall hiding none).
func on_move_end(spell: CompiledSpell, tag: int, actor: int, at: Vector2, heading: Vector2) -> void:
	kit.strike_round(spell, tag, actor, at, heading, spell.radius, spell.echo_hit if kit.is_echo(spell) else null, kit.spared(spell, kit.body_node(kit.caster_body(actor))))


func landing_radius(spell: CompiledSpell) -> float:
	return spell.radius


func landing_strike(spell: CompiledSpell) -> float:
	return spell.radius


func pass_length(spell: CompiledSpell) -> float:
	return CasterMoves.move_distance(spell.ray_length, spell.speed, spell.lifetime)
