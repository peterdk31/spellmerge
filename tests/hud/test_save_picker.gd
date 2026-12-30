extends "res://tests/support/suite.gd"
## The save picker (hud/menus/save_picker/; save slots, the owner's request of 2026-12-04), through the
## main menu: Play opens it with the focus on the first card, the focus wraps through the cards and
## Back, Back (and B / Esc) brings the menu back; an empty slot says "New game" and choosing it makes
## the save, a used one says what it holds; a hold of X or Delete fills the card's bar and deletes the
## slot when full (the card cross-fades into "New game"), letting go early cancels and the bar eases
## back; Host opens the same picker and then asks for the code; Join picks no slot. Unlocked save
## (meta progression MP4b, answer 29) opens it too: an empty slot gets a fully unlocked save and the
## game starts on it; a used one asks first (Keep it, the default, and B / Esc keep it; Overwrite
## overwrites it); the slot's card says "Unlocked".

const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")
const EventsScript := preload("res://core/events/events.gd")
const PickerScript := preload("res://hud/menus/save_picker/save_picker.gd")
const CardScript := preload("res://hud/menus/save_picker/save_slot_card.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const StartScreen := preload("res://tests/support/start_screen.gd")
const SLOTS: String = "user://test_save_picker_slot_"
const STEP: float = 0.05

var _bus: EventsScript
var _menu: Control
var _slots: SaveSlots
## Every intent sent, as [name, arg].
var _sent: Array = []


func before_each() -> void:
	_sent.clear()
	_slots = SaveSlots.new(SLOTS)
	_clean()
	_bus = own(EventsScript.new()) as EventsScript
	_bus.save_slot_chosen.connect(func(slot: int) -> void: _sent.append([&"slot", slot]))
	_bus.hub_requested.connect(func(player: int) -> void: _sent.append([&"hub", player]))
	_bus.online_host_requested.connect(func(player: int) -> void: _sent.append([&"host", player]))
	_menu = MenuScene.instantiate() as Control
	_menu.set("events", _bus)
	_menu.set("slots", _slots)
	_menu.set("registry", _registry())
	root.add_child(own(_menu))
	await process_frame


func after_each() -> void:
	_clean()


func _clean() -> void:
	for slot in SaveSlots.COUNT:
		_slots.delete(slot)


## A registry of one hub entry (as `SaveMeta.everything` reads one).
func _registry() -> Object:
	var entry := MetaEntry.new()
	entry.id = &"full_purse"
	entry.ranks = 2
	var registry := Fixtures.new()
	registry.folders[&"meta"] = [entry]
	return registry


class Fixtures extends RefCounted:
	var folders: Dictionary = {}

	func get_folders() -> Array[StringName]:
		var out: Array[StringName] = []
		out.assign(folders.keys())
		return out

	func get_all(folder: StringName) -> Array[Resource]:
		var out: Array[Resource] = []
		out.assign(folders.get(folder, []))
		return out


func _picker() -> PickerScript:
	return _menu.get("picker") as PickerScript


func _card(slot: int) -> CardScript:
	return _picker().cards()[slot] as CardScript


func _play() -> void:
	(_menu.get_node("%Play") as Button).pressed.emit()


func _focused() -> Control:
	return _menu.get_viewport().gui_get_focus_owner()


func _key(pressed: bool) -> InputEventKey:
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_DELETE
	key.pressed = pressed
	return key


func _pad_x(pressed: bool) -> InputEventJoypadButton:
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_X
	button.pressed = pressed
	return button


## Hold for `seconds` (the picker's and the card's frames stepped by hand).
func _hold_for(seconds: float) -> void:
	var spent: float = 0.0
	while spent < seconds - 0.0001:
		_picker()._process(STEP)
		_card_steps(STEP)
		spent += STEP


func _card_steps(delta: float) -> void:
	for slot in SaveSlots.COUNT:
		_card(slot)._process(delta)


func test_play_opens_the_picker_with_the_focus_on_the_first_slot() -> void:
	_slots.create(0).record_run("The Crypt", 3, false)
	_play()
	check(_picker().visible, "Play opens the picker")
	check(not (_menu.get_node("Lines") as Control).visible, "in the menu's place")
	check(_focused() == _card(0), "the focus on the first slot")
	check(_card(0).text == "" and CardScript.words_of(_slots.summary(0)).begins_with("Slot 1\n1 run · best: The Crypt, 3 rooms\nplayed "), "a used slot says what it holds")
	check_equal(CardScript.words_of(_slots.summary(1)), "Slot 2\nNew game", "an empty one says New game")
	_card(2).grab_focus()
	_picker().pad().step_focus(Vector2i.DOWN, false)
	var back: Button = _focused() as Button
	check_equal(String(back.name), "Back", "down from the last slot is Back")
	_picker().pad().step_focus(Vector2i.DOWN, false)
	check(_focused() == _card(0), "and down from Back the first slot again")
	_picker().pad().step_focus(Vector2i.UP, false)
	check(_focused() == back, "up from the first slot is Back")
	back.pressed.emit()
	check(not _picker().visible and (_menu.get_node("Lines") as Control).visible, "Back brings the menu")
	check(_focused() == _menu.get_node("%Play"), "with the focus on Play")
	_play()
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	_picker()._unhandled_input(cancel)
	check(not _picker().visible, "B / Esc is Back too")
	check(_sent.is_empty(), "nothing was asked of anyone")


func test_an_empty_slot_is_a_new_game_and_a_used_one_continues() -> void:
	_play()
	_card(1).pressed.emit()
	check(_slots.is_used(1), "New game made the save")
	check(_slots.open(1).is_new(), "a new save: the intro will play")
	check(not _picker().visible, "the picker closes")
	check_equal(_sent, [[&"slot", 1]], "the slot is chosen, and nobody is in the hub yet")
	check(StartScreen.start(_menu), "the start screen comes for a new game too")
	check_equal(_sent, [[&"slot", 1], [&"hub", 0]], "then everyone goes to the hub")
	_slots.open(1).set_flag(&"intro_seen")
	_sent.clear()
	_play()
	_card(1).pressed.emit()
	check(_slots.open(1).has_flag(&"intro_seen"), "a used slot continues (nothing is wiped)")
	check(StartScreen.start(_menu), "the start screen every time")
	check_equal(_sent, [[&"slot", 1], [&"hub", 0]], "and is chosen")


func test_holding_delete_fills_the_bar_and_deletes_the_slot() -> void:
	_slots.create(0)
	_play()
	_picker()._unhandled_input(_key(true))
	_hold_for(0.5)
	check(is_equal_approx(_card(0).shown_fill(), 0.5), "half held, the bar is half full (%.2f)" % _card(0).shown_fill())
	check(_slots.is_used(0), "nothing is deleted yet")
	_hold_for(0.5)
	check(not _slots.is_used(0), "held for a second, the slot is deleted")
	check(_card(0).fading(), "the card cross-fades")
	var faded: float = 0.0
	while _card(0).fading() and faded < 2.0:
		_card_steps(STEP)
		faded += STEP
	check(faded > STEP, "over more than a frame (Smooth)")
	check_equal(CardScript.words_of(_card(0).summary), "Slot 1\nNew game", "into New game")
	check_equal(_card(0).shown_fill(), 0.0, "the bar gone")
	_picker()._unhandled_input(_key(false))
	check(_sent.is_empty(), "deleting chooses nothing")


func test_letting_go_early_cancels_and_the_bar_eases_back() -> void:
	_slots.create(2)
	_play()
	_card(2).grab_focus()
	_picker()._unhandled_input(_pad_x(true))
	_hold_for(0.6)
	_picker()._unhandled_input(_pad_x(false))
	_hold_for(1.0)
	check(_slots.is_used(2), "let go early, the slot is kept")
	_picker()._unhandled_input(_pad_x(true))
	_hold_for(0.4)
	_picker()._unhandled_input(_pad_x(false))
	var before: float = _card(2).shown_fill()
	_card_steps(STEP)
	var after: float = _card(2).shown_fill()
	check(after < before and after > 0.0, "the bar eases back, not in one jump (%.2f, then %.2f)" % [before, after])
	_hold_for(1.0)
	check_equal(_card(2).shown_fill(), 0.0, "and empties")
	check(_slots.is_used(2), "still kept")
	_picker()._unhandled_input(_key(true))
	_hold_for(0.5)
	_card(1).grab_focus()
	_hold_for(1.0)
	check(_slots.is_used(2), "the focus moving away cancels too")
	_picker()._unhandled_input(_key(false))


func test_an_empty_slot_has_nothing_to_delete() -> void:
	var sounds: Array[StringName] = []
	_bus.ui_sound_requested.connect(func(id: StringName) -> void: sounds.append(id))
	_play()
	sounds.clear()
	_picker()._unhandled_input(_key(true))
	_hold_for(1.2)
	check_equal(_card(0).shown_fill(), 0.0, "no bar")
	check_equal(sounds, [UiSounds.DENY], "a refusal's sound")


func test_the_host_picks_a_slot_and_a_joiner_none() -> void:
	(_menu.get_node("%Host") as Button).pressed.emit()
	check(_picker().visible, "Host opens the same picker")
	check(_sent.is_empty(), "no code is asked for before a slot")
	_card(2).pressed.emit()
	check_equal(_sent, [[&"slot", 2], [&"host", 0]], "the host's slot is chosen, then the code asked for")
	check(_slots.is_used(2), "the host's new game is made")
	check((_menu.get_node("%Online") as Control).visible, "the online box opens")
	(_menu.get_node("%Cancel") as Button).pressed.emit()
	_sent.clear()
	(_menu.get_node("%Join") as Button).pressed.emit()
	check_equal(_sent, [[&"slot", SaveSlots.NONE]], "Join picks no save: the joiner plays in the host's game")
	check(not _picker().visible, "and shows no picker")


func test_a_hitch_or_the_window_losing_the_focus_never_deletes_at_once() -> void:
	_slots.create(0)
	_play()
	_picker()._unhandled_input(_key(true))
	_picker()._process(5.0)
	check(_slots.is_used(0), "one long frame adds at most MAX_FRAME")
	_picker()._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_hold_for(1.5)
	check(_slots.is_used(0), "the window losing the focus cancels the hold")
	_picker()._unhandled_input(_key(false))
	_picker()._unhandled_input(_pad_x(true))
	_picker()._on_joy_connection_changed(0, false)
	_hold_for(1.5)
	check(_slots.is_used(0), "a gamepad going cancels it too")


func _unlocked_save() -> void:
	(_menu.get_node("%Unlocked") as Button).pressed.emit()


func test_unlocked_save_makes_an_empty_slot_fully_unlocked_and_starts_the_game() -> void:
	_unlocked_save()
	check(_picker().visible, "Unlocked save opens the picker")
	check(_focused() == _card(0), "the focus on the first slot")
	_card(1).pressed.emit()
	check(not _picker().asking(), "an empty slot asks nothing")
	var save: SaveFile = _slots.open(1)
	check_equal([save.meta().runedust, save.meta().rank_of(&"full_purse")], [SaveMeta.UNLOCKED_RUNEDUST, 2], "a fully unlocked save of the registry")
	check(save.has_flag(SaveSlots.INTRO_SEEN), "the intro seen")
	check(StartScreen.start(_menu), "the start screen")
	check_equal(_sent, [[&"slot", 1], [&"hub", 0]], "the slot is chosen, then the game starts")
	check(CardScript.words_of(_slots.summary(1)).begins_with("Slot 2 · Unlocked\n"), "its card says so")
	_sent.clear()
	_play()
	_card(1).pressed.emit()
	check(_slots.open(1).has_flag(SaveSlots.UNLOCKED), "Play continues it as any save")
	check(StartScreen.start(_menu), "the start screen")
	check_equal(_sent, [[&"slot", 1], [&"hub", 0]], "chosen")


func test_a_used_slot_asks_before_it_is_overwritten() -> void:
	_slots.create(0).record_run("The Crypt", 3, false)
	_unlocked_save()
	_card(0).pressed.emit()
	check(_picker().asking(), "a used slot asks first")
	check_equal(String(_focused().name), "Keep", "the focus on Keep it")
	check(_sent.is_empty() and _slots.open(0).runs() == 1, "nothing chosen or written yet")
	(_focused() as Button).pressed.emit()
	check(not _picker().asking() and _picker().visible, "Keep it: back to the cards")
	check(_focused() == _card(0), "the focus on the slot asked about")
	check_equal(_slots.open(0).runs(), 1, "the save kept")
	_card(0).pressed.emit()
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	_picker()._unhandled_input(cancel)
	check(not _picker().asking() and _picker().visible, "B / Esc keeps it too, the picker stays")
	check_equal(_slots.open(0).runs(), 1, "the save still kept")
	_card(0).pressed.emit()
	(_picker().find_child("Overwrite", true, false) as Button).pressed.emit()
	var save: SaveFile = _slots.open(0)
	check_equal([save.runs(), save.meta().runedust], [0, SaveMeta.UNLOCKED_RUNEDUST], "Overwrite: a fully unlocked save in its place")
	check(StartScreen.start(_menu), "the start screen")
	check_equal(_sent, [[&"slot", 0], [&"hub", 0]], "and the game starts on it")


func test_back_from_unlocked_save_brings_the_focus_back_to_it() -> void:
	_unlocked_save()
	(_picker().find_child("Back", true, false) as Button).pressed.emit()
	check(_focused() == _menu.get_node("%Unlocked"), "the focus on Unlocked save")
	_slots.create(2)
	_play()
	_card(2).pressed.emit()
	check(not _picker().asking(), "Play's picker never asks: a used slot continues")


func test_a_save_that_cannot_be_made_is_refused_and_nothing_is_chosen() -> void:
	var sounds: Array[StringName] = []
	_bus.ui_sound_requested.connect(func(id: StringName) -> void: sounds.append(id))
	_slots.create(0)
	_menu.call("_on_unlocked_pressed")
	_picker().open("Choose a slot", func(_slot: int) -> bool: return false)
	_card(1).pressed.emit()
	check(sounds.has(UiSounds.DENY) and _sent.is_empty(), "an empty slot: refused, nothing chosen")
	check(_picker().visible, "the picker stays")
	_card(0).pressed.emit()
	_picker()._unhandled_input(_key(true))
	_picker()._process(2.0)
	_picker()._unhandled_input(_key(false))
	check(_slots.is_used(0), "Delete while asking deletes nothing")
	(_picker().find_child("Overwrite", true, false) as Button).pressed.emit()
	check(_sent.is_empty() and not _picker().asking(), "a used slot: refused after the question, nothing chosen")
	check(_focused() == _card(0), "the focus back on its card")
	_card(0).pressed.emit()
	_picker().open("Choose a save")
	check(not _picker().asking() and _card(0).is_visible_in_tree(), "opened again, the question is gone")


func test_a_fresh_push_wraps_and_a_held_repeat_stops_at_the_end() -> void:
	_play()
	var pad: Node = _picker().pad()
	check(not pad.step_focus(Vector2i.UP, true), "a held repeat up from the first slot stops")
	check(_focused() == _card(0), "and the focus stays")
	check(pad.step_focus(Vector2i.UP, false), "a fresh push wraps")
	check_equal(String(_focused().name), "Back", "to Back")
	check(not pad.step_focus(Vector2i.DOWN, true), "a held repeat down from Back stops")
	pad.step_focus(Vector2i.DOWN, false)
	check(_focused() == _card(0), "a fresh push down wraps to the first slot")


func test_the_stepper_holds_a_direction_and_repeats() -> void:
	_play()
	var pad: Node = _picker().pad()
	Input.action_press(&"ui_down")
	pad.advance(0.016)
	check(_focused() == _card(1), "the push steps once at once")
	pad.advance(0.1)
	check(_focused() == _card(1), "and not again before the repeat delay")
	pad.advance(0.3)
	check(_focused() == _card(2), "then repeats while held")
	for i in 40:
		pad.advance(0.1)
	check_equal(String(_focused().name), "Back", "a held push ends on Back and does not wrap")
	Input.action_release(&"ui_down")
	pad.advance(0.016)


func test_the_prompts_say_choose_back_and_delete_on_a_used_slot() -> void:
	_slots.create(0).record_run("The Crypt", 3, false)
	_play()
	var words: Callable = func() -> Array:
		var made: Array = []
		for entry: Dictionary in _picker().prompts():
			made.append(String(entry.get(&"lead", "")))
		return made
	var shown: Array = words.call()
	check(shown.has("Enter: Choose") and shown.has("Esc: Back") and shown.has("Hold Delete: Delete"), "the keyboard's words on a used slot (%s)" % [shown])
	_card(1).grab_focus()
	shown = words.call()
	check(not shown.has("Hold Delete: Delete"), "no delete prompt on an empty slot (%s)" % [shown])


func test_the_question_is_stepped_left_and_right_and_wraps() -> void:
	_slots.create(0).record_run("The Crypt", 3, false)
	_menu.call("_on_unlocked_pressed")
	_card(0).pressed.emit()
	check(_picker().asking(), "the question is asked")
	check_equal(String(_focused().name), "Keep", "on Keep it")
	_picker().pad().step_focus(Vector2i.RIGHT, false)
	check_equal(String(_focused().name), "Overwrite", "a fresh push right wraps to Overwrite")
	check(not _picker().pad().step_focus(Vector2i.LEFT, true), "a held repeat left from the first stops")


## A slot with a run in progress `file` in it, as the menu is told of it: `problem` why it cannot go on.
func _save_with_run(slot: int, problem: String = "") -> void:
	_slots.create(slot).record_run("The Crypt", 3, false)
	var checkpoint := RunCheckpoint.new()
	var start := RunStart.new()
	start.run_id = &"crypt"
	start.run_seed = 7
	checkpoint.run = start.told_as()
	checkpoint.keep(RunStart.RECORD, start)
	check(_slots.run_of(slot).write(checkpoint.encode()), "a run in slot %d" % (slot + 1))
	_bus.saved_run_asked.connect(func(_asked: RunCheckpoint, told: SavedRun) -> void:
		told.problem = problem
		told.place = "The Vaults"
		told.rooms = 7
		told.is_world = true
		told.wizards[0] = KeptWizard.new()
		told.wizards[2] = KeptWizard.new())


func test_a_card_says_where_its_run_goes_on() -> void:
	_save_with_run(0)
	_play()
	var words: String = CardScript.words_of(_card(0).summary, _card(0).saved)
	check(words.begins_with("Slot 1 · Continue: The Vaults, room 7\nWorld run · 2 players · played "), words)
	check(_card(1).saved == null, "the empty slot has none")
	var prompts: Array[Dictionary] = _picker().prompts()
	check(str(prompts).contains("Delete the save and its run"), "the hold says what goes: %s" % [prompts])


func test_a_card_says_that_its_run_cannot_go_on() -> void:
	_save_with_run(0, "no such run")
	_play()
	var words: String = CardScript.words_of(_card(0).summary, _card(0).saved)
	check(words.begins_with("Slot 1 · Its run can't go on in this version\n1 run · ") and words.contains("\nplayed "), words)


## The names people see of the runs and their places: the trials' (the developer menu's), or all others'.
func _places(trials: bool) -> PackedStringArray:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var out: PackedStringArray = []
	for run: RunDefinition in registry.get_all(&"runs"):
		if run.trial != trials:
			continue
		out.append(run.shown_name())
		for level: MapRules in run.level_rules():
			out.append(level.shown_name())
	return out


## The longest texts a card can have fit on their lines, at both text sizes. (A trial's longer name is cut short on
## its line, and wraps no more than they do.)
func test_the_longest_words_fit_their_card() -> void:
	var trials: PackedStringArray = _places(true)
	var places: PackedStringArray = _places(false)
	check(places.has("The Wizard's Castle") and not trials.is_empty(), "the runs' places: %s" % [places])
	var card := own(CardScript.new()) as CardScript
	root.add_child(card)
	for text_size: int in [TextSize.NORMAL, TextSize.LARGE]:
		UiText.apply(text_size)
		await process_frame
		var room: Vector2 = card.custom_minimum_size - Vector2(CardScript.LEFT + CardScript.RIGHT, CardScript.ABOVE + CardScript.BAR_HEIGHT)
		for place: String in places + trials:
			for problem: String in ["none", "", "no such run"]:
				var held := SaveSlotSummary.new()
				held.slot = 2
				held.used = true
				held.unlocked = true
				held.runs = 888
				held.wins = 888
				held.best_place = place
				held.best_rooms = 88
				held.playtime = 888.0 * 3600.0 + 58.0 * 60.0
				held.played_at = 1787875200
				var run: SavedRun = null
				if problem != "none":
					run = SavedRun.new()
					run.problem = problem
					run.place = place
					run.rooms = 88
					for seat in run.wizards.size():
						run.wizards[seat] = KeptWizard.new()
				var words: String = CardScript.words_of(held, run)
				check(words.count("\n") < CardScript.LINES, "at most so many lines: %s" % words)
				for line: String in words.split("\n"):
					var wide: float = UiText.font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(UiText.Role.SUB)).x
					check(wide <= room.x or not places.has(place), "text size %d: %d wide of %d: %s" % [text_size, wide, room.x, line])
				card.show_summary(held, run)
				var label: Label = card._words
				check(label.get_line_count() == words.count("\n") + 1 and label.get_minimum_size().y <= room.y, "text size %d: %s high of %s: %s" % [text_size, label.get_minimum_size().y, room.y, words])
	UiText.apply(TextSize.DEFAULT)


func test_hosting_from_a_slot_with_a_run_asks_first() -> void:
	_save_with_run(0)
	(_menu.get_node("%Host") as Button).pressed.emit()
	_card(0).pressed.emit()
	check(_picker().asking() and _sent.is_empty(), "asked first")
	check_equal(String(_focused().name), "Keep", "the focus on Keep it")
	(_focused() as Button).pressed.emit()
	check(_slots.run_of(0).exists() and _sent.is_empty(), "kept")
	_card(0).pressed.emit()
	(_picker().find_child("Overwrite", true, false) as Button).pressed.emit()
	check(not _slots.run_of(0).exists() and _slots.open(0).runs() == 1, "the run is gone, the save stays")
	check_equal(_sent, [[&"slot", 0], [&"host", 0]], "and the game is hosted")


func test_overwriting_a_save_names_its_run() -> void:
	_save_with_run(0)
	_unlocked_save()
	_card(0).pressed.emit()
	check((_picker().find_child("Words", true, false) as Label).text.contains("a run in progress"), "said")
	(_picker().find_child("Overwrite", true, false) as Button).pressed.emit()
	check(not _slots.run_of(0).exists(), "and gone")
