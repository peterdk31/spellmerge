class_name CarrierSwing
extends Carrier
## Melee: the staff leans back, then sweeps `arc` degrees round the hand, striking each body in
## the wedge once (`&"swing"`). Its shield and deflect guard the sweep.
##
## Its rows: the live swings, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`). Its strikes go through the runtime as
## rays (`Spells._ray_begin`), so its cards, payloads and chains work as a shot's do; its looks read
## the `swing_*` getters (`CarrierSwing.of(spells)`).


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_sw_source", &"_sw_struck"]

## The live swings (melee I2, see `start`): `SpellLimits.SWING_ROWS_START` rows at first,
## more when every one is on (no swing ends another); `_sw_on` says which are in use. Each keeps what a beam keeps for its hits (fires, chain, echo, its
## caster) and its sweep: the point it turns round (`_sw_origin`, the wizard's hand), the aim
## locked at the cast, which way it turns (1 clockwise on screen, -1 back), how long it has run,
## its wind-up, and how far it has turned (radians off the aim). The bodies it has struck (a list
## a swing, with where and which way; as many as it meets) are not struck by it again.
var _sw_on: PackedByteArray = PackedByteArray()
var _sw_born: PackedInt64Array = PackedInt64Array()
var _sw_next_born: int = 0
var _sw_spell: Array[CompiledSpell] = []
var _sw_source: Array[Node] = []
var _sw_tag: PackedInt64Array = PackedInt64Array()
var _sw_actor: PackedInt32Array = PackedInt32Array()
var _sw_caster: PackedInt32Array = PackedInt32Array()
var _sw_caster_seq: PackedInt64Array = PackedInt64Array()
var _sw_origin: PackedVector2Array = PackedVector2Array()
var _sw_dir: PackedVector2Array = PackedVector2Array()
var _sw_side: PackedInt32Array = PackedInt32Array()
var _sw_age: PackedFloat32Array = PackedFloat32Array()
var _sw_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its sweep lasts: its `lifetime`, shorter when its staff casts again before its animation
## is over (`StaffPoses.leave_rates`: its sweep faster only when its animation's after keys cannot fit alone).
var _sw_life: PackedFloat32Array = PackedFloat32Array()
var _sw_turned: PackedFloat32Array = PackedFloat32Array()
var _sw_chain: PackedInt32Array = PackedInt32Array()
var _sw_prev: PackedInt64Array = PackedInt64Array()
## What swing `at` hits with when not its spell's own (null): an echo's.
var _sw_hit: Array[HitProfile] = []
## Shield charges swing `at` has left for shots its sweep touches (melee I3, `_swing_guard`).
var _sw_shield: PackedInt32Array = PackedInt32Array()
var _sw_struck: Array[Array] = []
## How far the ring of swing `at` leans from the hand toward the nearest foe (Homing on a whole turn,
## `Blow.leaned`): it turns round `_sw_origin`, the hand and this. ZERO for every other.
var _sw_lean: PackedVector2Array = PackedVector2Array()
## actor -> which way its last swing turned (the next turns the other way).
var _sw_last_side: PackedInt32Array = PackedInt32Array()
## actor -> when its last swing started: the swings of one cast (a split, a mirror) turn the same way.
var _sw_last_start: PackedFloat64Array = PackedFloat64Array()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"swing"


## What draws its look: Feel draws its swing trails.
func look_drawer() -> int:
	return LOOK_SWING



## The swings of the runtime `spells` (its bound `swing` carrier, `Spells.carrier`), for what reads
## its own getters (the looks, `ai`, the actor's mover, the tests).
static func of(spells: SpellRuntime) -> CarrierSwing:
	return spells.carrier(&"swing") as CarrierSwing


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.REPEATING | CarrierTraits.GUARD | CarrierTraits.ATTACHED | CarrierTraits.BLOW


## Its reach, its shots and their spread; never a speed (its sweep's pace is its `lifetime`).
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PASSES


## A whole turn (a Scythe's 360° arc) has no aim to spread: it starts on the aim (`shoot`), so a
## card that narrows the spread does nothing there.
func numbers_of(card: CarrierCard) -> int:
	return numbers() & ~CarrierNumbers.SPREAD if _whole_turn(card.arc) else numbers()


func whirls(spell: CompiledSpell) -> bool:
	return _whole_turn(spell.arc)


## True for an arc of a whole turn or more.
static func _whole_turn(arc: float) -> bool:
	return arc >= 360.0


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 4


