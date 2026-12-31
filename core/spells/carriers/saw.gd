class_name CarrierSaw
extends Carrier
## The Saw Disc card's carrier (`&"saw"`; the owner, 2026-12-16: "A spinning disc that rolls along
## the floor and hugs walls round corners, grinding anything it passes with quick repeated hits until
## its life runs out").
##
## A disc that rolls along the floor from the staff's tip along the aim at its `speed`, `radius`
## pixels round, for its life (a held one while it is held). It never bounces off a wall: the first
## wall it meets turns it along the wall (the way of its spin when it meets one head-on), and from
## then on it keeps that wall on that side, round every corner: into a corner it turns away, past a
## corner it rolls round it at its own radius (each step it takes the way most toward its wall that is
## free, `_roll`). A wall it loses (it turned LOST_TURN toward it and touched nothing) lets it go
## straight on again, when straight on is free. A hole in the floor is a wall to it (it rolls on the floor). Each step every body
## it touches (`Projectiles.sweep` round it, as wide as it is) is struck, outward from its middle,
## unless that body was struck by this disc less than HIT_GAP seconds ago (`_grind`): a body it
## passes takes a hit or two, one it pins or rolls along takes one every HIT_GAP. The body it was cast
## from is spared until the disc has left it, as a shot spares its caster; after that it hits it as
## any other (it can roll back round a room into its caster). Its elements pass over the floor
## along its way (`CarrierKit.pass_floor`: a burning disc lights the oil it rolls through). When its
## life is out it stops where it is: its `blast` and `on expire` go off there (with no blast its
## elements spill there), and its card's `end_cue`.
##
## How the cards meet it is its tags alone (docs/CARRIERS.md):
## - **Homing** (`CarrierTraits.STEERABLE`) rolls it at a target: one picked within its homing reach
##   as it is cast, and again each time it lets go of a wall.
## - **Chain** (`CarrierTraits.FLIES`) rolls it on at the next foe from a body it hits (`_chain_on`),
##   free of its wall, as many times as its jumps; every hit card (`CarrierTraits.HIT`) goes with
##   each of its hits.
## - **Hold** keeps it rolling while it is held (`CarrierTraits.DURATION`); timers, `on hurt`,
##   `on recast`, `on near` and `on any cast` fire from where it is now (`LC_ROW`, `tip_of`).
## - Not a `CarrierTraits.PROJECTILE`: it follows walls instead of bouncing (bounce does nothing), and
##   return, spiral, sticky, linger, ghost, plow and `on wall` (it touches a wall all the time) do
##   nothing on it; not an `CarrierTraits.OBJECT` (orbit, magnet, growth and zap ride on none of it);
##   not a `CarrierTraits.GUARD` (it turns no shot).
##
## Its rows: the discs rolling, which it keeps itself (`bind` makes them), starts (`shoot`), runs
## (`step`) and ends (`end_of`, `end_actor`, `switch_off`, `clear`); the looks read them through one
## typed view a frame (`read_view`, a `SawView`). Nothing of the projectile manager's shot loop runs
## it; its roll runs in C++ when the module is loaded (`ShotKernel.saw_roll`, the owner, 2026-12-17:
## "Anything that can be moved into native code and yield better performance should do so"), the
## GDScript here (`_gd_roll_by`) its reference and its fallback, the same to the bit
## (tests/core/test_native_saw.gd compares them byte for byte). So does `step`'s loop for every disc
## whose step needs no GDScript (`ShotKernel.saw_steps`, the owner, 2026-12-18): its caster checked,
## its age, its roll, and its grind's purge and sweep; it hands back, in order, the disc whose step
## needs GDScript (`HAND_*`: homing, the floor, a body to strike, the body it was cast from, its end),
## which steps on here from there (`_step_from`), so every hit goes out in the same order as a disc
## at a time (`_saw_step`, the reference and the fallback; tests/core/test_native_saw.gd plays fights
## both ways and compares every row and every hit in order).

## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_sd_source", &"_sd_struck"]
## Worked out for a call: the native kernel for the roll, whether it was checked and has the step
## loop, the step loop's scratch (`_masks`, `_mask_known`, `_mask_actors`, `_mask_count`, `_hand`)
## and its count of discs handed back (`handed`, the tests').
const DERIVED: Array[StringName] = [&"native", &"_kernel", &"_kernel_checked", &"_kernel_steps", &"_masks", &"_mask_known", &"_mask_actors", &"_mask_count", &"_hand", &"handed"]

