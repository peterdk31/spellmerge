extends Node
## The input latency's runner (input_latency.gd, which says what it measures): added to the root once
## the tree stands, it presses and times, then quits with 0 or 1.

const BotScript := preload("res://bench/bots/bot.gd")
const TickScript := preload("res://core/sim/tick.gd")


## Seat 0's frames: "right" held while `pressing`, else nothing.
class PressSource:
	extends FrameSource

	var pressing: bool = false
	var right: bool = true

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		if pressing:
			frame.move = Vector2i(InputFrame.MOVE_MAX if right else -InputFrame.MOVE_MAX, 0)


var _presses: int = 60
var _source := PressSource.new()
var _wizard: Actor = null
## The press under way: its real time (usec), the places at it, and the times found (-1: not yet).
var _pressed_at: int = -1
var _drawn_from: Vector2 = Vector2.ZERO
var _sim_from: Vector2 = Vector2.ZERO
var _drawn_ms: float = -1.0
var _sim_ms: float = -1.0


func _ready() -> void:
	# Last of every frame: the drawn places of this frame are written by then (the Tick's `_process`).
	process_priority = 1000000
	var fps: int = 60
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--presses="):
			_presses = maxi(arg.substr(10).to_int(), 1)
		elif arg.begins_with("--fps="):
			fps = maxi(arg.substr(6).to_int(), 1)
	Engine.max_fps = fps
	var root: Window = get_tree().root
	var flow: Node = root.get_node_or_null("Flow")
	var input: Node = root.get_node_or_null("PlayerInput")
	var frames: Node = root.get_node_or_null("Frames")
	if flow == null or input == null or frames == null:
		printerr("BENCH FAILED: the Flow, PlayerInput and Frames autoloads must exist")
		get_tree().quit(1)
		return
	var bot := BotScript.new()
	if not bot.join(0, BotScript.Mode.IDLER, input, flow):
		printerr("BENCH FAILED: the seat could not take its virtual device")
		get_tree().quit(1)
		return
	frames.call("record", &"hub_requested", 0, 11)
	for i in 120:
		await get_tree().process_frame
	frames.call("set_source", 0, _source)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		printerr("BENCH FAILED: no wizard in the hub")
		get_tree().quit(1)
		return
	var drawn_ms: PackedFloat64Array = PackedFloat64Array()
	var sim_ms: PackedFloat64Array = PackedFloat64Array()
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for p in _presses:
		# Stand still, then press at a random moment inside a frame.
		_source.pressing = false
		for i in 30 + dice.randi_range(0, 3):
			await get_tree().process_frame
		OS.delay_usec(dice.randi_range(0, int(1000000.0 / float(fps)) - 2000))
		var places: PackedVector2Array = _wizard.actors.view.places
		_drawn_from = _wizard.actors.view.drawn.at[_wizard.id]
		_sim_from = places[_wizard.id]
		_drawn_ms = -1.0
		_sim_ms = -1.0
		_pressed_at = Time.get_ticks_usec()
		_source.pressing = true
		var waited: int = 0
		while (_drawn_ms < 0.0 or _sim_ms < 0.0) and waited < 60:
			await get_tree().process_frame
			waited += 1
		_pressed_at = -1
		if _drawn_ms >= 0.0 and _sim_ms >= 0.0:
			drawn_ms.append(_drawn_ms)
			sim_ms.append(_sim_ms)
		_source.right = not _source.right
	_source.pressing = false
	print("BENCH: input latency %d ticks/s (engine %d physics steps/s), frame cap %d fps, %d presses: to the drawn place %s | to the sim place %s" % [TickScript.rate, Engine.physics_ticks_per_second, fps, drawn_ms.size(), _stats(drawn_ms), _stats(sim_ms)])
	bot.leave()
	get_tree().quit(0 if drawn_ms.size() > _presses / 2 else 1)


func _process(_delta: float) -> void:
	if _pressed_at < 0 or _wizard == null:
		return
	var now: float = float(Time.get_ticks_usec() - _pressed_at) / 1000.0
	if _sim_ms < 0.0 and _wizard.actors.view.places[_wizard.id].distance_to(_sim_from) > 0.01:
		_sim_ms = now
	if _drawn_ms < 0.0 and _wizard.actors.view.drawn.at[_wizard.id].distance_to(_drawn_from) > 0.01:
		_drawn_ms = now


func _stats(values: PackedFloat64Array) -> String:
	if values.is_empty():
		return "none"
	var sorted: Array = Array(values)
	sorted.sort()
	var sum: float = 0.0
	for v: float in sorted:
		sum += v
	return "mean %.1f ms, p50 %.1f, p95 %.1f, max %.1f" % [sum / sorted.size(), sorted[sorted.size() / 2], sorted[mini(int(sorted.size() * 0.95), sorted.size() - 1)], sorted[-1]]
