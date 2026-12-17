class_name CarrierShard
extends Carrier
## The Shard card's carrier (`&"shard"`; the owner, 2026-12-17: "A crystal that shatters on its
## first hit into a fan of small shards flying on, so it hits what stands behind. The shards are
## lesser shots that do not shatter again").
##
## A crystal that flies out along the aim as a bolt does: one row of the projectile manager a
## crystal, so every card runs on it through the shot path, as on the atom (`Spells._apply_travel`).
## Its one part of its own is the shatter (`on_hit`): the first body it hits ends it there, and out
## of that body (its middle) SHARDS lesser shots fly on in a fan (SHARD_FAN wide) round the way it
## flew, past the body it struck (never that one), each SHARD_RADIUS of its size, hitting with
## SHARD_DAMAGE of its hit (`HitProfile.scaled`: its elements and statuses kept), for SHARD_LIFE of
## its card's life. A shard shatters no more (its spawn number is kept in `_whole_seq`), and nor
## does a crystal that lives on through its hit (a card that keeps a shot after its hit): a crystal
## shatters once.
##
## A crystal itself never pierces: its `pierce` is its shards' (a Pierce card makes every shard go
## on through that many more). With Plow it rams on through what it meets, carrying the first, as a
## plowing bolt does (`crystal_pierce`), its shards bursting out of that first hit all the same. Its
## shards take its cards that fly (homing, bounce, spiral...: `CarrierKit.fly_on`, as a chain's jump
## does), with no chain of their own: the crystal's hit jumps on (a crystal again, shattering where
## it lands), so a chain is the crystal's alone. Its blast and `on expire` go off where each of its
## shots ends, a shard's too (as a Wisp Swarm's each wisp; the owner, 2026-12-17: "Keep as it is"),
## and each shard's hit is a hit of the spell (`on hit`, chain's none, the hit cards' riders). A
## wall or a shield ends a crystal unshattered: only a body breaks it.

## Not state (core/sim/README.md): each crystal hit's lesser hit, by the hit it was made from (made
## once a hit, as a relay's), and a launch's scratch.
const DERIVED: Array[StringName] = [&"_lesser", &"_velocities", &"_fan"]

## How many shards a crystal shatters into.
const SHARDS: int = 5
## How wide its shards' fan is, degrees, round the way the crystal flew.
const SHARD_FAN: float = 50.0
## A shard's share of the crystal's hit (damage, heal, slam, pin and barrier; its push too).
const SHARD_DAMAGE: float = 0.4
## A shard's radius, a share of the crystal's (at least SHARD_MIN_RADIUS).
const SHARD_RADIUS: float = 0.5
const SHARD_MIN_RADIUS: float = 2.0
## A shard's life, a share of its card's `lifetime` (the card's numbers: about 110 px of flight).
const SHARD_LIFE: float = 0.4
## A shard's speed, a share of the crystal's: they burst out a little faster than it flew.
const SHARD_SPEED: float = 1.1
## The most lesser hits kept (one a crystal's hit: a staff's own and its echo's, relays'); past it the
## cache starts again.
const LESSER_KEEP: int = 64

## By slot, the spawn number + 1 of the shot there that shatters no more (a shard, or a crystal that
## shattered and lives on); 0 for none. A slot reused for a new shot has a new number, so a stale
## mark is never read as its own.
var _whole_seq: PackedInt64Array = PackedInt64Array()
## HitProfile -> its shards' lesser HitProfile (SHARD_DAMAGE of it).
var _lesser: Dictionary[HitProfile, HitProfile] = {}
## Scratch: a launch's velocities, a shatter's (`spawn_rows`, `_shatter`), and its slots.
var _velocities: PackedVector2Array = PackedVector2Array()
var _fan: PackedInt32Array = PackedInt32Array()


func id() -> StringName:
	return &"shard"


func traits() -> int:
	return CarrierTraits.PROJECTILE | CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.GUARD


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE


func shield_on_touch() -> bool:
	return true


func required_fields() -> Dictionary:
	return {
		"speed": "A shard carrier needs a `speed` above 0.",
	}


func rows_only() -> bool:
	return true


func reach_of(spell: CompiledSpell) -> float:
	return spell.speed * spell.lifetime if spell.spread < 360.0 else 0.0


## A launch's crystals in one `ProjectileManager.spawn_batch`, as the atom's (`CarrierAtom.spawn_rows`),
## but none pierces (`crystal_pierce`): its pierce is its shards'. Each hits alone
## (`ProjectileManager.set_hits_alone`): the manager merges a spell's shots that hit one body in one
## pass into one hit naming the first, so two crystals breaking on one foe would shatter once.
func spawn_rows(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, count: int, lifetime: float, slots: PackedInt32Array) -> void:
	_velocities.resize(count)
	var base: float = DMath.angle(direction)
	for n in count:
		var angle: float = base + kit.fan_angle(n, count, spell) + kit.staff_spread(tag, spell)
		_velocities[n] = DMath.from_angle(angle) * spell.speed
	if kit.projectiles.spawn_batch(actor, origin, _velocities, lifetime, spell.radius, SpellRuntime.HITS, crystal_pierce(spell), tag, slots) < 0:
		for n in count:
			slots[n] = -1
		return
	for n in count:
		kit.projectiles.set_hits_alone(slots[n])


