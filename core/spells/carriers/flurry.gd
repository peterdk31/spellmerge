class_name CarrierFlurry
extends Carrier
## Melee: a storm of straight cuts right in front of whoever casts it. One cast is a burst of CUTS cuts,
## one after another at a steady beat, each a line at a new angle over a round patch that touches the hand
## and reaches `ray_length` out along the aim, while its caster walks on (the owner, 2026-12-31: "Hold the
## button and fast, straight cuts flash right in front of you, ten a second, while you walk at full speed
## into the crowd."). It never sweeps: a cut is there at once, and strikes what lies on its line.
##
## **A held button is one storm:** a burst lasts until the next cast of its staff could leave
## (`_span`), so casting burst after burst keeps the beat, with no gap where one ends.
##
## **A burst is one blow** (`burst_hits`): the first cut that lands on a body is the cast's hit, with
## its infusions, `on hit` and everything else; the later ones are bare (`CompiledSpell.bare_hit`).
##
## Its rows: the live bursts, which it keeps itself (`bind` makes them), starts (`start`, from `shoot`),
## runs (`step`) and ends (`end_of`, `end_actor`, `clear`), as the claws'. The patch goes with its
## caster's hand and live aim (a burst of a fan or a ring keeps its angle off it); each cut stays
## where it fell. The angles come from the row's number (`_fr_born`), so no two bursts are cut alike and
## every machine cuts the same. Its look is the staff's (its card's `staff_pose`) and its cuts, each a
## row of Feel's swing trails (`read_view`, through `SpellsView.cuts`), drawn by its card's `look_shader`.


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_fr_source", &"_fr_struck"]

## The rows it starts with; more when every one is on (no cast ends another).
const ROWS_START: int = 4
## Cuts in one cast.
const CUTS: int = 5
## Degrees from one cut to the next. A cut is a line, so the five of a burst lie 36 degrees apart all
## round, and no two after each other look alike.
const CUT_TURN: float = 72.0
## A burst's angles stand this share of those 36 degrees past the last one's (the golden ratio's: they
## never come round again).
const BURST_STEP: float = 0.618034
const BETWEEN: float = 36.0
## How far off the patch's middle each cut of a burst runs, a share of the patch's radius to its side:
## a crossing of lines, not a star. The next burst starts one further on, so no side of the patch is
## cut less than another.
const CUT_ASIDE: PackedFloat32Array = [0.0, 0.3, -0.3, 0.18, -0.18]
## The patch's radius, a share of `ray_length`: a little over half, so it reaches just past the hand toward
## its caster and who stands against them is in the thick of it.
const PATCH_SHARE: float = 0.58
## A burst is stretched to meet its staff's next cast when that is at most this many times its own span
## away; a slower staff's bursts keep their pace, with a rest between them.
const STRETCH_MOST: float = 1.6
## Seconds later than its staff is free that the next cast of a held button leaves, about: the ticks it is asked
## in. A burst is spread over them too, so its last cut and the next one's first are a beat apart.
const NEXT_LATE: float = 1.5 / 60.0
## How far short of a wall its patch stops, in pixels.
const WALL_GAP: float = 1.0
## The shortest a burst is ever pressed into, in seconds.
const SPAN_LEAST: float = 0.15
## Its guard (Shield, Deflect) at each cut: radians either side of the aim, and how many seconds of each
## shot's way ahead it meets.
const GUARD_HALF: float = PI / 3.0
const GUARD_AHEAD: float = 1.0 / 60.0

## The live bursts: for each, the hand it is held by, its way and how far that stands off its caster's
## aim, which it follows while `_fr_follows`; how long it has run, its wind-up and its span; the cut it
## is on (-1 before the first) and that one's ends; what it hits with (`_fr_echo`: an echo's), its shield
## charges and the bodies it has struck.
var _fr_on: PackedByteArray = PackedByteArray()
var _fr_born: PackedInt64Array = PackedInt64Array()
var _fr_next_born: int = 0
var _fr_spell: Array[CompiledSpell] = []
var _fr_source: Array[Node] = []
var _fr_tag: PackedInt64Array = PackedInt64Array()
var _fr_actor: PackedInt32Array = PackedInt32Array()
var _fr_caster: PackedInt32Array = PackedInt32Array()
var _fr_caster_seq: PackedInt64Array = PackedInt64Array()
var _fr_origin: PackedVector2Array = PackedVector2Array()
var _fr_dir: PackedVector2Array = PackedVector2Array()
var _fr_follows: PackedByteArray = PackedByteArray()
var _fr_turn: PackedFloat32Array = PackedFloat32Array()
var _fr_age: PackedFloat32Array = PackedFloat32Array()
var _fr_wind: PackedFloat32Array = PackedFloat32Array()
var _fr_life: PackedFloat32Array = PackedFloat32Array()
var _fr_cut: PackedInt32Array = PackedInt32Array()
var _fr_from: PackedVector2Array = PackedVector2Array()
var _fr_to: PackedVector2Array = PackedVector2Array()
var _fr_chain: PackedInt32Array = PackedInt32Array()
var _fr_prev: PackedInt64Array = PackedInt64Array()
var _fr_echo: PackedByteArray = PackedByteArray()
var _fr_shield: PackedInt32Array = PackedInt32Array()
var _fr_struck: Array[Array] = []

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"flurry"


