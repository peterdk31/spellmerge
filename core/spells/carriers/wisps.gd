class_name CarrierWisps
extends Carrier
## The Wisp Swarm card's carrier (`&"wisps"`; the owner, 2026-12-16: "Wisp swarm: a loose cloud of
## many tiny, weak motes"; 2026-12-17: "It should just be a swarm that moves around the spot it is
## created. If the homing card is used, the swarms wisps should home").
##
## A launch lets go one swarm, or a whole swarm more for each shot a card adds (+2, +3:
## `CarrierNumbers.SWARMS`, the card's `shots` a swarm, `CompiledSpell.swarm_shots`). The swarms
## fan out over the card's `spread` as a fan of shots does, and each mills around its own spot
## (`_home_of`): MILL_AHEAD of its `ray_length` ahead of the staff's tip along its way, or nearer
## where a wall is in the way. The wisps of a swarm leave the tip together in a fan of their own, a
## loose cloud. A wisp is a tiny, weak thing of its own `radius` that never flies straight:
## - **It drifts out** along its heading at about its `speed` (each its own share of it, `_pace`),
##   its way swaying from side to side (`SWAY`, each wisp at its own phase).
## - **After DRIFT seconds it mills** round its swarm's spot: it follows a point that circles the
##   spot at its own distance (`_wp_ring`), its own speed and spin (MILL_RATE), drawn toward it
##   (MILL_PULL, at most MILL_PACE of its pace), still swaying: a loose, living cloud that stings what
##   comes into it.
## - **With Homing it seeks instead** (`CarrierTraits.STEERABLE`; `CompiledSpell.homing_range`): a
##   foe within its `ray_length` of where it is, picked at random among those in reach (the targets'
##   grid, `ProjectileManager.homing_point`, its own seed a wisp), kept while it stays in reach, so a
##   cloud spreads over a crowd; it turns toward it (TURN) and goes at its full pace. With no foe in
##   reach it slows to a hover (HOVER) and curls round (CURL), looking again each step.
## - **A wall** turns it along the wall (the part of its way into the wall is dropped), never through.
## - **It hits** every body it touches (`Projectiles.sweep` round it, as wide as it is), once each,
##   outward from its middle; the body it was cast from not until it has left it, as a shot spares its
##   caster. Its `pierce` is how many more bodies it may touch before it is spent.
## - **It is spent** when it has hit its last body or its life is out (a held one's is long): its
##   `blast` and `on expire` go off where it is (with no blast its elements touch the floor there,
##   `CarrierKit.land`). It does nothing more, and it fades out where it is over FADE_OUT seconds,
##   drifting on slower, so it never pops out (docs/STYLE.md, "Smooth"); its looks fade it in as well.
##
## **A step in two passes** (`step`): every wisp moves first (`_move_all`: it drifts, mills or seeks,
## sways and slides along the walls, and notes whether a body is near enough to touch, `_wp_near`),
## then each, in row order, stings what it touches and is spent when its life is out (events, so
## GDScript's). So a body that an earlier wisp's sting brings or moves near a wisp in that step is
## stung by it a step later, and a wisp spent by another's sting fades from the next step: the same on
## every machine. The first pass runs in C++ when the module is loaded (`ShotKernel.wisps_move`, the
## owner, 2026-12-17: "Just move it into native code!"), the GDScript here its reference and its
## fallback, the same to the bit (tests/core/test_native_wisps.gd compares them byte for byte).
##
## How the cards meet it is its tags alone (docs/CARRIERS.md):
## - every hit card and Chain (`CarrierTraits.HIT`) go with each wisp's hit;
## - Hold keeps them on while it is held (`CarrierTraits.DURATION`); timers, `on hurt`,
##   `on recast`, `on near` and `on any cast` fire from each wisp where it is (`LC_ROW`, `tip_of`);
## - Homing makes them seek (`CarrierTraits.STEERABLE`); Reach widens how far they look for a foe
##   and how far ahead the swarm mills (its `ray_length`, `CarrierNumbers.REACH`);
## - +2 and +3 make whole swarms more, spread fans them wider, multicasts and a Penta make more
##   swarms; speed makes them quicker; pierce lets each touch more bodies before it is spent.
## - Not a `CarrierTraits.PROJECTILE` (it slides along walls: bounce, return, ghost, linger, spiral,
##   sticky, plow and `on wall` do nothing); not an `CarrierTraits.OBJECT` (orbit, magnet, growth and
##   zap ride on none of it); not a `CarrierTraits.GUARD` (a wisp turns no shot).
##
## Its rows: the wisps, which it keeps itself (`bind` makes them), starts (`launch`, `shoot`), runs
## (`step`) and ends (`end_of`, `end_actor`, `switch_off`, `clear`); the looks read them through one
## typed view a frame (`read_view`, a `WispView`).

## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_wp_source", &"_wp_struck"]
## Worked out each step or kept for a call: the first pass's notes and scratch, and the native kernel.
const DERIVED: Array[StringName] = [&"native", &"_kernel", &"_kernel_checked", &"_wp_near", &"_actor_team", &"_actor_hits", &"_actors"]

## A row's states: free, a live wisp, and a spent one fading out (it does nothing more).
const OFF: int = 0
const LIVE: int = 1
const FADING: int = 2

## Wisp rows made at once; more when every one is on.
const ROWS_START: int = 32
## Seconds a wisp drifts out before it mills or seeks.
const DRIFT: float = 0.3
## How fast a seeking wisp turns its way toward its foe (per second: the share of the turn made in a
## step is this times the step, at most all of it).
const TURN: float = 7.0
## How fast a seeking wisp with no foe slows to its hover pace (per second, as TURN), and that pace,
## a share of its own pace.
const SETTLE: float = 3.0
const HOVER: float = 0.35
## How it sways off its way: a share of its pace to each side, and how fast (radians a second).
const SWAY: float = 0.7
const SWAY_RATE: float = 11.0
## How fast a hovering wisp curls round (radians a second), each the way of its own spin.
const CURL: float = 2.6
## Each wisp's own pace: its `speed` times a share from PACE_LOW to PACE_LOW + PACE_SPAN.
const PACE_LOW: float = 0.75
const PACE_SPAN: float = 0.5
## Seconds a spent wisp takes to fade out, and how much of its speed it keeps each second meanwhile.
const FADE_OUT: float = 0.3
const FADE_KEEP: float = 0.15
## Where a swarm mills: this share of its `ray_length` ahead of the staff's tip (the owner,
## 2026-12-17: about half the seek's reach), and the tries back toward the tip when a wall is there.
const MILL_AHEAD: float = 0.5
const MILL_TRIES: int = 8
## How far from the spot each wisp's point circles: from MILL_RING_LOW to MILL_RING_LOW +
## MILL_RING_SPAN pixels, its own share; and how fast it goes round (radians a second, its spin's way).
const MILL_RING_LOW: float = 8.0
const MILL_RING_SPAN: float = 26.0
const MILL_RATE: float = 2.2
## How a milling wisp goes toward its point: this many pixels a second for each pixel away, at most
## MILL_PACE of its pace, turning to it at MILL_TURN a second (as TURN).
const MILL_PULL: float = 3.0
const MILL_PACE: float = 0.7
const MILL_TURN: float = 5.0
## How much farther than a wisp's size a body's shape may be along either axis and still count as
## near (`_wp_near`): more than any rounding, so a body its sweep finds is always near.
const NEAR_SLACK: float = 1.0
## Actor ids the tables of the first pass hold (`Actors.ACTORS`, and one more for no actor).
const ACTOR_ROWS: int = 1025

## The wisps: ROWS_START rows at first, more when every one is on. Each keeps its state (OFF, LIVE
## or FADING), its id (born), its spell and tag, the actor whose card it is, who casts it
## (`Spells._caster`, and its seq: what its hits are cast by), the body it spares until it has left
## it, where it is and its velocity, its own phase (radians), spin (+1 or -1) and pace (pixels a
## second), its age and its life, how long it has faded, the foe it seeks (a target key, 0 for none)
## and how many picks it has made, how many more bodies it may hit, its chain and hit for its
## strikes, and the bodies it struck; its size and how far it looks for a foe (its spell's `radius`
## and `ray_length`), whether it seeks (Homing), and its swarm's spot and its own ring round it.
var _wp_on: PackedByteArray = PackedByteArray()
var _wp_born: PackedInt64Array = PackedInt64Array()
var _wp_next_born: int = 0
var _wp_spell: Array[CompiledSpell] = []
var _wp_tag: PackedInt64Array = PackedInt64Array()
var _wp_actor: PackedInt32Array = PackedInt32Array()
var _wp_caster: PackedInt32Array = PackedInt32Array()
var _wp_caster_seq: PackedInt64Array = PackedInt64Array()
var _wp_source: Array[Node] = []
var _wp_at: PackedVector2Array = PackedVector2Array()
var _wp_vel: PackedVector2Array = PackedVector2Array()
var _wp_phase: PackedFloat32Array = PackedFloat32Array()
var _wp_spin: PackedInt32Array = PackedInt32Array()
var _wp_pace: PackedFloat32Array = PackedFloat32Array()
var _wp_age: PackedFloat32Array = PackedFloat32Array()
var _wp_life: PackedFloat32Array = PackedFloat32Array()
var _wp_faded: PackedFloat32Array = PackedFloat32Array()
var _wp_target: PackedInt64Array = PackedInt64Array()
var _wp_picks: PackedInt32Array = PackedInt32Array()
var _wp_pierce: PackedInt32Array = PackedInt32Array()
var _wp_chain: PackedInt32Array = PackedInt32Array()
var _wp_prev: PackedInt64Array = PackedInt64Array()
var _wp_hit: Array[HitProfile] = []
var _wp_struck: Array[Array] = []
var _wp_radius: PackedFloat32Array = PackedFloat32Array()
var _wp_reach: PackedFloat64Array = PackedFloat64Array()
var _wp_seeks: PackedByteArray = PackedByteArray()
var _wp_home: PackedVector2Array = PackedVector2Array()
var _wp_ring: PackedFloat32Array = PackedFloat32Array()

