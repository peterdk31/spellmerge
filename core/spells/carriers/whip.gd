class_name CarrierWhip
extends Carrier
## Melee: the staff uncoils into a long lash (its card's `staff_form` "whip"), then cracks it along
## the aim: a thin line `ray_length` long (short of a wall) that strikes the first body on it, at
## once, and pulls that body toward its caster. The owner, 2026-12-16: "The staff uncoils into a long
## lash: a thin, far-reaching crack that pulls the struck enemy toward you."
##
## The pull is the hit's own push turned toward the caster (the body is struck from its hit
## shape's far edge, so Combat pushes it back along the lash), no mechanic of its own: Combat slides the body
## as it slides any knocked body. The push is the card's `knockback` at the lash's whole reach and that share of it nearer (`_pulling`), so a
## body struck anywhere on it ends up near its caster, never past them: at the card's 440 px/s and
## Combat's knockback decay (1200 px/s²) an imp struck at 98 px is dragged to 27 px off, one at 84 to
## 33 and one at 48 to 34 (test_whip.gd; heavier bodies less). A body struck near its end, where it
## cracks, takes TIP_DAMAGE times the hit: it rewards keeping a foe at the lash's length.
##
## Its rows: the live lashes, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`, `clear`), as a javelin's. Its strike goes
## through the runtime as a ray (`CarrierKit.strike_bodies`), so its cards, payloads and chains work
## as a shot's do. Its look is the staff's: the lash its animation uncoils, and its card's cues (its
## crack where the lash struck).
##
## Its numbers are its own, here, not in `SpellLimits`.


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_wp_source"]
## Not state: scratch a strike fills and empties at once.
const DERIVED: Array[StringName] = [&"_hit_nodes", &"_hit_points", &"_hit_heads", &"_struck", &"_line_nodes", &"_line_points", &"_line_along", &"_line_middle"]

## The rows it starts with; more when every one is on.
const ROWS_START: int = 4
## The lash's half-width at its end never narrower than this (pixels): a body's hit shape reaches
## into it too, so a lash aimed at a body's edge still finds it.
const LINE_HALF_MIN: float = 2.0
## Where the crack is: a body struck at least this share of the lash's reach out takes TIP_DAMAGE
## times the hit (the last 40% of it: at the card's 96 px, from 58 px out).
const TIP_FROM: float = 0.6
## How much harder the crack hits than the rest of the lash.
const TIP_DAMAGE: float = 2.0
## How far past the struck body's middle (pixels, along the lash) it is struck from at least: its hit
## shape's far edge, never nearer than this, so the push Combat gives it (away from where it is
## struck, measured to its hurt circle's middle, which may sit a few pixels off its hit shape's) is
## back toward the hand. A hexed body, whose push Combat turns round, is pushed away instead.
const PULL_SIDE: float = 4.0
## How far in front of the hand (pixels, to its middle) a pulled body stops at the nearest: about a
## body's length. Its pull never throws it nearer, however hard it is struck (heavy, a gust: the
## hit's `knock_reach`), so it is never flung past its caster.
const PULL_STOP: float = 24.0

## The live lashes: for each, the hand it is held by and the aim locked at the cast, how long it has
## run and its wind-up, where it struck (INF before the crack), its shield charges for shots on its
## line, and what it hit with. As a javelin's rows.
var _wp_on: PackedByteArray = PackedByteArray()
var _wp_born: PackedInt64Array = PackedInt64Array()
var _wp_next_born: int = 0
var _wp_spell: Array[CompiledSpell] = []
var _wp_source: Array[Node] = []
var _wp_tag: PackedInt64Array = PackedInt64Array()
var _wp_actor: PackedInt32Array = PackedInt32Array()
var _wp_caster: PackedInt32Array = PackedInt32Array()
var _wp_caster_seq: PackedInt64Array = PackedInt64Array()
var _wp_origin: PackedVector2Array = PackedVector2Array()
var _wp_dir: PackedVector2Array = PackedVector2Array()
var _wp_point: PackedVector2Array = PackedVector2Array()
var _wp_age: PackedFloat32Array = PackedFloat32Array()
var _wp_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its strike lasts: its `lifetime`, shorter when its staff casts again before its animation
## is over (`StaffPoses.leave_rates`: its strike faster only when its animation's after keys cannot fit alone).
var _wp_life: PackedFloat32Array = PackedFloat32Array()
var _wp_chain: PackedInt32Array = PackedInt32Array()
var _wp_prev: PackedInt64Array = PackedInt64Array()
var _wp_hit: Array[HitProfile] = []
var _wp_shield: PackedInt32Array = PackedInt32Array()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null

