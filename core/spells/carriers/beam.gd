class_name CarrierBeam
extends Carrier
## A line held by its caster that hits at once and every `SpellLimits.BEAM_TICK` (`&"beam"`:
## the beam). It runs most shot cards its own way: it bends to a target, turns at walls, waves,
## widens, pulls and guards along its line.
##
## Its rows: the live beams, which it keeps itself (`bind` makes them), starts (`start`, from
## `shoot`), runs (`step`) and ends (`end_of`, `end_actor`). Its hits go through the runtime as rays
## (`Spells._ray_begin`), so its cards, payloads and chains work as a shot's do; its looks read the
## `beam_*` getters (`CarrierBeam.of(spells)`).
##
## **A beam that turns** (Orbit, core/spells/orbit.gd; the owner, 2026-12-22: "Hit all it sweeps": every
## enemy it passes over is hit, at most once every 0.15 seconds each) does not wait for its tick to hit:
## at every step it hits what lies in the wedge it turned through since the last (`_sweep_between`), each
## body as it comes to it and again every `SpellLimits.BEAM_TICK` while it stays on it (`_bm_recent`). The
## wedge is walked by rays of its own, no further apart at their far end than the beam is wide, each
## stopped by whatever stops the beam, so nothing in cover is hit. It walks them only when a body it may
## hit is there (`_meets_body`, one look at the targets), so a turn past nobody costs a look a step. What
## is no body (a wall's spark and `on wall`, a black hole's feed) keeps to the tick. A leg of it out of a
## portal turns with it and does the same.


## Points a live beam row has room for at first: its start, RAY_SEGMENTS a leg for each target it
## bends to and a straight end (`_beam_path`), or the path its ray walked with a point at every
## turn at a wall (`_beam_keep_path`). The rows grow when one needs more (`_fit_beam_points`).
const BEAM_POINTS_START: int = SpellLimits.BEAM_LEGS_START * SpellRuntime.ProjectilesScript.RAY_SEGMENTS + 2
## A leg out of a portal turned with its beam when it turned no further than that, but for this
## (radians); further, it came by another way, and swept nothing between.
const LEG_SLACK: float = 0.01
## How far behind what it turns round the look for bodies under a turning beam stands (`_meets_body`),
## and the widest half turn it does so for (radians).
const LOOK_BACK: float = 160.0
const LOOK_BACK_TURN: float = 0.25
## The most rays a turning beam walks in one step (`_sweep_between`): enough for one a beam's width apart
## up to some 25 times Orbit's own speed; a faster one's lie further apart.
const SWEEP_MOST: int = 64
## What `beam_elements` gives for a beam with no spell.
const NO_ELEMENTS: Array[StringName] = []
## Not state: services, caches and scratch, set up again (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_own_rows", &"_held", &"_launched_from", &"_steer_call", &"_zap_near", &"_gate_outs", &"_near_along", &"walk_together", &"_walking", &"_walk_count", &"_walk_rows", &"_walk_actors", &"_walk_offsets", &"_walk_counts", &"_walk_lengths", &"_walk_pierces", &"_walk_widths", &"_walk_ghosts", &"_walk_sources", &"_walk_got", &"_walk_ends", &"_walk_headings"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_bm_source", &"_bm_due_body"]

## The live beams (see `start`), rows that double when every one is on (`_grow_beams`);
## `_bm_on` says which are in use. Each keeps what a shot's record keeps (fires, chain) plus where it is: its origin,
## way, the curve's pull and end, how far it got and where (its tip), and its caster.
var _bm_on: PackedByteArray = PackedByteArray()
var _bm_born: PackedInt64Array = PackedInt64Array()
var _bm_next_born: int = 0
var _bm_spell: Array[CompiledSpell] = []
var _bm_source: Array[Node] = []
var _bm_tag: PackedInt64Array = PackedInt64Array()
var _bm_actor: PackedInt32Array = PackedInt32Array()
var _bm_caster: PackedInt32Array = PackedInt32Array()
var _bm_caster_seq: PackedInt64Array = PackedInt64Array()
var _bm_life: PackedFloat32Array = PackedFloat32Array()
var _bm_span: PackedFloat32Array = PackedFloat32Array()
var _bm_tick: PackedFloat32Array = PackedFloat32Array()
## The homing of each leg of each live beam (`_bm_legs` a row): the target it keeps.
var _bm_homing: Array[Homing] = []
var _bm_legs: int = SpellLimits.BEAM_LEGS_START
## Each live beam's path, `_bm_stride` points a row (see `_beam_path`), and how many it uses.
var _bm_points: PackedVector2Array = PackedVector2Array()
var _bm_stride: int = BEAM_POINTS_START
## For `_beam_steer`: the beam being walked, where its legs' targets are in its path (made by
## `_beam_path`, the reached ones kept at each turn), the points it hands back, and the Callable
## made once.
var _steer_row: int = -1
var _steer_goals: PackedInt32Array = PackedInt32Array()
var _steer_goal_count: int = 0
var _steer_points: PackedVector2Array = PackedVector2Array()
var _steer_call: Callable = _beam_steer
## The scratch of `_wave` (a spiral beam's path).
var _wave_points: PackedVector2Array = PackedVector2Array()
var _wave_index: PackedInt32Array = PackedInt32Array()
var _bm_count: PackedInt32Array = PackedInt32Array()
var _bm_turn: PackedFloat32Array = PackedFloat32Array()
## A Penta copy turns with its ring (`CarrierKit.ring_radius`): the ring's centre, and its radius,
## the copy's angle on it at the clock `z` it started and how fast it turns, `w` (radius 0: on no
## ring).
var _bm_ring_centre: PackedVector2Array = PackedVector2Array()
var _bm_ring: PackedVector4Array = PackedVector4Array()
var _bm_chain: PackedInt32Array = PackedInt32Array()
var _bm_prev: PackedInt64Array = PackedInt64Array()
## What live beam `at` hits with when not its spell's own `hit` (null): an echo's half, or what
## a portal's infusions made of it (`_take_portals`).
var _bm_hit: Array[HitProfile] = []
## 1 for an echo's beam (and its legs): its hits are the echo's half.
var _bm_echoed: PackedByteArray = PackedByteArray()
## Shield charges live beam `at` has left for shots it touches (melee I3, `CarrierKit.guard_path`).
var _bm_shield: PackedInt32Array = PackedInt32Array()
## How far live beam `at` bends along its length (Curl), in radians a pixel: 0 for a straight one,
## below 0 for a mirror's copy.
var _bm_curl: PackedFloat32Array = PackedFloat32Array()
var _bm_origin: PackedVector2Array = PackedVector2Array()
var _bm_dir: PackedVector2Array = PackedVector2Array()
## How fast a live beam that circles (Orbit) goes round where it starts, in radians a second
## (`CarrierKit.orbit_sweep`, kept from its start: asked at every step), negative for a cast that turns
## back (`CarrierKit.orbit_way`); 0 for one that does not. Such a beam's `_bm_turn` is its angle.
var _bm_sweep: PackedFloat32Array = PackedFloat32Array()
## Side by side (Broadside): how far beside its way live beam `at` lies (0 for one that does not; below 0
## on its left): it starts that far beside what holds it (`_beam_follow`).
var _bm_side: PackedFloat32Array = PackedFloat32Array()
## Whether the last `_held_way` put its beam's start where its caster is (scratch).
var _held: bool = false
## Where the launch being made leaves from, before a row spreads its beams out (`launch`; scratch).
var _launched_from: Vector2 = Vector2.ZERO
## The bodies a live beam that turns hit a moment ago (`_turns`), which it spares a while; any other
## beam's is empty.
var _bm_recent: Array[RecentHits] = []
var _bm_bend: PackedVector2Array = PackedVector2Array()
var _bm_end: PackedVector2Array = PackedVector2Array()
var _bm_reach: PackedFloat32Array = PackedFloat32Array()
var _bm_tip: PackedVector2Array = PackedVector2Array()
var _bm_tip_dir: PackedVector2Array = PackedVector2Array()
var _bm_hit_at: PackedFloat32Array = PackedFloat32Array()
## How long live beam `at` is (its spell's `ray_length`; a leg out of a portal, what its beam had
## left at the gate).
var _bm_length: PackedFloat32Array = PackedFloat32Array()
## Through portals (docs/milestones/portal.md, P4): the gate live beam `at`'s ray stopped at (-1
## for none), its way in and the length it had left. A leg out of a portal is a beam row of its
## own, a full copy of its beam: its parent row and that one's birth, the gate it came in by and
## the one it leaves.
var _bm_gate: PackedInt32Array = PackedInt32Array()
var _bm_gate_heading: PackedVector2Array = PackedVector2Array()
var _bm_gate_left: PackedFloat32Array = PackedFloat32Array()
var _bm_parent: PackedInt32Array = PackedInt32Array()
var _bm_parent_born: PackedInt64Array = PackedInt64Array()
var _bm_gate_in: PackedInt32Array = PackedInt32Array()
var _bm_gate_out: PackedInt32Array = PackedInt32Array()
## A falling beam's floor line (Skyfall: cast down from its hole, it strikes only near the line), INF
## for every other.
var _bm_floor: PackedFloat32Array = PackedFloat32Array()
## What steers live beam `at` when it homes: its own spell, or, for a leg out of a homing portal
## whose beam does not home, that portal's spell (a portal's homing steers what comes out of it).
var _bm_steer: Array[CompiledSpell] = []
## How far along its beam the last `_nearest_on_line` was (scratch).
var _near_along: float = 0.0
## The gates a portal leads to (scratch, refilled before every use).
var _gate_outs: PackedInt32Array = PackedInt32Array()
## A live beam's `zap` (rules as a shot's, `Spells._step_zaps`): what its zaps hit with when not
## its spell's `zap_hit` (null: an echo's, or a portal's), how many random numbers it has drawn
## (`SpellRuntime.zap_hash` of its birth and that count), the bodies it has rolled for and when
## each was zapped or lost its roll (`SpellRuntime.ZAP_MEMORY` a row, `_bm_zapped_count` of them) and the won zaps it keeps waiting
## (`SpellRuntime.ZAP_DUE` a row, `_bm_due_count` of them: the body and the moment it is zapped).
var _bm_zap_hit: Array[HitProfile] = []
var _bm_zap_rolls: PackedInt32Array = PackedInt32Array()
var _bm_zapped: PackedInt64Array = PackedInt64Array()
var _bm_zapped_at: PackedFloat64Array = PackedFloat64Array()
var _bm_zapped_count: PackedInt32Array = PackedInt32Array()
var _bm_due_body: Array[Node2D] = []
var _bm_due_at: PackedFloat64Array = PackedFloat64Array()
var _bm_due_count: PackedInt32Array = PackedInt32Array()
## The flower beds live beam `at` crosses (`_find_beds`, as its path is laid): how many parts it has
## past its own first, and for each, `RayHit.PARTS_MOST` a row, how far along its path it begins and its spell from there
## on (`SpellBeds.lent`). It hits, passes over the floor and ends as the part there is.
var _bm_parts: PackedInt32Array = PackedInt32Array()
var _bm_part_from: PackedFloat32Array = PackedFloat32Array()
var _bm_part_spell: Array[CompiledSpell] = []
## These rows' own columns as a view, to copy a viewer's from (`read_view`).
var _own_rows: BeamView = BeamView.new()
## Steps run (which half of the zap beams looks this step, SpellLimits.ZAP_EVERY), and the bodies in
## a beam's zap reach, their hit circles and sizes (reused, `Projectiles.targets_near`).
var _zap_steps: int = 0
var _zap_near: Array[Node2D] = []
var _zap_centres: PackedVector2Array = PackedVector2Array()
var _zap_radii: PackedFloat32Array = PackedFloat32Array()
## The beams between their hits walk their rays together, in one call (`_flush_walks`,
## `Projectiles.ray_walks`; #972: a beam split four times is 81 beams, each walking its ray every
## step). Within `step` (`_walking`) a beam that only finds how far it gets this step (`_walks_along`)
## is queued (`_walk_rows`, `_walk_count` of them) once its caster has placed it; the queue is walked,
## in row order, before anything that could read or change what a walk reads or what it leaves: a
## beam that hits or walks alone, a beam that ends, a portal's leg, and the step's end. What such a
## beam does meanwhile (its life, its place and path) touches only its own row, so every row comes
## out as the beams one by one leave it. `walk_together` false walks each alone (tests compare the
## two). Scratch, empty between steps: the rays' inputs and what they hand back, kept, so a step
## allocates nothing once it has had as many beams.
var walk_together: bool = true
var _walking: bool = false
var _walk_count: int = 0
var _walk_rows: PackedInt32Array = PackedInt32Array()
var _walk_actors: PackedInt32Array = PackedInt32Array()
var _walk_offsets: PackedInt32Array = PackedInt32Array()
var _walk_counts: PackedInt32Array = PackedInt32Array()
var _walk_lengths: PackedFloat64Array = PackedFloat64Array()
var _walk_pierces: PackedInt32Array = PackedInt32Array()
var _walk_widths: PackedFloat64Array = PackedFloat64Array()
var _walk_ghosts: PackedByteArray = PackedByteArray()
var _walk_sources: Array[Node] = []
var _walk_got: PackedFloat64Array = PackedFloat64Array()
var _walk_ends: PackedVector2Array = PackedVector2Array()
var _walk_headings: PackedVector2Array = PackedVector2Array()


