class_name CarrierBell
extends Carrier
## The Bell card's carrier (`&"bell"`; the owner, 2026-12-24: "Drops a bell over a spot, and for 3
## seconds nobody and no shot gets in or out. Trap the worst enemy or protect yourself.", "When hitting
## the bell, shockwaves comes out of it damaging nearby foes"; docs/CARRIERS.md, "Bell").
##
## It falls onto a spot `ray_length` ahead (short of a wall; with Homing on the nearest foe) for
## `SpellLimits.BELL_FALL` seconds, its shadow on the floor for everyone to see, and stands there for
## its `lifetime`: a closed round wall `radius` wide, which bodies, shots, rays and sight meet as a
## wall (`ProjectileManager.set_round_solid`); a bell it falls on lifts off for it. It hurts nobody by landing: a body under its rim is
## put in or out, whichever is nearer. A boss (`Actors.FLAG_BOSS`), or a body too big for it, lifts it
## off: it rings once and is gone.
##
## Cast by its caster's own hand with nobody aiming (`SpellRuntime.is_unaimed`; the owner, 2026-12-24:
## "With no aim, it lands on you as a quick shield"), the first of its bells falls onto the caster and
## goes along with them until it lands. A trigger's, another carrier's, a bot's and a foe's never do.
##
## Struck by anyone's shot, ray, swing or blast, from outside or inside, it rings: a ring of sound
## runs out from it (`BELL_RING` times its radius) and hits each foe of the bell's caster it reaches
## once, with the spell's hit, where no wall is between (one that heals or gives a barrier reaches
## the caster's own side too). A strike from outside hits those shut inside
## too; one from inside goes outward only, so fighting its way out never hurts who is shut in. It
## rings at most once every `BELL_GAP` seconds, and breaks once its strength is spent
## (`BELL_STRENGTH`), sooner from inside (`BELL_INSIDE_COST`). A ring strikes no bell: no bell ever
## sets another off.
##
## It is a still shot of the projectile manager that hits nothing itself, so its life, Hold, its
## triggers and its end (`blast`, `on expire`) are the shots' own. Its rows: what is this carrier's
## of each bell, kept until its look has lifted off (`BELL_LIFT`).

## Not state: scratch, filled before every use (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_near", &"_near_centres", &"_near_radii", &"_hit_nodes", &"_hit_points", &"_hit_heads"]
## The cards whose bells something other than the caster casts.
const ELSEWHERE: Array[int] = [ModifierBase.Behaviour.SKYFALL, ModifierBase.Behaviour.PENTA, ModifierBase.Behaviour.TOTEM]
## No ring running (`_bl_wave`), never struck (`_bl_struck`), still standing or falling (`_bl_over`).
const NONE: float = -1.0

## Each bell's shot (its slot, -1 once it ended, and its birth), its spell and tag, whose it is and
## who cast it, what it hits with when not its spell's own (an echo's), where it is and its radius.
var _bl_slot: PackedInt32Array = PackedInt32Array()
var _bl_seq: PackedInt64Array = PackedInt64Array()
var _bl_spell: Array[CompiledSpell] = []
var _bl_tag: PackedInt64Array = PackedInt64Array()
var _bl_actor: PackedInt32Array = PackedInt32Array()
## Its caster's team as it was cast: whom its ring spares, though its caster is gone.
var _bl_team: PackedInt32Array = PackedInt32Array()
var _bl_caster: PackedInt32Array = PackedInt32Array()
var _bl_caster_seq: PackedInt64Array = PackedInt64Array()
var _bl_hit: Array[HitProfile] = []
var _bl_at: PackedVector2Array = PackedVector2Array()
var _bl_radius: PackedFloat32Array = PackedFloat32Array()
## Its seconds in the air, whether it has landed and for how long, and the seconds since it stopped
## standing (NONE before).
var _bl_fell: PackedFloat32Array = PackedFloat32Array()
var _bl_landed: PackedByteArray = PackedByteArray()
var _bl_age: PackedFloat32Array = PackedFloat32Array()
var _bl_over: PackedFloat32Array = PackedFloat32Array()
## What it can still take, the seconds until it may ring again, the seconds since it last rang and the
## way that strike pushed it.
var _bl_strength: PackedInt32Array = PackedInt32Array()
## Its strength before the last strike (its cracks open from there).
var _bl_strength_was: PackedInt32Array = PackedInt32Array()
var _bl_gap: PackedFloat32Array = PackedFloat32Array()
var _bl_struck: PackedFloat32Array = PackedFloat32Array()
var _bl_way: PackedVector2Array = PackedVector2Array()
## Its ring's age (NONE: none runs), whether it hits those shut inside, and the bodies it hit.
var _bl_wave: PackedFloat32Array = PackedFloat32Array()
var _bl_wave_in: PackedByteArray = PackedByteArray()
var _bl_wave_hit: Array[Array] = []

