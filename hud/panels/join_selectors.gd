extends Control
## The small selector of a player who joins a run that is going, in its seat's own corner (the owner,
## 2026-12-30: "after pressing to join, a small selector shows in the correct corner which allows for picking the
## correct wizard"; node Root/JoinSelectors, made by `panels.gd`). While a seat chooses (`wizard_choice_told`,
## flow) its corner holds the wizards nobody plays, one at a time (`hud/widgets/wizard_picker.gd`), in place of its
## panel. Left and right scroll, A picks the one shown (the command `wizard_pick_requested`), B leaves again
## (`seat_leave_requested`).
##
## The game goes on under it: the seat's input is held for it alone (`InputManager.set_captured`; the panels poll
## nothing of a seat that `is_open`), so the press that joined picks nothing, and no menu opens. View only but for
## the pick. **Smooth**: it fades in and out over FADE_SECONDS and slides with its corner; a player who still
## chooses on a seat another player's pick takes slides over to the corner they change to, their choice as it was
## (`seat_move_requested`).
##
##     selectors.bind(events, input, registry)
##     selectors.step(delta, corners)      # every frame

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")
const PickerScript := preload("res://hud/widgets/wizard_picker.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")
const MenuStepperScript := preload("res://core/ui_focus/menu_stepper.gd")
const SeatCornersScript := preload("res://hud/panels/seat_corners.gd")
const UiSoundsScript := preload("res://hud/widgets/ui_sounds.gd")

const PLAYER_COUNT: int = 4
const FADE_SECONDS: float = 0.15
const TITLE: String = "Choose your wizard"
const PICK: StringName = &"accept"
const LEAVE: StringName = &"back"
const MARGIN: float = 8.0
const TITLE_HEIGHT: float = 14.0
const ROW_GAP: float = 4.0


## One seat's selector.
class Selector extends Control:
	var seat: int = 0
	var corner: int = 0
	var open: bool = false
	## Put in its corner once since it opened (from then on it slides).
	var placed: bool = false
	var picker: PickerScript = PickerScript.new()
	var row: ActionRowScript = ActionRowScript.new()
	var stepper: MenuStepperScript = MenuStepperScript.new()
	## The presses already heard, so the press that joined does nothing here.
	var picks: int = 0
	var leaves: int = 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0
		visible = false
		picker.position = Vector2(MARGIN, MARGIN + TITLE_HEIGHT)
		add_child(picker)
		row.position = Vector2(MARGIN, MARGIN + TITLE_HEIGHT + PickerScript.SIZE.y + ROW_GAP)
		add_child(row)

	func fit() -> void:
		size = Vector2(PickerScript.SIZE.x + MARGIN * 2.0, row.position.y + ActionRowScript.height() + MARGIN)

	func _draw() -> void:
		HudArt.flush_panel(self, Rect2(Vector2.ZERO, size), corner, seat, HudArt.GLASS_MENU)
		var font_size: int = UiText.size_of(UiText.Role.BODY)
		draw_string(UiText.font(), Vector2(MARGIN, MARGIN + 7.0), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, HudArt.TEXT)
		if picker.count() > 1:
			draw_string(UiText.font(), Vector2(MARGIN, MARGIN + 7.0), "%d/%d" % [picker.place(), picker.count()], HORIZONTAL_ALIGNMENT_RIGHT, PickerScript.SIZE.x, font_size, HudArt.TEXT_MUTED)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED:
			fit()
			queue_redraw()


var _events: EventsScript = null
var _input: InputManagerScript = null
var _selectors: Array[Selector] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for seat in PLAYER_COUNT:
		var selector := Selector.new()
		selector.name = "JoinSelector%d" % (seat + 1)
		selector.seat = seat
		_selectors.append(selector)
		add_child(selector)


func bind(events: EventsScript, input: InputManagerScript, registry: RegistryScript) -> void:
	_events = events
	_input = input if input != null else get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	for selector: Selector in _selectors:
		selector.picker.registry = registry
		selector.row.bind(_input)
		_sit(selector, selector.seat)
		selector.fit()
	if events != null:
		ViewLater.hear(events.wizard_choice_told, _on_wizard_choice_told)
		ViewLater.hear(events.seat_move_requested, _on_seat_move_requested)


## True while seat `seat` chooses: its presses are the selector's.
func is_open(seat: int) -> bool:
	return _selectors[seat].open


## Seat `seat`'s picker (for tests and screenshots).
func picker_of(seat: int) -> PickerScript:
	return _selectors[seat].picker


func shown_of(seat: int) -> float:
	return _selectors[seat].modulate.a


## A frame: the presses of the seats that choose, and each selector in its corner by `spots` (`SeatCorners.spots`).
func step(delta: float, spots: PackedInt32Array) -> void:
	for selector: Selector in _selectors:
		if selector.open and _input != null:
			_poll(selector, delta)
		var target: float = 1.0 if selector.open else 0.0
		if not selector.open and not selector.visible:
			continue
		selector.modulate.a = move_toward(selector.modulate.a, target, delta / FADE_SECONDS)
		selector.visible = selector.modulate.a > 0.0
		selector.picker.advance(delta)
		selector.row.step()
		var corner: int = SeatCornersScript.corner_of(spots[selector.seat])
		var at: Vector2 = SeatCornersScript.panel_spot(spots[selector.seat], size, selector.size)
		if selector.corner != corner:
			selector.corner = corner
			selector.queue_redraw()
		selector.position = SeatCornersScript.slide(selector.position, at) if selector.placed else at
		selector.placed = true


func _poll(selector: Selector, delta: float) -> void:
	var seat: int = selector.seat
	var way: int = selector.stepper.poll(_input, seat, delta, MenuStepperScript.HORIZONTAL).x
	if way != 0 and selector.picker.step_by(way):
		selector.queue_redraw()
	var picks: int = _input.get_press_count(seat, PICK)
	var leaves: int = _input.get_press_count(seat, LEAVE)
	var pick: bool = picks > selector.picks
	var leave: bool = leaves > selector.leaves
	selector.picks = picks
	selector.leaves = leaves
	if leave and _events != null:
		_events.seat_leave_requested.emit(seat)
	elif pick and _events != null and selector.picker.shown() != null and not selector.picker.may_pick():
		UiSoundsScript.send(_events, UiSoundsScript.DENY)
	elif pick and _events != null and selector.picker.choice() != PickerScript.NONE:
		_events.wizard_pick_requested.emit(seat, selector.picker.choice())
		UiSoundsScript.send(_events, UiSoundsScript.CHOOSE)


## `selector` is seat `seat`'s from now on.
func _sit(selector: Selector, seat: int) -> void:
	selector.seat = seat
	_selectors[seat] = selector
	selector.row.show_entries(seat, [ActionRowScript.entry(PICK, "Play"), ActionRowScript.entry(LEAVE, "Leave")] as Array[Dictionary])
	selector.queue_redraw()


## Two players who both choose change seats: each one's selector goes along, from where it is.
func _on_seat_move_requested(from: int, to: int) -> void:
	if from < 0 or from >= PLAYER_COUNT or to < 0 or to >= PLAYER_COUNT or not is_open(from) or not is_open(to):
		return
	var mover: Selector = _selectors[from]
	_sit(_selectors[to], from)
	_sit(mover, to)
	for seat: int in [from, to]:
		_hear_anew(_selectors[seat])


## Only what is pressed from now on counts.
func _hear_anew(selector: Selector) -> void:
	if _input == null:
		return
	selector.stepper.prime(_input, selector.seat)
	selector.picks = _input.get_press_count(selector.seat, PICK)
	selector.leaves = _input.get_press_count(selector.seat, LEAVE)


## Nobody chooses any more, nor sees it (the main menu): no answer comes for a run that is gone.
func close_all() -> void:
	for seat in PLAYER_COUNT:
		_on_wizard_choice_told(seat, [])
		_selectors[seat].visible = false
		_selectors[seat].modulate.a = 0.0


func _on_wizard_choice_told(seat: int, wizards: Array[KeptWizard]) -> void:
	if seat < 0 or seat >= PLAYER_COUNT:
		return
	var selector: Selector = _selectors[seat]
	var open: bool = not wizards.is_empty()
	if open:
		if not selector.open:
			selector.picker.forget()
		selector.picker.offer(wizards, seat)
		selector.queue_redraw()
	if open == selector.open:
		return
	selector.open = open
	if _input == null:
		return
	_input.set_captured(seat, open)
	if open:
		selector.visible = true
		selector.placed = false
		_hear_anew(selector)
