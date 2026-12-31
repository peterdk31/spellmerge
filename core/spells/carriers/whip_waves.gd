class_name CarrierWhipWaves
extends Carrier
## What a wizard's whip becomes with Spiral on it (`CarrierWhip.with_cards`), a carrier no card names (the owner,
## 2026-12-31, of the moving mockup "waves down a rope": "that is just how the whip should work with the spiral card"):
## its lash is a long rope, and each cast sends one wave down it, from the hand to its end. Whoever the wave passes is
## struck, once a wave, and thrown to the side it moves to.
##
## Each row is one wave. Casts that follow on (the button held) join the rope that is out: the hand takes as long over a
## wave as its staff takes between two casts (`_pace_of`), so one wave begins where the last ends, with no seam. The
## rope's shape is the sum of its waves (`offset`), each fading in and out over RAMP of itself so that two in a row add
## up to one even wave, and a lone one starts and dies away smoothly. It pays out with its first wave, turns with its
## caster's aim (at most TURN) and is drawn in once its last wave has run off it.
##
## One curve (`_point`) is what strikes and what is drawn (`read_view`, a `RopeView`, for Feel's `rope_looks.gd`).
##
## Its numbers are its own, here, not in `SpellLimits`; its hit, mana, wind-up and staff are the whip card's.

## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_ww_source", &"_ww_struck"]
## Not state: scratch a strike fills and empties at once, and `POSE` packed.
const DERIVED: Array[StringName] = [&"_near", &"_offsets", &"_hit_nodes", &"_hit_points", &"_hit_heads", &"_packed"]

const ROWS_START: int = 4
## How many times as long as the plain lash its rope is (the card's 96 px: five tiles): a wave and a half fits on it.
const REACH: float = 5.0 / 3.0
## How hard a wave throws (Combat's knockback); what it does is the card's hit, once to everyone it passes.
const PUSH: float = 260.0
## How much of the throw is outward along the rope, against all of it to the side.
const OUTWARD: float = 0.35
## How fast a wave runs down the rope (pixels a second) at its card's speed.
const SPEED: float = 200.0
## Seconds the hand takes over a wave: the time to its staff's next cast, within these; `lifetime` where there is none
## to fit (a payload), and an echo's as long as its cast's.
const PACE_LEAST: float = 0.3
const PACE_MOST: float = 1.0
const PACE: float = 0.6
## The share of a wave it fades in over, and dies away over after it.
const RAMP: float = 0.5
## The share of the rope, from the hand, over which its waves rise to their whole height.
const RISE: float = 0.5
## How far through itself a wave is as it cracks at the rope's end (its last crest).
const CRACK_AT: float = 0.75
## Seconds its rope is drawn in over.
const REEL: float = 0.2
## The most its rope turns after its caster's aim (radians a second), and pays out again past a wall (pixels a second).
const TURN: float = 9.0
const PAY_OUT: float = 700.0
## How far short of a wall it ends (pixels), so its last bend still has room to either side.
const WALL_GAP: float = 4.0
## How far apart (radians) the lines of two casts may be for the second to go on down the first's rope: under half of
## the gap between a nova's eight.
const JOIN: float = 0.38
## And how far apart (pixels) their hands, where no aim says they are the same.
const JOIN_NEAR: float = 4.0
## Pixels along the rope between the places a body is measured at.
const STRIDE: float = 3.0
## A body is struck from at least this far off its middle, so the push is the way meant.
const PUSH_SIDE: float = 4.0
## Pieces of rope a shield or a deflect guards along.
const GUARDED: int = 12

## How its staff shakes it, once a cast (`CarrierCard.staff_pose`'s keys): the staff stays a staff.
const POSE: Array[Dictionary] = [
	{"phase": "wind", "at": 0.5, "turn": -24, "lift": 3, "push": -3, "glow": 0.5, "ease": "out", "mood": "angry"},
	{"phase": "wind", "at": 1.0, "turn": 8, "push": 4, "glow": 0.7, "ease": "inout"},
	{"phase": "strike", "at": 0.3, "turn": 18, "push": 3, "glow": 0.4, "ease": "out"},
	{"phase": "strike", "at": 0.8, "turn": -16, "push": 2, "glow": 0.3, "ease": "inout"},
	{"phase": "after", "at": 0.2, "ease": "inout"},
]

