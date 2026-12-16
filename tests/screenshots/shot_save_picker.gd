extends "res://tests/support/screenshot.gd"
## Screenshots of the save picker (save slots, the owner's request of 2026-12-04): after Play, one used
## slot and two empty ones (`save_picker`); a hold to delete on the used slot, its bar half filled
## (`save_picker_hold_half`); and the slot after deleting, cross-faded into "New game"
## (`save_picker_after_delete`). Then the main menu's Unlocked save (meta progression MP4b): a fully
## unlocked save's card tagged "Unlocked" (`save_picker_unlocked`) and the question asked before a used
## slot is overwritten (`save_picker_overwrite`). The slots are the shot's own files.

const PickerScript := preload("res://hud/menus/save_picker/save_picker.gd")
const CardScript := preload("res://hud/menus/save_picker/save_slot_card.gd")
const PREFIX: String = "user://shot_save_picker_slot_"


func take() -> void:
	var slots: SaveSlots = SaveSlots.new(PREFIX)
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	var save: SaveFile = slots.create(0)
	for run in 12:
		save.record_run("The Crypt", [2, 4, 3, 5, 1, 3, 4, 2, 5, 3, 2, 4][run], run == 9)
	save.add_playtime(3.0 * 3600.0 + 20.0 * 60.0)
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	var menu: Node = current_scene
	var picker: PickerScript = menu.get("picker") as PickerScript if menu != null else null
	if picker == null:
		fail("the main menu has no save picker")
		return
	menu.set("slots", slots)
	picker.slots = slots
	menu.call("_on_play_pressed")
	if not picker.visible:
		fail("Play did not open the picker")
		return
	await shot("save_picker")
	# A hold on the used slot, stood still at half its time.
	var held: CardScript = picker.cards()[0] as CardScript
	held.grab_focus()
	var press: InputEventKey = InputEventKey.new()
	press.keycode = KEY_DELETE
	press.pressed = true
	picker._unhandled_input(press)
	picker.set_process(false)
	picker.set("_held", PickerScript.HOLD * 0.5)
	held.set_fill(0.5)
	await shot("save_picker_hold_half")
	picker.set_process(true)
	for frame in 120:
		await process_frame
		if not slots.is_used(0) and not held.fading():
			break
	if slots.is_used(0):
		fail("the held slot was not deleted")
		return
	await shot("save_picker_after_delete")
	# Unlocked save: a fully unlocked save in slot 2, then the question over the used slot 1.
	slots.create(0).record_run("The Crypt", 4, false)
	slots.create_unlocked(1, root.get_node_or_null(^"Registry"))
	picker.visible = false
	menu.call("_on_unlocked_pressed")
	if not picker.visible:
		fail("Unlocked save did not open the picker")
		return
	await shot("save_picker_unlocked")
	picker.cards()[0].pressed.emit()
	if not picker.asking():
		fail("a used slot did not ask before it was overwritten")
		return
	for frame in 30:
		await process_frame
	await shot("save_picker_overwrite")
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
