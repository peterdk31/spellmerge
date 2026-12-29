extends CanvasLayer
## The performance overlay (the owner, 2026-12-14: "Why is it running so bad performance wise?"): a
## developer's readout of what a frame costs on this machine, and switches that take whole parts of
## the picture away to see which one brings the frame rate back. Hidden until F3 is pressed (F3
## again hides it); made by `hud/panels/panels.gd` (node PerfOverlay, a layer of its own over
## everything, so switching the HUD's panels off leaves it).
##
## - **The readout**, over the last second (written once a second, so no string is made a frame):
##   the frame rate; the frame's mean and worst ms; the process ms (every script's `_process`) and
##   the measures the areas name to the developer's view (`DevView`: the Tick's steps, "Sim"; Feel's
##   step, "Feel"); the renderer's CPU ms and the GPU's where Godot reports it (never on the web);
##   the draw calls, primitives and canvas items of the last frame; the nodes; the video memory; the
##   share of frames that ran 0, 1, 2 and 3 or more physics steps (each a simulation tick).
## - **The frame graph** (`frame_graph.gd`; the owner, 2026-12-14, on frame pacing), beside the
##   readout: the last 120 frames as bars, each as tall as its ms and coloured by the ticks it ran, so a stutter
##   is seen as it happens.
## - **Which side is slow**, the graphics or the game's own work, in one plain line under the graph
##   (`PerfReport.verdict`, over the newest frames of `frame_split.gd`); the report begins with it.
## - **F4**, while it is shown: bodies drawn between ticks on or off (`DrawnPlaces.between`,
##   core/actors/drawn_places.gd), to see the difference; written under the graph.
## - **The switches**, while it is shown: the number keys 1 to 9, 0, minus, equals and the right
##   bracket (or the keypad's, its * last) switch the developer's view's parts in their order
##   (`DevView.parts()`: Feel's light pass, the half-size light, shadows, dark, motes, mist, the whole spectacle, cover, ground, floor bakes, particles,
##   world marks, then the HUD's panels), Backspace switches every one back on. A key it takes is
##   taken from the game (`set_input_as_handled`): 1 to 4 are the quick slots in play.
## - **The report** (the owner, 2026-12-23), while it is shown: F6 measures for half a minute (the
##   picture as it is, then without each part in turn: `perf_sweep.gd`), F7 copies everything as text
##   (`perf_report.gd`): what the game runs on, where the last frames' time went (`frame_split.gd`) and
##   what the measure found. It goes to the clipboard and nowhere else.
##
## View only: nothing it switches is the simulation's (core/display/dev_view.gd), and it reads the
## engine's monitors and a clock of its own.

## The group it is in: the developer menu's Tools tab finds it by this and switches it (`set_shown`).
const GROUP: StringName = &"perf_overlay"
const TOGGLE_KEY: Key = KEY_F3
const BETWEEN_KEY: Key = KEY_F4
const MEASURE_KEY: Key = KEY_F6
const COPY_KEY: Key = KEY_F7
const FrameGraph := preload("res://hud/menus/dev/frame_graph.gd")
const FrameSplit := preload("res://hud/menus/dev/frame_split.gd")
const PerfSweep := preload("res://hud/menus/dev/perf_sweep.gd")
const MachineInfoScript := preload("res://core/base/machine_info.gd")
const PerfReport := preload("res://hud/menus/dev/perf_report.gd")
const ALL_ON_KEY: Key = KEY_BACKSPACE
## The parts' keys in order, and the keypad's alike.
const PART_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL, KEY_BRACKETRIGHT]
const PAD_KEYS: Array[Key] = [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_0, KEY_KP_SUBTRACT, KEY_KP_ADD, KEY_KP_MULTIPLY]
const KEY_WORDS: PackedStringArray = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "]"]
## Seconds a readout covers.
const WINDOW: float = 1.0
const FONT_SIZE: int = 8
const OUTLINE: int = 2
const MARGIN: Vector2 = Vector2(4.0, 40.0)
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.6)
const LAYER: int = 127
## Pixels between the text and the frame graph beside it.
const GRAPH_GAP: float = 6.0

## The developer's view it works (the game's; a test hands its own).
var view: DevView = null
## Whether it is shown.
var shown: bool = false
## The last readout's numbers (for tests): fps, frame_ms, worst_ms, process_ms, render_cpu_ms,
## gpu_ms, draw_calls, primitives, canvas_items, nodes, video_mb, and each measure's ms by id.
var readout: Dictionary = {}
## The settings the report reads (the game's own file; tests hand theirs).
var settings: SettingsFile = null
## The effects' row drawn now (`effects_row_changed`, told by `panels.gd`; -1 before it is).
var effects_row: int = -1
## Where the text goes as it is copied (tests hand their own).
var copy_to: Callable = DisplayServer.clipboard_set

