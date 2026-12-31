class_name CarrierClaws
extends Carrier
## Melee: the staff splits into three talons (its card's `staff_form`, "claws") as it winds up, then
## rakes RAKES times in a row, each rake a narrow `arc` round the hand, turning the other way from
## the last and RAKE_OUT of its `ray_length` further out. The owner, 2026-12-17: "The staff splits
## into three talons: three quick rakes in a row, each a narrow arc a little further out. A fast
## combo, unlike Swing's single sweep." One cast is the three rakes, each its own hit: a body struck
## by one rake may be struck by the next.
##
## Its rows: the live rakes of each cast, which it keeps itself (`bind` makes them), starts (`start`,
## from `shoot`), runs (`step`) and ends (`end_of`, `end_actor`, `clear`), as a swing's. A row is one
## cast: its `lifetime` is shared by its rakes, each sweeping at a swing's ease
## (`CarrierSwing.swing_ease`). Its strikes go through the runtime as a swing's (`CarrierKit.strike`),
## so its cards, payloads and chains work as a shot's do. Its look is the staff's (its talons and its
## animation, whose strike keys rake as its rows do), its card's cues (`carrier_shown` at the start
## of each rake plays its `shown_cue`) and its claw marks: each rake a row of Feel's swing trails
## (`read_view`, through `SpellsView.rakes`), drawn by its card's `look_shader` in that shader's
## batch.
##
## Its casts take turns as a swing's do (the owner, 2026-12-17: "Alternate sides like Swing"): each
## starts from the side the last one ended on, so its first rake turns the other way from the last
## cast's last rake (`pose_side`); the others of one cast (a split, a mirror) turn as the first.


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_cl_source", &"_cl_struck"]

## The rows it starts with; more when every one is on (no cast ends another).
const ROWS_START: int = 4
## Rakes in one cast.
const RAKES: int = 3
## How much further out each rake reaches than the last, a share of its `ray_length`: the first at
## its reach, the third 40% past it.
const RAKE_OUT: float = 0.2
## Degrees a rake's talons lean past its arc at both ends (a swing's SWING_LEAN, smaller for a
## quicker blow): its staff animation winds to and follows through to there.
const RAKE_LEAN: float = 15.0

## The live casts: for each, the hand it is held by and the aim locked at the cast, which way its
## first rake turns (1 clockwise on screen, -1 back; each next rake the other way), how long it has
## run and its wind-up, its rakes' time together, the rake it is on (-1 before the first) and how far
## that one has turned (radians off the aim, its own way), what it hit with and its shield charges.
## The bodies its rake on has struck (`_cl_struck`, a new list each rake) are not struck by it again.
var _cl_on: PackedByteArray = PackedByteArray()
var _cl_born: PackedInt64Array = PackedInt64Array()
var _cl_next_born: int = 0
var _cl_spell: Array[CompiledSpell] = []
var _cl_source: Array[Node] = []
var _cl_tag: PackedInt64Array = PackedInt64Array()
var _cl_actor: PackedInt32Array = PackedInt32Array()
var _cl_caster: PackedInt32Array = PackedInt32Array()
var _cl_caster_seq: PackedInt64Array = PackedInt64Array()
var _cl_origin: PackedVector2Array = PackedVector2Array()
var _cl_dir: PackedVector2Array = PackedVector2Array()
var _cl_side: PackedInt32Array = PackedInt32Array()
var _cl_age: PackedFloat32Array = PackedFloat32Array()
var _cl_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its rakes last together: its `lifetime`, shorter when its staff casts again before its
## animation is over (`StaffPoses.leave_rates`: its rakes faster only when its animation's after keys
## cannot fit alone).
var _cl_life: PackedFloat32Array = PackedFloat32Array()
var _cl_rake: PackedInt32Array = PackedInt32Array()
var _cl_turned: PackedFloat32Array = PackedFloat32Array()
var _cl_chain: PackedInt32Array = PackedInt32Array()
var _cl_prev: PackedInt64Array = PackedInt64Array()
var _cl_hit: Array[HitProfile] = []
var _cl_shield: PackedInt32Array = PackedInt32Array()
var _cl_struck: Array[Array] = []
## actor -> which way the first rake of its last cast turned (0: it has not raked), and when that
## cast started: the casts of one step (a split, a mirror) turn the same way.
var _cl_last_side: PackedInt32Array = PackedInt32Array()
var _cl_last_start: PackedFloat64Array = PackedFloat64Array()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"claws"