## The waves: for each, the hand it is held by, the rope's way now and that way's turn off its caster's aim (INF: it
## keeps its way), the heading it was cast along, which side it goes to first, how long it has run, its wind-up, the
## hand's seconds over it, how much rope is clear of walls, its shield's charges, where it cracked (INF before), the
## rope it runs on (the birth of that rope's first wave), and the rows of the waves before and after it on that rope
## (-1 for none).
var _ww_on: PackedByteArray = PackedByteArray()
var _ww_born: PackedInt64Array = PackedInt64Array()
var _ww_next_born: int = 0
var _ww_rope: PackedInt64Array = PackedInt64Array()
var _ww_before: PackedInt32Array = PackedInt32Array()
var _ww_after: PackedInt32Array = PackedInt32Array()
var _ww_spell: Array[CompiledSpell] = []
var _ww_source: Array[Node] = []
var _ww_tag: PackedInt64Array = PackedInt64Array()
var _ww_actor: PackedInt32Array = PackedInt32Array()
var _ww_caster: PackedInt32Array = PackedInt32Array()
var _ww_caster_seq: PackedInt64Array = PackedInt64Array()
var _ww_origin: PackedVector2Array = PackedVector2Array()
var _ww_dir: PackedVector2Array = PackedVector2Array()
var _ww_lean: PackedFloat32Array = PackedFloat32Array()
var _ww_cast: PackedVector2Array = PackedVector2Array()
var _ww_side: PackedInt32Array = PackedInt32Array()
var _ww_age: PackedFloat32Array = PackedFloat32Array()
var _ww_wind: PackedFloat32Array = PackedFloat32Array()
var _ww_pace: PackedFloat32Array = PackedFloat32Array()
var _ww_clear: PackedFloat32Array = PackedFloat32Array()
var _ww_chain: PackedInt32Array = PackedInt32Array()
var _ww_prev: PackedInt64Array = PackedInt64Array()
var _ww_hit: Array[HitProfile] = []
var _ww_echoed: PackedByteArray = PackedByteArray()
var _ww_shield: PackedInt32Array = PackedInt32Array()
var _ww_point: PackedVector2Array = PackedVector2Array()
## The bodies each wave has struck.
var _ww_struck: Array[Array] = []

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null

var _near: Array[Node] = []
## Scratch: how far to the side each point of the rope being laid is.
var _offsets: PackedFloat64Array = PackedFloat64Array()
var _hit_nodes: Array[Node] = [null]
var _hit_points: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
var _hit_heads: PackedVector2Array = PackedVector2Array([Vector2.ZERO])

## `POSE` packed, once.
var _packed: PackedFloat32Array = PackedFloat32Array()


func id() -> StringName:
	return &"whip_waves"


## What draws its look: Feel, from one typed read of its ropes a frame (`read_view`).
func look_drawer() -> int:
	return LOOK_NONE


## The waves of the runtime `spells`, for the views and the tests.
static func of(spells: SpellRuntime) -> CarrierWhipWaves:
	return spells.carrier(&"whip_waves") as CarrierWhipWaves


## A whip's, and it sways (Spiral), and held it goes on wave after wave.
func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.GUARD | CarrierTraits.ATTACHED | CarrierTraits.SWAYS | CarrierTraits.REPEATING


## A whip's, but its waves run (Faster), and each strikes everyone it passes, so a pierce adds nothing.
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.SPEED


func blast_knockback(spell: CompiledSpell, _hit: HitProfile) -> float:
	return SpellLimits.KNOCKBACK * maxf(spell.behaviour(ModifierBase.Behaviour.HEAVY), 1.0)


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 5


func hit_kind() -> StringName:
	return &"swing"


## The hand shakes on as its waves strike one body after another.
func runs_through() -> bool:
	return true


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## As wide as its waves are high.
func lane_radius(spell: CompiledSpell) -> float:
	return spell.radius + height(spell)


func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## A whip's `spell` as waves: its rope longer, its hit a wave's, its staff a staff that shakes it.
func settle(spell: CompiledSpell) -> void:
	spell.ray_length *= REACH
	spell.lifetime = PACE
	spell.hit.knockback = PUSH
	spell.staff_form = &""
	spell.staff_pose = _pose()


func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_offsets.resize(RopeView.POINTS)
	_grow(ROWS_START)


func _pose() -> PackedFloat32Array:
	if _packed.is_empty():
		var card := CarrierCard.new()
		card.staff_pose = POSE
		_packed = card.packed_pose()
	return _packed


