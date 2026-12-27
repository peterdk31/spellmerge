extends "res://bench/play_frames_runner.gd"
## The benchmark mode of the shipped builds (D1, the owner's decision of 2026-11-22: the game is
## optimised for the Windows and Linux builds, measured on the owner's own PC): the play frames'
## scenarios on the fixed clock (play_frames_runner.gd, biome_frames_runner.gd, fixed_steps.gd: one
## tick a drawn frame, the fights from a fixed script, so every run plays the same), at the
## desktop's settings, then a results screen to screenshot (`results_screen.gd`) and the same table
## in `user://benchmark.txt`. Started by the main menu's Benchmark button in every build (the owner's
## decision of 2026-11-22), or by the user argument `--benchmark` (`Spellmerge.exe -- --benchmark`
## on Windows, `./Spellmerge.x86_64 -- --benchmark` on Linux), with `--only=` (labels, comma
## separated) and `--picture=1280x720` as the play frames take them (bench/README.md). The web build
## runs the web's rows (`WEB_LABELS`: its mote ring and shot cap) where it has them.
##
## A row a scenario: the frame's mean, 95th percentile and worst milliseconds, the game's speed
## against real time (`speed_note`: on the fixed clock, the frame rate over 60), the simulation's
## (the Tick's steps), Feel's step, the GPU's and the renderer's CPU time where Godot reports them
## (0 where it does not), and the draw calls and primitives a frame. A scenario that did not reach
## its numbers (fewer foes or shots than asked, a bot that never cast) is noted under the table, not
## failed: the times are what is wanted here.
##
## Then one load a player sees, from the hub into a run (`LOAD_LABEL`; load_watch.gd), with the game's own clock and the
## machine's own settings back: a line under the table with the longest frame till the loading screen starts up (how long the
## picture stood still), how long that took from the ask and the worst frame after it. After the scenarios it is a warm load
## (their art and shaders are here); `--only="hub to run"` is nearer a player's first.

const ResultsScreenScript := preload("res://bench/results_screen.gd")
const InputScript := preload("res://core/input/input_manager.gd")
const LoadWatchScript := preload("res://bench/load_watch.gd")

## The scenarios run when `--only=` names none: one wizard at the start, near and far, then the
## split screen at its busiest in each mode (play_frames_runner.gd's labels).
const DEFAULT_LABELS: PackedStringArray = ["1p start", "1p near", "1p far", "2p apart dynamic", "4p apart equal"]
## The same in the web build, at the web's settings (its mote ring and shot cap).
const WEB_LABELS: PackedStringArray = ["1p start web", "1p near web", "1p far web", "2p apart dynamic web", "4p apart equal web"]
## The load measured after them; `--only=` names it as it does a scenario.
const LOAD_LABEL: String = "hub to run"
## The seed of its run, the seconds the wizard stands in the hub first (its world is made ahead meanwhile, as a player's
## is) and the seconds watched after it.
const LOAD_SEED: int = 11
const HUB_SECONDS: float = 4.0
const AFTER_SECONDS: float = 5.0
## Where the table is written (and its name shown on the results screen).
const RESULTS_FILE: String = "user://benchmark.txt"
## The table's columns, in the order of `row_cells`.
const ROW_COLUMNS: PackedStringArray = ["Scenario", "Effects", "Frame ms", "p95", "Worst", "Speed", "Sim", "Feel", "GPU", "Render CPU", "Calls", "Primitives"]
## A row whose game ran slower than this share of real time is explained under the table (`speed_note`).
const FULL_SPEED: float = 0.95


## What the run changes in the game, kept at its start and put back at its end (`_put_back`): the
## benchmark returns to the main menu, not out of the game. The seats the real devices held (they
## leave so the bots can take seats 0 to 3, and input is not heard until the end, so a press cannot
## join a seat into the run), the picture's size (`--picture=`), Feel's split mode and mote ring
## (each scenario sets its own), and the native module (`--no-native`). `--off=` and
## `--light-at-picture` are a developer's switches and stay as they were set.
var _kept_scale: Vector2i = Vector2i.ZERO
var _kept_split: int = SplitScreenSetting.DEFAULT
var _kept_motes: int = 0
var _kept_effects: int = EffectsSetting.DEFAULT
var _kept_native: bool = true
var _kept_run: StringName = &""
var _kept_wall_native: bool = true
var _put_back_done: bool = false
## Whether the load is measured.
var loads: bool = true


