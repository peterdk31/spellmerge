extends Node
## Times the projectile manager at its caps (1,000 web, 6,000 desktop) with four
## players, and prints `BENCH:` lines. It gates nothing on time (runners differ);
## it checks only that the work was really done: the cap is full, nothing is lost,
## the batch holds every projectile.
##
## What is timed, per cap:
##  - spawn: one spawn per slot with the cap already full, so every call also drops
##    the oldest projectile of the richest owner (the worst case),
##  - update_draw with a full cap (the per-frame copy into the batch),
##  - step with a full cap and no targets (movement alone),
##  - step with a full cap, 100 enemies packed into a few cells and four wizards as
##    targets (every shot hits both, actors G3c), with fast shots (200-400 px/s) fired through them:
##    the shots are refilled before each timed step, so every step does fresh hits
##    and sends `projectile_hit` (the first-hit path),
##  - the hit test of every live slot (`_hit_test`) on the same fresh state, inside a pass as the
##    game runs it: with the spent shots ended and the merged hits sent (since hit batch A3b; not
##    comparable with earlier runs, which sent each hit at once),
##  - the steady state: the same shots stepped again, most targets remembered.
## The hit-test scene is hostile on purpose: the whole cap starts inside the crowd,
## the shots pierce, and every hit sends the signal (a counter listens). Positions
## and angles follow a fixed pattern; nothing is random.
##
## Two ways to start it, like the stress run. `test_projectile_timing.gd` (a SceneTree
## script, for the command line) adds this node to the root. The main menu adds it when
## the game is started with the user argument `--projectile-timing` and this file is in the
## build (the `Linux Test` and `Web Test` exports keep tests/); an exported binary can't run
## a SceneTree script. In the web export the timings are the WASM numbers M1 left open.
## build/linux-test/Spellmerge.x86_64 --headless -- --projectile-timing
##
## The timings are of the native kernel when the module is loaded (native/README.md); with `compare`
## (the command line script sets it) every timing runs again with the GDScript it stands for
## (`Projectiles.native`). The `BENCH:` lines say which. The exported runs time the native kernel
## only, so the web run stays inside its timeout (tests/build.json).
##
## The node prints `test_projectile_timing: OK` and `TIMING OK` (what the web CI step waits
## for), or the `... FAILED` lines and `TIMING FAILED`, and quits with 0 or 1.

const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const NativeScript := preload("res://core/native/native.gd")

const DT: float = 1.0 / 60.0
## How far round a shot homing looks (the Homing card's reach).
const HOMING_REACH: float = 160.0
const ROOM: Vector2 = Vector2(640.0, 360.0)
const ENEMIES: int = 100
## Where the crowd stands, and where the hostile shots start.
const CROWD_CENTER: Vector2 = Vector2(320.0, 150.0)
const PLAYERS: int = 4
## Steps / draws averaged for each timing.
const REPEATS: int = 20
## PLAN budget for one frame at 60 FPS, in milliseconds.
const FRAME_MS: float = 1000.0 / 60.0

var _failures: Array[String] = []
var _bus: EventBus
var _mgr: Node2D
## The manager's actor table: four wizards seated 0-3 (actors G3b: a shot's caster is an actor id,
## and its team, ramp and budget come from the table), and their ids by seat.
var _actors: ActorSeats.ActorsScript
var _casters: PackedInt32Array = PackedInt32Array()
var _targets: Array[Node2D] = []
var _hits: int = 0
## Whether this round times the native kernel.
var _native: bool = false
## Time the GDScript too, beside the native kernel (see the class doc).
var compare: bool = false
## Of the rounds (each kernel at each cap, in order), only every `parts`-th from the `part`-th (the
## unit test runner plays them side by side).
var part: int = 0
var parts: int = 1


func _ready() -> void:
	# The root is still setting up its children: wait one frame before adding nodes to it.
	await get_tree().process_frame
	print("BENCH: native module %s" % ("loaded" if NativeScript.loaded() else "not built"))
	var rounds: Array[bool] = [NativeScript.loaded()]
	if compare and NativeScript.loaded():
		rounds.append(false)
	var index: int = 0
	for native in rounds:
		_native = native
		for cap in [ManagerScript.DEFAULT_CAP_WEB, ManagerScript.DEFAULT_CAP_DESKTOP]:
			if index % parts == part:
				_run_cap(cap)
			index += 1
	_teardown()
	if _failures.is_empty():
		print("test_projectile_timing: OK")
		print("TIMING OK")
		get_tree().quit(0)
	else:
		for failure in _failures:
			printerr("test_projectile_timing FAILED: " + failure)
		print("TIMING FAILED")
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _teardown() -> void:
	for target in _targets:
		if is_instance_valid(target):
			target.free()
	_targets.clear()
	for node: Node in [_mgr, _actors]:
		if node != null and is_instance_valid(node):
			node.free()
	_bus = null
	_mgr = null
	_bus = null
	_actors = null