# --- The curve -----------------------------------------------------------------------

## How far to the side (-1 to 1) a wave the hand takes `pace` seconds over is, `into` seconds after it began: one swing
## to each side, fading in over RAMP of it and dying away over as much past its end, which the next wave's own fading in
## fills up exactly.
static func swing(into: float, pace: float) -> float:
	var u: float = into / pace
	if u <= 0.0 or u >= 1.0 + RAMP:
		return 0.0
	var whole: float = smoothstep(0.0, RAMP, u) if u < RAMP else 1.0 - smoothstep(1.0, 1.0 + RAMP, u)
	return DMath.sin(TAU * u) * whole


## How high (pixels either side) the waves of `spell` are at their whole height: its Spiral cards' strength, as many
## times as it is bigger.
static func height(spell: CompiledSpell) -> float:
	return spell.behaviour(ModifierBase.Behaviour.SPIRAL) * spell.radius_scale


## How fast its waves run (pixels a second): with its speed cards.
static func speed_of(spell: CompiledSpell) -> float:
	return SPEED * maxf(spell.speed_scale, 0.05)


## Wave `at`'s part of its rope's offset to the side, `x` pixels along, `ago` seconds ago.
func _wave_at(at: int, x: float, ago: float = 0.0) -> float:
	var spell: CompiledSpell = _ww_spell[at]
	var into: float = _ww_age[at] - _ww_wind[at] - x / speed_of(spell) - ago
	if into <= 0.0:
		return 0.0
	return float(_ww_side[at]) * height(spell) * smoothstep(0.0, RISE * spell.ray_length, x) * swing(into, _ww_pace[at])


## The newest wave on wave `at`'s rope: the one that says which way it points and how much of it is clear.
func _head_of(at: int) -> int:
	while _ww_after[at] >= 0:
		at = _ww_after[at]
	return at


## How far to the side the rope whose newest wave is `head` is, `x` pixels along, `ago` seconds ago: all its waves
## together.
func offset(head: int, x: float, ago: float = 0.0) -> float:
	var sum: float = 0.0
	var at: int = head
	while at >= 0:
		sum += _wave_at(at, x, ago)
		at = _ww_before[at]
	return sum


## The furthest to the side that rope can be: all its waves at their crests in one place (casts close together pile up).
func _widest(head: int) -> float:
	var sum: float = 0.0
	var at: int = head
	while at >= 0:
		sum += height(_ww_spell[at])
		at = _ww_before[at]
	return sum


## Where that rope is, `x` pixels along it: beside its line, no further than a wall.
func _point(head: int, x: float) -> Vector2:
	var dir: Vector2 = _ww_dir[head]
	var on_line: Vector2 = _ww_origin[head] + dir * x
	return kit.projectiles.grid().clip_to_walls(on_line, on_line + dir.orthogonal() * -offset(head, x))


## Lays the points of rope `r` of `view`, whose newest wave is `head`, over its `length`: each exactly `_point`'s (the
## test compares them), but wave by wave, so what a wave is is looked up once and not at every point.
func _lay(view: RopeView, r: int, head: int, length: float) -> void:
	_offsets.fill(0.0)
	var at: int = head
	while at >= 0:
		var spell: CompiledSpell = _ww_spell[at]
		var runs: float = speed_of(spell)
		var high: float = float(_ww_side[at]) * height(spell)
		var rise: float = RISE * spell.ray_length
		var pace: float = _ww_pace[at]
		var began: float = _ww_age[at] - _ww_wind[at]
		for n in RopeView.POINTS:
			var x: float = length * n / (RopeView.POINTS - 1)
			var into: float = began - x / runs
			if into <= 0.0:
				break
			if into < pace * (1.0 + RAMP):
				_offsets[n] += high * smoothstep(0.0, rise, x) * swing(into, pace)
		at = _ww_before[at]
	var grid: RoomGrid = kit.projectiles.grid()
	var origin: Vector2 = _ww_origin[head]
	var dir: Vector2 = _ww_dir[head]
	var across: Vector2 = dir.orthogonal()
	for n in RopeView.POINTS:
		var on_line: Vector2 = origin + dir * (length * n / (RopeView.POINTS - 1))
		view.points[r * RopeView.POINTS + n] = grid.clip_to_walls(on_line, on_line + across * -_offsets[n])


## Seconds after it began that wave `at` has run off its rope's end.
func _run_of(at: int) -> float:
	return _ww_pace[at] * (1.0 + RAMP) + _ww_spell[at].ray_length / speed_of(_ww_spell[at])