func required_fields() -> Dictionary:
	return {
		"ray_length": "A swing needs a `ray_length` (its reach) above 0.",
		"arc": "A swing needs an `arc` (degrees it sweeps) above 0.",
	}


func hit_kind() -> StringName:
	return &"swing"


func can_snip() -> bool:
	return true


## Two blades that shut (`CompiledSpell.snips`) warn of the wedge between them: as wide at its reach as they are open.
func lane_radius(spell: CompiledSpell) -> float:
	return spell.ray_length * DMath.tan(deg_to_rad(spell.arc) * 0.5) if spell.snips else super.lane_radius(spell)


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_sw_last_side.resize(SpellRuntime.ACTORS)
	_sw_last_start.resize(SpellRuntime.ACTORS)
	_grow_swings(SpellLimits.SWING_ROWS_START)
	clear()


## Every swing gone at once, quietly, and no actor has swung (`Spells.clear`).
func clear() -> void:
	_sw_on.fill(0)
	_sw_spell.fill(null)
	_sw_source.fill(null)
	_sw_hit.fill(null)
	for at in _sw_struck.size():
		_sw_struck[at].clear()
	_sw_last_side.fill(-1)
	_sw_last_start.fill(-INF)


## `actor` has not swung (a caster opened or closed under its id).
func reset_actor(actor: int) -> void:
	_sw_last_side[actor] = -1
	_sw_last_start[actor] = -INF


## The swings of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _sw_on.size():
		if _sw_on[at] != 0 and _sw_actor[at] == actor:
			_end_swing(at, false)


func in_hand(actor: int) -> bool:
	for at in _sw_on.size():
		if _sw_on[at] != 0 and _sw_actor[at] == actor:
			return true
	return false


## Where the tip of swing `at` is now, while it is the swing born `born` (a live carrier's place,
## for its timer and `on hurt` payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return swing_tip(at) if _sw_on[at] != 0 and _sw_born[at] == born else Vector2.INF


## The way a payload of swing `at` leaves while it lasts: for a whole turn (a Scythe's), outward
## from the hand through its tip, so it never crosses its caster (the owner, 2026-12-17: "Outward
## from the head"); a wedge's its usual way (ZERO).
func tip_way(at: int, born: int) -> Vector2:
	if at < 0 or at >= _sw_on.size() or _sw_on[at] == 0 or _sw_born[at] != born or not _whole_turn(swing_arc(at)):
		return Vector2.ZERO
	return _sw_origin[at].direction_to(swing_tip(at))


