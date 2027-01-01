class_name CarrierHammer
extends Carrier
## Melee: the staff rises, turns into a hammer and comes down on the floor ahead, and its head's
## striking end squashes what is under it (`face_reach`), striking each body there once
## (`&"hammer"`). No ring: nothing beside it is hit or pushed (the owner, 2026-12-18: "It should hit
## what is "under" the heads end. Like a hammer hitting the ground and squashing thing under it";
## "Remove the ring"). Over at once.
##
## **In a wizard's hands it is a great one** (the card's `wizard_move`; the owner, 2027-01-01): `weapon_size` times as wide,
## it throws who it strikes on ahead (`_strike_round`), lies stuck where it struck while it strikes (`_slam_step`), lands on the nearest foe
## of a longer reach (`lands_within`) and tells a hit from a miss (`CarrierCard.lands_cue`, `misses_cue`).
##
## Its rows: the live slams, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`, `clear`). Its strikes go through the runtime as rays
## (`Spells._ray_begin`), so its cards, payloads and chains work as a shot's do; its looks read the
## `slam_*` getters (`CarrierHammer.of(spells)`).


## Half the width of a plain (size 1) hammer head's striking end, world units (`StaffLook.HAMMER_HALF_THICK`
## draws it from this, so what is hit and what is drawn are one): the head's thickness along its
## haft, halved. Its footprint is a disc this wide round the end's middle (`face_reach`), the same
## whichever way the drawn haft is turned.
const FACE_HALF: float = 5.5
## The seconds of a blow's burst nobody has the time to step out of (`_burst`).
const BURST_HEED: float = 0.5
## How far short of a wall it comes down (pixels): a point on a wall's face may count as in the wall, which hides
## everybody from it.
const WALL_GAP: float = 1.0
## How far before a body's middle a blow that throws it on ahead strikes it.
const THROWN_FROM: float = 6.0
## How near to the hand a head can be held, in pixels for each time a plain one's size: its striking end is as far across from its
## handle as it is long (`StaffLook.HAMMER_HALF_LONG`), so nearer than that its caster would be drawn back.
const HELD_AT: float = 11.4

## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_sl_source", &"_sl_struck"]
## Scratch: the foes near its way (`lands_within`).
const DERIVED: Array[StringName] = [&"_near", &"_near_at", &"_near_wide"]

## The live slams (melee I8, see `start`): SLAM_ROWS_START rows at first, more when every
## one is on. Each keeps what a swing keeps for its hits, the hand it is held by and the aim locked
## at the cast, how long it has run and its wind-up, where it struck (INF before the impact), its
## shield charges for shots under its head, and the bodies its head has struck.
var _sl_on: PackedByteArray = PackedByteArray()
var _sl_born: PackedInt64Array = PackedInt64Array()
var _sl_next_born: int = 0
var _sl_spell: Array[CompiledSpell] = []
var _sl_source: Array[Node] = []
var _sl_tag: PackedInt64Array = PackedInt64Array()
var _sl_actor: PackedInt32Array = PackedInt32Array()
var _sl_caster: PackedInt32Array = PackedInt32Array()
var _sl_caster_seq: PackedInt64Array = PackedInt64Array()
var _sl_origin: PackedVector2Array = PackedVector2Array()
var _sl_dir: PackedVector2Array = PackedVector2Array()
var _sl_impact: PackedVector2Array = PackedVector2Array()
## How far out it comes down at most, found at each step until it does (`lands_within`).
var _sl_within: PackedFloat32Array = PackedFloat32Array()
var _sl_age: PackedFloat32Array = PackedFloat32Array()
var _sl_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its strike lasts: its `lifetime`, shorter when its staff casts again before its animation
## is over (`StaffPoses.leave_rates`: its strike faster only when its animation's after keys cannot fit alone).
var _sl_life: PackedFloat32Array = PackedFloat32Array()
var _sl_chain: PackedInt32Array = PackedInt32Array()
var _sl_prev: PackedInt64Array = PackedInt64Array()
var _sl_hit: Array[HitProfile] = []
var _sl_shield: PackedInt32Array = PackedInt32Array()
var _sl_struck: Array[Array] = []