## How far out wave `at` has its rope: paid out as fast as it runs, drawn in once it has run off.
func _out_of(at: int) -> float:
	var into: float = _ww_age[at] - _ww_wind[at]
	var length: float = _ww_spell[at].ray_length
	var out: float = clampf(into * speed_of(_ww_spell[at]), 0.0, length)
	return out * (1.0 - smoothstep(0.0, REEL, into - _run_of(at)))


## How long the rope whose newest wave is `head` is now, short of a wall.
func length_of(head: int) -> float:
	var out: float = 0.0
	var at: int = head
	while at >= 0:
		out = maxf(out, _out_of(at))
		at = _ww_before[at]
	return minf(out, _ww_clear[head])


## The stretch of its rope that is wave `at`'s (from x to y along it): from where the next one begins, or with none
## after it from where it has died away, to its front. Rope that no wave runs on lies still and strikes nobody.
func _stretch_of(at: int) -> Vector2:
	var to: float = minf(_out_of(at), _ww_clear[_head_of(at)])
	var next: int = _ww_after[at]
	if next < 0:
		return Vector2(maxf(_ww_age[at] - _ww_wind[at] - _ww_pace[at] * (1.0 + RAMP), 0.0) * speed_of(_ww_spell[at]), to)
	var ended: float = (_ww_age[at] - _ww_wind[at] - _ww_pace[at]) * speed_of(_ww_spell[at])
	return Vector2(minf(maxf(ended, 0.0), _out_of(next)), to)


# --- Its rows ------------------------------------------------------------------------

## A wave: as `CarrierWhip.start` (its caster, its wind-up where no staff holds it), but its rope turns with its
## caster's aim, and it runs on down the rope its last cast left (`_rope_to_join`).
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _ww_on.find(0)
	if at < 0:
		at = _ww_on.size()
		_grow(at * 2)
	var dir: Vector2 = heading.normalized()
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	_ww_born[at] = _ww_next_born
	_ww_next_born += 1
	_ww_rope[at] = _ww_born[at]
	_ww_before[at] = -1
	_ww_after[at] = -1
	_ww_spell[at] = spell
	_ww_source[at] = source
	_ww_tag[at] = tag
	_ww_actor[at] = actor
	_ww_caster[at] = caster
	_ww_caster_seq[at] = caster_seq
	_ww_origin[at] = kit.aim_pivot(holder) if holder >= 0 and mine and kit.aim_pivot(holder).is_finite() else origin
	_ww_dir[at] = dir
	_ww_cast[at] = dir
	_ww_side[at] = StaffPoses.up_side(dir)
	_ww_age[at] = 0.0
	_ww_wind[at] = 0.0
	_ww_clear[at] = INF
	_ww_chain[at] = chain
	_ww_prev[at] = prev
	_ww_hit[at] = spell.echo_hit if echoed else null
	_ww_echoed[at] = 1 if echoed else 0
	_ww_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_ww_point[at] = Vector2.INF
	_ww_struck[at] = []
	var echoes: int = _echoes(at)
	_ww_pace[at] = _ww_pace[echoes] if echoes >= 0 else _pace_of(actor, spell)
	_ww_lean[at] = _lean_of(at, holder, echoes)
	if Carrier.stood_in(caster, actor):
		_ww_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_ww_caster[at] = SpellRuntime.CASTER_POINT
	elif mine and poses.started_at(actor) != kit.clock():
		# It is no strike to fit before the next cast: that one's shake goes on from this one's.
		poses.start(actor, spell, tag, 0.0, _ww_pace[at], dir, _ww_side[at])
	var joined: int = _rope_to_join(at)
	_ww_on[at] = 1
	if joined >= 0:
		_ww_rope[at] = _ww_rope[joined]
		_ww_before[at] = joined
		_ww_after[joined] = at
		_ww_dir[at] = _ww_dir[joined]
		_ww_side[at] = _ww_side[joined]
		_ww_clear[at] = _ww_clear[joined]
	kit.shot_started(tag)
	return true


## Seconds the hand takes over a wave of `spell`: to when `actor`'s staff can have the next one leave, as it leaves now.
func _pace_of(actor: int, spell: CompiledSpell) -> float:
	var next: float = poses.leaving_period(actor)
	if spell.behaviour(ModifierBase.Behaviour.HOLD) > 0.0:
		# Kept on by its card: cast again as `SpellLaunches` does.
		next = spell.lifetime + spell.wind_up
	return clampf(next if is_finite(next) else spell.lifetime, PACE_LEAST, PACE_MOST)


