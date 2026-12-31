class_name CarrierSmash
extends Carrier
## Melee: a flail's ball heaved over its caster's head and slammed down far ahead (the Flail in a wizard's hands,
## `CarrierCard.wizard_move`). The owner, 2026-12-31: "The ball flies over your head, slams down almost four tiles away and
## is hauled back through enemies."
##
## Its `lifetime` runs in three legs once its cast has wound up (the staff swinging the ball up behind its caster):
## - **over** (AIR_SHARE): the ball flies from behind the hand (BEHIND) over its caster's head to its `ray_length` ahead, along
##   the aim locked as the cast left. It touches nobody: it is in the air (`height_at`).
## - **down** (LIE_SHARE): it slams on the floor, short of a wall and never in a pit (`_landing`), striking every body
##   `slam_reach` round it outward from there (`_slam`), its `blast` and `on expire` there, and lies a moment.
## - **home** (the rest): it is hauled along the floor to its caster's hand, wherever that is by then, slow at first
##   (`haul_share`), striking whom it meets once more with the lesser hit (`later_share`, `CompiledSpell.later_hit`) and
##   shoving them aside, off its way. The chain is taut from ball to hand, so its way bends as its caster steps; round a
##   corner it lies where its caster walked (`_sm_bends`), so it never goes through a wall and never sticks.
##
## Its rows: the live smashes, started (`start`, from `shoot`), run (`step`) and ended (`end_of`, `end_actor`, `clear`) as a
## chakram's throws. Its staff's look is the wrecker form's (a flail's with its ball off while that is out:
## `StaffPoses.land_at`); the ball, its chain and its shadow are Feel's, from `read_view` (`SmashView`), so a newer cast of
## the staff never cuts them short.


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_sm_source", &"_sm_struck"]
## Made anew at each use (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_hit_nodes", &"_hit_points", &"_hit_ways"]

## The rows it starts with; more when every one is on (no smash ends another).
const ROWS_START: int = 4
## The shares of its life the ball is over (in the air) and down (lying where it struck); the rest it is hauled home.
const AIR_SHARE: float = 0.24
const LIE_SHARE: float = 0.18
## Its legs (`_sm_leg`): not left yet, over, down, home.
const WINDING: int = 0
const OVER: int = 1
const DOWN: int = 2
const HOME: int = 3
## How far behind the hand the ball leaves from (pixels, on the floor), and how far from the hand it is home.
const BEHIND: float = 24.0
const HEAD_START: float = 14.0
## How high it leaves, and how much higher its arc rises half way (pixels, at size 1: for looks, `height_at`).
const HEAVED: float = 40.0
const ARC: float = 30.0
## How far round its middle its slam strikes, as many times its hit radius.
const SLAM_WIDE: float = 2.85
## What the haul's hit does of the slam's: its damage's share and its push's.
const HAUL_DAMAGE: float = 0.8
const HAUL_PUSH: float = 0.65
## How much of the haul's push goes along its way (the rest aside).
const SHOVE_ALONG: float = 0.35
## How far from a body's middle the haul strikes it (pixels).
const TOUCH: float = 4.0
## How much of the haul's speed it has from the start (the rest it gathers evenly).
const HAUL_FROM: float = 0.4
## The most pieces one step's way is struck in (each about its radius long), and the pixels between two looks for floor
## under a landing.
const SWEEPS_MOST: int = 8
const FLOOR_STEP: float = 6.0
## The cues of its slam (its size `slam_reach`) and of the haul's start (content/cues).
const SLAM_CUE: StringName = &"flail_slam"
const HAUL_CUE: StringName = &"flail_haul"

