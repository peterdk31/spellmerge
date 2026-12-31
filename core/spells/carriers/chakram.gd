class_name CarrierChakram
extends Carrier
## Melee: the staff's head becomes a ring blade (its card's `staff_form`, "chakram") as it winds up,
## then is thrown and caught. The owner, 2026-12-17: "The staff's head becomes a ring blade, thrown
## and caught: it flies out, hangs spinning for a moment, then cuts its way back to your hand. The
## staff shows without its head while the ring is out; the ring returns to it. It hits on the way out
## and on the way back."
##
## Its flight is its `lifetime`, in three legs: out along the aim locked at the cast, slowing to a
## stop at its reach (`ray_length`, short of a wall) over OUT_SHARE; hanging there spinning over
## HANG_SHARE; then back to where its caster's staff is now (its hand, as it walked), speeding up into
## the catch, over the rest. Each step it strikes every body its ring passed (its card's `radius`
## round it) that it has not struck on this leg: once on the way out (its hang is still the way out),
## once more on the way back. Its `blast` and `on expire` go off where it hangs, as it turns back.
##
## Its rows: the live throws, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`, `clear`), as a flail's. Its strikes go
## through the runtime as a flail's (`CarrierKit.strike`), so its cards, payloads and chains work as
## a shot's do, but Chain: a ring that chains flies on to the next foe itself (`_chain_on`). Its look is the staff's: where the ring is, from the hand, is the point its animation
## strikes (`StaffPoses.land_at`), which the chakram form draws the ring at (`StaffChakram`), the staff
## drawn without its head the while. A ring
## whose staff a newer cast took over while it flies (several thrown in a row, the owner, 2026-12-18)
## is drawn on its own until it is caught (`on_staff`, `StandInView.add_ring`).


## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_ck_source", &"_ck_struck"]

## The rows it starts with; more when every one is on (no throw ends another).
const ROWS_START: int = 4
## The shares of its flight spent going out (slowing to a stop), hanging (spinning where it stopped)
## and, the rest, coming back (speeding up into the catch).
const OUT_SHARE: float = 0.38
const HANG_SHARE: float = 0.22
## Where the ring sits from the hand while it is on the staff (pixels): about the staff's drawn tip,
## where it leaves from and is caught.
const HEAD_START: float = 14.0
## The speed its card's `lifetime` is timed for (its card's `speed`): a faster spell flies its
## throw in as much less time (`flight_life`).
const SPEED_AT: float = 100.0
## The most pieces one step's way is struck in (each about its ring's radius long, so nothing is
## leapt over when a fast cast throws it faster).
const SWEEPS_MOST: int = 8

## The live throws: for each, the hand it is held by and the aim locked at the cast, which way its
## staff turns (`StaffPoses.up_side`), how long it has run and its wind-up and flight, where it left
## from and where it hangs, where the ring is now, whether it is on its way back, what it hit with,
## its shield charges, and whether it is the one that plays its caster's staff (the first of a cast)
## and when that staff's animation began. The bodies it has struck on this leg (`_ck_struck`) are not
## struck by it again until it turns back. A ring that chains (the owner, 2026-12-18: "Chain should
## always chain the current projectile") flies on to the next foe from each body it hits on its way
## out, `_ck_chain` times: while it flies there (`_ck_chase`, where to; INF for none) its flight's own
## clock waits (`_ck_paused`, the seconds it has waited, or skipped where negative), and once there
## (or when a jump finds no next foe) it comes back from where it is, as it does from where it hangs.
var _ck_on: PackedByteArray = PackedByteArray()
var _ck_born: PackedInt64Array = PackedInt64Array()
var _ck_next_born: int = 0
var _ck_spell: Array[CompiledSpell] = []
var _ck_source: Array[Node] = []
var _ck_tag: PackedInt64Array = PackedInt64Array()
var _ck_actor: PackedInt32Array = PackedInt32Array()
var _ck_caster: PackedInt32Array = PackedInt32Array()
var _ck_caster_seq: PackedInt64Array = PackedInt64Array()
var _ck_origin: PackedVector2Array = PackedVector2Array()
var _ck_dir: PackedVector2Array = PackedVector2Array()
var _ck_side: PackedInt32Array = PackedInt32Array()
var _ck_age: PackedFloat32Array = PackedFloat32Array()
var _ck_wind: PackedFloat32Array = PackedFloat32Array()
## Seconds its flight lasts: its `lifetime`, shorter when its staff casts again before its animation
## is over (`StaffPoses.leave_rates`): it flies out and back that much faster, so the next throw's
## wind-up never cuts it short.
var _ck_life: PackedFloat32Array = PackedFloat32Array()
var _ck_from: PackedVector2Array = PackedVector2Array()
var _ck_far: PackedVector2Array = PackedVector2Array()
var _ck_at: PackedVector2Array = PackedVector2Array()
var _ck_back: PackedByteArray = PackedByteArray()
var _ck_chain: PackedInt32Array = PackedInt32Array()
var _ck_prev: PackedInt64Array = PackedInt64Array()
var _ck_chase: PackedVector2Array = PackedVector2Array()
var _ck_paused: PackedFloat64Array = PackedFloat64Array()
var _ck_hit: Array[HitProfile] = []
var _ck_shield: PackedInt32Array = PackedInt32Array()
var _ck_drives: PackedByteArray = PackedByteArray()
var _ck_posed_at: PackedFloat64Array = PackedFloat64Array()
var _ck_struck: Array[Array] = []
## Whether its hand was emptied (`leave_hand`): it flies home to where that hand was, on its own.
var _ck_loose: PackedByteArray = PackedByteArray()

