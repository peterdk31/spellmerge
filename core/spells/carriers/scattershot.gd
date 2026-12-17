class_name CarrierScattershot
extends CarrierAtom
## The Scattershot card's carrier (`&"scattershot"`; the owner, 2026-12-17: "A point-blank blast of
## 7 pellets in a cone that fall off fast with range: huge up close, nothing far away"). A blast of
## its card's `shots` pellets fanned across its `spread`, each a plain flying shot (an atom's row,
## so every card works on a pellet as on a bolt), ending after a short flight (its `lifetime`).
##
## A pellet's hit falls off with the way it has flown: at its life's share `t` gone it hits with
## `share(t)` of its spell's hit (damage, knockback, heal, slam all scaled; its elements and
## statuses kept), full as it leaves the staff and falling toward FLOOR of it at the end of its
## flight. The hits are made once, when the spell is compiled, in BANDS steps (`range_shares`, each at
## its step's start, and their blasts), and `Spells.hit_profile` hands a pellet the one for the
## share of its life it had flown when it hit (time, so its distance at its own speed): nothing is
## made as it hits. A chain jump from a pellet hits as that pellet did. A reach card stretches its
## flight, so its falloff too. A pellet that hits with a profile of its own (an echo's, a relay's,
## an infusion's) falls off as its own hit does (the owner, 2026-12-17), by that profile's steps,
## made at its first hit (`CompiledSpell.range_hit`). Its look is its card's (`scattershot.gdshader`:
## small square pellets behind their streaks; its cast cue, a muzzle flash).
##
## Its pellets come as whole blasts (`CarrierNumbers.SWARMS`): a card that adds shots (+2, +3) adds
## that many blasts (the owner, 2026-12-17: "+x cards make more of the thing"), all fanned across the
## one cone, so it is a denser blast. Its pellets fly at three speeds in turn (1, 1 - STAGGER / 2,
## 1 - STAGGER), so a blast reads as a cloud of pellets, not one line.

## The steps of a pellet's falloff over its flight (its hits, made at compile time).
const BANDS: int = 8
## What a pellet hits with at the end of its flight, a share of its full hit.
const FLOOR: float = 0.1
## How much slower the slowest of three neighbouring pellets flies than the fastest.
const STAGGER: float = 0.12


func id() -> StringName:
	return &"scattershot"


func numbers() -> int:
	return super.numbers() | CarrierNumbers.SWARMS


func required_fields() -> Dictionary:
	return {
		"speed": "A scattershot needs a `speed` above 0.",
		"lifetime": "A scattershot needs a `lifetime` (how long its pellets fly) above 0.",
	}


## The share of its full hit a pellet hits with at `t` (0 as it leaves, 1 at its flight's end): it
## falls fast, as the square of what is left, to FLOOR.
static func share(t: float) -> float:
	var left: float = 1.0 - clampf(t, 0.0, 1.0)
	return FLOOR + (1.0 - FLOOR) * left * left


## Its pellets' shares of their hit by how far they have flown: band k's `share` at the band's start.
func range_shares(_spell: CompiledSpell) -> PackedFloat32Array:
	var shares := PackedFloat32Array()
	for band in BANDS:
		shares.append(share(float(band) / float(BANDS)))
	return shares


## One pellet, `n` of a launch, as `spawn_rows` makes it (a launch made one at a time).
func spawn_row(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, n: int, _count: int, lifetime: float) -> int:
	return kit.projectiles.spawn(actor, origin, heading * (spell.speed * _slow(n)), lifetime, spell.radius, SpellRuntime.HITS, spell.pierce, tag)


## The share of its speed pellet `n` of a launch flies at.
static func _slow(n: int) -> float:
	return 1.0 - STAGGER * 0.5 * float(n % 3)


## A launch's pellets in one `ProjectileManager.spawn_batch`, as an atom's, fanned across its cone,
## at their three speeds in turn (`_slow`).
func spawn_rows(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, count: int, lifetime: float, slots: PackedInt32Array) -> void:
	_velocities.resize(count)
	var base: float = DMath.angle(direction)
	for n in count:
		var angle: float = base + kit.fan_angle(n, count, spell) + kit.staff_spread(tag, spell)
		_velocities[n] = DMath.from_angle(angle) * (spell.speed * _slow(n))
	if kit.projectiles.spawn_batch(actor, origin, _velocities, lifetime, spell.radius, SpellRuntime.HITS, spell.pierce, tag, slots) < 0:
		for n in count:
			slots[n] = -1
