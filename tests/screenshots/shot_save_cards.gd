extends "res://tests/support/screenshot.gd"
## Screenshots of the save picker's cards with the longest texts they can have (`save_cards`), and at the Large text
## size (`save_cards_large`): a run in progress, one this version cannot go on with, and a save of many runs, each
## fully unlocked. Nothing is read or written: the cards are told what to show.

const PickerScript := preload("res://hud/menus/save_picker/save_picker.gd")
const CardScript := preload("res://hud/menus/save_picker/save_slot_card.gd")
const PREFIX: String = "user://shot_save_cards_slot_"
const PLACE: String = "The Wizard's Castle"


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	var menu: Node = current_scene
	var picker: PickerScript = menu.get("picker") as PickerScript if menu != null else null
	if picker == null:
		fail("the main menu has no save picker")
		return
	var slots: SaveSlots = SaveSlots.new(PREFIX)
	menu.set("slots", slots)
	picker.slots = slots
	menu.call("_on_play_pressed")
	(picker.cards()[0] as CardScript).show_summary(_summary(0), _run(""))
	(picker.cards()[1] as CardScript).show_summary(_summary(1), _run("no such run"))
	(picker.cards()[2] as CardScript).show_summary(_summary(2))
	await shot("save_cards")
	UiText.apply(TextSize.LARGE)
	await shot("save_cards_large")
	UiText.apply(TextSize.DEFAULT)


func _summary(slot: int) -> SaveSlotSummary:
	var held := SaveSlotSummary.new()
	held.slot = slot
	held.used = true
	held.unlocked = true
	held.runs = 888
	held.wins = 888
	held.best_place = PLACE
	held.best_rooms = 88
	held.playtime = 888.0 * 3600.0 + 58.0 * 60.0
	held.played_at = 1787875200
	return held


func _run(problem: String) -> SavedRun:
	var run := SavedRun.new()
	run.problem = problem
	run.place = PLACE
	run.rooms = 88
	for seat in run.wizards.size():
		run.wizards[seat] = KeptWizard.new()
	return run