## What draws its look: Feel's swing trails draw its cuts, a trail a cut (`read_view`).
func look_drawer() -> int:
	return LOOK_SWING


## The bursts of the runtime `spells` (its bound `flurry` carrier, `Spells.carrier`).
static func of(spells: SpellRuntime) -> CarrierFlurry:
	return spells.carrier(&"flurry") as CarrierFlurry


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.REPEATING | CarrierTraits.GUARD | CarrierTraits.ATTACHED


## Its reach, its shots and their spread, as a swing's; never a speed (its beat is its staff's).
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


func parries() -> bool:
	return true


## Its caster walks on into the crowd: nothing its cuts set off (a blast) stops it.
func runs_through() -> bool:
	return true


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 4


func required_fields() -> Dictionary:
	return {
		"ray_length": "A flurry needs a `ray_length` (how far out its patch reaches) above 0.",
	}


## A kind of its own: ten a second, so it neither stops nor shakes the game as a swing does.
func hit_kind() -> StringName:
	return &"cut"


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## Its patch is as wide as it is long.
func lane_radius(spell: CompiledSpell) -> float:
	return patch_radius(spell)


## The mark of a burst set off apart from its caster: its patch, ahead of there.
func strike_round(spell: CompiledSpell) -> Vector3:
	return Vector3(patch_radius(spell), patch_ahead(spell), PI)


## A body in the middle of the patch is hit by every cut.
func hits_per_target(_lifetime: float) -> int:
	return CUTS


func burst_hits() -> int:
	return CUTS


## Its size is its patch too: a bigger one cuts longer lines, further out.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


func tracks_aim() -> bool:
	return true


## A held flurry is switched off: it ends quietly.
func switch_off(tag: int) -> void:
	end_of(tag)


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow(ROWS_START)
	clear()


## The radius of the round patch the cuts of `spell` fall in, and how far along the aim its middle is: it
## ends at `ray_length`.
static func patch_radius(spell: CompiledSpell) -> float:
	return spell.ray_length * PATCH_SHARE


static func patch_ahead(spell: CompiledSpell) -> float:
	return spell.ray_length * (1.0 - PATCH_SHARE)


## How far cut `cut` (from 0) of the burst born `born` is turned off its aim, in radians.
static func cut_angle(born: int, cut: int) -> float:
	return deg_to_rad(CUT_TURN * float(cut) + BETWEEN * fposmod(float(born) * BURST_STEP, 1.0))