func _run_cap(cap: int) -> void:
	_teardown()
	_bus = EventsScript.new()
	_mgr = ManagerScript.new()
	_mgr.native = _native
	_actors = ActorSeats.ActorsScript.new()
	_casters = ActorSeats.seat_wizards(_actors, PLAYERS)
	_mgr.set("actors", _actors)
	_mgr.events = _bus
	get_tree().root.add_child(_mgr)
	_mgr.set_cap(cap)
	_mgr.set_bounds(Rect2(Vector2.ZERO, ROOM))

	# Spawn at the cap: fill it, then one more spawn per slot.
	_fill(cap, 1.0e6, false)
	_check(_mgr.get_count() == cap, "cap %d: full after filling" % cap)
	var dropped_before: int = _mgr.dropped
	var start: int = Time.get_ticks_usec()
	for i in cap:
		_spawn(i, 1.0e6, false)
	var spawn_us: float = float(Time.get_ticks_usec() - start)
	_check(_mgr.get_count() == cap, "cap %d: still full after spawning at the cap" % cap)
	_check(_mgr.dropped - dropped_before == cap, "cap %d: each spawn at the cap dropped one" % cap)
	_log("spawn at the cap (%d calls)" % cap, spawn_us, cap, "per call")

	# update_draw with a full cap.
	var draw_us: float = 0.0
	for i in REPEATS:
		start = Time.get_ticks_usec()
		_mgr.update_draw()
		draw_us += float(Time.get_ticks_usec() - start)
	_check(_mgr.drawn == cap, "cap %d: the batch holds every projectile (%d)" % [cap, _mgr.drawn])
	_log("update_draw, full cap", draw_us / float(REPEATS), 1, "per frame")

	# Movement alone.
	var step_us: float = _time_steps()
	_log("step, full cap, no targets", step_us, 1, "per step")

	# The same with the arena's walls (border and six pillars) set: shots refilled
	# before each step cross the wall grid and some end on a wall.
	_mgr.set_walls(_arena_walls())
	var wall_us: float = 0.0
	for i in REPEATS:
		_fill(cap, 1.0e6, false)
		var wall_start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		wall_us += float(Time.get_ticks_usec() - wall_start)
	_check(_mgr.get_count() < cap, "cap %d: some shots ended on a wall" % cap)
	_check(_mgr.wall_hits > 0, "cap %d: wall_hits counts them" % cap)
	_log("step, full cap, no targets, arena walls set", wall_us / float(REPEATS), 1, "per step")
	# The costly case: every shot is fast (1,500 px/s, 25 px a step: several wall
	# cells) and flies in the open band between the top border and the pillars, so
	# nearly none ends in the first cell.
	var long_us: float = 0.0
	for i in REPEATS:
		_mgr.clear()
		for n in cap:
			var lane := Vector2(48.0 + float(n * 37 % 500), 40.0 + float(n * 53 % 80))
			_mgr.spawn(_casters[n % PLAYERS], lane, Vector2(1500.0, 0.0), 1.0e6, 4.0, 0)
		var long_start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		long_us += float(Time.get_ticks_usec() - long_start)
	_check(_mgr.get_count() > cap * 9 / 10, "cap %d: the long paths mostly survive (%d)" % [cap, _mgr.get_count()])
	_log("step, full cap, long wall paths, none dying", long_us / float(REPEATS), 1, "per step")
	_mgr.clear_walls()

	# The crowd: 100 enemies packed into a few cells, four wizards beside them, and
	# fast piercing shots fired through them. Every timing starts from a fresh fill,
	# so every call does real hits and sends `projectile_hit`.
	_mgr.clear()
	_add_crowd()
	_bus.projectile_hit.connect(_on_hit)
	var first_us: float = 0.0
	var first_hits: int = 0
	for i in REPEATS:
		_fill_hostile(cap)
		_hits = 0
		start = Time.get_ticks_usec()
		_mgr.step(DT)
		first_us += float(Time.get_ticks_usec() - start)
		first_hits += _hits
	_check(_mgr.get_count() == cap, "cap %d: piercing shots survive the steps" % cap)
	_check(first_hits > 0, "cap %d: the first step really hits (%d hits)" % [cap, first_hits])
	_log("step with fresh hits, full cap, %d packed enemies + %d wizards (%d hits a step)" % [ENEMIES, PLAYERS, first_hits / REPEATS], first_us / float(REPEATS), 1, "per step")

	# The hit test alone, fresh each time: shots moved one step, nothing remembered.
	var hit_us: float = 0.0
	for i in REPEATS:
		_fill_hostile(cap)
		_advance_paths(cap)
		start = Time.get_ticks_usec()
		# As the hit pass runs them: its hits found into the batch, then the spent shots ended and
		# the merged hits sent (hit batch A3b: a hit is only ever found in a pass).
		_mgr._hit_batch.open(_mgr._targets.size(), _mgr._high)
		_mgr._finding = true
		for slot in cap:
			_mgr._hit_test(slot)
		_mgr._end_spent()
		_mgr._finding = false
		_mgr._send_merged()
		hit_us += float(Time.get_ticks_usec() - start)
	_log("_hit_test with fresh hits (%d calls, the merged hits sent)" % cap, hit_us / float(REPEATS), cap, "per call")

	# The steady state: the same shots stepped again, most targets remembered.
	_fill_hostile(cap)
	_mgr.step(DT)
	var steady_us: float = _time_steps()
	_log("step, steady state (targets remembered)", steady_us, 1, "per step")
	_run_motion_timings(cap)
	_bus.projectile_hit.disconnect(_on_hit)
	get_tree().root.remove_child(_mgr)