## The staff animations its carrier plays on the caster's body.
var poses: StaffPoses = null


func id() -> StringName:
	return &"chakram"


## What draws its look: no look of its own (the staff's chakram and its card's cues).
func look_drawer() -> int:
	return LOOK_NONE


## The throws of the runtime `spells` (its bound `chakram` carrier, `Spells.carrier`), for what reads
## its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierChakram:
	return spells.carrier(&"chakram") as CarrierChakram


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.REPEATING | CarrierTraits.GUARD | CarrierTraits.ATTACHED | CarrierTraits.BLOW | CarrierTraits.FLIES


## Its reach, its rings, its spread and its speed: it is thrown along an aim, which the staff's spread
## scatters and Sniper steadies, and a speed card makes the whole throw quicker (`flight_life`; the
## owner, 2026-12-17: "Faster speeds the throw").
func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.SPEED | CarrierNumbers.PASSES


## Its reach stretches how far it is thrown (its `ray_length`), never how long it flies.
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	spell.ray_length *= mult


## Seconds a throw of `spell` flies, out, hanging and back: its `lifetime` at its card's speed
## (SPEED_AT), as much shorter as its cards made it faster (Faster), longer as they made it slower.
static func flight_life(spell: CompiledSpell) -> float:
	return maxf(spell.lifetime, 0.001) * SPEED_AT / maxf(spell.speed, 1.0)


func shield_on_touch() -> bool:
	return true


func poses_itself() -> bool:
	return true


func step_order() -> int:
	return 4


func required_fields() -> Dictionary:
	return {
		"ray_length": "A chakram needs a `ray_length` (how far out it is thrown) above 0.",
	}


func hit_kind() -> StringName:
	return &"swing"


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## A body on its way is hit on the way out and again on the way back.
func hits_per_target(_lifetime: float) -> int:
	return 2


## A chakram's size is its throw's reach too: a bigger one is thrown further.
func scale_reach(spell: CompiledSpell, factor: float) -> void:
	spell.ray_length *= factor


## A held chakram is switched off: it ends quietly.
func switch_off(tag: int) -> void:
	end_of(tag)


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	poses = staff_poses
	_grow(ROWS_START)