## A burst: it leaves once its cast has wound up (one no staff holds, a point's or a shot's, winds up on
## its own after it leaves, played by its stand-in: `add_stand_ins`), its first cut at once, held by its
## caster's hand all the while (`_step_row`); its `blast` and `on expire` in the middle of the patch
## with the last of its span (`_end`). Returns false when it could not start (no direction). `caster` and
## `caster_seq` are who casts it (`Spells._caster`), `echoed` whether it is an echo's firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _fr_on.find(0)
	if at < 0:
		at = _fr_on.size()
		_grow(at * 2)
	var dir: Vector2 = heading.normalized()
	_fr_on[at] = 1
	_fr_born[at] = _fr_next_born
	_fr_next_born += 1
	_fr_spell[at] = spell
	_fr_source[at] = source
	_fr_tag[at] = tag
	_fr_actor[at] = actor
	_fr_caster[at] = caster
	_fr_caster_seq[at] = caster_seq
	_fr_origin[at] = origin
	_fr_dir[at] = dir
	_fr_follows[at] = 0
	_fr_turn[at] = 0.0
	_fr_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it cuts now.
	_fr_wind[at] = 0.0
	_fr_life[at] = _span(spell, INF)
	_fr_cut[at] = -1
	_fr_from[at] = origin
	_fr_to[at] = origin
	_fr_chain[at] = chain
	_fr_prev[at] = prev
	_fr_echo[at] = 1 if echoed else 0
	_fr_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	# A new list, not a cleared one: a strike under way may still hold the old row's.
	_fr_struck[at] = []
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_fr_origin[at] = _hand_of(holder)
	if Carrier.stood_in(caster, actor):
		_fr_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_fr_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		var aim: Vector2 = kit.aim_dir(actor)
		if not echoed and aim.is_finite() and not aim.is_zero_approx():
			# (An echo is the burst before again: it keeps that one's way.)
			_fr_follows[at] = 1
			_fr_turn[at] = DMath.angle_to(aim, dir)
		_fr_life[at] = _span(spell, poses.leaving_gap(actor))
		# Its body's staff plays the first burst of a step (a fan's others cut with it), pointing where
		# its aim goes on pointing.
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, 0.0, _fr_life[at], dir, StaffPoses.up_side(dir))
	kit.shot_started(tag)
	_step_row(at, 0.0)
	if _fr_on[at] != 0:
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _fr_born[at], true, _fr_wind[at] + _fr_life[at], middle_of(at), dir)
	return true


## How long a burst of `spell` cuts, in seconds: until the next cast of its staff could leave, `gap`
## seconds of rest and that cast's wind-up, so a held button never misses a beat; its own span (its card's
## `lifetime` and a wind-up at its card's pace, as a held one repeats) when no staff casts it (INF) or
## its staff rests longer (STRETCH_MOST). Cards that make it last (Slow) make it that many times as long, its
## cuts as many times further apart: held, the bursts overlap, and it goes on after the button is let go.
static func _span(spell: CompiledSpell, gap: float) -> float:
	var own: float = maxf(spell.card_lifetime + maxf(spell.pose_wind_up, 0.0), SPAN_LEAST)
	var next: float = gap + maxf(spell.wind_up, 0.0) + NEXT_LATE
	var lasts: float = spell.lifetime / spell.card_lifetime if spell.card_lifetime > 0.0 else 1.0
	return maxf((next if next <= own * STRETCH_MOST else own) * lasts, SPAN_LEAST)


## Runs burst `at` on by `delta`: held by its caster, then every cut whose beat has come (more than one
## in a long step).
func _step_row(at: int, delta: float) -> void:
	_fr_age[at] += delta
	_follow(at)
	if _fr_on[at] == 0:
		return
	var into: float = _fr_age[at] - _fr_wind[at]
	if into < 0.0:
		return
	var born: int = _fr_born[at]
	var beat: float = _fr_life[at] / float(CUTS)
	var due: int = mini(floori(into / beat), CUTS - 1)
	while _fr_cut[at] < due:
		_make_cut(at, _fr_cut[at] + 1)
		if not _still(at, born):
			return
	if into >= _fr_life[at]:
		_end(at, true)


## True while row `at` is still the burst born `born` (a hit handler may have ended it, or reused its row).
func _still(at: int, born: int) -> bool:
	return _fr_on[at] != 0 and _fr_born[at] == born


## Burst `at` makes its cut `cut`: a line across the patch where that is now, short of a wall either
## way. It is told for its card's `shown_cue` (`carrier_shown`), touches the floor along it, guards the
## patch (Shield, Deflect) and strikes.
func _make_cut(at: int, cut: int) -> void:
	var spell: CompiledSpell = _fr_spell[at]
	var tag: int = _fr_tag[at]
	var born: int = _fr_born[at]
	var radius: float = patch_radius(spell)
	var along: Vector2 = DMath.rotated(_fr_dir[at], cut_angle(_fr_born[at], cut))
	var aside: float = CUT_ASIDE[(cut + _fr_born[at]) % CUTS]
	var grid: RoomGrid = kit.projectiles.grid()
	var hand: Vector2 = _fr_origin[at]
	var middle: Vector2 = hand + _fr_dir[at] * patch_ahead(spell) + along.orthogonal() * (aside * radius)
	var half: Vector2 = along * (radius * sqrt(1.0 - aside * aside))
	_fr_cut[at] = cut
	if _walled(grid, hand):
		# Cast by a wall (a Wall card's timer): it cuts out of it, seen whole. Whom it reaches the sweep says.
		_fr_from[at] = middle - half
		_fr_to[at] = middle + half
	else:
		middle = _short_of_wall(grid, hand, middle)
		_fr_from[at] = grid.clip_to_walls(middle, middle - half)
		_fr_to[at] = grid.clip_to_walls(middle, middle + half)
	if kit.events != null and (cut > 0 or Carrier.stood_in(_fr_caster[at], _fr_actor[at])):
		# (The first of a staff's own is its cast, which has its own cue and sound.)
		kit.events.carrier_shown.emit(_fr_actor[at], spell.carrier_card_id, _fr_from[at], along, 2.0 * half.length(), spell.tint, spell.look)
	kit.pass_floor(spell, tag, _fr_actor[at], _fr_from[at], _fr_to[at])
	if _still(at, born):
		_guard(at)
	if _still(at, born):
		_strike(at)


