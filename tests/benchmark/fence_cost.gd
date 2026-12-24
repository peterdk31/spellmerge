extends SceneTree
## What the Electric Fence card costs the tick (docs/milestones/new-cards.md, "Electric Fence"): casters
## at their fastest rate into a crowd that walks to and fro, against the same staff without the card,
## the projectile manager and the spell runtime stepped by hand at the web's shot cap (1,000). One and
## four wizards, then eight enemies, whose arcs must leave a way out (`FenceGaps`). For each it prints
## `BENCH: fence ...`: the step's milliseconds (both together; average, p95 and most), the arcs and shots
## alive, Feel's step of the arcs' look (`FenceLooks`) and the objects made while measured (the card should make none), then what the card adds.
## Native unless `-- --no-native`. Not a unit test: it takes about half a minute.
##
## godot --headless --path . --script res://tests/benchmark/fence_cost.gd

const SpellsScript := preload("res://core/spells/spells.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const LooksScript := preload("res://gameplay/feel/fence_looks.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")

const DT: float = 1.0 / 60.0
const ROOM: Vector2 = Vector2(640.0, 360.0)
const CROWD: int = 100
const CENTER: Vector2 = Vector2(320.0, 180.0)
const WARM_UP: int = 90
const MEASURE: int = 300
## The staffs, each run with the card before it and without. The dev staff has no cooldown.
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")
const BUILDS: Dictionary = {
	"bolt": [&"bolt"],
	"net": [&"linger", &"plus_two", &"plus_two", &"bolt"],
	"rune ring": [&"nova", &"rune"],
	FULL: [&"nova", &"linger", &"pierce", &"pierce", &"pierce", &"bolt"],
}
## The build whose staff is ready again every FULL_EVERY steps, whatever its wind-down: hundreds of
## shots in the air, more than a caster may have posts.
const FULL: String = "full"
const FULL_EVERY: int = 12
## Who casts: how many, and whether they are enemies.
const CASTERS: Array = [[1, false], [4, false], [8, true]]

var _bus: EventsScript
var _mgr: ManagerScript
var _spells: SpellsScript
var _actors: ActorSeats.ActorsScript
var _ids: PackedInt32Array = PackedInt32Array()
var _targets: Array[Node2D] = []


func _initialize() -> void:
	await process_frame
	var registry: Node = root.get_node_or_null(^"Registry")
	if registry == null:
		printerr("FENCE COST FAILED: the Registry autoload is missing")
		quit(1)
		return
	var failed: bool = false
	for who: Array in CASTERS:
		for build: String in BUILDS:
			var cards: Array[StringName] = []
			cards.assign(BUILDS[build])
			var plain: PackedFloat64Array = _run(registry, who, build, cards)
			cards.push_front(&"fence")
			var fenced: PackedFloat64Array = _run(registry, who, "fence " + build, cards)
			print("BENCH: fence, %s, %s: the card adds %.3f ms a step" % [_name_of(who), build, fenced[0] - plain[0]])
			failed = failed or fenced[1] <= 0.0
	_teardown()
	if failed:
		printerr("FENCE COST FAILED: a fence had no arc")
	else:
		print("FENCE COST OK")
	quit(1 if failed else 0)


func _name_of(who: Array) -> String:
	return "%d %s" % [who[0], "enemies" if who[1] else "wizards"]


func _teardown() -> void:
	for target in _targets:
		if is_instance_valid(target):
			target.free()
	_targets.clear()
	for node: Node in [_spells, _mgr, _actors]:
		if node != null and is_instance_valid(node):
			node.free()
	_spells = null
	_mgr = null
	_actors = null
	_bus = null


func _open(registry: Node, who: Array) -> void:
	_teardown()
	_bus = EventsScript.new()
	_mgr = ManagerScript.new()
	_actors = ActorSeats.ActorsScript.new()
	_ids = ActorSeats.seat_wizards(_actors, 1 if who[1] else int(who[0]))
	if who[1]:
		_ids.clear()
		for n in int(who[0]):
			_ids.append(ActorSeats.enemy(_actors))
	_mgr.actors = _actors
	_mgr.events = _bus
	_mgr.set(&"native", not OS.get_cmdline_user_args().has("--no-native"))
	_mgr.set_cap(ManagerScript.DEFAULT_CAP_WEB)
	_mgr.set_bounds(Rect2(Vector2.ZERO, ROOM))
	_spells = SpellsScript.new()
	_spells.registry = registry
	_spells.bind(_mgr, _bus)
	for id in _ids:
		_spells.open_caster(id)
	for i in CROWD:
		var node := Node2D.new()
		root.add_child(node)
		Actor.set_place_of(node, _crowd_at(i, 0))
		_mgr.add_target(node, 6.0, ManagerScript.LAYER_ENEMY)
		_targets.append(node)


## Body `i` of the crowd at step `n`: spread over the room, swaying up and down.
func _crowd_at(i: int, n: int) -> Vector2:
	var sway: float = sin(float(n) * 0.02 + float(i % 10) * 0.6) * 30.0
	@warning_ignore("integer_division")
	return CENTER + Vector2((float(i % 10) - 4.5) * 50.0, (float(i / 10) - 4.5) * 26.0 + sway)


## Runs `cards` for `who`: prints its line and answers [step ms, arcs alive].
func _run(registry: Node, who: Array, build: String, cards: Array[StringName]) -> PackedFloat64Array:
	_open(registry, who)
	for id in _ids:
		_spells.install_staff(id, 0, _spells.compile_staff(cards, STAFF))
	var times := PackedInt64Array()
	var shots: int = 0
	var arcs: int = 0
	var objects: int = 0
	var drawn: int = 0
	var looks := LooksScript.new()
	root.add_child(looks)
	var view := FenceView.new()
	var ramp_of: Callable = func(_actor: int) -> int: return 0
	for n in WARM_UP + MEASURE:
		if build.ends_with(FULL) and n % FULL_EVERY == 0:
			var ready: PackedFloat32Array = _spells._cooldown
			ready.fill(0.0)
			_spells._cooldown = ready
		for i in _targets.size():
			Actor.set_place_of(_targets[i], _crowd_at(i, n))
		for c in _ids.size():
			# Each walks a circle of its own, aiming ahead, so what it lays is spread about.
			var turn: float = float(n) * 0.02 + TAU * c / _ids.size()
			var origin: Vector2 = CENTER + Vector2.from_angle(turn) * Vector2(180.0, 100.0)
			_mgr.set_anchor(_ids[c], origin)
			_spells.set_aim(_ids[c], origin, Vector2.from_angle(turn + PI * 0.5))
			_spells.cast_staff(_ids[c], 0, origin, Vector2.from_angle(turn + PI * 0.5), 1.0e9)
		if n == WARM_UP:
			objects = int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var start: int = Time.get_ticks_usec()
		_mgr.step(DT)
		_spells.step(DT)
		var took: int = Time.get_ticks_usec() - start
		_spells._fences.read_view(view)
		start = Time.get_ticks_usec()
		looks.step(view, ramp_of, n * DT, DT, 1.0)
		if n >= WARM_UP:
			drawn += Time.get_ticks_usec() - start
			times.append(took)
			shots += _mgr.get_count()
			arcs += _spells._fences.arc_count()
	objects = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objects
	looks.free()
	times.sort()
	var total: int = 0
	for t in times:
		total += t
	var avg: float = float(total) / MEASURE / 1000.0
	print("BENCH: fence, %s, %s: step avg %.3f ms p95 %.3f ms most %.3f ms; arcs %.0f, their look %.3f ms; shots %.0f; objects made %d" % [
		_name_of(who), build, avg, float(times[int(MEASURE * 0.95)]) / 1000.0, float(times[-1]) / 1000.0,
		float(arcs) / MEASURE, float(drawn) / MEASURE / 1000.0, float(shots) / MEASURE, objects])
	return PackedFloat64Array([avg, float(arcs) / MEASURE])
