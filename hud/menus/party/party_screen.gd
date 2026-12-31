extends Control
## The start screen, called the party screen here (run saves RS6, docs/milestones/run-saves.md, "Several players and
## online"): after every choice of a save (the owner, 2026-12-30: "You always see it after choosing a save, also for a
## new game"), four spots (`party_spot.gd`) where players join and pick the wizard they play. The main
## menu opens it and goes on with `started` (the saved run, or the hub) or `closed` (the picker again). The rules are `PartyChoice`'s.
##
## A device joins by its press to join (`InputManager`), each spot a seat; its seat then moves its spot alone. Left and
## right scroll, A picks, B goes back a step. Who chose the save has joined already; with one saved wizard it is
## picked too, so one press starts. With no run in the save there is nothing to pick: each spot has a new wizard in its
## seat's colour. Once every player has picked, any of them starts (online the host's own only): the devices take their
## wizards' seats (`InputManager.take_seats`) and `started` tells who asked, by the new seat.
##
## Under the spots, the online button (Y; R) opens the party to others and shows the code they join by (docs/milestones/
## online-runs.md); once started, the pause menu's Online has it. Leaving for the save picker closes the room.
##
## **Friends' machines** show these same spots (step 7 there). On the host's, the screen says how it stands as it
## changes (`online_party_told`), and their players' deeds come as `online_party_acted`: each has a spot with a virtual
## device on its seat, and goes through the same rules (`_do`) as a player here. On a friend's (`show_told`,
## `is_guest`) the spots are the host's: this machine's players move their own, and what they do is asked of the host
## (`online_party_act_requested`); only the picker moves at once.
##
## The keyboard's first spot was given by the menu, not asked for: until a key or a click is made here, the first
## gamepad to press takes it over (somebody alone who clicked Play and then takes the pad has one wizard, not two).
##
## Real time, drawing and menus only, outside the simulation.