## The wave that new wave `at` echoes, the one of its hand cast most nearly its way; -1 for none (it is no echo).
func _echoes(at: int) -> int:
	var nearest: int = -1
	if _ww_echoed[at] != 0:
		for other in _ww_on.size():
			if _same_hand(other, at) and _ww_echoed[other] == 0 and (nearest < 0 or _ww_cast[other].dot(_ww_cast[at]) > _ww_cast[nearest].dot(_ww_cast[at])):
				nearest = other
	return nearest


## The turn of new wave `at` off the aim of the body `holder` that holds it (INF: no aim to follow). An echo leaves
## along its cast's old heading: it takes the turn of the wave it `echoes`.
func _lean_of(at: int, holder: int, echoes: int) -> float:
	if holder < 0 or holder >= SpellRuntime.ACTORS or not kit.aim_dir(holder).is_finite():
		return INF
	return _ww_lean[echoes] if echoes >= 0 else DMath.angle_to(kit.aim_dir(holder), _ww_cast[at])


## True when wave `other` is on and of the spell and the caster of `at`.
func _same_hand(other: int, at: int) -> bool:
	return other != at and _ww_on[other] != 0 and _ww_tag[other] == _ww_tag[at] and _ww_caster[other] == _ww_caster[at] and _ww_caster_seq[other] == _ww_caster_seq[at]


## The last wave of the rope that new wave `at` runs on down, or -1 for a rope of its own: held by the same hand for the
## same spell, an echo's only for an echo, the one whose line is nearest its own, and none of this very cast.
func _rope_to_join(at: int) -> int:
	var best: int = -1
	var off: float = JOIN
	var follows: bool = is_finite(_ww_lean[at])
	for other in _ww_on.size():
		if not _same_hand(other, at) or _ww_echoed[other] != _ww_echoed[at] or _ww_age[other] <= 0.0 or _ww_after[other] >= 0 or is_finite(_ww_lean[other]) != follows:
			continue
		# Ropes that follow no aim (a point's, a totem's) are told apart by where they are held and their ways.
		if not follows and _ww_origin[other].distance_to(_ww_origin[at]) > JOIN_NEAR:
			continue
		var apart: float = absf(angle_difference(_ww_lean[other], _ww_lean[at])) if follows else absf(DMath.angle_to(_ww_dir[other], _ww_dir[at]))
		if apart < off:
			off = apart
			best = other
	return best


## Runs every wave on by `delta`: first where each hand is and which way its rope points, then what each passes.
func step(delta: float) -> void:
	var first_new: int = _ww_next_born
	for at in _ww_on.size():
		if _ww_on[at] != 0 and _ww_born[at] < first_new:
			_ww_age[at] += delta
			_follow(at, delta)
	for at in _ww_on.size():
		if _ww_on[at] != 0 and _ww_born[at] < first_new:
			kit.cast_as(_ww_caster[at], _ww_caster_seq[at])
			_step_row(at)
			kit.cast_done()


## Wave `at` is where its caster's hand is now, turned after its aim; one whose caster has none any more ends quietly.
func _follow(at: int, delta: float) -> void:
	var caster: int = _ww_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _ww_actor[at])
	if holder >= SpellRuntime.ACTORS:
		return
	if holder >= 0:
		if kit.aim_origin(holder).is_finite():
			_ww_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
			if is_finite(_ww_lean[at]) and kit.aim_dir(holder).is_finite():
				var left: float = DMath.angle_to(_ww_dir[at], DMath.rotated(kit.aim_dir(holder), _ww_lean[at]))
				_ww_dir[at] = DMath.rotated(_ww_dir[at], clampf(left, -TURN * delta, TURN * delta)).normalized()
		elif kit.aim_seen(holder):
			_end(at)
			return
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _ww_caster_seq[at]:
			_ww_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_ww_caster[at] = SpellRuntime.CASTER_POINT
	var origin: Vector2 = _ww_origin[at]
	var clear: float = origin.distance_to(kit.projectiles.grid().clip_to_walls(origin, origin + _ww_dir[at] * _ww_spell[at].ray_length))
	_ww_clear[at] = minf(maxf(clear - WALL_GAP, 0.0), _ww_clear[at] + PAY_OUT * delta)