func id() -> StringName:
	return &"beam"


## What draws its look: Feel draws its beams.
func look_drawer() -> int:
	return LOOK_BEAM



## The beams of the runtime `spells` (its bound `beam` carrier, `Spells.carrier`), for what reads
## its own getters (the looks, `ai`, the actor's mover, the tests).
static func of(spells: SpellRuntime) -> CarrierBeam:
	return spells.carrier(&"beam") as CarrierBeam


func traits() -> int:
	return CarrierTraits.HIT | CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.RAY | CarrierTraits.GUARD


func numbers() -> int:
	return CarrierNumbers.REACH | CarrierNumbers.SPEED | CarrierNumbers.SHOTS | CarrierNumbers.SPREAD | CarrierNumbers.PIERCE


func shield_on_touch() -> bool:
	return true


func homes_at_once() -> bool:
	return true


func holds_staff() -> bool:
	return true


## It dissolves over the last SpellLimits.BEAM_FADE of its life, zapping nothing then.
func fade() -> float:
	return SpellLimits.BEAM_FADE


func step_order() -> int:
	return 2


func required_fields() -> Dictionary:
	return {
		"ray_length": "A beam needs a `ray_length` above 0.",
	}


func hit_kind() -> StringName:
	return &"ray"


## Makes this carrier's rows for `runtime`, which casts it.
func bind(runtime_kit: CarrierKit, staff_poses: StaffPoses) -> void:
	super(runtime_kit, staff_poses)
	var rows: int = SpellLimits.BEAM_ROWS_START
	for column: Variant in [_bm_on, _bm_born, _bm_spell, _bm_source, _bm_tag, _bm_actor, _bm_caster, _bm_caster_seq, _bm_life, _bm_span, _bm_tick, _bm_turn, _bm_count, _bm_chain, _bm_prev, _bm_hit, _bm_echoed, _bm_shield, _bm_origin, _bm_dir, _bm_bend, _bm_end, _bm_reach, _bm_tip, _bm_tip_dir, _bm_hit_at, _bm_zap_hit, _bm_zap_rolls, _bm_zapped_count, _bm_due_count, _bm_length, _bm_gate, _bm_gate_heading, _bm_gate_left, _bm_parent, _bm_parent_born, _bm_gate_in, _bm_gate_out, _bm_floor, _bm_steer, _bm_ring_centre, _bm_ring, _bm_sweep, _bm_side, _bm_curl, _bm_parts]:
		column.resize(rows)
	_bm_part_from.resize(rows * RayHit.PARTS_MOST)
	_bm_part_spell.resize(rows * RayHit.PARTS_MOST)
	_fit_recent(rows)
	_bm_zapped.resize(rows * SpellRuntime.ZAP_MEMORY)
	_bm_zapped_at.resize(rows * SpellRuntime.ZAP_MEMORY)
	_bm_due_body.resize(rows * SpellRuntime.ZAP_DUE)
	_bm_due_at.resize(rows * SpellRuntime.ZAP_DUE)
	for i in rows * _bm_legs:
		_bm_homing.append(Homing.new())
	_bm_points.resize(rows * _bm_stride)


## Every beam gone at once, quietly (`Spells.clear`).
func clear() -> void:
	_walk_count = 0
	_bm_on.fill(0)
	_bm_spell.fill(null)
	_bm_source.fill(null)
	_bm_zap_hit.fill(null)
	_bm_parts.fill(0)
	_bm_part_spell.fill(null)
	_bm_due_count.fill(0)
	_bm_due_body.fill(null)
	for recent: RecentHits in _bm_recent:
		recent.forget()


## The beams of `actor` end quietly (its caster closed).
func end_actor(actor: int) -> void:
	for at in _bm_on.size():
		if _bm_on[at] != 0 and _bm_actor[at] == actor:
			_end_beam(at, false)


## The beams `actor`'s body holds end; one a shot or a spot of its cast burns on. A leg out of a portal
## goes with its beam (`_leg_follow`).
func let_go(actor: int) -> void:
	for at in _bm_on.size():
		if _bm_on[at] != 0 and _bm_actor[at] == actor and _bm_parent[at] < 0 and SpellRuntime.body_of(_bm_caster[at], actor) == actor:
			_end_beam(at, false)


func in_hand(actor: int) -> bool:
	for at in _bm_on.size():
		if _bm_on[at] != 0 and _bm_actor[at] == actor:
			return true
	return false


## Where live beam `at` ends now, while it is the beam born `born` (a live carrier's place, for its
## timer and `on hurt` payloads); INF once it has ended.
func tip_of(at: int, born: int) -> Vector2:
	return _bm_tip[at] if _bm_on[at] != 0 and _bm_born[at] == born else Vector2.INF


## Every live beam with `magnet` pulls toward its line, each step it is on (rules R4f; `step`).
func _pull_magnets() -> void:
	for at in _bm_on.size():
		if _bm_on[at] != 0 and _bm_born[at] < StandingRows.PARKED and _bm_spell[at].behaviour(ModifierBase.Behaviour.MAGNET) > 0.0:
			_beam_pull(at)


## Every live beam with `zap` (half of them each step, SpellLimits.ZAP_EVERY), as a zap shot does
## (`Spells._step_zaps`, owner, 2026-10-31): each body of another team that comes within the card's
## reach of its line, as far as it got, rolls its chance (again SpellLimits.ZAP_AGAIN after it was
## zapped or lost its roll), and on a win is zapped from the
## nearest point of its line at a random moment while it is in reach (at most
## SpellLimits.ZAP_WAIT_MOST and the time until the beam starts to dissolve, `Carrier.active_left`; a
## beam stands where it is held, so a body stays in reach until it or the beam moves); a waiting zap
## whose body left the reach is made as it leaves. A beam with nothing in reach now and then throws a
## spark off its line. A dissolving beam zaps nothing (owner, 2026-10-31): its waiting zaps are
## dropped.
func _step_zaps(delta: float) -> void:
	_zap_steps += 1
	var every: int = SpellLimits.zap_every()
	for at in _bm_on.size():
		if _bm_on[at] == 0 or _bm_born[at] >= StandingRows.PARKED or (at + _zap_steps) % every != 0:
			continue
		var spell: CompiledSpell = _bm_spell[at]
		if spell.zap_chance <= 0.0 or spell.zap_reach <= 0.0 or _bm_count[at] < 1:
			continue
		var left: float = active_left(_bm_life[at], _bm_span[at])
		if left <= 0.0:
			_drop_zaps(at)
			continue
		var near: int = _zap_reach_of(at, spell.zap_reach)
		_zaps_due(at, near)
		if _bm_on[at] == 0 or _bm_spell[at] != spell:
			continue
		if near == 0 and _bm_due_count[at] == 0:
			if kit.zap_room() and _zap_roll(at) < SpellLimits.ZAP_SPARKS * delta * every:
				var from: Vector2 = _point_along(at, _zap_roll(at) * _bm_reach[at])
				var length: float = lerpf(SpellLimits.ZAP_SPARK_SHORTEST, SpellLimits.ZAP_SPARK_LONGEST, _zap_roll(at))
				kit.spark(spell, _bm_tag[at], from, DMath.from_angle(_zap_roll(at) * TAU), length)
			continue
		for k in near:
			if not kit.zap_room() or _bm_on[at] == 0 or _bm_spell[at] != spell:
				break
			var body: Node2D = _zap_near[k]
			var key: int = kit.projectiles.key_of(body)
			if key == 0 or _has_rolled(at, key):
				continue
			if _zap_roll(at) >= spell.zap_chance:
				_rolled(at, key, kit.clock())
			else:
				# It waits a random moment of the time it stays in reach, less a look's step; it rolls
				# again ZAP_AGAIN after.
				var window: float = minf(SpellLimits.ZAP_WAIT_MOST, left)
				var wait: float = _zap_roll(at) * maxf(window - delta * every, 0.0)
				_rolled(at, key, kit.clock() + wait)
				if wait <= 0.0 or _bm_due_count[at] >= SpellRuntime.ZAP_DUE:
					_zap(at, _zap_centres[k])
				else:
					var n: int = at * SpellRuntime.ZAP_DUE + _bm_due_count[at]
					_bm_due_body[n] = body
					_bm_due_at[n] = kit.clock() + wait
					_bm_due_count[at] += 1


## Takes waiting zap `n` of beam `at` off its list: the last one fills its place. A body freed
## while its zap waited moves as null (gone): a typed array refuses a freed object, and the refused
## set would leave the zap just made in place to be made again.
func _take_due(at: int, n: int) -> void:
	var first: int = at * SpellRuntime.ZAP_DUE
	var last: int = first + _bm_due_count[at] - 1
	var moved: Variant = _bm_due_body[last]
	_bm_due_body[first + n] = moved if is_instance_valid(moved) else null
	_bm_due_at[first + n] = _bm_due_at[last]
	_bm_due_body[last] = null
	_bm_due_count[at] -= 1