## What draws its look: Feel's swing trails draw its claw marks, a trail a rake (`read_view`).
func look_drawer() -> int:
	return LOOK_SWING


## The rakes of the runtime `spells` (its bound `claws` carrier, `Spells.carrier`), for what reads
## its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierClaws:
	return spells.carrier(&"claws") as CarrierClaws


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.REPEATING | CarrierTraits.GUARD | CarrierTraits.ATTACHED | CarrierTraits.BLOW


## Its reach, its shots and their spread, as a swing's; never a speed (its rakes' pace is its
## `lifetime`).
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PASSES


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 4


func required_fields() -> Dictionary:
	return {
		"ray_length": "Claws need a `ray_length` (their first rake's reach) above 0.",
		"arc": "Claws need an `arc` (degrees each rake sweeps) above 0.",
	}


func hit_kind() -> StringName:
	return &"swing"


## As far as its last rake reaches.
func reach_of(spell: CompiledSpell) -> float:
	return rake_reach(spell.ray_length, RAKES - 1)


## A body in reach of every rake is hit by each.
func hits_per_target(_lifetime: float) -> int:
	return RAKES


## Its size is its rakes' reach too: a bigger one rakes further round the hand, as wide.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## Held claws are switched off: they end quietly.
func switch_off(tag: int) -> void:
	end_of(tag)


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_cl_last_side.resize(SpellRuntime.ACTORS)
	_cl_last_start.resize(SpellRuntime.ACTORS)
	_grow(ROWS_START)
	clear()


## How far out rake `rake` (from 0) of claws of reach `reach` strikes.
static func rake_reach(reach: float, rake: int) -> float:
	return reach * (1.0 + RAKE_OUT * float(rake))


## The way rake `rake` turns, for claws whose first turns `side`: each the other way from the last.
static func rake_side(side: int, rake: int) -> int:
	return side if rake % 2 == 0 else -side


## The way the first rake of the next cast of `actor` along `dir` turns: from the side its last cast
## ended on (the other way from that cast's last rake), the same as the first within one step (a
## split, a mirror), and its aim's up side (`StaffPoses.up_side`) for its first cast.
func pose_side(actor: int, dir: Vector2) -> int:
	if actor < 0 or actor >= SpellRuntime.ACTORS or _cl_last_side[actor] == 0:
		return StaffPoses.up_side(dir)
	if _cl_last_start[actor] == kit.clock():
		return _cl_last_side[actor]
	return -rake_side(_cl_last_side[actor], RAKES - 1)


## `actor` has not raked (a caster opened or closed under its id).
func reset_actor(actor: int) -> void:
	_cl_last_side[actor] = 0
	_cl_last_start[actor] = -INF