## The live smashes: for each, who casts it and the hand it is held by now, the aim locked as it left, its age, wind-up and
## life, the leg it is on, where its ball left and comes down, where the ball is on the floor (or over it), whether it is an
## echo's, its shield charges, whom it has struck on this leg, and whether it plays its caster's staff and since when.
var _sm_on: PackedByteArray = PackedByteArray()
var _sm_born: PackedInt64Array = PackedInt64Array()
var _sm_next_born: int = 0
var _sm_spell: Array[CompiledSpell] = []
var _sm_source: Array[Node] = []
var _sm_tag: PackedInt64Array = PackedInt64Array()
var _sm_actor: PackedInt32Array = PackedInt32Array()
var _sm_caster: PackedInt32Array = PackedInt32Array()
var _sm_caster_seq: PackedInt64Array = PackedInt64Array()
var _sm_origin: PackedVector2Array = PackedVector2Array()
var _sm_dir: PackedVector2Array = PackedVector2Array()
var _sm_age: PackedFloat32Array = PackedFloat32Array()
var _sm_wind: PackedFloat32Array = PackedFloat32Array()
var _sm_life: PackedFloat32Array = PackedFloat32Array()
var _sm_leg: PackedByteArray = PackedByteArray()
var _sm_from: PackedVector2Array = PackedVector2Array()
var _sm_land: PackedVector2Array = PackedVector2Array()
var _sm_at: PackedVector2Array = PackedVector2Array()
var _sm_echo: PackedByteArray = PackedByteArray()
var _sm_chain: PackedInt32Array = PackedInt32Array()
var _sm_prev: PackedInt64Array = PackedInt64Array()
var _sm_shield: PackedInt32Array = PackedInt32Array()
var _sm_drives: PackedByteArray = PackedByteArray()
var _sm_posed_at: PackedFloat64Array = PackedFloat64Array()
var _sm_struck: Array[Array] = []
## The corners each one's chain lies round, from the ball to the hand: places its hand has been (empty: a straight chain).
var _sm_bends: Array[PackedVector2Array] = []

## Where on open floor each one's hand holds its chain (`_hold_at`): what its walls are judged from.
var _sm_hold: PackedVector2Array = PackedVector2Array()
## Whom the haul meets in one place, where and which way each goes (`_plough`; copied out by the strike).
var _hit_nodes: Array[Node] = []
var _hit_points: PackedVector2Array = PackedVector2Array()
var _hit_ways: PackedVector2Array = PackedVector2Array()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"smash"


## What draws its look: no look of a card's (the staff, Feel's `smash_looks.gd` and its cues).
func look_drawer() -> int:
	return LOOK_NONE


## The smashes of the runtime `spells` (its bound carrier, `Spells.carrier`), for what reads its rows.
static func of(spells: SpellRuntime) -> CarrierSmash:
	return spells.carrier(&"smash") as CarrierSmash


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.REPEATING | CarrierTraits.GUARD | CarrierTraits.ATTACHED


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 4


func required_fields() -> Dictionary:
	return {
		"ray_length": "A smash needs a `ray_length` (how far ahead its ball comes down) above 0.",
	}


func hit_kind() -> StringName:
	return &"burst"


func later_share() -> Vector2:
	return Vector2(HAUL_DAMAGE, HAUL_PUSH)


## How far round where it comes down it strikes.
static func slam_reach(spell: CompiledSpell) -> float:
	return spell.radius * SLAM_WIDE


func hit_radius(spell: CompiledSpell) -> float:
	return slam_reach(spell)


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length + slam_reach(spell)


## Its heavy blow is its slam's, ahead: an AI stands off so far, and casts at who is nearer too (the haul strikes all the
## way home).
func stands_from(spell: CompiledSpell) -> float:
	return maxf(spell.ray_length - slam_reach(spell), 0.0)


func strike_round(spell: CompiledSpell) -> Vector3:
	return Vector3(slam_reach(spell), spell.ray_length, PI)


## Its size is how far out it is thrown too.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## A held smash is switched off: it ends quietly.
func switch_off(tag: int) -> void:
	end_of(tag)


## Makes this carrier's rows for `runtime_kit`'s runtime, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow(ROWS_START)