## Live beam `at` drops the zaps it has won but not made.
func _drop_zaps(at: int) -> void:
	for n in _bm_due_count[at]:
		_bm_due_body[at * SpellRuntime.ZAP_DUE + n] = null
	_bm_due_count[at] = 0


## Fills `_zap_near` (with `_zap_centres`, `_zap_radii`) with the bodies of another team than live
## beam `at`'s caster within `reach` of its line, as far as it got; returns how many.
func _zap_reach_of(at: int, reach: float) -> int:
	var team: int = kit.team(SpellTag.caster_of(_bm_tag[at]))
	# Never a body its caster's spells pass through (run loop RL7c).
	var layers: int = kit.projectiles.hits_of(SpellTag.caster_of(_bm_tag[at]))
	var base: int = at * _bm_stride
	_zap_near.clear()
	if _bm_count[at] == 1:
		return kit.projectiles.targets_near(_bm_points[base], reach, layers, team, _zap_near, _zap_centres, _zap_radii)
	var walked: float = 0.0
	for n in _bm_count[at] - 1:
		if walked >= _bm_reach[at]:
			break
		var a: Vector2 = _bm_points[base + n]
		var b: Vector2 = _bm_points[base + n + 1]
		var piece: float = a.distance_to(b)
		if walked + piece > _bm_reach[at]:
			b = a.move_toward(b, _bm_reach[at] - walked)
		kit.projectiles.targets_near(a, reach, layers, team, _zap_near, _zap_centres, _zap_radii, b, true)
		walked += piece
	return _zap_near.size()


## Makes the waiting zaps of live beam `at` that are due, or whose body has left its reach (made as
## it leaves); a body gone from the world is dropped. `near` bodies are in reach now (`_zap_near`).
func _zaps_due(at: int, near: int) -> void:
	var spell: CompiledSpell = _bm_spell[at]
	var first: int = at * SpellRuntime.ZAP_DUE
	var n: int = 0
	while n < _bm_due_count[at]:
		if not kit.zap_room() or _bm_on[at] == 0 or _bm_spell[at] != spell:
			return
		var body: Node2D = _bm_due_body[first + n]
		var gone: bool = not is_instance_valid(body)
		var k: int = _zap_near.find(body) if not gone else -1
		if gone or k < 0 or k >= near or kit.clock() >= _bm_due_at[first + n]:
			# Off the list first: the zap's hit may end the beam.
			_take_due(at, n)
			if not gone:
				# In reach: at its hit circle; just out of it: where it stands.
				_zap(at, _zap_centres[k] if k >= 0 and k < near else kit.projectiles.place_of(body))
			continue
		n += 1


## Live beam `at` zaps the body whose hit circle is at `aim`, from the nearest point of its line.
func _zap(at: int, aim: Vector2) -> void:
	var spell: CompiledSpell = _bm_spell[at]
	var hit: HitProfile = _bm_zap_hit[at] if _bm_zap_hit[at] != null else spell.zap_hit
	kit.cast_as(_bm_caster[at], _bm_caster_seq[at])
	var from: Vector2 = _nearest_on_line(at, aim)
	if _bm_parts[at] > 0:
		hit = kit.beds().hit_as(spell, _spell_along(at, _near_along), hit)
	kit.zap(spell, _bm_tag[at], from, aim, _bm_chain[at], _bm_prev[at], hit)
	kit.cast_done()


## The point of live beam `at`'s line, as far as it got, nearest to `point`.
func _nearest_on_line(at: int, point: Vector2) -> Vector2:
	var base: int = at * _bm_stride
	var best: Vector2 = _bm_points[base]
	var best_sq: float = best.distance_squared_to(point)
	var walked: float = 0.0
	_near_along = 0.0
	for n in _bm_count[at] - 1:
		if walked >= _bm_reach[at]:
			break
		var a: Vector2 = _bm_points[base + n]
		var b: Vector2 = _bm_points[base + n + 1]
		var piece: float = a.distance_to(b)
		if walked + piece > _bm_reach[at]:
			b = a.move_toward(b, _bm_reach[at] - walked)
		var on: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		if on.distance_squared_to(point) < best_sq:
			best = on
			best_sq = on.distance_squared_to(point)
			_near_along = walked + a.distance_to(on)
		walked += piece
	return best


## The point `distance` pixels along live beam `at`'s line (its end past the last point).
func _point_along(at: int, distance: float) -> Vector2:
	var base: int = at * _bm_stride
	var walked: float = 0.0
	for n in _bm_count[at] - 1:
		var a: Vector2 = _bm_points[base + n]
		var b: Vector2 = _bm_points[base + n + 1]
		var piece: float = a.distance_to(b)
		if walked + piece >= distance:
			return a.move_toward(b, distance - walked)
		walked += piece
	return _bm_points[base + _bm_count[at] - 1]


## True when live beam `at` has rolled for the body of key `id` (`ProjectileManager.key_of`) less than
## SpellLimits.ZAP_AGAIN ago (from its zap, or the roll it lost).
func _has_rolled(at: int, id: int) -> bool:
	var first: int = at * SpellRuntime.ZAP_MEMORY
	for n in mini(_bm_zapped_count[at], SpellRuntime.ZAP_MEMORY):
		if _bm_zapped[first + n] == id and kit.clock() - _bm_zapped_at[first + n] < SpellLimits.ZAP_AGAIN:
			return true
	return false


## Live beam `at` has rolled for the body of key `id`, which is zapped (or lost its roll) at
## `when` (in a ring: past ZAP_MEMORY the oldest is forgotten).
func _rolled(at: int, id: int, when: float) -> void:
	var n: int = _bm_zapped_count[at]
	_bm_zapped[at * SpellRuntime.ZAP_MEMORY + n % SpellRuntime.ZAP_MEMORY] = id
	_bm_zapped_at[at * SpellRuntime.ZAP_MEMORY + n % SpellRuntime.ZAP_MEMORY] = when
	_bm_zapped_count[at] = n + 1


## A random number in [0, 1) for live beam `at` (`SpellRuntime.zap_hash` of its birth).
func _zap_roll(at: int) -> float:
	var n: int = _bm_zap_rolls[at]
	_bm_zap_rolls[at] = n + 1
	return SpellRuntime.zap_hash(_bm_born[at], n)


## A live beam hits one target once at once and then every `SpellLimits.BEAM_TICK` seconds of its life.
func hits_per_target(lifetime: float) -> int:
	return maxi(ceili(lifetime / SpellLimits.BEAM_TICK - 0.001), 1)


## A live beam (`beam` carrier): it lives its `lifetime` (a `hold` one until it is switched off),
## held by its caster: from the wizard's staff tip along its aim (`set_aim`), from the shot whose
## trigger cast it along that shot's way, or from a fixed point; one that circles (Orbit) starts there
## too, and goes round by itself instead. A homing one bends along a curve
## to the nearest target in front of it. It hits what is on it at once and then every
## `SpellLimits.BEAM_TICK` seconds; between hits it only finds how far it gets, for its look (one that
## circles hits what it sweeps over, at every step: the class doc).
## Its `blast` and `on expire` payload happen where it ends when its life is over. Returns false
## when it could not start (no direction). `caster` and `caster_seq` are who casts it (`Spells._caster`:
## the wizard, a point or a shot), `echoed` whether it is an echo's firing (half damage), `side` how
## far beside its caster's way it lies (Broadside; `origin` is there already).
func start(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, chain: int, prev: int, source: Node, lifetime: float, caster: int, caster_seq: int, echoed: bool, side: float = 0.0) -> bool:
	if not heading.is_finite() or heading.is_zero_approx() or not origin.is_finite():
		return false
	# A free row, or new rows when every one is on: no beam ends another.
	var at: int = _bm_on.find(0)
	if at < 0:
		at = _bm_on.size()
		_grow_beams()
	_bm_on[at] = 1
	_bm_born[at] = _bm_next_born
	_bm_next_born += 1
	_bm_spell[at] = spell
	_bm_source[at] = source
	_bm_tag[at] = tag
	_bm_actor[at] = actor
	_bm_life[at] = lifetime
	_bm_span[at] = lifetime
	_bm_tick[at] = 0.0
	_bm_chain[at] = chain
	_bm_prev[at] = prev
	_bm_echoed[at] = 1 if echoed else 0
	_bm_hit[at] = spell.echo_hit if echoed else null
	_bm_zap_hit[at] = spell.echo_zap_hit if echoed else null
	_bm_zap_rolls[at] = 0
	_bm_zapped_count[at] = 0
	_bm_due_count[at] = 0
	_bm_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_bm_origin[at] = origin
	_bm_dir[at] = heading.normalized()
	_bm_side[at] = side
	_bm_reach[at] = 0.0
	_bm_hit_at[at] = kit.clock()
	_bm_length[at] = minf(spell.ray_length, kit.ray_most(actor))
	# Skyfall: a beam cast down from its hole reaches its floor line and no further.
	_bm_floor[at] = kit.floor_now()
	if is_finite(_bm_floor[at]) and _bm_dir[at].y > 0.0:
		_bm_length[at] = minf(_bm_length[at], (_bm_floor[at] - origin.y) / _bm_dir[at].y)
	# A falling one comes straight down onto its line.
	_bm_curl[at] = kit.curl_rate(spell) / SpellLimits.BEAM_CURL_SPEED if not is_finite(_bm_floor[at]) else 0.0
	_bm_gate[at] = -1
	_bm_parent[at] = -1
	_bm_steer[at] = spell
	# How far off its caster's way the beam points (a fan, a multicast or a mirror keeps it).
	_bm_caster[at] = caster
	_bm_caster_seq[at] = caster_seq
	_bm_turn[at] = 0.0
	_bm_ring_centre[at] = kit.ring_centre()
	_bm_ring[at] = Vector4(kit.ring_radius(), kit.ring_angle(), kit.clock(), kit.ring_turn())
	var legs: int = maxi(spell.pierce, 0) + 1
	_fit_beam_legs(legs)
	for leg in legs:
		_bm_homing[at * _bm_legs + leg].start(spell, hash(Vector2i(_bm_born[at], leg)))
	_bm_count[at] = 0
	var holder: int = SpellRuntime.body_of(caster, actor)
	if holder >= 0:
		var points: Vector2 = kit.held_dir(holder, _bm_tag[at])
		if points.is_finite():
			_bm_turn[at] = DMath.angle_to(points, heading)
	else:
		# A still caster (a rune, a wall) keeps it: the beam starts where it is and walks out of it.
		var shot: int = kit.live_caster_shot(caster, caster_seq)
		var way: Vector2 = kit.projectiles.get_velocity_of(shot) if shot >= 0 else Vector2.ZERO
		if shot < 0:
			_bm_caster[at] = SpellRuntime.CASTER_POINT
		elif not way.is_zero_approx():
			_bm_turn[at] = DMath.angle_to(way, heading)
	_bm_sweep[at] = kit.orbit_sweep(spell)
	if _bm_sweep[at] != 0.0:
		_bm_sweep[at] *= kit.orbit_way(tag)
		# Orbit: it starts the way it is cast. Under a fall (Skyfall) it goes round a point on the floor,
		# so none of it is in the air.
		_bm_turn[at] = DMath.angle(heading)
		if is_finite(_bm_floor[at]):
			_bm_origin[at] = kit.orbit_centre(spell, actor, origin)
			_bm_caster[at] = SpellRuntime.CASTER_POINT
			_bm_ring[at] = Vector4.ZERO
			_bm_floor[at] = INF
			_bm_length[at] = spell.ray_length
	kit.shot_started(tag)
	_beam_step(at, 0.0)
	if _bm_on[at] != 0:
		kit.live_join(spell, tag, SpellRuntime.LC_ROW, at, _bm_born[at], true, lifetime, _bm_tip[at], _bm_dir[at])
	return true


