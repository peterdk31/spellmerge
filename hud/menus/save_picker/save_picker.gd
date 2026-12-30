extends Control
## The save picker (save slots, the owner's request of 2026-12-04): after the main menu's Play (and
## Host, online: the host picks, a joiner none), SaveSlots.COUNT cards, one a slot (`save_slot_card.gd`),
## and Back. An empty slot says "New game": choosing it makes that save (`SaveSlots.create`), so the
## intro plays; a used one says what it holds and continues it (`SaveFile.touch`, marked played).
## Either way the picker sends the intent `save_slot_chosen(slot)` and then `picked(slot)`, on which
## the main menu sends what Play or Host asks (`hub_requested`, `online_host_requested`). It names no
## other area: the save's files are core/save's (`SaveSlots`).
##
## **Delete by holding** (the owner, 2026-12-04): on a used slot, hold X (gamepad) or Delete
## (keyboard) for HOLD seconds while the card's bar fills; letting go early, the focus moving, the
## window losing the focus or a gamepad going cancels and the bar eases back. Full, the slot is deleted and its card cross-fades into "New game"
## (Smooth, docs/STYLE.md). An empty slot has nothing to delete (a refusal's sound).
##
## **A new save made another way** (`open` with `fresh`: the main menu's "Unlocked save",
## docs/milestones/meta-progression.md, answer 29): choosing a slot makes the save with `fresh(slot)`
## instead of continuing or making a plain one. A used slot first asks whether to overwrite it
## ("Overwrite" or "Keep it", the focus on Keep it; B / Esc keeps it), the question fading in over
## ASK_FADE in the cards' place. The picker knows nothing of what `fresh` writes.
##
## **A slot with a run in progress** (run saves RS7, docs/milestones/run-saves.md) says so on its card, where it
## goes on; the hold to delete says the run goes too, and so do the questions before a save is overwritten and before
## a game is hosted from it (`open` with `replaces_run`), which takes the run away.
##
## Fully playable with a gamepad and with the keyboard: the focus starts on the first card and moves
## up and down through the cards and Back by the same stepper as every menu (`MenuPad`, hud/menus/pad_menu/:
## the stick, the d-pad and the arrow keys, a held push repeating, a fresh push wrapping round and a
## held repeat stopping at the end; the owner, 2026-12-16); A / Enter chooses, B / Esc is Back. A row of
## prompts along the bottom says so in the glyphs of the pad in use (A Choose, B Back, hold X Delete; on
## the keyboard in words). It stands at the left, over the main menu's picture (LEFT). Drawing only, on real time (a menu, outside the simulation).

const EventsScript := preload("res://core/events/events.gd")
const CardScript := preload("res://hud/menus/save_picker/save_slot_card.gd")
const PICTURE_THEME: Theme = preload("res://hud/theme/picture_theme.tres")
const SavedRunsScript := preload("res://hud/panels/saved_runs.gd")
const PadScript := preload("res://hud/menus/pad_menu/menu_pad.gd")

## Seconds a hold deletes a slot in, and the most one frame adds to it (a hitch never deletes a slot
## in one frame).
const HOLD: float = 1.0
const MAX_FRAME: float = 0.1
## The keyboard key and the gamepad button that hold to delete.
const DELETE_KEY: Key = KEY_DELETE
const DELETE_BUTTON: JoyButton = JOY_BUTTON_X
## Layout pixels from the left edge to the cards, as the main menu's own lines (its picture goes on at their right).
const LEFT: float = 24.0
## Seconds the overwrite question takes to fade in.
const ASK_FADE: float = 0.2

## A slot was chosen (and `save_slot_chosen` sent): the main menu goes on.
signal picked(slot: int)
## Back: the main menu shows its buttons again.
signal closed()

## The event bus and the slots' catalogue; the main menu gives its own (tests theirs).
var events: EventsScript = null
var slots: SaveSlots = null

var _title: Label = null
var _lines: VBoxContainer = null
var _cards: Array[Button] = []
var _back: Button = null
## Makes a new save in a slot (`open`'s `fresh`; returns true when written); not valid: Play's plain
## picking.
var _fresh: Callable = Callable()
## True where a chosen slot's run in progress is replaced (hosting).
var _replaces_run: bool = false
## The overwrite question, its words and answers, and the card it asks about (null: not asking).
var _ask: VBoxContainer = null
var _ask_words: Label = null
var _overwrite: Button = null
var _keep: Button = null
var _asking: Button = null
## The question's fade in (null: none running).
var _ask_fade: Tween = null
## The card a hold to delete is on (null: none), and the seconds held.
var _holding: Button = null
var _held: float = 0.0
## The pad's stepping and prompts.
var _pad: PadScript = PadScript.new()


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = PICTURE_THEME
	var side: MarginContainer = MarginContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_theme_constant_override(&"margin_left", int(LEFT))
	add_child(side)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.name = "Lines"
	lines.add_theme_constant_override(&"separation", 6)
	_stand_at_the_side(lines)
	side.add_child(lines)
	_lines = lines
	_title = Label.new()
	_title.name = "Title"
	_title.text = "Choose a save"
	lines.add_child(_title)
	for slot in SaveSlots.COUNT:
		var card: Button = CardScript.new()
		card.name = "Slot%d" % (slot + 1)
		card.pressed.connect(_on_card_pressed.bind(card))
		card.focus_exited.connect(_cancel_hold)
		lines.add_child(card)
		_cards.append(card)
	_back = Button.new()
	_back.name = "Back"
	_back.text = "Back"
	_back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_back.pressed.connect(_on_back_pressed)
	lines.add_child(_back)
	_make_ask(side)
	_pad.name = "Pad"
	_pad.row_left = LEFT
	_pad.kind_changed.connect(_show_prompts)
	add_child(_pad)
	for card: Button in _cards:
		card.focus_entered.connect(_show_prompts.bind(card))
	_back.focus_entered.connect(_show_prompts.bind(_back))
	visible = false
	set_process(false)