func _step_row(at: int) -> void:
	var spell: CompiledSpell = _ww_spell[at]
	var tag: int = _ww_tag[at]
	var born: int = _ww_born[at]
	var into: float = _ww_age[at] - _ww_wind[at]
	if into <= 0.0:
		return
	_strike(at)
	if not _still(at, born):
		return
	_guard(at)
	if not _still(at, born):
		return
	if not _ww_point[at].is_finite() and into >= CRACK_AT * _ww_pace[at] + minf(spell.ray_length, _ww_clear[_head_of(at)]) / speed_of(spell):
		_crack(at, tag)
		if not _still(at, born):
			return
	if into >= _run_of(at) + REEL:
		_end(at)


## Whether row `at` is still the wave born `born`: what a hit sets off may have ended it or taken its row.
func _still(at: int, born: int) -> bool:
	return _ww_on[at] != 0 and _ww_born[at] == born


## Wave `at` strikes each body its stretch of rope touches that it has not struck yet.
func _strike(at: int) -> void:
	var spell: CompiledSpell = _ww_spell[at]
	var stretch: Vector2 = _stretch_of(at)
	if stretch.y <= stretch.x:
		return
	var head: int = _head_of(at)
	var origin: Vector2 = _ww_origin[head]
	var dir: Vector2 = _ww_dir[head]
	var thick: float = maxf(spell.radius, CarrierWhip.LINE_HALF_MIN)
	# Every body as near as it may reach, walls or none (`_touches` sees to those).
	var found: int = kit.projectiles.sweep(_ww_actor[at], origin, dir, 1, -PI * 0.5, PI * 0.5, Vector2(stretch.y, _widest(head)).length() + thick, SpellRuntime.LOW_HITS, _spared(at), false, 0.0, false)
	if found == 0:
		return
	# Copied first: what a strike sets off may sweep again.
	var struck: Array = _ww_struck[at]
	_near.clear()
	for i in found:
		if not struck.has(kit.projectiles.sweep_nodes[i]):
			_near.append(kit.projectiles.sweep_nodes[i])
	var born: int = _ww_born[at]
	for i in _near.size():
		if not is_instance_valid(_near[i]):
			continue
		var x: float = _touches(at, _near[i], stretch, thick)
		if x < 0.0:
			continue
		_strike_one(at, _near[i], x)
		if not _still(at, born):
			break
	_near.clear()
	_hit_nodes[0] = null


## The body wave `at` is held by, which it never strikes (null for none).
func _spared(at: int) -> Node:
	return kit.spared(_ww_spell[at], _ww_source[at] if is_instance_valid(_ww_source[at]) else null)


## Where along its rope (`thick` either side) wave `at` touches the body `node` in its `stretch`, with no wall between
## them there; -1 for nowhere.
func _touches(at: int, node: Node, stretch: Vector2, thick: float) -> float:
	var middle: Vector2 = kit.projectiles.target_centre(node)
	if not middle.is_finite():
		return -1.0
	var head: int = _head_of(at)
	var dir: Vector2 = _ww_dir[head]
	var half: Vector2 = kit.projectiles.target_half(node)
	var near: float = kit.projectiles.target_round(node) + thick
	var wide: float = half.length() + near
	var off: Vector2 = middle - _ww_origin[head]
	var from: float = maxf(off.dot(dir) - wide, stretch.x)
	var to: float = minf(off.dot(dir) + wide, stretch.y)
	if from > to or absf(off.cross(dir)) > _widest(head) + wide:
		return -1.0
	for n in ceili((to - from) / STRIDE) + 1:
		var x: float = minf(from + n * STRIDE, to)
		var point: Vector2 = _point(head, x)
		if HitShape.gap(point - middle, half) <= near and _reaches(at, point, node, thick):
			return x
	return -1.0


## Whether no wall is between `point` of wave `at`'s rope and the body `node` that lies on it.
func _reaches(at: int, point: Vector2, node: Node, thick: float) -> bool:
	var found: int = kit.projectiles.sweep(_ww_actor[at], point, Vector2.RIGHT, 1, -PI, PI, thick, SpellRuntime.LOW_HITS, _spared(at), true, 0.0, false)
	for i in found:
		if kit.projectiles.sweep_nodes[i] == node:
			return true
	return false


