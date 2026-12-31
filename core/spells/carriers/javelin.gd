class_name CarrierJavelin
extends Carrier
## Melee: the staff draws back and becomes a spear (its card's `staff_form`), then strikes along the
## aim: one thrust that pierces every body on a narrow line `ray_length` long (short of a wall), and
## drives the last body on it, the farthest, back hard (a stronger push, nothing else: the
## owner, 2026-12-16, left the wall pin out). The owner, 2026-12-16: "The staff becomes a
## spear: a quick lunge forward that pierces a narrow line and knocks back the last body hit,
## pinning it on a wall."
##
## In a wizard's hands it is a stab (the owner, 2026-12-31: "Today's. But more like a stab, that stabs
## everything from the player to the top point"; `_stab`): its point runs out from the hand's own
## reach to the line's end in STAB_SECONDS, and strikes every body in a lane as wide at the hand as at
## the point (`_find_lane`), each once, as the point comes to it, near to far. A foe's
## (`CompiledSpell.foe`) strikes its whole line at once as it lunges (`_lunge`), a wedge that narrows
## to its hand (`_find_line`): the hit its warnings were made for.
##
## Its rows: the live thrusts, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`, `clear`), as a slam's. Its strikes go
## through the runtime as rays (`CarrierKit.strike_bodies`), so its cards, payloads and chains work
## as a shot's do. Its look is the staff's: the spear its animation grows (its `land` keys put the
## spear's point on the point it strikes, `strikes_point`), and its card's cues. A wizard stays where they are and
## the spear shoots out from them, as long as its reach (the owner, 2026-12-31: "Yes, full length";
## `grip_at`); a foe lunges to the line's end with its spear.
##
## Its numbers are its own, here, not in `SpellLimits`: the line's least half-width and how much
## harder the last body is driven.


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_jv_source", &"_jv_struck"]
## Not state: scratch a strike fills and empties at once (the bodies on its line, sorted).
const DERIVED: Array[StringName] = [&"_line_nodes", &"_line_points", &"_line_heads", &"_line_along", &"_last_nodes", &"_last_points", &"_last_heads", &"_struck"]

## The rows it starts with; more when every one is on.
const ROWS_START: int = 4
## The last body on the line is driven this many times as hard as the others: its card's
## `knockback`, 150, makes 300 px/s, so it slides about 38 px, three bodies' widths, before Combat's
## knockback decay stops it, where a pierced one slides 9 (a plain push: no new mechanic).
const LAST_KNOCK: float = 2.0
## The line's half-width at its end never narrower than this (pixels): a body's hit shape reaches
## into it too, so a thrust aimed at a body's edge still finds it.
const LINE_HALF_MIN: float = 2.0
## How long a wizard's stab takes to run out (seconds): the shortest strike any staff plays, so it is
## the same however fast its staff casts, and the rest of its strike it holds, its point out.
const STAB_SECONDS: float = StaffPoses.STRIKE_LEAST
## The share of its reach its point is at as it leaves, and never nearer: a little ahead of where the
## spear drawn back has it, so its wind-up's blow (`strike_point`) and the stab go only forward.
const STAB_FROM: float = 0.4
## Where a wizard's grip is drawn as they stab (pixels along the aim from the hand): drawn back as the
## point sets off, and leaning a little into the stab once it is all the way out.
const GRIP_BACK: float = 9.0
const GRIP_LEAN: float = 4.0
## The scratch's first size (grown when a line finds more).
const LINE_START: int = 8

## The live thrusts: for each, the hand it is held by and the aim locked at the cast, how long it has
## run and its wind-up, where its point reached (INF before the lunge), its shield charges for shots
## on its line, and what it hit with. As a slam's rows.
var _jv_on: PackedByteArray = PackedByteArray()
var _jv_born: PackedInt64Array = PackedInt64Array()
var _jv_next_born: int = 0
var _jv_spell: Array[CompiledSpell] = []
var _jv_source: Array[Node] = []
var _jv_tag: PackedInt64Array = PackedInt64Array()
var _jv_actor: PackedInt32Array = PackedInt32Array()
var _jv_caster: PackedInt32Array = PackedInt32Array()
var _jv_caster_seq: PackedInt64Array = PackedInt64Array()
var _jv_origin: PackedVector2Array = PackedVector2Array()
var _jv_dir: PackedVector2Array = PackedVector2Array()
var _jv_point: PackedVector2Array = PackedVector2Array()
var _jv_age: PackedFloat32Array = PackedFloat32Array()
var _jv_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its strike lasts: its `lifetime`, shorter when its staff casts again before its animation
## is over (`StaffPoses.leave_rates`: its strike faster only when its animation's after keys cannot fit alone).
var _jv_life: PackedFloat32Array = PackedFloat32Array()
var _jv_chain: PackedInt32Array = PackedInt32Array()
var _jv_prev: PackedInt64Array = PackedInt64Array()
var _jv_hit: Array[HitProfile] = []
var _jv_shield: PackedInt32Array = PackedInt32Array()
## Whether its point is all the way out (a foe's is as it lunges), and the bodies a wizard's stab has
## struck, not struck by it again (a list a row, a new one each stab).
var _jv_out: PackedByteArray = PackedByteArray()
var _jv_struck: Array[Array] = []

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null

