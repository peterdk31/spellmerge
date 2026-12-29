class_name Broadside
extends RefCounted
## The Broadside card (`ModifierBase.Behaviour.BROADSIDE`; docs/CARRIERS.md, "Broadside"): the shots a
## launch would send out in a fan leave side by side in a straight row, all along the aim, so the
## gaps between them are as wide at any distance. One always flies on the aim itself; the staff's
## spread turns the whole row, never one shot off another (`SpellLaunches._launch`).
##
## The compiler works out how far apart two neighbours fly (`gap_of`, `CompiledSpell.abreast`); a
## launch asks where each of its shots leaves from (`CarrierKit.shot_origin`). Nothing here keeps
## state.


## Pixels a shot of a row leaves clear of a wall beside it.
const WALL_SLACK: float = 1.0


## Pixels between the ways of two neighbours of `spell` on `carrier`, its numbers settled (0: it
## flies in no row): the clear gap its cards ask for (their `behaviour_strength`) and the width of
## a shot, so a bigger shot never closes the gaps. `count` is how many leave side by side.
static func gap_of(spell: CompiledSpell, carrier: Carrier, count: int) -> float:
	var clear: float = spell.behaviour(ModifierBase.Behaviour.BROADSIDE)
	if clear <= 0.0 or count < 2 or not lines_up(carrier, carrier.numbers()) or Orbit.orbits_on(spell, carrier):
		return 0.0
	return clear + carrier.abreast_radius(spell) * 2.0


## True when a carrier that uses the number fields `used` (`CarrierNumbers`) sends its shots out in
## a fan, and may send them side by side instead.
static func lines_up(carrier: Carrier, used: int) -> bool:
	var fan: int = CarrierNumbers.SHOTS | CarrierNumbers.SPREAD
	return used & fan == fan and carrier.works(ModifierBase.Behaviour.BROADSIDE)


## How many things leave side by side in a launch of `spell`: its shots, or its whole swarms.
static func count_of(spell: CompiledSpell) -> int:
	@warning_ignore("integer_division")
	return maxi(spell.shots / maxi(spell.swarm_shots, 1), 1)


## Pixels `from` lies beside the way along `direction` out of `origin`, below 0 on its left: how far
## beside its launch a shot of a row left (`origin_of`).
static func side_of(from: Vector2, origin: Vector2, direction: Vector2) -> float:
	return direction.normalized().cross(from - origin)


## Where shot `n` of `count` of a launch of `spell` from `origin` along `direction` leaves from. One is
## always on the aim; an even row has one more on its right. With a
## wall beside the caster the row moves over by whole gaps, away from it, so its gaps stay as wide and
## one still flies on the aim; only where both sides are full do the outermost share a way (an enemy's stay out:
## `CarrierKit.launch_count`).
static func origin_of(kit: CarrierKit, n: int, count: int, spell: CompiledSpell, origin: Vector2, direction: Vector2) -> Vector2:
	@warning_ignore("integer_division")
	var first: int = -((count - 1) / 2)
	if _passes_walls(kit, spell):
		return _beside(origin, direction, float(first + n) * spell.abreast)
	var left: int = _room(kit, spell, origin, direction, -1.0, count - 1)
	var right: int = _room(kit, spell, origin, direction, 1.0, count - 1)
	first = maxi(mini(first, right - (count - 1)), -left)
	return _beside(origin, direction, float(mini(first + n, right)) * spell.abreast)


## How many of the `count` shots of a launch of `spell` from `origin` along `direction` have a way of their own.
static func fits(kit: CarrierKit, count: int, spell: CompiledSpell, origin: Vector2, direction: Vector2) -> int:
	if _passes_walls(kit, spell):
		return count
	return mini(count, _room(kit, spell, origin, direction, -1.0, count - 1) + 1 + _room(kit, spell, origin, direction, 1.0, count - 1))


## The ways the shots of a launch of `spell` from `origin` along `direction` fly, `reach` pixels long or up to a wall: where
## each starts and ends, one after the other (one way for a spell that flies in no row; one that several share is told once).
static func ways_of(kit: CarrierKit, spell: CompiledSpell, origin: Vector2, direction: Vector2, reach: float) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()
	var count: int = fits(kit, count_of(spell), spell, origin, direction) if spell.abreast > 0.0 else 1
	for n in count:
		var from: Vector2 = origin_of(kit, n, count, spell, origin, direction) if spell.abreast > 0.0 else origin
		var to: Vector2 = from + direction.normalized() * reach
		found.append(from)
		found.append(to if _passes_walls(kit, spell) else kit.projectiles.grid().clip_to_walls(from, to))
	return found


## How many ways, at most `most`, fit beside `origin` before a wall, on its left (`hand` -1) or right (1).
static func _room(kit: CarrierKit, spell: CompiledSpell, origin: Vector2, direction: Vector2, hand: float, most: int) -> int:
	var end: Vector2 = _beside(origin, direction, hand * (float(most) * spell.abreast + spell.radius + WALL_SLACK))
	var clear: Vector2 = kit.projectiles.grid().clip_to_walls(origin, end)
	if clear.is_equal_approx(end):
		return most
	return clampi(floori((origin.distance_to(clear) - spell.radius - WALL_SLACK) / spell.abreast), 0, most)


## The point `side` pixels beside `origin`, across `direction` (on its left below 0).
static func _beside(origin: Vector2, direction: Vector2, side: float) -> Vector2:
	var way: Vector2 = direction.normalized()
	return origin + Vector2(-way.y, way.x) * side


## True when no wall stands in the way of a row of `spell`: it passes walls (Ghost), or falls onto its
## place from above (Skyfall).
static func _passes_walls(kit: CarrierKit, spell: CompiledSpell) -> bool:
	return kit.projectiles == null or kit.ghost(spell) or is_finite(kit.floor_now())


## Where a shot of `spell` that flies `side` pixels beside a launch from `origin` along `direction`
## leaves from, short of a wall that stands between: what goes on lying there as its caster moves (a
## beam) slides along a wall it meets.
static func place(kit: CarrierKit, spell: CompiledSpell, origin: Vector2, direction: Vector2, side: float) -> Vector2:
	if side == 0.0:
		return origin
	var to: Vector2 = _beside(origin, direction, side)
	if _passes_walls(kit, spell):
		return to
	var clear: Vector2 = kit.projectiles.grid().clip_to_walls(origin, to)
	if clear.is_equal_approx(to):
		return to
	return clear.move_toward(origin, spell.radius + WALL_SLACK)


## The row's own look: the card's cue, a line of light that runs from `origin` out to each end.
static func show(kit: CarrierKit, spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2) -> void:
	var cue: StringName = spell.cue_of(ModifierBase.Behaviour.BROADSIDE)
	if cue == &"" or kit.events == null:
		return
	var count: int = count_of(spell)
	kit.set_cue_tag(tag)
	_show_side(kit, spell, actor, cue, origin, origin_of(kit, 0, count, spell, origin, direction))
	_show_side(kit, spell, actor, cue, origin, origin_of(kit, count - 1, count, spell, origin, direction))
	kit.set_cue_tag(0)


static func _show_side(kit: CarrierKit, spell: CompiledSpell, actor: int, cue: StringName, origin: Vector2, end: Vector2) -> void:
	if not end.is_equal_approx(origin):
		kit.events.cue_shown.emit(actor, cue, origin, origin.direction_to(end), origin.distance_to(end), spell.tint, spell.look)