## The first pass in C++ when the module is loaded (false: the GDScript, as tests compare them), the
## kernel once it has checked this script, and whether it has.
var native: bool = true
var _kernel: Object = null
var _kernel_checked: bool = false
## The first pass's notes: 1 for a live wisp a body may touch now (its sweep then looks).
var _wp_near: PackedByteArray = PackedByteArray()
## Each seeking actor's team and hit mask this step (by its id plus one), and those actors.
var _actor_team: PackedInt32Array = PackedInt32Array()
var _actor_hits: PackedInt32Array = PackedInt32Array()
var _actors: PackedInt32Array = PackedInt32Array()


func id() -> StringName:
	return &"wisps"


## What draws its look: Feel, from one typed read of its wisps a frame (`read_view`).
func look_drawer() -> int:
	return LOOK_NONE


## The wisps of the runtime `spells` (its bound `wisps` carrier, `Spells.carrier`), for what reads
## its own getters (the tests).
static func of(spells: SpellRuntime) -> CarrierWisps:
	return spells.carrier(&"wisps") as CarrierWisps


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.FLIES


func keeps_low() -> bool:
	return true


func numbers() -> int:
	return CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE | CarrierNumbers.REACH | CarrierNumbers.SWARMS


## After the lobs (7) and the saw discs (8).
func step_order() -> int:
	return 9


func required_fields() -> Dictionary:
	return {
		"speed": "A wisp swarm needs a `speed` (how fast its wisps drift) above 0.",
		"radius": "A wisp swarm needs a `radius` (how wide a wisp is) above 0.",
		"ray_length": "A wisp swarm needs a `ray_length` (how far a wisp looks for a foe, and twice how far ahead it mills) above 0.",
	}


## How far its wisps reach: as far as they look for a foe from the staff (an AI's sense of it).
func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	_grow(ROWS_START)
	_actor_team.resize(ACTOR_ROWS)
	_actor_hits.resize(ACTOR_ROWS)


## One launch: its swarms (`spell.shots` over `spell.swarm_shots` a swarm; one when it is no
## swarm's count) fanned along `direction` as a fan of shots is, each milling round its own spot, and
## each swarm's wisps leaving the staff's tip in a fan of their own along its way.
func launch(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, source: Node, lifetime: float, chain: int, prev: int) -> int:
	var total: int = spell.shots
	var per: int = spell.swarm_shots if spell.swarm_shots > 0 else total
	var swarms: int = maxi(total / maxi(per, 1), 1)
	var aim: float = DMath.angle(direction)
	var made: int = 0
	for swarm in swarms:
		# Side by side (Broadside), each swarm leaves from a place of its own, all along the aim.
		var way: float = aim + (kit.fan_angle(swarm, swarms, spell) if spell.abreast <= 0.0 else 0.0)
		var from: Vector2 = kit.shot_origin(swarm, swarms, spell, origin, direction)
		var home: Vector2 = _home_of(spell, from, DMath.from_angle(way))
		# The last swarm takes any wisps over a whole number of swarms.
		var first: int = swarm * per
		var count: int = total - first if swarm == swarms - 1 else per
		for n in count:
			var angle: float = way + kit.fan_angle(n, count, spell) + kit.staff_spread(tag, spell)
			made += _let_go(spell, tag, actor, from, DMath.from_angle(angle), n, source, lifetime, chain, prev, home)
	return made


## One wisp of a launch, shot `n` of `count`, leaving `origin` along `heading` (its place in the fan)
## for `lifetime` seconds, sparing `source` until it has left it; its swarm mills ahead along
## `direction`.
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, _count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	if not direction.is_finite() or direction.is_zero_approx():
		direction = heading
	return _let_go(spell, tag, actor, origin, heading, n, source, lifetime, chain, prev, _home_of(spell, origin, direction.normalized()))


## A swarm side by side with another is as wide as the ring its wisps mill on, the middle of them.
func abreast_radius(spell: CompiledSpell) -> float:
	return (MILL_RING_LOW + MILL_RING_SPAN * 0.5) * spell.radius_scale + spell.radius