## A cast of claws: it leaves once its cast has wound up (the staff splitting into talons,
## `Spells._wind_pose`; one no staff holds, a point's or a shot's, winds up on its own after it
## leaves, played by its stand-in: `add_stand_ins`), held by its caster's hand all the while, with
## the aim locked now; then it rakes RAKES times (`_step_row`), its `blast` and `on expire` where its
## last rake ends (`_end`). Returns false when it could not start (no direction). `caster` and
## `caster_seq` are who casts it (`Spells._caster`), `echoed` whether it is an echo's firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _cl_on.find(0)
	if at < 0:
		at = _cl_on.size()
		_grow(at * 2)
	var dir: Vector2 = heading.normalized()
	_cl_on[at] = 1
	_cl_born[at] = _cl_next_born
	_cl_next_born += 1
	_cl_spell[at] = spell
	_cl_source[at] = source
	_cl_tag[at] = tag
	_cl_actor[at] = actor
	_cl_caster[at] = caster
	_cl_caster_seq[at] = caster_seq
	_cl_origin[at] = origin
	_cl_dir[at] = dir
	_cl_side[at] = StaffPoses.up_side(dir)
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	if mine:
		# Its actor's casts take turns (`pose_side`): a stand-in's and an echo's too, which show it.
		_cl_side[at] = pose_side(actor, dir)
		_cl_last_side[actor] = _cl_side[at]
		_cl_last_start[actor] = kit.clock()
	_cl_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it rakes now.
	_cl_wind[at] = 0.0
	_cl_life[at] = maxf(spell.lifetime, 0.001)
	_cl_rake[at] = -1
	_cl_turned[at] = 0.0
	_cl_chain[at] = chain
	_cl_prev[at] = prev
	_cl_hit[at] = spell.echo_hit if echoed else null
	_cl_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_cl_struck[at] = []
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_cl_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		# No staff winds it up (a point's or a shot's: a Penta copy, a payload; or a body not the
		# actor's own, a totem's): it does on its own, and its stand-in plays it (`add_stand_ins`).
		_cl_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_cl_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own body rakes its staff, only for the first cast of claws this step (a
		# split's others rake with it, playing no animation of their own); each rakes at its
		# animation's pace (`StaffPoses.leave_rates`).
		var rates: Vector2 = poses.leave_rates(actor, spell, _cl_life[at], true)
		_cl_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _cl_wind[at], _cl_life[at], dir, _cl_side[at], true, rates.y)
	kit.shot_started(tag)
	_step_row(at, 0.0)
	if _cl_on[at] != 0:
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _cl_born[at], true, _cl_wind[at] + _cl_life[at], tip_at(at), dir)
	return true


## Runs cast `at` on by `delta`: held by its caster through its wind-up, then its rakes, each
## finished before the next begins however long the step (a fast staff's rakes miss nothing).
func _step_row(at: int, delta: float) -> void:
	_cl_age[at] += delta
	_follow(at)
	if _cl_on[at] == 0:
		return
	var into: float = _cl_age[at] - _cl_wind[at]
	if into < 0.0:
		return
	var spell: CompiledSpell = _cl_spell[at]
	var tag: int = _cl_tag[at]
	var per: float = _cl_life[at] / float(RAKES)
	var now: int = mini(floori(into / per), RAKES - 1)
	while _cl_rake[at] < now:
		if _cl_rake[at] >= 0:
			_rake_to(at, 1.0, delta)
			if not _still(at, spell, tag):
				return
			_rake_done(at)
			if not _still(at, spell, tag):
				return
		_begin_rake(at, _cl_rake[at] + 1)
	_rake_to(at, clampf((into - float(now) * per) / per, 0.0, 1.0), delta)
	if into >= _cl_life[at] and _still(at, spell, tag):
		_rake_done(at)
		if _still(at, spell, tag):
			_end(at, true)


## True while row `at` is still the cast of `spell` with `tag` (a hit handler may have ended it, or
## reused its row).
func _still(at: int, spell: CompiledSpell, tag: int) -> bool:
	return _cl_on[at] != 0 and _cl_spell[at] == spell and _cl_tag[at] == tag


## Cast `at`'s rake is over: its cards send that blow on from who it struck (`Blow`).
func _rake_done(at: int) -> void:
	Blow.goes_on(kit, self, _cl_spell[at], _cl_tag[at], _cl_actor[at], _cl_origin[at], _cl_struck[at], _cl_hit[at], _cl_source[at] if is_instance_valid(_cl_source[at]) else null)