## Scratch: the one body a crack strikes, where and which way (back toward the caster).
var _hit_nodes: Array[Node] = [null]
var _hit_points: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
var _hit_heads: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
## The bodies one crack has struck, emptied after it.
var _struck: Array = []
## The bodies on one crack's line it strikes, nearest first (its first, and one more for each
## pierce): each, where the lash met it, how far along the lash that is, and how far its middle is.
var _line_nodes: Array[Node] = []
var _line_points: PackedVector2Array = PackedVector2Array()
var _line_along: PackedFloat32Array = PackedFloat32Array()
var _line_middle: PackedVector2Array = PackedVector2Array()


func id() -> StringName:
	return &"whip"


## What draws its look: no look of its own (the staff's lash and its card's cues).
func look_drawer() -> int:
	return LOOK_NONE


## The lashes of the runtime `spells` (its bound `whip` carrier, `Spells.carrier`), for what reads
## its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierWhip:
	return spells.carrier(&"whip") as CarrierWhip


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.GUARD | CarrierTraits.ATTACHED


## With Spiral a wizard's lash is waves down a rope (`CarrierWhipWaves`; the owner, 2026-12-31). A foe's stays this one,
## and Spiral does nothing on it: its reach and its pull are what its fight is built on.
func with_cards(modifiers: Array[ModifierBase], foe: bool) -> Carrier:
	if not foe:
		for modifier in modifiers:
			if modifier.behaviour == ModifierBase.Behaviour.SPIRAL:
				return Carriers.of(&"whip_waves")
	return self


## Its reach, its shots and their spread: a thin lash must be aimed, so a card that narrows the
## staff's spread (Sniper) steadies it; and its pierce: each strikes one more body along its line.
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE


## Its blast throws with the usual push (more with heavy), not its lash's pull: a pull is no shove,
## and would fling the crowd round where it struck.
func blast_knockback(spell: CompiledSpell, _hit: HitProfile) -> float:
	return SpellLimits.KNOCKBACK * maxf(spell.behaviour(ModifierBase.Behaviour.HEAVY), 1.0)


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 5


func required_fields() -> Dictionary:
	return {
		"ray_length": "A whip needs a `ray_length` (how far its lash reaches) above 0.",
		"knockback": "A whip needs a `knockback` (how hard its lash pulls, at its whole reach) above 0.",
	}


func hit_kind() -> StringName:
	return &"swing"


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## A whip's size is its lash's reach too: a bigger one cracks as many times further out, and its
## lash is drawn out to there (`strike_point`).
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## Its lash's end, `ray_length` along the aim: what its staff animation draws its lash out to while
## it winds up (`StaffPoses.staff_land_point`, short of a wall), until its crack tells where it struck
## (`_show_reach`). Its animation has no `land`, so its staff is not moved there.
func strike_point(spell: CompiledSpell, aim: Vector2) -> Vector2:
	return aim * spell.ray_length


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow(ROWS_START)


## A lash: it leaves once its cast has wound up (the staff uncoiling into a lash,
## `Spells._wind_pose`; one no staff holds, a point's or a shot's, winds up on its own after it
## leaves, played by its stand-in: `add_stand_ins`), held by its caster as a javelin is, with the aim
## locked now; then it cracks (`_crack`) and holds for its `lifetime`, its shield or deflect working
## on the shots on its line, and ends with its `blast` and `on expire` where it struck. Returns false
## when it could not start (no direction). `caster` and `caster_seq` are who casts it
## (`Spells._caster`), `echoed` whether it is an echo's firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _wp_on.find(0)
	if at < 0:
		at = _wp_on.size()
		_grow(at * 2)
	_wp_on[at] = 1
	_wp_born[at] = _wp_next_born
	_wp_next_born += 1
	_wp_spell[at] = spell
	_wp_source[at] = source
	_wp_tag[at] = tag
	_wp_actor[at] = actor
	_wp_caster[at] = caster
	_wp_caster_seq[at] = caster_seq
	_wp_origin[at] = origin
	_wp_dir[at] = heading.normalized()
	_wp_point[at] = Vector2.INF
	_wp_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it cracks now.
	_wp_wind[at] = 0.0
	_wp_life[at] = maxf(spell.lifetime, 0.001)
	_wp_chain[at] = chain
	_wp_prev[at] = prev
	_wp_hit[at] = spell.echo_hit if echoed else null
	_wp_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_wp_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		# No staff winds it up (a point's or a shot's: a Penta copy, a payload; or a body not the
		# actor's own, a totem's): it does on its own, and its stand-in plays it (`add_stand_ins`).
		_wp_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_wp_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own body plays it: every one of its cast strikes at its animation's pace
		# (`StaffPoses.leave_rates`).
		var rates: Vector2 = poses.leave_rates(actor, spell, _wp_life[at], true)
		_wp_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _wp_wind[at], _wp_life[at], _wp_dir[at], StaffPoses.up_side(_wp_dir[at]), true, rates.y)
	kit.shot_started(tag)
	_step_row(at, 0.0)
	return true