## Scratch: the bodies a strike's line found, where and along which way it struck each, and how far
## along the line; the last one's, apart.
var _line_nodes: Array[Node] = []
var _line_points: PackedVector2Array = PackedVector2Array()
var _line_heads: PackedVector2Array = PackedVector2Array()
var _line_along: PackedFloat32Array = PackedFloat32Array()
var _last_nodes: Array[Node] = [null]
var _last_points: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
var _last_heads: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
## The bodies one lunge has struck (each once), emptied after it.
var _struck: Array = []


func id() -> StringName:
	return &"javelin"


## What draws its look: no look of its own (the staff's spear and its card's cues).
func look_drawer() -> int:
	return LOOK_NONE


## The thrusts of the runtime `spells` (its bound `javelin` carrier, `Spells.carrier`), for what
## reads its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierJavelin:
	return spells.carrier(&"javelin") as CarrierJavelin


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.GUARD | CarrierTraits.ATTACHED


## Its reach, its thrusts and their spread: each thrust is scattered off its line by the staff's
## spread, so a card that narrows it (Sniper) steadies them.
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func strikes_point() -> bool:
	return true


## Where its staff's wind-up lands its point: a foe's lunge at its line's end, a wizard's stab where it
## sets off from (`_stab` moves it on from there).
func strike_point(spell: CompiledSpell, aim: Vector2) -> Vector2:
	return aim * spell.ray_length * (1.0 if spell.foe else STAB_FROM)


## A wizard's grip stays at the hand, going from GRIP_BACK behind it to GRIP_LEAN ahead of it as the
## point runs out (short of a wall, only as far as it gets). A foe's goes with its spear, as its
## warnings were made for.
func grip_at(spell: CompiledSpell, point: Vector2) -> Vector2:
	if spell.foe or not point.is_finite() or point.is_zero_approx():
		return Vector2.INF
	var share: float = clampf(inverse_lerp(STAB_FROM, 1.0, point.length() / spell.ray_length), 0.0, 1.0)
	return point.normalized() * lerpf(-GRIP_BACK, GRIP_LEAN, share)


func step_order() -> int:
	return 5


func required_fields() -> Dictionary:
	return {
		"ray_length": "A javelin needs a `ray_length` (how far its thrust reaches) above 0.",
	}


func hit_kind() -> StringName:
	return &"swing"


## A stab does not stop at the first body it goes through: its caster's stop is its end cue's, its
## point out.
func runs_through() -> bool:
	return true


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## A javelin's size is its thrust's reach too: a bigger spear (drawn as many times its size,
## `StaffSpear`) lands its point as many times further out, where its line strikes to. Its caster's
## body is drawn where a plain one's is: the spear is drawn longer to reach there
## (`StaffForms.weapon_tip`; the owner, 2026-12-18), so its line is the spear drawn.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow(ROWS_START)
	_grow_line(LINE_START)


