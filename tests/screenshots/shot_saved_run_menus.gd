extends "res://tests/support/screenshot.gd"
## The menus of a saved run (run saves RS7): the save picker with a run in progress, one that this version cannot go
## on with and an empty slot (`saved_run_card`), the question before hosting from such a slot (`saved_run_host`), the
## pause menu in a run (`pause_in_run`) and its question before the run is given up (`pause_give_up`).

const MenuScript := preload("res://hud/menus/main_menu/main_menu.gd")
const PauseScript := preload("res://hud/menus/pause/pause_menu.gd")
const RunKeeperScript := preload("res://hud/panels/run_keeper.gd")
const PREFIX: String = "user://shot_saved_run_slot_"


func _run(slots: SaveSlots, slot: int) -> void:
	var save: SaveFile = slots.create(slot)
	save.record_run("The Crypt", 4, false)
	save.add_playtime(12000.0)
	var checkpoint := RunCheckpoint.new()
	var start := RunStart.new()
	start.run_id = &"crypt"
	start.run_seed = 5 + slot
	checkpoint.run = start.told_as()
	checkpoint.keep(RunStart.RECORD, start)
	slots.run_of(slot).write(checkpoint.encode())


func take() -> void:
	var slots: SaveSlots = SaveSlots.new(PREFIX)
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	_run(slots, 0)
	_run(slots, 1)
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	var menu := current_scene as MenuScript
	EventBus.of(root).saved_run_asked.connect(func(checkpoint: RunCheckpoint, told: SavedRun) -> void:
		if RunStart.in_checkpoint(checkpoint).run_seed == 5:
			told.problem = ""
			told.place = "The Lost Shore"
			told.rooms = 17
			told.is_world = true
			told.wizards = [KeptWizard.new(), KeptWizard.new(), null, null])
	menu.slots = slots
	menu.picker.slots = slots
	menu._on_play_pressed()
	await settle(20)
	await shot("saved_run_card")
	menu.picker.visible = false
	menu._on_host_pressed()
	menu.picker.cards()[0].pressed.emit()
	await settle(30)
	await shot("saved_run_host")
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	menu.queue_free()
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Flow").call("start_run", 0)
	await settle(30)
	var pause_menu := root.get_node("Hud").call("get_pause_menu") as PauseScript
	pause_menu.run_standing = func() -> int: return RunKeeperScript.Standing.SAVED
	pause_menu._in_run = true
	tap(0, &"pause")
	await settle(20)
	await shot("pause_in_run")
	root.get_node("UIFocus").call("focus", 0, pause_menu.button("GiveUp"))
	tap(0, &"accept")
	await settle(30)
	await shot("pause_give_up")
