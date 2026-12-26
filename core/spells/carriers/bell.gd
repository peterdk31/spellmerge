class_name CarrierBell
extends CarrierSky
## The Bell card's carrier (`&"bell"`; the owner, 2026-12-24: "for 3 seconds nobody and no shot gets in
## or out. Trap the worst enemy or protect yourself.", "When hitting the bell, shockwaves comes out of it
## damaging nearby foes", and "like thunderbolt, it always just casts on the caster, unless it is using
## homing"; docs/CARRIERS.md, "Bell").
##
## It falls from the sky onto its caster, or where the cards round it say (`CarrierSky`), for
## `SpellLimits.BELL_FALL` seconds, its shadow on the floor for everyone to see, going along with the body
## it falls on (`_bl_onto`: its caster, a homing one's foe) until it lands. It stands there for its
## `lifetime`: a closed round wall `radius` wide, which bodies, shots, rays and sight meet as a wall
## (`ProjectileManager.set_round_solid`); a bell it falls on lifts off for it. It hurts nobody by landing:
## a body under its rim is put in or out, whichever is nearer. A boss (`Actors.FLAG_BOSS`), or a body too
## big for it, lifts it off: it rings once and is gone.
##
## Every extra one of one cast on the same spot (+2, +3, Mirror) stacks: one bell stands, and its ring
## hits once for each. The others are shots of their own under it (`_bl_under`), so their `blast` and
## `on expire` go off as it ends. **Chain** (`CarrierTraits.SKY`): when it lands on a foe, another falls
## on the nearest foe outside it, once a jump (`_chain_on`).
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
## No ring running (`_bl_wave`), never struck (`_bl_struck`), still standing or falling (`_bl_over`).
const NONE: float = -1.0
const NOT_UNDER: int = -1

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
## The body it goes along with while it falls (its target key; 0: none) and how far off it comes down (a
## Nova's); how many bells it is (itself, and those stacked on it), and for one stacked, the bell it is
## under (that one's birth; NOT_UNDER for one of its own).
var _bl_onto: PackedInt64Array = PackedInt64Array()
var _bl_off: PackedVector2Array = PackedVector2Array()
var _bl_stack: PackedInt32Array = PackedInt32Array()
var _bl_under: PackedInt64Array = PackedInt64Array()
## Its chain's jumps left.
var _bl_chain: PackedInt32Array = PackedInt32Array()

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
	return CarrierTraits.OBJECT | CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.STAYS | CarrierTraits.SHUTS | CarrierTraits.SKY


func blocks_shots() -> bool:
	return true


## After the shots (the projectile manager's step lays it and notes what struck it).
func step_order() -> int:
	return 6


func required_fields() -> Dictionary:
	return {"radius": "A bell needs a `radius` above 0 (how wide its rim is)."}


# --- Casting -----------------------------------------------------------------------------------

func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, _heading: Vector2, _n: int, _count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	if not origin.is_finite() or not direction.is_finite():
		return 0
	var onto: int = _onto(spell, actor, origin)
	var off: Vector2 = _ring_out(spell, direction) if onto != 0 else Vector2.ZERO
	var spot: Vector2 = _over(onto, off)
	if not spot.is_finite():
		spot = _spot(spell, actor, origin, direction)
	return _drop_onto(spell, tag, actor, spot, onto, off, source, lifetime, chain, prev, spell.echo_hit if kit.is_echo(spell) else null)


## The key of the body a bell cast from `origin` falls on: a homing one's foe, else its caster; 0 for no
## body (a point, a shot, Skyfall's hole, a spot its caster has it come down on: `Spells.set_strike_place`).
func _onto(spell: CompiledSpell, actor: int, origin: Vector2) -> int:
	var table: SpellRuntime.ActorsScript = kit.projectiles.actor_table()
	if table == null or is_finite(kit.floor_now()):
		return 0
	var centre: Vector2 = kit.strike_place(actor, origin)
	var foe: Node2D = _foe_under(spell, actor, centre)
	if foe != null:
		return kit.key_of(foe)
	if centre != kit.caster_place(actor, origin):
		return 0
	return maxi(table.key_of(kit.caster_body(actor)), 0)


## Where a bell on the body keyed `onto`, `off` from it, comes down now: about its feet, short of the
## room's own walls (`RoomGrid.MARKS`; from above, so never of a stone or a bell standing there). INF
## for no such body in play.
func _over(onto: int, off: Vector2) -> Vector2:
	var table: SpellRuntime.ActorsScript = kit.projectiles.actor_table()
	var body: int = table.id_of_key(onto) if table != null and onto != 0 else -1
	if body < 0 or table.out_of_play(body) or table.body_flags[body] & SpellRuntime.ActorsScript.FLAG_BODY == 0:
		return Vector2.INF
	var feet: Vector2 = table.places[body]
	return feet if off.is_zero_approx() else kit.projectiles.grid().clip_walk(feet, feet + off, RoomGrid.MARKS)