## Disc rows made at once; more when every one is rolling.
const ROWS_START: int = 16
## The most pixels it rolls at once: a longer step is rolled in steps this long, so no corner is cut.
const STEP: float = 4.0
## A body it struck is struck again only after this many seconds of touching it: quick repeated
## small hits (about eight a second), never one a frame. A disc passing through a body touches it
## for about a fifth of a second (its width and the body's at its speed): two hits.
const HIT_GAP: float = 0.12
## How finely it tries ways round a wall, radians (6 degrees): each step it takes the way most toward
## its wall that is free, the next try this much further from it. Its drift off a straight wall is
## at most STEP times the sine of this (under half a pixel).
const TURN_STEP: float = PI / 30.0
## The most it turns toward its wall in one step is that step over its radius (round a corner at its
## own radius), never more than this.
const TURN_MOST: float = PI / 2.0
## It has lost its wall once it turned this far toward it without touching it (radians): round a
## corner is a quarter turn, round the end of a thin wall a half; past that the wall is gone.
const LOST_TURN: float = PI * 1.1
## The ages a disc row holds at first for the bodies it struck (`_sd_ages`); more for every row once
## one disc has struck more within HIT_GAP.
const AGES_START: int = 8
## What the native roll (`ShotKernel.saw_roll`) answers when the disc is rolled, and when it refuses
## (nothing written: the GDScript rolls it); else, with homing, what is left of the roll when the disc
## let go of its wall.
const ROLL_DONE: float = -1.0
const ROLL_REFUSED: float = -2.0
## What the native step loop (`ShotKernel.saw_steps`) answers: every disc stepped, or refused
## (nothing written: the GDScript steps them); else the row of the disc it hands back, with `_hand`
## [what to do from (`HAND_*`), what is left of its roll, where its step started (x, y)].
const STEPS_DONE: int = -1
const STEPS_REFUSED: int = -2
## Its actor's hit mask is not worked out yet (`_know_mask`); nothing of its step done.
const HAND_MASK: int = 0
## A disc it does not step (no spell, no actor): its whole step here.
const HAND_WHOLE: int = 1
## It let go of its wall with homing: it homes, rolls the rest, then on as HAND_FLOOR.
const HAND_HOME: int = 2
## Rolled: its elements pass over the floor, then on.
const HAND_FLOOR: int = 3
## Rolled, its struck list purged: it grinds (a body to strike, the body it was cast from, the
## targets' grid to fill), then on.
const HAND_GRIND: int = 4
## Stepped: its life is out.
const HAND_END: int = 5
const HAND_SIZE: int = 4
## `handed`'s count of refusals.
const HANDED_REFUSED: int = HAND_END + 1
## An actor's `_mask_known`: 0 not worked out, 1 worked out, KNOWN_CROSSES and it crosses the void.
const KNOWN_CROSSES: int = 2

## The discs rolling: ROWS_START rows at first, more when every one is on. Each keeps its spell and
## tag, the actor whose card it is, who casts it (`Spells._caster`, and its seq: what its hits are
## cast by), the body it spares until it has left it, where it is and its way, the side its wall is
## on (+1 or -1: the way it turns to go toward it; 0 rolling free), how far it turned toward its
## wall without touching it, its spin (+1 or -1), how far it has rolled, its age and its life, its
## chain and hit for its strikes, whether it touched a wall this step, and the bodies it struck with
## the age it struck each at: row `at`'s ages are `_sd_age_n[at]` of the `_sd_age_room` in
## `_sd_ages` from `at * _sd_age_room`, one array for every row (no array of its own to copy or
## grow each step).
var _sd_on: PackedByteArray = PackedByteArray()
var _sd_born: PackedInt64Array = PackedInt64Array()
var _sd_next_born: int = 0
var _sd_spell: Array[CompiledSpell] = []
var _sd_tag: PackedInt64Array = PackedInt64Array()
var _sd_actor: PackedInt32Array = PackedInt32Array()
var _sd_caster: PackedInt32Array = PackedInt32Array()
var _sd_caster_seq: PackedInt64Array = PackedInt64Array()
var _sd_source: Array[Node] = []
var _sd_at: PackedVector2Array = PackedVector2Array()
var _sd_dir: PackedVector2Array = PackedVector2Array()
var _sd_side: PackedInt32Array = PackedInt32Array()
var _sd_free_turn: PackedFloat32Array = PackedFloat32Array()
var _sd_spin: PackedInt32Array = PackedInt32Array()
var _sd_rolled: PackedFloat32Array = PackedFloat32Array()
var _sd_age: PackedFloat32Array = PackedFloat32Array()
var _sd_life: PackedFloat32Array = PackedFloat32Array()
var _sd_chain: PackedInt32Array = PackedInt32Array()
var _sd_prev: PackedInt64Array = PackedInt64Array()
var _sd_hit: Array[HitProfile] = []
var _sd_grind: PackedByteArray = PackedByteArray()
var _sd_struck: Array[Array] = []
var _sd_ages: PackedFloat32Array = PackedFloat32Array()
var _sd_age_n: PackedInt32Array = PackedInt32Array()
var _sd_age_room: int = AGES_START
## Roll the discs in C++ when the module is loaded (off: the GDScript, `_gd_roll_by`; the tests).
var native: bool = true
var _kernel: Object = null
var _kernel_checked: bool = false
var _kernel_steps: bool = false
## Each actor's hit mask for a disc's sweep (`Projectiles.hits_of`), and whether it is worked out
## (`KNOWN_CROSSES`: and its swing crosses the void); the actors worked out this step, to work out
## again after GDScript stepped a disc (a strike may change them) and forget at the next.
var _masks: PackedInt64Array = PackedInt64Array()
var _mask_known: PackedByteArray = PackedByteArray()
var _mask_actors: PackedInt32Array = PackedInt32Array()
var _mask_count: int = 0
var _hand: PackedFloat64Array = PackedFloat64Array()
## How many discs the native step loop handed back, by `HAND_*`, and how often it refused (at
## HANDED_REFUSED): what the tests read to see each way was taken.
var handed: PackedInt32Array = PackedInt32Array()