## A thrust: it leaves once its cast has wound up (the staff drawing back into a spear,
## `Spells._wind_pose`; one no staff holds, a point's or a shot's, winds up on its own after it
## leaves, played by its stand-in: `add_stand_ins`), held by its caster as a slam is, with the aim
## locked now; then it lunges: its line strikes (`_stab`, a foe's `_lunge`) and it holds the thrust for its
## `lifetime`, its shield or deflect working on the shots on its line, and ends with its `blast`
## and `on expire` at its point. Returns false when it could not start (no direction). `caster` and
## `caster_seq` are who casts it (`Spells._caster`), `echoed` whether it is an echo's firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _jv_on.find(0)
	if at < 0:
		at = _jv_on.size()
		_grow(at * 2)
	_jv_on[at] = 1
	_jv_born[at] = _jv_next_born
	_jv_next_born += 1
	_jv_spell[at] = spell
	_jv_source[at] = source
	_jv_tag[at] = tag
	_jv_actor[at] = actor
	_jv_caster[at] = caster
	_jv_caster_seq[at] = caster_seq
	_jv_origin[at] = origin
	_jv_dir[at] = heading.normalized()
	_jv_point[at] = Vector2.INF
	_jv_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it lunges now.
	_jv_wind[at] = 0.0
	_jv_life[at] = maxf(spell.lifetime, 0.001)
	_jv_chain[at] = chain
	_jv_prev[at] = prev
	_jv_hit[at] = spell.echo_hit if echoed else null
	_jv_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_jv_out[at] = 0
	_jv_struck[at] = []
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_jv_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		# No staff winds it up (a point's or a shot's: a Penta copy, a payload; or a body not the
		# actor's own, a totem's): it does on its own, and its stand-in plays it (`add_stand_ins`).
		_jv_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_jv_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own body plays it: every one of its cast strikes at its animation's pace
		# (`StaffPoses.leave_rates`).
		var rates: Vector2 = poses.leave_rates(actor, spell, _jv_life[at], true)
		_jv_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _jv_wind[at], _jv_life[at], _jv_dir[at], StaffPoses.up_side(_jv_dir[at]), true, rates.y)
	kit.shot_started(tag)
	_step_row(at, 0.0)
	return true


## Runs thrust `at` on by `delta`: held by its caster through its wind-up (a wizard's stab until its
## point is out), then its lunge and hold.
func _step_row(at: int, delta: float) -> void:
	_jv_age[at] += delta
	var spell: CompiledSpell = _jv_spell[at]
	var tag: int = _jv_tag[at]
	if _jv_out[at] == 0:
		_follow(at)
		if _jv_on[at] == 0 or _jv_age[at] < _jv_wind[at]:
			return
		if spell.foe:
			_lunge(at)
		else:
			_stab(at)
		if _jv_on[at] == 0 or _jv_spell[at] != spell or _jv_tag[at] != tag:
			return
	_guard(at)
	if _jv_on[at] == 0 or _jv_spell[at] != spell or _jv_tag[at] != tag:
		return
	if _jv_age[at] - _jv_wind[at] >= _jv_life[at]:
		_end(at, true)


## Puts thrust `at` where its caster holds it now, until its point is out (as a slam's `_slam_follow`).
func _follow(at: int) -> void:
	var caster: int = _jv_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _jv_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_jv_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _jv_caster_seq[at]:
			_jv_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_jv_caster[at] = SpellRuntime.CASTER_POINT


## The stab of thrust `at` now: its point is as far along the aim as it has run (`_stab_share`;
## short of a wall), and every body of its lane its point has come to that it has not struck yet is
## struck, the farthest of the lane with the driving hit. Its lane is told as it begins (its card's
## `shown_cue`, from the hand), its point as it is out (its `end_cue`).
func _stab(at: int) -> void:
	var spell: CompiledSpell = _jv_spell[at]
	var origin: Vector2 = _jv_origin[at]
	var dir: Vector2 = _jv_dir[at]
	var end: Vector2 = kit.projectiles.grid().clip_to_walls(origin, origin + dir * spell.ray_length)
	var length: float = origin.distance_to(end)
	var share: float = _stab_share(at)
	var reached: float = minf(spell.ray_length * maxf(share, STAB_FROM), length)
	var begins: bool = not _jv_point[at].is_finite()
	_jv_point[at] = origin + dir * reached if reached < length else end
	if SpellRuntime.body_of(_jv_caster[at], _jv_actor[at]) == _jv_actor[at]:
		poses.land_at(_jv_tag[at], _jv_point[at] - origin, dir)
	if begins and kit.events != null:
		kit.events.carrier_shown.emit(_jv_actor[at], spell.carrier_card_id, origin, dir, length, spell.tint, spell.look)
	if share >= 1.0:
		_jv_out[at] = 1
		_tell_point(at)
	if length <= 0.0:
		return
	if share >= 1.0:
		# The round solid shots at its end (a bell), as a foe's line strikes them; its bodies are the lane's.
		_find_line(at, length)
	var found: int = _find_lane(at, length)
	_strike_found(at, found, reached if share < 1.0 else INF, _jv_struck[at])