func _init() -> void:
	super()
	# `--only=` picks from every row (stress_runner.gd's `_ready`); else the defaults.
	var only_asked: bool = false
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--only="):
			only_asked = true
			loads = arg.trim_prefix("--only=").split(",").has(LOAD_LABEL)
	if not only_asked:
		var labels: PackedStringArray = WEB_LABELS if OS.has_feature("web") else DEFAULT_LABELS
		scenarios = scenarios_named(scenarios, labels_at(labels, quality_asked(OS.get_cmdline_user_args() + OS.get_cmdline_args())), rows)
	result_word = "BENCHMARK"


func _enter_tree() -> void:
	_kept_scale = get_tree().root.content_scale_size
	super()


func _ready() -> void:
	var root: Node = get_tree().root
	var input: Node = root.get_node_or_null("PlayerInput")
	if input != null:
		free_seats(input)
	var feel: Node = root.get_node_or_null("Feel")
	if feel != null and feel.has_method(&"set_mote_cap"):
		_kept_split = int(feel.get(&"split_mode"))
		_kept_motes = int(feel.get(&"mote_cap"))
		_kept_effects = int(feel.get(&"effects_mode"))
	var projectiles: Node = root.get_node_or_null("Projectiles")
	if projectiles != null:
		_kept_native = bool(projectiles.get(&"native"))
	_kept_wall_native = WallSlide.native_on()
	var flow: Node = root.get_node_or_null("Flow")
	if flow != null:
		_kept_run = flow.get(&"run_id_to_play")
	super()


## Every seat a real device holds left, and `input` (the PlayerInput autoload) deaf to devices until
## `hear_seats`: the bots play seats 0 to 3 (`add_virtual_device` takes a free seat only), and a
## press during the run would join a seat into it. A device joins again as it always does once heard.
static func free_seats(input: Node) -> void:
	for player in InputScript.MAX_PLAYERS:
		var device: int = int(input.call(&"device_of", player))
		if device != InputScript.NO_DEVICE and not InputScript.is_virtual(device):
			input.call(&"leave", player)
	input.set_process_input(false)


static func hear_seats(input: Node) -> void:
	input.set_process_input(true)


## The game as it was before the run (see `_kept_scale`); once.
func _put_back() -> void:
	if _put_back_done:
		return
	_put_back_done = true
	var root: Window = get_tree().root
	root.content_scale_size = _kept_scale
	var input: Node = root.get_node_or_null("PlayerInput")
	if input != null:
		hear_seats(input)
	if _feel != null and _feel.has_method(&"set_mote_cap"):
		_feel.call(&"set_split_mode", _kept_split)
		_feel.call(&"set_mote_cap", _kept_motes)
		_feel.call(&"set_effects_mode", _kept_effects)
	if _projectiles != null:
		_projectiles.set(&"native", _kept_native)
	WallSlide.use_native(_kept_wall_native)


func _exit_tree() -> void:
	_put_back()
	super()


## `labels` as `with_quality` names them at `qualities` (each label once a row when there are several).
static func labels_at(labels: PackedStringArray, qualities: PackedStringArray) -> PackedStringArray:
	if qualities.size() < 2:
		return labels
	var out := PackedStringArray()
	for label in labels:
		for quality in qualities:
			out.append("%s %s" % [label, quality])
	return out


## One summary's cells, in `ROW_COLUMNS`' order.
static func row_cells(summary: Dictionary) -> PackedStringArray:
	return PackedStringArray([
		String(summary.get("label", "")),
		String(summary.get("effects", "")),
		"%.2f" % float(summary.get("frame_ms", 0.0)),
		"%.2f" % float(summary.get("p95_ms", 0.0)),
		"%.2f" % float(summary.get("worst_ms", 0.0)),
		"%d%%" % roundi(100.0 * float(summary.get("game_speed", 0.0))),
		"%.2f" % float(summary.get("sim_ms", 0.0)),
		"%.2f" % float(summary.get("feel_ms", 0.0)),
		"%.2f" % float(summary.get("gpu_ms", 0.0)),
		"%.2f" % float(summary.get("render_cpu_ms", 0.0)),
		"%.0f" % float(summary.get("draw_calls", 0.0)),
		"%.0f" % float(summary.get("primitives", 0.0)),
	])


## The note under the table when a row played slower than real time (its Speed under FULL_SPEED),
## else none (the owner's question of 2026-12-15: the web's 2 and 4 player rows looked like slow
## motion). The benchmark is on the fixed clock (fixed_steps.gd, the owner's decision of 2026-11-21:
## one tick a drawn frame, so every run plays the same), so a row drawn under 60 fps plays its fights
## slower; the game itself runs the ticks real time asks for, down to 20 fps
## (`max_physics_steps_per_frame`, tests/benchmark/game_speed.gd).
## Lines short enough for the results screen, whose labels do not wrap.
static func speed_note(summaries: Array[Dictionary]) -> PackedStringArray:
	for summary in summaries:
		if float(summary.get("game_speed", 1.0)) < FULL_SPEED:
			return PackedStringArray([
				"Note: Speed is the game's time a second of real time.",
				"The benchmark plays one tick a drawn frame, so every run is the same:",
				"drawn slower than the tick rate, its fights play slower than real time.",
				"In play the game keeps real time down to 20 fps.",
			])
	return PackedStringArray()