## A smash: it leaves once its cast has wound up (`Spells._wind_pose`; one no staff holds winds up on its own first, played by
## its stand-in: `add_stand_ins`), along `heading`, locked now. Returns false when it could not start (no direction).
## `caster` and `caster_seq` are who casts it (`Spells._caster`), `echoed` whether it is an echo's firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _sm_on.find(0)
	if at < 0:
		at = _sm_on.size()
		_grow(at * 2)
	var dir: Vector2 = heading.normalized()
	_sm_on[at] = 1
	_sm_born[at] = _sm_next_born
	_sm_next_born += 1
	_sm_spell[at] = spell
	_sm_source[at] = source
	_sm_tag[at] = tag
	_sm_actor[at] = actor
	_sm_caster[at] = caster
	_sm_caster_seq[at] = caster_seq
	_sm_origin[at] = origin
	_sm_hold[at] = origin
	_sm_dir[at] = dir
	_sm_age[at] = 0.0
	_sm_wind[at] = 0.0
	_sm_life[at] = maxf(spell.lifetime, 0.001)
	_sm_leg[at] = WINDING
	_sm_echo[at] = 1 if echoed else 0
	_sm_chain[at] = chain
	_sm_prev[at] = prev
	_sm_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_sm_drives[at] = 0
	_sm_posed_at[at] = -INF
	_sm_struck[at] = []
	_sm_bends[at] = PackedVector2Array()
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_sm_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		_sm_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_sm_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own staff heaves it, for the first ball of a cast; every ball of it goes at that animation's pace.
		var rates: Vector2 = poses.leave_rates(actor, spell, _sm_life[at], true)
		_sm_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _sm_wind[at], _sm_life[at], dir, StaffPoses.up_side(dir), true, rates.y)
			_sm_drives[at] = 1
			_sm_posed_at[at] = poses.started_at(actor)
	_aim(at)
	var born: int = _sm_born[at]
	kit.shot_started(tag)
	_step_row(at, 0.0)
	if _still(at, born):
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, born, true, _sm_wind[at] + _sm_life[at], _sm_at[at], dir)
	return true


## Where on open floor smash `at`'s hand holds its chain: the hand, or its body's feet when that is over a wall or a pit (a hand is held
## higher than its feet stand, so against a wall above it is in it), or, both over a pit, the
## hand; both in a wall, where it last did.
func _hold_at(at: int) -> Vector2:
	var grid: RoomGrid = kit.projectiles.grid()
	var hand: Vector2 = _sm_origin[at]
	var clear: bool = grid.line_clear(hand, hand)
	if clear and not grid.is_hole(hand):
		return hand
	var holder: int = SpellRuntime.body_of(_sm_caster[at], _sm_actor[at])
	var body: Node2D = kit.projectiles.actor_table().node_of(holder) as Node2D if holder >= 0 and kit.projectiles.actor_table() != null else null
	if body != null:
		var feet: Vector2 = Actor.place_of(body)
		if grid.line_clear(feet, feet) and not grid.is_hole(feet):
			return feet
	return hand if clear else _sm_hold[at]


## Smash `at`'s ball leaves from behind its hand as that is now, and comes down as far as its reach ahead; an echo's where the
## smash it echoes came down.
func _aim(at: int) -> void:
	_sm_hold[at] = _hold_at(at)
	var hand: Vector2 = _sm_hold[at]
	_sm_from[at] = hand - _sm_dir[at] * BEHIND
	_sm_at[at] = _sm_from[at]
	var first: int = _echoed_by(at) if _sm_echo[at] != 0 else -1
	if first >= 0 and kit.projectiles.grid().line_clear(hand, _sm_land[first]):
		_sm_land[at] = _sm_land[first]
	else:
		_sm_land[at] = _landing(hand, _sm_dir[at], _sm_spell[at])


## The smash still out that `at`, an echo's, repeats: of its cast and its caster, thrown the way nearest its own; -1 for none.
func _echoed_by(at: int) -> int:
	var found: int = -1
	var most: float = -INF
	for other in _sm_on.size():
		if _sm_on[other] == 0 or _sm_echo[other] != 0 or _sm_leg[other] == WINDING or _sm_tag[other] != _sm_tag[at] or _sm_caster[other] != _sm_caster[at] or _sm_caster_seq[other] != _sm_caster_seq[at]:
			continue
		var near: float = _sm_dir[other].dot(_sm_dir[at])
		# (The same way: the later cast's.)
		if near > most + 0.0001 or (near > most - 0.0001 and _sm_born[other] > _sm_born[found]):
			most = near
			found = other
	return found


## Where a ball of `spell` thrown from `hand` along `dir` comes down: its reach ahead, its own radius short of a wall in the
## way, drawn back to the floor's edge from over a pit.
func _landing(hand: Vector2, dir: Vector2, spell: CompiledSpell) -> Vector2:
	var far: float = maxf(spell.ray_length, HEAD_START)
	var grid: RoomGrid = kit.projectiles.grid()
	var reached: float = hand.distance_to(grid.clip_to_walls(hand, hand + dir * far))
	if reached < far - 0.01:
		far = maxf(reached - spell.radius, minf(HEAD_START, reached * 0.5))
	if grid.has_holes():
		var back: float = far
		while back > HEAD_START and grid.is_hole(hand + dir * back):
			back -= FLOOR_STEP
		if grid.is_hole(hand + dir * back):
			# All pit ahead: right before its caster, as by a wall, on the floor there is (over a pit itself: there all the same).
			var near: float = minf(far, HEAD_START * 0.5)
			back = near
			while back > 0.0 and grid.is_hole(hand + dir * back):
				back -= 1.0
			back = back if back > 0.0 else near
		far = back
	return hand + dir * far