## How far thrust `at`'s point has run out, 0 as it leaves to 1 all the way.
func _stab_share(at: int) -> float:
	var into: float = _jv_age[at] - _jv_wind[at]
	return 1.0 if into >= STAB_SECONDS - 0.001 else maxf(into / STAB_SECONDS, 0.0)


## Tells the looks where thrust `at`'s point is, all the way out: its card's end cue, along its aim.
func _tell_point(at: int) -> void:
	var spell: CompiledSpell = _jv_spell[at]
	if kit.events != null:
		kit.events.carrier_ended.emit(_jv_actor[at], spell.carrier_card_id, _jv_point[at], _jv_dir[at], spell.radius, spell.tint, spell.look)


## A foe's lunge of thrust `at`: its point reaches `ray_length` along the aim (short of a wall), every
## body on the line between is struck at once, outward along it, and the last of them, the
## farthest, with the driving hit (`_driving`). Its looks are told where its point is.
func _lunge(at: int) -> void:
	var spell: CompiledSpell = _jv_spell[at]
	var tag: int = _jv_tag[at]
	var actor: int = _jv_actor[at]
	var origin: Vector2 = _jv_origin[at]
	var dir: Vector2 = _jv_dir[at]
	var point: Vector2 = kit.projectiles.grid().clip_to_walls(origin, origin + dir * spell.ray_length)
	_jv_point[at] = point
	_jv_out[at] = 1
	if SpellRuntime.body_of(_jv_caster[at], actor) == actor:
		poses.land_at(tag, point - origin, dir)
	_tell_point(at)
	var length: float = origin.distance_to(point)
	if length > 0.0:
		_strike_found(at, _find_line(at, length), INF, _struck)


## Thrust `at` strikes the first `found` bodies of the scratch no further than `reached` along its line
## that are not in `struck` yet (it adds them), outward along it: the others first, then the last of
## all `found`, the farthest, with the driving hit (`_driving`) once it is reached.
func _strike_found(at: int, found: int, reached: float, struck: Array) -> void:
	if found == 0:
		return
	var spell: CompiledSpell = _jv_spell[at]
	var tag: int = _jv_tag[at]
	var actor: int = _jv_actor[at]
	var origin: Vector2 = _jv_origin[at]
	var last: int = 0
	for i in found:
		if _line_along[i] > _line_along[last]:
			last = i
	var last_reached: bool = _line_along[last] <= reached
	# Kept here too: a strike may fire a payload that lunges another thrust at once, which uses the
	# same scratch.
	var last_node: Node = _line_nodes[last]
	var last_point: Vector2 = _line_points[last]
	var last_head: Vector2 = _line_heads[last]
	_line_nodes[last] = _line_nodes[found - 1]
	_line_points[last] = _line_points[found - 1]
	_line_heads[last] = _line_heads[found - 1]
	_line_along[last] = _line_along[found - 1]
	var others: int = 0
	for i in found - 1:
		if _line_along[i] <= reached:
			_line_nodes[others] = _line_nodes[i]
			_line_points[others] = _line_points[i]
			_line_heads[others] = _line_heads[i]
			others += 1
	var with: HitProfile = _jv_hit[at]
	if others > 0:
		kit.strike_bodies(spell, tag, actor, _line_nodes, _line_points, _line_heads, others, struck, origin, _jv_chain[at], _jv_prev[at], with)
	if _jv_on[at] == 0 or _jv_spell[at] != spell or _jv_tag[at] != tag:
		_clear_line(found)
		return
	if not last_reached or not is_instance_valid(last_node):
		_clear_line(found)
		return
	_last_nodes[0] = last_node
	_last_points[0] = last_point
	_last_heads[0] = last_head
	kit.strike_bodies(spell, tag, actor, _last_nodes, _last_points, _last_heads, 1, struck, origin, _jv_chain[at], _jv_prev[at], _driving(spell, with))
	_clear_line(found)