## Runs lash `at` on by `delta`: held by its caster through its wind-up, then its crack and hold.
func _step_row(at: int, delta: float) -> void:
	_wp_age[at] += delta
	var spell: CompiledSpell = _wp_spell[at]
	var tag: int = _wp_tag[at]
	if not _wp_point[at].is_finite():
		_follow(at)
		if _wp_on[at] == 0 or _wp_age[at] < _wp_wind[at]:
			return
		_crack(at)
		if _wp_on[at] == 0 or _wp_spell[at] != spell or _wp_tag[at] != tag:
			return
	_guard(at)
	if _wp_on[at] == 0 or _wp_spell[at] != spell or _wp_tag[at] != tag:
		return
	if _wp_age[at] - _wp_wind[at] >= _wp_life[at]:
		_end(at, true)


## Puts lash `at` where its caster holds it now, until it cracks (as a javelin's `_follow`).
func _follow(at: int) -> void:
	var caster: int = _wp_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _wp_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_wp_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _wp_caster_seq[at]:
			_wp_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_wp_caster[at] = SpellRuntime.CASTER_POINT


## The crack of lash `at`: it reaches `ray_length` along the aim (short of a wall) and strikes the
## first body on that line, and one more behind it for each pierce, pulling each back toward the
## hand (`_pulling`), harder at the tip; where it struck last (its end, with no body) is its point,
## told to its looks (its card's crack cue).
func _crack(at: int) -> void:
	var spell: CompiledSpell = _wp_spell[at]
	var tag: int = _wp_tag[at]
	var actor: int = _wp_actor[at]
	var origin: Vector2 = _wp_origin[at]
	var dir: Vector2 = _wp_dir[at]
	var end: Vector2 = kit.projectiles.grid().clip_to_walls(origin, origin + dir * spell.ray_length)
	var count: int = _find_line(at, origin.distance_to(end))
	var point: Vector2 = _line_points[count - 1] if count > 0 else end
	_wp_point[at] = point
	_show_reach(at, point)
	if kit.events != null:
		# Where it struck is where it ends for the looks: its card's crack cue, along its aim.
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, point, dir, spell.radius, spell.tint, spell.look)
	var first: Node = _line_nodes[0] if count > 0 else null
	for k in count:
		# (A crack never cracks another at once, but never read past what is left.)
		if k >= _line_nodes.size():
			break
		if not is_instance_valid(_line_nodes[k]):
			continue
		_hit_nodes[0] = _line_nodes[k]
		# Struck from just past its middle, back along the lash: Combat pushes a body away from where
		# it is struck, so its push is the pull toward the hand.
		var far_side: float = maxf(kit.projectiles.target_round(_hit_nodes[0]) + kit.projectiles.target_half(_hit_nodes[0]).length(), PULL_SIDE)
		var middle: Vector2 = _line_middle[k]
		_hit_points[0] = middle + dir * far_side
		_hit_heads[0] = -dir
		var stop: float = maxf((middle - origin).dot(dir) - PULL_STOP, 0.0)
		kit.strike_bodies(spell, tag, actor, _hit_nodes, _hit_points, _hit_heads, 1, _struck, origin, _wp_chain[at], _wp_prev[at], _pulling(spell, _wp_hit[at], _line_along[k] / spell.ray_length, stop))
		# What its hits set off may have ended it (a revoked build) or taken its row.
		if _wp_on[at] == 0 or _wp_spell[at] != spell or _wp_tag[at] != tag:
			break
	_clear_hit()
	if kit.events != null:
		kit.events.lash_struck.emit(actor, first if is_instance_valid(first) else null, point)