## How high over the floor the ball is, `x` (0 to 1) of its way over: heaved up behind, rising a little, then down hard. For
## looks only.
static func height_at(x: float) -> float:
	return lerpf(HEAVED, 0.0, x * x) + ARC * DMath.sin(PI * x)


## The share of the way home it has come, `x` (0 to 1) of the haul's time in: gathering speed.
static func haul_share(x: float) -> float:
	return HAUL_FROM * x + (1.0 - HAUL_FROM) * x * x


## Runs smash `at` on by `delta`: held by its caster through its wind-up, then its ball over, down and home.
func _step_row(at: int, delta: float) -> void:
	_sm_age[at] += delta
	var born: int = _sm_born[at]
	var hand_was: Vector2 = _sm_hold[at]
	_follow(at)
	if not _still(at, born):
		return
	_sm_hold[at] = _hold_at(at)
	var x: float = (_sm_age[at] - _sm_wind[at]) / _sm_life[at]
	if x < 0.0:
		_aim(at)
		return
	if _sm_leg[at] == WINDING:
		_aim(at)
		_sm_leg[at] = OVER
	else:
		_bend(at, hand_was)
		if not _still(at, born):
			return
	if _sm_leg[at] == OVER:
		_sm_at[at] = _sm_from[at].lerp(_sm_land[at], minf(x / AIR_SHARE, 1.0))
	_drive_staff(at, x)
	if _sm_leg[at] == OVER and x >= AIR_SHARE:
		_sm_leg[at] = DOWN
		_slam(at)
		if not _still(at, born):
			return
	if _sm_leg[at] == DOWN and x >= AIR_SHARE + LIE_SHARE:
		_sm_leg[at] = HOME
		# A new list, not a cleared one: a strike under way still holds the old one.
		_sm_struck[at] = []
		_show(HAUL_CUE, at, _sm_at[at].direction_to(_sm_origin[at]), _sm_spell[at].radius)
	if _sm_leg[at] == HOME:
		_haul(at, x, delta)
		if x >= 1.0 and _still(at, born):
			_end(at, true)


## Puts smash `at`'s hand where its caster holds it now: the hand of its body (one with no aim any more, down or gone, ends it
## quietly), or the shot that cast it while that flies.
func _follow(at: int) -> void:
	var caster: int = _sm_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _sm_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_sm_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _sm_caster_seq[at]:
			_sm_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_sm_caster[at] = SpellRuntime.CASTER_POINT


## Lays smash `at`'s chain anew, its hand having gone from `hand_was` to where it is now: a wall now between the hand and the
## chain's last corner (the ball's end, with none) makes the place the hand just left a corner of it; one the chain no longer
## needs is let go. A hand gone where no chain follows (a teleport past a wall) lets go of the ball.
func _bend(at: int, hand_was: Vector2) -> void:
	var grid: RoomGrid = kit.projectiles.grid()
	var hand: Vector2 = _sm_hold[at]
	var end: Vector2 = _sm_land[at] if _sm_leg[at] == OVER else _sm_at[at]
	if grid.line_clear(hand, end):
		if not _sm_bends[at].is_empty():
			_sm_bends[at] = PackedVector2Array()
		return
	var by: Vector2 = hand_was
	if not grid.line_clear(hand_was, hand):
		by = _elbow(hand_was, hand)
		if not by.is_finite():
			_end(at, false)
			return
	# (A list of its own once it changes: packed arrays in an array are shared.)
	var bends: PackedVector2Array = _sm_bends[at]
	var last: Vector2 = bends[bends.size() - 1] if not bends.is_empty() else end
	if not grid.line_clear(hand, last) and not hand_was.is_equal_approx(hand):
		if grid.line_clear(by, last):
			bends = bends.duplicate()
			bends.append(by)
			_sm_bends[at] = bends
		elif grid.line_clear(hand_was, last):
			bends = bends.duplicate()
			bends.append(hand_was)
			bends.append(by)
			_sm_bends[at] = bends
	while bends.size() > 1 and grid.line_clear(hand, bends[bends.size() - 2]):
		bends = bends.slice(0, bends.size() - 1)
		_sm_bends[at] = bends
	while bends.size() > 1 and grid.line_clear(bends[1], end):
		bends = bends.slice(1)
		_sm_bends[at] = bends


