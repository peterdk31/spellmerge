class_name CarrierWall
extends Carrier
## `shots` still, solid shots in a line across the aim, `spread` pixels apart: a short-lived wall that
## stands through every hit (`&"wall"`). Homing makes it creep toward a target, as a rune.


func id() -> StringName:
	return &"wall"


## What draws its look: its shots stand still, one quad each.
func look_drawer() -> int:
	return LOOK_STILL


func traits() -> int:
	return CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.GUARD | CarrierTraits.STAYS


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS


func shield_on_touch() -> bool:
	return true


func blocks_shots() -> bool:
	return true


## Its middle rises its `ray_length` (or `SpellLimits.WALL_REACH`) ahead of its caster (`launch`).
func place_reach(spell: CompiledSpell) -> float:
	return _reach(spell)


func _reach(spell: CompiledSpell) -> float:
	return spell.ray_length if spell.ray_length > 0.0 else SpellLimits.WALL_REACH


## Wall (rules R4 F6): one solid still shot centred its `ray_length` (or `SpellLimits.WALL_REACH`)
## ahead of `origin`, a row of `shots` stones across `direction`, `spread` pixels apart (the shot's
## diameter when the carrier card has none): a wall while it lives (`set_solid`) that hurts what touches it
## and that its hits never spend. Homing makes it creep toward a target as one piece, as a rune does.
func launch(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, source: Node, lifetime: float, carried: int, prev: int) -> int:
	var reach: float = _reach(spell)
	var centre: Vector2 = kit.on_floor(spell, kit.projectiles.grid().clip_to_walls(origin, origin + direction * reach))
	var slot: int = kit.projectiles.spawn(actor, centre, Vector2.ZERO, lifetime, spell.radius, SpellRuntime.HITS, SpellRuntime.PIERCE_ALL, tag, SpellRuntime.ProjectilesScript.MOTION_STILL)
	if slot < 0:
		return 0
	# Solid first (only a still shot becomes a wall), then its cards and record as any shot's.
	kit.projectiles.set_solid(slot, direction.orthogonal(), spell.shots, spell.spread if spell.spread > 0.0 else spell.radius * 2.0)
	return kit.land_shot(slot, spell, tag, source, carried, prev)


## A wall's size is its row's length too: bigger stones stand as many times further apart (its
## `spread`), so the row grows as each stone does and they never pile on one another.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.spread *= factor