## A throw: it leaves once its cast has wound up (the staff's head turning into a ring,
## `Spells._wind_pose`; one no staff holds, a point's or a shot's, winds up on its own after it
## leaves, played by its stand-in: `add_stand_ins`), along `heading`, locked now; out to its reach
## (short of a wall), hanging, and back to its caster's hand (`flight_at`), striking what it passes
## (`_strike_path`); caught, it ends (`_end`). Returns false when it could not start (no direction).
## `caster` and `caster_seq` are who casts it (`Spells._caster`), `echoed` whether it is an echo's
## firing.
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, caster: int, caster_seq: int, echoed: bool) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	var at: int = _ck_on.find(0)
	if at < 0:
		at = _ck_on.size()
		_grow(at * 2)
	var dir: Vector2 = heading.normalized()
	_ck_on[at] = 1
	_ck_born[at] = _ck_next_born
	_ck_next_born += 1
	_ck_spell[at] = spell
	_ck_source[at] = source
	_ck_tag[at] = tag
	_ck_actor[at] = actor
	_ck_caster[at] = caster
	_ck_caster_seq[at] = caster_seq
	_ck_origin[at] = origin
	_ck_dir[at] = dir
	_ck_side[at] = StaffPoses.up_side(dir)
	_ck_age[at] = 0.0
	# A staff's cast wound up before it left (docs/milestones/cast-timing.md): it is thrown now.
	_ck_wind[at] = 0.0
	_ck_life[at] = flight_life(spell)
	_ck_back[at] = 0
	_ck_chain[at] = chain
	_ck_prev[at] = prev
	_ck_chase[at] = Vector2.INF
	_ck_paused[at] = 0.0
	_ck_hit[at] = spell.echo_hit if echoed else null
	_ck_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_ck_drives[at] = 0
	_ck_posed_at[at] = -INF
	_ck_struck[at].clear()
	_ck_loose[at] = 0
	var mine: bool = actor >= 0 and actor < SpellRuntime.ACTORS
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0 and mine and kit.aim_pivot(holder).is_finite():
		_ck_origin[at] = kit.aim_pivot(holder)
	if Carrier.stood_in(caster, actor):
		# No staff winds it up (a point's or a shot's: a Penta copy, a payload; or a body not the
		# actor's own, a totem's): it does on its own, and its stand-in plays it (`add_stand_ins`).
		_ck_wind[at] = StaffPoses.stand_in_wind(spell)
		if holder < 0 and kit.live_caster_shot(caster, caster_seq) < 0:
			_ck_caster[at] = SpellRuntime.CASTER_POINT
	elif mine:
		# The actor's own body throws its staff's head, only for the first ring of a cast (a split's
		# others fly with it, played by their echoes); every ring of its cast flies at its
		# animation's pace (`StaffPoses.leave_rates`).
		var rates: Vector2 = poses.leave_rates(actor, spell, _ck_life[at], true)
		_ck_life[at] /= rates.x
		if poses.started_at(actor) != kit.clock():
			poses.start(actor, spell, tag, _ck_wind[at], _ck_life[at], dir, _ck_side[at], true, rates.y)
			_ck_drives[at] = 1
			_ck_posed_at[at] = poses.started_at(actor)
	_aim_throw(at)
	kit.shot_started(tag)
	_step_row(at, 0.0)
	if _ck_on[at] != 0:
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _ck_born[at], true, _ck_wind[at] + _ck_life[at], head_of(at), dir)
	return true


## Where throw `at` leaves from (the staff's tip on its hand now) and where it hangs: its reach along
## its aim, short of a wall by its ring's radius.
func _aim_throw(at: int) -> void:
	var hand: Vector2 = _ck_origin[at]
	var dir: Vector2 = _ck_dir[at]
	var spell: CompiledSpell = _ck_spell[at]
	_ck_from[at] = hand + dir * HEAD_START
	_ck_at[at] = _ck_from[at]
	var far: Vector2 = hand + dir * maxf(spell.ray_length, HEAD_START)
	if kit.projectiles != null:
		var reached: Vector2 = kit.projectiles.grid().clip_to_walls(hand, far)
		if not reached.is_equal_approx(far):
			# Stopped by a wall: it hangs a ring's radius off it, never nearer the hand than the tip.
			var length: float = maxf(hand.distance_to(reached) - spell.radius, HEAD_START)
			far = hand + dir * length
	_ck_far[at] = far


## Where a ring is `x` (0 to 1) of the way through its flight, thrown from `from` to hang at `far`
## and caught at `catch`: slowing to a stop at `far` over OUT_SHARE, there over HANG_SHARE, then
## speeding up into `catch`.
static func flight_at(x: float, from: Vector2, far: Vector2, catch: Vector2) -> Vector2:
	if x <= 0.0:
		return from
	if x < OUT_SHARE:
		var o: float = x / OUT_SHARE
		return from.lerp(far, 1.0 - (1.0 - o) * (1.0 - o))
	if x < OUT_SHARE + HANG_SHARE:
		return far
	if x >= 1.0:
		return catch
	var b: float = (x - OUT_SHARE - HANG_SHARE) / (1.0 - OUT_SHARE - HANG_SHARE)
	return far.lerp(catch, b * b)