## Where a chain lies round a wall's corner cut by the straight way from `from` to `to`: a hand comes out of a wall, or goes
## into one, a step up or down from its feet while it walks past the corner (`_hold_at`), so one of the two square ways round
## is clear. INF when neither is (a teleport past a wall).
func _elbow(from: Vector2, to: Vector2) -> Vector2:
	var grid: RoomGrid = kit.projectiles.grid()
	var down_first := Vector2(from.x, to.y)
	if grid.line_clear(from, down_first) and grid.line_clear(down_first, to):
		return down_first
	var across_first := Vector2(to.x, from.y)
	if grid.line_clear(from, across_first) and grid.line_clear(across_first, to):
		return across_first
	return Vector2.INF


## The staff of the smash that plays it points along its chain, all the way once the ball is down, while its animation is
## still the one this smash began; its form lets go of its ball (`StaffPoses.land_at`).
func _drive_staff(at: int, x: float) -> void:
	if not _on_staff(at):
		return
	kit.turn_staff(_sm_actor[at], _turn_to_chain(at) * minf(x / AIR_SHARE, 1.0))
	poses.land_at(_sm_tag[at], _sm_at[at] - _sm_origin[at])


## How far (radians, on screen) smash `at`'s aim turns to point along its chain: at its last corner, or where its ball comes
## down or is.
func _turn_to_chain(at: int) -> float:
	var ball: Vector2 = _sm_land[at] if _sm_leg[at] <= OVER else _sm_at[at]
	var to: Vector2 = (_sm_bends[at][_sm_bends[at].size() - 1] if not _sm_bends[at].is_empty() else ball) - _sm_origin[at]
	if to.length() < HEAD_START * 0.5:
		to = _sm_dir[at]
	return DMath.atan2(_sm_dir[at].x * to.y - _sm_dir[at].y * to.x, _sm_dir[at].dot(to))


## Smash `at`'s ball comes down where it is: its cue, the shots of other teams there, every body `slam_reach` round it struck
## outward from it, then its `blast` and its `on expire` payload, along its aim.
func _slam(at: int) -> void:
	var born: int = _sm_born[at]
	var point: Vector2 = _sm_at[at]
	var spell: CompiledSpell = kit.beds().lent_at(_sm_spell[at], point)
	_sm_spell[at] = spell
	var tag: int = _sm_tag[at]
	var actor: int = _sm_actor[at]
	var reach: float = slam_reach(spell)
	_show(SLAM_CUE, at, _sm_dir[at], reach)
	if _guards(at):
		_guard(at, kit.projectiles.shots_in_wedge(actor, point, _sm_dir[at], 1, -PI, PI, reach))
	if not _still(at, born):
		return
	var found: int = kit.projectiles.sweep(actor, point, _sm_dir[at], 1, -PI, PI, reach, SpellRuntime.LOW_HITS, _spared(at))
	if found > 0:
		kit.strike(spell, tag, actor, found, _sm_struck[at], point, _sm_chain[at], _sm_prev[at], spell.echo_hit if _sm_echo[at] != 0 else null)
		if not _still(at, born):
			return
	kit.land(spell, tag, actor, point)
	if _still(at, born) and spell.fires_on(TriggerBase.Event.EXPIRE):
		kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, point, _sm_dir[at], null)


## Hauls smash `at`'s ball on along its chain to where it is `x` of its life in (`delta` after the last step): as much of the
## chain still out as the haul has left to come, so it is home as its life ends however its caster walks. It strikes and
## guards what it passes and touches the floor on its way.
func _haul(at: int, x: float, delta: float) -> void:
	var born: int = _sm_born[at]
	var haul: float = 1.0 - AIR_SHARE - LIE_SHARE
	var now: float = clampf((x - AIR_SHARE - LIE_SHARE) / haul, 0.0, 1.0)
	var was: float = clampf(now - delta / _sm_life[at] / haul, 0.0, 1.0)
	var left: float = maxf(chain_length(at) - HEAD_START, 0.0)
	var go: float = left * (haul_share(now) - haul_share(was)) / maxf(1.0 - haul_share(was), 0.0001)
	while go > 0.0:
		var corner: bool = not _sm_bends[at].is_empty()
		var to: Vector2 = _sm_bends[at][0] if corner else _sm_hold[at]
		var from: Vector2 = _sm_at[at]
		var next: Vector2 = from.move_toward(to, go)
		go -= maxf(from.distance_to(next), 0.001)
		_sm_at[at] = next
		if corner and next.is_equal_approx(to):
			var bends: PackedVector2Array = _sm_bends[at].duplicate()
			bends.remove_at(0)
			_sm_bends[at] = bends
		elif not corner and next.is_equal_approx(to):
			go = 0.0
		_drag(at, from)
		if not _still(at, born):
			return