## The bodies in the lane of a wizard's stab `at`, `length` pixels from its hand: as wide all along (its
## card's `radius` either side, at least LINE_HALF_MIN: wider than the spear drawn), from the hand to
## the point, its corners round; a body's hit shape reaching into it, with no wall between. Copied into
## the scratch, each struck where the spear goes into it, with how far along the lane its middle is.
## Returns how many.
func _find_lane(at: int, length: float) -> int:
	var origin: Vector2 = _jv_origin[at]
	var dir: Vector2 = _jv_dir[at]
	var half: float = maxf(_jv_spell[at].radius, LINE_HALF_MIN)
	var inset: float = minf(half, length * 0.5)
	var from: Vector2 = origin + dir * inset
	var path: Vector2 = dir * (length - inset * 2.0)
	var near: int = kit.projectiles.sweep(_jv_actor[at], origin, dir, 1, 0.0, TAU, length, SpellRuntime.LOW_HITS, _spared(at), true, 0.0, false)
	if near > _line_nodes.size():
		_grow_line(near)
	var found: int = 0
	for i in near:
		var node: Node = kit.projectiles.sweep_nodes[i]
		var centre: Vector2 = kit.projectiles.target_centre(node)
		var box: Vector2 = kit.projectiles.target_half(node)
		var on: Vector2 = from + path * HitShape.along(from, path, path.length_squared(), centre, box)
		if HitShape.gap(on - centre, box) > half + kit.projectiles.target_round(node):
			continue
		var along: float = (centre - origin).dot(dir)
		_line_nodes[found] = node
		# Where the spear goes in, so Combat pushes it on along the stab (from there to its middle).
		_line_points[found] = origin + dir * clampf(along - HitShape.reach_toward(box, kit.projectiles.target_round(node), dir), 0.0, length)
		_line_heads[found] = dir
		_line_along[found] = along
		found += 1
	return found


## The body thrust `at` spares: the one it is held by (`CarrierKit.spared`).
func _spared(at: int) -> Node:
	return kit.spared(_jv_spell[at], _jv_source[at] if is_instance_valid(_jv_source[at]) else null)


## The bodies on thrust `at`'s line, `length` pixels from its hand: a narrow wedge round the aim
## (its card's `radius` across at the line's end, at least LINE_HALF_MIN; a body's hit shape reaching
## into it, with no wall between), copied into the scratch with how far along the line each is.
## Returns how many. The body that thrusts is spared (`CarrierKit.spared`). Being a wedge, it is
## narrower near the hand, where a body's own hit shape is what it meets.
func _find_line(at: int, length: float) -> int:
	var spell: CompiledSpell = _jv_spell[at]
	var half: float = DMath.atan2(maxf(spell.radius, LINE_HALF_MIN), length)
	var found: int = kit.projectiles.sweep(_jv_actor[at], _jv_origin[at], _jv_dir[at], 1, -half, half, length, SpellRuntime.LOW_HITS, _spared(at))
	if found > _line_nodes.size():
		_grow_line(found)
	for i in found:
		_line_nodes[i] = kit.projectiles.sweep_nodes[i]
		_line_points[i] = kit.projectiles.sweep_points[i]
		_line_heads[i] = _jv_dir[at]
		_line_along[i] = (_line_points[i] - _jv_origin[at]).dot(_jv_dir[at])
	return found


## The hit the last body on the line takes: `with` (its spell's own when null) driving LAST_KNOCK
## times as hard. A copy: the shared one is never written.
static func _driving(spell: CompiledSpell, with: HitProfile) -> HitProfile:
	var base: HitProfile = with if with != null else spell.hit
	if base == null:
		return null
	var made: HitProfile = base.copy()
	made.knockback = base.knockback * LAST_KNOCK
	return made


## The scratch's first `count` bodies let go.
func _clear_line(count: int) -> void:
	for i in mini(count, _line_nodes.size()):
		_line_nodes[i] = null
	_last_nodes[0] = null
	_struck.clear()


## The shots of other teams on thrust `at`'s line while it holds its thrust: deflected off it
## (`deflect`), else stopped while its shield has charges (melee I3).
func _guard(at: int) -> void:
	var spell: CompiledSpell = _jv_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _jv_shield[at] <= 0:
		return
	var found: int = kit.projectiles.shots_on_segment(_jv_actor[at], _jv_origin[at], _jv_point[at], maxf(spell.radius, LINE_HALF_MIN))
	_jv_shield[at] = kit.guard(found, _jv_actor[at], _jv_tag[at], deflects, _jv_shield[at], _jv_origin[at], _jv_point[at], id())


## Thrust `at` is over. With `finished` (its hold is done), its `blast` and `on expire` payload
## happen at its point, the payload along its aim; one ended early ends quietly.
func _end(at: int, finished: bool) -> void:
	if _jv_on[at] == 0:
		return
	_jv_on[at] = 0
	var spell: CompiledSpell = _jv_spell[at]
	var tag: int = _jv_tag[at]
	var actor: int = _jv_actor[at]
	var point: Vector2 = _jv_point[at]
	_jv_spell[at] = null
	_jv_source[at] = null
	_jv_hit[at] = null
	_jv_struck[at] = []
	if finished and spell != null and point.is_finite():
		kit.land(spell, tag, actor, point)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, point, _jv_dir[at], null)
	kit.shot_ended(tag)