## Cast `at` begins its rake `rake`: leaned back past its arc's start, a new struck list (each rake
## its own hit), and its look told (`carrier_shown`: its card's `shown_cue` from the hand along the
## aim, as far as it reaches).
func _begin_rake(at: int, rake: int) -> void:
	var spell: CompiledSpell = _cl_spell[at]
	_cl_rake[at] = rake
	_cl_turned[at] = -(deg_to_rad(spell.arc) * 0.5 + deg_to_rad(RAKE_LEAN))
	# A new list, not a cleared one: a strike under way when a hit handler ended a rake still holds
	# the old one.
	_cl_struck[at] = []
	if kit.events != null:
		kit.events.carrier_shown.emit(_cl_actor[at], spell.carrier_card_id, _cl_origin[at], _cl_dir[at], rake_reach(spell.ray_length, rake), spell.tint, spell.look)


## Cast `at`'s rake on turns to `x` (0 to 1) of its way, at a swing's ease: its tip touches the floor
## on its way, it guards its whole arc (`ahead` seconds of each shot's way, as a swing's parry), and
## it strikes the bodies in the wedge it turned through.
func _rake_to(at: int, x: float, ahead: float) -> void:
	var spell: CompiledSpell = _cl_spell[at]
	var tag: int = _cl_tag[at]
	var half: float = deg_to_rad(spell.arc) * 0.5
	var lean: float = half + deg_to_rad(RAKE_LEAN)
	var turned: float = lerpf(-lean, lean, CarrierSwing.swing_ease(x))
	var from: float = maxf(_cl_turned[at], -half)
	var to: float = minf(turned, half)
	var tip_was: Vector2 = tip_at(at)
	_cl_turned[at] = turned
	if to >= from:
		kit.pass_floor(spell, tag, _cl_actor[at], tip_was, tip_at(at))
	_guard(at, -half, half, ahead)
	if not _still(at, spell, tag):
		return
	if to >= from:
		_strike(at, from, to)


## Puts cast `at` where its caster holds it now: the hand of its body (one with no aim any more,
## down or gone, ends it quietly), or the shot that cast it while that flies.
func _follow(at: int) -> void:
	var caster: int = _cl_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _cl_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_cl_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _cl_caster_seq[at]:
			_cl_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_cl_caster[at] = SpellRuntime.CASTER_POINT


## Cast `at`'s rake turned from `from` to `to` radians off its aim (its own way): it strikes each body
## in that wedge, out to the rake's reach, that this rake has not struck yet (`CarrierKit.strike`),
## outward from its hand, and keeps what it hit with.
func _strike(at: int, from: float, to: float) -> void:
	var spell: CompiledSpell = _cl_spell[at]
	var tag: int = _cl_tag[at]
	var rake: int = _cl_rake[at]
	var source: Node = kit.spared(spell, _cl_source[at] if is_instance_valid(_cl_source[at]) else null)
	var found: int = kit.projectiles.sweep(_cl_actor[at], _cl_origin[at], _cl_dir[at], rake_side(_cl_side[at], rake), from, to, rake_reach(spell.ray_length, rake), SpellRuntime.LOW_HITS, source)
	if found == 0:
		return
	kit.strike(spell, tag, _cl_actor[at], found, _cl_struck[at], _cl_origin[at], _cl_chain[at], _cl_prev[at], _cl_hit[at])


## Cast `at`'s rake guards from `from` to `to` radians off its aim (and `ahead` seconds of each
## shot's way): the shots of other teams there are deflected outward from the hand (`deflect`), else
## stopped while its shield has charges (melee I3), as a swing's parry.
func _guard(at: int, from: float, to: float, ahead: float) -> void:
	var spell: CompiledSpell = _cl_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _cl_shield[at] <= 0:
		return
	var origin: Vector2 = _cl_origin[at]
	var rake: int = _cl_rake[at]
	var found: int = kit.projectiles.shots_in_wedge(_cl_actor[at], origin, _cl_dir[at], rake_side(_cl_side[at], rake), from, to, rake_reach(spell.ray_length, rake), ahead)
	_cl_shield[at] = kit.guard(found, _cl_actor[at], _cl_tag[at], deflects, _cl_shield[at], origin, Vector2.INF, id())


