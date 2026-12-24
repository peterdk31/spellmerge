extends Node
## The frames after each load on the real game (the owner, 2026-12-14: "the game lags after the
## loading screen"): the loads a player sees, each followed for SECONDS of real time from the frame the
## loading screen starts to go up (`is_up` false: the world shows through it from then on):
##
##  - `menu to hub`: the main menu's Play (`hub_requested`), its loading behind the screen first;
##  - `hub to run`: the stone's departure (`Departure.To.RUN`, as a lit stone's A starts it);
##  - `run to hub`: the run's end back to the hub (`_depart_for_hub`).
##
## Prints a `BENCH: load frames <label>` line each: the frames, their median, the worst, the frames
## longer than twice the median, the laid looks (Feel's `LaidLooks`) still waiting as the screen
## started up and when it was gone, how long from the ask until it started up and how much of that the
## new world's first looks held it (Feel's `view_settling_changed`); `--each` names every
## frame over twice the median with what ran in it (the laid looks done and waiting, Feel's step's
## parts over 1 ms); then `DONE`. A `BENCH: load stood <label>` line before it: the longest frame of the
## load, behind the screen, and the memory held. `--seeds=a-b` loads a run of each seed in turn (else
## one of a random seed), `--biomes=N` a world of N places, `--ahead=0` makes no world ahead
## (gameplay/run/world_ahead.gd). Started by the main menu on `--load-frames` (the Web Test export in a
## browser: tools/web_profile.py build/web-test -- --load-frames), or by tests/benchmark/load_frames.gd.

const SECONDS: float = 5.0
## Frames a load may take to put its screen up and down at most (it gives up past this).
const MOST: int = 1800

var _flow: Node = null
var _feel: Node = null
var _veil: Node = null
var _each: bool = false
## When the view last began settling and how long it took (`view_settling_changed`; -1: none).
var _settle_began: int = -1
var _settle_s: float = -1.0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var root: Window = get_tree().root
	_each = (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--each")
	_flow = root.get_node("Flow")
	_feel = root.get_node("Feel")
	_veil = root.get_node("Hud").find_child("Loading", true, false)
	# The game's loads, as a player's: a script as the main loop turns them off.
	_flow.set(&"loading_enabled", true)
	# And the world waits for its screen, as a player's does (the rule is off for automation).
	SessionRules.machine().screen_waits = 1
	root.get_node("PlayerInput").call("join", int(root.get_node("PlayerInput").get("KEYBOARD")))
	_feel.call(&"profile_parts", Time.get_ticks_usec)
	var events: EventBus = EventBus.of(root)
	if events.has_signal(&"view_settling_changed"):
		events.connect(&"view_settling_changed", _on_settling)
	await _measure("menu to hub", func() -> void: events.hub_requested.emit(0))
	var span: PackedStringArray = _arg("seeds", "").split("-", false)
	var seeds: Array = range(int(span[0]), int(span[-1]) + 1) if not span.is_empty() else [-1]
	var biomes: int = int(_arg("biomes", "0"))
	if biomes > 0:
		(root.get_node("Registry").call(&"get_resource", &"runs", &"crypt") as RunDefinition).world.biomes_held = biomes
	for seed_value: int in seeds:
		await _measure("hub to run" + (" (seed %d)" % seed_value if seed_value >= 0 else ""), func() -> void:
			_flow.call(&"_settle_tick")
			if seed_value >= 0:
				root.get_node("Frames").set(&"_seed_ahead", seed_value)
			(_flow.get(&"departure") as Departure).begin(0, Departure.To.RUN)
			if _arg("ahead", "1") == "1":
				_flow.call(&"_foresee_run")
			_flow.call(&"_tell_departure"))
		await _measure("run to hub", func() -> void:
			_flow.call(&"_settle_tick")
			_flow.call(&"_depart_for_hub", false))
	print("DONE")
	get_tree().quit()


## Starts a load with `start`, waits for its screen to come down and start up again, then times every
## frame for SECONDS.
func _measure(label: String, start: Callable) -> void:
	_settle_began = -1
	_settle_s = -1.0
	var asked: int = Time.get_ticks_usec()
	start.call()
	var looks: Object = _feel.call(&"laid_looks")
	var frames: int = 0
	# The longest frame from the ask until the screen starts up: how long the picture stood still behind it.
	var stood: int = 0
	var was: int = asked
	while not bool(_veil.call(&"is_up")) and frames < MOST:
		await get_tree().process_frame
		stood = maxi(stood, Time.get_ticks_usec() - was)
		was = Time.get_ticks_usec()
		frames += 1
	while bool(_veil.call(&"is_up")) and frames < MOST:
		await get_tree().process_frame
		stood = maxi(stood, Time.get_ticks_usec() - was)
		was = Time.get_ticks_usec()
		frames += 1
	if frames >= MOST:
		print("BENCH: load frames %s: the loading screen never came and went" % label)
		return
	print("BENCH: load stood %s: %.0f ms, the longest frame of the load; %.1f MB held" % [label, float(stood) / 1000.0, float(OS.get_static_memory_usage()) / 1048576.0])
	var covered_s: float = float(Time.get_ticks_usec() - asked) / 1000000.0
	var waiting_up: int = looks.call(&"waiting")
	var waiting_gone: int = -1
	var ms := PackedFloat32Array()
	var notes := PackedStringArray()
	var names: PackedStringArray = _feel.get(&"PROFILE_PARTS")
	var feel_was: PackedInt64Array = (_feel.get(&"step_profile") as PackedInt64Array).duplicate()
	var done_was: int = looks.get(&"done")
	var began: int = Time.get_ticks_usec()
	var last: int = began
	while float(last - began) / 1000000.0 < SECONDS:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
		if waiting_gone < 0 and not (_veil as CanvasItem).visible:
			waiting_gone = looks.call(&"waiting")
		var parts := PackedStringArray()
		var feel_now: PackedInt64Array = _feel.get(&"step_profile")
		for part in mini(feel_now.size(), feel_was.size()):
			if float(feel_now[part] - feel_was[part]) >= 1000.0:
				parts.append("%s %.1f" % [names[part], float(feel_now[part] - feel_was[part]) / 1000.0])
		feel_was = feel_now.duplicate()
		var done_now: int = looks.get(&"done")
		notes.append("looks done %d, waiting %d; %s" % [done_now - done_was, int(looks.call(&"waiting")), ", ".join(parts)])
		done_was = done_now
	var sorted: PackedFloat32Array = ms.duplicate()
	sorted.sort()
	var median: float = sorted[sorted.size() / 2]
	var over: int = 0
	for at in ms.size():
		if ms[at] > 2.0 * median:
			over += 1
			if _each:
				print("  %s frame %d: %.1f ms (%s)" % [label, at, ms[at], notes[at]])
	print("BENCH: load frames %s: %d frames, median %.2f ms, worst %.2f ms, %d over twice the median; laid looks waiting %d as the screen went up, %d once gone; the screen up %.2f s from the ask, %.2f s of it for the new world's looks" % [label, ms.size(), median, sorted[sorted.size() - 1], over, waiting_up, waiting_gone, covered_s, maxf(_settle_s, 0.0)])


func _on_settling(settling: bool) -> void:
	if settling:
		_settle_began = Time.get_ticks_usec()
	elif _settle_began >= 0:
		_settle_s = float(Time.get_ticks_usec() - _settle_began) / 1000000.0


func _arg(named: String, fallback: String) -> String:
	for arg: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--%s=" % named):
			return arg.get_slice("=", 1)
	return fallback
