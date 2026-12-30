extends "res://tests/support/suite.gd"
## The line that says a saved run went on in a new map (hud/panels/run_moved_line.gd).

const EventsScript := preload("res://core/events/events.gd")
const LineScript := preload("res://hud/panels/run_moved_line.gd")


func test_it_names_the_place_once_the_loading_screen_is_gone() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var line := own(LineScript.new()) as LineScript
	root.add_child(line)
	var covered: Array[bool] = [true]
	line.bind(bus, root.get_node("Registry"), func() -> bool: return covered[0])
	bus.run_begun.emit(&"crypt", 1)
	bus.run_moved_on.emit(&"graveyard")
	line._process(1.0)
	check(not line.visible, "not under the loading screen")
	covered[0] = false
	line._process(0.1)
	check(line.visible and line.showing().ends_with("You begin again at The Graveyard."), line.showing())
	line._process(3.0)
	check(line.showing() != "", "long enough to read")
	for _at in 60:
		line._process(0.1)
	check(line.showing() == "" and not line.visible and not line.is_processing(), "then gone")


func test_it_goes_with_the_main_menu() -> void:
	var bus := own(EventsScript.new()) as EventsScript
	var line := own(LineScript.new()) as LineScript
	root.add_child(line)
	line.bind(bus, null, Callable())
	line.say("one")
	line.say("two")
	bus.main_menu_requested.emit(0)
	check(line.showing() == "" and not line.visible, "neither stays over it")