## Where a swarm of `spell` cast from `origin` along `way` (a unit vector) mills: MILL_AHEAD of its
## `ray_length` along it, or the farthest of MILL_TRIES places back toward `origin` where a wisp
## would stand clear of the walls (`origin` when none is).
func _home_of(spell: CompiledSpell, origin: Vector2, way: Vector2) -> Vector2:
	var spot: Vector2 = origin + way * (spell.ray_length * MILL_AHEAD)
	if not spot.is_finite():
		return origin
	for n in range(MILL_TRIES, 0, -1):
		var at: Vector2 = origin.lerp(spot, float(n) / float(MILL_TRIES))
		if not _blocked(at, spell.radius):
			return at
	return origin


## Wisp `n` of a swarm milling round `home`, as `shoot` describes.
func _let_go(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, n: int, source: Node, lifetime: float, chain: int, prev: int, home: Vector2) -> int:
	if not origin.is_finite() or not heading.is_finite() or heading.is_zero_approx():
		return 0
	var at: int = _wp_on.find(OFF)
	if at < 0:
		at = _wp_on.size()
		_grow(at * 2)
	var born: int = _wp_next_born
	_wp_next_born += 1
	_wp_on[at] = LIVE
	_wp_born[at] = born
	_wp_spell[at] = spell
	_wp_tag[at] = tag
	_wp_actor[at] = actor
	_wp_caster[at] = kit.caster()
	_wp_caster_seq[at] = kit.caster_seq()
	_wp_source[at] = source
	_wp_at[at] = _floor_near(origin, spell.radius)
	# Its own phase, pace, spin and ring: integer arithmetic on its id, the same on every machine.
	_wp_phase[at] = _share(born, 1) * TAU
	_wp_pace[at] = spell.speed * (PACE_LOW + PACE_SPAN * _share(born, 2))
	# Its ring is as many times wider as its size (a size card, a bigger body: `radius_scale`), as it
	# is drawn and hits (docs/CARRIERS.md, "Size").
	_wp_ring[at] = (MILL_RING_LOW + MILL_RING_SPAN * _share(born, 3)) * spell.radius_scale
	_wp_spin[at] = 1 if n % 2 == 0 else -1
	_wp_vel[at] = heading.normalized() * _wp_pace[at]
	_wp_age[at] = 0.0
	_wp_life[at] = lifetime
	_wp_faded[at] = 0.0
	_wp_target[at] = 0
	_wp_picks[at] = 0
	_wp_pierce[at] = spell.pierce
	_wp_chain[at] = chain
	_wp_prev[at] = prev
	_wp_hit[at] = spell.echo_hit if kit.is_echo(spell) else null
	_wp_struck[at].clear()
	_wp_radius[at] = spell.radius
	_wp_reach[at] = spell.ray_length
	_wp_seeks[at] = 1 if spell.homing_range > 0.0 else 0
	_wp_home[at] = home if home.is_finite() else _wp_at[at]
	_wp_near[at] = 0
	kit.shot_started(tag)
	if kit.events != null and n == 0:
		# One cue a swarm, not one a wisp.
		kit.set_cue_tag(tag)
		kit.events.carrier_shown.emit(actor, spell.carrier_card_id, _wp_at[at], heading.normalized(), spell.radius, spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, born, true, lifetime, _wp_at[at], heading.normalized())
	return 1


## A share from 0 to 1 (below 1) for wisp `born`'s number `which`: a hash in whole numbers, so the
## same on every machine (no dice of its own: its id is state).
static func _share(born: int, which: int) -> float:
	var mixed: int = (born * 2654435761 + which * 40503) & 0x7fffffff
	mixed = (mixed ^ (mixed >> 13)) * 1274126177 & 0x7fffffff
	return float(mixed & 4095) / 4096.0


## Where a wisp `radius` round cast at `origin` starts: there, or the nearest floor to it when that
## is in a wall (a staff's tip against one).
func _floor_near(origin: Vector2, radius: float) -> Vector2:
	if kit.projectiles == null or not _blocked(origin, radius):
		return origin
	return kit.projectiles.nearest_ground(origin, radius)


## True when a wisp `radius` round at `at` would be in a wall or past the room (a hole is no wall to
## a thing that floats).
func _blocked(at: Vector2, radius: float) -> bool:
	return kit.projectiles != null and kit.projectiles.circle_blocked(at, radius, false)


# --- The first pass: every wisp moves (`ShotKernel.wisps_move` mirrors it to the bit) -------------