var _root: Control = null
var _shade: ColorRect = null
var _label: Label = null
var _graph: FrameGraph = null
var _report_label: Label = null
## The physics steps run since the last drawn frame (each a tick of the simulation).
var _steps: int = 0
## By steps a frame (0, 1, 2, 3 or more): the window's frames.
var _by_steps: PackedInt32Array = [0, 0, 0, 0]
## The window's sums since it began: its frames and seconds, the frames' ms summed and the worst,
## the process ms, the renderer's CPU and GPU ms summed.
var _frames: int = 0
var _seconds: float = 0.0
var _frame_sum: float = 0.0
var _frame_worst: float = 0.0
var _process_sum: float = 0.0
var _cpu_sum: float = 0.0
var _gpu_sum: float = 0.0
var _last_usec: int = 0
## Each measure's microseconds as the window began.
var _measure_base: Dictionary[StringName, int] = {}
## Whether this switched the root viewport's render timing on (switched off again as it hides).
var _timing: bool = false
## The readout's lines of numbers (kept as the switches' lines are written again).
var _numbers_text: String = ""
## Where the last frames' time went, and the measure under way or done (null: none yet).
var _split: FrameSplit = FrameSplit.new()
var _sweep: PerfSweep = null
## Whether the renderer draws on a thread of its own (`MachineInfo`), read as the overlay is shown.
var _render_apart: bool = false
## The report's split lines as the measure began to switch parts off (the picture as it is).
var _whole_lines: PackedStringArray = PackedStringArray()
var _measured_at: int = 0
## The report's line: what its keys do, or what was just done.
var _report_note: String = ""


func _ready() -> void:
	add_to_group(GROUP)
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	if view == null:
		view = DevView.main()
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	PictureGrid.keep_fitted(self, _root)
	_shade = ColorRect.new()
	_shade.color = SHADE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_shade)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_label.add_theme_constant_override(&"outline_size", OUTLINE)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.position = MARGIN
	_label.resized.connect(_fit_shade)
	_root.add_child(_label)
	_graph = FrameGraph.new()
	_graph.name = "FrameGraph"
	_root.add_child(_graph)
	_report_label = Label.new()
	_report_label.name = "Report"
	_report_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_report_label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	_report_label.add_theme_constant_override(&"outline_size", OUTLINE)
	_report_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	var back := StyleBoxFlat.new()
	back.bg_color = SHADE
	back.set_content_margin_all(2.0)
	_report_label.add_theme_stylebox_override(&"normal", back)
	_root.add_child(_report_label)
	view.part_changed.connect(_on_part_changed)
	_apply_shown()


func _exit_tree() -> void:
	if view != null and view.part_changed.is_connected(_on_part_changed):
		view.part_changed.disconnect(_on_part_changed)
	_time_render(false)
	_feed_split(false)
	if shown and view != null:
		view.stop_measures()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		# Typing in a text field (a dev menu's search): the keys are the field's.
		return
	if press(_key_of(key)):
		get_viewport().set_input_as_handled()


## Act on a key pressed (`keycode`); true when it was the overlay's (tests press through it).
func press(keycode: Key) -> bool:
	if keycode == TOGGLE_KEY:
		set_shown(not shown)
		return true
	if not shown:
		return false
	if keycode == MEASURE_KEY:
		measure()
		return true
	if keycode == COPY_KEY:
		copy_report()
		return true
	if is_measuring():
		# The parts are the measure's until it is done.
		return PART_KEYS.has(keycode) or PAD_KEYS.has(keycode) or keycode == ALL_ON_KEY
	if keycode == ALL_ON_KEY:
		view.all_on()
		return true
	if keycode == BETWEEN_KEY:
		DrawnPlaces.between = not DrawnPlaces.between
		_write()
		return true
	var at: int = PART_KEYS.find(keycode)
	if at < 0:
		at = PAD_KEYS.find(keycode)
	var parts: Array[StringName] = view.parts()
	if at < 0 or at >= parts.size():
		return false
	view.toggle(parts[at])
	return true


func set_shown(on: bool) -> void:
	if on == shown:
		return
	shown = on
	if not on and is_measuring():
		_sweep = null
		view.all_on()
	_apply_shown()


func is_measuring() -> bool:
	return _sweep != null and not _sweep.is_done()


## Measure the picture whole and without each part in turn (F6; shown first when it is not).
func measure() -> void:
	set_shown(true)
	if is_measuring():
		return
	view.all_on()
	_whole_lines = PackedStringArray()
	_sweep = PerfSweep.new(view.parts(), _split)
	_write()