## Homing, orbit and rays, against the same crowd (still registered). Each fill is
## repeated before the timed step so the work is the same every time.
func _run_motion_timings(cap: int) -> void:
	# Baseline: the same shots without homing, so the homing figure shows its own cost.
	var straight_us: float = 0.0
	for i in REPEATS:
		_mgr.clear()
		for n in cap:
			var at := CROWD_CENTER + Vector2(float(n * 37 % 240) - 120.0, 90.0 + float(n * 53 % 60))
			_mgr.spawn(_casters[n % PLAYERS], at, Vector2(0.0, -60.0), 1.0e6, 4.0, ManagerScript.LAYER_ENEMY, 1000000)
		var begin: int = Time.get_ticks_usec()
		_mgr.step(DT)
		straight_us += float(Time.get_ticks_usec() - begin)
	_log("step, full cap of straight shots near %d packed enemies (baseline for homing)" % ENEMIES, straight_us / float(REPEATS), 1, "per step")

	# Homing: the whole cap homes on the crowd; every shot searches once in four steps.
	var homing_us: float = 0.0
	var turned: int = 0
	for i in REPEATS:
		_mgr.clear()
		for n in cap:
			var at := CROWD_CENTER + Vector2(float(n * 37 % 240) - 120.0, 90.0 + float(n * 53 % 60))
			var slot: int = _mgr.spawn(_casters[n % PLAYERS], at, Vector2(0.0, -60.0), 1.0e6, 4.0, ManagerScript.LAYER_ENEMY, 1000000)
			_mgr.set_homing(slot, 3.0, HOMING_REACH)
		var start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		homing_us += float(Time.get_ticks_usec() - start)
	for slot in cap:
		if _mgr._home_at[slot].is_finite():
			turned += 1
	_check(_mgr.get_count() == cap, "cap %d: homing shots survive" % cap)
	_check(turned > 0, "cap %d: some homing shots found a target in a step (%d)" % [cap, turned])
	_log("step, full cap of homing shots near %d packed enemies (%d searched)" % [ENEMIES, turned], homing_us / float(REPEATS), 1, "per step")

	# Orbit: the whole cap circles four anchors inside the crowd: bolts of 80 px/s set circling
	# (`set_orbit`, orbit as a modifier 5A), each turned by its speed over its radius.
	var orbit_us: float = 0.0
	for i in REPEATS:
		_mgr.clear()
		for player in PLAYERS:
			_mgr.set_anchor(_casters[player], CROWD_CENTER + Vector2(float(player) * 8.0 - 12.0, 0.0))
		for n in cap:
			var caster: int = _casters[n % PLAYERS]
			var slot: int = _mgr.spawn(caster, _mgr.get_anchor(caster), Vector2(0.0, 80.0), 1.0e6, 4.0, ManagerScript.LAYER_ENEMY, 1000000)
			_mgr.set_orbit(slot, 20.0 + float(n % 40), float(n) * 0.37, 0.0)
		var start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		orbit_us += float(Time.get_ticks_usec() - start)
	_check(_mgr.get_count() == cap, "cap %d: orbit shots survive" % cap)
	_log("step, full cap of orbit shots through the crowd", orbit_us / float(REPEATS), 1, "per step")
	for player in PLAYERS:
		_mgr.clear_anchor(_casters[player])
	_mgr.clear()

	# Rays: 100 beams through the crowd, thin, wide and piercing (each hits the signal).
	var rays: int = 100
	var ray_us: float = 0.0
	var ray_hits: int = 0
	for i in REPEATS:
		_hits = 0
		var start: int = Time.get_ticks_usec()
		for n in rays:
			var at := CROWD_CENTER + Vector2(float(n % 10) * 12.0 - 60.0, 70.0)
			_mgr.ray(_casters[n % PLAYERS], at, Vector2.UP, 300.0, 1000, ManagerScript.LAYER_ENEMY, 0, float(n % 3) * 4.0)
		ray_us += float(Time.get_ticks_usec() - start)
		ray_hits += _hits
	_check(ray_hits > 0, "cap %d: the beams really hit (%d)" % [cap, ray_hits])
	_check(_mgr.get_count() == 0, "cap %d: beams take no slot" % cap)
	_log("ray through the crowd (%d beams, %d hits each round)" % [rays, ray_hits / REPEATS], ray_us / float(REPEATS), rays, "per beam")


