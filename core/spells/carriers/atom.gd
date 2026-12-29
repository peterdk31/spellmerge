class_name CarrierAtom
extends Carrier
## A shot that flies out on its own along the aim (`&"atom"`: the atom, the smallest; the bolt, a
## bigger, slower one). The plain carrier:
## every card runs on it through the shot path (`Spells._apply_travel`, the projectile manager's
## kit).


func id() -> StringName:
	return &"atom"


func traits() -> int:
	return CarrierTraits.PROJECTILE | CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.GUARD | CarrierTraits.FLIES


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE


func shield_on_touch() -> bool:
	return true


func required_fields() -> Dictionary:
	return {
		"speed": "An atom carrier needs a `speed` above 0.",
	}


## The velocities of a launch's rows (`spawn_rows`), kept between launches.
var _velocities: PackedVector2Array = PackedVector2Array()


func rows_only() -> bool:
	return true


func reach_of(spell: CompiledSpell) -> float:
	return spell.speed * spell.lifetime if spell.spread < 360.0 else 0.0


## A launch's flying rows in one `ProjectileManager.spawn_batch` (the caster read once): the same
## rows as `spawn_row` for each, along the same headings (the spread drawn per shot, in order).
func spawn_rows(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, count: int, lifetime: float, slots: PackedInt32Array) -> void:
	if spell.abreast > 0.0 or spell.opens_at > 0.0:
		# Side by side, or a ring that opens further out: each leaves from a place of its own, which a batch does not.
		super(spell, tag, actor, origin, direction, count, lifetime, slots)
		return
	_velocities.resize(count)
	var base: float = DMath.angle(direction)
	for n in count:
		var angle: float = base + kit.fan_angle(n, count, spell) + kit.staff_spread(tag, spell)
		_velocities[n] = DMath.from_angle(angle) * spell.speed
	if kit.projectiles.spawn_batch(actor, origin, _velocities, lifetime, spell.radius, SpellRuntime.HITS, spell.pierce, tag, slots) < 0:
		# Bad arguments (a caster or an origin `spawn` refuses): none made, as one by one.
		for n in count:
			slots[n] = -1