## True while a ring `x` of the way through its flight is on its way back.
static func coming_back(x: float) -> bool:
	return x >= OUT_SHARE + HANG_SHARE


## Runs throw `at` on by `delta`: held by its caster through its wind-up, then out and back.
func _step_row(at: int, delta: float) -> void:
	_ck_age[at] += delta
	_follow(at)
	if _ck_on[at] == 0:
		return
	var spell: CompiledSpell = _ck_spell[at]
	var into: float = _ck_age[at] - _ck_wind[at]
	if into < 0.0:
		# Still on the staff: where it will leave from goes with the hand.
		_aim_throw(at)
		return
	var tag: int = _ck_tag[at]
	var was: Vector2 = _ck_at[at]
	if _ck_chase[at].is_finite():
		_chase_step(at, delta)
		return
	into -= _ck_paused[at]
	var x: float = into / _ck_life[at]
	_ck_at[at] = flight_at(x, _ck_from[at], _ck_far[at], catch_of(at))
	_drive_staff(at, x)
	spell = _cross(at, was)
	# Its ring touches the floor along its way (the floor's first slice).
	kit.pass_floor(spell, tag, _ck_actor[at], was, _ck_at[at])
	if coming_back(x) and _ck_back[at] == 0:
		_turn_back(at)
		if _ck_on[at] == 0 or _ck_spell[at] != spell or _ck_tag[at] != tag:
			return
	_guard(at, was, delta)
	if _ck_on[at] == 0 or _ck_spell[at] != spell or _ck_tag[at] != tag:
		return
	# Nothing is struck on the step it leaves: the ring is still on the staff.
	if into > 0.0:
		_strike_path(at, was)
	if x >= 1.0 and _ck_on[at] != 0 and _ck_spell[at] == spell and _ck_tag[at] == tag and not _ck_chase[at].is_finite():
		_end(at, true)


## Puts throw `at`'s hand where its caster holds it now: the hand of its body (one with no aim any
## more, down or gone, ends it quietly), or the shot that cast it while that flies.
func _follow(at: int) -> void:
	if _ck_loose[at] != 0:
		return
	var caster: int = _ck_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _ck_actor[at])
	if holder >= 0:
		if holder >= SpellRuntime.ACTORS:
			return
		if kit.aim_origin(holder).is_finite():
			_ck_origin[at] = kit.aim_pivot(holder) if kit.aim_pivot(holder).is_finite() else kit.aim_origin(holder)
		elif kit.aim_seen(holder):
			_end(at, false)
	elif caster >= 0:
		if kit.projectiles.is_alive(caster) and kit.projectiles.get_seq_of(caster) == _ck_caster_seq[at]:
			_ck_origin[at] = kit.projectiles.get_position_of(caster)
		else:
			_ck_caster[at] = SpellRuntime.CASTER_POINT


## Where throw `at` is caught: its staff's tip on its hand now, on the side the ring comes from, so
## on its way back it flies straight to its caster's staff from wherever it is (the owner,
## 2026-12-17: "Catch from any side"), cutting what stands behind or beside its caster on the way.
func catch_of(at: int) -> Vector2:
	return _ck_origin[at] + way_to_ring(at) * HEAD_START


## The way from throw `at`'s hand to its ring (its aim while the ring is on the staff).
func way_to_ring(at: int) -> Vector2:
	var out: Vector2 = _ck_at[at] - _ck_origin[at]
	return out.normalized() if out.length() > HEAD_START * 0.5 else _ck_dir[at]


## Throw `at` flew on from `from`: it goes on with what the flower beds on its way lend. Returns its
## spell now.
func _cross(at: int, from: Vector2) -> CompiledSpell:
	var spell: CompiledSpell = kit.beds().lent_along(_ck_spell[at], from, _ck_at[at])
	_ck_hit[at] = kit.beds().hit_as(_ck_spell[at], spell, _ck_hit[at])
	_ck_spell[at] = spell
	return spell


