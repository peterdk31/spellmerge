extends "res://tests/support/screenshot.gd"
## Screenshots of the pause menu's "Simulation thread (experimental)" line (perf plan T4-11j; the
## owner's Q5 of 2026-12-02: in the menu from the start, marked experimental), the last row of the
## Settings page's Performance tab, focused, over a crypt run on one thread:
##
## - `settings_sim_thread_off`: "Simulation thread (experimental): Off", the default.
## - `settings_sim_thread_next_start`: flipped on with A, "On (next start)": saved, and taking hold
##   at the next start (the game read the setting as it started).
##
## Each fails if the menu does not fit the view. The choice is put back (Off, saved) after.


func take() -> void:
	if not need(["PlayerInput", "Flow", "Hud", "UIFocus"]):
		return
	settle_frames = 30
	var input: Node = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	var hud: Node = root.get_node("Hud")
	var ui_focus: Node = root.get_node("UIFocus")
	input.call("add_virtual_device", 0)
	flow.call("start_run", 0)
	await settle()
	tap(0, &"pause")
	await settle()
	var menu: Control = hud.call("get_pause_menu") as Control
	if not menu.call("is_open"):
		fail("the pause menu did not open")
		return
	if menu.call("button", "SimThread") == null:
		fail("no Simulation thread row: this build has no threads")
		return
	ui_focus.call("focus", 0, menu.call("button", "Settings"))
	tap(0, &"accept")
	await settle()
	tap(0, &"page_next")
	await settle()
	ui_focus.call("focus", 0, menu.call("button", "SimThread"))
	await settle()
	if not await _shot_fitting(menu, "settings_sim_thread_off"):
		return
	tap(0, &"accept")
	await settle()
	if not await _shot_fitting(menu, "settings_sim_thread_next_start"):
		return
	# Put back as it was.
	tap(0, &"accept")
	await settle()
	tap(0, &"pause")
	await settle()


## The screen saved as `shot_name`, if the menu fits the view (it fails otherwise).
func _shot_fitting(menu: Control, shot_name: String) -> bool:
	await settle()
	var box: Rect2 = menu.get_global_rect()
	if box.position.y < 0.0 or box.end.y > SCREEN.y or box.position.x < 0.0 or box.end.x > SCREEN.x:
		fail("%s: the menu (%s) does not fit the %s view" % [shot_name, box, SCREEN])
		return false
	await shot(shot_name)
	return true