## Wave `at` strikes `node`, met `x` pixels along its rope, and throws it to the side the rope moves to there.
func _strike_one(at: int, node: Node, x: float) -> void:
	var spell: CompiledSpell = _ww_spell[at]
	var head: int = _head_of(at)
	var dir: Vector2 = _ww_dir[head]
	var here: float = offset(head, x)
	var moves: float = here - offset(head, x, 0.02)
	var side: float = signf(moves) if absf(moves) > 0.01 else (signf(here) if here != 0.0 else float(_ww_side[at]))
	var way: Vector2 = (dir.orthogonal() * -side + dir * OUTWARD).normalized()
	# Combat pushes a body away from where it is struck: from its far side, back the way it is thrown.
	var far_side: float = maxf(kit.projectiles.target_round(node) + kit.projectiles.target_half(node).length(), PUSH_SIDE)
	_hit_nodes[0] = node
	_hit_points[0] = kit.projectiles.target_centre(node) - way * far_side
	_hit_heads[0] = way
	kit.strike_bodies(spell, _ww_tag[at], _ww_actor[at], _hit_nodes, _hit_points, _hit_heads, 1, _ww_struck[at], _ww_origin[at], _ww_chain[at], _ww_prev[at], _ww_hit[at])


## Wave `at` cracks as its last crest leaves the rope's end: its card's cue, its `blast` and `on expire` there, and the
## round shots (a bell) along its line ring.
func _crack(at: int, tag: int) -> void:
	var spell: CompiledSpell = _ww_spell[at]
	var actor: int = _ww_actor[at]
	var head: int = _head_of(at)
	var dir: Vector2 = _ww_dir[head]
	var length: float = length_of(head)
	var point: Vector2 = _point(head, length)
	_ww_point[at] = point
	var wide: float = DMath.atan2(height(spell), maxf(length, 1.0))
	kit.projectiles.sweep(actor, _ww_origin[at], dir, 1, -wide, wide, length, SpellRuntime.LOW_HITS, null)
	if kit.events != null:
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, point, dir, spell.radius, spell.tint, spell.look)
	kit.land(spell, tag, actor, point)
	if spell.fires_on(TriggerBase.Event.EXPIRE):
		kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, point, dir, null)


## The shots of other teams that touch wave `at`'s stretch: deflected off it, else stopped while its shield has charges.
func _guard(at: int) -> void:
	var spell: CompiledSpell = _ww_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _ww_shield[at] <= 0:
		return
	var stretch: Vector2 = _stretch_of(at)
	if stretch.y <= stretch.x:
		return
	var head: int = _head_of(at)
	var born: int = _ww_born[at]
	var from: Vector2 = _point(head, stretch.x)
	for n in range(1, GUARDED + 1):
		var to: Vector2 = _point(head, lerpf(stretch.x, stretch.y, float(n) / GUARDED))
		var found: int = kit.projectiles.shots_on_segment(_ww_actor[at], from, to, maxf(spell.radius, CarrierWhip.LINE_HALF_MIN))
		var left: int = kit.guard(found, _ww_actor[at], _ww_tag[at], deflects, _ww_shield[at], from, to, id())
		if not _still(at, born):
			return
		_ww_shield[at] = left
		from = to


## Wave `at` is over, quietly: what it does at its end it did as it cracked.
func _end(at: int) -> void:
	if _ww_on[at] == 0:
		return
	_ww_on[at] = 0
	if _ww_before[at] >= 0:
		_ww_after[_ww_before[at]] = _ww_after[at]
	if _ww_after[at] >= 0:
		_ww_before[_ww_after[at]] = _ww_before[at]
	_ww_spell[at] = null
	_ww_source[at] = null
	_ww_hit[at] = null
	# A new list: a strike under way may still hold the old one.
	_ww_struck[at] = []
	kit.shot_ended(_ww_tag[at])


func _grow(size: int) -> void:
	_ww_on.resize(size)
	_ww_born.resize(size)
	_ww_rope.resize(size)
	_ww_before.resize(size)
	_ww_after.resize(size)
	_ww_spell.resize(size)
	_ww_source.resize(size)
	_ww_tag.resize(size)
	_ww_actor.resize(size)
	_ww_caster.resize(size)
	_ww_caster_seq.resize(size)
	_ww_origin.resize(size)
	_ww_dir.resize(size)
	_ww_lean.resize(size)
	_ww_cast.resize(size)
	_ww_side.resize(size)
	_ww_age.resize(size)
	_ww_wind.resize(size)
	_ww_pace.resize(size)
	_ww_clear.resize(size)
	_ww_chain.resize(size)
	_ww_prev.resize(size)
	_ww_hit.resize(size)
	_ww_echoed.resize(size)
	_ww_shield.resize(size)
	_ww_point.resize(size)
	_ww_struck.resize(size)


