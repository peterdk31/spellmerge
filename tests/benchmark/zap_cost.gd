extends SceneTree
## What the zap card costs the tick (the owner, 2026-11-28: "the zap modifier card really seem to
## decrease performance if a lot of eg. Bolts is fired with it"): 1 to 4 seats cast a bolt staff
## with zap at their fastest rate into a crowd that walks to and fro, against the same staff without
## zap, the projectile manager and the spell runtime stepped by hand at each shot cap (web 1,000,
## desktop 6,000). For each it prints `BENCH: zap ...`: the step's milliseconds (the manager's and
## the runtime's together; average and p95), the zaps and sparks a step, the shots in flight and
## the objects made while measured (zap should make none), then the difference zap makes. Native unless `-- --no-native`. Not a unit test: it takes a minute.
## Its frame side (Feel's lightning, cues and sounds) is zap_frames.gd.
##
## godot --headless --path . --script res://tests/benchmark/zap_cost.gd
##
## `-- --hash` times nothing: it plays each scene a short while and prints the runtime's and the
## manager's state hash every HASH_EVERY steps (`SimHash.of`), as `BENCH: zap hash ...` lines, so two
## checkouts (or native on and off) are compared line by line: a change that keeps the game the same
## leaves them the same.

const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const StaffKit := preload("res://tests/support/staff_kit.gd")

const DT: float = 1.0 / 60.0
const ROOM: Vector2 = Vector2(640.0, 360.0)
const CROWD: int = 100
const CROWD_CENTER: Vector2 = Vector2(430.0, 180.0)
const WARM_UP: int = 120
const MEASURE: int = 600
const HASH_STEPS: int = 240
const HASH_EVERY: int = 20
const SHOT_CAPS: Array[int] = [ManagerScript.DEFAULT_CAP_WEB, ManagerScript.DEFAULT_CAP_DESKTOP]
## The staffs: a bolt and a fan of four bolts, each with zap and without. The dev staff has no
## cooldown: a seat casts every step, its fastest.
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const BUILDS: Dictionary = {
	"bolt": [&"bolt"],
	"zap bolt": [&"zap", &"bolt"],
	"+3 bolt": [&"plus_three", &"bolt"],
	"+3 zap bolt": [&"plus_three", &"zap", &"bolt"],
}

var _bus: EventsScript
var _mgr: ManagerScript
var _spells: SpellsScript
var _actors: ActorSeats.ActorsScript
var _seats: PackedInt32Array = PackedInt32Array()
var _targets: Array[Node2D] = []
var _zaps_seen: int = 0
var _native: bool = true
var _hash: bool = false


func _initialize() -> void:
	await process_frame
	var registry: Node = root.get_node_or_null(^"Registry")
	if registry == null:
		printerr("ZAP COST FAILED: the Registry autoload is missing")
		quit(1)
		return
	_native = not OS.get_cmdline_user_args().has("--no-native")
	_hash = OS.get_cmdline_user_args().has("--hash")
	var failed: bool = false
	for cap in SHOT_CAPS:
		for players in [1, 2, 3, 4]:
			var plain: PackedFloat64Array = _run(registry, cap, players, "bolt")
			var zapped: PackedFloat64Array = _run(registry, cap, players, "zap bolt")
			var fan: PackedFloat64Array = _run(registry, cap, players, "+3 bolt")
			var fan_zapped: PackedFloat64Array = _run(registry, cap, players, "+3 zap bolt")
			if not _hash:
				print("BENCH: zap, cap %d, %d players: zap adds %.3f ms a step to a bolt, %.3f ms to a fan of four" % [cap, players, zapped[0] - plain[0], fan_zapped[0] - fan[0]])
			failed = failed or zapped[1] <= 0.0 or fan_zapped[1] <= 0.0
	_teardown()
	if failed:
		printerr("ZAP COST FAILED: a zap staff zapped nothing")
		quit(1)
	else:
		print("ZAP COST OK")
		quit(0)


func _teardown() -> void:
	for target in _targets:
		if is_instance_valid(target):
			target.free()
	_targets.clear()
	for node: Node in [_spells, _mgr, _actors]:
		if node != null and is_instance_valid(node):
			node.free()
	_bus = null
	_spells = null
	_mgr = null
	_bus = null
	_actors = null