## Whether `point` lies in a wall.
static func _walled(grid: RoomGrid, point: Vector2) -> bool:
	return grid.wall_hit(point, point) >= 0.0


## Where the way from `from` to `to` is cut off by a wall, WALL_GAP short of its face (a point on the face of a wall
## to the right or below counts as in it, and nothing cuts from there), or `to` when it is clear.
static func _short_of_wall(grid: RoomGrid, from: Vector2, to: Vector2) -> Vector2:
	if grid.wall_hit(from, to) < 0.0:
		return to
	var stop: Vector2 = grid.clip_to_walls(from, to)
	return from + (stop - from).limit_length(maxf(from.distance_to(stop) - WALL_GAP, 0.0))


## The hand of the actor `holder`, which its cuts come from. A body close under a wall has its hand in it, and
## nothing is struck from in there: then where its staff reaches from its feet before the wall (`aim_origin`).
func _hand_of(holder: int) -> Vector2:
	var hand: Vector2 = kit.aim_pivot(holder)
	var tip: Vector2 = kit.aim_origin(holder)
	if not hand.is_finite():
		return tip
	var grid: RoomGrid = kit.projectiles.grid()
	return tip if _walled(grid, hand) and tip.is_finite() and not _walled(grid, tip) else hand


## Puts burst `at` where its caster holds it now: the hand of its body, turned with its aim (one with no
## aim any more, down or gone, ends it quietly), or the shot that cast it while that flies.
func _follow(at: int) -> void:
	var caster: int = _fr_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _fr_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_fr_origin[at] = _hand_of(holder)
			var aim: Vector2 = kit.aim_dir(holder)
			if _fr_follows[at] != 0 and aim.is_finite() and not aim.is_zero_approx():
				_fr_dir[at] = DMath.rotated(aim.normalized(), _fr_turn[at])
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _fr_caster_seq[at]:
			_fr_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_fr_caster[at] = SpellRuntime.CASTER_POINT


## The cut burst `at` is on strikes every body on its line (as thick as its `radius`) that its hand has a
## clear way to, outward from the hand: those this burst had not struck with its whole hit, the others
## with its damage alone.
func _strike(at: int) -> void:
	var spell: CompiledSpell = _fr_spell[at]
	var tag: int = _fr_tag[at]
	var actor: int = _fr_actor[at]
	var origin: Vector2 = _fr_origin[at]
	var source: Node = kit.spared(spell, _fr_source[at] if is_instance_valid(_fr_source[at]) else null)
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	# (A little past the patch: a cut is as thick at its ends.)
	var found: int = projectiles.sweep(actor, origin, _fr_dir[at], 1, -PI * 0.5, PI * 0.5, spell.ray_length + spell.radius, SpellRuntime.LOW_HITS, source)
	if found == 0:
		return
	# Lists of this cut's own: what its hits set off may cut again before it is done.
	var struck: Array = _fr_struck[at]
	var nodes: Array[Node] = []
	var points: PackedVector2Array = PackedVector2Array()
	var heads: PackedVector2Array = PackedVector2Array()
	var again: Array[Node] = []
	var again_points: PackedVector2Array = PackedVector2Array()
	var again_heads: PackedVector2Array = PackedVector2Array()
	for i in found:
		var node: Node = projectiles.sweep_nodes[i]
		if not _on_line(at, node):
			continue
		if struck.has(node):
			again.append(node)
			again_points.append(projectiles.sweep_points[i])
			again_heads.append(projectiles.sweep_heads[i])
		else:
			nodes.append(node)
			points.append(projectiles.sweep_points[i])
			heads.append(projectiles.sweep_heads[i])
	var born: int = _fr_born[at]
	var echoed: bool = _fr_echo[at] != 0
	var bare: HitProfile = spell.echo_bare_hit if echoed else spell.bare_hit
	var chain: int = _fr_chain[at]
	var prev: int = _fr_prev[at]
	if not nodes.is_empty():
		kit.strike_bodies(spell, tag, actor, nodes, points, heads, nodes.size(), struck, origin, chain, prev, spell.echo_hit if echoed else null)
	# (A heal is the cast's one gift: its later cuts have nothing to give.)
	if not again.is_empty() and bare != null and bare.damage > 0.0 and _still(at, born):
		kit.strike_bodies(spell, tag, actor, again, again_points, again_heads, again.size(), [], origin, chain, prev, bare)