## The whole table as text: the machine's facts, a header and a row a scenario (tab separated, so
## it pastes into a spreadsheet), then `notes`.
static func table_text(facts: PackedStringArray, summaries: Array[Dictionary], notes: PackedStringArray) -> String:
	var lines := PackedStringArray(["Spellmerge benchmark"])
	lines.append_array(facts)
	lines.append("\t".join(ROW_COLUMNS))
	for summary in summaries:
		lines.append("\t".join(row_cells(summary)))
	lines.append_array(notes)
	return "\n".join(lines) + "\n"


## The run's end: the table printed, written to `RESULTS_FILE` (where the platform has files) and
## shown; the game stays on it until its Back.
func _finished(failed: Array[String]) -> void:
	_put_back()
	if _fixed != null:
		# The game's own clock from here on. (Freed after this frame: this may run inside its step.)
		_fixed.queue_free()
		_fixed = null
		await get_tree().process_frame
	var load_line: String = await _hub_to_run() if loads and _events != null and _flow != null and _input != null else ""
	var facts: PackedStringArray = MachineInfoScript.lines(get_tree())
	var notes := PackedStringArray()
	for summary in summaries:
		summary["effects"] = effects_drawn.get(String(summary.get("label", "")), "")
	if load_line != "":
		notes.append(load_line)
	notes.append_array(speed_note(summaries))
	for reason in failed:
		notes.append("Note: " + reason)
	var text: String = table_text(facts, summaries, notes)
	# The literal is RESULTS_FILE (the rules want a written-out user:// path; test_benchmark.gd).
	var file := FileAccess.open("user://benchmark.txt", FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
		notes.append("Written to %s" % ("the browser's storage (%s)" % RESULTS_FILE if OS.has_feature("web") else ProjectSettings.globalize_path(RESULTS_FILE)))
	else:
		notes.append("Could not write %s" % RESULTS_FILE)
	print(text)
	print("%s DONE: %d scenarios" % [result_word, summaries.size()])
	var rows_shown: Array[PackedStringArray] = []
	for summary in summaries:
		rows_shown.append(row_cells(summary))
	get_tree().root.add_child(ResultsScreenScript.new(facts, ROW_COLUMNS, rows_shown, notes, _back_to_menu))


## A load from the hub into a run, as a player's (behind the loading screen, the world waiting for it): its line.
func _hub_to_run() -> String:
	var root: Window = get_tree().root
	var watch := LoadWatchScript.new(get_tree())
	var waits: int = SessionRules.machine().screen_waits
	SessionRules.machine().screen_waits = 1
	_flow.set(&"run_id_to_play", _kept_run)
	# A scenario that failed as it began still stands.
	_teardown_scenario()
	free_seats(_input)
	_input.call(&"add_virtual_device", 0)
	var hub: Dictionary = await watch.cover(func() -> void: _events.emit_signal(&"hub_requested", 0))
	var load: Dictionary = {}
	var after := PackedFloat32Array()
	if not hub.is_empty():
		LoadWatchScript.foresee_run(_flow, root.get_node("Frames"), LOAD_SEED)
		await watch.follow(HUB_SECONDS)
		load = await watch.cover(LoadWatchScript.depart_for_run.bind(_flow, root.get_node("Frames"), LOAD_SEED))
		if not load.is_empty():
			after = await watch.follow(AFTER_SECONDS)
	_input.call(&"leave", 0)
	hear_seats(_input)
	_teardown_scenario()
	SessionRules.machine().screen_waits = waits
	return load_note(load, after)


## The load's line: `load` as `LoadWatch.cover` gives it, `after` the frames after it.
static func load_note(load: Dictionary, after: PackedFloat32Array) -> String:
	if load.is_empty() or after.is_empty():
		return "Note: %s: the loading screen never came and went" % LOAD_LABEL
	var sorted: PackedFloat32Array = after.duplicate()
	sorted.sort()
	return "%s: longest frame %.0f ms, loading %.1f s; after it worst %.0f ms" % ["Hub to run", float(load["longest_ms"]), float(load["covered_s"]), sorted[-1]]


## The results screen's Back: the main menu again (`main_menu_requested`, as the pause menu's Main
## menu asks it), and this runner goes.
func _back_to_menu() -> void:
	if _events != null:
		_events.emit_signal(&"main_menu_requested", 0)
	queue_free()