## Throw `at` turns back where it hangs: its `blast` and `on expire` go off there, along its aim, and
## what it struck on its way out may be struck again on its way back.
func _turn_back(at: int) -> void:
	_ck_back[at] = 1
	var struck: Array = _ck_struck[at]
	# New lists, not cleared ones: a strike under way still holds the old one.
	_ck_struck[at] = []
	var spell: CompiledSpell = _ck_spell[at]
	var point: Vector2 = _ck_far[at]
	var tag: int = _ck_tag[at]
	# Its cards send the blow on from who it struck on its way out (`Blow`; its chain is the ring's own).
	Blow.goes_on(kit, self, spell, tag, _ck_actor[at], _ck_origin[at], struck, _ck_hit[at], _ck_source[at] if is_instance_valid(_ck_source[at]) else null)
	if _ck_on[at] == 0 or _ck_spell[at] != spell or _ck_tag[at] != tag:
		return
	kit.land(spell, tag, _ck_actor[at], point)
	if _ck_on[at] != 0 and _ck_spell[at] == spell and spell.fires_on(TriggerBase.Event.EXPIRE):
		kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, _ck_tag[at], _ck_actor[at], point, _ck_dir[at], null)


## The animation of the throw that plays its staff strikes where the ring is (the chakram form draws
## it there), and on its way back, `x` of the way through its flight, its staff turns round the hand
## to meet it (`CarrierKit.turn_staff`), so it is caught on the staff's tip from any side: while that
## animation is still the one this throw began.
func _drive_staff(at: int, x: float) -> void:
	if not on_staff(at):
		return
	if coming_back(x):
		kit.turn_staff(_ck_actor[at], turn_to_ring(at))
	poses.land_at(_ck_tag[at], _ck_at[at] - _ck_origin[at])


## How far (radians, on screen) throw `at`'s aim turns to point at its ring.
func turn_to_ring(at: int) -> float:
	var dir: Vector2 = _ck_dir[at]
	var to: Vector2 = way_to_ring(at)
	return DMath.atan2(dir.x * to.y - dir.y * to.x, dir.dot(to))


## Throw `at` went from `from` to where it is now: it strikes each body its ring passed that it has not
## struck on this leg, along its way, and keeps what it hit with. The way is struck in pieces about its
## ring's radius long, so a fast ring leaps over nothing.
func _strike_path(at: int, from: Vector2) -> void:
	var spell: CompiledSpell = _ck_spell[at]
	var tag: int = _ck_tag[at]
	var to: Vector2 = _ck_at[at]
	if _ck_back[at] == 0 and kit.fronts_up():
		var stopped: Vector2 = kit.front_stop(_ck_actor[at], from, to, spell.radius, tag, _ck_hit[at])
		if stopped.is_finite():
			# A front held up at it (`ShotFronts`) turns it back from there.
			_ck_at[at] = stopped
			_end_chase(at)
			to = stopped
	var way: Vector2 = to - from
	var reach: float = maxf(spell.radius, 1.0)
	var pieces: int = clampi(ceili(way.length() / reach), 1, SWEEPS_MOST)
	var heading: Vector2 = way.normalized() if not way.is_zero_approx() else _ck_dir[at]
	var source: Node = kit.spared(spell, _ck_source[at] if is_instance_valid(_ck_source[at]) else null)
	for i in pieces:
		var centre: Vector2 = from.lerp(to, float(i + 1) / float(pieces))
		var found: int = kit.projectiles.sweep(_ck_actor[at], centre, heading, 1, -PI, PI, spell.radius, SpellRuntime.LOW_HITS, source, true)
		if found == 0:
			continue
		var before: int = _ck_struck[at].size()
		# No chain on the strike: the ring flies on itself (`_chain_on`), never a ray.
		kit.strike(spell, tag, _ck_actor[at], found, _ck_struck[at], centre, 0, 0, _ck_hit[at], heading)
		# A hit handler may have ended this throw (a rebuild) or reused its row.
		if _ck_on[at] == 0 or _ck_spell[at] != spell or _ck_tag[at] != tag:
			return
		if _ck_back[at] == 0 and _ck_struck[at].size() > before and _chain_on(at, centre):
			# It turned to its next foe: the rest of this way is not its way any more.
			return
		if _ck_chase[at].is_finite() and _ck_struck[at].size() > before:
			# It reached the foe it flew to, with no jump left: it comes back from here.
			_end_chase(at)
			return