var _near: Array[Node2D] = []
var _near_at: PackedVector2Array = PackedVector2Array()
var _near_wide: PackedFloat32Array = PackedFloat32Array()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"hammer"


## What draws its look: no look of its own (cues, or a body that is not the card's).
func look_drawer() -> int:
	return LOOK_NONE



## The slams of the runtime `spells` (its bound `hammer` carrier, `Spells.carrier`), for what reads
## its own getters (the looks, `ai`, the actor's mover, the tests).
static func of(spells: SpellRuntime) -> CarrierHammer:
	return spells.carrier(&"hammer") as CarrierHammer


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.GUARD | CarrierTraits.ATTACHED


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func strikes_point() -> bool:
	return true


## Just short of a wall (`WALL_GAP`), so it strikes who stands against it.
func stops_at(grid: RoomGrid, from: Vector2, to: Vector2) -> Vector2:
	var clipped: Vector2 = grid.clip_to_walls(from, to)
	return to if clipped == to else clipped.move_toward(from, WALL_GAP)


## A great head (`CompiledSpell.weapon_size`) comes down on the nearest foe along its aim, no nearer than `nearest_of` and
## no farther than it reaches, so a longer handle never carries it past who stands close.
func lands_within(spell: CompiledSpell, actor: int, from: Vector2, to: Vector2) -> float:
	if spell.weapon_size <= 1.0:
		return INF
	var far: Vector2 = stops_at(kit.projectiles.grid(), from, to)
	var nearest: float = nearest_of(spell)
	var length: float = from.distance_to(far)
	if length <= nearest:
		return INF
	var way: Vector2 = from.direction_to(far)
	var found: int = kit.projectiles.targets_near(from + way * nearest, face_reach(spell), SpellRuntime.LOW_HITS, kit.team(actor), _near, _near_at, _near_wide, far)
	for i in found:
		var along: float = maxf((_near_at[i] - from).dot(way), nearest)
		# (Nobody behind a wall beside the aim: the head would come down on nobody.)
		if along < length and kit.projectiles.grid().line_clear(from + way * along, _near_at[i]):
			length = along
	_near.clear()
	return length if length < from.distance_to(far) else INF


## How near to the hand a great head comes down at the nearest: its near edge as near as with no card on it (`card_length`), or as near
## as its handle holds a head that big (`HELD_AT`), its caster still beside it.
static func nearest_of(spell: CompiledSpell) -> float:
	var beside: float = spell.card_length - FACE_HALF * spell.weapon_size + face_reach(spell)
	return minf(maxf(beside, HELD_AT * spell.radius_scale), spell.ray_length)


func step_order() -> int:
	return 5


func required_fields() -> Dictionary:
	return {
		"ray_length": "A slam needs a `ray_length` (how far ahead it strikes) above 0.",
	}


func hit_kind() -> StringName:
	return &"burst"


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow_slams(SpellLimits.SLAM_ROWS_START)