func id() -> StringName:
	return &"saw"


## What draws its look: Feel, from one typed read of its discs a frame (`read_view`).
func look_drawer() -> int:
	return LOOK_NONE


## The discs of the runtime `spells` (its bound `saw` carrier, `Spells.carrier`), for what reads its
## own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierSaw:
	return spells.carrier(&"saw") as CarrierSaw


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.FLIES


func keeps_low() -> bool:
	return true


## Its speed, shots and spread, and its reach: a reach card rolls it longer (`stretch_reach`).
func numbers() -> int:
	return CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.REACH


## A reach card rolls it farther: its life is longer, at its speed (it has no `ray_length` to reach).
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	spell.lifetime *= mult


## After the lobs (7).
func step_order() -> int:
	return 8


## Its hits feel like a blade's (`HitProfile.kind`).
func hit_kind() -> StringName:
	return &"swing"


func required_fields() -> Dictionary:
	return {
		"speed": "A saw disc needs a `speed` (how fast it rolls) above 0.",
		"radius": "A saw disc needs a `radius` (how wide it is) above 0.",
	}


## How far it rolls in its life (an AI's sense of it).
func reach_of(spell: CompiledSpell) -> float:
	return spell.speed * spell.lifetime


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	_grow(ROWS_START)


## One disc of a launch, rolling from `origin` along `heading` (with homing, at a target in reach)
## for `lifetime` seconds, sparing `source` until it has left it. A fan's discs spin each their own
## way (shot `n`), so two that meet a wall head-on part along it.
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, n: int, _count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	if not origin.is_finite() or not heading.is_finite() or heading.is_zero_approx():
		return 0
	var at: int = _sd_on.find(0)
	if at < 0:
		at = _sd_on.size()
		_grow(at * 2)
	_sd_on[at] = 1
	_sd_born[at] = _sd_next_born
	_sd_next_born += 1
	_sd_spell[at] = spell
	_sd_tag[at] = tag
	_sd_actor[at] = actor
	_sd_caster[at] = kit.caster()
	_sd_caster_seq[at] = kit.caster_seq()
	_sd_source[at] = source
	_sd_at[at] = _floor_near(origin, spell.radius)
	_sd_dir[at] = heading.normalized()
	_sd_side[at] = 0
	_sd_free_turn[at] = 0.0
	_sd_spin[at] = 1 if n % 2 == 0 else -1
	_sd_rolled[at] = 0.0
	_sd_age[at] = 0.0
	_sd_life[at] = lifetime
	_sd_chain[at] = chain
	_sd_prev[at] = prev
	_sd_hit[at] = spell.echo_hit if kit.is_echo(spell) else null
	_sd_grind[at] = 0
	_sd_struck[at].clear()
	_sd_age_n[at] = 0
	_home(at)
	kit.shot_started(tag)
	if kit.events != null:
		kit.set_cue_tag(tag)
		kit.events.carrier_shown.emit(actor, spell.carrier_card_id, _sd_at[at], _sd_dir[at], spell.radius, spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _sd_born[at], true, lifetime, _sd_at[at], _sd_dir[at])
	return 1


## Where a disc `radius` round cast at `origin` starts: there, or the nearest floor to it when that
## is in a wall (a staff's tip against one).
func _floor_near(origin: Vector2, radius: float) -> Vector2:
	if kit.projectiles == null or not _blocked(origin, radius):
		return origin
	return kit.projectiles.nearest_ground(origin, radius)