## Cast `at` is over. With `finished` (its last rake done), its `blast` and `on expire` payload happen
## where its last rake ended (short of a wall), its payload along its aim, as a swing's at the end of
## its arc. One ended early (a rebuild, its wizard down) ends quietly.
func _end(at: int, finished: bool) -> void:
	if _cl_on[at] == 0:
		return
	_cl_on[at] = 0
	var spell: CompiledSpell = _cl_spell[at]
	var tag: int = _cl_tag[at]
	var actor: int = _cl_actor[at]
	_cl_spell[at] = null
	_cl_source[at] = null
	_cl_hit[at] = null
	_cl_struck[at] = []
	if finished and spell != null:
		var last: int = RAKES - 1
		var end: Vector2 = CarrierSwing.swing_end_point(_cl_origin[at], _cl_dir[at], rake_side(_cl_side[at], last), spell.arc, rake_reach(spell.ray_length, last))
		end = kit.projectiles.grid().clip_to_walls(_cl_origin[at], end)
		kit.land(spell, tag, actor, end)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, end, _cl_dir[at], null)
	kit.shot_ended(tag)


## Where the talons of cast `at` are now: on its rake's arc as far as it has turned (leaning back
## before it sweeps, on its first rake's start through its wind-up), as far out as that rake reaches.
func tip_at(at: int) -> Vector2:
	var spell: CompiledSpell = _cl_spell[at]
	if spell == null:
		return _cl_origin[at]
	var rake: int = maxi(_cl_rake[at], 0)
	var half: float = deg_to_rad(spell.arc) * 0.5
	var turned: float = -half if _cl_rake[at] < 0 else clampf(_cl_turned[at], -half, half)
	return _cl_origin[at] + DMath.rotated(_cl_dir[at], turned * float(rake_side(_cl_side[at], rake))) * rake_reach(spell.ray_length, rake)


## Where the talons of row `at` are now, while it is the cast born `born` (a live carrier's place,
## for its timer and `on hurt` payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return tip_at(at) if at >= 0 and at < _cl_on.size() and _cl_on[at] != 0 and _cl_born[at] == born else Vector2.INF


## Makes room for `size` rows (the new ones off, each with its own struck list).
func _grow(size: int) -> void:
	var old: int = _cl_on.size()
	_cl_on.resize(size)
	_cl_born.resize(size)
	_cl_spell.resize(size)
	_cl_source.resize(size)
	_cl_tag.resize(size)
	_cl_actor.resize(size)
	_cl_caster.resize(size)
	_cl_caster_seq.resize(size)
	_cl_origin.resize(size)
	_cl_dir.resize(size)
	_cl_side.resize(size)
	_cl_age.resize(size)
	_cl_wind.resize(size)
	_cl_life.resize(size)
	_cl_rake.resize(size)
	_cl_turned.resize(size)
	_cl_chain.resize(size)
	_cl_prev.resize(size)
	_cl_hit.resize(size)
	_cl_shield.resize(size)
	for i in range(old, size):
		_cl_struck.append([])


## Ends the casts of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _cl_on.size():
		if _cl_on[at] != 0 and _cl_tag[at] == tag:
			_end(at, false)


## Every cast gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_cl_on.fill(0)
	_cl_spell.fill(null)
	_cl_source.fill(null)
	_cl_hit.fill(null)
	for at in _cl_struck.size():
		_cl_struck[at] = []
	_cl_last_side.fill(0)
	_cl_last_start.fill(-INF)


## The casts of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _cl_on.size():
		if _cl_on[at] != 0 and _cl_actor[at] == actor:
			_end(at, false)