## 1 while it falls onto its caster and goes where they go (`_on_caster`).
var _bl_follows: PackedByteArray = PackedByteArray()

var _near: Array[Node2D] = []
var _near_centres: PackedVector2Array = PackedVector2Array()
var _near_radii: PackedFloat32Array = PackedFloat32Array()
var _hit_nodes: Array[Node] = []
var _hit_points: PackedVector2Array = PackedVector2Array()
var _hit_heads: PackedVector2Array = PackedVector2Array()


func id() -> StringName:
	return &"bell"


## What draws its look: Feel, from one typed read of the bells a frame (`read_view`).
func look_drawer() -> int:
	return LOOK_NONE


## The bells of the runtime `spells` (its bound `bell` carrier, `Spells.carrier`), for what reads its
## own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierBell:
	return spells.carrier(&"bell") as CarrierBell


## It stays where it fell and as wide (SHUTS: no orbit, no growth), and it stops every shot as it is,
## so a shield or a deflect adds nothing (no GUARD).
func traits() -> int:
	return CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.STAYS | CarrierTraits.SHUTS


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


func blocks_shots() -> bool:
	return true


## Homing drops it on a foe as it is cast; it never creeps.
func homes_at_once() -> bool:
	return true


## After the shots (the projectile manager's step lays it and notes what struck it).
func step_order() -> int:
	return 6


## Its hits feel like an explosion (`HitProfile.kind`): a wave, outward.
func hit_kind() -> StringName:
	return &"burst"


func required_fields() -> Dictionary:
	return {"radius": "A bell needs a `radius` above 0 (how wide its rim is)."}


func place_reach(spell: CompiledSpell) -> float:
	return spell.ray_length if spell.ray_length > 0.0 else SpellLimits.BELL_REACH


func reach_of(spell: CompiledSpell) -> float:
	return place_reach(spell) + spell.radius


## An enemy's telegraph: a ring as wide as the bell where it will fall, for its wind-up. One that homes
## picks its spot as it is cast, and a Nova's fall all round: its fall's shadow is the warning.
func landing_radius(spell: CompiledSpell) -> float:
	return 0.0 if spell.homing_range > 0.0 or spell.nova_ways() > 1 else spell.radius


## Not one that homes, goes all round (Nova), or that something else casts (a hole of Skyfall's, a ring
## of Penta's, a totem).
func drops_on_caster(spell: CompiledSpell) -> bool:
	if spell.homing_range > 0.0 or spell.nova_ways() > 1:
		return false
	for kind in ELSEWHERE:
		if spell.behaviour(kind) > 0.0:
			return false
	return true


func pass_length(spell: CompiledSpell) -> float:
	return place_reach(spell)


# --- Casting -----------------------------------------------------------------------------------