## A swing (`swing` carrier, melee I2; docs/milestones/M2-staffs.md, "Phase I: melee"): it leaves
## once its cast has wound up (the staff leaning back, `Spells._wind_pose`; docs/milestones/
## cast-timing.md; one no staff holds, a point's or a shot's, winds up on its own after it leaves,
## played by its stand-in: `add_stand_ins`), then sweeps its `arc` round the wizard's hand in its
## `lifetime`, out to its `ray_length`, centred on the aim locked now. Each step it strikes every
## body in the wedge it turned through since the last step (`Projectiles.sweep`), so a fast
## sweep misses nothing, and each body once; its hits carry payloads and chains as a beam's do.
## Swings turn clockwise and back by turns (`pose_side`). It is held by its caster as a beam is: the wizard's hand (`set_aim`), the
## shot that cast it, or a fixed point. Its `blast` and `on expire` happen at the end of the arc.
## Returns false when it could not start (no direction). `caster` and `caster_seq` are who casts it (`Spells._caster`:
## the wizard, a point or a shot), `echoed` whether it is an echo's firing (half damage).
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	# A free row, or new rows when every one is on: no swing ends another.
	var at: int = _sw_on.find(0)
	if at < 0:
		at = _sw_on.size()
		_grow_swings(at * 2)
	var side: int = 1
	# The cast wound up before it left (docs/milestones/cast-timing.md): the sweep starts now. One no
	# staff winds up (a point's or a shot's: a Penta copy, a payload) does on its own, and its
	# stand-in plays it (`add_stand_ins`; the owner, 2026-11-30).
	var wind: float = StaffPoses.stand_in_wind(spell) if Carrier.stood_in(caster, actor) else 0.0
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	# The first swing of a cast is the body's; the others of the same cast (a split, a mirror) turn
	# the same way and move no body of their own.
	var first: bool = true
	if mine:
		first = _sw_last_start[actor] != kit.clock()
		side = -_sw_last_side[actor] if first else _sw_last_side[actor]
		_sw_last_side[actor] = side
		_sw_last_start[actor] = kit.clock()
	var half: float = deg_to_rad(spell.arc) * 0.5
	_sw_on[at] = 1
	_sw_born[at] = _sw_next_born
	_sw_next_born += 1
	_sw_spell[at] = spell
	_sw_source[at] = source
	_sw_tag[at] = tag
	_sw_actor[at] = actor
	_sw_caster[at] = caster
	_sw_caster_seq[at] = caster_seq
	_sw_origin[at] = origin
	_sw_dir[at] = heading.normalized()
	_sw_side[at] = side
	_sw_age[at] = 0.0
	_sw_wind[at] = wind
	_sw_life[at] = maxf(spell.lifetime, 0.001)
	_sw_turned[at] = -(half + deg_to_rad(SpellLimits.SWING_LEAN))
	_sw_chain[at] = chain
	_sw_prev[at] = prev
	_sw_hit[at] = spell.echo_hit if echoed else null
	_sw_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_sw_struck[at].clear()
	_sw_lean[at] = Vector2.ZERO
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0:
		if mine and kit.aim_pivot(holder).is_finite():
			_sw_origin[at] = kit.aim_pivot(holder)
		# Only the actor's own body has a staff to swing (a totem's has none).
		if mine and holder == actor:
			# Every swing of its body's cast sweeps at its animation's pace (`StaffPoses.leave_rates`).
			var rates: Vector2 = poses.leave_rates(actor, spell, _sw_life[at], true)
			_sw_life[at] /= rates.x
			if first:
				poses.start(actor, spell, tag, wind, _sw_life[at], _sw_dir[at], side, true, rates.y)
	elif kit.live_caster_shot(caster, caster_seq) < 0:
		_sw_caster[at] = SpellRuntime.CASTER_POINT
	_sw_lean[at] = Blow.leaned(kit, self, spell, actor, _sw_origin[at])
	_sw_origin[at] = _leant(at, _sw_origin[at])
	kit.shot_started(tag)
	_swing_step(at, 0.0)
	if _sw_on[at] != 0:
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _sw_born[at], true, wind + _sw_life[at], swing_tip(at), _sw_dir[at])
	return true


## The way the next swing of `actor` turns: the other way from its last, or the same within one
## cast (a split, a mirror).
func pose_side(actor: int, _dir: Vector2) -> int:
	if actor < 0 or actor >= SpellRuntime.ACTORS:
		return 1
	return _sw_last_side[actor] if _sw_last_start[actor] == kit.clock() else -_sw_last_side[actor]


## Runs swing `at` on by `delta`: where its caster holds it, then, past its wind-up, its sweep.
func _swing_step(at: int, delta: float) -> void:
	_sw_age[at] += delta
	_swing_follow(at)
	if _sw_on[at] == 0:
		return
	var spell: CompiledSpell = _sw_spell[at]
	var into: float = _sw_age[at] - _sw_wind[at]
	if into < 0.0:
		return
	var tag: int = _sw_tag[at]
	var sweep: float = _sw_life[at]
	var half: float = deg_to_rad(spell.arc) * 0.5
	var lean: float = half + deg_to_rad(SpellLimits.SWING_LEAN)
	var turned: float = lerpf(-lean, lean, swing_ease(clampf(into / sweep, 0.0, 1.0)))
	var from: float = maxf(_sw_turned[at], -half)
	var to: float = minf(turned, half)
	var tip_was: Vector2 = swing_tip(at)
	_sw_turned[at] = turned
	# Its tip touches the floor along its way while it sweeps (the floor's first slice).
	if to >= from:
		kit.pass_floor(spell, tag, _sw_actor[at], tip_was, swing_tip(at))
	# Its guard is a parry: every step of its sweep (the blade leans past its arc at both ends, so it
	# is in it only a step or so), its whole arc meets shots, a step ahead too, so a small fast shot
	# (an atom crosses its reach in a step or two) is met whenever it comes in while the swing
	# sweeps. Its strikes stay with the blade.
	_swing_guard(at, -half, half, delta)
	if _sw_on[at] == 0 or _sw_spell[at] != spell or _sw_tag[at] != tag:
		return
	if to >= from:
		_swing_cast(at, from, to)
	if into >= sweep and _sw_on[at] != 0 and _sw_spell[at] == spell and _sw_tag[at] == tag:
		_end_swing(at, true)


