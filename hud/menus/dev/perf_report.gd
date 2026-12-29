extends RefCounted
## The performance overlay's numbers as text to copy (F7) and send (the owner, 2026-12-23: 30-odd frames
## a second in Chrome on a machine nobody else has): what the game runs on, where the last frames'
## time went, and what each part of the picture costs once measured (F6). Only text: it goes to the
## clipboard when the player asks, and nowhere else.

const FrameSplit := preload("res://hud/menus/dev/frame_split.gd")
const PerfSweep := preload("res://hud/menus/dev/perf_sweep.gd")
const MachineInfoScript := preload("res://core/base/machine_info.gd")
const Native := preload("res://core/native/native.gd")
## What a browser that hides the GPU's name says instead of it.
const HIDDEN_GPU: String = "WebKit WebGL"


## The machine's lines: MachineInfo's facts, then what this build runs on here and the settings that
## change what a frame costs (`effects_row`: the row Auto draws now, -1 when it is not known).
static func machine_lines(tree: SceneTree, settings: SettingsFile, effects_row: int = -1) -> PackedStringArray:
	var out: PackedStringArray = MachineInfoScript.lines(tree)
	var web_gpu: String = CommandLine.web_gpu()
	if not web_gpu.is_empty():
		out.append("GPU as the browser names it: %s" % web_gpu)
	elif RenderingServer.get_video_adapter_name().contains(HIDDEN_GPU):
		out.append("(this browser hides the GPU's name: chrome://gpu says it, and whether WebGL is \"Hardware accelerated\")")
	var web: bool = OS.has_feature("web")
	var saved: Variant = settings.get_setting(EffectsSetting.KEY, EffectsSetting.DEFAULT)
	out.append("Threads %s, native module %s, simulation thread %s" % [_on(OS.has_feature("threads")), _on(Native.loaded()), _sim_thread(tree)])
	out.append("Frame rate setting %s, effects %s, display %s" % [
		FrameCap.word_of(FrameCap.saved(settings, web)), EffectsSetting.word_of(int(saved) if saved is int else EffectsSetting.DEFAULT, effects_row), _display_rate()])
	return out


## The parts the player switched off by hand (none: no line).
static func parts_off_lines(view: DevView) -> PackedStringArray:
	var words := PackedStringArray()
	for id in view.parts_off():
		words.append(view.part_label(id))
	return PackedStringArray() if words.is_empty() else PackedStringArray(["SWITCHED OFF BY HAND: %s" % ", ".join(words)])


## The simulation's thread as it runs (`Tick.threaded`), not as it was asked for: a thread that would
## not start leaves the game on one.
static func _sim_thread(tree: SceneTree) -> String:
	var tick: Node = tree.root.get_node_or_null(^"Tick")
	return _on(tick != null and bool(tick.get(&"threaded")))


static func _display_rate() -> String:
	var rate: float = DisplayServer.screen_get_refresh_rate()
	return "%.0f Hz" % rate if rate > 1.0 else "rate not told"


## Where the frames `split` holds went: a line a part, how long the frames were, and the hitches.
static func split_lines(split: FrameSplit, tick_ms: float) -> PackedStringArray:
	var out := PackedStringArray([verdict(split, tick_ms), "Frames: the last %d; ms        mean  median     95%%   worst" % split.held])
	for part in FrameSplit.PARTS:
		var column: PackedFloat32Array = split.sorted(part)
		out.append("  %-26s %7.2f %7.2f %7.2f %7.2f" % [_part_word(part), FrameSplit.mean(column), FrameSplit.at_share(column, 0.5), FrameSplit.at_share(column, 0.95), FrameSplit.at_share(column, 1.0)])
	var words := PackedStringArray()
	var counts: PackedInt32Array = split.spread()
	for at in counts.size():
		words.append("%s: %d" % ["to %.1f ms" % FrameSplit.SPREAD_MS[at] if at < FrameSplit.SPREAD_MS.size() else "longer", counts[at]])
	if MachineInfoScript.render_thread_separate():
		out.append("(the renderer has a thread of its own here: its drawing is not timed, and waiting for it counts as scripts)")
	out.append("Frames by length: %s; hitches %d" % [", ".join(words), split.hitches()])
	return out


## Which side is slow, in one plain line (`FrameSplit.slow_side`; `tick_ms` the simulation's ms a frame).
## With a renderer on a thread of its own (`render_apart`) the wait for it is timed as scripts, and the
## line says so.
static func verdict(split: FrameSplit, tick_ms: float, render_apart: bool = MachineInfoScript.render_thread_separate()) -> String:
	var of: Vector3 = split.judged()
	match split.slow_side(tick_ms):
		FrameSplit.Slow.UNKNOWN:
			return "Which side is slow: measuring..."
		FrameSplit.Slow.NONE:
			return "Nothing is slow: a frame takes %.0f ms" % of.x
		FrameSplit.Slow.TICK:
			return "THE GAME'S OWN WORK IS SLOW: the simulation, %.0f of a frame's %.0f ms" % [tick_ms, of.x]
		FrameSplit.Slow.GAME:
			var who: String = "THE GAME'S OWN WORK OR THE RENDERER" if render_apart else "THE GAME'S OWN WORK"
			return "%s IS SLOW: %.0f of a frame's %.0f ms" % [who, of.y, of.x]
		FrameSplit.Slow.BOTH:
			return "BOTH ARE SLOW: the game's own work %.0f, drawing %.0f of a frame's %.0f ms" % [of.y, of.z, of.x]
	return "THE GRAPHICS ARE SLOW (or the display): %.0f of a frame's %.0f ms" % [of.x - of.y, of.x]


## What `sweep` found: the whole picture's frame, then each part's with that part off (`view`'s words).
static func sweep_lines(sweep: PerfSweep, view: DevView) -> PackedStringArray:
	var out := PackedStringArray(["With a part switched off; ms    frame    busy"])
	for at in sweep.frame_ms.size():
		var id: StringName = sweep.stages[at]
		var word: String = view.part_label(id) if view.has_part(id) else String(id)
		out.append("  %-26s %7.2f %7.2f" % [word, sweep.frame_ms[at], sweep.busy_ms[at]])
	return out


static func _part_word(part: StringName) -> String:
	match part:
		&"frame":
			return "whole frame"
		&"busy":
			return "main thread busy"
		&"waiting":
			return "waiting (GPU, display)"
	return "- %s" % part


static func _on(yes: bool) -> String:
	return "on" if yes else "off"
