extends Node
## The frames of a walk through the world as new rooms come in (the owner's report of 2026-12-14: "I
## still feel lag, when new rooms a loading in"), on the real clock and the game's own frame: the
## engine's physics step carries the tick (on the sim's own thread where the game has it), the views
## draw as they do in play. Started by the main menu on `--walk-frames`, so it runs in the Web Test
## export in a browser (tools/web_profile.py) as on the desktop (the Linux Test export, or the project
## under xvfb-run).
##
## The walk is tests/support/world_walk.gd's (a world of two crypt biomes, no fights, seat 0's wizard
## put further along the pieces' middles each tick, across the main join into the second biome), at
## `--speed=` world pixels a second (WALK_SPEED unless told; a wizard walks 90), seed `--seed=`, the world
## holding `--biomes=` places (2), its
## first `--ticks=` ticks at most; `--off=a,b` switches those parts of the picture off (the developer's
## view's, as the play frames' `--off=`: a software renderer's steady cost taken out, so a frame's own
## spike shows). The shaders are warmed first as a Play's loading does
## (`ShaderWarmup`), and the first SETTLE frames (the start's laying) are not counted.
##
## Every frame is timed by the wall clock from one frame's start to the next's (the physics steps, the
## frame's passes and its drawing; in a browser the page's frame too). For each frame over `--over=`
## ms (OVER_WEB_MS on the web, OVER_DESKTOP_MS on the desktop) it prints a `WALK: over` line with what
## ran in it (`FrameParts`): the ticks it played, the sim thread's settle waiting, the ticks' layings
## and closes, Feel's parts, the laying's stage and piece, nodes added, texture and buffer memory, the
## renderer's pipeline compiles, floor bakes shown and let go, grounds drawn; then the `BENCH: walk`
## summary (the frames' mean, p50, p95, p99 and worst, the count over 20 and 33 ms, over `--over` and
## over twice the median, the ticks a frame) and `DONE`.