## Smash `at`'s ball was dragged from `from` to where it is now.
func _drag(at: int, from: Vector2) -> void:
	var to: Vector2 = _sm_at[at]
	if to.is_equal_approx(from):
		return
	if not kit.projectiles.grid().line_clear(from, to):
		# A wall raised in its way: it stops there, its chain let go.
		_sm_at[at] = from
		_end(at, false)
		return
	var born: int = _sm_born[at]
	var spell: CompiledSpell = kit.beds().lent_along(_sm_spell[at], from, to)
	_sm_spell[at] = spell
	kit.pass_floor(spell, _sm_tag[at], _sm_actor[at], from, to)
	if _still(at, born) and _guards(at):
		_guard(at, kit.projectiles.shots_on_segment(_sm_actor[at], from, to, spell.radius))
	if not _still(at, born):
		return
	var heading: Vector2 = from.direction_to(to)
	var pieces: int = clampi(ceili(from.distance_to(to) / maxf(spell.radius, 1.0)), 1, SWEEPS_MOST)
	for i in pieces:
		_plough(at, from.lerp(to, float(i + 1) / float(pieces)), heading)
		if not _still(at, born):
			return


## Smash `at`'s ball, going `heading`, is at `centre`: it strikes whom it touches there and has not struck on its way home,
## shoving each off to the side of its way that it stands on.
func _plough(at: int, centre: Vector2, heading: Vector2) -> void:
	var spell: CompiledSpell = _sm_spell[at]
	var projectiles: SpellRuntime.ProjectilesScript = kit.projectiles
	var found: int = projectiles.sweep(_sm_actor[at], centre, heading, 1, -PI, PI, spell.radius, SpellRuntime.LOW_HITS, _spared(at))
	if found == 0:
		return
	_hit_nodes.clear()
	_hit_points.clear()
	_hit_ways.clear()
	for i in found:
		var node: Node = projectiles.sweep_nodes[i]
		if _sm_struck[at].has(node):
			continue
		var body: Vector2 = projectiles.target_centre(node)
		var aside: Vector2 = heading.orthogonal()
		if aside.dot(body - centre) < 0.0:
			aside = -aside
		var way: Vector2 = (aside + heading * SHOVE_ALONG).normalized()
		_hit_nodes.append(node)
		# Struck on the side of it the shove comes from: a hit pushes a body away from its point (`Combat`).
		_hit_points.append(body - way * TOUCH)
		_hit_ways.append(way)
	if not _hit_nodes.is_empty():
		kit.strike_bodies(spell, _sm_tag[at], _sm_actor[at], _hit_nodes, _hit_points, _hit_ways, _hit_nodes.size(), _sm_struck[at], centre, _sm_chain[at], _sm_prev[at], spell.echo_later_hit if _sm_echo[at] != 0 else spell.later_hit)


## The body smash `at` spares, if any (`CarrierKit.spared`).
func _spared(at: int) -> Node:
	return kit.spared(_sm_spell[at], _sm_source[at] if is_instance_valid(_sm_source[at]) else null)


## Whether smash `at` stops or turns shots: it deflects, or its shield has charges.
func _guards(at: int) -> bool:
	return _sm_shield[at] > 0 or _sm_spell[at].behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0


## Smash `at` meets the `found` shots of other teams just looked up: deflected off its ball, else stopped while its shield has
## charges (melee I3).
func _guard(at: int, found: int) -> void:
	var deflects: bool = _sm_spell[at].behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	_sm_shield[at] = kit.guard(found, _sm_actor[at], _sm_tag[at], deflects, _sm_shield[at], _sm_at[at], Vector2.INF, id())


