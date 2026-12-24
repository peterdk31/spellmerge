extends Node
## The gardens' trial room (content/rooms/gardens/gardens_trial) with FOES foes that never die and a wizard
## that never falls, on the real autoloads: each load of LOADS held alive over it (fired at spots and along
## ways of one written list, so every play of a load is the same), its ticks run by hand and timed, as is Feel's step
## after each. Each load is played three ways: `none`, the spells told of no bed (a room without any); `closed`,
## every flower frozen (shots watched, nothing taken); `open`, the beds as they stand. Started by
## `bed_cost.gd`; prints `BED COST OK` and quits 0, or `BED COST FAILED` and 1.

const BotScript := preload("res://bench/bots/bot.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const FOE: EnemyBase = preload("res://content/enemies/splinter/splinter.tres")
const ROOM: RoomBase = preload("res://content/rooms/gardens/gardens_trial/gardens_trial.tres")
const STAFF: StaffBase = preload("res://content/wizard/staffs/dev/dev.tres")

## [the cards, how many of it are held alive, the ways]. The fire bolts are what shots with an element cost
## with no bed: what the beds' own work is told from.
const LOADS: Array[Array] = [
	[[&"bolt"], 600, WAYS], [[&"fire", &"bolt"], 600, [&"none"]],
	[[&"bolt"], 2000, WAYS], [[&"fire", &"bolt"], 2000, [&"none"]],
	[[&"beam"], 40, WAYS], [[&"katana"], 40, WAYS],
]
const WAYS: Array[StringName] = [&"none", &"closed", &"open"]
const FOES: int = 24
const SETTLE: int = 120
const TICKS: int = 360
const FOREVER: float = 1.0e9
const WAIT_FRAMES: int = 600
const DT: float = TickScript.DT

var _tick: TickScript = null
var _flow: FlowScript = null
var _feel: FeelScript = null
var _spells: SpellsScript = null
var _bot: BotScript = null
var _dice := RandomNumberGenerator.new()
## `--only="bolt 600"`: that load alone.
var _only: String = ""


func _ready() -> void:
	var root: Window = get_tree().root
	_tick = root.get_node("Tick") as TickScript
	_flow = root.get_node("Flow") as FlowScript
	_feel = root.get_node("Feel") as FeelScript
	_spells = root.get_node("Spells") as SpellsScript
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	_bot = BotScript.new()
	if not _bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow):
		_finish("the bot could not take its virtual device")
		return
	_run.call_deferred()


func _run() -> void:
	for load: Array in LOADS:
		if _only != "" and _only != "%s %d" % ["+".join(load[0]), load[1]]:
			continue
		for way: StringName in load[2]:
			_flow.run_id_to_play = PinnedRun.pin(get_tree().root.get_node("Registry"), ROOM, &"", RoomKind.FILL_NONE)
			if not _flow.start_run(0):
				_finish("the room did not start")
				return
			var waited: int = 0
			while _flow.get_wizard(0) == null:
				waited += 1
				if waited > WAIT_FRAMES:
					_finish("no wizard came")
					return
				await get_tree().physics_frame
			_stand_foes()
			for i in 30:
				await get_tree().physics_frame
			_tick.set_physics_process(false)
			_feel.set_process(false)
			_measure(Array(load[0], TYPE_STRING_NAME, &"", null), load[1], way)
			_tick.set_physics_process(true)
			_feel.set_process(true)
			_flow.stop_run()
			await get_tree().physics_frame
	_finish("")


func _stand_foes() -> void:
	var wizard := _flow.get_wizard(0) as Actor
	wizard.health.max_health = FOREVER
	wizard.health.health = FOREVER
	for i in FOES:
		var foe: Actor = _flow._stand_enemy(_flow.world, FOE, Vector2(300.0 + 80.0 * (i % 6), 120.0 + 110.0 * (i / 6)), false, &"", false, RoomGrid.NO_PLACE)
		foe.health.max_health = FOREVER
		foe.health.health = FOREVER


func _measure(cards: Array[StringName], wanted: int, way: StringName) -> void:
	_dice.seed = 7007
	var wizard := _flow.get_wizard(0) as Actor
	var card: StringName = cards[-1]
	var build: CompiledStaff = _spells.compile_staff(cards, STAFF)
	_spells.install_staff(wizard.id, 3, build)
	var beds: FloorLends = (_spells._beds as SpellBeds)._maps[0]
	if way == &"none":
		EventBus.of(get_tree().root).floor_lends_told.emit(0, null)
	elif way == &"closed":
		for cell in beds.cells.size():
			beds.put(cell, 0)
	var generation: int = _spells._current[wizard.id * SpellLimits.STAFFS + 3]
	var group: CompiledGroup = build.casts[0].group
	var life: float = maxf(_spells.first_lifetime(group), 0.1)
	var ticks := PackedInt64Array()
	var feels := PackedInt64Array()
	var alive: int = 0
	for i in SETTLE + TICKS:
		var fires: int = 0
		while _alive(card) < wanted and fires < ceili(2.0 * float(wanted) * DT / life):
			fires += 1
			_spells._fire(group, wizard.id, 3, generation, Vector2(_dice.randf_range(80.0, 940.0), _dice.randf_range(80.0, 500.0)), Vector2.from_angle(_dice.randf() * TAU), null, SpellRuntime.CASTER_POINT)
		var start: int = Time.get_ticks_usec()
		_tick.run(DT)
		var middle: int = Time.get_ticks_usec()
		_feel.step(DT)
		if i >= SETTLE:
			ticks.append(middle - start)
			feels.append(Time.get_ticks_usec() - middle)
			alive += _alive(card)
	print("BENCH: beds %s %d (%d alive), %s: tick %s; feel %s" % ["+".join(cards), wanted, alive / TICKS, way, _shown(ticks), _shown(feels)])


func _alive(card: StringName) -> int:
	match card:
		&"beam":
			return CarrierBeam.of(_spells).beam_count()
		&"katana":
			return int(_spells.carrier(&"swing").call(&"swing_count"))
	return (get_tree().root.get_node("Projectiles") as SpellRuntime.ProjectilesScript).get_count()


static func _shown(times: PackedInt64Array) -> String:
	times.sort()
	var total: int = 0
	for time in times:
		total += time
	return "median %.3f ms avg %.3f ms p95 %.3f ms max %.3f ms" % [times[times.size() / 2] / 1000.0, float(total) / times.size() / 1000.0, times[int(times.size() * 0.95)] / 1000.0, times[-1] / 1000.0]


func _finish(problem: String) -> void:
	_bot.leave()
	if problem == "":
		print("BED COST OK")
		get_tree().quit(0)
	else:
		printerr("BED COST FAILED: " + problem)
		get_tree().quit(1)
