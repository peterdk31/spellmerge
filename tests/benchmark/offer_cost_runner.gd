extends Node
## Bots play a run for some minutes, its ticks run by hand and nothing drawn; then the game plays and draws by itself,
## and its frames are timed: TIMES stretches with nobody coming, and as many in which the state is made ready for a
## friend's machine as an online host does it (`StateOffer`, a little after each tick), in turn, so a machine that slows
## down shows. Prints the frames of both as `BENCH: offer` lines, then `BENCH DONE`. Started by `offer_cost.gd`.

const TIMES: int = 5
## Frames of a stretch with nobody coming, and the most of one with somebody.
const FRAMES: int = 90
const MOST_FRAMES: int = 900
const DT: float = 1.0 / 60.0

signal done()

var _offer: StateOffer = null
var _areas: Callable
var _budget: int = 2000


func _ready() -> void:
	await get_tree().process_frame
	await _play()
	print("BENCH DONE")
	done.emit()


func _play() -> void:
	var root: Window = get_tree().root
	var bots_play: Script = load("res://bench/bots/bot.gd")
	var frames: Node = root.get_node("Frames")
	var flow: Node = root.get_node("Flow")
	var tick: Node = root.get_node("Tick")
	_areas = Callable(tick, &"state_areas")
	tick.set_physics_process(false)
	RenderingServer.render_loop_enabled = false
	frames.set(&"auto_tick", true)
	flow.set(&"loading_enabled", false)
	flow.set(&"intro_enabled", false)
	flow.set(&"run_id_to_play", StringName(_told("run", "crypt")))
	# Kept: a bot plays while it lives.
	var bots: Array[RefCounted] = []
	for seat in int(_told("players", "4")):
		var bot: RefCounted = bots_play.new()
		bot.call(&"join", seat, bots_play.get_script_constant_map()["Mode"]["FIGHTER"], root.get_node("PlayerInput"), flow)
		bots.append(bot)
	frames.call(&"record", &"play_requested", 0, int(_told("seed", "11")))
	for at in int(float(_told("minutes", "5")) * 3600.0):
		frames.call(&"begin_step", DT)
		tick.call(&"run", DT)
		for seat in bots.size():
			var wizard: Node = flow.call(&"get_wizard", seat)
			if wizard != null:
				wizard.get(&"health").set(&"invincible", true)
		if at % 20 == 0:
			await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	frames.set(&"auto_tick", false)
	tick.set_physics_process(true)
	# As with an online session on: the game is followed tick by tick.
	tick.call(&"follow", _after_tick.bind(frames), func() -> bool: return true)
	await _frames(FRAMES * 2)
	# The first of a process looks up what it is written with.
	print("BENCH: offer, the first: %s" % _line(await _with_a_friend()))
	var alone := PackedFloat32Array()
	var joined := PackedFloat32Array()
	for turn in TIMES:
		alone.append_array(await _frames(FRAMES))
		joined.append_array(await _with_a_friend())
	print("BENCH: offer, %d areas, nobody coming: %s" % [(_areas.call() as Dictionary).size(), _line(alone)])
	print("BENCH: offer, a friend coming in %d times: %s" % [TIMES, _line(joined)])


func _after_tick(frames: Node) -> void:
	if _offer != null and _offer.step(frames, _budget):
		if _offer.problem != "":
			push_error("offer_cost: %s" % _offer.problem)
		_offer = null


func _with_a_friend() -> PackedFloat32Array:
	_offer = StateOffer.new(_areas, get_tree().root)
	return await _frames(MOST_FRAMES, func() -> bool: return _offer == null)


## The milliseconds of each of the next `most` frames, or of those until `over`.
func _frames(most: int, over: Callable = Callable()) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	await get_tree().process_frame
	var at: int = Time.get_ticks_usec()
	while out.size() < most and not (over.is_valid() and over.call()):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		out.append((now - at) / 1000.0)
		at = now
	return out


func _line(took: PackedFloat32Array) -> String:
	var sorted := took.duplicate()
	sorted.sort()
	var last: PackedFloat32Array = sorted.slice(maxi(0, sorted.size() - TIMES))
	return "%d frames, the middle %.1f ms, the %d longest %s" % [took.size(), sorted[sorted.size() / 2], last.size(), " ".join(Array(last).map(func(ms: float) -> String: return "%.0f" % ms))]


func _told(name: String, otherwise: String) -> String:
	for word in OS.get_cmdline_user_args():
		if word.begins_with("--%s=" % name):
			return word.trim_prefix("--%s=" % name)
	return otherwise
