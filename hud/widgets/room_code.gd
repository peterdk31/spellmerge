extends Control
## The code others join this party by (the owner, 2026-12-30: "select online which then shows the code"), as the
## pause menu's Online page (`Lay.TALL`, with who is there) and the start screen (`Lay.WIDE`, one row) show it: five
## large cells to read aloud, what to do with them, and how long the code still works. It shows what the bus says of
## the room (`online_room_changed`) and knows no network; what became of a room is worded by `online_words.gd`.
##
## Smooth: a part that changes (a cell's letter, a line, who is there) fades from the one look to the other, never the
## rest. Drawing in real time only; it takes no input and allocates only as something changes.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const OnlineWords := preload("res://hud/widgets/online_words.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

enum Lay { TALL, WIDE }

const CELLS: int = 5
const SEATS: int = 4
## By Lay: a cell, the room between two, and its letter's font size (the game's pixel font).
const CELL: Array[Vector2] = [Vector2(28.0, 34.0), Vector2(22.0, 30.0)]
const CELL_GAP: float = 4.0
const LETTER: Array[int] = [24, 16]
const LINE_GAP: float = 5.0
const SIDE_GAP: float = 10.0
## Between two seats of the row that says who is there, and from a seat's mark to its word.
const WHO_GAP: float = 12.0
const MARK_GAP: float = 4.0
const FADE_SECONDS: float = 0.15

const HOW: String = "Others type this code at Join online."
const MAKING: String = "Getting a code..."
const MINUTES: String = "Works for %d more minutes."
const ONE_MINUTE: String = "Works for 1 more minute."
const LAST_MINUTE: String = "Works for less than a minute."
const HERE: String = "here"
const ONLINE: String = "online"

## The room's state changed (`online_room_changed`'s ROOM_ names).
signal state_changed()


## One look: the cells' letters, the lines round them, and by seat who is there ("": nobody).
class Look:
	extends RefCounted
	var code: String = ""
	var lines: PackedStringArray = PackedStringArray(["", "", ""])
	var who: PackedStringArray = PackedStringArray(["", "", "", ""])

	func is_same(other: Look) -> bool:
		return code == other.code and lines == other.lines and who == other.who


var lay: Lay = Lay.TALL
## How the room stands, by the bus's names. Read only.
var state: StringName = EventsScript.ROOM_SHUT
## One line more under the code while there is one ("": none). Set while it does not show.
var note: String = ""

var _input: InputManagerScript = null
var _code: String = ""
var _reason: StringName = &""
## The seconds the code still works (below 0: no end).
var _left: float = -1.0
var _was: Look = Look.new()
var _now: Look = Look.new()
## How far `_was` has become `_now`, 0 to 1.
var _share: float = 1.0


func _init(laid: Lay = Lay.TALL) -> void:
	lay = laid
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	custom_minimum_size = full_size()


func bind(events: EventsScript, input: InputManagerScript) -> void:
	_input = input
	if events != null:
		ViewLater.hear(events.online_room_changed, _on_room_changed)


## Whether others can join, or soon can.
func is_open() -> bool:
	return state == EventsScript.ROOM_MAKING or state == EventsScript.ROOM_OPEN


## The room it takes at the text size now.
func full_size() -> Vector2:
	var cells: Vector2 = _cells_size()
	var line: float = _line_height()
	if lay == Lay.WIDE:
		return Vector2(cells.x + SIDE_GAP + maxf(_text_width(HOW), _text_width(note)), maxf(cells.y, 3.0 * line))
	return Vector2(maxf(cells.x, _text_width(HOW)), cells.y + (3.0 if note == "" else 4.0) * (line + LINE_GAP) + LINE_GAP)


## What it shows, or is fading to (tests and screenshots read it).
func shown() -> Look:
	return _now


## A menu that shows it opens: it stands as it is, at once.
func show_at_once() -> void:
	_now = _look()
	_was = _now
	_share = 1.0
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		custom_minimum_size = full_size()
		queue_redraw()


func _on_room_changed(now: StringName, code: String, left_s: int, reason: StringName) -> void:
	state = now
	_code = OnlineWhy.room_code(code)
	_left = float(left_s)
	_reason = reason
	state_changed.emit()


func _process(delta: float) -> void:
	# The code grows old whether or not anybody looks at it.
	if _left > 0.0:
		_left = maxf(_left - delta, 0.0)
	if not is_visible_in_tree():
		return
	step(delta)


## A frame of its look.
func step(delta: float) -> void:
	if _share < 1.0:
		_share = minf(_share + delta / FADE_SECONDS, 1.0)
		queue_redraw()
		return
	var next: Look = _look()
	if not next.is_same(_now):
		_was = _now
		_now = next
		_share = 0.0


func _look() -> Look:
	var look := Look.new()
	var open: bool = state == EventsScript.ROOM_OPEN
	look.code = _code if open else ""
	if open:
		look.lines = PackedStringArray([HOW, time_left(_left), note])
	elif state == EventsScript.ROOM_GONE:
		look.lines[0] = OnlineWords.said(_reason, {})
	else:
		look.lines[0] = MAKING
	if lay == Lay.TALL and _input != null:
		for seat in SEATS:
			if _input.is_joined(seat):
				look.who[seat] = ONLINE if InputManagerScript.is_virtual(_input.device_of(seat)) else HERE
	return look