func _enter_tree() -> void:
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


## `lines` as narrow as they need to be at the left, in the middle of the height.
static func _stand_at_the_side(lines: Control) -> void:
	lines.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## The overwrite question, hidden: its words, then Overwrite and Keep it side by side.
func _make_ask(side: MarginContainer) -> void:
	_ask = VBoxContainer.new()
	_ask.name = "Ask"
	_ask.add_theme_constant_override(&"separation", 6)
	_ask.visible = false
	_stand_at_the_side(_ask)
	side.add_child(_ask)
	_ask_words = Label.new()
	_ask_words.name = "Words"
	_ask.add_child(_ask_words)
	var answers: HBoxContainer = HBoxContainer.new()
	answers.name = "Answers"
	answers.add_theme_constant_override(&"separation", 8)
	_ask.add_child(answers)
	_overwrite = Button.new()
	_overwrite.name = "Overwrite"
	_overwrite.text = "Overwrite"
	_overwrite.pressed.connect(_on_overwrite_pressed)
	answers.add_child(_overwrite)
	_keep = Button.new()
	_keep.name = "Keep"
	_keep.text = "Keep it"
	_keep.pressed.connect(_on_keep_pressed)
	answers.add_child(_keep)
	_overwrite.focus_entered.connect(_show_prompts.bind(_overwrite))
	_keep.focus_entered.connect(_show_prompts.bind(_keep))


## Show the picker, its cards read from the slots again, `title` above them (Play's or Host's); the
## focus on the first card. With `fresh` (a `func(slot: int) -> bool` that writes a new save in the
## slot), a chosen slot's save is made by it, a used slot asked about first. With `replaces_run` a slot's run in
## progress is taken away as it is chosen, asked about first.
func open(title: String = "Choose a save", fresh: Callable = Callable(), replaces_run: bool = false) -> void:
	_title.text = title
	_fresh = fresh
	_replaces_run = replaces_run
	_close_ask()
	if slots == null:
		slots = SaveSlots.new()
	var runs := SavedRunsScript.new(events, slots)
	for slot in _cards.size():
		(_cards[slot] as CardScript).show_summary(slots.summary(slot), runs.shown(slot))
	_holding = null
	_held = 0.0
	visible = true
	_pad.open(_card_rows())
	_cards[0].grab_focus()
	_show_prompts()


## The cards and Back, a row each, for the pad.
func _card_rows() -> Array[Array]:
	var rows: Array[Array] = []
	for card: Button in _cards:
		rows.append([card])
	rows.append([_back])
	return rows


## The prompts for what is asked and what has the focus: Choose, Back (B keeps the slot while asking), and
## Delete on a used card.
func _show_prompts(focused: Control = null) -> void:
	if not visible:
		return
	var pairs: Array[Array] = [[&"accept", "Choose", "Enter: Choose"]]
	if _asking != null:
		pairs.append([&"back", "Keep it", "Esc: Keep it"])
	else:
		pairs.append([&"back", "Back", "Esc: Back"])
		if focused == null and is_inside_tree():
			focused = get_viewport().gui_get_focus_owner()
		if focused is CardScript and slots != null and slots.is_used((focused as CardScript).slot):
			var what: String = "Delete" if (focused as CardScript).saved == null else "Delete the save and its run"
			pairs.append([&"alternate", "Hold: %s" % what, "Hold Delete: %s" % what])
	_pad.show_prompts(_pad.prompts_for(pairs))


## The pad's prompts (tests read them).
func prompts() -> Array[Dictionary]:
	return _pad.prompts()


## The pad (tests step it).
func pad() -> PadScript:
	return _pad


## The cards, slot by slot (tests read them).
func cards() -> Array[Button]:
	return _cards


## True while the overwrite question is asked.
func asking() -> bool:
	return _asking != null