## Runs live beam `at` on by `delta`: its life, where its caster holds it, its path and its hit.
func _beam_step(at: int, delta: float) -> void:
	var born: int = _bm_born[at]
	var left: float = _bm_life[at]
	_bm_life[at] -= delta
	if _bm_life[at] <= 0.0:
		if _bm_parent[at] < 0 and _turns(at):
			_last_turn(at, left)
		# A hit of its last turn may have ended it already, and a payload's beam have its row.
		if _bm_on[at] != 0 and _bm_born[at] == born:
			_end_beam(at, true)
		return
	if _bm_parent[at] >= 0:
		# A portal's leg follows its parent's gate, which the parent's walk sets.
		_flush_walks()
	var turns: bool = _turns(at)
	var from: Vector2 = _bm_dir[at]
	_beam_follow(at, delta)
	if _bm_on[at] == 0:
		return
	# One that turns hits at every step it meets a body it may hit; any other, on its ticks alone.
	var meets: bool = turns and _sweep(at, _turned(at, from, delta))
	if _bm_on[at] == 0 or _bm_born[at] != born:
		# A hit of its sweep ended it (and a payload's beam may have its row).
		return
	_beam_path(at)
	_bm_tick[at] -= delta
	var hit: bool = _bm_tick[at] <= 0.0
	if hit:
		_bm_tick[at] = maxf(_bm_tick[at] + SpellLimits.BEAM_TICK, 0.001)
	elif not meets and _walking and _walks_along(at):
		_queue_walk(at)
		return
	_flush_walks()
	var spell: CompiledSpell = _bm_spell[at]
	var tag: int = _bm_tag[at]
	_beam_cast(at, hit or meets, hit)
	if _bm_on[at] != 0 and _bm_spell[at] == spell and _bm_tag[at] == tag:
		_open_legs(at)
	# Every step, not only on its hits: a shot must not slip through between two ticks.
	if _bm_on[at] != 0 and _bm_spell[at] == spell and _bm_tag[at] == tag:
		_bm_shield[at] = kit.guard_path(spell, tag, _bm_actor[at], _bm_points, at * _bm_stride, _bm_count[at], _bm_reach[at], _beam_width(at), _bm_shield[at], id())
	# Its end pours onto the floor every step (the floor's first slice).
	if _bm_on[at] != 0 and _bm_spell[at] == spell and _bm_tag[at] == tag:
		kit.pass_floor(_end_spell(at), tag, _bm_actor[at], _bm_end[at], _bm_end[at])


## True when live beam `at` turns by itself and so hits what it sweeps over (the class doc, "A beam that
## turns"): it circles, or is the leg of one that does. A leg a portal's homing bends lies on its
## targets, not along its way, and hits on its ticks as any beam.
func _turns(at: int) -> bool:
	if _bm_sweep[at] == 0.0:
		return false
	var steer: CompiledSpell = _bm_steer[at]
	return steer == null or steer.homing_range <= 0.0


## How far live beam `at`, which turns, turned in the step of `delta` seconds that brought it here from
## pointing along `from` (radians, signed), at most once round.
func _turned(at: int, from: Vector2, delta: float) -> float:
	var turn: float = clampf(_bm_sweep[at] * delta, -TAU, TAU)
	if _bm_parent[at] < 0:
		return turn
	# A leg turns as far as its beam, one way or the other as its gates turn it.
	var leg: float = DMath.angle_to(from, _bm_dir[at])
	return leg if absf(leg) <= absf(turn) + LEG_SLACK else 0.0


## Live beam `at` has turned by `turn` to where it is: it hits every body in the wedge between, but for
## those on its line now, which its own ray hits (`_beam_cast`). True when a body it may hit is there, on
## its line too. A hit may end the beam.
func _sweep(at: int, turn: float) -> bool:
	if not _meets_body(at, turn):
		return false
	_flush_walks()
	_sweep_between(at, turn)
	return true


## The rays of `_sweep` between where live beam `at` was and where it is, in the order it turned.
func _sweep_between(at: int, turn: float) -> void:
	var reach: float = _turn_rim(at) + _bm_length[at]
	var rays: int = mini(ceili(absf(turn) * reach / maxf(_beam_width(at) * 2.0, 1.0)), SWEEP_MOST)
	var born: int = _bm_born[at]
	var origin: Vector2 = _bm_origin[at]
	var dir: Vector2 = _bm_dir[at]
	var angle: float = DMath.angle(dir)
	for n in range(1, rays):
		var way: float = angle - turn * (1.0 - float(n) / float(rays))
		_bm_dir[at] = DMath.from_angle(way)
		if _bm_parent[at] >= 0:
			_bm_origin[at] = _leg_start(_bm_gate_out[at], _bm_dir[at])
		_beam_path(at)
		_beam_cast(at, true, false)
		if _bm_on[at] == 0 or _bm_born[at] != born:
			return
	_bm_origin[at] = origin
	_bm_dir[at] = dir


## What live beam `at` turns round: where it starts, or its gate for a leg out of a portal.
func _turn_centre(at: int) -> Vector2:
	return kit.projectiles.gate_position(_bm_gate_out[at]) if _bm_parent[at] >= 0 else _bm_origin[at]


## How far from there it starts.
func _turn_rim(at: int) -> float:
	return kit.projectiles.gate_radius(_bm_gate_out[at]) + 1.0 if _bm_parent[at] >= 0 else 0.0


## True when a body live beam `at` has not hit a moment ago may touch the wedge it turned through by
## `turn`, or its line now, whatever stands between (the rays find that out): one look at the targets
## (`Projectiles.sweep`), from what it turns round. A beam that waves, curls or turns at walls leaves its
## wedge: it looks all round, as far as its path is long.
func _meets_body(at: int, turn: float) -> bool:
	var spell: CompiledSpell = _bm_spell[at]
	var width: float = _beam_width(at)
	var centre: Vector2 = _turn_centre(at)
	var near: float = centre.distance_to(_bm_origin[at])
	var far: float = maxf(near, _turn_rim(at)) + _bm_length[at]
	var half: float = PI
	var inner: float = 0.0
	var middle: Vector2 = _bm_dir[at]
	var bounces: bool = kit.bounces(spell) > 0
	var back: float = 0.0
	if not bounces and _bm_curl[at] == 0.0 and spell.behaviour(ModifierBase.Behaviour.SPIRAL) <= 0.0:
		var side: float = absf(turn) * 0.5
		middle = DMath.rotated(middle, -turn * 0.5)
		if side <= LOOK_BACK_TURN and width * 2.0 < LOOK_BACK:
			# From behind: seen from the centre its width is widest where it starts, and as an angle would
			# take in far more than it at its far end. At `r` out the wedge is `r * side` and its width off
			# its middle, at most, and `0.96 r` less its width along it, at least; widest seen at an end.
			# One too wide for that (a grown one) looks all round.
			back = LOOK_BACK
			half = maxf((width + near * side) / (back + near * 0.96 - width), (width + far * side) / (back + far * 0.96 - width))
			inner = back + near * 0.96 - width
			centre -= middle * back
		elif near > width * 2.0:
			half = minf(side + DMath.asin(width / near), PI)
			inner = near - width
	# The body it is cast from is spared, unless it may come back to it off a wall.
	var source: Node = _bm_source[at] if not bounces and is_instance_valid(_bm_source[at]) else null
	var found: int = kit.projectiles.sweep(_bm_actor[at], centre, middle, 1, -half, half, back + far + width, SpellRuntime.HITS, source, false, inner, false)
	var recent: RecentHits = _bm_recent[at]
	recent.now = kit.clock()
	for n in found:
		if not recent.spares(kit.projectiles.key_of(kit.projectiles.sweep_nodes[n])):
			return true
	return false


## Live beam `at`, which turns, is over with `left` seconds of its life to go when its last step began:
## it turns for those and hits what it meets, so it goes as far round as its life is long.
func _last_turn(at: int, left: float) -> void:
	var from: Vector2 = _bm_dir[at]
	_beam_follow(at, left)
	if _bm_on[at] == 0:
		return
	var born: int = _bm_born[at]
	var meets: bool = _sweep(at, _turned(at, from, left))
	if _bm_on[at] == 0 or _bm_born[at] != born:
		return
	_flush_walks()
	_beam_path(at)
	_beam_cast(at, meets, false)


## True when live beam `at`, between its hits, may walk its ray with the others (`_flush_walks`): its
## walk sends nothing and its guard and gates do nothing (no bounce, no shield or deflect, cast by a
## body, not falling, no gate open and no ray caster set), so all its step leaves after its walk is
## its row, read from the walk, and its pass over the floor (queued for the floor, in turn).
func _walks_along(at: int) -> bool:
	var spell: CompiledSpell = _bm_spell[at]
	return _bm_caster[at] < 0 and _bm_shield[at] <= 0 and kit.bounces(spell) == 0 and spell.behaviour(ModifierBase.Behaviour.DEFLECT) <= 0.0 and _air(at) == 0.0 and kit.projectiles.walks_batch()


## Queues live beam `at`'s walk for `_flush_walks`.
func _queue_walk(at: int) -> void:
	if _walk_rows.size() <= _walk_count:
		var size: int = maxi(SpellLimits.BEAM_ROWS_START, _walk_count * 2)
		_walk_rows.resize(size)
		_walk_actors.resize(size)
		_walk_offsets.resize(size)
		_walk_counts.resize(size)
		_walk_lengths.resize(size)
		_walk_pierces.resize(size)
		_walk_widths.resize(size)
		_walk_ghosts.resize(size)
		_walk_sources.resize(size)
		_walk_got.resize(size)
		_walk_ends.resize(size)
		_walk_headings.resize(size)
	_walk_rows[_walk_count] = at
	_walk_count += 1


## The queued beams walk their rays (`Projectiles.ray_walks`), each as `_beam_cast` walks a beam
## between its hits, then, in row order, take what their walk found and pass over the floor, as the
## rest of their step (`_beam_step`) does; their gates (none open) and guards (none) do nothing.
func _flush_walks() -> void:
	var count: int = _walk_count
	if count == 0:
		return
	_walk_count = 0
	for k in count:
		var at: int = _walk_rows[k]
		var spell: CompiledSpell = _bm_spell[at]
		_walk_actors[k] = _bm_actor[at]
		_walk_offsets[k] = at * _bm_stride
		_walk_counts[k] = _bm_count[at]
		_walk_lengths[k] = _bm_length[at]
		_walk_pierces[k] = spell.pierce
		_walk_widths[k] = _beam_width(at)
		_walk_ghosts[k] = 1 if kit.ghost(spell) else 0
		_walk_sources[k] = _bm_source[at] if is_instance_valid(_bm_source[at]) else null
	kit.projectiles.ray_walks(count, _walk_actors, _bm_points, _walk_offsets, _walk_counts, _walk_lengths, _walk_pierces, _walk_widths, _walk_ghosts, _walk_sources, SpellRuntime.HITS, _walk_got, _walk_ends, _walk_headings)
	for k in count:
		var at: int = _walk_rows[k]
		_walk_sources[k] = null
		_steer_row = at
		_bm_reach[at] = _walk_got[k]
		_bm_tip[at] = _walk_ends[k]
		_bm_tip_dir[at] = _walk_headings[k]
		# What a walk with no gate open leaves of one (`_keep_gate`).
		_bm_gate[at] = -1
		_bm_gate_heading[at] = Vector2.ZERO
		_bm_gate_left[at] = 0.0
		kit.pass_floor(_end_spell(at), _bm_tag[at], _bm_actor[at], _bm_end[at], _bm_end[at])