## True when a disc `radius` round at `at` would be in a wall, a hole or past the room.
func _blocked(at: Vector2, radius: float) -> bool:
	return kit.projectiles != null and kit.projectiles.circle_blocked(at, radius, true)


## Disc `at` with homing turns its way at a target picked within its homing reach (none in reach:
## it keeps its way).
func _home(at: int) -> void:
	var spell: CompiledSpell = _sd_spell[at]
	if spell.homing_range <= 0.0:
		return
	var goal: Vector2 = kit.pick_target(_sd_actor[at], _sd_at[at], spell.homing_range)
	if goal.is_finite() and not goal.is_equal_approx(_sd_at[at]):
		_sd_dir[at] = _sd_at[at].direction_to(goal)


## Rolls disc `at` on by `length` pixels (STEP at a time; `_roll`): in C++ when the module is loaded
## (`ShotKernel.saw_roll`, which hands back a disc that let go of its wall with homing: it homes here
## and rolls the rest there), else `_gd_roll_by`, the reference the kernel mirrors.
func _roll_by(at: int, length: float) -> void:
	_sd_grind[at] = 0
	_roll_rest(at, length, true)


## `_roll_by` from `left` pixels left of its roll (`whole`: its start).
func _roll_rest(at: int, left: float, whole: bool) -> void:
	var kernel: Object = _native_kernel()
	if kernel != null:
		var radius: float = _sd_spell[at].radius
		var homes: bool = _sd_spell[at].homing_range > 0.0
		while true:
			var rest: float = kernel.call(&"saw_roll", kit.projectiles, self, at, left, whole, homes, radius)
			if rest == ROLL_DONE:
				return
			if rest < 0.0:
				# Refused, nothing written: the GDScript rolls what is left.
				break
			_home(at)
			left = rest
			whole = false
	_gd_roll_by(at, left, whole)