func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	var slot: int = spawn_row(spell, tag, actor, origin, direction, heading, n, count, lifetime)
	if slot < 0:
		return 0
	var seq: int = kit.projectiles.get_seq_of(slot)
	var made: int = kit.land_shot(slot, spell, tag, source, chain, prev)
	if made <= 0 or not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != seq:
		return made
	# It stays where it fell: homing chose its spot, and it creeps nowhere.
	kit.projectiles.set_homing(slot, 0.0, 0.0)
	kit.projectiles.set_trail(slot, false)
	_bl_slot.append(slot)
	_bl_seq.append(seq)
	_bl_spell.append(spell)
	_bl_tag.append(tag)
	_bl_actor.append(actor)
	_bl_team.append(kit.team(actor))
	_bl_caster.append(kit.caster())
	_bl_caster_seq.append(kit.caster_seq())
	_bl_hit.append(spell.echo_hit if kit.is_echo(spell) else null)
	_bl_at.append(kit.projectiles.get_position_of(slot))
	_bl_radius.append(spell.radius)
	_bl_fell.append(0.0)
	_bl_landed.append(0)
	_bl_age.append(0.0)
	_bl_over.append(NONE)
	_bl_strength.append(SpellLimits.BELL_STRENGTH)
	_bl_strength_was.append(SpellLimits.BELL_STRENGTH)
	_bl_gap.append(0.0)
	_bl_struck.append(NONE)
	_bl_way.append(Vector2.ZERO)
	_bl_wave.append(NONE)
	_bl_wave_in.append(0)
	_bl_wave_hit.append([])
	_bl_follows.append(1 if _on_caster(spell, actor, n) else 0)
	return made


## The bell's shot over its spot, in the air until it lands: it hits nothing, and is its wall from its
## first step on the ground.
func spawn_row(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, n: int, _count: int, lifetime: float) -> int:
	var spot: Vector2 = kit.feet_of(actor) if _on_caster(spell, actor, n) else _spot(spell, actor, origin, heading)
	var slot: int = kit.projectiles.spawn(actor, spot, Vector2.ZERO, lifetime, spell.radius, 0, SpellRuntime.PIERCE_ALL, tag, SpellRuntime.ProjectilesScript.MOTION_STILL)
	if slot >= 0:
		kit.projectiles.freeze_shot(slot, SpellLimits.BELL_FALL)
		kit.projectiles.set_round_solid(slot, SpellLimits.BELL_RIM)
	return slot


## Whether bell `n` of a cast falls onto its caster (the class doc): the first of an unaimed one.
func _on_caster(spell: CompiledSpell, actor: int, n: int) -> bool:
	return n == 0 and kit.is_unaimed(spell, actor) and drops_on_caster(spell) and kit.feet_of(actor).is_finite()


## Bell `i`, falling onto its caster, goes where they stand now; it falls where it was once they are
## out of play, or something walls them off from it.
func _follow(i: int, slot: int) -> void:
	var table: SpellRuntime.ActorsScript = kit.projectiles.actor_table()
	if table != null and table.out_of_play(_bl_actor[i]):
		_bl_follows[i] = 0
		return
	var feet: Vector2 = kit.feet_of(_bl_actor[i])
	if feet.is_finite() and feet != _bl_at[i]:
		kit.projectiles.move_shot(slot, feet - _bl_at[i], 0.0)
		_bl_at[i] = kit.projectiles.get_position_of(slot)


## Where a bell cast from `origin` along `heading` falls (the class doc): from above, so only the room's
## own walls (`RoomGrid.MARKS`) stop it short, never a stone or a bell standing there.
func _spot(spell: CompiledSpell, actor: int, origin: Vector2, heading: Vector2) -> Vector2:
	if spell.homing_range > 0.0 and not is_finite(kit.floor_now()):
		var foe: Node2D = kit.chain_target(actor, origin, null, 0, spell.homing_range)
		var goal: Vector2 = kit.chain_point() if foe != null else Vector2.INF
		if goal.is_finite():
			return goal
	return kit.on_floor(spell, kit.projectiles.grid().clip_walk(origin, origin + heading * place_reach(spell), RoomGrid.MARKS))


# --- Stepping ----------------------------------------------------------------------------------