## Throw `at` hit the last body in its struck list at `centre`, with chain jumps left: it flies on to
## the next foe from there (`CarrierKit.chain_target`), one jump fewer, the bodies it struck forgotten
## but that one (never hit twice in a row). True when it turned; false with no jump left or no foe
## in reach, when it carries on as a ring with no chain.
func _chain_on(at: int, centre: Vector2) -> bool:
	if _ck_chain[at] <= 0:
		return false
	var struck: Array = _ck_struck[at]
	var body: Node2D = struck[struck.size() - 1] as Node2D
	if kit.chain_target(_ck_actor[at], centre, body, _ck_prev[at]) == null:
		return false
	var aim: Vector2 = kit.chain_point()
	_ck_chain[at] -= 1
	_ck_prev[at] = kit.key_of(body)
	# New lists, not cleared ones: a strike under way still holds the old one.
	_ck_struck[at] = [body]
	var from: Vector2 = _ck_at[at]
	# A wall in its way: it flies as far as a ring's radius short of it (and comes back from there).
	if kit.projectiles != null and from.is_finite() and not aim.is_equal_approx(from):
		var reached: Vector2 = kit.projectiles.grid().clip_to_walls(from, aim)
		if not reached.is_equal_approx(aim):
			aim = from + from.direction_to(aim) * maxf(from.distance_to(reached) - _ck_spell[at].radius, 0.0)
	_ck_chase[at] = aim
	return true


## Throw `at` flies on toward the foe its chain picked, at its speed out (`chase_speed`), its flight's
## clock waiting the while (its staff's animation holding with it), striking what it passes; there,
## it comes back.
func _chase_step(at: int, delta: float) -> void:
	var spell: CompiledSpell = _ck_spell[at]
	var tag: int = _ck_tag[at]
	var was: Vector2 = _ck_at[at]
	_pause(at, delta)
	_ck_at[at] = was.move_toward(_ck_chase[at], chase_speed(at) * delta)
	_drive_staff(at, (_ck_age[at] - _ck_wind[at] - _ck_paused[at]) / _ck_life[at])
	spell = _cross(at, was)
	kit.pass_floor(spell, tag, _ck_actor[at], was, _ck_at[at])
	_guard(at, was, delta)
	if _ck_on[at] == 0 or _ck_spell[at] != spell or _ck_tag[at] != tag:
		return
	var goal: Vector2 = _ck_chase[at]
	_strike_path(at, was)
	if _ck_on[at] == 0 or _ck_spell[at] != spell or _ck_tag[at] != tag:
		return
	# Still flying to the same foe, and there: it missed (the foe moved) and comes back.
	if _ck_chase[at] == goal and _ck_at[at].is_equal_approx(goal):
		_end_chase(at)


## How fast throw `at` flies on to a chain's next foe (pixels a second): its mean speed on its way out.
func chase_speed(at: int) -> float:
	return maxf(_ck_spell[at].ray_length, HEAD_START) / maxf(OUT_SHARE * _ck_life[at], 0.001)


## Throw `at`'s chain is done: it hangs no more and comes back from where it is now (its flight's clock
## put at its way back's start).
func _end_chase(at: int) -> void:
	_ck_chase[at] = Vector2.INF
	_ck_far[at] = _ck_at[at]
	_pause(at, (_ck_age[at] - _ck_wind[at] - _ck_paused[at]) - (OUT_SHARE + HANG_SHARE) * _ck_life[at])


## Throw `at`'s flight's clock waits `seconds` more (less, skipping on, where negative), and the
## animation of the staff it plays (`StaffPoses.stretch_strike`) with it, so the ring is drawn there
## as long as it flies.
func _pause(at: int, seconds: float) -> void:
	_ck_paused[at] += seconds
	if on_staff(at):
		poses.stretch_strike(_ck_tag[at], seconds)


## The shots of other teams its ring went over since `from` (and `ahead` seconds of each shot's
## way): deflected off its way (`deflect`), else stopped while its shield has charges (melee I3).
func _guard(at: int, from: Vector2, _ahead: float) -> void:
	var spell: CompiledSpell = _ck_spell[at]
	var deflects: bool = spell.behaviour(ModifierBase.Behaviour.DEFLECT) > 0.0
	if not deflects and _ck_shield[at] <= 0:
		return
	var found: int = kit.projectiles.shots_on_segment(_ck_actor[at], from, _ck_at[at], spell.radius)
	_ck_shield[at] = kit.guard(found, _ck_actor[at], _ck_tag[at], deflects, _ck_shield[at], _ck_at[at], Vector2.INF, id())


