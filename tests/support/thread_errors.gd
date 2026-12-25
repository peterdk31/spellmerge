extends Logger
## The engine's errors while the tick steps on its own thread (perf plan T4-11c: the guard,
## tests/core/test_tick_thread_guard.gd), counted by what made them, as bench/error_log.gd collects
## a run's lines.
##
## Godot refuses a call of a node in the tree from another thread than the main one, with an error
## (core/sim/tick_thread.gd, "The engine's checks"). Each is counted in `refused` under the engine's
## function and the script's function that called it:
##
##     emit_signalp < inventory.gd:_say_bag
##
## Every other error logged meanwhile (a script error that follows from a refused call; one on the
## main thread, of a view shown a game gone wrong) is counted in `others`, under where it was logged
## and its text. Warnings are not counted. An error logged with no script's function to name (no
## backtrace) is counted in `nameless`.
##
## It is called on the thread that logs, so its counts are behind a lock; read them with the game
## between ticks.

## What marks the engine's refusal of a node's call from the wrong thread (scene/main/node.h's
## guards; canvas_item.cpp's `item_rect_changed`).
const REFUSALS: PackedStringArray = ["caller thread can't call", "can only be accessed from"]

## The calls refused on the tick's thread, by "engine function < script.gd:function".
var refused: Dictionary[String, int] = {}
## Every other error, by "where: text" (" (main thread)" after one not logged on the tick's thread).
var others: Dictionary[String, int] = {}
## One whole script backtrace a key of `refused`, the first seen (for whoever moves the call).
var traces: Dictionary[String, String] = {}
## Errors with no script function to name.
var nameless: int = 0

var _lock: Mutex = Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text: String = rationale if not rationale.is_empty() else code
	var on_thread: bool = TickThread.in_steps()
	var trace: ScriptBacktrace = null
	for backtrace: ScriptBacktrace in script_backtraces:
		if backtrace.get_frame_count() > 0:
			trace = backtrace
			break
	var refusal: bool = false
	for mark: String in REFUSALS:
		refusal = refusal or text.contains(mark)
	_lock.lock()
	if refusal and on_thread and trace != null:
		var key: String = "%s < %s:%s" % [function, trace.get_frame_file(0).get_file(), trace.get_frame_function(0)]
		refused[key] = int(refused.get(key, 0)) + 1
		if not traces.has(key):
			traces[key] = trace.format()
	else:
		if trace == null:
			nameless += 1
		var where: String = "%s:%s" % [file.get_file(), function]
		if trace != null and not file.begins_with("res://"):
			where = "%s < %s:%s" % [function, trace.get_frame_file(0).get_file(), trace.get_frame_function(0)]
		# The text without its node's path (an auto name differs from run to run).
		var said: String = text.get_slice(": ", 1) if text.begins_with("/root/") else text
		var other: String = "%s: %s%s" % [where, said.left(90), "" if on_thread else " (main thread)"]
		others[other] = int(others.get(other, 0)) + 1
	_lock.unlock()


## How many errors were counted in all.
func total() -> int:
	var n: int = 0
	_lock.lock()
	for key: String in refused:
		n += refused[key]
	for key: String in others:
		n += others[key]
	_lock.unlock()
	return n


## `refused` by the script that called (its file), most first: [[file, calls], ...].
func refused_by_script() -> Array:
	var by: Dictionary[String, int] = {}
	_lock.lock()
	for key: String in refused:
		var script: String = key.get_slice(" < ", 1).get_slice(":", 0)
		by[script] = int(by.get(script, 0)) + refused[key]
	_lock.unlock()
	var out: Array = []
	for script: String in by:
		out.append([script, by[script]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1] if a[1] != b[1] else a[0] < b[0])
	return out
