extends Node
## The beach's trial room (content/rooms/shore/shore_trial) with FOES foes that never die on its sand
## besides the room's own few, and
## a wizard that never falls, played on the real autoloads: with its tide, WAVES waves one after another,
## then the same ticks with none (the room's data without its tide). Each tick is run by hand and timed,
## as is Feel's step after it, and counted to the part of a wave it falls in:
##
## - `rest`: no wave, dry sand; `foam`: the foam's warning; `wave`: the wave running in; `soaked`: SOAKED
##   ticks after it, the sand under water.
##
## The parts are told by the tide's own state in the first play and by the same ticks in the second. It
## prints each part's average and p95, and the Tide area's own step. Prints `TIDE COST OK` and quits 0,
## or `TIDE COST FAILED` and 1. Started by `tide_cost.gd`.

const BotScript := preload("res://bench/bots/bot.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const FOE: EnemyBase = preload("res://content/enemies/splinter/splinter.tres")
const ROOM: RoomBase = preload("res://content/rooms/shore/shore_trial/shore_trial.tres")

const FOES: int = 24
const WAVES: int = 3
const RESTING: int = 180
const SOAKED: int = 300
const PARTS: Array[String] = ["rest", "foam", "wave", "soaked"]
const FOREVER: float = 1.0e9
const WAIT_FRAMES: int = 600
const SEED: int = 7007
const DT: float = TickScript.DT

var _tick: TickScript = null
var _flow: FlowScript = null
var _feel: FeelScript = null
var _bot: BotScript = null
## The part each tick of the play with the tide fell in.
var _part_of: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	var root: Window = get_tree().root
	_tick = root.get_node("Tick") as TickScript
	_flow = root.get_node("Flow") as FlowScript
	_feel = root.get_node("Feel") as FeelScript
	_bot = BotScript.new()
	if not _bot.join(0, BotScript.Mode.IDLER, root.get_node("PlayerInput"), _flow):
		_finish("the bot could not take its virtual device")
		return
	_run.call_deferred()


func _run() -> void:
	for with_tide: bool in [true, false]:
		var room := ROOM.duplicate() as RoomBase
		room.id = &"tide_cost_on" if with_tide else &"tide_cost_off"
		if not with_tide:
			room.tide = null
		_flow.run_id_to_play = PinnedRun.pin(get_tree().root.get_node("Registry"), room, &"", RoomKind.FILL_NONE)
		seed(SEED)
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
		for i in 60:
			await get_tree().physics_frame
		_tick.set_physics_process(false)
		_feel.set_process(false)
		_measure("with" if with_tide else "none", with_tide)
		_tick.set_physics_process(true)
		_feel.set_process(true)
		_flow.stop_run()
		await get_tree().physics_frame
	_finish("")


func _stand_foes() -> void:
	var wizard := _flow.get_wizard(0) as Actor
	wizard.health.max_health = FOREVER
	wizard.health.health = FOREVER
	wizard.set_place(Vector2(320.0, 300.0))
	for i in FOES:
		var foe: Actor = _flow._stand_enemy(_flow.world, FOE, Vector2(260.0 + 40.0 * (i % 6), 200.0 + 60.0 * (i / 6)), false, &"", false, RoomGrid.NO_PLACE)
		foe.health.max_health = FOREVER
		foe.health.health = FOREVER


func _measure(named: String, with_tide: bool) -> void:
	var ticks: Array[PackedInt64Array] = [PackedInt64Array(), PackedInt64Array(), PackedInt64Array(), PackedInt64Array()]
	var feels: Array[PackedInt64Array] = [PackedInt64Array(), PackedInt64Array(), PackedInt64Array(), PackedInt64Array()]
	if with_tide:
		_part_of.resize(0)
		var tide: Node = get_tree().root.get_node("Tide")
		var run: TideRun = tide.call(&"run_of", 0) as TideRun
		for wave in WAVES:
			# Dry sand first: the last wave's water is gone, whatever the room's own pace is.
			for i in 1200 if wave > 0 else 0:
				run.clock = 0.0
				_tick.run(DT)
				_part_of.append(-1)
			for i in RESTING:
				run.clock = 0.0
				_step(0, ticks, feels, true)
			run.clock = run.wait
			while true:
				var part: int = 2 if run.is_breaking(ROOM.tide) else 1
				_step(part, ticks, feels, true)
				if run.phase == TideRun.Phase.REST:
					break
			for i in SOAKED:
				run.clock = 0.0
				_step(3, ticks, feels, true)
		_time_own(tide, run)
	else:
		for part in _part_of:
			if part < 0:
				_tick.run(DT)
			else:
				_step(part, ticks, feels, false)
	for part in PARTS.size():
		print("BENCH: tide %s, %s: tick %s; feel %s (%d ticks)" % [named, PARTS[part], _shown(ticks[part]), _shown(feels[part]), ticks[part].size()])


func _step(part: int, ticks: Array[PackedInt64Array], feels: Array[PackedInt64Array], kept: bool) -> void:
	if kept:
		_part_of.append(part)
	var start: int = Time.get_ticks_usec()
	_tick.run(DT)
	var middle: int = Time.get_ticks_usec()
	_feel.step(DT)
	ticks[part].append(middle - start)
	feels[part].append(Time.get_ticks_usec() - middle)


## The area's own step, at rest and with a wave in.
func _time_own(tide: Node, run: TideRun) -> void:
	run.clock = 0.0
	var start: int = Time.get_ticks_usec()
	for i in 1000:
		run.clock = 0.0
		tide.call(&"step", DT)
	print("BENCH: tide own step at rest: %.2f us" % (float(Time.get_ticks_usec() - start) / 1000.0))
	run.clock = run.wait
	tide.call(&"step", DT)
	run.clock = ROOM.tide.warn
	var spent: int = 0
	var most: int = 0
	var count: int = 0
	while run.phase == TideRun.Phase.COMING:
		start = Time.get_ticks_usec()
		tide.call(&"step", DT)
		var took: int = Time.get_ticks_usec() - start
		spent += took
		most = maxi(most, took)
		count += 1
	print("BENCH: tide own step with a wave in (the wet floor and the pushes it tells among it): avg %.1f us, most %d us over %d ticks" % [float(spent) / float(count), most, count])


static func _shown(times: PackedInt64Array) -> String:
	if times.is_empty():
		return "-"
	times.sort()
	var total: int = 0
	for time in times:
		total += time
	return "avg %.3f ms p95 %.3f ms max %.3f ms" % [float(total) / times.size() / 1000.0, times[int(times.size() * 0.95)] / 1000.0, times[-1] / 1000.0]


func _finish(problem: String) -> void:
	_bot.leave()
	if problem == "":
		print("TIDE COST OK")
		get_tree().quit(0)
	else:
		printerr("TIDE COST FAILED: " + problem)
		get_tree().quit(1)