const WorldWalk := preload("res://tests/support/world_walk.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const FramePartsScript := preload("res://tests/benchmark/frame_parts.gd")
const NativeScript := preload("res://core/native/native.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const PlayFramesScript := preload("res://bench/play_frames_runner.gd")

const WALK_SPEED: float = 180.0
const OVER_WEB_MS: float = 20.0
const OVER_DESKTOP_MS: float = 8.0
## The run's first frames past the walk's start, not counted (its start laid and drawn).
const SETTLE: int = 90
## Frames stood still after the walk.
const AFTER: int = 30

var _walk: WorldWalk = null
var _tick: Node = null
var _flow: Node = null
var _warmup: ShaderWarmupScript = null
var _parts: FramePartsScript = null
var _at: int = 0
var _ticks_cap: int = 0
var _over_ms: float = OVER_DESKTOP_MS
var _speed: float = WALK_SPEED
var _seed: int = 0
## The places the world holds (`--biomes=`); the walk is in the first two.
var _biomes: int = 2
var _frame_at: int = 0
var _last_usec: int = 0
var _physics_this_frame: int = 0
var _ms := PackedFloat32Array()
var _ticks_a_frame := PackedInt32Array()
var _done: bool = false
## The registry's ground art waits on the game's thread when the counted frames began (-1: not yet;
## the near-only ground art: none mid-walk).
var _art_waits_at: int = -1
## `--shot=N`: the picture at counted frame N saved to user://walk_frames.png (to see what is drawn).
var _shot_at: int = -1


func _init() -> void:
	# First of the frame's passes, and before the Tick's physics step (Tick.PRIORITY).
	process_priority = -100000
	process_physics_priority = -100000


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args() + OS.get_cmdline_args()
	_over_ms = OVER_WEB_MS if OS.has_feature("web") else OVER_DESKTOP_MS
	_ticks_cap = 1 << 30
	for arg in args:
		if arg.begins_with("--speed="):
			# At least a pixel a second: a speed of 0 would make a walk of endless steps.
			_speed = maxf(arg.trim_prefix("--speed=").to_float(), 1.0)
		elif arg.begins_with("--seed="):
			_seed = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--biomes="):
			_biomes = maxi(arg.trim_prefix("--biomes=").to_int(), 2)
		elif arg.begins_with("--ticks="):
			_ticks_cap = arg.trim_prefix("--ticks=").to_int()
		elif arg.begins_with("--shot="):
			_shot_at = arg.trim_prefix("--shot=").to_int()
		elif arg.begins_with("--over="):
			_over_ms = arg.trim_prefix("--over=").to_float()
	var root: Node = get_tree().root
	_tick = root.get_node("Tick")
	_flow = root.get_node("Flow")
	set_physics_process(false)
	set_process(false)
	_warm.call_deferred()


## The shaders warmed as a Play's loading does (one a frame), then the walk.
func _warm() -> void:
	if not ShaderWarmupScript.warmed:
		_warmup = ShaderWarmupScript.new()
		_warmup.begin(self)
		while not _warmup.is_done():
			_warmup.step()
			await get_tree().process_frame
		_warmup.end()
	_begin()


func _begin() -> void:
	var root: Node = get_tree().root
	_tick.call(&"settle")
	(root.get_node("PlayerInput")).call(&"add_virtual_device", 0)
	_walk = WorldWalk.new(root)
	if not _walk.start(_seed, _biomes, _speed / 60.0):
		print("BENCH: walk frames: no world for seed %d" % _seed)
		_finish()
		return
	print("BENCH: walk frames: threads %s, %d cores, native module %s, Feel's workers %s" % [OS.has_feature("threads"), OS.get_processor_count(), NativeScript.loaded(), FeelJobsScript.default_threaded()])
	var walked: int = mini(_walk.places.size(), _ticks_cap)
	print("BENCH: walk frames: seed %d, %d places, %d ticks of walk at %.0f px/s (%.1f s), %s, over %.0f ms" % [_seed, _biomes, walked, _speed, walked / 60.0, "web" if OS.has_feature("web") else "desktop", _over_ms])
	var view: DevView = DevView.main()
	for part in PlayFramesScript.off_asked(OS.get_cmdline_user_args() + OS.get_cmdline_args()):
		print("BENCH: walk frames: %s %s" % [part, "off" if view.set_on(StringName(part), false) else "is no part"])
	_parts = FramePartsScript.new(root)
	_last_usec = Time.get_ticks_usec()
	set_physics_process(true)
	set_process(true)


## Before the tick (the Tick's own physics step runs after this): the tick in hand closed, the wizard
## put at its next place.
func _physics_process(_delta: float) -> void:
	if _done:
		return
	_physics_this_frame += 1
	_tick.call(&"settle")
	_parts.before_tick()
	var walked: int = mini(_walk.places.size(), _ticks_cap)
	if _at < walked:
		var wizard := _flow.call(&"get_wizard", 0) as Actor
		if wizard != null:
			var grid: RoomGrid = (_flow.get(&"projectiles") as Object).call(&"grid")
			if not grid.touches_hole(_walk.places[_at], WorldWalk.HOLE_REACH):
				wizard.set_local_place(_walk.places[_at])
	_at += 1


func _process(_delta: float) -> void:
	if _done:
		return
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_usec) / 1000.0
	_last_usec = now
	var said: String = _parts.take()
	if _frame_at == SETTLE:
		_art_waits_at = _art_waits()
	if _frame_at >= SETTLE:
		_ms.append(ms)
		_ticks_a_frame.append(_physics_this_frame)
		if ms > _over_ms:
			print("WALK: over frame %d tick %d %.1f ms: ticks %d, %s" % [_frame_at, _at, ms, _physics_this_frame, said])
	_physics_this_frame = 0
	if _frame_at == _shot_at:
		get_viewport().get_texture().get_image().save_png("user://walk_frames.png")
	_frame_at += 1
	if _at >= mini(_walk.places.size(), _ticks_cap) + AFTER:
		_report()
		_finish()


func _report() -> void:
	if _ms.is_empty():
		print("BENCH: walk frames: no frames")
		return
	var sorted: PackedFloat32Array = _ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	var over_20: int = 0
	var over_33: int = 0
	var over: int = 0
	for ms in _ms:
		total += ms
		over_20 += 1 if ms > 20.0 else 0
		over_33 += 1 if ms > 33.4 else 0
		over += 1 if ms > _over_ms else 0
	var n: int = sorted.size()
	# A spike against the machine's own frame (a software renderer's steady frame is over 20 ms already).
	var twice: int = 0
	for ms in _ms:
		twice += 1 if ms > 2.0 * sorted[n / 2] else 0
	print("BENCH: walk frames: %d frames, mean %.2f, p50 %.2f, p95 %.2f, p99 %.2f, worst %.1f ms; over 20 ms %d, over 33 ms %d, over %.0f ms %d, over twice the median %d" % [n, total / n, sorted[n / 2], sorted[mini(n - 1, n * 95 / 100)], sorted[mini(n - 1, n * 99 / 100)], sorted[n - 1], over_20, over_33, _over_ms, over, twice])
	var by_ticks := PackedInt32Array([0, 0, 0, 0])
	for ticks in _ticks_a_frame:
		by_ticks[mini(ticks, 3)] += 1
	print("BENCH: walk frames: ticks a frame 0: %d, 1: %d, 2: %d, 3+: %d" % [by_ticks[0], by_ticks[1], by_ticks[2], by_ticks[3]])
	print("BENCH: walk frames: ground art waited for on the game's thread %d times past the first frames (the near-only ground art: 0)" % (_art_waits() - maxi(_art_waits_at, 0)))
	print("BENCH: walk frames: %s" % _parts.totals())
	print("BENCH: walk frames: ms a tick: %s" % _parts.tick_totals())


func _finish() -> void:
	_done = true
	print("DONE")
	# On the web the page stays: nothing is quit, and the sim's thread is left running (the game
	# never ends it there either), unless `--end-thread` asks to see it end (`_end_on_the_web`).
	if OS.has_feature("web"):
		var args: PackedStringArray = OS.get_cmdline_user_args() + OS.get_cmdline_args()
		if args.has("--end-thread") and _tick != null:
			_end_on_the_web.call_deferred()
		elif args.has("--end-thread=now") and _tick != null:
			# In this frame, as the walk ends (the runner's end before 2026-12-14).
			_tick.call(&"end_thread")
			print("END THREAD: ended at once")
		return
	if _tick != null:
		_tick.call(&"end_thread")
	get_tree().quit()


## `--end-thread` on the web: the sim's thread ended as a quitter ends it (`Tick.end_thread`), its parts
## told a few frames apart, so a part that never returns is the last told (a page whose main thread
## blocks loses the console lines of its last frame).
func _end_on_the_web() -> void:
	_tick.call(&"settle")
	for i in 10:
		await get_tree().process_frame
	print("END THREAD: settled; threaded %s" % _tick.get(&"threaded"))
	for i in 10:
		await get_tree().process_frame
	_tick.call(&"end_thread")
	print("END THREAD: ended")
	for i in 10:
		await get_tree().process_frame
	print("END THREAD: the frames go on")


## The registry's count of ground art waited for on the game's thread (`art_waited`).
func _art_waits() -> int:
	var registry: Node = get_tree().root.get_node_or_null(^"Registry")
	return int(registry.get(&"art_waited")) if registry != null else 0