func step(delta: float) -> void:
	var i: int = 0
	# One cast meanwhile (a ring's `on hit`) waits for the next step.
	var last: int = _bl_slot.size()
	while i < mini(last, _bl_slot.size()):
		if _step_bell(i, delta):
			i += 1
			continue
		_drop(i)
		last -= 1


## Runs bell `i` on; false once it is over: its look lifted off and its last ring run out.
func _step_bell(i: int, delta: float) -> bool:
	var slot: int = _bl_slot[i]
	if slot >= 0 and (not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != _bl_seq[i]):
		_bl_slot[i] = -1
		slot = -1
		_bl_over[i] = 0.0
	if _bl_struck[i] >= 0.0:
		_bl_struck[i] += delta
	if slot < 0:
		_bl_over[i] += delta
	elif _bl_landed[i] == 0:
		_bl_fell[i] += delta
		if kit.projectiles.is_laid(slot):
			_land(i, slot)
		elif _bl_follows[i] != 0:
			_follow(i, slot)
	else:
		_bl_age[i] += delta
		_bl_radius[i] = kit.projectiles.get_radius_of(slot)
		_bl_gap[i] = maxf(_bl_gap[i] - delta, 0.0)
		var struck: int = kit.projectiles.take_struck(slot)
		var lifter: Vector2 = kit.projectiles.heaved_at_of(slot)
		if lifter.is_finite():
			# One ring, whatever struck it in the same step.
			_lift(i, slot, lifter)
		elif struck != 0 and _bl_gap[i] <= 0.0:
			_ring(i, slot, struck, kit.projectiles.struck_at_of(slot))
	if _bl_wave[i] >= 0.0:
		_run_wave(i, delta)
		if i >= _bl_slot.size():
			# What its ring hit cleared every bell (`clear`).
			return true
	return _bl_wave[i] >= 0.0 or _bl_over[i] < SpellLimits.BELL_LIFT