## Throw `at` is over. With `finished` (caught), its end cue (the catch) happens on the staff's tip.
## One ended early (a rebuild, its wizard down) ends quietly.
func _end(at: int, finished: bool) -> void:
	if _ck_on[at] == 0:
		return
	_ck_on[at] = 0
	var spell: CompiledSpell = _ck_spell[at]
	var tag: int = _ck_tag[at]
	var actor: int = _ck_actor[at]
	_ck_spell[at] = null
	_ck_source[at] = null
	_ck_hit[at] = null
	# A new list, not a cleared one: a strike under way when a hit handler ended it (and maybe started
	# another throw in this row) still holds the old one, and its late additions go there.
	_ck_struck[at] = []
	# The ring is back on the staff: its animation's form draws it on the tip again, the staff turned
	# to where it was caught, settling from there.
	if on_staff(at):
		if _ck_back[at] != 0:
			kit.turn_staff(actor, turn_to_ring(at))
		poses.land_at(tag, Vector2.INF)
	if finished and spell != null and kit.events != null:
		kit.events.carrier_ended.emit(actor, spell.carrier_card_id, _ck_at[at], _ck_dir[at], spell.radius, spell.tint, spell.look)
	kit.shot_ended(tag)


## Where the ring of throw `at` is now.
func head_of(at: int) -> Vector2:
	return _ck_at[at]


## Where the ring of row `at` is now, while it is the throw born `born` (a live carrier's place, for
## its timer and `on hurt` payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return _ck_at[at] if at >= 0 and at < _ck_on.size() and _ck_on[at] != 0 and _ck_born[at] == born else Vector2.INF


## The way a payload of throw `at` leaves while it lasts: outward from the hand through its ring, so
## one never crosses its caster (as a flail's).
func tip_way(at: int, born: int) -> Vector2:
	if at < 0 or at >= _ck_on.size() or _ck_on[at] == 0 or _ck_born[at] != born:
		return Vector2.ZERO
	var out: Vector2 = _ck_at[at] - _ck_origin[at]
	return out.normalized() if out.length() > 1.0 else _ck_dir[at]


## Makes room for `size` rows (the new ones off, each with its own struck list).
func _grow(size: int) -> void:
	var old: int = _ck_on.size()
	_ck_on.resize(size)
	_ck_born.resize(size)
	_ck_spell.resize(size)
	_ck_source.resize(size)
	_ck_tag.resize(size)
	_ck_actor.resize(size)
	_ck_caster.resize(size)
	_ck_caster_seq.resize(size)
	_ck_origin.resize(size)
	_ck_dir.resize(size)
	_ck_side.resize(size)
	_ck_age.resize(size)
	_ck_wind.resize(size)
	_ck_life.resize(size)
	_ck_from.resize(size)
	_ck_far.resize(size)
	_ck_at.resize(size)
	_ck_back.resize(size)
	_ck_chain.resize(size)
	_ck_prev.resize(size)
	_ck_chase.resize(size)
	_ck_paused.resize(size)
	_ck_hit.resize(size)
	_ck_shield.resize(size)
	_ck_drives.resize(size)
	_ck_loose.resize(size)
	_ck_posed_at.resize(size)
	for i in range(old, size):
		_ck_struck.append([])


## Ends the throws of `tag` quietly (a revoked build, a hold switched off).
func end_of(tag: int) -> void:
	for at in _ck_on.size():
		if _ck_on[at] != 0 and _ck_tag[at] == tag:
			_end(at, false)


## Every throw gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_ck_on.fill(0)
	_ck_spell.fill(null)
	_ck_source.fill(null)
	_ck_hit.fill(null)
	for at in _ck_struck.size():
		_ck_struck[at].clear()


func in_hand(actor: int) -> bool:
	for at in _ck_on.size():
		if _ck_on[at] != 0 and _ck_actor[at] == actor:
			return true
	return false


## The throws of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _ck_on.size():
		if _ck_on[at] != 0 and _ck_actor[at] == actor:
			_end(at, false)


## Its rings in the air fly on and home by themselves; the staff has no head to give for them any more.
func leave_hand(actor: int) -> void:
	for at in _ck_on.size():
		if _ck_on[at] != 0 and SpellRuntime.body_of(_ck_caster[at], _ck_actor[at]) == actor:
			_ck_loose[at] = 1
			_ck_posed_at[at] = -INF


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.put_off(_ck_on, _ck_actor, _ck_posed_at)
	rows.park(_ck_on, _ck_actor, _ck_born)