const PadSourceScript := preload("res://hud/menus/pad_menu/pad_source.gd")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const PartyChoiceScript := preload("res://hud/menus/party/party_choice.gd")
const SpotScript := preload("res://hud/menus/party/party_spot.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const RoomCodeScript := preload("res://hud/widgets/room_code.gd")
const MenuStepperScript := preload("res://core/ui_focus/menu_stepper.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const PICTURE_THEME: Theme = preload("res://hud/theme/picture_theme.tres")

const SEATS: int = 4
const LEFT: float = 24.0
const GAP: float = 6.0
const TITLE: String = "Who plays?"
## Under the spots: the code others join by, once a player asked for it (`hud/widgets/room_code.gd`).
const ONLINE_NOTE: String = "They pick their wizard here too."
## Said on a friend's machine in the place of which run it is, and in the row of a spot whose player is elsewhere.
const FRIENDS: String = "Your friend's game"
const ELSEWHERE: String = "Online"
## Said in the place of which run it is, with none in the save.
const NO_RUN: String = "You start in the hub"
const PICK: StringName = &"accept"
const BACK: StringName = &"back"
const ONLINE: StringName = &"extra"
const CLOSE_ROOM: StringName = &"alternate"

## Every player has picked and one started: `starter` is its seat now.
signal started(starter: int)
## Nobody is left here: the save picker again (`is_guest`: they leave the friend's game).
signal closed()

var events: EventsScript = null
var input: InputManagerScript = null
var registry: RegistryScript = null

var choice: PartyChoiceScript = null
## How the screen stands, for the friends' machines; or as the host's was last told.
var _told: PartyTold = PartyTold.new()
var _guest: bool = false
## Which run it is.
var _which: Label = null
var _spots: Array[SpotScript] = []
var _steppers: Array[MenuStepperScript] = []
## By seat, the presses already heard, so the one that joined picks nothing.
var _picks: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _backs: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _onlines: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _closes: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var _room: RoomCodeScript = RoomCodeScript.new(RoomCodeScript.Lay.WIDE)
var _room_row: ActionRowScript = ActionRowScript.new()
## Whether a player here asked for the code, so it shows.
var _room_asked: bool = false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = PICTURE_THEME
	var side := MarginContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_theme_constant_override(&"margin_left", int(LEFT))
	add_child(side)
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lines.add_theme_constant_override(&"separation", int(GAP))
	side.add_child(lines)
	var title := Label.new()
	title.name = "Title"
	title.text = TITLE
	lines.add_child(title)
	_which = Label.new()
	_which.name = "Which"
	_which.theme_type_variation = &"MenuPrompt"
	lines.add_child(_which)
	var grid := GridContainer.new()
	grid.name = "Spots"
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", int(GAP))
	grid.add_theme_constant_override(&"v_separation", int(GAP))
	lines.add_child(grid)
	for seat in SEATS:
		var spot := SpotScript.new()
		spot.name = "Spot%d" % (seat + 1)
		grid.add_child(spot)
		_spots.append(spot)
		_steppers.append(MenuStepperScript.new())
	_room_row.name = "RoomRow"
	_room.name = "Room"
	_room.note = ONLINE_NOTE
	lines.add_child(_room_row)
	var gap := Control.new()
	gap.custom_minimum_size.y = 2.0
	lines.add_child(gap)
	lines.add_child(_room)
	visible = false
	set_process(false)


func _ready() -> void:
	if input == null:
		input = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	_room.bind(events, input)
	_room.state_changed.connect(_show_room_row)
	if events != null:
		events.online_party_acted.connect(_on_acted)
	_room_row.bind(input)


## The party of the saved run `saved` (null: none, everyone gets a new wizard), `device` (who chose the save) joined on the first spot; every other device
## presses to join.
func open(saved: SavedRun, device: int = InputManagerScript.KEYBOARD) -> void:
	var none: Array[KeptWizard] = []
	_guest = false
	_told = PartyTold.new()
	_told.has_run = saved != null
	_appear(saved.wizards.duplicate() if saved != null else none, "%s · %s" % [saved.where(), saved.kind()] if saved != null else NO_RUN)
	if input == null:
		return
	for seat in SEATS:
		input.leave(seat)
	input.join_asker = _seat_device
	if input.is_virtual(device):
		input.add_virtual_device(0)
	else:
		input.join_as(device, 0, true)
	_join(0)
	var first: int = _first_free()
	_spots[0].picker.offer(choice.to_be_had(), first)
	if saved != null and saved.players() == 1:
		choice.pick(0, first)
	_show_all(true)
	_tell()


## The start screen of the host this machine joined stands as `told` has it: shown here, its players on it.
func show_told(told: PartyTold) -> void:
	var first: bool = not (visible and _guest)
	var was: PartyTold = _told
	_told = told
	if first:
		_guest = true
		_appear(told.wizards, FRIENDS)
	choice.wizards = told.wizards
	for seat in SEATS:
		if told.picked[seat] != PartyTold.AWAY and (first or was.picked[seat] == PartyTold.AWAY or was.holders[seat] != told.holders[seat]):
			_spots[seat].picker.forget()
			if _is_here(seat):
				_hear_from_now(seat)
	choice.picked = told.picked
	_show_all(first)
	for seat in SEATS:
		if not _is_here(seat):
			_spots[seat].picker.go_to(told.shown[seat])


## The host's start screen is over: it shows here no more.
func hide_told() -> void:
	if _guest:
		_shut()


## Whether it shows the start screen of a host this machine joined.
func is_guest() -> bool:
	return _guest


## The screen comes up with these wizards, nobody on it.
func _appear(wizards: Array[KeptWizard], which: String) -> void:
	choice = PartyChoiceScript.new(wizards)
	_which.text = which
	for seat in SEATS:
		_spots[seat].bind(input, registry)
		_spots[seat].stand_for(SpotScript.NO_SEAT if _told.has_run else seat)
		_spots[seat].show_as(SpotScript.Shows.EMPTY, true)
	visible = true
	modulate.a = 0.0
	_room_asked = false
	_room.modulate.a = 0.0
	_room.show_at_once()
	_room_row.visible = not _guest
	set_process(true)


## Whether spot `seat`'s player is at this machine (nobody there: so too).
func _is_here(seat: int) -> bool:
	return _told.holders[seat] != PartyTold.NOBODY if _guest else _told.machines[seat] == PartyTold.HOST


## Seat `seat`'s spot (tests and screenshots read it).
func spot(seat: int) -> SpotScript:
	return _spots[seat]


func _process(delta: float) -> void:
	step(delta)


func _exit_tree() -> void:
	if visible and input != null:
		_leave()


## A frame: who joined or left, what each player pressed, the looks.
func step(delta: float) -> void:
	if choice == null or input == null:
		return
	var changed: bool = false
	modulate.a = move_toward(modulate.a, 1.0, delta / SpotScript.FADE_SECONDS)
	for seat in SEATS:
		if input.is_waiting(seat):
			# Its gamepad is gone: nobody waits for it here, it presses to join again.
			input.leave(seat)
			if _guest:
				_do(seat, PartyTold.Act.LEAVE)
		if not _guest and input.is_joined(seat) != choice.is_in(seat):
			changed = true
			if input.is_joined(seat):
				_join(seat)
			else:
				choice.leave(seat)
	for seat in SEATS:
		if visible and choice.is_in(seat) and _is_here(seat):
			changed = _poll(seat, delta) or changed
	if visible and not _guest and _first_here() == InputManagerScript.NO_PLAYER:
		_close()
		return
	if visible and changed:
		_changed()
	for one: SpotScript in _spots:
		one.advance(delta)
	_room.modulate.a = move_toward(_room.modulate.a, 1.0 if _room_asked else 0.0, delta / SpotScript.FADE_SECONDS)
	_room_row.step()


## `device` pressed to join (`InputManager.join_asker`): a spot the keyboard was only given, else the first free spot, the keyboard's too, which takes this
## machine's first seat alone when it joins by itself.
func _seat_device(device: int) -> void:
	var given: int = input.take_provisional(device)
	if given != InputManagerScript.NO_PLAYER:
		_hear_from_now(given)
		return
	for seat in SEATS:
		if not input.is_joined(seat):
			input.join_as(device, seat)
			return


func _join(seat: int) -> void:
	choice.join(seat)
	_spots[seat].picker.forget()
	_hear_from_now(seat)


## What seat `seat` pressed before is no press here.
func _hear_from_now(seat: int) -> void:
	_steppers[seat].prime(input, seat)
	_picks[seat] = input.get_press_count(seat, PICK)
	_backs[seat] = input.get_press_count(seat, BACK)
	_onlines[seat] = input.get_press_count(seat, ONLINE)
	_closes[seat] = input.get_press_count(seat, CLOSE_ROOM)


## Seat `seat`'s presses since the last frame; true when something changed.
func _poll(seat: int, delta: float) -> bool:
	var way: int = _steppers[seat].poll(input, seat, delta, MenuStepperScript.HORIZONTAL).x
	var changed: bool = false
	if way != 0 and not choice.has_picked(seat) and _spots[seat].picker.step_by(way):
		changed = _do(seat, PartyTold.Act.LOOK, _spots[seat].picker.choice())
	if not _guest:
		_poll_room(seat)
	var pick: bool = input.get_press_count(seat, PICK) > _picks[seat]
	var back: bool = input.get_press_count(seat, BACK) > _backs[seat]
	_picks[seat] = input.get_press_count(seat, PICK)
	_backs[seat] = input.get_press_count(seat, BACK)
	if back:
		return _go_back(seat) or changed
	if not pick:
		return changed
	if choice.has_picked(seat) and not _may_start(seat):
		UiSounds.send(events, UiSounds.DENY)
		return changed
	UiSounds.send(events, UiSounds.CHOOSE)
	if choice.has_picked(seat):
		_start(seat)
		return changed
	return _do(seat, PartyTold.Act.PICK, _spots[seat].picker.choice()) or changed


## Seat `seat`'s player does `what` (`PartyTold.Act`; with wizard `wizard`), wherever it plays; true when something
## changed here. On a friend's machine the host is asked, and says what came of it.
func _do(seat: int, what: PartyTold.Act, wizard: int = 0) -> bool:
	if _guest:
		events.online_party_act_requested.emit(seat, what, wizard)
		return false
	match what:
		PartyTold.Act.LOOK:
			_spots[seat].picker.go_to(wizard)
		PartyTold.Act.PICK:
			return choice.pick(seat, wizard)
		PartyTold.Act.BACK:
			choice.back(seat)
		PartyTold.Act.LEAVE:
			choice.leave(seat)
	if not choice.is_in(seat):
		input.leave(seat)
		_told.machines[seat] = PartyTold.HOST
	return true


## Player `local` of the friend's machine `machine` did `what` (`online_party_acted`).
func _on_acted(machine: int, local: int, what: int, wizard: int) -> void:
	if not visible or _guest or choice == null:
		return
	var spot: int = -1
	for seat in SEATS:
		if choice.is_in(seat) and _told.machines[seat] == machine:
			if what == PartyTold.Act.GONE:
				_do(seat, PartyTold.Act.LEAVE)
			elif _told.locals[seat] == local:
				spot = seat
	if what == PartyTold.Act.JOIN and spot < 0:
		_seat_friend(machine, local)
	elif spot >= 0 and what != PartyTold.Act.JOIN:
		_do(spot, what as PartyTold.Act, wizard)
	if visible:
		_changed()


## A friend's player takes the first free spot; with none, nothing happens.
func _seat_friend(machine: int, local: int) -> void:
	for seat in SEATS:
		if not input.is_joined(seat) and not choice.is_in(seat):
			input.add_virtual_device(seat)
			_told.machines[seat] = machine
			_told.locals[seat] = local
			_join(seat)
			return


## Seat `seat`'s presses about playing online: the code, a new one, no more of it.
func _poll_room(seat: int) -> void:
	var ask: bool = input.get_press_count(seat, ONLINE) > _onlines[seat]
	var shut: bool = input.get_press_count(seat, CLOSE_ROOM) > _closes[seat] and _room.is_open()
	_onlines[seat] = input.get_press_count(seat, ONLINE)
	_closes[seat] = input.get_press_count(seat, CLOSE_ROOM)
	if events == null or not (ask or shut):
		return
	UiSounds.send(events, UiSounds.CHOOSE if ask else UiSounds.BACK)
	if shut:
		_shut_room()
	elif _room_asked:
		events.online_code_requested.emit(seat)
	else:
		_room_asked = true
		events.online_open_requested.emit(seat)
	_show_room_row()


func _shut_room() -> void:
	if _guest:
		return
	_room_asked = false
	if _room.is_open():
		events.online_close_requested.emit(0)


func _show_room_row() -> void:
	var seat: int = _first_here() if choice != null else InputManagerScript.NO_PLAYER
	var entries: Array[Dictionary] = [ActionRowScript.entry(ONLINE, "New code" if _room_asked else "Online")]
	if _room_asked and _room.is_open():
		entries.append(ActionRowScript.entry(CLOSE_ROOM, "Close the room"))
	if seat != InputManagerScript.NO_PLAYER:
		_room_row.show_entries(seat, entries)


## The first spot with a player at this machine.
func _first_here() -> int:
	for seat in SEATS:
		if choice.is_in(seat) and _is_here(seat):
			return seat
	return InputManagerScript.NO_PLAYER


## Seat `seat` goes back a step; the last one on a friend's machine leaves its game. True when something changed.
func _go_back(seat: int) -> bool:
	UiSounds.send(events, UiSounds.BACK)
	var alone: bool = range(SEATS).all(func(other: int) -> bool: return other == seat or not choice.is_in(other) or not _is_here(other))
	if _guest and alone and choice.leaves_by_back(seat):
		_close()
		return false
	return _do(seat, PartyTold.Act.BACK)


## Whether seat `seat`'s player may start the party now: only the host's own ever do, or anybody with the code could
## start somebody else's game. They never wait for a friend's machine: who still chooses there comes in after, as into
## any run.
func _may_start(seat: int) -> bool:
	if _guest or not _is_here(seat):
		return false
	var friends: int = 0
	for other in SEATS:
		friends |= 0 if _is_here(other) else 1 << other
	return choice.can_start(friends)


func _start(seat: int) -> void:
	for other in SEATS:
		if choice.is_in(other) and not choice.has_picked(other):
			_do(other, PartyTold.Act.LEAVE)
	var to: PackedInt32Array = choice.seats()
	if not input.take_seats(to):
		UiSounds.send(events, UiSounds.DENY)
		return
	_told.starting = true
	_told.seats = to
	_tell()
	_shut()
	started.emit(to[seat])


## The spots show how it stands now, here and on the friends' machines.
func _changed() -> void:
	_show_all()
	_tell()


## How the screen stands is told (`online_party_told`).
func _tell() -> void:
	if events == null or _guest:
		return
	_told.picked = choice.picked.duplicate()
	_told.wizards = choice.wizards
	for seat in SEATS:
		_told.shown[seat] = _spots[seat].picker.choice() if choice.is_in(seat) and choice.picked[seat] != PartyTold.NEW else -1
	events.online_party_told.emit(_told)


func _close() -> void:
	_shut_room()
	_leave()
	closed.emit()


## It goes, and nothing starts.
func _leave() -> void:
	if events != null and not _guest:
		events.online_party_told.emit(null)
	_shut()


func _shut() -> void:
	if not _guest:
		input.join_asker = Callable()
	visible = false
	set_process(false)


func _first_free() -> int:
	for wizard in SEATS:
		if choice.to_be_had()[wizard] != null:
			return wizard
	return SpotScript.PickerScript.NONE


## Each spot as its seat is: what it shows, the wizards it may have, its buttons.
func _show_all(at_once: bool = false) -> void:
	_show_room_row()
	var free: Array[KeptWizard] = choice.to_be_had()
	for seat in SEATS:
		var one: SpotScript = _spots[seat]
		var picked: int = choice.picked[seat]
		if picked == PartyChoiceScript.AWAY:
			# Its words fade as they stood.
			one.show_as(SpotScript.Shows.EMPTY, at_once)
			continue
		one.is_here = _is_here(seat)
		if picked == PartyChoiceScript.NEW:
			one.show_as(SpotScript.Shows.NEW, at_once)
		elif picked == PartyChoiceScript.CHOOSING:
			one.show_as(SpotScript.Shows.CHOOSING, at_once)
			one.picker.offer(free, seat)
		else:
			one.show_as(SpotScript.Shows.PICKED, at_once)
			var mine: Array[KeptWizard] = [null, null, null, null]
			mine[picked] = choice.wizards[picked]
			one.picker.offer(mine, picked)
		one.row.show_entries(seat, _entries(seat), not at_once)


func _entries(seat: int) -> Array[Dictionary]:
	if not _is_here(seat):
		return [ActionRowScript.entry(&"", ELSEWHERE)]
	if not choice.has_picked(seat):
		return [ActionRowScript.entry(PICK, "Pick"), ActionRowScript.entry(BACK, "Leave")]
	if _may_start(seat):
		return [ActionRowScript.entry(PICK, "", ActionRowScript.Icon.NONE, &"", "Start", HudArt.GOLD), ActionRowScript.entry(BACK, "Back")]
	return [ActionRowScript.entry(BACK, "Back"), ActionRowScript.entry(&"", "Waiting for the host" if _guest else "Waiting for the others")]


## Escape is the keyboard's Back, as in every menu. A friend's machine leaves the game by it once none of
## its players stands on a spot: nobody takes the others along.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or input == null or not PadSourceScript.is_back(event):
		return
	var is_key: bool = event is InputEventKey
	var seat: int = input.player_of(InputManagerScript.KEYBOARD if is_key else event.device)
	if not is_key and (not _guest or seat != InputManagerScript.NO_PLAYER):
		return
	get_viewport().set_input_as_handled()
	if seat != InputManagerScript.NO_PLAYER:
		if _go_back(seat):
			_changed()
	elif _guest and _first_here() == InputManagerScript.NO_PLAYER:
		UiSounds.send(events, UiSounds.BACK)
		_close()
