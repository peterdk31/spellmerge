extends Node
## EACH foes of a set (the beach's, the crypt's, then the castle's) that never die, against
## a wizard that never falls, in a crypt room with no foes of its own: the same places, TICKS ticks, each
## run by hand and timed, as is Feel's step after it. The sets are played twice, in turn, so a machine
## that slows down shows. Prints `BENCH: foes` lines (the tick, the drawing, shots in the air), then `FOE
## COST OK` and quits 0, or `FOE COST FAILED` and 1. Started by `foe_cost.gd`.

const BotScript := preload("res://bench/bots/bot.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const ROOM: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
const BEACH: Array[EnemyBase] = [
	preload("res://content/enemies/paddle/paddle.tres"),
	preload("res://content/enemies/blowpipe/blowpipe.tres"),
	preload("res://content/enemies/rain_stick/rain_stick.tres"),
	preload("res://content/enemies/palm_crook/palm_crook.tres"),
	preload("res://content/enemies/torch/torch.tres"),
]
const CASTLE: Array[EnemyBase] = [
	preload("res://content/enemies/candelabra/candelabra.tres"),
	preload("res://content/enemies/feather_duster/feather_duster.tres"),
	preload("res://content/enemies/door_knocker/door_knocker.tres"),
	preload("res://content/enemies/latchkey/latchkey.tres"),
	preload("res://content/enemies/snow_globe/snow_globe.tres"),
]
const CRYPT: Array[EnemyBase] = [
	preload("res://content/enemies/spitter/spitter.tres"),
	preload("res://content/enemies/storm_fork/storm_fork.tres"),
	preload("res://content/enemies/rime_crook/rime_crook.tres"),
]
const EACH: int = 24
const WARM_UP: int = 120
const TICKS: int = 900
const FOREVER: float = 1.0e9
const WAIT_FRAMES: int = 600
const DT: float = TickScript.DT

var _tick: TickScript = null
var _flow: FlowScript = null
var _feel: FeelScript = null
var _bot: BotScript = null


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
	_flow.run_id_to_play = PinnedRun.pin(get_tree().root.get_node("Registry"), ROOM, &"", RoomKind.FILL_NONE)
	for turn in 6:
		seed(9009)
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
		_stand([BEACH, CRYPT, CASTLE][turn % 3] as Array[EnemyBase])
		_tick.set_physics_process(false)
		_feel.set_process(false)
		_measure(["the beach's", "the crypt's", "the castle's"][turn % 3] as String)
		_tick.set_physics_process(true)
		_feel.set_process(true)
		_flow.stop_run()
		await get_tree().physics_frame
	_finish("")


func _stand(kinds: Array[EnemyBase]) -> void:
	var wizard := _flow.get_wizard(0) as Actor
	wizard.health.max_health = FOREVER
	wizard.health.health = FOREVER
	var middle: Vector2 = wizard.place()
	for i in EACH:
		var foe: Actor = _flow._stand_enemy(_flow.world, kinds[i % kinds.size()], wizard.projectiles.grid().nearest_ground(middle + Vector2.from_angle(TAU * i / EACH) * (90.0 + 50.0 * (i % 3)), 12.0))
		foe.health.max_health = FOREVER
		foe.health.health = FOREVER


func _measure(named: String) -> void:
	for i in WARM_UP:
		_tick.run(DT)
		_feel.step(DT)
	var ticks := PackedInt64Array()
	var feels := PackedInt64Array()
	var shots: int = 0
	var projectiles: Node = get_tree().root.get_node("Projectiles")
	for i in TICKS:
		var start: int = Time.get_ticks_usec()
		_tick.run(DT)
		var middle: int = Time.get_ticks_usec()
		_feel.step(DT)
		ticks.append(middle - start)
		feels.append(Time.get_ticks_usec() - middle)
		shots += int(projectiles.call(&"get_count"))
	print("BENCH: foes, %d of %s: tick %s; feel %s; %.1f shots in the air" % [EACH, named, _shown(ticks), _shown(feels), float(shots) / TICKS])


static func _shown(times: PackedInt64Array) -> String:
	times.sort()
	var total: int = 0
	for time in times:
		total += time
	return "avg %.3f ms p95 %.3f ms max %.3f ms" % [float(total) / times.size() / 1000.0, times[int(times.size() * 0.95)] / 1000.0, times[-1] / 1000.0]


func _finish(problem: String) -> void:
	_bot.leave()
	if problem == "":
		print("FOE COST OK")
		get_tree().quit(0)
	else:
		printerr("FOE COST FAILED: " + problem)
		get_tree().quit(1)