## Puts live beam `at` where its caster holds it now (`_held_way`) and turns it: along what holds it, or
## round by itself for one that circles (Orbit), whatever its caster aims at.
func _beam_follow(at: int, delta: float) -> void:
	if _bm_parent[at] >= 0:
		_leg_follow(at)
		return
	var way: Vector2 = _held_way(at)
	if _bm_on[at] == 0:
		return
	if _bm_sweep[at] != 0.0:
		_bm_turn[at] = wrapf(_bm_turn[at] + _bm_sweep[at] * delta, -PI, PI)
		_bm_dir[at] = DMath.from_angle(_bm_turn[at])
	elif way.is_finite():
		_bm_dir[at] = DMath.rotated(way, _bm_turn[at])
	if _held and _bm_side[at] != 0.0:
		_bm_origin[at] = Broadside.place(kit, _bm_spell[at], _bm_origin[at], _bm_dir[at], _bm_side[at])


## Puts the start of live beam `at` where its caster holds it now: a body (the wizard's, or one that
## fired its payload, a totem's) at its staff's tip, a shot as it flies. Gives which way that points (a
## body's aim, a shot's way), INF for none. A beam whose body has no aim any more (down, gone) ends
## quietly; one whose shot is gone stays where the shot last was.
func _held_way(at: int) -> Vector2:
	var caster: int = _bm_caster[at]
	var holder: int = SpellRuntime.body_of(caster, _bm_actor[at])
	_held = false
	if holder >= 0:
		var tip: Vector2 = kit.held_origin(holder, _bm_tag[at])
		if tip.is_finite():
			_held = true
			_bm_origin[at] = tip
			return kit.held_dir(holder, _bm_tag[at])
		if kit.aim_seen(holder):
			_end_beam(at, false)
	elif caster >= 0:
		if kit.live_caster_shot(caster, _bm_caster_seq[at]) >= 0:
			_held = true
			_bm_origin[at] = kit.projectiles.get_position_of(caster)
			var way: Vector2 = kit.projectiles.get_velocity_of(caster)
			if not way.is_zero_approx():
				return way.normalized()
		else:
			_bm_caster[at] = SpellRuntime.CASTER_POINT
	elif _bm_ring[at].x > 0.0:
		# A Penta copy cast by its point turns with its ring, still aimed in at the centre.
		var ring: Vector4 = _bm_ring[at]
		var centre: Vector2 = _bm_ring_centre[at]
		var angle: float = ring.y + ring.w * (kit.clock() - ring.z)
		_held = true
		_bm_origin[at] = kit.ring_point(centre, ring.x, angle)
		if not _bm_origin[at].is_equal_approx(centre):
			return _bm_origin[at].direction_to(centre)
	return Vector2.INF


## Lays the path of live beam `at` (`_lay_path`) and finds the flower beds along it.
func _beam_path(at: int) -> void:
	_lay_path(at)
	_find_beds(at)


## The parts of live beam `at` past the flower beds it crosses (`_bm_parts`), along its path as laid or
## walked. A leg out of a portal goes on with what its beam had there. What it crosses in the air (Skyfall)
## lends nothing. With no bed in the world, and none it had, nothing is looked at.
func _find_beds(at: int) -> void:
	var beds: SpellBeds = kit.beds()
	if not beds.live and _bm_parts[at] == 0:
		return
	_clear_parts(at)
	if not beds.live:
		return
	var spell: CompiledSpell = _bm_spell[at]
	var parent: int = _bm_parent[at]
	if parent >= 0 and _bm_on[parent] != 0 and _bm_born[parent] == _bm_parent_born[at]:
		for element: StringName in _end_spell(parent).element_ids:
			spell = _add_part(at, 0.0, spell, element)
	var base: int = at * _bm_stride
	var walked: float = 0.0
	var air: float = _air(at)
	for n in _bm_count[at] - 1:
		if walked >= _bm_length[at]:
			break
		var a: Vector2 = _bm_points[base + n]
		var b: Vector2 = _bm_points[base + n + 1]
		var met: int = beds.crossings(a, b)
		for k in met:
			if walked + beds.found_at[k] >= air:
				spell = _add_part(at, walked + beds.found_at[k], spell, beds.found[k])
		walked += a.distance_to(b)


## From `along` on, live beam `at`, there `spell`, has `element` too: its spell from there on (`spell` when
## that adds nothing).
func _add_part(at: int, along: float, spell: CompiledSpell, element: StringName) -> CompiledSpell:
	var now: CompiledSpell = kit.beds().lent(spell, element)
	if now == spell:
		return spell
	var first: int = at * RayHit.PARTS_MOST
	var n: int = _bm_parts[at]
	if n > 0 and (n == RayHit.PARTS_MOST or _bm_part_from[first + n - 1] == along):
		n -= 1
	else:
		_bm_part_from[first + n] = along
	_bm_part_spell[first + n] = now
	_bm_parts[at] = n + 1
	return now


func _clear_parts(at: int) -> void:
	for n in _bm_parts[at]:
		_bm_part_spell[at * RayHit.PARTS_MOST + n] = null
	_bm_parts[at] = 0


## The spell of live beam `at` `along` pixels along its path.
func _spell_along(at: int, along: float) -> CompiledSpell:
	for n in range(_bm_parts[at] - 1, -1, -1):
		if along >= _bm_part_from[at * RayHit.PARTS_MOST + n]:
			return _bm_part_spell[at * RayHit.PARTS_MOST + n]
	return _bm_spell[at]


## The spell of live beam `at` where it ends now.
func _end_spell(at: int) -> CompiledSpell:
	return _spell_along(at, _bm_reach[at]) if _bm_parts[at] > 0 else _bm_spell[at]


## The path live beam `at` follows (`_bm_points`): straight along its way for its `ray_length`,
## or, when it homes, bent onto a target in front of it (picked by `Projectiles.homing_point` and
## kept while it can), then for each pierce it has bent on from there toward another, as a homing
## shot picks a new target after a hit; past the last it goes straight on, or curls (`_lay_way`). With
## spiral the whole
## path waves sideways (`_wave`). Its hits cut it at its `ray_length` (`ray_points`). `beam_bend`
## and `beam_end` keep its first curve. Where each
## leg's target is in the path goes to `_steer_goals`, for `_beam_steer`: a homing beam that turns
## at a wall homes again from there with the legs it has not reached.
func _lay_path(at: int) -> void:
	var spell: CompiledSpell = _bm_spell[at]
	var origin: Vector2 = _bm_origin[at]
	var way: Vector2 = _bm_dir[at]
	var length: float = _bm_length[at]
	var steer: CompiledSpell = _bm_steer[at] if _bm_steer[at] != null else spell
	var legs: int = maxi(spell.pierce, 0) + 1 if steer.homing_range > 0.0 else 0
	_fit_beam_points(legs * SpellRuntime.ProjectilesScript.RAY_SEGMENTS + 1 + _way_points(at, length))
	var base: int = at * _bm_stride
	_bm_points[base] = origin
	var count: int = 1
	_bm_bend[at] = origin + way * (length * 0.5)
	_bm_end[at] = origin + way * length
	var from: Vector2 = origin
	var walked: float = 0.0
	_steer_goal_count = 0
	if steer.homing_range > 0.0:
		for leg in legs:
			var homing: Homing = _bm_homing[at * _bm_legs + leg]
			var goal: Vector2 = homing.point(kit.projectiles, _bm_actor[at], from, way)
			if not goal.is_finite() or walked >= length or _picked_before(at, leg):
				homing.keep = 0
				break
			var bend: Vector2 = from + way * (from.distance_to(goal) * 0.6)
			if leg == 0:
				_bm_bend[at] = bend
				_bm_end[at] = goal
			for n in range(1, SpellRuntime.ProjectilesScript.RAY_SEGMENTS + 1):
				var t: float = float(n) / SpellRuntime.ProjectilesScript.RAY_SEGMENTS
				var u: float = 1.0 - t
				var point: Vector2 = from * (u * u) + bend * (2.0 * u * t) + goal * (t * t)
				walked += _bm_points[base + count - 1].distance_to(point)
				_bm_points[base + count] = point
				count += 1
			_add_steer_goal(count - 1)
			# It leaves the target the way the curve came in.
			if not goal.is_equal_approx(bend):
				way = bend.direction_to(goal)
			from = goal
	if walked < length:
		count += _lay_way(at, _bm_points, base + count, from, way, length - walked)
		if _bm_curl[at] != 0.0 and _steer_goal_count == 0:
			_bm_end[at] = _bm_points[base + count - 1]
	var spiral: float = spell.behaviour(ModifierBase.Behaviour.SPIRAL)
	if spiral > 0.0:
		# It waves along the whole path; its legs' targets keep their place in it.
		var made: int = _wave(_bm_points, base + 1, count - 1, spiral * 0.5, origin)
		_fit_beam_points(made + 1)
		base = at * _bm_stride
		for n in made:
			_bm_points[base + 1 + n] = _wave_points[n]
		for k in _steer_goal_count:
			_steer_goals[k] = _wave_index[_steer_goals[k] - 1]
		count = made + 1
	_bm_count[at] = count


## The points `_lay_way` lays for `length` pixels of live beam `at`'s own way.
func _way_points(at: int, length: float) -> int:
	return 1 if _bm_curl[at] == 0.0 else maxi(ceili(length / SpellLimits.BEAM_CURL_STEP), 1)


## Lays `length` pixels of live beam `at`'s own way, where nothing steers it, from `from` along `way`
## into `points` from index `first` on: straight, or bent by its curl (`_bm_curl`) in pieces of
## SpellLimits.BEAM_CURL_STEP. Returns how many points.
func _lay_way(at: int, points: PackedVector2Array, first: int, from: Vector2, way: Vector2, length: float) -> int:
	var count: int = _way_points(at, length)
	if count == 1:
		points[first] = from + way * length
		return 1
	var piece: float = length / float(count)
	var turn: float = _bm_curl[at] * piece
	var heading: Vector2 = DMath.rotated(way, turn * 0.5)
	for n in count:
		from += heading * piece
		points[first + n] = from
		heading = DMath.rotated(heading, turn)
	return count