## Bell `i` has landed: its thud, its elements on the floor, whoever is under its rim put in or out (one
## under the ground, in the air, falling or spawning in as it comes back: `Actor.stand_clear`), and a boss or a body too big for it lifts it off at once.
func _land(i: int, slot: int) -> void:
	var at: Vector2 = _bl_at[i]
	# It falls over no flower bed: it takes what the one it lands in lends, and rings with it.
	var spell: CompiledSpell = kit.beds().lent_at(_bl_spell[i], at)
	_bl_hit[i] = kit.beds().hit_as(_bl_spell[i], spell, _bl_hit[i])
	_bl_spell[i] = spell
	_bl_landed[i] = 1
	if kit.events != null:
		kit.set_cue_tag(_bl_tag[i])
		kit.events.carrier_shown.emit(_bl_actor[i], spell.carrier_card_id, at, Vector2.DOWN, _bl_radius[i], spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.touch_floor(spell, _bl_actor[i], at, _bl_radius[i], _bl_tag[i], slot)
	_take_place(i)
	var lifter: Vector2 = _settle(i)
	if lifter.is_finite():
		_lift(i, slot, lifter)


## A body bell `i` cannot hold, at `from`, lifts it off: it rings once and is gone.
func _lift(i: int, slot: int, from: Vector2) -> void:
	_ring(i, slot, SpellRuntime.ProjectilesScript.STRUCK_OUTSIDE, from)
	kit.projectiles.end_life(slot)


## A bell that stood before under bell `i` (its middle within its rim) lifts off without a ring: the
## later one takes its place, whoever's they are. Those of one cast land together and stand together.
func _take_place(i: int) -> void:
	for n in _bl_slot.size():
		if n != i and _bl_slot[n] >= 0 and _bl_landed[n] != 0 and _bl_age[n] > 0.0 and _bl_at[n].distance_to(_bl_at[i]) < _bl_radius[i]:
			kit.projectiles.end_life(_bl_slot[n])


## Puts every body under bell `i`'s rim in it or out of it, whichever is nearer. Where a body stands
## that it cannot hold (a boss's, or one too big), INF for none: nobody is moved then.
func _settle(i: int) -> Vector2:
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	var table: SpellRuntime.ActorsScript = projectiles.actor_table()
	if table == null:
		return Vector2.INF
	var at: Vector2 = _bl_at[i]
	var wide: float = ProjectileWalls.reach_of_rim(SpellLimits.BELL_RIM)
	var room: float = _bl_radius[i] - wide
	var found: int = projectiles.targets_near(at, _bl_radius[i] + wide, SpellRuntime.ProjectilesScript.ACTOR_LAYERS, SpellRuntime.ActorsScript.NONE, _near, _near_centres, _near_radii)
	for n in found:
		var body: int = table.id_of_key(projectiles.key_of(_near[n]))
		if body < 0 or table.in_air(body):
			continue
		var place: Vector2 = table.places[body]
		if place.distance_to(at) < _bl_radius[i] and (table.body_flags[body] & SpellRuntime.ActorsScript.FLAG_BOSS != 0 or table.radii[body] > room):
			return place
	# Told in the order found; a move changes no other body's place.
	for node: Node2D in _near:
		var body: int = table.id_of_key(projectiles.key_of(node)) if is_instance_valid(node) else -1
		if body < 0 or table.in_air(body):
			continue
		var place: Vector2 = table.places[body]
		var to: Vector2 = projectiles.clear_of_rim(at, _bl_radius[i], SpellLimits.BELL_RIM, place, table.radii[body])
		if to != place and kit.events != null:
			kit.events.target_move_requested.emit(_bl_actor[i], node, to)
	_settle_downed(i, table)
	return Vector2.INF


## Those lying downed under its rim are no targets, but are put clear of it too.
func _settle_downed(i: int, table: SpellRuntime.ActorsScript) -> void:
	const HELD: int = SpellRuntime.ActorsScript.FLAG_SPAWNING | SpellRuntime.ActorsScript.FLAG_FALLING | SpellRuntime.ActorsScript.FLAG_DYING
	for body in SpellRuntime.ActorsScript.ACTORS:
		if table.body_flags[body] & (SpellRuntime.ActorsScript.FLAG_DOWN | HELD) != SpellRuntime.ActorsScript.FLAG_DOWN:
			continue
		var place: Vector2 = table.places[body]
		var to: Vector2 = kit.projectiles.clear_of_rim(_bl_at[i], _bl_radius[i], SpellLimits.BELL_RIM, place, table.radii[body])
		if to != place and kit.events != null:
			kit.events.target_move_requested.emit(_bl_actor[i], table.node_of(body), to)


## Bell `i` was struck (`struck`: `Manager.STRUCK_*`) at `from`: it rings, and breaks once its strength
## is spent.
func _ring(i: int, slot: int, struck: int, from: Vector2) -> void:
	var spell: CompiledSpell = _bl_spell[i]
	var at: Vector2 = _bl_at[i]
	var inside: bool = struck & SpellRuntime.ProjectilesScript.STRUCK_INSIDE != 0
	_bl_gap[i] = SpellLimits.BELL_GAP
	_bl_struck[i] = 0.0
	var way: Vector2 = from.direction_to(at) if from.is_finite() and not from.is_equal_approx(at) else Vector2.DOWN
	_bl_way[i] = -way if inside else way
	_bl_strength_was[i] = _bl_strength[i]
	_bl_strength[i] -= SpellLimits.BELL_INSIDE_COST if inside else 1
	if _bl_wave[i] < 0.0:
		# Its spell is kept while the ring runs, past the bell's own end.
		kit.shot_started(_bl_tag[i])
	_bl_wave[i] = 0.0
	_bl_wave_in[i] = 1 if struck & SpellRuntime.ProjectilesScript.STRUCK_OUTSIDE != 0 else 0
	_bl_wave_hit[i].clear()
	if kit.events != null:
		kit.set_cue_tag(_bl_tag[i])
		kit.events.carrier_ended.emit(_bl_actor[i], spell.carrier_card_id, at, _bl_way[i], _bl_radius[i], spell.tint, spell.look)
		kit.set_cue_tag(0)
	if _bl_strength[i] <= 0:
		kit.projectiles.end_life(slot)


## How far out a ring `age` seconds old of a bell `radius` round is: from its rim, slowing.
static func wave_reach(radius: float, age: float) -> float:
	var left: float = 1.0 - clampf(age / SpellLimits.BELL_RING_TIME, 0.0, 1.0)
	return radius * lerpf(SpellLimits.BELL_RING, 1.0, left * left)


## Bell `i`'s ring runs on by `delta`: it hits each foe of the bell's caster its edge crosses that it
## has not hit, outward, no wall but the bell between; those inside as it starts, when it was struck
## from outside.
func _run_wave(i: int, delta: float) -> void:
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	var at: Vector2 = _bl_at[i]
	var radius: float = _bl_radius[i]
	var first: bool = _bl_wave[i] == 0.0
	var was: float = wave_reach(radius, _bl_wave[i])
	_bl_wave[i] += delta
	var now: float = wave_reach(radius, _bl_wave[i])
	# A ring that hurts spares the caster's own side; one that helps (Mend, Barrier) is for them too.
	var hit: HitProfile = _bl_spell[i].hit
	var spared: int = SpellRuntime.ActorsScript.NONE if hit != null and (hit.heal > 0 or hit.barrier > 0) else _bl_team[i]
	var found: int = projectiles.targets_near(at, now, projectiles.hits_of(_bl_actor[i], SpellRuntime.HITS), spared, _near, _near_centres, _near_radii)
	_hit_nodes.clear()
	_hit_points.clear()
	_hit_heads.clear()
	for n in found:
		var to: Vector2 = _near_centres[n] - at
		var far: float = to.length()
		if far < radius:
			if not first or _bl_wave_in[i] == 0:
				continue
		elif far + _near_radii[n] < was or not projectiles.clear_past_solid(_bl_slot[i], at, projectiles.sight_point_of(_near[n])):
			continue
		if _bl_wave_hit[i].has(_near[n]):
			continue
		var way: Vector2 = to / far if far > 0.0 else Vector2.DOWN
		_hit_nodes.append(_near[n])
		_hit_points.append(at + way * clampf(now, maxf(far - _near_radii[n], 0.0), far))
		_hit_heads.append(way)
	var tag: int = _bl_tag[i]
	if not _hit_nodes.is_empty():
		var caster: int = _bl_caster[i]
		if caster >= 0 and kit.live_caster_shot(caster, _bl_caster_seq[i]) < 0:
			caster = SpellRuntime.CASTER_POINT
		kit.cast_as(caster, _bl_caster_seq[i])
		kit.strike_bodies(_bl_spell[i], tag, _bl_actor[i], _hit_nodes, _hit_points, _hit_heads, _hit_nodes.size(), _bl_wave_hit[i], at, 0, 0, _bl_hit[i])
		kit.cast_done()
	# What its hits set off may have ended it (a revoked build, a clear).
	if i < _bl_wave.size() and _bl_tag[i] == tag and _bl_wave[i] >= SpellLimits.BELL_RING_TIME:
		_end_wave(i)


func _end_wave(i: int) -> void:
	if _bl_wave[i] < 0.0:
		return
	_bl_wave[i] = NONE
	_bl_wave_hit[i].clear()
	kit.shot_ended(_bl_tag[i])


# --- Ending ------------------------------------------------------------------------------------

## Takes row `i` off, the others kept in order (a bell row is rare: no swap, so a step walks on).
func _drop(i: int) -> void:
	_bl_spell.remove_at(i)
	_bl_hit.remove_at(i)
	_bl_wave_hit.remove_at(i)
	_bl_slot.remove_at(i)
	_bl_seq.remove_at(i)
	_bl_tag.remove_at(i)
	_bl_actor.remove_at(i)
	_bl_team.remove_at(i)
	_bl_caster.remove_at(i)
	_bl_caster_seq.remove_at(i)
	_bl_at.remove_at(i)
	_bl_radius.remove_at(i)
	_bl_fell.remove_at(i)
	_bl_landed.remove_at(i)
	_bl_age.remove_at(i)
	_bl_over.remove_at(i)
	_bl_strength.remove_at(i)
	_bl_strength_was.remove_at(i)
	_bl_gap.remove_at(i)
	_bl_struck.remove_at(i)
	_bl_way.remove_at(i)
	_bl_wave.remove_at(i)
	_bl_wave_in.remove_at(i)
	_bl_follows.remove_at(i)


## The rings of `tag` stop quietly (a revoked build); their bells end with the manager's shots.
func end_of(tag: int) -> void:
	for i in _bl_tag.size():
		if _bl_tag[i] == tag:
			_end_wave(i)


## The rings of `actor` stop quietly (its caster closed).
func end_actor(actor: int) -> void:
	for i in _bl_actor.size():
		if _bl_actor[i] == actor:
			_end_wave(i)


## Every bell gone at once (`Spells.clear`): their shots go with the manager's.
func clear() -> void:
	_bl_slot.clear()
	_bl_seq.clear()
	_bl_spell.clear()
	_bl_tag.clear()
	_bl_actor.clear()
	_bl_team.clear()
	_bl_caster.clear()
	_bl_caster_seq.clear()
	_bl_hit.clear()
	_bl_at.clear()
	_bl_radius.clear()
	_bl_fell.clear()
	_bl_landed.clear()
	_bl_age.clear()
	_bl_over.clear()
	_bl_strength.clear()
	_bl_strength_was.clear()
	_bl_gap.clear()
	_bl_struck.clear()
	_bl_way.clear()
	_bl_wave.clear()
	_bl_wave_in.clear()
	_bl_follows.clear()
	_bl_wave_hit.clear()


## What a viewer may know of the bells now, into `view` (Feel's look: one typed read a frame).
## Allocates nothing once `view` has held as many.
func read_view(view: BellView) -> void:
	view.bells = _bl_slot.size()
	view.hold(view.bells)
	for i in view.bells:
		var spell: CompiledSpell = _bl_spell[i]
		view.id[i] = _bl_seq[i]
		view.at[i] = _bl_at[i]
		view.radius[i] = _bl_radius[i]
		view.fallen[i] = 1.0 if _bl_landed[i] != 0 else clampf(_bl_fell[i] / SpellLimits.BELL_FALL, 0.0, 1.0)
		view.age[i] = _bl_age[i]
		view.over[i] = clampf(_bl_over[i] / SpellLimits.BELL_LIFT, 0.0, 1.0)
		view.worn[i] = _worn(_bl_strength[i])
		view.worn_was[i] = _worn(_bl_strength_was[i])
		view.struck[i] = _bl_struck[i]
		view.way[i] = _bl_way[i]
		view.wave[i] = wave_reach(_bl_radius[i], _bl_wave[i]) if _bl_wave[i] >= 0.0 else 0.0
		view.wave_share[i] = clampf(_bl_wave[i] / SpellLimits.BELL_RING_TIME, 0.0, 1.0)
		view.caster[i] = _bl_actor[i]
		view.tag[i] = _bl_tag[i]
		view.look[i] = spell.look
		view.core[i] = spell.tint
		view.grown[i] = spell.radius_scale


## How worn a bell with `strength` left is, 0 to 1.
static func _worn(strength: int) -> float:
	return 1.0 - clampf(float(strength) / float(SpellLimits.BELL_STRENGTH), 0.0, 1.0)


## Bells there are (standing, falling or lifting off) and bell `i`'s state, for the tests.
func bell_count() -> int:
	return _bl_slot.size()


func bell_stands(i: int) -> bool:
	return i >= 0 and i < _bl_slot.size() and _bl_slot[i] >= 0 and _bl_landed[i] != 0


func bell_at(i: int) -> Vector2:
	return _bl_at[i]


func bell_strength(i: int) -> int:
	return _bl_strength[i]


func bell_rings(i: int) -> bool:
	return _bl_wave[i] >= 0.0