## Shows `cue` where smash `at`'s ball is, `size` big along `way`, with its cards.
func _show(cue: StringName, at: int, way: Vector2, size: float) -> void:
	if kit.events == null:
		return
	kit.set_cue_tag(_sm_tag[at])
	kit.events.cue_shown.emit(_sm_actor[at], cue, _sm_at[at], way, size, _sm_spell[at].tint, _sm_spell[at].look)
	kit.set_cue_tag(0)


## Whether row `at` is still the smash born `born` (what it set off may have ended it, and started another in its row).
func _still(at: int, born: int) -> bool:
	return _sm_on[at] != 0 and _sm_born[at] == born


## Smash `at` is over. With `finished` (its ball home), its end cue (the click) happens there. One ended early (a rebuild, its
## wizard down) ends quietly.
func _end(at: int, finished: bool) -> void:
	if _sm_on[at] == 0:
		return
	_sm_on[at] = 0
	var spell: CompiledSpell = _sm_spell[at]
	var tag: int = _sm_tag[at]
	var actor: int = _sm_actor[at]
	if _on_staff(at):
		kit.turn_staff(actor, _turn_to_chain(at))
		poses.land_at(tag, Vector2.INF)
	_sm_spell[at] = null
	_sm_source[at] = null
	# A new list, not a cleared one: a strike under way when a hit handler ended it still holds the old one.
	_sm_struck[at] = []
	_sm_bends[at] = PackedVector2Array()
	if finished and spell != null and kit.events != null:
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, _sm_at[at], _sm_origin[at].direction_to(_sm_at[at]), spell.radius, spell.tint, spell.look)
	kit.shot_ended(tag)


## True while smash `at` plays its caster's staff: it began that animation and no newer cast has taken it over.
func _on_staff(at: int) -> bool:
	return _sm_drives[at] != 0 and poses.started_at(_sm_actor[at]) == _sm_posed_at[at]


## How long smash `at`'s chain lies along the floor, from its ball round its corners to its hand.
func chain_length(at: int) -> float:
	var length: float = 0.0
	var from: Vector2 = _sm_at[at]
	for corner in _sm_bends[at]:
		length += from.distance_to(corner)
		from = corner
	return length + from.distance_to(_sm_hold[at])


## Where the ball of row `at` is now, while it is the smash born `born` (a live carrier's place, for its timer and `on hurt`
## payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return _sm_at[at] if at >= 0 and at < _sm_on.size() and _still(at, born) else Vector2.INF


## The way a payload of smash `at` leaves while it lasts: outward from the hand through its ball, so one never crosses its
## caster; along its aim while that is behind it.
func tip_way(at: int, born: int) -> Vector2:
	if at < 0 or at >= _sm_on.size() or not _still(at, born):
		return Vector2.ZERO
	var out: Vector2 = _sm_at[at] - _sm_origin[at]
	return out.normalized() if out.length() > 1.0 and _sm_leg[at] > OVER else _sm_dir[at]


## Makes room for `size` rows (the new ones off, each with its own lists).
func _grow(size: int) -> void:
	var old: int = _sm_on.size()
	_sm_on.resize(size)
	_sm_born.resize(size)
	_sm_spell.resize(size)
	_sm_source.resize(size)
	_sm_tag.resize(size)
	_sm_actor.resize(size)
	_sm_caster.resize(size)
	_sm_caster_seq.resize(size)
	_sm_origin.resize(size)
	_sm_hold.resize(size)
	_sm_dir.resize(size)
	_sm_age.resize(size)
	_sm_wind.resize(size)
	_sm_life.resize(size)
	_sm_leg.resize(size)
	_sm_from.resize(size)
	_sm_land.resize(size)
	_sm_at.resize(size)
	_sm_echo.resize(size)
	_sm_chain.resize(size)
	_sm_prev.resize(size)
	_sm_shield.resize(size)
	_sm_drives.resize(size)
	_sm_posed_at.resize(size)
	for i in range(old, size):
		_sm_struck.append([])
		_sm_bends.append(PackedVector2Array())


## Ends the smashes of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _sm_on.size():
		if _sm_on[at] != 0 and _sm_tag[at] == tag:
			_end(at, false)


## Every smash gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_sm_on.fill(0)
	_sm_spell.fill(null)
	_sm_source.fill(null)
	for at in _sm_struck.size():
		_sm_struck[at] = []
		_sm_bends[at] = PackedVector2Array()


