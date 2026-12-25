class_name DevView
extends RefCounted
## The developer's view of what a frame costs (the owner, 2026-12-14: "Why is it running so bad
## performance wise?"): whole parts of the picture switched off and on, and the measures the areas
## time their frame's work by. One for the game (`DevView.main()`); the HUD's
## performance overlay (hud/menus/dev/perf_overlay.gd, F3) and the benchmark's `--off=`
## (bench/play_frames_runner.gd) work it. Nothing in normal play does.
##
## - **Parts** (`add_part`): an area names a part of what it draws (an id, a label) and how to switch
##   it (`apply(on: bool)`). While a part is off its `apply(false)` runs again before every frame is
##   drawn (`RenderingServer.frame_pre_draw`), after every script's process, so a node made since,
##   or shown again by its own code, is off for that frame too. Switched on, `apply(true)` puts back
##   what it took (`hide` and `show_again` mark the nodes it hid).
## - **Measures** (`add_measure`): an area names a measure of its frame's work (an id, a label), how
##   to start timing it with a clock (`start(clock: Callable)`, microseconds) and how to read it
##   (`read() -> int`: microseconds summed since started). The overlay starts them as it is shown.
##
## **View only** (core/sim/README.md, "The line"): a part is a look, never a body or a rule, and
## switching it changes nothing the simulation reads; a measure only reads a clock it is handed.
## The determinism tests never see one (`tests/core/test_dev_view.gd`).

## The game's one (`main`); a test makes its own.
static var _main: DevView = null

## A part was switched (`on`: drawn).
signal part_changed(id: StringName, on: bool)

## On a node a part hid (`hide`): the parts holding it hidden (it was shown before the first); shown
## again as the last of them comes back, so two parts over one node (motes and the whole spectacle)
## never show it while either is off.
const HIDDEN_META: StringName = &"dev_view_hidden"

var _part_ids: Array[StringName] = []
var _part_labels: Dictionary[StringName, String] = {}
var _part_apply: Dictionary[StringName, Callable] = {}
var _off: Dictionary[StringName, bool] = {}
var _measure_ids: Array[StringName] = []
var _measure_labels: Dictionary[StringName, String] = {}
var _measure_start: Dictionary[StringName, Callable] = {}
var _measure_read: Dictionary[StringName, Callable] = {}
var _measure_stop: Dictionary[StringName, Callable] = {}
## Whether `reapply` is connected to the frame's pre-draw (while a part is off).
var _hooked: bool = false


## The game's developer's view, made on first ask.
static func main() -> DevView:
	if _main == null:
		_main = DevView.new()
	return _main


## Name part `id` (`label` for the overlay), switched by `apply(on: bool)`. A part named again (a
## new Feel, a test's) takes the new `apply`, and is applied off at once if it is off.
func add_part(id: StringName, label: String, apply: Callable) -> void:
	if not _part_apply.has(id):
		_part_ids.append(id)
	_part_labels[id] = label
	_part_apply[id] = apply
	if _off.has(id):
		_call(id, false)


## The parts in the order they were named.
func parts() -> Array[StringName]:
	return _part_ids.duplicate()


func has_part(id: StringName) -> bool:
	return _part_apply.has(id)


func part_label(id: StringName) -> String:
	return _part_labels.get(id, String(id))


## Whether part `id` is drawn (an unknown part is).
func is_on(id: StringName) -> bool:
	return not _off.has(id)


## Switch part `id` on or off. False for a part never named.
func set_on(id: StringName, on: bool) -> bool:
	if not _part_apply.has(id):
		return false
	if on == is_on(id):
		return true
	if on:
		_off.erase(id)
	else:
		_off[id] = true
	_call(id, on)
	_hook(not _off.is_empty())
	part_changed.emit(id, on)
	return true


func toggle(id: StringName) -> bool:
	return set_on(id, not is_on(id))


## Every part drawn again.
func all_on() -> void:
	for id: StringName in _off.keys():
		set_on(id, true)


## The parts switched off.
func parts_off() -> Array[StringName]:
	var out: Array[StringName] = []
	for id in _part_ids:
		if _off.has(id):
			out.append(id)
	return out


## Every part that is off made off again (before each frame is drawn, while one is). A dev tool's
## work: it runs only while a part is off, never in normal play.
func reapply() -> void:
	for id in _part_ids:
		if _off.has(id):
			_call(id, false)


## Name measure `id` (`label` for the overlay): `start(clock)` starts it, `read()` its microseconds,
## `stop()` (if valid) stops it, so nothing is timed once the overlay is hidden.
func add_measure(id: StringName, label: String, start: Callable, read: Callable, stop: Callable = Callable()) -> void:
	if not _measure_read.has(id):
		_measure_ids.append(id)
	_measure_labels[id] = label
	_measure_start[id] = start
	_measure_read[id] = read
	_measure_stop[id] = stop


func measures() -> Array[StringName]:
	return _measure_ids.duplicate()


func measure_label(id: StringName) -> String:
	return _measure_labels.get(id, String(id))


## Start every measure with `clock` (microseconds).
func start_measures(clock: Callable) -> void:
	for id in _measure_ids:
		var start: Callable = _measure_start[id]
		if start.is_valid():
			start.call(clock)


## Stop every measure (the overlay hidden): the areas read no clock again.
func stop_measures() -> void:
	for id in _measure_ids:
		var stop: Callable = _measure_stop[id]
		if stop.is_valid():
			stop.call()


## Measure `id`'s microseconds since it was started (0 for one gone or never started).
func read_measure(id: StringName) -> int:
	var read: Callable = _measure_read.get(id, Callable())
	return int(read.call()) if read.is_valid() else 0


## Hide `item` for part `id`, marking it so `show_again` shows it (an item hidden by its own code,
## and by no part, is left alone).
static func hide(item: CanvasItem, id: StringName) -> void:
	if item == null or not is_instance_valid(item):
		return
	if item.has_meta(HIDDEN_META):
		var holders: PackedStringArray = item.get_meta(HIDDEN_META)
		if not holders.has(String(id)):
			holders.append(String(id))
			item.set_meta(HIDDEN_META, holders)
		item.visible = false
		return
	if not item.visible:
		return
	item.set_meta(HIDDEN_META, PackedStringArray([String(id)]))
	item.visible = false


## Part `id` lets `item` go: shown again once no part holds it hidden.
static func show_again(item: CanvasItem, id: StringName) -> void:
	if item == null or not is_instance_valid(item) or not item.has_meta(HIDDEN_META):
		return
	var holders: PackedStringArray = item.get_meta(HIDDEN_META)
	var at: int = holders.find(String(id))
	if at < 0:
		return
	holders.remove_at(at)
	if holders.is_empty():
		item.remove_meta(HIDDEN_META)
		item.visible = true
	else:
		item.set_meta(HIDDEN_META, holders)


func _call(id: StringName, on: bool) -> void:
	var apply: Callable = _part_apply.get(id, Callable())
	if apply.is_valid():
		apply.call(on)


func _hook(on: bool) -> void:
	if on == _hooked:
		return
	_hooked = on
	if on:
		RenderingServer.frame_pre_draw.connect(reapply)
	else:
		RenderingServer.frame_pre_draw.disconnect(reapply)
