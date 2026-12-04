extends "res://tests/support/screenshot.gd"
## Screenshots of the intro (living staffs H6) with four players (the widest spread down the shaft): the wizard walking in, the
## drops ("Oops. Oops. Oops."), the fall down the shaft, the thud, and the staffs looking up the
## shaft, the dark falling and its last frame in the dark (hub awakening HA8). The intro is put at each moment by hand (its time, then a zero step), so the shots do
## not depend on the frame rate.


const TickScript := preload("res://core/sim/tick.gd")
const SAVE_PATH: String = "user://shot_intro_save.cfg"
const MOMENTS: Array = [[1.5, "intro_walk_in"], [5.0, "intro_oops"], [6.6, "intro_fall"], [7.9, "intro_thud"], [11.0, "intro_obviously"], [12.6, "intro_home_is_up_there"], [13.4, "intro_dark_falling"], [14.85, "intro_last_frame_dark"]]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events"]):
		return
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	DirAccess.remove_absolute(SAVE_PATH)
	flow.set("save", SaveFile.new(SAVE_PATH))
	flow.set("intro_enabled", true)
	for index in 4:
		input.call("add_virtual_device", index)
	EventBus.of(root).emit_signal("play_requested", 0)
	var intro: Node = flow.get("intro") as Node
	if intro == null:
		fail("the intro did not start")
		return
	# Hold it still between shots: the Tick steps Flow, and its intro with it.
	(root.get_node("Tick") as TickScript).set_ticking(flow, false)
	for moment: Array in MOMENTS:
		intro.set("time", float(moment[0]))
		intro.call("step", 0.0)
		await shot(String(moment[1]))
	(root.get_node("Tick") as TickScript).set_ticking(flow, true)
	DirAccess.remove_absolute(SAVE_PATH)