## How far through its turn a sweep is, `x` of its time gone: slow, fast, slow (the playground's).
static func swing_ease(x: float) -> float:
	return 2.0 * x * x if x < 0.5 else 1.0 - 2.0 * (1.0 - x) * (1.0 - x)


## Puts swing `at` where its caster holds it now: the hand of its body (the wizard's, or one that
## fired its payload; one with no aim any more, down or gone, ends it quietly), or the shot that
## cast it while that flies.
func _swing_follow(at: int) -> void:
	var caster: int = _sw_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _sw_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_sw_origin[at] = _leant(at, kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder))
		elif kit.aim_seen(holder):
			_end_swing(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _sw_caster_seq[at]:
			_sw_origin[at] = _leant(at, kit.projectiles.get_position_of(caster))
		else:
			_sw_caster[at] = SpellRuntime.CASTER_POINT


## Where swing `at` turns round, held by a hand at `hand`: there, leant toward a foe as far as walls let it.
## A lean a wall cuts short stays so, so `_hand_of` finds the hand again.
func _leant(at: int, hand: Vector2) -> Vector2:
	if _sw_lean[at].is_zero_approx():
		return hand
	var round_at: Vector2 = kit.projectiles.grid().clip_to_walls(hand, hand + _sw_lean[at])
	_sw_lean[at] = round_at - hand
	return round_at


## The hand that holds swing `at`: its blows go outward from it.
func _hand_of(at: int) -> Vector2:
	return _sw_origin[at] - _sw_lean[at]


## Swing `at` guards from `from` to `to` radians off its aim (and `ahead` seconds of each shot's
## way): the shots of other teams in that wedge are deflected outward from the hand (`deflect`),
## else stopped while its shield has charges (melee I3).
func _swing_guard(at: int, from: float, to: float, ahead: float) -> void:
	var spell: CompiledSpell = _sw_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _sw_shield[at] <= 0:
		return
	var origin: Vector2 = _sw_origin[at]
	# A step ahead too: a fast shot meets the parry before it is in the body behind it.
	var found: int = kit.projectiles.shots_in_wedge(_sw_actor[at], origin, _sw_dir[at], _sw_side[at], from, to, spell.ray_length, ahead)
	_sw_shield[at] = kit.guard(found, _sw_actor[at], _sw_tag[at], deflects, _sw_shield[at], origin, Vector2.INF, id())


## Swing `at` turned from `from` to `to` radians off its aim: it strikes each body in that wedge it
## has not struck yet (`Spells._strike`), outward from its hand, and keeps what it hit with.
func _swing_cast(at: int, from: float, to: float) -> void:
	var spell: CompiledSpell = _sw_spell[at]
	var tag: int = _sw_tag[at]
	var source: Node = kit.spared(spell, _sw_source[at] if is_instance_valid(_sw_source[at]) else null)
	var found: int = kit.projectiles.sweep(_sw_actor[at], _sw_origin[at], _sw_dir[at], _sw_side[at], from, to, spell.ray_length, SpellRuntime.LOW_HITS, source)
	if found == 0:
		return
	kit.strike(spell, tag, _sw_actor[at], found, _sw_struck[at], _hand_of(at), _sw_chain[at], _sw_prev[at], _sw_hit[at])


## Swing `at` is over. With `finished` (its sweep is done), its `blast` and `on expire` payload
## happen at the end of its arc, and its caster's next swing may chain on; one ended early (a
## rebuild, its wizard down, the cap) ends quietly.
func _end_swing(at: int, finished: bool) -> void:
	if _sw_on[at] == 0:
		return
	_sw_on[at] = 0
	var spell: CompiledSpell = _sw_spell[at]
	var tag: int = _sw_tag[at]
	var actor: int = _sw_actor[at]
	# Kept now: what its blow sets off may start another swing in this row.
	var origin: Vector2 = _sw_origin[at]
	var dir: Vector2 = _sw_dir[at]
	var side: int = _sw_side[at]
	var struck: Array = _sw_struck[at].duplicate() if finished and Blow.has_more(spell, self) else []
	var hand: Vector2 = _hand_of(at)
	var hit: HitProfile = _sw_hit[at]
	var source: Node = _sw_source[at] if is_instance_valid(_sw_source[at]) else null
	_sw_spell[at] = null
	_sw_source[at] = null
	_sw_hit[at] = null
	_sw_struck[at].clear()
	if finished and spell != null:
		Blow.goes_on(kit, self, spell, tag, actor, hand, struck, hit, source)
		var end: Vector2 = swing_end_point(origin, dir, side, spell.arc, spell.ray_length)
		end = kit.projectiles.grid().clip_to_walls(origin, end)
		kit.land(spell, tag, actor, end)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			# A whole turn's goes outward from the hand through where it ended (behind its caster),
			# a wedge's along its aim.
			var way: Vector2 = dir
			if _whole_turn(spell.arc) and not end.is_equal_approx(origin):
				way = origin.direction_to(end)
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, end, way, null)
	kit.shot_ended(tag)