## `seconds` of a code as words ("" for one with no end).
static func time_left(seconds: float) -> String:
	if seconds < 0.0:
		return ""
	var minutes: int = ceili(seconds / 60.0)
	if seconds <= 60.0:
		return LAST_MINUTE
	return MINUTES % minutes if minutes > 1 else ONE_MINUTE


func _draw() -> void:
	var cells: Vector2 = _cells_size()
	var line: float = _line_height()
	if lay == Lay.WIDE:
		_draw_cells(Vector2.ZERO)
		var top: float = roundf((size.y - 3.0 * line) * 0.5)
		for index in 3:
			_draw_line(index, cells.x + SIDE_GAP, top + index * line, false)
		return
	_draw_line(0, 0.0, 0.0, true)
	var y: float = line + LINE_GAP
	_draw_cells(Vector2(roundf((size.x - cells.x) * 0.5), y))
	y += cells.y + LINE_GAP
	_draw_line(1, 0.0, y, true)
	_draw_line(2, 0.0, y + line + LINE_GAP, true)
	_draw_who(y + (1.0 if note == "" else 2.0) * (line + LINE_GAP) + LINE_GAP)


func _draw_cells(at: Vector2) -> void:
	var cell: Vector2 = CELL[lay]
	var font: Font = ThemeDB.fallback_font
	var drop: float = roundf((cell.y + font.get_ascent(LETTER[lay]) - font.get_descent(LETTER[lay])) * 0.5)
	for i in CELLS:
		var rect := Rect2(at + Vector2(i * (cell.x + CELL_GAP), 0.0), cell)
		HudArt.flat_tile(self, rect, HudArt.TILE_FILL)
		_fade(_was.code.substr(i, 1), _now.code.substr(i, 1), func(letter: String, alpha: float) -> void:
			var wide: float = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTER[lay]).x
			draw_string(font, rect.position + Vector2(roundf((cell.x - wide) * 0.5), drop), letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, LETTER[lay], Color(HudArt.TEXT, alpha)))


func _draw_line(index: int, x: float, y: float, centred: bool) -> void:
	var bright: Color = HudArt.TEXT if index == 0 else HudArt.TEXT_MUTED
	_fade(_was.lines[index], _now.lines[index], func(text: String, alpha: float) -> void:
		var from: float = roundf((size.x - _text_width(text)) * 0.5) if centred else x
		_text(Vector2(from, y), text, Color(bright, alpha)))


func _draw_who(y: float) -> void:
	var same: bool = _was.who == _now.who
	_draw_seats(_now.who, y, 1.0 if same else _share)
	if not same:
		_draw_seats(_was.who, y, 1.0 - _share)


func _draw_seats(who: PackedStringArray, y: float, alpha: float) -> void:
	var wide: float = -WHO_GAP
	for seat in SEATS:
		wide += _seat_width(seat, who[seat])
	var x: float = roundf((size.x - wide) * 0.5)
	for seat in SEATS:
		if who[seat] == "":
			continue
		var light: Color = Color(HudArt.player_ramp(seat)[HudArt.LIGHT], alpha)
		HudArt.seat_mark(self, Vector2(x, y), Vector2.ONE, seat, light)
		_text(Vector2(x + _mark_width(seat) + MARK_GAP, y), who[seat], Color(HudArt.TEXT_MUTED, alpha))
		x += _seat_width(seat, who[seat])


static func _mark_width(seat: int) -> float:
	return HudArt.MARK_ARM + HudArt.PIP_GAP + HudArt.PIP_STEP * seat + HudArt.PIP


func _seat_width(seat: int, word: String) -> float:
	return _mark_width(seat) + MARK_GAP + _text_width(word) + WHO_GAP if word != "" else 0.0


## `draw(text, alpha)` for what stays, or for the old going and the new coming.
func _fade(was: String, now: String, draw_one: Callable) -> void:
	if was == now:
		if now != "":
			draw_one.call(now, 1.0)
		return
	if was != "":
		draw_one.call(was, 1.0 - _share)
	if now != "":
		draw_one.call(now, _share)


func _text(at: Vector2, text: String, color: Color) -> void:
	var font: Font = UiText.font()
	var face: int = UiText.size_of(UiText.Role.BODY)
	draw_string(font, at + Vector2(0.0, roundf(font.get_ascent(face))), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, face, color)


func _cells_size() -> Vector2:
	return Vector2(CELLS * CELL[lay].x + (CELLS - 1) * CELL_GAP, CELL[lay].y)


func _line_height() -> float:
	return ceilf(UiText.font().get_height(UiText.size_of(UiText.Role.BODY)))


func _text_width(text: String) -> float:
	return ceilf(UiText.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiText.size_of(UiText.Role.BODY)).x)