## The native kernel for the roll, once it has checked this script's constants and members (null:
## the GDScript rolls, also when `native` is off, there is no projectile manager or the module has no
## roll).
func _native_kernel() -> Object:
	if not native or kit.projectiles == null:
		return null
	var kernel: Object = kit.projectiles.saw_kernel()
	if kernel == null:
		return null
	if not _kernel_checked:
		_kernel_checked = true
		var wrong: PackedStringArray = kernel.call(&"saw_check", native_constants(), self, kit.projectiles)
		if wrong.is_empty():
			_kernel = kernel
			_kernel_steps = kernel.has_method(&"saw_steps")
		else:
			push_error("Saw: the native ShotKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
	return _kernel


## The constants the kernel checks its own copies against: this script's, and the few it takes from
## other scripts.
static func native_constants() -> Dictionary:
	var constants: Dictionary = (CarrierSaw as Script).get_script_constant_map().duplicate()
	constants.merge({"PI": PI, "TAU": TAU, "WALL_CELL": RoomGrid.WALL_CELL, "CASTER_POINT": SpellRuntime.CASTER_POINT, "GRID_CELL": SpellRuntime.ProjectilesScript.GRID_CELL})
	return constants


## `_roll_by` in GDScript, from `length` pixels left (`whole`: the roll's start): the reference
## `ShotKernel.saw_roll` (native/src/saw_roll.cpp) mirrors line by line, and the fallback. A roll of
## more than one step rolling free with no wall, hole or room's edge anywhere within its reach of this
## whole roll (a square round it a pixel wider, `square_clear`) would find every step's way free: it
## rolls them straight on, as `_roll` would, with one ask for them all (a fast disc's; one of a single
## step asks as `_roll` does, no more).
func _gd_roll_by(at: int, length: float, whole: bool) -> void:
	var left: float = length
	if whole and _sd_side[at] == 0 and left > STEP and kit.projectiles != null and kit.projectiles.square_clear(_sd_at[at], _sd_spell[at].radius + left + 1.0, true):
		var dir: Vector2 = _sd_dir[at]
		while left > 0.0:
			var free_step: float = minf(left, STEP)
			_sd_at[at] = _sd_at[at] + dir * free_step
			_sd_rolled[at] += free_step
			left -= free_step
		return
	while left > 0.0:
		var step: float = minf(left, STEP)
		_roll(at, step)
		left -= step


## One step of disc `at`, `length` pixels (at most STEP): the way it takes is the one most toward
## its wall that is free (rolling free: straight on, or, when that is blocked, the nearest way round,
## its spin's side first, which puts the wall on the other side from then on). Turning toward its
## wall freely for LOST_TURN lets the wall go.
func _roll(at: int, length: float) -> void:
	var spell: CompiledSpell = _sd_spell[at]
	var radius: float = spell.radius
	var from: Vector2 = _sd_at[at]
	var dir: Vector2 = _sd_dir[at]
	var side: int = _sd_side[at]
	# The room grid asked straight (`circle_blocked` with holes, as `_blocked`): a step asks it often.
	var grid: RoomGrid = kit.projectiles.grid() if kit.projectiles != null else null
	if side == 0:
		if not (grid != null and grid.circle_blocked(from + dir * length, radius, true)):
			_sd_at[at] = from + dir * length
			_sd_rolled[at] += length
			return
		# A wall ahead: the nearest way round it, its spin's side first; the wall is on the other.
		var tries: int = ceili(PI / TURN_STEP)
		for k in range(1, tries + 1):
			for flip in 2:
				var way: int = _sd_spin[at] if flip == 0 else -_sd_spin[at]
				var turned: Vector2 = DMath.rotated(dir, TURN_STEP * float(k) * float(way))
				if not (grid != null and grid.circle_blocked(from + turned * length, radius, true)):
					_sd_side[at] = -way
					_sd_free_turn[at] = 0.0
					_sd_grind[at] = 1
					_go(at, turned, length)
					return
		# Shut in on every side: it turns about and waits.
		_sd_dir[at] = -dir
		return
	var most: float = minf(length / maxf(radius, 1.0), TURN_MOST)
	var turn: float = most
	var first: bool = true
	while turn > -PI:
		var turned: Vector2 = DMath.rotated(dir, turn * float(side))
		if not (grid != null and grid.circle_blocked(from + turned * length, radius, true)):
			if first:
				# Free all the way toward the wall: it is rounding a corner, or its wall is gone.
				_sd_free_turn[at] += turn
				if _sd_free_turn[at] >= LOST_TURN and not (grid != null and grid.circle_blocked(from + dir * length, radius, true)):
					# Straight on is free: it lets the wall go (and with homing looks for a target).
					_sd_side[at] = 0
					_sd_free_turn[at] = 0.0
					_go(at, dir, length)
					_home(at)
					return
				if _sd_free_turn[at] >= LOST_TURN:
					# Straight on is a wall too: it keeps to this one.
					_sd_free_turn[at] = 0.0
			else:
				_sd_free_turn[at] = 0.0
				_sd_grind[at] = 1
			_go(at, turned, length)
			return
		first = false
		turn -= TURN_STEP
	# A dead end narrower than it: it turns about, the wall on its other side.
	_sd_dir[at] = -dir
	_sd_side[at] = -side
	_sd_grind[at] = 1


## Disc `at` rolls `length` pixels along `way` (unit), its way from now on.
func _go(at: int, way: Vector2, length: float) -> void:
	# Kept a unit way however many turns it takes (no drift in its speed).
	way = way.normalized()
	_sd_dir[at] = way
	_sd_at[at] += way * length
	_sd_rolled[at] += length


## Disc `at` strikes every body it touches now that it has not struck in the last HIT_GAP seconds,
## outward from its middle; the body it was cast from not until it has left it.
func _grind(at: int) -> void:
	if kit.projectiles == null:
		return
	var spell: CompiledSpell = _sd_spell[at]
	var age: float = _sd_age[at]
	var struck: Array = _sd_struck[at]
	var base: int = at * _sd_age_room
	# Those struck long enough ago may be struck again.
	var kept: int = 0
	# The two lists are one pair; never read past the shorter.
	for i in mini(struck.size(), _sd_age_n[at]):
		if age - _sd_ages[base + i] < HIT_GAP and is_instance_valid(struck[i]):
			struck[kept] = struck[i]
			_sd_ages[base + kept] = _sd_ages[base + i]
			kept += 1
	struck.resize(kept)
	_sd_age_n[at] = kept
	var centre: Vector2 = _sd_at[at]
	var source: Node = _sd_source[at]
	if source != null and (not is_instance_valid(source) or _has_left(at, source)):
		source = null
		_sd_source[at] = null
	var found: int = kit.projectiles.sweep(_sd_actor[at], centre, _sd_dir[at], 1, -PI, PI, spell.radius, SpellRuntime.LOW_HITS, source, true, 0.0, false)
	if found > 0:
		var tag: int = _sd_tag[at]
		# Its hits go its way (their `on hit` payloads too), not outward from its middle: once it has
		# passed a body, outward would be back toward its caster.
		var before: int = struck.size()
		# No chain on the strike: the disc rolls on to the next foe itself (`_chain_on`), never a ray.
		kit.strike(spell, tag, _sd_actor[at], found, struck, centre, 0, 0, _sd_hit[at], _sd_dir[at])
		# What its hits set off may have ended it (a revoked build) or taken its row.
		if _sd_on[at] == 0 or _sd_spell[at] != spell or _sd_tag[at] != tag:
			return
		# The bodies it struck now, at its age now.
		var have: int = struck.size()
		if have > _sd_age_room:
			_widen_ages(have)
		base = at * _sd_age_room
		for i in range(_sd_age_n[at], have):
			_sd_ages[base + i] = age
		_sd_age_n[at] = maxi(_sd_age_n[at], have)
		if have > before:
			_chain_on(at, struck[have - 1] as Node2D)


## Disc `at` hit `body` with chain jumps left: it lets go of its wall and rolls on at the next foe
## in reach of it (`CarrierKit.chain_target`), one jump fewer. With none in reach it rolls on as one
## with no chain (its jumps stay for its next hit).
func _chain_on(at: int, body: Node2D) -> void:
	if _sd_chain[at] <= 0 or body == null:
		return
	var from: Vector2 = _sd_at[at]
	if kit.chain_target(_sd_actor[at], from, body, _sd_prev[at]) == null:
		return
	var aim: Vector2 = kit.chain_point()
	if not aim.is_finite() or aim.is_equal_approx(from):
		return
	_sd_chain[at] -= 1
	_sd_prev[at] = kit.key_of(body)
	_sd_dir[at] = from.direction_to(aim)
	_sd_side[at] = 0
	_sd_free_turn[at] = 0.0


## True once disc `at` no longer touches `body` (the body it was cast from).
func _has_left(at: int, body: Node) -> bool:
	var to: Vector2 = kit.projectiles.target_centre(body) - _sd_at[at]
	var near: float = HitShape.gap(-to, kit.projectiles.target_half(body)) - kit.projectiles.target_round(body)
	return near > _sd_spell[at].radius


## Runs disc `at` on by `delta`: it rolls, its elements pass over the floor it rolled, it grinds
## what it touches, and it stops once its life is out.
func _saw_step(at: int, delta: float) -> void:
	var spell: CompiledSpell = _sd_spell[at]
	var from: Vector2 = _sd_at[at]
	_sd_age[at] += delta
	_roll_by(at, spell.speed * delta)
	_rolled(at, spell, from, HAND_FLOOR)


## Disc `at`'s step on from `stage` (a `HAND_*` past HAND_HOME) once it has rolled from `from`.
func _rolled(at: int, spell: CompiledSpell, from: Vector2, stage: int) -> void:
	if stage <= HAND_FLOOR:
		if kit.beds().live:
			var given: CompiledSpell = kit.beds().lent_along(spell, from, _sd_at[at])
			_sd_hit[at] = kit.beds().hit_as(spell, given, _sd_hit[at])
			_sd_spell[at] = given
			spell = given
		kit.pass_floor(spell, _sd_tag[at], _sd_actor[at], from, _sd_at[at])
		if _sd_on[at] == 0 or _sd_spell[at] != spell:
			return
	if stage <= HAND_GRIND:
		var stopped: Vector2 = kit.front_stop(_sd_actor[at], from, _sd_at[at], spell.radius, _sd_tag[at], _sd_hit[at])
		if stopped.is_finite():
			# A front held up at it (`ShotFronts`) breaks it, as a shield does a shot.
			_sd_at[at] = stopped
			_end(at, false)
			return
		_grind(at)
	if _sd_on[at] != 0 and _sd_spell[at] == spell and _sd_age[at] >= _sd_life[at]:
		_end(at, true)


## Disc `at`'s step on from where the native loop handed it back (`_hand`): it homes and rolls the
## rest of its roll, or goes on from its floor, its grind or its end.
func _step_from(at: int) -> void:
	var stage: int = int(_hand[0])
	var spell: CompiledSpell = _sd_spell[at]
	var from := Vector2(_hand[2], _hand[3])
	if stage == HAND_HOME:
		_home(at)
		_roll_rest(at, _hand[1], false)
		stage = HAND_FLOOR
	_rolled(at, spell, from, stage)


## Disc `at` is over. With `finished` (its life ran out), its card's `end_cue` shows there and its
## `blast` and `on expire` payload happen where it stopped, along its way (with no blast, its
## elements spill there: `CarrierKit.land`); one ended early ends quietly. The row is off before
## either, so what they set off may roll a disc in it.
func _end(at: int, finished: bool) -> void:
	if _sd_on[at] == 0:
		return
	_sd_on[at] = 0
	var spell: CompiledSpell = _sd_spell[at]
	var tag: int = _sd_tag[at]
	var actor: int = _sd_actor[at]
	var spot: Vector2 = _sd_at[at]
	var way: Vector2 = _sd_dir[at]
	_sd_spell[at] = null
	_sd_hit[at] = null
	_sd_source[at] = null
	_sd_struck[at].clear()
	_sd_age_n[at] = 0
	if finished and spell != null:
		if kit.events != null:
			kit.set_cue_tag(tag)
			kit.events.carrier_ended.emit(actor, spell.carrier_card_id, spot, way, spell.radius, spell.tint, spell.look)
			kit.set_cue_tag(0)
		kit.land(spell, tag, actor, spot)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, spot, way, null)
	kit.shot_ended(tag)