## The end point of a swing round `origin` aimed along `direction`, turning `side` through `arc`
## degrees out to `reach`: where its arc ends.
static func swing_end_point(origin: Vector2, direction: Vector2, side: int, arc: float, reach: float) -> Vector2:
	return origin + DMath.rotated(direction.normalized(), deg_to_rad(arc) * 0.5 * (1.0 if side >= 0 else -1.0)) * reach


## Where the tip of swing `at`'s staff is now: on its arc as far as it has turned (leaning back
## before its sweep), `ray_length` out.
func swing_tip(at: int) -> Vector2:
	var half: float = deg_to_rad(swing_arc(at)) * 0.5
	var turned: float = clampf(_sw_turned[at], -half, half) * (1.0 if _sw_side[at] >= 0 else -1.0)
	return _sw_origin[at] + DMath.rotated(_sw_dir[at], turned) * swing_reach(at)


## A stand-in for each live swing no staff holds: its hand where the swing is held, leaning back
## through the swing's own wind-up and sweeping with it.
func add_stand_ins(view: StandInView) -> void:
	for at in _sw_on.size():
		if _sw_on[at] == 0:
			continue
		if Carrier.stood_in(_sw_caster[at], _sw_actor[at]):
			view.fill(view.add(_sw_born[at]), poses, _sw_spell[at], _sw_age[at], _sw_wind[at], _sw_dir[at], _sw_side[at], _sw_actor[at], _sw_origin[at], Vector2.INF, SpellRuntime.body_of(_sw_caster[at], _sw_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _sw_caster[at], _sw_on, _sw_born, _sw_tag, _sw_actor, _sw_age, _sw_dir)
			if rank >= 0:
				# The other sweeps of a cast its staff swings one of, each round its own aim.
				Carrier.add_echo(view, poses, _sw_spell[at], _sw_actor[at], _sw_born[at], rank, _sw_age[at], _sw_wind[at], _sw_life[at], _sw_dir[at], _sw_dir[at], _sw_side[at], _sw_origin[at], Vector2.INF)


## Makes room for `size` swing rows (the new ones off, each with its own struck list).
func _grow_swings(size: int) -> void:
	var old: int = _sw_on.size()
	_sw_on.resize(size)
	_sw_born.resize(size)
	_sw_spell.resize(size)
	_sw_source.resize(size)
	_sw_tag.resize(size)
	_sw_actor.resize(size)
	_sw_caster.resize(size)
	_sw_caster_seq.resize(size)
	_sw_origin.resize(size)
	_sw_dir.resize(size)
	_sw_side.resize(size)
	_sw_age.resize(size)
	_sw_wind.resize(size)
	_sw_life.resize(size)
	_sw_turned.resize(size)
	_sw_chain.resize(size)
	_sw_prev.resize(size)
	_sw_hit.resize(size)
	_sw_shield.resize(size)
	_sw_lean.resize(size)
	for i in range(old, size):
		_sw_struck.append([])


## Ends the swings of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _sw_on.size():
		if _sw_on[at] != 0 and _sw_tag[at] == tag:
			_end_swing(at, false)


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_sw_on, _sw_actor, _sw_born)


## Runs every live swing on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _sw_next_born
	for at in _sw_on.size():
		if _sw_on[at] != 0 and _sw_born[at] < first_new:
			kit.cast_as(_sw_caster[at], _sw_caster_seq[at])
			_swing_step(at, delta)
			kit.cast_done()


## The live swings, for their look (`gameplay/feel`): `swing_slots()` rows, each on or off. A
## swing on turns round `swing_origin` from `swing_dir` (the aim locked at the cast), `swing_side`
## 1 clockwise on screen or -1 back; `swing_turned` is how far it has turned (radians, from minus
## to plus half its `swing_arc` and SWING_LEAN past; it waits at the start through its wind-up),
## out to `swing_reach`.
func swing_slots() -> int:
	return _sw_on.size()