## Every wisp on before this step (born before `first_new`) moves on by `delta`: a fading one drifts
## on slower; a live one drifts, mills or seeks, sways and slides along the walls, and notes whether a
## body is near enough to touch (`_wp_near`). The seekers' actors' teams and hit masks are read once
## first (nothing in this pass changes them), and the targets' grid made ready; the projectile
## manager's last homing pick is left as it was.
func _move_all(delta: float, first_new: int) -> void:
	var pm: SpellRuntime.ProjectilesScript = kit.projectiles
	if pm == null:
		for at in _wp_on.size():
			if _wp_on[at] != OFF and _wp_born[at] < first_new:
				_moved(at, delta)
		return
	var kernel: Object = _native_kernel(pm)
	if kernel != null:
		# The kernel's tables (the GDScript's own search reads both itself).
		var seekers: int = kernel.call(&"wisps_actors", self, first_new, _actors)
		if seekers < 0:
			seekers = _gd_actors(first_new)
		for n in seekers:
			var actor: int = _actors[n]
			if actor + 1 >= 0 and actor + 1 < ACTOR_ROWS:
				_actor_team[actor + 1] = pm._team_of(actor)
				_actor_hits[actor + 1] = pm.hits_of(actor, SpellRuntime.HITS)
	pm._job_targets._query_ready()
	var kept: int = pm.homing_target
	var kept_reach: float = pm.homing_target_reach
	if kernel == null or int(kernel.call(&"wisps_move", pm, self, first_new, delta)) != 0:
		for at in _wp_on.size():
			if _wp_on[at] != OFF and _wp_born[at] < first_new:
				_moved(at, delta)
	pm.homing_target = kept
	pm.homing_target_reach = kept_reach


## The actors of the live seeking wisps on before `first_new`, each once in the order first met, into
## `_actors` (grown as needed); how many.
func _gd_actors(first_new: int) -> int:
	var count: int = 0
	for at in _wp_on.size():
		if _wp_on[at] != LIVE or _wp_born[at] >= first_new or _wp_seeks[at] == 0:
			continue
		var actor: int = _wp_actor[at]
		var seen: bool = false
		for n in count:
			if _actors[n] == actor:
				seen = true
				break
		if seen:
			continue
		if count == _actors.size():
			_actors.resize(maxi(count * 2, 4))
		_actors[count] = actor
		count += 1
	return count


## The native kernel for the first pass, once it has checked this script's constants and members
## (null: the GDScript runs, also when `native` is off or the module has no wisps).
func _native_kernel(pm: SpellRuntime.ProjectilesScript) -> Object:
	if not native:
		return null
	if not _kernel_checked:
		_kernel_checked = true
		var kernel: Object = pm.wisps_kernel()
		if kernel != null:
			if _actors.size() < 4:
				_actors.resize(4)
			var wrong: PackedStringArray = kernel.call(&"wisps_check", native_constants(), self, pm)
			if wrong.is_empty():
				_kernel = kernel
			else:
				push_error("Wisps: the native ShotKernel does not match this script (%s); running the GDScript" % ", ".join(wrong))
	return _kernel if pm.wisps_kernel() != null else null


## The constants the kernel checks its own copies against: this script's, and the few it takes from
## other scripts.
static func native_constants() -> Dictionary:
	var constants: Dictionary = (CarrierWisps as Script).get_script_constant_map().duplicate()
	constants.merge({"PI": PI, "TAU": TAU, "GRID_CELL": SpellRuntime.ProjectilesScript.GRID_CELL, "WALL_CELL": RoomGrid.WALL_CELL,
			"TEAM_NONE": SpellRuntime.ProjectilesScript.ActorsScript.NONE, "TEAM_WORLD": SpellRuntime.ProjectilesScript.ActorsScript.TEAM_WORLD})
	return constants


## Wisp `at` moves on by `delta` (the first pass's work for one wisp).
func _moved(at: int, delta: float) -> void:
	_wp_near[at] = 0
	_wp_age[at] += delta
	if _wp_on[at] == FADING:
		_wp_faded[at] += delta
		if _wp_faded[at] >= FADE_OUT:
			return
		_wp_vel[at] *= maxf(1.0 - (1.0 - FADE_KEEP) * delta / FADE_OUT, 0.0)
		_move(at, delta, false)
		return
	_steer(at, delta)
	_move(at, delta, true)
	if kit.projectiles != null and kit.projectiles.touches_near(_wp_at[at], float(_wp_radius[at]) + NEAR_SLACK):
		_wp_near[at] = 1


## The foe live wisp `at` seeks now: the one it sought while it is still in reach, else one picked at
## random within its reach (its own seed, and a new one each pick); INF with none.
func _seek(at: int) -> Vector2:
	if kit.projectiles == null:
		return Vector2.INF
	var keep: int = _wp_target[at]
	var dir: Vector2 = _wp_vel[at] if not _wp_vel[at].is_zero_approx() else Vector2.RIGHT
	var seed: int = hash(Vector2i(int(_wp_born[at] & 0x7fffffff), _wp_picks[at]))
	var goal: Vector2 = kit.projectiles.homing_point(_wp_actor[at], _wp_at[at], dir, PI, SpellRuntime.HITS, _wp_reach[at], keep, seed)
	var key: int = kit.projectiles.homing_target
	if key != keep:
		_wp_picks[at] += 1
	_wp_target[at] = key
	return goal