## A slam (`hammer` carrier, melee I8; docs/milestones/M2-staffs.md, "Phase I: melee"): it leaves
## once its cast has wound up (the staff rising, `Spells._wind_pose`; docs/milestones/
## cast-timing.md; one no staff holds, a point's or a shot's, winds up on its own after it leaves,
## played by its stand-in: `add_stand_ins`), held by its caster as a swing is (the wizard's hand, the shot that cast it, or
## a point), with the aim locked now; then it strikes the floor `ray_length`
## ahead (short of a wall), the middle of its head's striking end landing there. For its `lifetime`
## it strikes each body under that end once (`face_reach` round the impact, `Projectiles.sweep`, so a
## wall between hides a body), outward from the impact, so the hit's knockback throws it outward; the
## body that slams is spared (it never leaves it), any other is hit. Its hits carry
## payloads and chains as a beam's do, and a shield or deflect works on the shots under its head. Its
## `blast` and `on expire` happen at the impact when it is done. `carrier_shown` tells looks of
## the impact (`hammer`, `face_reach` its size), the point it strikes (`strikes_point`): its staff animation's `land` puts the
## staff's tip there, told again at the impact (`StaffPoses.land_at`) in case its hand moved.
## Returns false when it could not start (no direction). `caster` and `caster_seq` are who casts it (`Spells._caster`:
## the wizard, a point or a shot), `echoed` whether it is an echo's firing (half damage).
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _sl_on.find(0)
	if at < 0:
		at = _sl_on.size()
		_grow_slams(at * 2)
	_sl_on[at] = 1
	_sl_born[at] = _sl_next_born
	_sl_next_born += 1
	_sl_spell[at] = spell
	_sl_source[at] = source
	_sl_tag[at] = tag
	_sl_actor[at] = actor
	_sl_caster[at] = caster
	_sl_caster_seq[at] = caster_seq
	_sl_origin[at] = origin
	_sl_dir[at] = heading.normalized()
	_sl_impact[at] = Vector2.INF
	_sl_within[at] = INF
	_sl_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it strikes now. One no
	# staff holds winds up here (below).
	_sl_wind[at] = 0.0
	_sl_life[at] = maxf(spell.lifetime, 0.001)
	_sl_chain[at] = chain
	_sl_prev[at] = prev
	_sl_hit[at] = spell.echo_hit if echoed else null
	_sl_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_sl_struck[at].clear()
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_sl_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		# No staff winds it up (a point's or a shot's: a Penta copy, a payload; or a body not the
		# actor's own, a totem's): it does on its own, and its stand-in plays it (`add_stand_ins`).
		_sl_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_sl_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own body plays it: every one of its cast strikes at its animation's pace
		# (`StaffPoses.leave_rates`).
		var rates: Vector2 = poses.leave_rates(actor, spell, _sl_life[at], true)
		_sl_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _sl_wind[at], _sl_life[at], _sl_dir[at], StaffPoses.up_side(_sl_dir[at]), true, rates.y)
	kit.shot_started(tag)
	_slam_step(at, 0.0)
	return true


## Runs slam `at` on by `delta`: held by its caster through its wind-up, then its impact.
func _slam_step(at: int, delta: float) -> void:
	_sl_age[at] += delta
	var spell: CompiledSpell = _sl_spell[at]
	var tag: int = _sl_tag[at]
	var lands: bool = not _sl_impact[at].is_finite()
	if lands:
		_slam_follow(at)
		if _sl_on[at] == 0:
			return
		var end: Vector2 = _sl_origin[at] + _sl_dir[at] * spell.ray_length
		_sl_within[at] = lands_within(spell, _sl_actor[at], _sl_origin[at], end)
		if _sl_age[at] < _sl_wind[at]:
			return
		var impact: Vector2 = lands_at(_sl_origin[at], end, _sl_within[at])
		_sl_impact[at] = impact
		if SpellRuntime.body_of(_sl_caster[at], _sl_actor[at]) == _sl_actor[at]:
			poses.land_at(tag, impact - _sl_origin[at], _sl_dir[at])
		if kit.events != null:
			kit.events.carrier_shown.emit(_sl_actor[at], &"hammer", impact, _sl_dir[at], face_reach(spell), spell.tint, spell.look)
			# Its strike is where it ends for the looks: its card's impact cue, as big as its head's end (one with cues of
			# its own for a hit and a miss tells it once it has struck, below).
			if not spell.lands_itself and spell.lands_cue == &"":
				kit.events.carrier_ended.emit(_sl_actor[at], spell.carrier_card_id, impact, _sl_dir[at], face_reach(spell), spell.tint, spell.look)
	elif spell.weapon_size > 1.0 and SpellRuntime.body_of(_sl_caster[at], _sl_actor[at]) == _sl_actor[at] and kit.aim_pivot(_sl_actor[at]).is_finite():
		# Stuck in the floor: its head stays where it struck however its caster walks.
		poses.land_at(tag, _sl_impact[at] - kit.aim_pivot(_sl_actor[at]), _sl_dir[at])
	var into: float = _sl_age[at] - _sl_wind[at]
	var life: float = _sl_life[at]
	var reach: float = face_reach(spell)
	_slam_guard(at, reach)
	if _sl_on[at] == 0 or _sl_spell[at] != spell or _sl_tag[at] != tag:
		return
	_slam_cast(at, reach)
	if lands and spell.lands_cue != &"" and not spell.lands_itself and kit.events != null and _sl_on[at] != 0 and _sl_spell[at] == spell and _sl_tag[at] == tag:
		var cue: StringName = spell.misses_cue if _sl_struck[at].is_empty() else spell.lands_cue
		kit.events.cue_shown.emit(_sl_actor[at], cue, _sl_impact[at], _sl_dir[at], reach, spell.tint, spell.look)
	if into >= life and _sl_on[at] != 0 and _sl_spell[at] == spell and _sl_tag[at] == tag:
		_end_slam(at, true)