## The solid parts of the arena: a 32 px border and six 32 px pillars.
func _arena_walls() -> Array[Rect2]:
	var rects: Array[Rect2] = [
		Rect2(0, 0, 640, 32), Rect2(0, 328, 640, 32), Rect2(0, 0, 32, 360), Rect2(608, 0, 32, 360),
	]
	for corner: Vector2 in [Vector2(160, 128), Vector2(448, 128), Vector2(160, 224), Vector2(448, 224), Vector2(288, 160), Vector2(320, 192)]:
		rects.append(Rect2(corner, Vector2(32, 32)))
	return rects


## Mean microseconds of one `step` over REPEATS steps.
func _time_steps() -> float:
	var total: float = 0.0
	for i in REPEATS:
		var start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		total += float(Time.get_ticks_usec() - start)
	return total / float(REPEATS)


## Fill the manager to `count` shots, owners rotating over the four players.
func _fill(count: int, lifetime: float, pierce: bool) -> void:
	_mgr.clear()
	for i in count:
		_spawn(i, lifetime, pierce)


func _spawn(i: int, lifetime: float, pierce: bool) -> void:
	var at := Vector2(float(i * 37 % int(ROOM.x)), float(i * 53 % int(ROOM.y)))
	var velocity := Vector2(float(i % 7) - 3.0, float(i % 5) - 2.0) * 2.0
	_mgr.spawn(_casters[i % PLAYERS], at, velocity, lifetime, 4.0, ManagerScript.LAYER_ENEMY, 1000000 if pierce else 0)


## Fill the manager to `count` fast piercing shots (200-400 px/s) that start inside
## the crowd and fly in all directions, hitting wizards and enemies alike.
func _fill_hostile(count: int) -> void:
	_mgr.clear()
	for i in count:
		var at := CROWD_CENTER + Vector2(float(i * 37 % 80) - 40.0, float(i * 53 % 80) - 40.0)
		var speed: float = 200.0 + float(i % 5) * 50.0
		_mgr.spawn(_casters[i % PLAYERS], at, Vector2.from_angle(float(i) * 0.7) * speed, 1.0e6, 4.0, ManagerScript.LAYER_ENEMY, 1000000)


## Move every shot one step without testing it, so `_hit_test` can be timed alone.
func _advance_paths(count: int) -> void:
	for slot in count:
		_mgr._prev[slot] = _mgr._pos[slot]
		_mgr._pos[slot] += _mgr._vel[slot] * DT


func _on_hit(_player: int, _node: Node, _at: Vector2, _tag: int, _shot: int = -1) -> void:
	_hits += 1


## 100 enemies packed 9 px apart (radius 10, so they overlap) in about four 64 px
## cells, and four wizards (owned by the four seated actors) at their lower edge.
func _add_crowd() -> void:
	for i in ENEMIES:
		var enemy := Node2D.new()
		get_tree().root.add_child(enemy)
		Actor.set_place_of(enemy, CROWD_CENTER + Vector2(float(i % 10) - 4.5, floorf(float(i) / 10.0) - 4.5) * 9.0)
		_targets.append(enemy)
		_mgr.add_target(enemy, 10.0, ManagerScript.LAYER_ENEMY)
	for player in PLAYERS:
		var wizard := Node2D.new()
		get_tree().root.add_child(wizard)
		Actor.set_place_of(wizard, CROWD_CENTER + Vector2(float(player) * 16.0 - 24.0, 52.0))
		_targets.append(wizard)
		_mgr.add_target(wizard, 8.0, ManagerScript.LAYER_PLAYER, _casters[player])


## `total_us` is for `calls` calls.
func _log(what: String, total_us: float, calls: int, unit: String) -> void:
	var each_us: float = total_us / float(calls)
	var share: String = ""
	if calls == 1:
		share = ", %.1f%% of a 60 FPS frame" % (total_us / 1000.0 / FRAME_MS * 100.0)
	print("BENCH: %s cap %d: %s: %.0f us total, %.3f us %s%s" % ["native" if _native else "gdscript", _mgr.get_cap(), what, total_us, each_us, unit, share])
