extends "res://tests/support/suite.gd"
## The performance overlay (hud/menus/dev/perf_overlay.gd): hidden until F3, its number keys switch
## the developer's view's parts in order only while shown, Backspace switches every one back on, and
## its readout has every number it shows.

const PerfOverlay := preload("res://hud/menus/dev/perf_overlay.gd")
const FrameSplit := preload("res://hud/menus/dev/frame_split.gd")


func _overlay(view: DevView) -> PerfOverlay:
	var overlay := PerfOverlay.new()
	overlay.view = view
	root.add_child(overlay)
	own(overlay)
	return overlay


func _view() -> DevView:
	var view := DevView.new()
	for id: StringName in [&"light", &"motes", &"hud"]:
		view.add_part(id, String(id).capitalize(), func(_on: bool) -> void: pass)
	view.add_measure(&"sim", "Sim", func(_clock: Callable) -> void: pass, func() -> int: return 0)
	return view


func test_hidden_until_f3_and_its_keys_are_the_games_meanwhile() -> void:
	var view := _view()
	var overlay := _overlay(view)
	check(not overlay.visible, "hidden at first")
	check(not overlay.press(KEY_1), "1 is the game's while hidden")
	check(view.is_on(&"light"), "and switches nothing")
	check(overlay.press(KEY_F3), "F3 is the overlay's")
	check(overlay.visible, "shown")
	check(overlay.press(KEY_F3), "F3 again")
	check(not overlay.visible, "hidden again")


func test_number_keys_switch_the_parts_in_order() -> void:
	var view := _view()
	var overlay := _overlay(view)
	overlay.set_shown(true)
	check(overlay.press(KEY_2), "2 is a part's")
	check(not view.is_on(&"motes"), "the second part off")
	check(overlay.press(KEY_KP_3), "the keypad's 3 too")
	check(not view.is_on(&"hud"), "the third part off")
	check(not overlay.press(KEY_9), "no ninth part: the key is left to the game")
	check(overlay.press(KEY_BACKSPACE), "Backspace is the overlay's")
	check(view.parts_off().is_empty(), "every part on again")
	overlay.press(KEY_1)
	overlay.set_shown(false)
	check(not view.is_on(&"light"), "hiding the overlay leaves the parts as they are")
	view.all_on()


func test_the_readout_has_every_number() -> void:
	var overlay := _overlay(_view())
	overlay.set_shown(true)
	overlay.read_window()
	for key: StringName in [&"fps", &"frame_ms", &"worst_ms", &"process_ms", &"render_cpu_ms", &"gpu_ms", &"draw_calls", &"primitives", &"canvas_items", &"nodes", &"video_mb", &"sim"]:
		check(overlay.readout.has(key), "the readout has %s" % key)
	var text: String = (overlay.get_node("Root").get_child(1) as Label).text
	check(text.contains("1  on   Light"), "the first part's line: %s" % text)
	check(text.contains("sim "), "the measure's time")


func test_the_frame_graph_keeps_each_frames_ms_and_ticks() -> void:
	var overlay := _overlay(_view())
	overlay.set_shown(true)
	var graph: Control = overlay.get_node("Root/FrameGraph")
	check(graph != null, "the graph is under the readout")
	graph.call(&"clear")
	graph.call(&"add", 16.7, 1)
	graph.call(&"add", 33.0, 2)
	graph.call(&"add", 8.0, 0)
	graph.call(&"add", 50.0, 5)
	check_equal(int(graph.get(&"held")), 4, "four frames held")
	check_equal(float(graph.call(&"share", 1)), 0.25, "a quarter ran one tick")
	check_equal(float(graph.call(&"share", 3)), 0.25, "and a quarter three or more")
	for i in 200:
		graph.call(&"add", 16.7, 1)
	check_equal(int(graph.get(&"held")), 120, "it keeps the last 120 frames")
	check_equal(float(graph.call(&"share", 1)), 1.0, "every one of them one tick")
	overlay.read_window()
	for key: StringName in [&"steps_0", &"steps_1", &"steps_2", &"steps_3"]:
		check(overlay.readout.has(key), "the readout has %s" % key)
	var text: String = (overlay.get_node("Root").get_child(1) as Label).text
	check(text.contains("ticks a frame 0: "), "the readout's ticks line: %s" % text)


func test_f4_switches_bodies_drawn_between_ticks_while_shown() -> void:
	var overlay := _overlay(_view())
	DrawnPlaces.between = true
	check(not overlay.press(KEY_F4), "F4 is the game's while hidden")
	check(DrawnPlaces.between, "and switches nothing")
	overlay.set_shown(true)
	check(overlay.press(KEY_F4), "F4 is the overlay's while shown")
	check(not DrawnPlaces.between, "bodies drawn at their last tick")
	var caption: String = String(overlay.get_node("Root/FrameGraph").get(&"caption"))
	check(caption.contains("F4  OFF  bodies drawn between ticks"), "the graph's caption says so: %s" % caption)
	check(overlay.press(KEY_F4), "F4 again")
	check(DrawnPlaces.between, "between ticks again")