## One crystal (a launch one at a time, `shoot`): as `spawn_rows`. (A chain's jump is spawned by the
## runtime, with the spell's pierce: it breaks on its first hit all the same.)
func spawn_row(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, lifetime: float) -> int:
	var slot: int = kit.projectiles.spawn(actor, origin, heading * spell.speed, lifetime, spell.radius, SpellRuntime.HITS, crystal_pierce(spell), tag)
	kit.projectiles.set_hits_alone(slot)
	return slot


## A crystal's own pierce: none, it breaks on its first hit (its `pierce` is its shards'); with Plow
## a battering ram's (`SpellLimits.PLOW_MOST`), so it rams on carrying the foe it broke on.
static func crystal_pierce(spell: CompiledSpell) -> int:
	return SpellLimits.PLOW_MOST if spell.behaviour(ModifierBase.Behaviour.PLOW) > 0.0 else 0


## The first body a crystal hits shatters it (`_shatter`); a shard, or a crystal already shattered,
## does nothing more than its hit. One that could not shatter (no room for its shards: the shot cap)
## is not marked, so a crystal that lives on (Plow) shatters at its next hit.
func on_hit(spell: CompiledSpell, tag: int, actor: int, target: Node, position: Vector2, slot: int) -> void:
	if slot < 0 or kit.projectiles == null:
		return
	var seq: int = kit.projectiles.get_seq_of(slot)
	if is_whole(slot, seq):
		return
	if _shatter(spell, tag, actor, target, position, slot):
		_keep_whole(slot, seq)


## True when the shot in `slot` (spawn number `seq`) shatters no more: a shard, or a crystal that has.
func is_whole(slot: int, seq: int) -> bool:
	return slot < _whole_seq.size() and _whole_seq[slot] == seq + 1


func _keep_whole(slot: int, seq: int) -> void:
	if slot >= _whole_seq.size():
		_whole_seq.resize(maxi(slot + 1, kit.projectiles.get_cap()))
	_whole_seq[slot] = seq + 1


## SHARDS lesser shots out of `target` (its middle; `position`, the hit's point, for one that is no
## registered target), in a fan round the way the crystal in `slot` flew, sparing `target`; each
## hits with SHARD_DAMAGE of the crystal's own hit (an echo's or a relay's, if so). True when they
## were made.
func _shatter(spell: CompiledSpell, tag: int, actor: int, target: Node, position: Vector2, slot: int) -> bool:
	var projectiles: CarrierKit.ProjectilesScript = kit.projectiles
	var hit: HitProfile = kit.shot_hit(tag, slot)
	if hit == null or not position.is_finite():
		return false
	var velocity: Vector2 = projectiles.get_velocity_of(slot)
	var speed: float = maxf(velocity.length(), spell.speed) * SHARD_SPEED
	var base: float = DMath.angle(velocity) if not velocity.is_zero_approx() else 0.0
	var life: float = spell.lifetime * SHARD_LIFE
	# No room for all its shards is `spawn_batch`'s refusal below: it makes none then.
	if not (speed > 0.0) or not (life > 0.0):
		return false
	_velocities.resize(SHARDS)
	_fan.resize(SHARDS)
	var fan: float = deg_to_rad(SHARD_FAN)
	for n in SHARDS:
		var angle: float = base - fan * 0.5 + fan * float(n) / float(SHARDS - 1)
		_velocities[n] = DMath.from_angle(angle) * speed
	var radius: float = maxf(spell.radius * SHARD_RADIUS, SHARD_MIN_RADIUS)
	# Out of the middle of what it broke on, so each shard starts on that body and spares it until it
	# has left it (`exclude`): from the hit's point, a shard smaller than the crystal would not be on it
	# and would hit it at once.
	var from: Vector2 = projectiles.target_centre(target)
	if not from.is_finite():
		from = position
	if projectiles.spawn_batch(actor, from, _velocities, life, radius, SpellRuntime.HITS, spell.pierce, tag, _fan) < 0:
		return false
	for n in SHARDS:
		if _fan[n] >= 0:
			_keep_whole(_fan[n], projectiles.get_seq_of(_fan[n]))
	kit.fly_on(_fan, SHARDS, spell, tag, target, _lesser_of(hit))
	return true


## The shards' hit for a crystal's `hit`: SHARD_DAMAGE of it, made the first time that hit shatters
## a crystal and kept (a relay's or an echo's own hit is new each time it changes).
func _lesser_of(hit: HitProfile) -> HitProfile:
	var made: HitProfile = _lesser.get(hit)
	if made == null:
		if _lesser.size() >= LESSER_KEEP:
			_lesser.clear()
		made = hit.scaled(SHARD_DAMAGE, SHARD_DAMAGE)
		_lesser[hit] = made
	return made


func clear() -> void:
	_whole_seq.resize(0)
