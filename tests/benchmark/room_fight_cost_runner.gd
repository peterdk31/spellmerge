extends Node
## Every fight room of the biomes named (`-- --biomes=crypt,shore`), one after another, with PLAYERS bots
## that fight and FOES foes, all of whom live for ever: TICKS ticks run by hand
## and timed, and Feel's step after each. Prints a room's average and p95 of both. Prints
## `ROOM FIGHT OK` and quits 0, or `ROOM FIGHT FAILED` and 1. Started by `room_fight_cost.gd`.

const BotScript := preload("res://bench/bots/bot.gd")
const TickScript := preload("res://core/sim/tick.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const FOE: EnemyBase = preload("res://content/enemies/splinter/splinter.tres")

const PLAYERS: int = 4
const FOES: int = 16
const WARM_UP: int = 120
## Long enough for a wave of a room with a tide (`RoomTide.every`).
const TICKS: int = 1500
const FOREVER: float = 1.0e9
const WAIT_FRAMES: int = 600
const SEED: int = 7007
const DT: float = TickScript.DT

var _tick: TickScript = null
var _flow: FlowScript = null
var _feel: FeelScript = null
var _biomes: PackedStringArray = PackedStringArray(["crypt", "shore"])


func _ready() -> void:
	var root: Window = get_tree().root
	_tick = root.get_node("Tick") as TickScript
	_flow = root.get_node("Flow") as FlowScript
	_feel = root.get_node("Feel") as FeelScript
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("--biomes="):
			_biomes = word.trim_prefix("--biomes=").split(",")
	for seat in PLAYERS:
		if not BotScript.new().join(seat, BotScript.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
			_finish("bot %d could not take its virtual device" % seat)
			return
	_run.call_deferred()


func _run() -> void:
	var registry: Node = get_tree().root.get_node("Registry")
	for biome: String in _biomes:
		for item: Resource in registry.call(&"get_all", &"rooms"):
			var room := item as RoomBase
			if room == null or room.biome != StringName(biome) or not room.hosts(&"fight"):
				continue
			var why: String = await _play(registry, room)
			if why != "":
				_finish("%s: %s" % [room.id, why])
				return
	_finish("")


## `room` fought in and timed. Empty, or why it could not be.
func _play(registry: Node, room: RoomBase) -> String:
	_flow.run_id_to_play = PinnedRun.pin(registry, room, &"", RoomKind.FILL_NONE)
	seed(SEED)
	if not _flow.start_run(0):
		return "it did not start"
	var waited: int = 0
	while range(PLAYERS).any(func(seat: int) -> bool: return _flow.get_wizard(seat) == null):
		waited += 1
		if waited > WAIT_FRAMES:
			return "a wizard did not come"
		await get_tree().physics_frame
	for seat in PLAYERS:
		_for_ever(_flow.get_wizard(seat) as Actor)
	var spawns: PackedVector2Array = room.places().enemy_spawns
	for i in FOES:
		_for_ever(_flow._stand_enemy(_flow.world, FOE, spawns[i % spawns.size()] + Vector2(6.0 * float(i / spawns.size()), 0.0), false, &"", false, RoomGrid.NO_PLACE))
	for i in WARM_UP:
		await get_tree().physics_frame
	_tick.set_physics_process(false)
	_feel.set_process(false)
	var ticks := PackedInt64Array()
	var feels := PackedInt64Array()
	for i in TICKS:
		var start: int = Time.get_ticks_usec()
		_tick.run(DT)
		var middle: int = Time.get_ticks_usec()
		_feel.step(DT)
		ticks.append(middle - start)
		feels.append(Time.get_ticks_usec() - middle)
	print("BENCH: room fight %s %s: tick %s; feel %s" % [room.biome, room.id, _shown(ticks), _shown(feels)])
	_tick.set_physics_process(true)
	_feel.set_process(true)
	_flow.stop_run()
	await get_tree().physics_frame
	return ""


func _for_ever(body: Actor) -> void:
	body.health.max_health = FOREVER
	body.health.health = FOREVER


static func _shown(times: PackedInt64Array) -> String:
	times.sort()
	var total: int = 0
	for time in times:
		total += time
	return "avg %.3f ms p95 %.3f ms" % [float(total) / times.size() / 1000.0, times[int(times.size() * 0.95)] / 1000.0]


func _finish(why: String) -> void:
	print("ROOM FIGHT OK" if why == "" else "ROOM FIGHT FAILED: %s" % why)
	get_tree().quit(0 if why == "" else 1)