## Live wisp `at`'s velocity this step of `delta`: once it has drifted out, toward its foe at its
## pace (seeking) or toward its point round its swarm's spot (milling); else (drifting out, or seeking
## with no foe in reach) settling to its hover pace and curling round.
func _steer(at: int, delta: float) -> void:
	var vel: Vector2 = _wp_vel[at]
	var pace: float = _wp_pace[at]
	var drifted: bool = _wp_age[at] >= DRIFT
	if drifted and _wp_seeks[at] == 0:
		var turn: float = _wp_phase[at] + _wp_age[at] * MILL_RATE * float(_wp_spin[at])
		var spot: Vector2 = _wp_home[at] + DMath.from_angle(turn) * _wp_ring[at]
		var want: Vector2 = (spot - _wp_at[at]) * MILL_PULL
		var most: float = pace * MILL_PACE
		var far: float = want.length()
		if far > most:
			want = want / far * most
		_wp_vel[at] = vel.lerp(want, minf(MILL_TURN * delta, 1.0))
		return
	var goal: Vector2 = _seek(at) if drifted else Vector2.INF
	if goal.is_finite() and not goal.is_equal_approx(_wp_at[at]):
		vel = vel.lerp(_wp_at[at].direction_to(goal) * pace, minf(TURN * delta, 1.0))
	else:
		vel = DMath.rotated(vel, CURL * delta * float(_wp_spin[at]))
		var length: float = vel.length()
		if length > 0.0:
			vel = vel.lerp(vel / length * pace * HOVER, minf(SETTLE * delta, 1.0))
	_wp_vel[at] = vel


## Moves wisp `at` by its velocity and its sway over `delta`: along a wall it meets, never into it.
func _move(at: int, delta: float, sway: bool) -> void:
	var vel: Vector2 = _wp_vel[at]
	var length: float = vel.length()
	if not (length > 0.0):
		return
	var way: Vector2 = vel
	if sway:
		var side: Vector2 = Vector2(-vel.y, vel.x) / length
		way += side * _wp_pace[at] * SWAY * DMath.sin(_wp_phase[at] + _wp_age[at] * SWAY_RATE)
	var radius: float = _wp_radius[at]
	var from: Vector2 = _wp_at[at]
	var to: Vector2 = from + way * delta
	# Free, or already in a wall (no floor near where it was cast): it goes on, out of it.
	if not _blocked(to, radius) or _blocked(from, radius):
		_wp_at[at] = to
		return
	# Along the wall: the part of its way into it dropped, one axis then the other.
	var across: Vector2 = Vector2(to.x, from.y)
	var down: Vector2 = Vector2(from.x, to.y)
	if not _blocked(across, radius):
		_wp_at[at] = across
		_wp_vel[at] = Vector2(vel.x, 0.0)
	elif not _blocked(down, radius):
		_wp_at[at] = down
		_wp_vel[at] = Vector2(0.0, vel.y)
	else:
		# Into a corner: it stops and turns back out, slowly.
		_wp_vel[at] = -vel * 0.5


# --- The second pass: each wisp stings and is spent, in row order (events: GDScript's) ------------


## Live wisp `at` hits every body it touches now that it has not hit, outward from its middle (the
## body it was cast from not until it has left it); past its pierce it is spent. Only a wisp the
## first pass found a body near looks (`_wp_near`): with none near, its sweep would find none.
func _touch(at: int) -> void:
	if kit.projectiles == null:
		return
	var source: Node = _wp_source[at]
	if source != null and (not is_instance_valid(source) or _has_left(at, source)):
		source = null
		_wp_source[at] = null
	if _wp_near[at] == 0:
		return
	var spell: CompiledSpell = _wp_spell[at]
	var centre: Vector2 = _wp_at[at]
	var dir: Vector2 = _wp_vel[at] if not _wp_vel[at].is_zero_approx() else Vector2.RIGHT
	var found: int = kit.projectiles.sweep(_wp_actor[at], centre, dir, 1, -PI, PI, spell.radius, SpellRuntime.HITS, source, true, 0.0, false)
	if found <= 0:
		return
	var struck: Array = _wp_struck[at]
	var before: int = struck.size()
	var tag: int = _wp_tag[at]
	var born: int = _wp_born[at]
	# No more bodies than its pierce allows at once (in a tight crowd it touches several): the
	# first that many found, with room for those it struck already (the strike skips them).
	found = mini(found, _wp_pierce[at] + 1 + before)
	# No chain on the strike: the wisp flies on to the next foe itself (`_chain_on`), never a ray.
	kit.strike(spell, tag, _wp_actor[at], found, struck, centre, 0, 0, _wp_hit[at])
	# What its hits set off may have ended it (a revoked build) or taken its row.
	if _wp_on[at] != LIVE or _wp_born[at] != born:
		return
	var hits: int = struck.size() - before
	if hits <= 0:
		return
	# A hit that flies it on to the next foe takes no pierce: it passes that body for the jump.
	if _chain_on(at, struck[struck.size() - 1] as Node2D):
		hits -= 1
	_wp_pierce[at] -= hits
	if _wp_pierce[at] < 0:
		_spend(at, true)