## A bell of `spell` on its way down to `spot`, stacked under one of the same cast on its way there
## (the class doc); hitting with `hit` when not its spell's own: how many were made.
func _drop_onto(spell: CompiledSpell, tag: int, actor: int, spot: Vector2, onto: int, off: Vector2, source: Node, lifetime: float, chain: int, prev: int, hit: HitProfile) -> int:
	var on: int = _stacked(tag, spot, hit)
	var slot: int = _fall(spell, tag, actor, spot, lifetime)
	if slot < 0:
		return 0
	# One stacked is no wall of its own.
	kit.projectiles.set_round_solid(slot, SpellLimits.BELL_RIM, on < 0)
	var seq: int = kit.projectiles.get_seq_of(slot)
	var made: int = kit.land_shot(slot, spell, tag, source, chain, prev)
	if made <= 0 or not kit.projectiles.is_alive(slot) or kit.projectiles.get_seq_of(slot) != seq:
		return made
	# It creeps nowhere: homing chose whom it falls on.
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
	_bl_hit.append(hit)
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
	_bl_onto.append(onto)
	_bl_off.append(off)
	_bl_stack.append(1)
	_bl_under.append(_bl_seq[on] if on >= 0 else NOT_UNDER)
	_bl_chain.append(maxi(chain, 0))
	if on >= 0:
		_bl_stack[on] += 1
	return made


## The bell of the cast `tag`, hitting with `hit`, that set out for `spot` in this step; -1 for none.
func _stacked(tag: int, spot: Vector2, hit: HitProfile) -> int:
	for i in _bl_slot.size():
		if _bl_tag[i] == tag and _bl_hit[i] == hit and _bl_under[i] == NOT_UNDER and _bl_slot[i] >= 0 and _bl_landed[i] == 0 and _bl_fell[i] == 0.0 and _bl_at[i].distance_to(spot) <= SAME_SPOT:
			return i
	return -1


## A bell's shot over `spot`, in the air until it lands: it hits nothing.
func _fall(spell: CompiledSpell, tag: int, actor: int, spot: Vector2, lifetime: float) -> int:
	var slot: int = kit.projectiles.spawn(actor, spot, Vector2.ZERO, lifetime, spell.radius, 0, SpellRuntime.PIERCE_ALL, tag, SpellRuntime.ProjectilesScript.MOTION_STILL)
	if slot >= 0:
		kit.projectiles.freeze_shot(slot, SpellLimits.BELL_FALL)
	return slot


# --- Stepping ----------------------------------------------------------------------------------

func step(delta: float) -> void:
	var i: int = 0
	# One cast meanwhile (a ring's `on hit`) waits for the next step.
	var last: int = _bl_slot.size()
	while i < mini(last, _bl_slot.size()):
		if kit.shot_stands(_bl_slot[i]) or _step_bell(i, delta):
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
	if _bl_under[i] != NOT_UNDER:
		return slot >= 0 and _step_under(i, slot)
	if _bl_struck[i] >= 0.0:
		_bl_struck[i] += delta
	if slot < 0:
		_bl_over[i] += delta
	elif _bl_landed[i] == 0:
		_bl_fell[i] += delta
		if kit.projectiles.is_laid(slot):
			_land(i, slot)
		else:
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


## Runs bell `i`, stacked under another, on: down with that one, and ended with it. True: it is not over.
func _step_under(i: int, slot: int) -> bool:
	var on: int = _bl_seq.find(_bl_under[i])
	if on < 0 or _bl_slot[on] < 0:
		kit.projectiles.end_life(slot)
	elif _bl_landed[i] == 0:
		if _bl_landed[on] != 0:
			_touch_down(i, slot)
			_chain_on(i)
		else:
			_follow(i, slot)
	return true


## Bell `i`, falling, goes where the body it falls on is now; it falls where it was once that one is out
## of play, or something walls them off from it.
func _follow(i: int, slot: int) -> void:
	if _bl_onto[i] == 0:
		return
	var to: Vector2 = _over(_bl_onto[i], _bl_off[i])
	if not to.is_finite():
		_bl_onto[i] = 0
	elif to != _bl_at[i]:
		kit.projectiles.move_shot(slot, to - _bl_at[i], 0.0)
		_bl_at[i] = kit.projectiles.get_position_of(slot)