## The smashes of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _sm_on.size():
		if _sm_on[at] != 0 and _sm_actor[at] == actor:
			_end(at, false)


func in_hand(actor: int) -> bool:
	for at in _sm_on.size():
		if _sm_on[at] != 0 and _sm_actor[at] == actor:
			return true
	return false


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.put_off(_sm_on, _sm_actor, _sm_posed_at)
	rows.park(_sm_on, _sm_actor, _sm_born)


## Runs every live smash on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _sm_next_born
	for at in _sm_on.size():
		if _sm_on[at] != 0 and _sm_born[at] < first_new:
			kit.cast_as(_sm_caster[at], _sm_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live smash no staff holds: its hand where the smash is held, its staff heaving the ball through the
## smash's own wind-up, then bare while that is out. A cast's other balls need no echo of the staff: each is drawn, with its
## chain, on its own (`read_view`).
func add_stand_ins(view: StandInView) -> void:
	for at in _sm_on.size():
		if _sm_on[at] == 0 or not Carrier.stood_in(_sm_caster[at], _sm_actor[at]):
			continue
		var hand: Vector2 = _sm_origin[at]
		var out: Vector2 = _sm_at[at] - hand if _sm_leg[at] != WINDING else Vector2.INF
		view.fill(view.add(_sm_born[at]), poses, _sm_spell[at], _sm_age[at], _sm_wind[at], _sm_dir[at], StaffPoses.up_side(_sm_dir[at]), _sm_actor[at], hand, out, SpellRuntime.body_of(_sm_caster[at], _sm_actor[at]))


## What a viewer may know of the balls out now, into `view` (Feel's `smash_looks.gd`, through `SpellsView.smashes`).
func read_view(view: SmashView) -> void:
	var out: int = 0
	for at in _sm_on.size():
		if _sm_on[at] != 0 and _sm_leg[at] != WINDING:
			out += 1
	view.hold(out)
	view.balls = 0
	for at in _sm_on.size():
		if _sm_on[at] == 0 or _sm_leg[at] == WINDING:
			continue
		var spell: CompiledSpell = _sm_spell[at]
		var x: float = clampf((_sm_age[at] - _sm_wind[at]) / _sm_life[at], 0.0, 1.0)
		var r: int = view.balls
		view.balls += 1
		view.id[r] = _sm_born[at]
		view.caster[r] = _sm_actor[at]
		view.held[r] = 0 if Carrier.stood_in(_sm_caster[at], _sm_actor[at]) else 1
		view.echoed[r] = _sm_echo[at]
		view.tag[r] = _sm_tag[at]
		view.look[r] = spell.look
		view.core[r] = spell.tint
		view.grown[r] = maxf(spell.radius_scale, 0.5)
		view.leg[r] = _sm_leg[at]
		view.over[r] = minf(x / AIR_SHARE, 1.0)
		view.home[r] = clampf((x - AIR_SHARE - LIE_SHARE) / (1.0 - AIR_SHARE - LIE_SHARE), 0.0, 1.0)
		view.way[r] = _sm_dir[at]
		view.hand[r] = _sm_origin[at]
		view.at[r] = _sm_at[at]
		view.pit[r] = 1 if kit.projectiles.grid().is_hole(_sm_at[at]) else 0
		var bends: PackedVector2Array = _sm_bends[at]
		view.bends[r] = mini(bends.size(), SmashView.BENDS)
		for n in SmashView.BENDS:
			# (Past the most: its first ones, and its last, by the hand. Past its own: none, never one of a frame before.)
			view.bend[r * SmashView.BENDS + n] = bends[n if n < SmashView.BENDS - 1 else bends.size() - 1] if n < view.bends[r] else Vector2.INF


## Live smashes over every caster; and of row `at`: whether it is on, the leg it is on, where its ball is, comes down, and the
## corners its chain lies round, for tests.
func smash_count() -> int:
	return _sm_on.count(1)


func smash_on(at: int) -> bool:
	return at >= 0 and at < _sm_on.size() and _sm_on[at] != 0


func leg_of(at: int) -> int:
	return _sm_leg[at]


func ball_of(at: int) -> Vector2:
	return _sm_at[at]


func landing_of(at: int) -> Vector2:
	return _sm_land[at]


func bends_of(at: int) -> PackedVector2Array:
	return _sm_bends[at]


## A smash of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