## Wisp `at` hit `body` with chain jumps left: it flies on to the next foe in reach of it
## (`CarrierKit.chain_target`) at its full pace, and mills round that foe's place from then on (its
## spot moved there), one jump fewer. True when it did; with no foe in reach it goes on as a wisp with
## no chain (its jumps kept for its next hit).
func _chain_on(at: int, body: Node2D) -> bool:
	if _wp_chain[at] <= 0 or body == null:
		return false
	var from: Vector2 = _wp_at[at]
	if kit.chain_target(_wp_actor[at], from, body, _wp_prev[at]) == null:
		return false
	var aim: Vector2 = kit.chain_point()
	if not aim.is_finite() or aim.is_equal_approx(from):
		return false
	_wp_chain[at] -= 1
	_wp_prev[at] = kit.key_of(body)
	_wp_home[at] = aim
	_wp_vel[at] = from.direction_to(aim) * _wp_pace[at]
	return true


## True once wisp `at` no longer touches `body` (the body it was cast from).
func _has_left(at: int, body: Node) -> bool:
	var to: Vector2 = kit.projectiles.target_centre(body) - _wp_at[at]
	var near: float = HitShape.gap(-to, kit.projectiles.target_half(body)) - kit.projectiles.target_round(body)
	return near > _wp_spell[at].radius


## Live wisp `at` is spent: it does nothing more and fades out from here. With `finished` (it hit its
## last body or its life ran out), its card's `end_cue` shows there and its `blast` and `on expire`
## go off where it is (with no blast its elements touch the floor there); one ended early ends
## quietly. It is FADING before either, so what they set off never meets it again.
func _spend(at: int, finished: bool) -> void:
	if _wp_on[at] != LIVE:
		return
	_wp_on[at] = FADING
	_wp_faded[at] = 0.0
	var spell: CompiledSpell = _wp_spell[at]
	var tag: int = _wp_tag[at]
	var actor: int = _wp_actor[at]
	var spot: Vector2 = _wp_at[at]
	var way: Vector2 = _wp_vel[at].normalized() if not _wp_vel[at].is_zero_approx() else Vector2.RIGHT
	_wp_hit[at] = null
	_wp_source[at] = null
	_wp_struck[at].clear()
	if finished and spell != null:
		if kit.events != null:
			kit.set_cue_tag(tag)
			kit.events.carrier_ended.emit(actor, spell.carrier_card_id, spot, way, spell.radius, spell.tint, spell.look)
			kit.set_cue_tag(0)
		kit.land(spell, tag, actor, spot)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, spot, way, null)
	kit.shot_ended(tag)


## Row `at` is free again.
func _free(at: int) -> void:
	_wp_on[at] = OFF
	_wp_spell[at] = null
	_wp_hit[at] = null
	_wp_source[at] = null
	_wp_struck[at].clear()


## Makes room for `size` wisp rows (the new ones off, each with its own struck list).
func _grow(size: int) -> void:
	var was: int = _wp_struck.size()
	_wp_on.resize(size)
	_wp_born.resize(size)
	_wp_spell.resize(size)
	_wp_tag.resize(size)
	_wp_actor.resize(size)
	_wp_caster.resize(size)
	_wp_caster_seq.resize(size)
	_wp_source.resize(size)
	_wp_at.resize(size)
	_wp_vel.resize(size)
	_wp_phase.resize(size)
	_wp_spin.resize(size)
	_wp_pace.resize(size)
	_wp_age.resize(size)
	_wp_life.resize(size)
	_wp_faded.resize(size)
	_wp_target.resize(size)
	_wp_picks.resize(size)
	_wp_pierce.resize(size)
	_wp_chain.resize(size)
	_wp_prev.resize(size)
	_wp_hit.resize(size)
	_wp_radius.resize(size)
	_wp_reach.resize(size)
	_wp_seeks.resize(size)
	_wp_home.resize(size)
	_wp_ring.resize(size)
	_wp_near.resize(size)
	for n in range(was, size):
		_wp_struck.append([])


## Where live wisp `at` is while it is the wisp born `born`: where its timer and `on hurt` payloads
## leave from; INF once it is spent.
func tip_of(at: int, born: int) -> Vector2:
	return _wp_at[at] if at >= 0 and at < _wp_on.size() and _wp_on[at] == LIVE and _wp_born[at] == born else Vector2.INF


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.park(_wp_on, _wp_actor, _wp_born)