## Puts slam `at` where its caster holds it now, until it strikes (as `_swing_follow`).
func _slam_follow(at: int) -> void:
	var caster: int = _sl_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _sl_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_sl_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end_slam(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _sl_caster_seq[at]:
			_sl_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_sl_caster[at] = SpellRuntime.CASTER_POINT


## The shots of other teams under slam `at`'s head's end (`reach` round the impact): deflected outward from the
## impact (`deflect`), else stopped while its shield has charges (melee I3).
func _slam_guard(at: int, reach: float) -> void:
	var spell: CompiledSpell = _sl_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if (not deflects and _sl_shield[at] <= 0) or reach <= 0.0:
		return
	var impact: Vector2 = _sl_impact[at]
	var found: int = kit.projectiles.shots_in_wedge(_sl_actor[at], impact, _sl_dir[at], 1, -PI, PI, reach)
	_sl_shield[at] = kit.guard(found, _sl_actor[at], _sl_tag[at], deflects, _sl_shield[at], impact, Vector2.INF, id())


## Hammer `at`'s head's end, `reach` round the impact: it strikes each body under it it has not struck yet, outward
## from the impact (`Spells._strike`), and keeps what it hit with. One that `strikes_along` does the same at every
## `reach` back along its shaft to the hand.
func _slam_cast(at: int, reach: float) -> void:
	if reach <= 0.0:
		return
	var spell: CompiledSpell = _sl_spell[at]
	var tag: int = _sl_tag[at]
	var impact: Vector2 = _sl_impact[at]
	var back: Vector2 = _sl_origin[at] - impact
	var steps: int = ceili(back.length() / reach) if spell.strikes_along else 0
	for n in steps + 1:
		_strike_round(at, impact + back * (float(n) / float(maxi(steps, 1))), reach)
		if _sl_on[at] == 0 or _sl_spell[at] != spell or _sl_tag[at] != tag:
			return


## Hammer `at` strikes what is within `reach` of `middle`.
func _strike_round(at: int, middle: Vector2, reach: float) -> void:
	var spell: CompiledSpell = _sl_spell[at]
	var source: Node = kit.spared(spell, _sl_source[at] if is_instance_valid(_sl_source[at]) else null)
	var found: int = kit.projectiles.sweep(_sl_actor[at], middle, _sl_dir[at], 1, -PI, PI, reach, SpellRuntime.LOW_HITS, source)
	if found == 0:
		return
	var way: Vector2 = -_sl_dir[at] if spell.flings_over else Vector2.ZERO
	if spell.weapon_size > 1.0:
		# A great head throws whoever it struck on ahead, never back over its caster: a body is pushed away from where it
		# was struck, so that is on its near side.
		way = _sl_dir[at]
		for i in found:
			var body: Vector2 = kit.projectiles.target_centre(kit.projectiles.sweep_nodes[i])
			kit.projectiles.sweep_points[i] = body - (way * 2.0 + middle.direction_to(body)).normalized() * THROWN_FROM
	kit.strike(spell, _sl_tag[at], _sl_actor[at], found, _sl_struck[at], middle, _sl_chain[at], _sl_prev[at], _sl_hit[at], way)


## Hammer `at` is over. With `finished` (its strike is done), its `blast` and `on expire` payload happen
## at the impact, the payload along the slam's aim; one ended early ends quietly.
func _end_slam(at: int, finished: bool) -> void:
	if _sl_on[at] == 0:
		return
	_sl_on[at] = 0
	var spell: CompiledSpell = _sl_spell[at]
	var tag: int = _sl_tag[at]
	var actor: int = _sl_actor[at]
	var impact: Vector2 = _sl_impact[at]
	_sl_spell[at] = null
	_sl_source[at] = null
	_sl_hit[at] = null
	_sl_struck[at].clear()
	if finished and spell != null and impact.is_finite():
		kit.land(spell, tag, actor, impact)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, impact, _sl_dir[at], null)
	kit.shot_ended(tag)