## Tells the staff animation lash `at` plays where its lash ends from its crack on: where it struck
## (`StaffPoses.land_at`, from the hand; before, its reach, `strike_point`). Its look only: the lash
## its staff draws ends there (`StaffWhip`, `StaffForm.reach`); its animation has no `land`, so the
## staff itself is not moved.
func _show_reach(at: int, end: Vector2) -> void:
	if poses != null and _wp_actor[at] >= 0 and _wp_actor[at] < SpellRuntime.ACTORS:
		poses.land_at(_wp_tag[at], end - _wp_origin[at], _wp_dir[at])


## The bodies on lash `at`'s line, `length` pixels from its hand, that its crack strikes: the
## nearest along it in a narrow wedge round the aim (its card's `radius` across at the end, at least
## LINE_HALF_MIN; a body's hit shape reaching into it, with no wall between), and one more behind it
## for each pierce, nearest first, copied into the `_line_*` scratch (what a strike sets off may
## sweep again). Returns how many. The body that cracks it is spared (`CarrierKit.spared`).
func _find_line(at: int, length: float) -> int:
	_line_nodes.clear()
	_line_points.resize(0)
	_line_along.resize(0)
	_line_middle.resize(0)
	if length <= 0.0:
		return 0
	var spell: CompiledSpell = _wp_spell[at]
	var origin: Vector2 = _wp_origin[at]
	var dir: Vector2 = _wp_dir[at]
	var most: int = 1 + maxi(spell.pierce, 0)
	var source: Node = kit.spared(spell, _wp_source[at] if is_instance_valid(_wp_source[at]) else null)
	var half: float = DMath.atan2(maxf(spell.radius, LINE_HALF_MIN), length)
	var found: int = kit.projectiles.sweep(_wp_actor[at], origin, dir, 1, -half, half, length, SpellRuntime.LOW_HITS, source)
	for i in found:
		var point: Vector2 = kit.projectiles.sweep_points[i]
		var along: float = maxf((point - origin).dot(dir), 0.0)
		# Kept nearest first, at most `most` (an insertion: a line holds a handful).
		var k: int = _line_along.size()
		while k > 0 and _line_along[k - 1] > along:
			k -= 1
		if k >= most:
			continue
		var node: Node = kit.projectiles.sweep_nodes[i]
		var centre: Vector2 = kit.projectiles.target_centre(node)
		_line_nodes.insert(k, node)
		_line_points.insert(k, point)
		_line_along.insert(k, along)
		_line_middle.insert(k, centre if centre.is_finite() else point)
		if _line_along.size() > most:
			_line_nodes.resize(most)
			_line_points.resize(most)
			_line_along.resize(most)
			_line_middle.resize(most)
	return _line_along.size()


## The hit a lash strikes with `share` (0 to 1) of its reach out: `took` (its spell's own when null)
## pulling as hard as `share` of its whole push, so a far body is dragged further, but never
## farther than `stop` pixels (`HitProfile.knock_reach`: below 0 for no limit), and TIP_DAMAGE
## times the damage where it cracks (`share` at least TIP_FROM; its heal, statuses and the rest as
## they are). A copy: the shared one is never written.
static func _pulling(spell: CompiledSpell, took: HitProfile, share: float, stop: float = -1.0) -> HitProfile:
	var base: HitProfile = took if took != null else spell.hit
	if base == null:
		return null
	var made: HitProfile = base.copy()
	made.knockback = base.knockback * clampf(share, 0.0, 1.0)
	made.knock_reach = stop
	if share >= TIP_FROM:
		made.damage = base.damage * TIP_DAMAGE
	return made


## The scratch lets go.
func _clear_hit() -> void:
	_hit_nodes[0] = null
	_struck.clear()
	_line_nodes.clear()


## The shots of other teams on lash `at`'s line while it holds: deflected off it (`deflect`), else
## stopped while its shield has charges (melee I3).
func _guard(at: int) -> void:
	var spell: CompiledSpell = _wp_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _wp_shield[at] <= 0:
		return
	var found: int = kit.projectiles.shots_on_segment(_wp_actor[at], _wp_origin[at], _wp_point[at], maxf(spell.radius, LINE_HALF_MIN))
	_wp_shield[at] = kit.guard(found, _wp_actor[at], _wp_tag[at], deflects, _wp_shield[at], _wp_origin[at], _wp_point[at], id())