## Runs every wisp on by `delta` (one made meanwhile, by a payload, waits for the next), in two
## passes: every wisp moves (`_move_all`), then each in row order stings what it touches and is spent
## once its life is out, and a faded one's row is freed. Its hits are cast by what cast it (a pull on
## its hit moves that); a shot that cast it and has ended leaves a point.
func step(delta: float) -> void:
	var first_new: int = _wp_next_born
	if _wp_near.size() != _wp_on.size():
		_wp_near.resize(_wp_on.size())
	_move_all(delta, first_new)
	var fronts: bool = kit.fronts_up()
	for at in _wp_on.size():
		if _wp_on[at] == OFF or _wp_born[at] >= first_new:
			continue
		if _wp_on[at] == FADING:
			if _wp_faded[at] >= FADE_OUT:
				_free(at)
			continue
		if _wp_caster[at] >= 0 and kit.live_caster_shot(_wp_caster[at], _wp_caster_seq[at]) < 0:
			_wp_caster[at] = SpellRuntime.CASTER_POINT
		kit.cast_as(_wp_caster[at], _wp_caster_seq[at])
		if kit.beds().live:
			var given: CompiledSpell = kit.beds().lent_at(_wp_spell[at], _wp_at[at])
			_wp_hit[at] = kit.beds().hit_as(_wp_spell[at], given, _wp_hit[at])
			_wp_spell[at] = given
		if fronts:
			var stopped: Vector2 = kit.front_stop(_wp_actor[at], _wp_at[at] - _wp_vel[at] * delta, _wp_at[at], _wp_radius[at], _wp_tag[at], _wp_hit[at])
			if stopped.is_finite():
				# A front held up at it (`ShotFronts`) puts it out, as a shield does a shot.
				_wp_at[at] = stopped
				_spend(at, false)
				kit.cast_done()
				continue
		_touch(at)
		if _wp_on[at] == LIVE and _wp_age[at] >= _wp_life[at]:
			_spend(at, true)
		kit.cast_done()


## Ends the wisps of `tag` quietly (a revoked build): they fade out where they are.
func end_of(tag: int) -> void:
	for at in _wp_on.size():
		if _wp_on[at] == LIVE and _wp_tag[at] == tag:
			_spend(at, false)


## A held swarm let go: its wisps are spent where they are, as when their life runs out.
func switch_off(tag: int) -> void:
	for at in _wp_on.size():
		if _wp_on[at] == LIVE and _wp_tag[at] == tag:
			_spend(at, true)


## The wisps of `actor` end quietly (its caster closed): they fade out where they are.
func end_actor(actor: int) -> void:
	for at in _wp_on.size():
		if _wp_on[at] == LIVE and _wp_actor[at] == actor:
			_spend(at, false)


## Every wisp gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_wp_on.fill(OFF)
	_wp_spell.fill(null)
	_wp_hit.fill(null)
	_wp_source.fill(null)
	for at in _wp_struck.size():
		_wp_struck[at].clear()


## What a viewer may know of the wisps now, into `view` (Feel's look: one typed read a frame): each
## wisp's id and row, where it is, its way, its age, how far it has faded out (0 while live), its caster,
## tag, look, core colour and size. Allocates nothing once `view` has held as many.
func read_view(view: WispView) -> void:
	view.wisps = 0
	for at in _wp_on.size():
		if _wp_on[at] == OFF or _wp_spell[at] == null:
			continue
		var r: int = view.wisps
		view.hold(r + 1)
		view.id[r] = _wp_born[at]
		view.row[r] = at
		view.at[r] = _wp_at[at]
		view.vel[r] = _wp_vel[at]
		view.age[r] = _wp_age[at]
		view.fade[r] = clampf(_wp_faded[at] / FADE_OUT, 0.0, 1.0) if _wp_on[at] == FADING else 0.0
		view.caster[r] = _wp_actor[at]
		view.tag[r] = _wp_tag[at]
		view.look[r] = _wp_spell[at].look
		view.core[r] = _wp_spell[at].tint
		view.radius[r] = _wp_spell[at].radius
		view.grown[r] = _wp_spell[at].radius_scale
		view.wisps = r + 1


## Live wisps over every caster, how many rows there are, and row `at`'s state, for the tests.
func wisp_count() -> int:
	return _wp_on.count(LIVE)


func fading_count() -> int:
	return _wp_on.count(FADING)


func wisp_rows() -> int:
	return _wp_on.size()


func wisp_on(at: int) -> bool:
	return at >= 0 and at < _wp_on.size() and _wp_on[at] == LIVE


func wisp_actor(at: int) -> int:
	return _wp_actor[at]


func wisp_tag(at: int) -> int:
	return _wp_tag[at]


func wisp_at(at: int) -> Vector2:
	return _wp_at[at]


func wisp_vel(at: int) -> Vector2:
	return _wp_vel[at]


func wisp_target(at: int) -> int:
	return _wp_target[at]