## Runs every live throw on by `delta` (one started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _ck_next_born
	for at in _ck_on.size():
		if _ck_on[at] != 0 and _ck_born[at] < first_new:
			kit.cast_as(_ck_caster[at], _ck_caster_seq[at])
			_step_row(at, delta)
			kit.cast_done()


## A stand-in for each live throw no staff holds: its hand where the throw is held, its staff's head
## turning into the ring through the throw's own wind-up, then striking where the ring is. An enemy's ring in flight is
## drawn on its own whatever threw it, whole and with a pale edge: each hits as hard as the first, so none is an echo.
func add_stand_ins(view: StandInView) -> void:
	for at in _ck_on.size():
		if _ck_on[at] == 0:
			continue
		var hand: Vector2 = _ck_origin[at]
		var out: bool = _ck_age[at] >= _ck_wind[at]
		# Its animation's age: its flight's clock (which waits while a chain flies it on).
		var age: float = _ck_age[at] - _ck_paused[at] if out else _ck_age[at]
		var ring: Vector2 = _ck_at[at] - hand if out else Vector2.INF
		if out and kit.team(_ck_actor[at]) == SpellRuntime.ActorsScript.TEAM_ENEMIES:
			view.add_ring(_ck_born[at], poses, _ck_spell[at], age, _ck_wind[at], _ck_life[at], _ck_actor[at], _ck_at[at], false, true)
		elif Carrier.stood_in(_ck_caster[at], _ck_actor[at]):
			view.fill(view.add(_ck_born[at]), poses, _ck_spell[at], age, _ck_wind[at], _ck_dir[at], _ck_side[at], _ck_actor[at], hand, ring, SpellRuntime.body_of(_ck_caster[at], _ck_actor[at]))
		else:
			var rank: int = Carrier.echo_rank(poses, at, _ck_caster[at], _ck_on, _ck_born, _ck_tag, _ck_actor, _ck_age, _ck_dir)
			if rank >= 0:
				# A ring its staff does not throw (a Double's other): an echo of a chakram's staff, its
				# ring on its own way.
				Carrier.add_echo(view, poses, _ck_spell[at], _ck_actor[at], _ck_born[at], rank, age, _ck_wind[at], _ck_life[at], _ck_dir[at], _ck_dir[at], _ck_side[at], hand, ring)
			elif out and not on_staff(at):
				# A ring in flight whose staff plays another cast now (a newer throw took the staff
				# while it chases foes or flies home): drawn on its own until it is caught. One its
				# staff never threw (a Double's other) was its echo until then: see-through still.
				view.add_ring(_ck_born[at], poses, _ck_spell[at], age, _ck_wind[at], _ck_life[at], _ck_actor[at], _ck_at[at], _ck_drives[at] == 0)


## True while throw `at`'s ring is drawn by its staff: it is the throw that plays its caster's staff
## and that animation is still the one it began (a newer cast's takes the staff, never the ring: the
## ring is then drawn on its own, `StandInView.add_ring`).
func on_staff(at: int) -> bool:
	return _ck_drives[at] != 0 and poses.started_at(_ck_actor[at]) == _ck_posed_at[at]


## Live throws over every caster, and whether row `at` is one, for tests.
func throw_count() -> int:
	return _ck_on.count(1)


func throw_on(at: int) -> bool:
	return at >= 0 and at < _ck_on.size() and _ck_on[at] != 0


## Where throw `at` hangs, and whether it is on its way back, for tests.
func throw_far(at: int) -> Vector2:
	return _ck_far[at]


func throw_back(at: int) -> bool:
	return _ck_back[at] != 0


## Where throw `at` flies on to for its chain (INF when it is not flying to a foe), and the jumps it
## has left, for tests.
func throw_chase(at: int) -> Vector2:
	return _ck_chase[at]


func throw_chain(at: int) -> int:
	return _ck_chain[at]


## A throw of its own, cast by whoever casts this launch (`Spells._caster`): along its fan's line,
## scattered off it by the staff's spread (`numbers`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, _lifetime: float, chain: int, prev: int) -> int:
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, kit.caster(), kit.caster_seq(), kit.is_echo(spell)) else 0