## Makes room for `size` disc rows (the new ones off, each with its own struck lists).
func _grow(size: int) -> void:
	var was: int = _sd_struck.size()
	_sd_on.resize(size)
	_sd_born.resize(size)
	_sd_spell.resize(size)
	_sd_tag.resize(size)
	_sd_actor.resize(size)
	_sd_caster.resize(size)
	_sd_caster_seq.resize(size)
	_sd_source.resize(size)
	_sd_at.resize(size)
	_sd_dir.resize(size)
	_sd_side.resize(size)
	_sd_free_turn.resize(size)
	_sd_spin.resize(size)
	_sd_rolled.resize(size)
	_sd_age.resize(size)
	_sd_life.resize(size)
	_sd_chain.resize(size)
	_sd_prev.resize(size)
	_sd_hit.resize(size)
	_sd_grind.resize(size)
	_sd_age_n.resize(size)
	_sd_ages.resize(size * _sd_age_room)
	for n in range(was, size):
		_sd_struck.append([])


## Room for `wanted` ages in every disc row (`_sd_ages`): each row's moved to its place in the wider
## layout, last row first so none is written over before it is moved.
func _widen_ages(wanted: int) -> void:
	var room: int = maxi(wanted, _sd_age_room * 2)
	var rows: int = _sd_on.size()
	_sd_ages.resize(rows * room)
	for at in range(rows - 1, -1, -1):
		for i in range(_sd_age_n[at] - 1, -1, -1):
			_sd_ages[at * room + i] = _sd_ages[at * _sd_age_room + i]
	_sd_age_room = room