func test_a_frame_is_split_into_ticks_scripts_drawing_and_waiting() -> void:
	var split := FrameSplit.new()
	# A frame seen from its middle is not counted; then three whole ones, the last still open.
	split.draw_end(500)
	for at in 4:
		var began: int = 1000 + at * 20000
		if at != 1:
			# The second frame runs no tick: it begins with its scripts.
			split.ticks_begin(began)
			split.ticks_begin(began + 1000)
		split.scripts_begin(began + (0 if at == 1 else 2000))
		split.draw_begin(began + 7000)
		split.draw_end(began + 10000)
	check_equal(split.held, 3, "three whole frames")
	check_equal(Array(split.sorted(&"frame")), [20.0, 20.0, 20.0], "each 20 ms long")
	check_equal(Array(split.sorted(&"ticks")), [0.0, 2.0, 2.0], "one without a tick")
	check_equal(Array(split.sorted(&"scripts")), [5.0, 5.0, 7.0], "the scripts to the drawing")
	check_equal(Array(split.sorted(&"drawing")), [3.0, 3.0, 3.0], "the drawing")
	check_equal(Array(split.sorted(&"waiting")), [10.0, 10.0, 10.0], "and the rest waits")
	check_equal(Array(split.spread()), [0, 0, 3, 0, 0, 0], "each under 26 ms")
	check_equal(split.hitches(), 0, "none a hitch")


func test_f6_measures_each_part_and_f7_copies_the_report() -> void:
	var view := _view()
	var overlay := _overlay(view)
	var copied: Array[String] = []
	overlay.copy_to = func(text: String) -> void: copied.append(text)
	overlay.settings = SettingsFile.new("user://test_perf_report.cfg")
	check(not overlay.press(KEY_F6), "F6 is the game's while hidden")
	overlay.set_shown(true)
	check(overlay.press(KEY_F6), "F6 measures")
	var seen: Array[StringName] = []
	check(not overlay.copy_report(), "nothing read yet, nothing to copy")
	for i in 400:
		_whole_frame(overlay, i)
		overlay.call(&"_step_measure", 0.05)
		for id in view.parts_off():
			if not seen.has(id):
				seen.append(id)
		check(view.parts_off().size() <= 1, "one part off at a time")
		if i == 100:
			check(overlay.is_measuring(), "measuring still")
			check((overlay.get_node("Root/Report") as Label).text.begins_with("Measuring"), "and it says so")
			check(not overlay.copy_report(), "nothing to copy yet")
	check(not overlay.is_measuring(), "done")
	check_equal(seen, view.parts(), "each part was off in turn")
	check(view.parts_off().is_empty(), "every part on again")
	overlay.read_window()
	check(overlay.press(KEY_F7), "F7 copies")
	check_equal(copied.size(), 1, "once")
	for word: String in ["GPU: ", "Window: ", "Threads ", "native module ", "main thread busy", "waiting (GPU, display)", "Frames by length", "Light", "(everything on, again)"]:
		check(copied[0].contains(word), "the report says %s" % word)


func test_the_report_names_the_parts_switched_off_by_hand() -> void:
	var view := _view()
	var overlay := _overlay(view)
	overlay.settings = SettingsFile.new("user://test_perf_report.cfg")
	overlay.set_shown(true)
	check(not overlay.report_text().contains("SWITCHED OFF"), "none off, no line")
	overlay.press(KEY_2)
	check(overlay.report_text().contains("SWITCHED OFF BY HAND: Motes"), "the part is named")
	view.all_on()


## A whole frame, the `at`-th, fed to the overlay's split.
func _whole_frame(overlay: PerfOverlay, at: int) -> void:
	var split: FrameSplit = overlay.get(&"_split")
	split.scripts_begin(at * 50000)
	split.draw_begin(at * 50000 + 1000)
	split.draw_end(at * 50000 + 2000)


func test_hiding_the_overlay_ends_a_measure() -> void:
	var view := _view()
	var overlay := _overlay(view)
	overlay.measure()
	check(overlay.shown, "measuring shows it")
	for i in 120:
		_whole_frame(overlay, i)
		overlay.call(&"_step_measure", 0.05)
	check(not view.parts_off().is_empty(), "a part is off")
	overlay.set_shown(false)
	check(view.parts_off().is_empty(), "every part back on")
	check(not overlay.is_measuring(), "and no measure under way")
