extends "res://tests/support/suite.gd"
## The developer's view (core/display/dev_view.gd): parts switched off and on by `apply`, again while
## off (`reapply`), the nodes a part hid shown again (and only those), and the measures read.


func test_a_part_switched_off_is_applied_off_and_back_on() -> void:
	var view := DevView.new()
	var calls: Array[bool] = []
	view.add_part(&"light", "Light pass", func(on: bool) -> void: calls.append(on))
	check(view.is_on(&"light"), "a part starts on")
	check(view.set_on(&"light", false), "a named part switches")
	check(not view.is_on(&"light"), "it is off")
	view.reapply()
	check_equal(calls, [false, false] as Array[bool], "off, and off again before a frame")
	view.toggle(&"light")
	check(view.is_on(&"light"), "toggled back on")
	check_equal(calls.back(), true, "applied on")
	check(not view.set_on(&"nothing", false), "an unknown part is refused")
	check(view.is_on(&"nothing"), "and reads as drawn")


func test_every_part_on_again() -> void:
	var view := DevView.new()
	for id: StringName in [&"a", &"b", &"c"]:
		view.add_part(id, String(id), func(_on: bool) -> void: pass)
	view.set_on(&"a", false)
	view.set_on(&"c", false)
	check_equal(view.parts_off(), [&"a", &"c"] as Array[StringName], "the parts off, in order")
	view.all_on()
	check(view.parts_off().is_empty(), "every part drawn again")
	check_equal(view.parts(), [&"a", &"b", &"c"] as Array[StringName], "the parts in the order named")


func test_a_part_named_again_while_off_is_applied_off_at_once() -> void:
	var view := DevView.new()
	view.add_part(&"motes", "Motes", func(_on: bool) -> void: pass)
	view.set_on(&"motes", false)
	var got: Array[bool] = []
	view.add_part(&"motes", "Motes", func(on: bool) -> void: got.append(on))
	check_equal(got, [false] as Array[bool], "a new Feel's part is off as the old one was")
	check_equal(view.parts().size(), 1, "named once")
	view.all_on()


func test_hide_shows_again_only_what_it_hid() -> void:
	var shown := own(Node2D.new()) as Node2D
	var hidden := own(Node2D.new()) as Node2D
	hidden.visible = false
	DevView.hide(shown, &"a")
	DevView.hide(hidden, &"a")
	check(not shown.visible, "a shown item is hidden")
	DevView.show_again(shown, &"a")
	DevView.show_again(hidden, &"a")
	check(shown.visible, "shown again")
	check(not hidden.visible, "an item its own code hid stays hidden")


func test_two_parts_over_one_item_show_it_only_when_both_are_on() -> void:
	var item := own(Node2D.new()) as Node2D
	DevView.hide(item, &"spectacle")
	DevView.hide(item, &"motes")
	DevView.show_again(item, &"motes")
	check(not item.visible, "still hidden while the spectacle is off")
	DevView.show_again(item, &"spectacle")
	check(item.visible, "shown once neither holds it")


func test_a_measure_reads_its_time_from_the_clock_handed() -> void:
	var view := DevView.new()
	var clock_seen: Array[Callable] = []
	var usec: Array[int] = [0]
	var stopped: Array[int] = [0]
	view.add_measure(&"sim", "Sim", func(clock: Callable) -> void: clock_seen.append(clock), func() -> int: return usec[0], func() -> void: stopped[0] += 1)
	var clock := func() -> int: return 7
	view.start_measures(clock)
	check_equal(clock_seen.size(), 1, "started with the clock")
	usec[0] = 1500
	check_equal(view.read_measure(&"sim"), 1500, "read")
	check_equal(view.read_measure(&"gone"), 0, "an unknown measure reads 0")
	check_equal(view.measure_label(&"sim"), "Sim", "its label")
	view.stop_measures()
	check_equal(stopped[0], 1, "stopped")


func test_the_game_names_its_parts_and_measures() -> void:
	var view: DevView = DevView.main()
	for id: StringName in [&"light", &"shadows", &"dark", &"motes", &"mist", &"spectacle", &"cover", &"ground", &"bakes", &"particles", &"marks", &"hud"]:
		check(view.has_part(id), "the game names the part %s" % id)
	check(view.parts().size() <= 13, "every part has a key of the overlay's (1 to 9, 0, -, =, ])")
	for id: StringName in [&"sim", &"feel"]:
		check(view.measures().has(id), "the game names the measure %s" % id)