## A homing, curling or spiral live beam (`_steer_row`) turned off a wall at point `turn` of its path
## (`at`, going `way` off the wall, `left` pixels of it left): it homes again from there, as it did
## from its staff, with the legs it had not reached before the wall (a leg's target past the turn
## was not reached: `_steer_goals`), then goes on its own way (`_lay_way`) for what is left, waving all the way
## with spiral. Returns the points after `at` (`Projectiles.ray_points` asks at every turn); the
## same rule as a homing or spiral shot, which steers and weaves again after it bounces.
func _beam_steer(turn: int, at: Vector2, way: Vector2, left: float) -> PackedVector2Array:
	var row: int = _steer_row
	var spell: CompiledSpell = _bm_spell[row] if row >= 0 else null
	var count: int = 0
	var spiral: float = spell.behaviour(ModifierBase.Behaviour.SPIRAL) if spell != null else 0.0
	var homing_range: float = (_bm_steer[row] if _bm_steer[row] != null else spell).homing_range if spell != null else 0.0
	if spell == null or (homing_range <= 0.0 and spiral <= 0.0 and _bm_curl[row] == 0.0):
		_steer_points.resize(0)
		return _steer_points
	var reached: int = 0
	while reached < _steer_goal_count and _steer_goals[reached] < turn:
		reached += 1
	_steer_goal_count = reached
	var legs: int = maxi(spell.pierce, 0) + 1 if homing_range > 0.0 else 0
	var from: Vector2 = at
	var heading: Vector2 = way
	var walked: float = 0.0
	if _steer_points.size() < legs * SpellRuntime.ProjectilesScript.RAY_SEGMENTS + 1:
		_steer_points.resize(legs * SpellRuntime.ProjectilesScript.RAY_SEGMENTS + 1)
	for leg in range(reached, mini(legs, _bm_legs)):
		var homing: Homing = _bm_homing[row * _bm_legs + leg]
		var goal: Vector2 = homing.point(kit.projectiles, _bm_actor[row], from, heading)
		if not goal.is_finite() or walked >= left or _picked_before(row, leg):
			homing.keep = 0
			break
		var bend: Vector2 = from + heading * (from.distance_to(goal) * 0.6)
		var prev: Vector2 = from
		for n in range(1, SpellRuntime.ProjectilesScript.RAY_SEGMENTS + 1):
			var t: float = float(n) / SpellRuntime.ProjectilesScript.RAY_SEGMENTS
			var u: float = 1.0 - t
			var point: Vector2 = from * (u * u) + bend * (2.0 * u * t) + goal * (t * t)
			walked += prev.distance_to(point)
			_steer_points[count] = point
			count += 1
			prev = point
		# The goal's index in the path: the turn's, plus the points after it.
		_add_steer_goal(turn + count)
		if not goal.is_equal_approx(bend):
			heading = bend.direction_to(goal)
		from = goal
	if walked < left:
		var room: int = count + _way_points(row, left - walked)
		if _steer_points.size() < room:
			_steer_points.resize(room)
		count += _lay_way(row, _steer_points, count, from, heading, left - walked)
	if spiral > 0.0 and count > 0:
		var made: int = _wave(_steer_points, 0, count, spiral * 0.5, at)
		for k in range(reached, _steer_goal_count):
			_steer_goals[k] = turn + _wave_index[_steer_goals[k] - turn - 1]
		if _steer_points.size() < made:
			_steer_points.resize(made)
		for n in made:
			_steer_points[n] = _wave_points[n]
		count = made
	_steer_points.resize(count)
	return _steer_points


## Notes that a leg's target is point `index` of the steered beam's path.
func _add_steer_goal(index: int) -> void:
	if _steer_goal_count == _steer_goals.size():
		_steer_goals.resize(maxi(8, _steer_goal_count * 2))
	_steer_goals[_steer_goal_count] = index
	_steer_goal_count += 1


## True when leg `leg` of live beam `at` picked a target an earlier leg already bent to: the
## beam then goes straight on instead of doubling back.
func _picked_before(at: int, leg: int) -> bool:
	var id: int = _bm_homing[at * _bm_legs + leg].keep
	for before in leg:
		if _bm_homing[at * _bm_legs + before].keep == id:
			return true
	return false


## Live beam `at` along its curve: with `hit`, its hits, payloads and chain jumps (sent as a
## ray, `_ray_begin`, that `_on_hit` reads); without, only how far it gets. With `ticks` false it is no
## tick of the beam's (one that turns, between them): it hits bodies, and nothing else hears of it.
func _beam_cast(at: int, hit: bool, ticks: bool) -> void:
	if hit and kit.beds().live and kit.bounces(_bm_spell[at]) > 0:
		# It turns at walls, so where it goes, and what it crosses there, is known once it is walked.
		_beam_cast(at, false, false)
		_lay_path(at)
	var spell: CompiledSpell = _bm_spell[at]
	var tag: int = _bm_tag[at]
	var actor: int = _bm_actor[at]
	# Ranged along its length: it spares the body it is cast from until its path has left it.
	var source: Node = _bm_source[at] if is_instance_valid(_bm_source[at]) else null
	var bounces: int = kit.bounces(spell)
	var ghost: bool = kit.ghost(spell)
	var width: float = _beam_width(at)
	# A homing, curling or spiral beam that turns at a wall homes, bends and waves again from there (`_beam_steer`).
	var homes: bool = (_bm_steer[at] if _bm_steer[at] != null else spell).homing_range > 0.0
	var steer: Callable = _steer_call if bounces > 0 and (homes or _bm_curl[at] != 0.0 or spell.behaviour(ModifierBase.Behaviour.SPIRAL) > 0.0) else Callable()
	_steer_row = at
	# What a shot casts leaves it: a wall's beam walks out of its wall (rules R4 F8).
	if _bm_caster[at] >= 0:
		kit.projectiles.ray_cast_by(_bm_caster[at])
	# Every portal it meets takes it (no cap: owner, 2026-11-09); a leg out of one walks from the next
	# step on (`step`) with the length the beam had left, so a loop of portals paces itself and ends.
	# It ends at a black hole's core (H5): drawn to its edge, nothing beyond it hit.
	if not hit:
		kit.projectiles.ray_gates = true
		kit.projectiles.ray_wells = true
		kit.projectiles.ray_air = _air(at)
		_bm_reach[at] = kit.projectiles.ray_points(actor, _bm_points, at * _bm_stride, _bm_count[at], _bm_length[at], spell.pierce, SpellRuntime.HITS, tag, width, source, false, bounces, steer, ghost)
		_bm_tip[at] = kit.projectiles.ray_end
		_bm_tip_dir[at] = kit.projectiles.ray_end_heading
		_keep_gate(at)
		if bounces > 0:
			_beam_keep_path(at)
		return
	# Kept: a hit handler may end this beam or reuse its row.
	var with: HitProfile = _bm_hit[at]
	var ray: RayHit = kit.ray_begin(tag, _bm_dir[at], _bm_chain[at], _bm_prev[at], with, -1)
	for n in _bm_parts[at]:
		var part: CompiledSpell = _bm_part_spell[at * RayHit.PARTS_MOST + n]
		ray.add_part(_bm_part_from[at * RayHit.PARTS_MOST + n], kit.beds().hit_as(spell, part, with) if with != null else part.hit)
	kit.projectiles.ray_gates = true
	kit.projectiles.ray_wells = true
	kit.projectiles.ray_air = _air(at)
	if _turns(at):
		var recent: RecentHits = _bm_recent[at]
		recent.now = kit.clock()
		recent.wait = SpellLimits.BEAM_TICK
		kit.projectiles.ray_recent = recent
		kit.projectiles.ray_quiet = not ticks
	var got: float = kit.projectiles.ray_points(actor, _bm_points, at * _bm_stride, _bm_count[at], _bm_length[at], spell.pierce, SpellRuntime.HITS, tag, width, source, true, bounces, steer, ghost)
	var well: int = kit.projectiles.ray_well
	var gate: int = kit.projectiles.ray_gate
	var gate_heading: Vector2 = kit.projectiles.ray_gate_heading
	var gate_left: float = kit.projectiles.ray_gate_left
	var tip: Vector2 = kit.projectiles.ray_end
	var tip_dir: Vector2 = kit.projectiles.ray_end_heading
	var turned: bool = bounces > 0 and kit.projectiles.ray_path_count > 0
	kit.ray_end()
	# A tick that ended at a core feeds its hole (H5, H6), with what it hit with.
	if well >= 0 and ticks:
		var fed_by: HitProfile = with if with != null else kit.shot_hit(tag, -1)
		if fed_by != null:
			kit.projectiles.feed_well(well, fed_by.damage * SpellLimits.HOLE_BEAM_FEED)
	# A hit handler may have ended this beam (a rebuild) or reused its row.
	if _bm_on[at] != 0 and _bm_spell[at] == spell and _bm_tag[at] == tag:
		_bm_reach[at] = got
		_bm_tip[at] = tip
		_bm_tip_dir[at] = tip_dir
		if ticks:
			_bm_hit_at[at] = kit.clock()
		_bm_gate[at] = gate
		_bm_gate_heading[at] = gate_heading
		_bm_gate_left[at] = gate_left
		if turned:
			_beam_keep_path(at)
	kit.cast_jumps()


## What the last ray of live beam `at` said of the gate it stopped at (`Projectiles.ray_gate`).
func _keep_gate(at: int) -> void:
	_bm_gate[at] = kit.projectiles.ray_gate
	_bm_gate_heading[at] = kit.projectiles.ray_gate_heading
	_bm_gate_left[at] = kit.projectiles.ray_gate_left


## How much of live beam `at`'s length is in the air: a falling beam's (Skyfall) down to the band
## above its floor line (`Projectiles.FALL_BAND`), where it starts to strike; 0 for any other.
func _air(at: int) -> float:
	var floor_y: float = _bm_floor[at]
	if not is_finite(floor_y) or _bm_dir[at].y <= 0.0:
		return 0.0
	return maxf((floor_y - SpellRuntime.ProjectilesScript.FALL_BAND - _bm_origin[at].y) / _bm_dir[at].y, 0.0)


## Live beam `at` stopped at a gate: a leg goes on from every gate it leads to (P4), each a full
## copy of the beam (owner, 2026-11-05), opened once and kept while the beam reaches that gate.
## A leg opened now waits for the next step to walk (`step`).
func _open_legs(at: int) -> void:
	var gate: int = _bm_gate[at]
	if gate < 0 or _bm_gate_left[at] <= 0.5:
		return
	var outs: int = kit.projectiles.gate_outs(gate, _gate_outs)
	for k in outs:
		var out: int = _gate_outs[k]
		var known: bool = false
		for row in _bm_on.size():
			if _bm_on[row] != 0 and _bm_parent[row] == at and _bm_parent_born[row] == _bm_born[at] and _bm_gate_in[row] == gate and _bm_gate_out[row] == out:
				known = true
				break
		if not known:
			_start_leg(at, gate, out)