## Whether the body `node` lies on the line of the cut burst `at` is on, as thick as its `radius`.
func _on_line(at: int, node: Node) -> bool:
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	var centre: Vector2 = projectiles.target_centre(node)
	if not centre.is_finite():
		return false
	var half: Vector2 = projectiles.target_half(node)
	var way: Vector2 = _fr_to[at] - _fr_from[at]
	var share: float = HitShape.along(_fr_from[at], way, way.length_squared(), centre, half)
	return HitShape.gap(_fr_from[at] + way * share - centre, half) <= _fr_spell[at].radius + projectiles.target_round(node)


## Burst `at` guards the patch as it cuts: the shots of other teams there are deflected outward from the hand
## (`deflect`), else stopped while its shield has charges (melee I3), as a swing's.
func _guard(at: int) -> void:
	var spell: CompiledSpell = _fr_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _fr_shield[at] <= 0:
		return
	var origin: Vector2 = _fr_origin[at]
	var found: int = kit.projectiles.shots_in_wedge(_fr_actor[at], origin, _fr_dir[at], 1, -GUARD_HALF, GUARD_HALF, spell.ray_length, GUARD_AHEAD)
	_fr_shield[at] = kit.guard(found, _fr_actor[at], _fr_tag[at], deflects, _fr_shield[at], origin, Vector2.INF, id())


## Burst `at` is over. With `finished` (its span done), its `blast` and `on expire` payload happen in the
## middle of its patch (short of a wall), its payload along its aim. One ended early (a rebuild, its
## wizard down) ends quietly.
func _end(at: int, finished: bool) -> void:
	if _fr_on[at] == 0:
		return
	var spell: CompiledSpell = _fr_spell[at]
	var tag: int = _fr_tag[at]
	var actor: int = _fr_actor[at]
	var end: Vector2 = middle_of(at)
	var dir: Vector2 = _fr_dir[at]
	_fr_on[at] = 0
	_fr_spell[at] = null
	_fr_source[at] = null
	_fr_struck[at] = []
	if finished and spell != null:
		kit.land(spell, tag, actor, end)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, end, dir, null)
	kit.shot_ended(tag)


## The middle of burst `at`'s patch now, short of a wall.
func middle_of(at: int) -> Vector2:
	if _fr_spell[at] == null:
		return _fr_origin[at]
	return _short_of_wall(kit.projectiles.grid(), _fr_origin[at], _fr_origin[at] + _fr_dir[at] * patch_ahead(_fr_spell[at]))


## The middle of the patch of row `at` now, while it is the burst born `born` (a live carrier's place, for
## its timer and `on hurt` payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return middle_of(at) if at >= 0 and at < _fr_on.size() and _fr_on[at] != 0 and _fr_born[at] == born else Vector2.INF


## Makes room for `size` rows (the new ones off, each with its own struck list).
func _grow(size: int) -> void:
	var old: int = _fr_on.size()
	_fr_on.resize(size)
	_fr_born.resize(size)
	_fr_spell.resize(size)
	_fr_source.resize(size)
	_fr_tag.resize(size)
	_fr_actor.resize(size)
	_fr_caster.resize(size)
	_fr_caster_seq.resize(size)
	_fr_origin.resize(size)
	_fr_dir.resize(size)
	_fr_follows.resize(size)
	_fr_turn.resize(size)
	_fr_age.resize(size)
	_fr_wind.resize(size)
	_fr_life.resize(size)
	_fr_cut.resize(size)
	_fr_from.resize(size)
	_fr_to.resize(size)
	_fr_chain.resize(size)
	_fr_prev.resize(size)
	_fr_echo.resize(size)
	_fr_shield.resize(size)
	for i in range(old, size):
		_fr_struck.append([])


## Ends the bursts of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _fr_on.size():
		if _fr_on[at] != 0 and _fr_tag[at] == tag:
			_end(at, false)