## Makes room for `size` slam rows (the new ones off, each with its own struck list).
func _grow_slams(size: int) -> void:
	var old: int = _sl_on.size()
	_sl_on.resize(size)
	_sl_born.resize(size)
	_sl_spell.resize(size)
	_sl_source.resize(size)
	_sl_tag.resize(size)
	_sl_actor.resize(size)
	_sl_caster.resize(size)
	_sl_caster_seq.resize(size)
	_sl_origin.resize(size)
	_sl_dir.resize(size)
	_sl_impact.resize(size)
	_sl_within.resize(size)
	_sl_age.resize(size)
	_sl_wind.resize(size)
	_sl_life.resize(size)
	_sl_chain.resize(size)
	_sl_prev.resize(size)
	_sl_hit.resize(size)
	_sl_shield.resize(size)
	for i in range(old, size):
		_sl_struck.append([])


## Ends the slams of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _sl_on.size():
		if _sl_on[at] != 0 and _sl_tag[at] == tag:
			_end_slam(at, false)


## Every slam gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_sl_on.fill(0)
	_sl_spell.fill(null)
	_sl_source.fill(null)
	_sl_hit.fill(null)
	for at in _sl_struck.size():
		_sl_struck[at].clear()


func in_hand(actor: int) -> bool:
	for at in _sl_on.size():
		if _sl_on[at] != 0 and _sl_actor[at] == actor:
			return true
	return false


## The slams of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _sl_on.size():
		if _sl_on[at] != 0 and _sl_actor[at] == actor:
			_end_slam(at, false)

## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_sl_on, _sl_actor, _sl_born)


## Runs every live slam on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _sl_next_born
	for at in _sl_on.size():
		if _sl_on[at] != 0 and _sl_born[at] < first_new:
			kit.cast_as(_sl_caster[at], _sl_caster_seq[at])
			_slam_step(at, delta)
			kit.cast_done()