## Bell `i` landed with chain jumps left, on a foe of its caster's: another falls on the nearest one in
## reach that no bell of its cast stands over, with one jump fewer (a stacked one's jump stacks there too).
func _chain_on(i: int) -> void:
	if _bl_chain[i] <= 0:
		return
	var spell: CompiledSpell = _bl_spell[i]
	var actor: int = _bl_actor[i]
	var at: Vector2 = _bl_at[i]
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	var found: int = projectiles.targets_near(at, SpellLimits.CHAIN_RANGE * spell.reach_scale, projectiles.hits_of(actor), _bl_team[i], _near, _near_centres, _near_radii)
	var caught: bool = false
	var next: int = -1
	for n in found:
		var far: float = _near_centres[n].distance_to(at)
		caught = caught or far < _bl_radius[i]
		if not _stands_over(_bl_tag[i], _near_centres[n]) and (next < 0 or far < _near_centres[next].distance_to(at)):
			next = n
	if not caught or next < 0:
		return
	var onto: int = kit.key_of(_near[next])
	var spot: Vector2 = _over(onto, Vector2.ZERO)
	if not spot.is_finite():
		spot = _near_centres[next]
	_cast_by(i)
	_drop_onto(spell, _bl_tag[i], actor, spot, onto, Vector2.ZERO, null, spell.lifetime, _bl_chain[i] - 1, 0, _bl_hit[i])
	kit.cast_done()


## True when a bell of the cast `tag` stands over `point`.
func _stands_over(tag: int, point: Vector2) -> bool:
	for i in _bl_slot.size():
		if _bl_tag[i] == tag and _bl_slot[i] >= 0 and _bl_landed[i] != 0 and _bl_at[i].distance_to(point) < _bl_radius[i]:
			return true
	return false


## What follows, to `CarrierKit.cast_done`, is cast by what cast bell `i`: a point once that shot has ended.
func _cast_by(i: int) -> void:
	var caster: int = _bl_caster[i]
	if caster >= 0 and kit.live_caster_shot(caster, _bl_caster_seq[i]) < 0:
		caster = SpellRuntime.CASTER_POINT
	kit.cast_as(caster, _bl_caster_seq[i])