## Where disc `at` is while it is the disc born `born`: where its timer and `on hurt` payloads leave
## from; INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return _sd_at[at] if at >= 0 and at < _sd_on.size() and _sd_on[at] != 0 and _sd_born[at] == born else Vector2.INF


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_sd_on, _sd_actor, _sd_born)


## Runs every disc on by `delta` (one rolled meanwhile, by a payload, waits for the next). Its hits
## are cast by what cast it (a pull on its hit moves that); a shot that cast it and has ended leaves a
## point.
## In C++ when the module is loaded (`ShotKernel.saw_steps`): the discs whose step needs no
## GDScript step there, in order, and each one that does is handed back and steps on here.
func step(delta: float) -> void:
	var first_new: int = _sd_next_born
	var end: int = _sd_on.size()
	# With flower beds in the world each disc is stepped here, to take what one lends (`_rolled`); and with a
	# front held up, to meet it.
	var kernel: Object = _steps_kernel() if not kit.beds().live and not kit.fronts_up() else null
	if kernel != null:
		_forget_masks()
	var at: int = 0
	while at < end:
		if kernel != null:
			var got: int = kernel.call(&"saw_steps", kit.projectiles, self, at, end, first_new, delta, _masks, _mask_known, _hand)
			if got == STEPS_DONE:
				return
			if got == STEPS_REFUSED:
				# Nothing written: the GDScript steps the rest.
				handed[HANDED_REFUSED] += 1
				kernel = null
			else:
				at = got
				var stage: int = int(_hand[0])
				handed[stage] += 1
				if stage == HAND_MASK:
					_know_mask(_sd_actor[at])
					continue
				if stage != HAND_WHOLE:
					kit.cast_as(_sd_caster[at], _sd_caster_seq[at])
					_step_from(at)
					kit.cast_done()
					_know_masks_again()
					at += 1
					continue
		if _sd_on[at] != 0 and _sd_born[at] < first_new:
			if _sd_caster[at] >= 0 and kit.live_caster_shot(_sd_caster[at], _sd_caster_seq[at]) < 0:
				_sd_caster[at] = SpellRuntime.CASTER_POINT
			kit.cast_as(_sd_caster[at], _sd_caster_seq[at])
			_saw_step(at, delta)
			kit.cast_done()
			if kernel != null:
				_know_masks_again()
		at += 1


## The native step loop (`ShotKernel.saw_steps`), or null: the GDScript steps every disc.
func _steps_kernel() -> Object:
	var kernel: Object = _native_kernel()
	if kernel == null or not _kernel_steps:
		return null
	var actors: int = SpellRuntime.ACTORS
	if _masks.size() != actors:
		_masks.resize(actors)
		_mask_known.resize(actors)
		_mask_known.fill(0)
		_mask_actors.resize(actors)
		_mask_count = 0
	if _hand.size() != HAND_SIZE:
		_hand.resize(HAND_SIZE)
	if handed.size() != HANDED_REFUSED + 1:
		handed.resize(HANDED_REFUSED + 1)
	return kernel