## A leg of live beam `parent` out of gate `out`, which it came to by `gate`.
func _start_leg(parent: int, gate: int, out: int) -> void:
	var spell: CompiledSpell = _bm_spell[parent]
	var tag: int = _bm_tag[parent]
	var at: int = _bm_on.find(0)
	if at < 0:
		at = _bm_on.size()
		_grow_beams()
	_bm_on[at] = 1
	_bm_born[at] = _bm_next_born
	_bm_next_born += 1
	_bm_spell[at] = spell
	_bm_source[at] = null
	_bm_tag[at] = tag
	_bm_actor[at] = _bm_actor[parent]
	_bm_life[at] = _bm_life[parent]
	_bm_span[at] = _bm_span[parent]
	_bm_tick[at] = 0.0
	_bm_chain[at] = _bm_chain[parent]
	_bm_prev[at] = _bm_prev[parent]
	_bm_echoed[at] = _bm_echoed[parent]
	_bm_hit[at] = _bm_hit[parent]
	_bm_zap_hit[at] = _bm_zap_hit[parent]
	var portal: CompiledSpell = kit.gate_spell(gate)
	_take_portal(at, portal)
	_bm_zap_rolls[at] = 0
	_bm_zapped_count[at] = 0
	_bm_due_count[at] = 0
	_bm_shield[at] = roundi(spell.behaviour(ModifierBase.Behaviour.SHIELD))
	_bm_caster[at] = SpellRuntime.CASTER_POINT
	_bm_caster_seq[at] = 0
	_bm_turn[at] = 0.0
	_bm_sweep[at] = _bm_sweep[parent]
	_bm_side[at] = 0.0
	_bm_curl[at] = _bm_curl[parent]
	_bm_reach[at] = 0.0
	_bm_hit_at[at] = kit.clock()
	_bm_gate[at] = -1
	_bm_parent[at] = parent
	_bm_parent_born[at] = _bm_born[parent]
	_bm_gate_in[at] = gate
	_bm_gate_out[at] = out
	_bm_floor[at] = INF
	# Its own homing, or else the portal's: a portal's homing steers what comes out of it.
	_bm_steer[at] = portal if portal != null and portal.homing_range > 0.0 and _bm_steer[parent] != null and _bm_steer[parent].homing_range <= 0.0 else _bm_steer[parent]
	var legs: int = maxi(spell.pierce, 0) + 1
	_fit_beam_legs(legs)
	for leg in legs:
		_bm_homing[at * _bm_legs + leg].start(_bm_steer[at], hash(Vector2i(_bm_born[at], leg)))
	_bm_count[at] = 0
	kit.shot_started(tag)
	_leg_follow(at)
	if _bm_on[at] != 0:
		_beam_path(at)
		_bm_tip[at] = _bm_origin[at]
		_bm_tip_dir[at] = _bm_dir[at]


## What comes out of a portal takes its infusion (owner, 2026-11-05): `portal`'s (null: none), on what
## live beam `at` hits with.
func _take_portal(at: int, portal: CompiledSpell) -> void:
	if portal == null:
		return
	var spell: CompiledSpell = _bm_spell[at]
	var merged: HitProfile = kit.merge_hit(_bm_hit[at] if _bm_hit[at] != null else spell.hit, portal.hit)
	if merged == null:
		return
	_bm_hit[at] = merged
	if spell.zap_hit != null:
		_bm_zap_hit[at] = StaffCompiler.zap_hit(merged)


## Live beam `at` takes the infusion of every portal leg `leg` came through, the first one first (none
## when `leg` is no leg).
func _take_portals(at: int, leg: int) -> void:
	var parent: int = _bm_parent[leg]
	if parent < 0:
		return
	if _bm_on[parent] != 0 and _bm_born[parent] == _bm_parent_born[leg]:
		_take_portals(at, parent)
	_take_portal(at, kit.gate_spell(_bm_gate_in[leg]))


## A leg out of a portal starts where its beam comes out of its gate, going the way the gates turn
## it, as long as its beam had left; it ends quietly once its beam no longer reaches that gate (or
## the beam or a gate is gone).
func _leg_follow(at: int) -> void:
	var parent: int = _bm_parent[at]
	var gate: int = _bm_gate_in[at]
	var out: int = _bm_gate_out[at]
	if _bm_on[parent] == 0 or _bm_born[parent] != _bm_parent_born[at] or _bm_gate[parent] != gate or not kit.projectiles.gate_open(gate) or not kit.projectiles.gate_open(out) or _bm_gate_left[parent] <= 0.5:
		_end_beam(at, false)
		return
	var way: Vector2 = kit.projectiles.gate_turn(gate, out, _bm_gate_heading[parent])
	if way.is_zero_approx():
		way = kit.projectiles.gate_face(out)
	way = way.normalized()
	_bm_origin[at] = _leg_start(out, way)
	_bm_dir[at] = way
	_bm_length[at] = _bm_gate_left[parent]


## Where a leg out of gate `out` going `way` starts: at its rim, short of a wall between.
func _leg_start(out: int, way: Vector2) -> Vector2:
	var centre: Vector2 = kit.projectiles.gate_position(out)
	return kit.projectiles.grid().clip_to_walls(centre, centre + way * (kit.projectiles.gate_radius(out) + 1.0))


## Live beam `at` follows the path its last ray walked (`Projectiles.ray_path`), so a beam that
## turned at walls is drawn along its turns.
func _beam_keep_path(at: int) -> void:
	var count: int = kit.projectiles.ray_path_count
	if count < 2:
		return
	_fit_beam_points(count)
	var base: int = at * _bm_stride
	for n in count:
		_bm_points[base + n] = kit.projectiles.ray_path[n]
	_bm_count[at] = count
	_find_beds(at)


## How far either side of its line live beam `at` hits: half its carrier's size, times its
## growth for every second it has been on, up to the room's size (as a growing shot).
func _beam_width(at: int) -> float:
	var spell: CompiledSpell = _bm_spell[at]
	if spell.behaviour(ModifierBase.Behaviour.GROWTH) <= 1.0:
		return spell.radius * 0.5
	return width_of(spell, _bm_span[at] - _bm_life[at], kit.projectiles.room_size())


## How far either side of its line a beam of `spell` hits when it has been on `seconds`, in a room
## `room` pixels wide (`_beam_width`; what a view that holds the numbers works out itself,
## `BeamView.growth`).
static func width_of(spell: CompiledSpell, seconds: float, room: float) -> float:
	var width: float = spell.radius * 0.5
	var growth: float = spell.behaviour(ModifierBase.Behaviour.GROWTH)
	if growth > 1.0:
		width = minf(width * DMath.pow(growth, seconds), maxf(room, width))
	return width


## Live beam `at` pulls (magnet) the enemies within its card's reach toward its line: one pull for
## each piece of its path, as far as it got (`pull_requested` with the piece's two ends).
func _beam_pull(at: int) -> void:
	var spell: CompiledSpell = _bm_spell[at]
	var reach: float = spell.behaviour(ModifierBase.Behaviour.MAGNET)
	var base: int = at * _bm_stride
	var walked: float = 0.0
	for n in _bm_count[at] - 1:
		if walked >= _bm_reach[at]:
			break
		var a: Vector2 = _bm_points[base + n]
		var b: Vector2 = _bm_points[base + n + 1]
		var piece: float = a.distance_to(b)
		if walked + piece > _bm_reach[at]:
			b = a.move_toward(b, _bm_reach[at] - walked)
		kit.events.pull_requested.emit(_bm_actor[at], a, reach, SpellLimits.MAGNET_PULL, _bm_tag[at], b)
		walked += piece


## The path `start`, `points[first]` .. `points[first + count - 1]` waving sideways (spiral on a
## beam, rules R4f), as a spiral shot weaves round its line: every piece cut into pieces of
## BEAM_WAVE / BEAM_WAVE_STEPS pixels at most, each new point moved `amp * sin` of how far along
## it is (a wave every BEAM_WAVE pixels; `start` stays put) off its piece. The points after
## `start` go to `_wave_points`; `_wave_index[i]` is how many of them reach `points[first + i]`
## (its index in the waved path, `start` being 0). Returns how many. Allocation-free once grown.
func _wave(points: PackedVector2Array, first: int, count: int, amp: float, start: Vector2) -> int:
	var most: float = SpellLimits.BEAM_WAVE / SpellLimits.BEAM_WAVE_STEPS
	if _wave_index.size() < count:
		_wave_index.resize(count)
	var made: int = 0
	var walked: float = 0.0
	var from: Vector2 = start
	for i in count:
		var to: Vector2 = points[first + i]
		var piece: float = from.distance_to(to)
		var pieces: int = maxi(ceili(piece / most), 1)
		var side: Vector2 = from.direction_to(to).orthogonal()
		if _wave_points.size() < made + pieces:
			_wave_points.resize(maxi(made + pieces, _wave_points.size() * 2))
		for n in range(1, pieces + 1):
			var t: float = float(n) / pieces
			_wave_points[made] = from.lerp(to, t) + side * (amp * DMath.sin(TAU * (walked + piece * t) / SpellLimits.BEAM_WAVE))
			made += 1
		_wave_index[i] = made
		walked += piece
		from = to
	return made


## Live beam `at` is over. With `finished` (its life ran out), its `blast` and its `on expire`
## payload happen where it ends; a beam switched off, rebuilt or dropped ends quietly.
func _end_beam(at: int, finished: bool) -> void:
	if _bm_on[at] == 0:
		return
	# What an end sets off comes after the walks of the beams before it.
	_flush_walks()
	_bm_on[at] = 0
	var spell: CompiledSpell = _end_spell(at)
	var tag: int = _bm_tag[at]
	var actor: int = _bm_actor[at]
	_clear_parts(at)
	_bm_parent[at] = -1
	_bm_gate[at] = -1
	_bm_spell[at] = null
	_bm_steer[at] = null
	_bm_source[at] = null
	_bm_hit[at] = null
	_bm_zap_hit[at] = null
	_drop_zaps(at)
	_bm_recent[at].forget()
	var tip: Vector2 = _bm_tip[at]
	if finished and spell != null and _bm_reach[at] > 0.0 and tip.is_finite():
		kit.land(spell, tag, actor, tip)
		if spell.fires_on(TriggerBase.Event.EXPIRE):
			kit.fire_payloads(spell, TriggerBase.Event.EXPIRE, tag, actor, tip, _bm_tip_dir[at] if not _bm_tip_dir[at].is_zero_approx() else _bm_dir[at], null)
	kit.shot_ended(tag)