## Bell `i` has landed: its thud, its elements on the floor, whoever is under its rim put in or out (one
## under the ground, in the air, falling or spawning in as it comes back: `Actor.stand_clear`), and a boss or a body too big for it lifts it off at once.
func _land(i: int, slot: int) -> void:
	_touch_down(i, slot)
	var at: Vector2 = _bl_at[i]
	var spell: CompiledSpell = _bl_spell[i]
	if kit.events != null:
		kit.set_cue_tag(_bl_tag[i])
		kit.events.carrier_shown.emit(_bl_actor[i], spell.carrier_card_id, at, Vector2.DOWN, _bl_radius[i], spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.touch_floor(spell, _bl_actor[i], at, _bl_radius[i], _bl_tag[i], slot)
	_chain_on(i)
	_take_place(i)
	var lifter: Vector2 = _settle(i)
	if lifter.is_finite():
		_lift(i, slot, lifter)


## Bell `i` is on the floor: it takes what the flower bed it lands in lends (it fell over none), for its
## rings and for what its shot does at its end.
func _touch_down(i: int, slot: int) -> void:
	_bl_landed[i] = 1
	kit.lend_shot(slot, _bl_tag[i], _bl_at[i])
	var spell: CompiledSpell = kit.beds().lent_at(_bl_spell[i], _bl_at[i])
	_bl_hit[i] = kit.beds().hit_as(_bl_spell[i], spell, _bl_hit[i])
	_bl_spell[i] = spell


## A body bell `i` cannot hold, at `from`, lifts it off: it rings once and is gone.
func _lift(i: int, slot: int, from: Vector2) -> void:
	_ring(i, slot, SpellRuntime.ProjectilesScript.STRUCK_OUTSIDE, from)
	kit.projectiles.end_life(slot)


## A bell that stood before under bell `i` (its middle within its rim) lifts off without a ring: the
## later one takes its place, whoever's they are. Those that land together stand together.
func _take_place(i: int) -> void:
	for n in _bl_slot.size():
		if n != i and _bl_under[n] == NOT_UNDER and _bl_slot[n] >= 0 and _bl_landed[n] != 0 and _bl_age[n] > 0.0 and _bl_at[n].distance_to(_bl_at[i]) < _bl_radius[i]:
			kit.projectiles.end_life(_bl_slot[n])


## Puts every body under bell `i`'s rim in it or out of it, whichever is nearer. Where a body stands
## that it cannot hold (a boss's, one too big, or one that lies flat under its rim), INF for none: nobody is moved then.
func _settle(i: int) -> Vector2:
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	var table: SpellRuntime.ActorsScript = projectiles.actor_table()
	if table == null:
		return Vector2.INF
	var at: Vector2 = _bl_at[i]
	var wide: float = ProjectileWalls.reach_of_rim(SpellLimits.BELL_RIM)
	var room: float = _bl_radius[i] - wide
	var found: int = projectiles.bodies_near(at, _bl_radius[i] + wide, SpellRuntime.LOW_HITS, SpellRuntime.ActorsScript.NONE, _near, _near_centres, _near_radii)
	for n in found:
		var body: int = table.id_of_key(projectiles.key_of(_near[n]))
		if body < 0 or table.in_air(body):
			continue
		if projectiles.lies_low(_near[n]) and _near_centres[n].distance_to(at) < _bl_radius[i]:
			if kit.events != null:
				kit.events.body_pressed.emit(body)
			return _near_centres[n]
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
	var found: int = projectiles.bodies_near(at, now, projectiles.hits_of(_bl_actor[i], SpellRuntime.LOW_HITS), spared, _near, _near_centres, _near_radii)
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
		_cast_by(i)
		_bl_wave_hit[i].append_array(_hit_nodes)
		# Each bell stacked on it hits them too, unless a hit of the last one cleared every bell.
		for n in _bl_stack[i]:
			if i < _bl_tag.size() and _bl_tag[i] == tag:
				kit.strike_bodies(_bl_spell[i], tag, _bl_actor[i], _hit_nodes, _hit_points, _hit_heads, _hit_nodes.size(), [], at, 0, 0, _bl_hit[i])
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
	_bl_onto.remove_at(i)
	_bl_off.remove_at(i)
	_bl_stack.remove_at(i)
	_bl_under.remove_at(i)
	_bl_chain.remove_at(i)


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
	_bl_wave_hit.clear()
	_bl_onto.clear()
	_bl_off.clear()
	_bl_stack.clear()
	_bl_under.clear()
	_bl_chain.clear()


## What a viewer may know of the bells now, into `view` (Feel's look: one typed read a frame).
## Those stacked on one are drawn as one (`stack`).
## Allocates nothing once `view` has held as many.
func read_view(view: BellView) -> void:
	view.bells = 0
	view.hold(_bl_slot.size())
	for i in _bl_slot.size():
		if _bl_under[i] != NOT_UNDER:
			continue
		var r: int = view.bells
		view.bells = r + 1
		view.stack[r] = _bl_stack[i]
		var spell: CompiledSpell = _bl_spell[i]
		view.id[r] = _bl_seq[i]
		view.at[r] = _bl_at[i]
		view.radius[r] = _bl_radius[i]
		view.fallen[r] = 1.0 if _bl_landed[i] != 0 else clampf(_bl_fell[i] / SpellLimits.BELL_FALL, 0.0, 1.0)
		view.age[r] = _bl_age[i]
		view.over[r] = clampf(_bl_over[i] / SpellLimits.BELL_LIFT, 0.0, 1.0)
		view.worn[r] = _worn(_bl_strength[i])
		view.worn_was[r] = _worn(_bl_strength_was[i])
		view.struck[r] = _bl_struck[i]
		view.way[r] = _bl_way[i]
		view.wave[r] = wave_reach(_bl_radius[i], _bl_wave[i]) if _bl_wave[i] >= 0.0 else 0.0
		view.wave_share[r] = clampf(_bl_wave[i] / SpellLimits.BELL_RING_TIME, 0.0, 1.0)
		view.caster[r] = _bl_actor[i]
		view.tag[r] = _bl_tag[i]
		view.look[r] = spell.look
		view.core[r] = spell.tint
		view.grown[r] = spell.radius_scale


## How worn a bell with `strength` left is, 0 to 1.
static func _worn(strength: int) -> float:
	return 1.0 - clampf(float(strength) / float(SpellLimits.BELL_STRENGTH), 0.0, 1.0)


## Bells there are (standing, falling or lifting off; those stacked count as one) and bell `i`'s state, for the tests.
func bell_count() -> int:
	return _bl_under.count(NOT_UNDER)


func bell_stands(i: int) -> bool:
	return i >= 0 and i < _bl_slot.size() and _bl_slot[i] >= 0 and _bl_landed[i] != 0


## How many bells bell `i` is, those stacked on it with it.
func bell_stack(i: int) -> int:
	return _bl_stack[i]


func bell_at(i: int) -> Vector2:
	return _bl_at[i]


func bell_strength(i: int) -> int:
	return _bl_strength[i]


func bell_rings(i: int) -> bool:
	return _bl_wave[i] >= 0.0