## Works out the hit mask of `actor`'s discs' sweeps (`_grind`'s `Projectiles.sweep`: its
## `hits_of` and whether it crosses the void) for the native loop.
func _know_mask(actor: int) -> void:
	if _mask_known[actor] == 0:
		_mask_actors[_mask_count] = actor
		_mask_count += 1
	_masks[actor] = kit.projectiles.hits_of(actor, SpellRuntime.LOW_HITS)
	_mask_known[actor] = KNOWN_CROSSES if kit.projectiles.crosses_void(actor) else 1


## Every mask worked out again: GDScript stepped a disc, and what it set off may have changed one.
func _know_masks_again() -> void:
	for n in _mask_count:
		_know_mask(_mask_actors[n])


## Forgets every mask (a step's start: anything may have changed them since the last).
func _forget_masks() -> void:
	for n in _mask_count:
		_mask_known[_mask_actors[n]] = 0
	_mask_count = 0


## Ends the discs of `tag` quietly (a revoked build).
func end_of(tag: int) -> void:
	for at in _sd_on.size():
		if _sd_on[at] != 0 and _sd_tag[at] == tag:
			_end(at, false)


## A held disc let go: it stops where it is, as when its life runs out.
func switch_off(tag: int) -> void:
	for at in _sd_on.size():
		if _sd_on[at] != 0 and _sd_tag[at] == tag:
			_end(at, true)


## The discs of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _sd_on.size():
		if _sd_on[at] != 0 and _sd_actor[at] == actor:
			_end(at, false)


## Every disc gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_sd_on.fill(0)
	_sd_spell.fill(null)
	_sd_hit.fill(null)
	_sd_source.fill(null)
	for at in _sd_struck.size():
		_sd_struck[at].clear()
	_sd_age_n.fill(0)


## What a viewer may know of the discs rolling now, into `view` (Feel's look: one typed read a
## frame): each disc's id, where it is, its way, the side its wall is on and whether it grinds it
## now, how far it has rolled and its spin, how far through its life it is, its caster, tag, look,
## core colour and size. Allocates nothing once `view` has held as many.
func read_view(view: SawView) -> void:
	view.discs = 0
	for at in _sd_on.size():
		if _sd_on[at] == 0 or _sd_spell[at] == null:
			continue
		var r: int = view.discs
		view.hold(r + 1)
		var life: float = _sd_life[at]
		view.id[r] = _sd_born[at]
		view.at[r] = _sd_at[at]
		view.dir[r] = _sd_dir[at]
		view.side[r] = _sd_side[at]
		view.grind[r] = _sd_grind[at]
		view.turned[r] = _sd_rolled[at] / maxf(_sd_spell[at].radius, 1.0) * float(_sd_spin[at])
		view.share[r] = clampf(_sd_age[at] / life, 0.0, 1.0) if life > 0.0 else 1.0
		view.caster[r] = _sd_actor[at]
		view.tag[r] = _sd_tag[at]
		view.look[r] = _sd_spell[at].look
		view.core[r] = _sd_spell[at].tint
		view.radius[r] = _sd_spell[at].radius
		view.grown[r] = _sd_spell[at].radius_scale
		view.discs = r + 1


## Discs rolling over every caster, how many rows there are, and row `at`'s state, for the tests.
func disc_count() -> int:
	return _sd_on.count(1)


func disc_rows() -> int:
	return _sd_on.size()


func disc_actor(at: int) -> int:
	return _sd_actor[at]


func disc_tag(at: int) -> int:
	return _sd_tag[at]


func disc_on(at: int) -> bool:
	return at >= 0 and at < _sd_on.size() and _sd_on[at] != 0


func disc_at(at: int) -> Vector2:
	return _sd_at[at]


func disc_dir(at: int) -> Vector2:
	return _sd_dir[at]


func disc_side(at: int) -> int:
	return _sd_side[at]


func disc_grinds(at: int) -> bool:
	return _sd_grind[at] != 0


## What is wrong with this state another machine sent, before it is taken (`StateReader`; core/sim/README.md, "The state on the wire").
static func state_problem(state: Dictionary[StringName, Variant], now: Object) -> String:
	var found: String = super(state, now)
	if found == "":
		found = StateForm.rows_problem(state, &"_sd_ages", state[&"_sd_on"].size(), &"_sd_age_room")
	return found if found != "" else StateForm.within_problem(state, &"_sd_age_n", 0, state[&"_sd_age_room"])