# --- What the runtime asks of a carrier (see `Carrier`) ------------------------------

func end_of(tag: int) -> void:
	for at in _ww_on.size():
		if _ww_on[at] != 0 and _ww_tag[at] == tag:
			_end(at)


func end_actor(actor: int) -> void:
	for at in _ww_on.size():
		if _ww_on[at] != 0 and _ww_actor[at] == actor:
			_end(at)


func clear() -> void:
	_ww_on.fill(0)
	_ww_spell.fill(null)
	_ww_source.fill(null)
	_ww_hit.fill(null)
	for at in _ww_struck.size():
		_ww_struck[at] = []


## True while the hand of `actor` still shakes a wave of its.
func in_hand(actor: int) -> bool:
	for at in _ww_on.size():
		if _ww_on[at] != 0 and _ww_actor[at] == actor and _ww_age[at] - _ww_wind[at] < _ww_pace[at]:
			return true
	return false


func stand(rows: StandingRows) -> void:
	rows.park(_ww_on, _ww_actor, _ww_born)


## A stand-in for each rope no staff holds, shaking its newest wave. The others need no echo of a staff: each rope is
## drawn itself.
func add_stand_ins(view: StandInView) -> void:
	for at in _ww_on.size():
		if _ww_on[at] != 0 and Carrier.stood_in(_ww_caster[at], _ww_actor[at]) and _ww_after[at] < 0:
			view.fill(view.add(_ww_born[at]), poses, _ww_spell[at], _ww_age[at], _ww_wind[at], _ww_dir[at], _ww_side[at], _ww_actor[at], _ww_origin[at], Vector2.INF, SpellRuntime.body_of(_ww_caster[at], _ww_actor[at]))


## Fills `view` with the ropes out now, each once, as they strike.
func read_view(view: RopeView) -> void:
	view.ropes = 0
	for at in _ww_on.size():
		if _ww_on[at] == 0 or _ww_after[at] >= 0:
			continue
		var length: float = length_of(at)
		if length <= 0.0:
			continue
		var spell: CompiledSpell = _ww_spell[at]
		var r: int = view.ropes
		view.ropes += 1
		view.hold(view.ropes)
		view.id[r] = _ww_rope[at]
		view.caster[r] = _ww_actor[at]
		view.held[r] = 0 if Carrier.stood_in(_ww_caster[at], _ww_actor[at]) else 1
		view.echoed[r] = _ww_echoed[at]
		view.tag[r] = _ww_tag[at]
		view.look[r] = spell.look
		view.core[r] = spell.tint
		view.radius[r] = spell.radius
		view.way[r] = _ww_dir[at]
		view.length[r] = length
		_lay(view, r, at, length)


## Live waves over every caster; whether row `at` is one; which rope it runs on; where it cracked (INF before). Tests.
func wave_count() -> int:
	return _ww_on.count(1)


func on(at: int) -> bool:
	return at >= 0 and at < _ww_on.size() and _ww_on[at] != 0


func rope(at: int) -> int:
	return _ww_rope[at]


func cracked_at(at: int) -> Vector2:
	return _ww_point[at]



## A wave of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0


## See `Carrier.state_problem`; and each wave's links are to waves on, each to a newer one after it and back (a ring of
## them would be walked for ever).
static func state_problem(state: Dictionary[StringName, Variant], now: Object) -> String:
	var problem: String = super(state, now)
	if problem != "":
		return problem
	var on: PackedByteArray = state[&"_ww_on"]
	var born: PackedInt64Array = state[&"_ww_born"]
	var before: PackedInt32Array = state[&"_ww_before"]
	var after: PackedInt32Array = state[&"_ww_after"]
	for at in on.size():
		if on[at] == 0:
			continue
		var next: int = after[at]
		if next != -1 and (next < 0 or next >= on.size() or on[next] == 0 or before[next] != at or born[next] <= born[at]):
			return "the wave after wave %d is %d" % [at, next]
		var last: int = before[at]
		if last != -1 and (last < 0 or last >= on.size() or on[last] == 0 or after[last] != at):
			return "the wave before wave %d is %d" % [at, last]
	return ""