func swing_on(at: int) -> bool:
	return at >= 0 and at < _sw_on.size() and _sw_on[at] != 0


func swing_actor(at: int) -> int:
	return _sw_actor[at]


func swing_tag(at: int) -> int:
	return _sw_tag[at]


func swing_origin(at: int) -> Vector2:
	return _sw_origin[at]


func swing_dir(at: int) -> Vector2:
	return _sw_dir[at]


func swing_side(at: int) -> int:
	return _sw_side[at]


func swing_turned(at: int) -> float:
	return _sw_turned[at]


func swing_arc(at: int) -> float:
	return _sw_spell[at].arc if _sw_spell[at] != null else 0.0


func swing_reach(at: int) -> float:
	return _sw_spell[at].ray_length if _sw_spell[at] != null else 0.0


## Which swing row `at` holds: a number no other swing had, so its look knows a new swing in a
## row used again.
func swing_born(at: int) -> int:
	return _sw_born[at]


## Seconds swing `at` has run (its wind-up first), its wind-up and its sweep.
func swing_age(at: int) -> float:
	return _sw_age[at]


func swing_wind(at: int) -> float:
	return _sw_wind[at]


func swing_sweep(at: int) -> float:
	return _sw_life[at] if _sw_spell[at] != null else 0.001


## The tint and packed look kinds of swing `at` (`CompiledSpell.tint`, `look`), so it shows its cards.
func swing_tint(at: int) -> Color:
	return _sw_spell[at].tint if _sw_spell[at] != null else Color.WHITE


## The id of the card live swing `at` is (`CompiledSpell.carrier_card_id`; &"" for none), so Feel draws
## its trail by its card's look (`Spells.look_of`).
func swing_carrier_card(at: int) -> StringName:
	return _sw_spell[at].carrier_card_id if _sw_spell[at] != null else &""


func swing_look(at: int) -> int:
	return _sw_spell[at].look if _sw_spell[at] != null else 0


## What a viewer may know of the swings' rows now, into `view` (Feel's swing trails, through
## `SpellsView.swings`). With `own` false the view's columns are these rows' own arrays (shared,
## nothing copied); with `own` true they are filled into the view's own arrays (`SwingView.hold_own`
## first), each cleared and filled.
func read_view(view: SwingView, own: bool) -> void:
	view.rows = _sw_on.size()
	if not own:
		view.on = _sw_on
		view.born = _sw_born
		view.actor = _sw_actor
		view.tag = _sw_tag
		view.origin = _sw_origin
		view.dir = _sw_dir
		view.side = _sw_side
		view.turned = _sw_turned
		view.age = _sw_age
		view.wind = _sw_wind
		view.life = _sw_life
		view.spell = _sw_spell
		return
	view.on.clear()
	view.on.append_array(_sw_on)
	view.born.clear()
	view.born.append_array(_sw_born)
	view.actor.clear()
	view.actor.append_array(_sw_actor)
	view.tag.clear()
	view.tag.append_array(_sw_tag)
	view.origin.clear()
	view.origin.append_array(_sw_origin)
	view.dir.clear()
	view.dir.append_array(_sw_dir)
	view.side.clear()
	view.side.append_array(_sw_side)
	view.turned.clear()
	view.turned.append_array(_sw_turned)
	view.age.clear()
	view.age.append_array(_sw_age)
	view.wind.clear()
	view.wind.append_array(_sw_wind)
	view.life.clear()
	view.life.append_array(_sw_life)
	view.spell.assign(_sw_spell)


## Live swings over every caster.
func swing_count() -> int:
	return _sw_on.count(1)


## A swing of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
## A whole turn starts on its fan's line, not scattered off it: it has no aim to spread
## (`numbers_of`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	if _whole_turn(spell.arc) and direction.is_finite() and not direction.is_zero_approx():
		heading = DMath.from_angle(DMath.angle(direction) + kit.fan_angle(n, count, spell))
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0


## A swing's size is its arc's reach too: a bigger one (a size card, a bigger body) swings further
## round the hand, as wide.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


func strike_round(spell: CompiledSpell) -> Vector3:
	return Vector3(spell.ray_length, 0.0, minf(deg_to_rad(spell.arc) * 0.5, PI))


## A held swing is switched off: it ends quietly.
func switch_off(tag: int) -> void:
	end_of(tag)