## The report as text: the machine, where the frames went, the readout's counts, and the measure's
## parts once it is done.
func report_text() -> String:
	if settings == null:
		settings = SettingsFile.new()
	var lines := PackedStringArray(["SPELLMERGE PERFORMANCE REPORT"])
	lines.append_array(PerfReport.machine_lines(get_tree(), settings, effects_row))
	var measured: bool = _sweep != null and _sweep.is_done()
	lines.append_array(PerfReport.parts_off_lines(view))
	lines.append_array(PerfReport.split_lines(_split, _tick_ms()))
	lines.append(_numbers_text)
	if measured:
		lines.append("MEASURED %d s AGO, every part on" % ((Time.get_ticks_msec() - _measured_at) / 1000))
		lines.append_array(_whole_lines)
		lines.append_array(PerfReport.sweep_lines(_sweep, view))
	return "\n".join(lines)


## Copy the report (F7). False when there is nothing whole to copy yet: while a measure runs, and until
## the overlay (shown now if it was not) has read its first window.
func copy_report() -> bool:
	set_shown(true)
	if is_measuring() or readout.is_empty():
		return false
	copy_to.call(report_text())
	_report_note = "Copied: paste it anywhere (F7 copies again)"
	_write()
	return true


## A measure's stage on: its part switched off, the one before back on.
func _step_measure(delta: float) -> void:
	if not is_measuring() or not _sweep.step(delta):
		return
	if _whole_lines.is_empty():
		_whole_lines = PerfReport.split_lines(_split, _tick_ms())
	view.all_on()
	if _sweep.off() != &"":
		view.set_on(_sweep.off(), false)
	if _sweep.is_done():
		_measured_at = Time.get_ticks_msec()
		_report_note = "Measured: F7 copies the report as text"
	_write()


## The engine's signals that say where a frame is fed to the split while shown.
func _feed_split(on: bool) -> void:
	if not is_inside_tree() or on == get_tree().process_frame.is_connected(_on_scripts_begin):
		return
	if on:
		_split.clear()
		_render_apart = MachineInfoScript.render_thread_separate()
		get_tree().physics_frame.connect(_on_ticks_begin)
		get_tree().process_frame.connect(_on_scripts_begin)
		RenderingServer.frame_pre_draw.connect(_on_draw_begin)
		RenderingServer.frame_post_draw.connect(_on_draw_end)
	else:
		get_tree().physics_frame.disconnect(_on_ticks_begin)
		get_tree().process_frame.disconnect(_on_scripts_begin)
		RenderingServer.frame_pre_draw.disconnect(_on_draw_begin)
		RenderingServer.frame_post_draw.disconnect(_on_draw_end)


func _on_ticks_begin() -> void:
	_split.ticks_begin(Time.get_ticks_usec())


func _on_scripts_begin() -> void:
	_split.scripts_begin(Time.get_ticks_usec())


func _on_draw_begin() -> void:
	_split.draw_begin(Time.get_ticks_usec())
	if _render_apart:
		# The renderer has a thread of its own (the desktop builds): the main thread's work ends as it
		# hands the frame over, and `frame_post_draw` comes frames later.
		_split.draw_end(Time.get_ticks_usec())


func _on_draw_end() -> void:
	if not _render_apart:
		_split.draw_end(Time.get_ticks_usec())


func _apply_shown() -> void:
	visible = shown
	set_process(shown)
	set_physics_process(shown)
	_steps = 0
	if _graph != null:
		_graph.clear()
	_time_render(shown)
	_feed_split(shown)
	if not shown:
		view.stop_measures()
	else:
		readout = {}
		view.start_measures(Time.get_ticks_usec)
		_begin_window()
		_numbers_text = "PERFORMANCE (F3)\nmeasuring..."
		_report_note = ""
		_write()


## A physics step: the simulation's tick (counted for the drawn frame after it).
func _physics_process(_delta: float) -> void:
	_steps += 1


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var frame_ms: float = float(now - _last_usec) / 1000.0
	_last_usec = now
	_graph.add(frame_ms, _steps)
	_by_steps[mini(_steps, 3)] += 1
	_steps = 0
	_frames += 1
	_seconds += frame_ms / 1000.0
	_frame_sum += frame_ms
	_frame_worst = maxf(_frame_worst, frame_ms)
	_step_measure(frame_ms / 1000.0)
	_process_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var rid: RID = get_viewport().get_viewport_rid()
	_cpu_sum += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	_gpu_sum += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if _seconds >= WINDOW:
		read_window()
		_begin_window()