## Every burst gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_fr_on.fill(0)
	_fr_spell.fill(null)
	_fr_source.fill(null)
	for at in _fr_struck.size():
		_fr_struck[at] = []


## The bursts of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _fr_on.size():
		if _fr_on[at] != 0 and _fr_actor[at] == actor:
			_end(at, false)


func in_hand(actor: int) -> bool:
	for at in _fr_on.size():
		if _fr_on[at] != 0 and _fr_actor[at] == actor:
			return true
	return false


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_fr_on, _fr_actor, _fr_born)


## Runs every live burst on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _fr_next_born
	for at in _fr_on.size():
		if _fr_on[at] != 0 and _fr_born[at] < first_new:
			kit.cast_as(_fr_caster[at], _fr_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live burst no staff holds: its hand where the burst is held, winding up and cutting with it;
## and an echo for each other of a cast its staff plays one of (a Double's other, a +2's).
func add_stand_ins(view: StandInView) -> void:
	for at in _fr_on.size():
		if _fr_on[at] == 0:
			continue
		var side: int = StaffPoses.up_side(_fr_dir[at])
		if Carrier.stood_in(_fr_caster[at], _fr_actor[at]):
			view.fill(view.add(_fr_born[at]), poses, _fr_spell[at], _fr_age[at], _fr_wind[at], _fr_dir[at], side, _fr_actor[at], _fr_origin[at], Vector2.INF, SpellRuntime.body_of(_fr_caster[at], _fr_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _fr_caster[at], _fr_on, _fr_born, _fr_tag, _fr_actor, _fr_age, _fr_dir)
			if rank >= 0:
				Carrier.add_echo(view, poses, _fr_spell[at], _fr_actor[at], _fr_born[at], rank, _fr_age[at], _fr_wind[at], _fr_life[at], _fr_dir[at], _fr_dir[at], side, _fr_origin[at], Vector2.INF)


## What a viewer may know of its cuts now, into `view` (Feel's trails, through `SpellsView.cuts`), its own
## columns cleared and filled (`SwingView.hold_own` first): a row for the cut each live burst is on: its
## `origin` where that begins, its `dir` along it and its reach how long it is, its `side` 1, its time from its
## beat on, and its `born` the burst's times CUTS plus the cut, so each cut is a trail of its own.
func read_view(view: SwingView) -> void:
	view.rows = 0
	for at in _fr_on.size():
		if _fr_on[at] == 0 or _fr_cut[at] < 0:
			continue
		var way: Vector2 = _fr_to[at] - _fr_from[at]
		var length: float = way.length()
		if length < 1.0:
			# Against a wall: no line to draw.
			continue
		var beat: float = _fr_life[at] / float(CUTS)
		var row: int = view.rows
		view.rows += 1
		if view.on.size() < view.rows:
			view.hold(maxi(view.rows, view.on.size() * 2))
			view.rows = row + 1
		if view.far.size() < view.on.size():
			view.far.resize(view.on.size())
		view.on[row] = 1
		view.born[row] = _fr_born[at] * CUTS + _fr_cut[at]
		view.actor[row] = _fr_actor[at]
		view.tag[row] = _fr_tag[at]
		view.origin[row] = _fr_from[at]
		view.dir[row] = way / length
		view.side[row] = 1
		view.turned[row] = 0.0
		view.age[row] = _fr_age[at]
		view.wind[row] = _fr_wind[at] + beat * float(_fr_cut[at])
		view.life[row] = beat
		view.spell[row] = _fr_spell[at]
		view.far[row] = length / maxf(_fr_spell[at].ray_length, 1.0)


## Live bursts over every caster, and of row `at`: whether it is on, the cut it is on (-1 before the
## first), that one's ends, its way and its span, for tests.
func burst_count() -> int:
	return _fr_on.count(1)


func burst_slots() -> int:
	return _fr_on.size()


func burst_on(at: int) -> bool:
	return at >= 0 and at < _fr_on.size() and _fr_on[at] != 0


func cut_of(at: int) -> int:
	return _fr_cut[at]


func cut_from(at: int) -> Vector2:
	return _fr_from[at]


func cut_to(at: int) -> Vector2:
	return _fr_to[at]


func burst_dir(at: int) -> Vector2:
	return _fr_dir[at]


func burst_span(at: int) -> float:
	return _fr_life[at]


## A burst of its own along `heading` (scattered off the aim by the staff's spread, as a swing is),
## cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