func in_hand(actor: int) -> bool:
	for at in _cl_on.size():
		if _cl_on[at] != 0 and _cl_actor[at] == actor:
			return true
	return false


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_cl_on, _cl_actor, _cl_born)


## Runs every live cast on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _cl_next_born
	for at in _cl_on.size():
		if _cl_on[at] != 0 and _cl_born[at] < first_new:
			kit.cast_as(_cl_caster[at], _cl_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live cast no staff holds: its hand where the claws are held, splitting into
## talons through their own wind-up and raking with them; and an echo for each other of a cast its
## staff rakes one of (a Double's other, a +2's), round its own aim.
func add_stand_ins(view: StandInView) -> void:
	for at in _cl_on.size():
		if _cl_on[at] == 0:
			continue
		if Carrier.stood_in(_cl_caster[at], _cl_actor[at]):
			view.fill(view.add(_cl_born[at]), poses, _cl_spell[at], _cl_age[at], _cl_wind[at], _cl_dir[at], _cl_side[at], _cl_actor[at], _cl_origin[at], Vector2.INF, SpellRuntime.body_of(_cl_caster[at], _cl_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _cl_caster[at], _cl_on, _cl_born, _cl_tag, _cl_actor, _cl_age, _cl_dir)
			if rank >= 0:
				Carrier.add_echo(view, poses, _cl_spell[at], _cl_actor[at], _cl_born[at], rank, _cl_age[at], _cl_wind[at], _cl_life[at], _cl_dir[at], _cl_dir[at], _cl_side[at], _cl_origin[at], Vector2.INF)


## What a viewer may know of its rakes now, into `view` (Feel's claw marks, through
## `SpellsView.rakes`), its own columns cleared and filled (`SwingView.hold_own` first): a row for the
## rake each live cast is on, as a swing of that rake's reach (`far`), way and share of the cast's
## time (its `life`, from its `wind` on: the rakes before it), its `born` the cast's times RAKES
## plus the rake, so each rake is a trail of its own. A cast still winding up has none.
func read_view(view: SwingView) -> void:
	view.rows = 0
	for at in _cl_on.size():
		if _cl_on[at] == 0 or _cl_rake[at] < 0:
			continue
		var rake: int = _cl_rake[at]
		var per: float = _cl_life[at] / float(RAKES)
		var row: int = view.rows
		view.rows += 1
		if view.on.size() < view.rows:
			view.hold(maxi(view.rows, view.on.size() * 2))
			view.rows = row + 1
		if view.far.size() < view.on.size():
			view.far.resize(view.on.size())
		view.on[row] = 1
		view.born[row] = _cl_born[at] * RAKES + rake
		view.actor[row] = _cl_actor[at]
		view.tag[row] = _cl_tag[at]
		view.origin[row] = _cl_origin[at]
		view.dir[row] = _cl_dir[at]
		view.side[row] = rake_side(_cl_side[at], rake)
		view.turned[row] = _cl_turned[at]
		view.age[row] = _cl_age[at]
		view.wind[row] = _cl_wind[at] + per * float(rake)
		view.life[row] = per
		view.spell[row] = _cl_spell[at]
		view.far[row] = rake_reach(1.0, rake)


## Live casts over every caster, and of row `at`: whether it is on, the rake it is on (-1 before
## the first) and how far that has turned, for tests.
func rake_count() -> int:
	return _cl_on.count(1)


func rake_on(at: int) -> bool:
	return at >= 0 and at < _cl_on.size() and _cl_on[at] != 0


func rake_of(at: int) -> int:
	return _cl_rake[at]


func rake_turned(at: int) -> float:
	return _cl_turned[at]


## The way the first rake of cast `at` turns (1 clockwise on screen, -1 back), for tests.
func cast_side(at: int) -> int:
	return _cl_side[at]


func rake_slots() -> int:
	return _cl_on.size()


## Claws of their own along `heading` (scattered off the aim by the staff's spread, as a swing is),
## cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