## The window's numbers into `readout` and the text (once a window; tests call it).
func read_window() -> void:
	var frames: float = float(maxi(_frames, 1))
	var rid: RID = get_viewport().get_viewport_rid()
	readout = {
		&"fps": Engine.get_frames_per_second(),
		&"frame_ms": _frame_sum / frames,
		&"worst_ms": _frame_worst,
		&"process_ms": _process_sum / frames,
		&"render_cpu_ms": _cpu_sum / frames,
		&"gpu_ms": _gpu_sum / frames,
		&"draw_calls": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		&"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		&"canvas_items": RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		&"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		&"video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		&"steps_0": float(_by_steps[0]) / frames,
		&"steps_1": float(_by_steps[1]) / frames,
		&"steps_2": float(_by_steps[2]) / frames,
		&"steps_3": float(_by_steps[3]) / frames,
	}
	var measured := PackedStringArray()
	for id in view.measures():
		var ms: float = float(view.read_measure(id) - _measure_base.get(id, 0)) / 1000.0 / frames
		readout[id] = ms
		measured.append("%s %.2f" % [view.measure_label(id).to_lower(), ms])
	var gpu: String = "%.2f" % readout[&"gpu_ms"] if float(readout[&"gpu_ms"]) > 0.0 else "n/a"
	_numbers_text = "PERFORMANCE (F3)  %d fps\nframe %.2f ms, worst %.2f\nprocess %.2f ms (%s)\nrender cpu %.2f ms, gpu %s\ndraws %d, prims %d, items %d\nnodes %d, video %.0f MB\nticks a frame 0: %d%%, 1: %d%%, 2: %d%%, 3+: %d%%" % [
		roundi(float(readout[&"fps"])), readout[&"frame_ms"], readout[&"worst_ms"], readout[&"process_ms"], ", ".join(measured),
		readout[&"render_cpu_ms"], gpu, readout[&"draw_calls"], readout[&"primitives"], readout[&"canvas_items"], readout[&"nodes"], readout[&"video_mb"],
		roundi(readout[&"steps_0"] * 100.0), roundi(readout[&"steps_1"] * 100.0), roundi(readout[&"steps_2"] * 100.0), roundi(readout[&"steps_3"] * 100.0)]
	_write()


func _begin_window() -> void:
	_frames = 0
	_seconds = 0.0
	_frame_sum = 0.0
	_frame_worst = 0.0
	_process_sum = 0.0
	_cpu_sum = 0.0
	_gpu_sum = 0.0
	_by_steps.fill(0)
	_last_usec = Time.get_ticks_usec()
	for id in view.measures():
		_measure_base[id] = view.read_measure(id)


## The text: the numbers, then a line a part with its key and whether it is drawn.
func _write() -> void:
	if _label == null:
		return
	var lines := PackedStringArray([_numbers_text, ""])
	var parts: Array[StringName] = view.parts()
	for at in mini(parts.size(), KEY_WORDS.size()):
		lines.append("%s  %s  %s" % [KEY_WORDS[at], "on " if view.is_on(parts[at]) else "OFF", view.part_label(parts[at])])
	lines.append("Backspace  all on")
	if _graph != null:
		_graph.caption = "F4  %s  bodies drawn between ticks" % ("on " if DrawnPlaces.between else "OFF")
	_label.text = "\n".join(lines)
	_report_label.text = "%s\n%s" % [PerfReport.verdict(_split, _tick_ms()), _report_words()]


## The simulation's own time a frame, over the last readout (the Tick's measure; 0 with none).
func _tick_ms() -> float:
	return float(readout.get(&"sim", 0.0))


## The report's line, under the graph: how long a measure still takes, what was just done, or its keys.
func _report_words() -> String:
	if is_measuring():
		return "Measuring each part: %d s left, stand still" % ceili(_sweep.left())
	return _report_note if _report_note != "" else "F6  measure (half a minute)   F7  copy a report as text"


## The shade behind the text, and the graph beside it (at its top: the text's lines fill the picture's
## height).
func _fit_shade() -> void:
	_shade.position = _label.position - Vector2(2.0, 2.0)
	_shade.size = _label.size + Vector2(4.0, 4.0)
	if _graph != null:
		_graph.position = _label.position + Vector2(_label.size.x + GRAPH_GAP, -2.0)
		_report_label.position = _graph.position + Vector2(0.0, _graph.size.y + GRAPH_GAP)


func _on_part_changed(_id: StringName, _on: bool) -> void:
	if shown:
		_write()


## The root viewport's render times measured while shown (left on if something else turned it on).
func _time_render(on: bool) -> void:
	if not is_inside_tree():
		return
	var rid: RID = get_viewport().get_viewport_rid()
	if on and not _timing:
		_timing = true
		RenderingServer.viewport_set_measure_render_time(rid, true)
	elif not on and _timing:
		_timing = false
		RenderingServer.viewport_set_measure_render_time(rid, false)


static func _key_of(key: InputEventKey) -> Key:
	return key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