## Makes room for `size` rows (the new ones off).
func _grow(size: int) -> void:
	_jv_on.resize(size)
	_jv_born.resize(size)
	_jv_spell.resize(size)
	_jv_source.resize(size)
	_jv_tag.resize(size)
	_jv_actor.resize(size)
	_jv_caster.resize(size)
	_jv_caster_seq.resize(size)
	_jv_origin.resize(size)
	_jv_dir.resize(size)
	_jv_point.resize(size)
	_jv_age.resize(size)
	_jv_wind.resize(size)
	_jv_life.resize(size)
	_jv_chain.resize(size)
	_jv_prev.resize(size)
	_jv_hit.resize(size)
	_jv_shield.resize(size)
	_jv_out.resize(size)
	while _jv_struck.size() < size:
		_jv_struck.append([])


## Makes room for `size` bodies on a line in the scratch.
func _grow_line(size: int) -> void:
	_line_nodes.resize(size)
	_line_points.resize(size)
	_line_heads.resize(size)
	_line_along.resize(size)


## Ends the thrusts of `tag` quietly (a revoked build).
func end_of(tag: int) -> void:
	for at in _jv_on.size():
		if _jv_on[at] != 0 and _jv_tag[at] == tag:
			_end(at, false)


## Every thrust gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_jv_on.fill(0)
	_jv_spell.fill(null)
	_jv_source.fill(null)
	_jv_hit.fill(null)
	for at in _jv_struck.size():
		_jv_struck[at] = []


func in_hand(actor: int) -> bool:
	for at in _jv_on.size():
		if _jv_on[at] != 0 and _jv_actor[at] == actor:
			return true
	return false


## The thrusts of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _jv_on.size():
		if _jv_on[at] != 0 and _jv_actor[at] == actor:
			_end(at, false)


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_jv_on, _jv_actor, _jv_born)


## Runs every live thrust on by `delta` (one started meanwhile, by a payload, waits for the next;
## one a staff holds lunges as it starts, its wind-up spent before it left).
func step(delta: float) -> void:
	var first_new: int = _jv_next_born
	for at in _jv_on.size():
		if _jv_on[at] != 0 and _jv_born[at] < first_new:
			kit.cast_as(_jv_caster[at], _jv_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live thrust no staff holds: its hand where the thrust is held, drawing its
## spear back through the thrust's own wind-up and lunging it to its point (before it lunges: where
## it would now, short of a wall). An echo of a spear for each other thrust of a cast its staff plays
## one of (`Carrier.echo_rank`: Plus Two's others, or a Double's beside another carrier), on its own line.
func add_stand_ins(view: StandInView) -> void:
	for at in _jv_on.size():
		if _jv_on[at] == 0:
			continue
		var spell: CompiledSpell = _jv_spell[at]
		var hand: Vector2 = _jv_origin[at]
		var point: Vector2 = _jv_point[at]
		if not point.is_finite():
			point = kit.projectiles.grid().clip_to_walls(hand, hand + strike_point(spell, _jv_dir[at]))
		var side: int = StaffPoses.up_side(_jv_dir[at])
		if Carrier.stood_in(_jv_caster[at], _jv_actor[at]):
			view.fill(view.add(_jv_born[at]), poses, spell, _jv_age[at], _jv_wind[at], _jv_dir[at], side, _jv_actor[at], hand, point - hand, SpellRuntime.body_of(_jv_caster[at], _jv_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _jv_caster[at], _jv_on, _jv_born, _jv_tag, _jv_actor, _jv_age, _jv_dir)
			if rank >= 0:
				Carrier.add_echo(view, poses, spell, _jv_actor[at], _jv_born[at], rank, _jv_age[at], _jv_wind[at], _jv_life[at], _jv_dir[at], _jv_dir[at], side, hand, point - hand)


## Live thrusts over every caster, and whether row `at` is one, for tests.
func thrust_count() -> int:
	return _jv_on.count(1)


func thrust_on(at: int) -> bool:
	return at >= 0 and at < _jv_on.size() and _jv_on[at] != 0


## Where thrust `at`'s point reached (INF while it winds up).
func thrust_point(at: int) -> Vector2:
	return _jv_point[at]


## A thrust of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