func _on_card_pressed(card: Button) -> void:
	if _holding != null or _asking != null:
		return
	var slot: int = (card as CardScript).slot
	if _fresh.is_valid():
		if slots.is_used(slot):
			var what: String = "a save" if (card as CardScript).saved == null else "a save with a run in progress"
			_open_ask(card, "Slot %d holds %s. Overwrite it?" % [slot + 1, what], "Overwrite")
		else:
			_make_fresh(slot)
		return
	if _replaces_run and (card as CardScript).saved != null:
		_open_ask(card, "Slot %d has a run in progress. Hosting takes it away." % (slot + 1), "Host anyway")
		return
	_play_on(slot)


## `slot` played as it is, or with a new save where it was empty.
func _play_on(slot: int) -> void:
	if slots.is_used(slot):
		slots.open(slot).touch()
	elif slots.create(slot) == null:
		_refuse(slot)
		return
	_choose(slot)


## The new save made in `slot` by `fresh`, and the slot chosen; refused when it could not be written.
func _make_fresh(slot: int) -> void:
	if not bool(_fresh.call(slot)):
		_refuse(slot)
		return
	_choose(slot)


func _refuse(slot: int) -> void:
	UiSounds.send(events, UiSounds.DENY)
	push_warning("Save picker: slot %d could not be written." % (slot + 1))


## Ask `question` before `card`'s used slot, or its run, is overwritten (`yes`): in the cards' place, fading in, the
## focus on Keep it.
func _open_ask(card: Button, question: String, yes: String) -> void:
	_asking = card
	_ask_words.text = question
	_overwrite.text = yes
	_lines.visible = false
	_ask.visible = true
	_stop_ask_fade()
	_ask.modulate.a = 0.0
	_ask_fade = create_tween()
	_ask_fade.tween_property(_ask, ^"modulate:a", 1.0, ASK_FADE)
	UiSounds.send(events, UiSounds.CHOOSE)
	_pad.set_rows([[_overwrite, _keep]])
	_keep.grab_focus()
	_show_prompts()


## The question gone and the cards back (nothing chosen).
func _close_ask() -> void:
	_stop_ask_fade()
	_asking = null
	_ask.visible = false
	_lines.visible = true
	_pad.set_rows(_card_rows())


func _stop_ask_fade() -> void:
	if _ask_fade != null:
		_ask_fade.kill()
		_ask_fade = null


func _on_overwrite_pressed() -> void:
	if _asking == null:
		return
	var slot: int = (_asking as CardScript).slot
	var card: Button = _asking
	_close_ask()
	if not _fresh.is_valid():
		if slots.run_of(slot).delete():
			_play_on(slot)
		else:
			_refuse(slot)
			card.grab_focus()
		return
	if not bool(_fresh.call(slot)):
		_refuse(slot)
		card.grab_focus()
		return
	_choose(slot)


## Keep it (or B / Esc): the slot kept, the focus back on its card.
func _on_keep_pressed() -> void:
	if _asking == null:
		return
	var card: Button = _asking
	UiSounds.send(events, UiSounds.BACK)
	_close_ask()
	card.grab_focus()


## `slot` chosen: the picker closes and says so (`save_slot_chosen`, then `picked`).
func _choose(slot: int) -> void:
	UiSounds.send(events, UiSounds.CHOOSE)
	visible = false
	_pad.close()
	if events != null:
		events.save_slot_chosen.emit(slot)
	picked.emit(slot)


func _on_back_pressed() -> void:
	UiSounds.send(events, UiSounds.BACK)
	_cancel_hold()
	visible = false
	_pad.close()
	closed.emit()


## The window losing the focus, or a gamepad going, cancels a hold: its release would never come.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_cancel_hold()


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		_cancel_hold()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _asking != null:
			_on_keep_pressed()
		else:
			_on_back_pressed()
		return
	if not _is_delete(event) or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed():
		_start_hold()
	else:
		_cancel_hold()


## True for the hold to delete's key or button, pressed or let go.
func _is_delete(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key != null:
		return key.keycode == DELETE_KEY or key.physical_keycode == DELETE_KEY
	var button: InputEventJoypadButton = event as InputEventJoypadButton
	return button != null and button.button_index == DELETE_BUTTON


func _start_hold() -> void:
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	if focused == null or not _cards.has(focused) or _holding != null:
		return
	if not slots.is_used((focused as CardScript).slot):
		UiSounds.send(events, UiSounds.DENY)
		return
	_holding = focused
	_held = 0.0
	set_process(true)


## The hold let go early (or the focus moved): nothing is deleted and the bar eases back.
func _cancel_hold() -> void:
	if _holding == null:
		return
	(_holding as CardScript).set_fill(0.0)
	_holding = null
	_held = 0.0
	set_process(false)


func _process(delta: float) -> void:
	if _holding == null:
		set_process(false)
		return
	_held += minf(delta, MAX_FRAME)
	var card: CardScript = _holding as CardScript
	card.set_fill(_held / HOLD)
	if _held < HOLD:
		return
	_holding = null
	_held = 0.0
	set_process(false)
	slots.delete(card.slot)
	UiSounds.send(events, UiSounds.CHOOSE)
	card.set_fill(0.0)
	card.show_summary(slots.summary(card.slot), null, true)
	_show_prompts()