func _open(registry: Node, shot_cap: int, players: int) -> void:
	_teardown()
	_bus = EventsScript.new()
	_mgr = ManagerScript.new()
	_actors = ActorSeats.ActorsScript.new()
	_seats = ActorSeats.seat_wizards(_actors, players)
	_mgr.actors = _actors
	_mgr.events = _bus
	_mgr.set(&"native", _native)
	_mgr.set_cap(shot_cap)
	_mgr.set_bounds(Rect2(Vector2.ZERO, ROOM))
	_spells = SpellsScript.new()
	_spells.registry = registry
	_spells.bind(_mgr, _bus)
	_zaps_seen = 0
	_bus.carrier_shown.connect(_on_shown)
	for i in CROWD:
		var node := Node2D.new()
		root.add_child(node)
		Actor.set_place_of(node, _crowd_at(i, 0))
		_mgr.add_target(node, 6.0, ManagerScript.LAYER_ENEMY)
		_targets.append(node)


func _on_shown(_caster: int, card: StringName, _origin: Vector2, _direction: Vector2, _length: float, _tint: Color, _look: int) -> void:
	if card == SpellsScript.ZAP_CARD:
		_zaps_seen += 1


## Body `i` of the crowd at step `n`: a grid that sways up and down, so bodies come into a shot's
## reach again and again, as a crowd does.
func _crowd_at(i: int, n: int) -> Vector2:
	var sway: float = sin(float(n) * 0.02 + float(i % 10) * 0.6) * 30.0
	return CROWD_CENTER + Vector2(float(i % 10) - 4.5, float(i / 10) - 4.5) * 16.0 + Vector2(0.0, sway)


## Runs `build` for `players` seats at `shot_cap`: prints its line and answers [step ms, zaps a step].
func _run(registry: Node, shot_cap: int, players: int, build: String) -> PackedFloat64Array:
	_open(registry, shot_cap, players)
	var cards: Array[StringName] = []
	cards.assign(BUILDS[build])
	for seat in players:
		_spells.install_staff(_seats[seat], 0, _spells.compile_staff(cards, STAFF))
	var times := PackedInt64Array()
	var shots_sum: int = 0
	var zaps_at: int = 0
	var objects_at: int = 0
	if _hash:
		for n in HASH_STEPS:
			for i in _targets.size():
				Actor.set_place_of(_targets[i], _crowd_at(i, n))
			_cast_all(players)
			_mgr.step(DT)
			_spells.step(DT)
			if n % HASH_EVERY == HASH_EVERY - 1:
				print("BENCH: zap hash, cap %d, %d players, %s, step %d: %d %d" % [shot_cap, players, build, n, SimHash.of(_spells), SimHash.of(_mgr)])
		return PackedFloat64Array([0.0, float(_zaps_seen)])
	for n in WARM_UP + MEASURE:
		for i in _targets.size():
			Actor.set_place_of(_targets[i], _crowd_at(i, n))
		_cast_all(players)
		if n == WARM_UP:
			zaps_at = _zaps_seen
			objects_at = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		_spells.step(DT)
		var took: int = Time.get_ticks_usec() - start
		if n >= WARM_UP:
			times.append(took)
			shots_sum += _mgr.get_count()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects_at
	times.sort()
	var total: int = 0
	for t in times:
		total += t
	var steps: float = float(MEASURE)
	var avg: float = float(total) / steps / 1000.0
	var zaps: float = float(_zaps_seen - zaps_at) / steps
	if shot_cap == SHOT_CAPS[0] and players == 1 and build == "bolt":
		print("BENCH: zap: native module %s" % ("on" if _mgr.call(&"is_native") else "off"))
	print("BENCH: zap, cap %d, %d players, %s: step avg %.3f ms p95 %.3f ms; zaps and sparks %.2f a step; shots %.0f; objects made %d" % [
		shot_cap, players, build, avg, float(times[int(steps * 0.95)]) / 1000.0,
		zaps, float(shots_sum) / steps, objects])
	return PackedFloat64Array([avg, zaps])


## Every seat casts whenever it may, from the room's left, aimed through the crowd.
func _cast_all(players: int) -> void:
	for seat in players:
		var actor: int = _seats[seat]
		var origin: Vector2 = Vector2(120.0, 90.0 + 60.0 * seat)
		var way: Vector2 = origin.direction_to(CROWD_CENTER + Vector2(0.0, 30.0 * (seat - 1.5)))
		_mgr.set_anchor(actor, origin)
		_spells.set_aim(actor, origin, way)
		_spells.cast_staff(actor, 0, origin, way, 1.0e9)