## A stand-in for each live slam no staff holds: its hand where the slam is held, raising its
## hammer through the slam's own wind-up and landing it on the impact (before it strikes: where it
## would now, short of a wall).
func add_stand_ins(view: StandInView) -> void:
	for at in _sl_on.size():
		if _sl_on[at] == 0:
			continue
		var spell: CompiledSpell = _sl_spell[at]
		var hand: Vector2 = _sl_origin[at]
		var impact: Vector2 = _sl_impact[at]
		if not impact.is_finite():
			impact = lands_at(hand, hand + _sl_dir[at] * spell.ray_length, _sl_within[at])
		var side: int = StaffPoses.up_side(_sl_dir[at])
		if Carrier.stood_in(_sl_caster[at], _sl_actor[at]):
			view.fill(view.add(_sl_born[at]), poses, spell, _sl_age[at], _sl_wind[at], _sl_dir[at], side, _sl_actor[at], hand, impact - hand, SpellRuntime.body_of(_sl_caster[at], _sl_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _sl_caster[at], _sl_on, _sl_born, _sl_tag, _sl_actor, _sl_age, _sl_dir)
			if rank >= 0:
				# A hammer, echoed for each other of a cast its staff plays one of, on its own impact.
				Carrier.add_echo(view, poses, spell, _sl_actor[at], _sl_born[at], rank, _sl_age[at], _sl_wind[at], _sl_life[at], _sl_dir[at], _sl_dir[at], side, hand, impact - hand)


## Live slams over every caster, and whether row `at` is one, for tests.
func slam_count() -> int:
	return _sl_on.count(1)


func slam_slots() -> int:
	return _sl_on.size()


func slam_on(at: int) -> bool:
	return at >= 0 and at < _sl_on.size() and _sl_on[at] != 0


## Where slam `at` struck (INF while it winds up).
func slam_impact(at: int) -> Vector2:
	return _sl_impact[at]


## A slam of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0


## What is under its head's striking end (`face_reach`), not its card's `radius`.
func hit_radius(spell: CompiledSpell) -> float:
	return face_reach(spell)


func strike_round(spell: CompiledSpell) -> Vector3:
	return Vector3(face_reach(spell), spell.ray_length, PI)


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length + face_reach(spell)


## Its head's striking end comes down on one spot: nearer than that it strikes nobody, but for one that strikes
## along its whole length (`StaffBase.strikes_along`).
func strikes_from(spell: CompiledSpell) -> float:
	if spell.strikes_along:
		return 0.0
	var at: float = spell.ray_length if spell.weapon_size <= 1.0 else nearest_of(spell)
	return maxf(at - face_reach(spell), 0.0)


func burst_past(spell: CompiledSpell) -> float:
	return maxf(_burst(spell) - face_reach(spell), 0.0)


## An enemy's telegraph of a blow that bursts all round: a ring where it comes down, for its lane would end
## short of the burst. As wide as the burst is within `BURST_HEED` seconds; past that it is slow shots, seen
## coming. 0 for any other blow (a lane).
func landing_radius(spell: CompiledSpell) -> float:
	var wide: float = _burst(spell)
	return maxf(wide, face_reach(spell)) if wide > 0.0 else 0.0


## How far round its impact a blow's burst (On expire with a Nova) is within `BURST_HEED` seconds, before anyone
## can step out of its way; 0 for a blow with none.
static func _burst(spell: CompiledSpell) -> float:
	var wide: float = 0.0
	for trigger in spell.triggers:
		if trigger.event != TriggerBase.Event.EXPIRE or trigger.payload == null:
			continue
		for shot in trigger.payload.spells:
			if shot.nova_ways() > 1:
				wide = maxf(wide, shot.radius + shot.speed * minf(BURST_HEED, shot.lifetime))
	return wide


## How far out that ring's middle is; only a landing's telegraph reads it.
func pass_length(spell: CompiledSpell) -> float:
	return spell.ray_length


## How far round its impact `spell`'s slam strikes: half the width of its head's striking end as its
## look draws it (`FACE_HALF` times as many times as its cards grew it, `radius_scale`, never under 1,
## in whole units: `StaffHammer.face`), so what is under the drawn end is what is hit, at any size.
## Its card's `radius` is not read.
static func face_reach(spell: CompiledSpell) -> float:
	return floorf(FACE_HALF * maxf(spell.radius_scale, 1.0) + 0.5)


## A slam's size is its impact's reach too: a bigger hammer (drawn as many times its size,
## `StaffLook.HAMMER_EXTENT`) comes down as many times further out, its head's end as many times
## wider (`face_reach`), so the whole blow is as many times its size round the hand. Its caster is
## moved no further than a plain one's: its handle grows to reach there (`StaffForms.weapon_tip`; the
## owner, 2026-12-18).
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor
