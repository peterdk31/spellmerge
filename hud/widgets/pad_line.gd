extends Label
## The pad line (owner, 2026-11-13): shown while the game stands stopped for a seat whose gamepad
## is unplugged, saying whose controller is gone and how to go on. It shows what `pad_wait_changed`
## says (co-op's: the waiting seats, a bit each), so every machine of a party and a replay show
## the same; hidden for none. How to go on is a row of glyphs (`action_row.gd`): the `join` button's
## glyph of the first waiting seat's own pad kind "on another controller", and the keyboard's, "for
## P1", never a button's name written in the words.
##
## It also says whose the pause menu is, for a moment (`tell_menu_owner`: another seat pressed Start
## while one works it, `panels.gd`), under the waiting lines: "P1 has the menu", fading in and out
## (Smooth, docs/STYLE.md) over NOTE_FADE of its NOTE_SECONDS, on real time (`step`, every frame).
##
## Display only: it reads no input (`core/input` gives the seat its gamepad back, and the pause menu
## lets a waiting seat leave).

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const ActionRowScript := preload("res://hud/widgets/action_row.gd")

const SEATS: int = 4
const FONT_SIZE: int = 8
const OUTLINE: int = 3
## A line for each waiting seat, then what to do.
const SEAT_TEXT: String = "P%d: controller disconnected"
const WAIT_TEXT: String = "The game is paused. Plug it back in, or press"
## The glyph row's words: after the pad's `join` glyph, and after the keyboard's.
const ANOTHER_TEXT: String = "on another controller,"
const KEYBOARD_TEXT: String = "for P1"
## The button a waiting seat is taken back with (`core/input`: A or Start on a pad, Enter on the keyboard).
const JOIN_ACTION: StringName = &"join"
## Whose the pause menu is.
const OWNER_TEXT: String = "P%d has the menu"
## How long the owner's note shows, and how long it takes to fade in and out of that, in seconds.
const NOTE_SECONDS: float = 1.6
const NOTE_FADE: float = 0.2
## The gap between the lines, the row and the note, and between the two glyph rows, in pixels.
const GAP: float = 2.0
const ROW_GAP: float = 7.0

var _input: InputManagerScript = null
## The glyph row of how to go on, and the row of the keyboard's glyph after it.
var _row: ActionRowScript = null
var _keys_row: ActionRowScript = null
## The owner's note and its seconds left (0: none).
var _note: Label = null
var _note_left: float = 0.0
var _waiting: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(self)
	_row = ActionRowScript.new()
	_row.name = "HowRow"
	add_child(_row)
	_keys_row = ActionRowScript.new()
	_keys_row.name = "KeysRow"
	add_child(_keys_row)
	_note = Label.new()
	_note.name = "OwnerNote"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style(_note)
	_note.visible = false
	add_child(_note)
	if _input != null:
		_row.bind(_input)
		_keys_row.bind(_input)
	visible = false


static func _style(label: Label) -> void:
	label.add_theme_font_size_override(&"font_size", FONT_SIZE)
	label.add_theme_constant_override(&"outline_size", OUTLINE)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)


## Hear `events`; `input` draws the glyphs (null: the "PlayerInput" autoload, found in the tree).
func bind(events: EventsScript, input: InputManagerScript = null) -> void:
	_input = input
	if _input == null and is_inside_tree():
		_input = get_node_or_null(^"/root/PlayerInput") as InputManagerScript
	if _row != null and _input != null:
		_row.bind(_input)
		_keys_row.bind(_input)
	if _input != null and not _input.glyph_kind_changed.is_connected(_on_kind_changed):
		# A device joining, leaving or handed over: the keyboard's glyph may be another seat's now.
		_input.glyph_kind_changed.connect(_on_kind_changed)
	if events != null:
		ViewLater.hear(events.pad_wait_changed, show_seats)


## The lines for the waiting `seats` (a bit each); hidden for none.
func show_seats(seats: int) -> void:
	_waiting = seats
	var lines: PackedStringArray = PackedStringArray()
	var first: int = -1
	for seat in SEATS:
		if seats & (1 << seat) != 0:
			lines.append(SEAT_TEXT % (seat + 1))
			if first < 0:
				first = seat
	if not lines.is_empty():
		lines.append(WAIT_TEXT)
	text = "\n".join(lines)
	if _row != null:
		var how: Array[Dictionary] = []
		var keys: Array[Dictionary] = []
		if first >= 0:
			how.append(ActionRowScript.entry(JOIN_ACTION, ANOTHER_TEXT))
			keys.append(ActionRowScript.entry(JOIN_ACTION, KEYBOARD_TEXT))
		# The waiting seat's own pad kind; the keyboard's glyph from a seat on no pad (one with none
		# counts as on the keyboard, `InputManager.glyph_kind`).
		_row.show_entries(maxi(first, 0), how, false)
		_keys_row.show_entries(_keyboard_seat(), keys, false)
	_lay_out()


func _on_kind_changed(_player: int) -> void:
	if _waiting != 0:
		show_seats(_waiting)


## The menu is seat `seat`'s: say so for NOTE_SECONDS (another seat pressed Start).
func tell_menu_owner(seat: int) -> void:
	if seat < 0 or seat >= SEATS or _note == null:
		return
	_note.text = OWNER_TEXT % (seat + 1)
	_note_left = NOTE_SECONDS
	_lay_out()


## Seconds the owner's note still shows (for tests).
func note_left() -> float:
	return _note_left


## The owner's note's words (empty: none showing; for tests).
func note_text() -> String:
	return _note.text if _note != null and _note.visible else ""


## The row of how to go on (for tests).
func how_row() -> ActionRowScript:
	return _row


## A frame of the owner's note's fade, `delta` real seconds on (every frame, by the panels).
func step(delta: float) -> void:
	if _row != null and (_row.is_moving() or _keys_row.is_moving()):
		# A device changed: the glyph rows ease to their new widths.
		_row.step()
		_keys_row.step()
		_lay_out()
	if _note_left <= 0.0:
		return
	_note_left = maxf(_note_left - delta, 0.0)
	var into: float = NOTE_SECONDS - _note_left
	_note.modulate.a = clampf(minf(into, _note_left) / NOTE_FADE, 0.0, 1.0) if NOTE_FADE > 0.0 else 1.0
	if _note_left <= 0.0:
		_lay_out()


## A seat on no pad, whose glyphs are the keyboard's (the seat on the keyboard, else one with no device).
func _keyboard_seat() -> int:
	if _input == null:
		return 0
	for seat in SEATS:
		if not _input.is_joined(seat) or _input.device_of(seat) == InputManagerScript.KEYBOARD:
			return seat
	return 0


## The lines, the glyph rows under them (side by side, centred) and the note under those.
func _lay_out() -> void:
	var waiting: bool = text != ""
	var noting: bool = _note != null and _note_left > 0.0
	visible = waiting or noting
	if _row == null:
		return
	var font: Font = get_theme_font(&"font")
	var line: float = ceilf(font.get_height(FONT_SIZE)) if font != null else float(FONT_SIZE)
	var lines: int = text.count("\n") + 1 if waiting else 0
	var width: float = 0.0
	if font != null:
		for part: String in text.split("\n"):
			width = maxf(width, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var y: float = float(lines) * line
	_row.visible = waiting
	_keys_row.visible = waiting
	var rows: float = 0.0
	if waiting:
		rows = _row.width_now() + ROW_GAP + _keys_row.width_now()
		width = maxf(width, rows)
		y += GAP
	var note_size: Vector2 = _note.get_combined_minimum_size() if noting else Vector2.ZERO
	width = ceilf(maxf(width, note_size.x))
	custom_minimum_size.x = width
	# Centred in the line as it stands (it grows both ways from the top middle, never shrinking at once).
	width = maxf(width, size.x)
	if waiting:
		var left: float = roundf((width - rows) * 0.5)
		_row.position = Vector2(left, y)
		_keys_row.position = Vector2(left + _row.width_now() + ROW_GAP, y)
		y += ActionRowScript.height() + GAP
	_note.visible = noting
	if noting:
		_note.position = Vector2(roundf((width - note_size.x) * 0.5), y)
		y += note_size.y
	custom_minimum_size = Vector2(custom_minimum_size.x, ceilf(y))