## Doubles the live beam rows (every one is on). A frame allocates only the first time it has
## more beams than any before it.
func _grow_beams() -> void:
	var size: int = _bm_on.size() * 2
	_bm_on.resize(size)
	_bm_born.resize(size)
	_bm_spell.resize(size)
	_bm_source.resize(size)
	_bm_tag.resize(size)
	_bm_actor.resize(size)
	_bm_caster.resize(size)
	_bm_caster_seq.resize(size)
	_bm_life.resize(size)
	_bm_span.resize(size)
	_bm_tick.resize(size)
	_bm_turn.resize(size)
	_bm_ring_centre.resize(size)
	_bm_ring.resize(size)
	_bm_sweep.resize(size)
	_bm_side.resize(size)
	_fit_recent(size)
	_bm_count.resize(size)
	_bm_chain.resize(size)
	_bm_prev.resize(size)
	_bm_hit.resize(size)
	_bm_echoed.resize(size)
	_bm_shield.resize(size)
	_bm_origin.resize(size)
	_bm_dir.resize(size)
	_bm_bend.resize(size)
	_bm_end.resize(size)
	_bm_reach.resize(size)
	_bm_tip.resize(size)
	_bm_tip_dir.resize(size)
	_bm_hit_at.resize(size)
	for column: Variant in [_bm_length, _bm_gate, _bm_gate_heading, _bm_gate_left, _bm_parent, _bm_parent_born, _bm_gate_in, _bm_gate_out, _bm_floor, _bm_steer, _bm_curl]:
		column.resize(size)
	_bm_parts.resize(size)
	_bm_part_from.resize(size * RayHit.PARTS_MOST)
	_bm_part_spell.resize(size * RayHit.PARTS_MOST)
	_bm_zap_hit.resize(size)
	_bm_zap_rolls.resize(size)
	_bm_zapped_count.resize(size)
	_bm_due_count.resize(size)
	_bm_zapped.resize(size * SpellRuntime.ZAP_MEMORY)
	_bm_zapped_at.resize(size * SpellRuntime.ZAP_MEMORY)
	_bm_due_body.resize(size * SpellRuntime.ZAP_DUE)
	_bm_due_at.resize(size * SpellRuntime.ZAP_DUE)
	_bm_points.resize(size * _bm_stride)
	while _bm_homing.size() < size * _bm_legs:
		_bm_homing.append(Homing.new())


## Every live beam row has room for `count` points: the rows are laid out again, wider, the
## first time a beam needs more (a homing beam with more pierce, a beam turning at more walls).
func _fit_beam_points(count: int) -> void:
	if count <= _bm_stride:
		return
	var stride: int = maxi(count, _bm_stride * 2)
	var points := PackedVector2Array()
	points.resize(_bm_on.size() * stride)
	for row in _bm_on.size():
		for n in mini(_bm_count[row], _bm_stride):
			points[row * stride + n] = _bm_points[row * _bm_stride + n]
	_bm_points = points
	_bm_stride = stride


## Each of `rows` live beam rows has its own list of the bodies it hit a moment ago.
func _fit_recent(rows: int) -> void:
	while _bm_recent.size() < rows:
		_bm_recent.append(RecentHits.new())


## Every live beam row has room for `legs` homing legs (laid out again, wider, when it has not).
func _fit_beam_legs(legs: int) -> void:
	if legs <= _bm_legs:
		return
	var width: int = maxi(legs, _bm_legs * 2)
	var homing: Array[Homing] = []
	for row in _bm_on.size():
		for leg in width:
			homing.append(_bm_homing[row * _bm_legs + leg] if leg < _bm_legs else Homing.new())
	_bm_homing = homing
	_bm_legs = width


## Ends the live beams of `tag` quietly (a `hold` switched off, a revoked build).
func end_of(tag: int) -> void:
	for at in _bm_on.size():
		if _bm_on[at] != 0 and _bm_tag[at] == tag:
			_end_beam(at, false)


func changes_infusions() -> bool:
	return true


## Its place, age, way, path, targets and next hit stay as they are: only its infusions change, and with
## them what it hits with, its colour and its sound.
func change_tag(from: int, to: int, spell: CompiledSpell) -> int:
	# The walks before it are of the beams as they were.
	_flush_walks()
	var moved: int = 0
	for at in _bm_on.size():
		if _bm_on[at] == 0 or _bm_tag[at] != from:
			continue
		moved += 1
		_bm_tag[at] = to
		_bm_spell[at] = spell
		if _bm_steer[at] == null or _bm_steer[at].carrier == spell.carrier:
			# Not a portal's homing.
			_bm_steer[at] = spell
		var echoed: bool = _bm_echoed[at] != 0
		_bm_hit[at] = spell.echo_hit if echoed else null
		_bm_zap_hit[at] = spell.echo_zap_hit if echoed else null
		_take_portals(at, at)
	return moved


## See `Carrier.stand`.
func stand(rows: StandingRows) -> void:
	rows.put_off(_bm_on, _bm_actor, _bm_due_at, SpellRuntime.ZAP_DUE)
	rows.put_off(_bm_on, _bm_actor, _bm_zapped_at, SpellRuntime.ZAP_MEMORY)
	rows.put_off_32(_bm_on, _bm_actor, _bm_hit_at)
	for at in _bm_on.size():
		if _bm_on[at] != 0 and rows.holds(_bm_actor[at]):
			_bm_ring[at].z += rows.delta
			_bm_recent[at].put_off(rows.delta)
	rows.park(_bm_on, _bm_actor, _bm_born)


## Runs every live beam on by `delta` (a beam started meanwhile, by a payload, waits for the next).
func step(delta: float) -> void:
	var first_new: int = _bm_next_born
	_walking = walk_together
	for at in _bm_on.size():
		if _bm_on[at] != 0 and _bm_born[at] < first_new:
			kit.cast_as(_bm_caster[at], _bm_caster_seq[at])
			_beam_step(at, delta)
			kit.cast_done()
	_flush_walks()
	_walking = false
	_pull_magnets()
	_step_zaps(delta)


## The live beams, for their look (`gameplay/feel` draws them every frame): `beam_slots()` rows,
## each on or off. A beam on runs along its path (`beam_point_count`, `beam_point`; a homing one
## bends onto a target, `beam_end`, through `beam_bend`, and with pierce on to more), cut to its
## first `beam_reach` pixels (its length, a wall, or the target that spends it).
## `beam_since_hit` is seconds since its last hit; `beam_left` is its life left, 0 to 1, and
## `beam_fade` how whole it looks, 1 to 0 as it dissolves at its end (`Carrier.fade_left`).
func beam_slots() -> int:
	return _bm_on.size()


func beam_on(at: int) -> bool:
	return at >= 0 and at < _bm_on.size() and _bm_on[at] != 0


## The caster (actor id) of live beam `at`; its look is drawn in that actor's ramp.
func beam_caster(at: int) -> int:
	return _bm_actor[at]


func beam_origin(at: int) -> Vector2:
	return _bm_origin[at]


## The points of live beam `at`'s path, from its start; it is drawn along them for its first
## `beam_reach` pixels.
func beam_point_count(at: int) -> int:
	return _bm_count[at]


func beam_point(at: int, n: int) -> Vector2:
	return _bm_points[at * _bm_stride + n]


func beam_bend(at: int) -> Vector2:
	return _bm_bend[at]


func beam_end(at: int) -> Vector2:
	return _bm_end[at]


func beam_reach(at: int) -> float:
	return _bm_reach[at]


## How many times wider than its carrier live beam `at` is now (growth; 1.0 for a plain beam).
func beam_growth(at: int) -> float:
	var spell: CompiledSpell = _bm_spell[at]
	if spell == null or spell.radius <= 0.0:
		return 1.0
	return _beam_width(at) / (spell.radius * 0.5)


func beam_tint(at: int) -> Color:
	return _bm_spell[at].tint if _bm_spell[at] != null else Color.WHITE


## How each different infusion on live beam `at` looks, in slot order (`CompiledSpell.infusion_looks`:
## rgb its tint, alpha its look kind / 255; empty for a plain beam), so its look shows every one.
func beam_infusions(at: int) -> PackedColorArray:
	return _bm_spell[at].infusion_looks if _bm_spell[at] != null else PackedColorArray()


## The id of the card live beam `at` is (`CompiledSpell.carrier_card_id`; &"" for none), so Feel draws it
## by its card's look (`Spells.look_of`).
func beam_carrier_card(at: int) -> StringName:
	return _bm_spell[at].carrier_card_id if _bm_spell[at] != null else &""


## Every infusion on live beam `at`, in slot order (`CompiledSpell.element_ids`: element card ids;
## empty for a plain beam), so Feel sounds each in its hum (`gameplay/feel/beam_sounds.gd`). The
## spell's own array, read only.
func beam_elements(at: int) -> Array[StringName]:
	return _bm_spell[at].element_ids if _bm_spell[at] != null else NO_ELEMENTS


## How many flower beds changed live beam `at` along its path, where it changed the `n`th time (pixels
## along it) and its spell from there on (tests).
func beam_parts(at: int) -> int:
	return _bm_parts[at]


func beam_part_from(at: int, n: int) -> float:
	return _bm_part_from[at * RayHit.PARTS_MOST + n]


func beam_part_spell(at: int, n: int) -> CompiledSpell:
	return _bm_part_spell[at * RayHit.PARTS_MOST + n]


## The packed look kinds of live beam `at` (`CompiledSpell.look`), so it shows its cards.
func beam_look(at: int) -> int:
	return _bm_spell[at].look if _bm_spell[at] != null else 0


## The spell tag of live beam `at` (its cards' motes, `gameplay/feel`; S6 item 10).
func beam_tag(at: int) -> int:
	return _bm_tag[at]


func beam_since_hit(at: int) -> float:
	return kit.clock() - _bm_hit_at[at]


func beam_fade(at: int) -> float:
	return fade_left(_bm_life[at], _bm_span[at])


func beam_left(at: int) -> float:
	return clampf(_bm_life[at] / _bm_span[at], 0.0, 1.0) if _bm_span[at] > 0.0 and _bm_span[at] < SpellLimits.HOLD_LIFETIME else 1.0


## What a viewer may know of the beams' rows now, into `view` (Feel's beams, through
## `SpellsView.beams`). With `own` false the view's columns are these rows' own arrays (shared,
## nothing copied: taken again at each ask, since a row laid out wider is a new array); with `own`
## true they are filled into the view's own arrays (`BeamView.hold_own` first), each cleared and
## filled.
func read_view(view: BeamView, own: bool) -> void:
	var rows: BeamView = _own_rows if own else view
	rows.rows = _bm_on.size()
	rows.stride = _bm_stride
	rows.clock = kit.clock()
	rows.fade_share = fade()
	rows.room = kit.projectiles.room_size() if kit.projectiles != null else INF
	rows.on = _bm_on
	rows.count = _bm_count
	rows.points = _bm_points
	rows.reach = _bm_reach
	rows.caster = _bm_actor
	rows.tag = _bm_tag
	rows.born = _bm_born
	rows.hit_at = _bm_hit_at
	rows.life = _bm_life
	rows.span = _bm_span
	rows.spell = _bm_spell
	rows.parts = _bm_parts
	rows.part_from = _bm_part_from
	rows.part_spell = _bm_part_spell
	if own:
		view.copy(rows)


## Live beams on now (tests).
func beam_count() -> int:
	return _bm_on.count(1)


func launch(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, source: Node, lifetime: float, chain: int, prev: int) -> int:
	# A beam that hits as it starts may launch others: this launch's own place comes back after.
	var before: Vector2 = _launched_from
	_launched_from = origin
	var made: int = super(spell, tag, actor, origin, direction, source, lifetime, chain, prev)
	_launched_from = before
	return made


## A beam of its own along `heading`, cast by whoever casts this launch (`Spells._caster`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, _n: int, _count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	var side: float = Broadside.side_of(origin, _launched_from, direction) if spell.abreast > 0.0 else 0.0
	return 1 if start(spell, tag, actor, origin, heading, chain, prev, source, lifetime, kit.caster(), kit.caster_seq(), kit.is_echo(spell), side) else 0


func reach_of(spell: CompiledSpell) -> float:
	return spell.ray_length


## A held beam is switched off: it ends quietly.
func switch_off(tag: int) -> void:
	end_of(tag)