## Lash `at` is over. With `finished` (its hold is done), its `blast` and `on expire` payload happen
## where it struck, the payload along its aim; one ended early ends quietly.
func _end(at: int, finished: bool) -> void:
	if _wp_on[at] == 0:
		return
	_wp_on[at] = 0
	var spell: CompiledSpell = _wp_spell[at]
	var tag: int = _wp_tag[at]
	var actor: int = _wp_actor[at]
	var point: Vector2 = _wp_point[at]
	# Kept now: its landing may start another lash in this row.
	var dir: Vector2 = _wp_dir[at]
	_wp_spell[at] = null
	_wp_source[at] = null
	_wp_hit[at] = null
	if finished and spell != null and point.is_finite():
		kit.land(spell, tag, actor, point)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, point, dir, null)
	kit.shot_ended(tag)


## Makes room for `size` rows (the new ones off).
func _grow(size: int) -> void:
	_wp_on.resize(size)
	_wp_born.resize(size)
	_wp_spell.resize(size)
	_wp_source.resize(size)
	_wp_tag.resize(size)
	_wp_actor.resize(size)
	_wp_caster.resize(size)
	_wp_caster_seq.resize(size)
	_wp_origin.resize(size)
	_wp_dir.resize(size)
	_wp_point.resize(size)
	_wp_age.resize(size)
	_wp_wind.resize(size)
	_wp_life.resize(size)
	_wp_chain.resize(size)
	_wp_prev.resize(size)
	_wp_hit.resize(size)
	_wp_shield.resize(size)


## Ends the lashes of `tag` quietly (a revoked build).
func end_of(tag: int) -> void:
	for at in _wp_on.size():
		if _wp_on[at] != 0 and _wp_tag[at] == tag:
			_end(at, false)


## Every lash gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_wp_on.fill(0)
	_wp_spell.fill(null)
	_wp_source.fill(null)
	_wp_hit.fill(null)


## The lashes of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _wp_on.size():
		if _wp_on[at] != 0 and _wp_actor[at] == actor:
			_end(at, false)


func in_hand(actor: int) -> bool:
	for at in _wp_on.size():
		if _wp_on[at] != 0 and _wp_actor[at] == actor:
			return true
	return false


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_wp_on, _wp_actor, _wp_born)


## Runs every live lash on by `delta` (one started meanwhile, by a payload, waits for the next; one a
## staff holds cracks as it starts, its wind-up spent before it left).
func step(delta: float) -> void:
	var first_new: int = _wp_next_born
	for at in _wp_on.size():
		if _wp_on[at] != 0 and _wp_born[at] < first_new:
			kit.cast_as(_wp_caster[at], _wp_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live lash no staff holds: its hand where the lash is held, uncoiling through
## the lash's own wind-up along its aim.
func add_stand_ins(view: StandInView) -> void:
	for at in _wp_on.size():
		if _wp_on[at] == 0:
			continue
		var spell: CompiledSpell = _wp_spell[at]
		var hand: Vector2 = _wp_origin[at]
		var point: Vector2 = _wp_point[at]
		if not point.is_finite():
			point = kit.projectiles.grid().clip_to_walls(hand, hand + _wp_dir[at] * spell.ray_length)
		var side: int = StaffPoses.up_side(_wp_dir[at])
		if Carrier.stood_in(_wp_caster[at], _wp_actor[at]):
			view.fill(view.add(_wp_born[at]), poses, spell, _wp_age[at], _wp_wind[at], _wp_dir[at], side, _wp_actor[at], hand, point - hand, SpellRuntime.body_of(_wp_caster[at], _wp_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _wp_caster[at], _wp_on, _wp_born, _wp_tag, _wp_actor, _wp_age, _wp_dir)
			if rank >= 0:
				# A lash, echoed for each other of a cast its staff plays one of, to its own strike point.
				Carrier.add_echo(view, poses, spell, _wp_actor[at], _wp_born[at], rank, _wp_age[at], _wp_wind[at], _wp_life[at], _wp_dir[at], _wp_dir[at], side, hand, point - hand)


## Live lashes over every caster, and whether row `at` is one, for tests.
func lash_count() -> int:
	return _wp_on.count(1)


func lash_on(at: int) -> bool:
	return at >= 0 and at < _wp_on.size() and _wp_on[at] != 0


## Where lash `at` struck (INF while it winds up).
func lash_point(at: int) -> Vector2:
	return _wp_point[at]


## A lash of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
