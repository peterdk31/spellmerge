extends Button
## One row of a page menu in the flat look (HUD redesign H4a, the owner's "Rail" of 2026-12-07;
## hud/README.md, "The flat look"): its words at the left and, at the right, what it is set to, drawn
## in code at the art's detail (`HudArt`). Its `text` is its words, "Label: value" (the menu writes
## them with `show_words`; nothing else is kept), and what the value is drawn as is the menu's choice:
##
##     row.show_words("Fog: On")
##     row.set_choices(["Off", "On"])      # a segmented choice: Off | On, the chosen cell filled
##     row.add_track(0, 100, 10, 80)        # or a slider: its value's word and a flat track
##     row.set_focused(true)                # the gold focus ring eases in (`step`)
##
## With neither it is a plain row: its words alone (the pause menu's main page). A choice of more
## than MAX_SEGMENTS words shows only the chosen one, in its cell (the word says which). A value
## longer than its choice ("Auto (Medium)", "On (next start)") shows the rest as a note before the
## cells. A greyed row (`disabled`) draws its words and its choice dim.
##
## Nothing by colour alone: the focused row has the gold ring round it and a faint fill; the chosen
## cell its fill, its foot and its brighter word; a slider its value in words. **Smooth**: the ring
## fades in and out (`HudArt.focus_ease`), a greyed row fades to grey and back, the chosen cell
## slides to its new place and the words cross-fade, the track's fill eases to its new length, all over a few frames by the view's own
## time (drawing only: the menu works while the game is paused). It steps only while something
## moves, and measures its words only when they, its choices or the text size change (never a
## frame). Draw order: shapes, then text. The words are the thin face's body role (`UiText`), so the
## row follows the Text size setting: `measure` sets its height again (the menu calls it before it
## lays its rows out) and it measures again on NOTIFICATION_THEME_CHANGED.
##
## The Button draws nothing of its own (the theme's `RailRow`: no box, its own text clear); it stays
## a Button for UIFocus (`disabled`, one list).

const HudArt := preload("res://hud/widgets/hud_art.gd")

## The room at either end of the row, between its words and its value, and over and under its words.
const PAD_X: float = 6.0
const GAP: float = 8.0
const PAD_Y: float = 2.0
## A cell's padding either side of its word, and over and under it.
const CELL_PAD_X: float = 4.0
const CELL_PAD_Y: float = 1.0
## The most cells a choice shows; with more words only the chosen one.
const MAX_SEGMENTS: int = 4
## A slider's track: this wide, its knob this wide, and the room between its value's word and it.
const TRACK_WIDTH: float = 48.0
const KNOB: float = 1.0
const TRACK_GAP: float = 6.0
## How long the chosen cell, the words and a track's fill take to move to a new value.
const MOVE_SECONDS: float = 0.1
## The focused row's faint fill.
const FOCUS_FILL: Color = Color(1.0, 1.0, 1.0, 0.06)
## The track under a slider's fill.
const TRACK: Color = Color(1.0, 1.0, 1.0, 0.16)
## Between the words and the value.
const SEPARATOR: String = ": "

## The words a choice offers (empty: none).
var _choices: Array[String] = []
## The slider shown (null: none): its value is the row's, the menu moves it.
var _track: Range = null
var _focus: float = 0.0
var _focused: bool = false
## How greyed it is drawn (0 to 1): eases toward `disabled`.
var _dim: float = 0.0
## The value last shown, the one before it, and how far the move between them is (0 to 1): the
## chosen cell's place and the track's fill when it began.
var _shown_value: String = ""
var _from_value: String = ""
## The choice the value moves from (its words fade out).
var _was_chosen: int = -1
var _move: float = 1.0
var _from_cell: Rect2 = Rect2()
var _from_fill: float = 0.0
## The track's fill share last drawn (a new value's fill eases from it).
var _last_fill: float = 0.0
## Measured when the words, the choices or the text size change, never while drawing: the label,
## the value, its chosen choice and note, each word's width, each cell's width and all of them.
var _label: String = ""
var _value: String = ""
var _chosen: int = -1
var _note: String = ""
var _label_width: float = 0.0
var _value_width: float = 0.0
var _note_width: float = 0.0
var _cell_widths: PackedFloat32Array = PackedFloat32Array()
var _cells_width: float = 0.0


func _init() -> void:
	theme_type_variation = &"RailRow"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_text = true
	set_process(false)


func _ready() -> void:
	measure()


func _notification(what: int) -> void:
	# Not before it is ready: it hears this as it enters the tree too, and `_ready` measures it then.
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		measure()


## The words a choice offers, in the order its cells show them ("Off", "On").
func set_choices(words: Array[String]) -> void:
	_choices = words.duplicate()
	_remember()


func choices() -> Array[String]:
	return _choices.duplicate()


## A slider from `low` to `high` by `step` at `value`, drawn as a flat track; the menu moves it
## (`track().value`). Returns it (named "Bar").
func add_track(low: float, high: float, step: float, value: float) -> Range:
	var bar := HSlider.new()
	bar.name = "Bar"
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.value = value
	bar.editable = false
	bar.focus_mode = Control.FOCUS_NONE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Its value only: the row draws it.
	bar.visible = false
	add_child(bar)
	_track = bar
	_last_fill = _fill_share()
	bar.value_changed.connect(_on_track_moved)
	_remember()
	return bar


func track() -> Range:
	return _track


## The focus ring on (`true`) or off; it eases there (`step`).
func set_focused(on: bool) -> void:
	if on == _focused:
		return
	_focused = on
	_wake()


func is_focused() -> bool:
	return _focused


## How strong the focus ring is drawn now (0 to 1).
func focus_strength() -> float:
	return _focus


## How greyed the row is drawn now (0 to 1).
func dim_amount() -> float:
	return _dim


## Whether the ring, the grey, the chosen cell or the track is still moving.
func is_moving() -> bool:
	return _move < 1.0 or _focus != (1.0 if _focused else 0.0) or _dim != (1.0 if disabled else 0.0)


## The row's height set from its words' line at the text size now, and its words measured again.
func measure() -> void:
	custom_minimum_size.y = row_height()
	_remember()


## The row's height: its words' line and PAD_Y over and under them, whole layout pixels.
func row_height() -> float:
	return ceilf(_font().get_height(_font_size())) + 2.0 * (PAD_Y + CELL_PAD_Y)


## How wide the row must be for the longest of `texts` (its words with each value it may show).
func width_for(texts: Array[String]) -> float:
	var widest: float = 0.0
	for each in texts:
		var parts: PackedStringArray = _split(each)
		var value_width: float = _value_width_of(parts[1]) if parts[1] != "" else 0.0
		widest = maxf(widest, _text_width(parts[0]) + (GAP + value_width if value_width > 0.0 else 0.0))
	return ceilf(widest + 2.0 * PAD_X)


## The row's words before its value ("Fog"), and its value ("On"; empty for a plain row).
func label() -> String:
	return _label


func value() -> String:
	return _value


## Show `words` ("Label: value"): a new value's cell, words and fill move to it from where they are
## drawn now (at once while the row is hidden).
func show_words(words: String) -> void:
	if words == text:
		return
	text = words
	var was_cell: Rect2 = _chosen_rect()
	var was_chosen: int = _chosen
	_remember()
	if _value == _shown_value:
		return
	if _shown_value != "" and is_visible_in_tree():
		var e: float = _eased(_move)
		_from_cell = _lerp_rect(_from_cell, was_cell, e)
		_from_fill = lerpf(_from_fill, _last_fill, e)
		_from_value = _shown_value
		_was_chosen = was_chosen
		_move = 0.0
		_wake()
	else:
		_move = 1.0
	_shown_value = _value


## Move the ring, the grey and the value on by `delta` seconds (`_process` calls it; tests call it
## directly).
func step(delta: float) -> void:
	_focus = HudArt.focus_ease(_focus, _focused, delta)
	_dim = HudArt.focus_ease(_dim, disabled, delta)
	if _move < 1.0:
		_move = minf(1.0, _move + minf(delta, MOVE_SECONDS / 3.0) / MOVE_SECONDS)
	queue_redraw()
	if not is_moving():
		set_process(false)


func _process(delta: float) -> void:
	step(delta)


func _wake() -> void:
	queue_redraw()
	set_process(is_moving())


## The words split and measured again (the words, the choices or the text size changed).
func _remember() -> void:
	var parts: PackedStringArray = _split(text)
	_label = parts[0]
	_value = parts[1]
	_chosen = _chosen_of(_value)
	_note = _value.substr(_choices[_chosen].length()).strip_edges() if _chosen >= 0 else ""
	_label_width = _text_width(_label)
	_value_width = _text_width(_value)
	_note_width = _text_width(_note) if _note != "" else 0.0
	_cell_widths = _widths_of_cells()
	_cells_width = 0.0
	for width in _cell_widths:
		_cells_width += width
	queue_redraw()


## "Label: value" split at its first separator; a row with neither a choice nor a track is its words
## alone (the main page's "Leave game: P2 (no controller)").
func _split(words: String) -> PackedStringArray:
	var at: int = words.find(SEPARATOR)
	if at < 0 or (_choices.is_empty() and _track == null):
		return PackedStringArray([words, ""])
	return PackedStringArray([words.substr(0, at), words.substr(at + SEPARATOR.length())])


func _font() -> Font:
	return UiText.font()


func _font_size() -> int:
	return UiText.size_of(UiText.Role.BODY)


func _text_width(words: String) -> float:
	return ceilf(_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x)


## The chosen choice of `shown` (its index in the choices: the word it is or starts with), or -1.
func _chosen_of(shown: String) -> int:
	for at in _choices.size():
		if shown == _choices[at] or shown.begins_with(_choices[at] + " "):
			return at
	return -1


## What `shown` adds after its choice's word ("(Medium)"), or "".
func _note_of(shown: String) -> String:
	var at: int = _chosen_of(shown)
	return shown.substr(_choices[at].length()).strip_edges() if at >= 0 else ""


func _segmented() -> bool:
	return _choices.size() > 1 and _choices.size() <= MAX_SEGMENTS


## Each cell's width (a single cell: as wide as the widest word, so it never jumps).
func _widths_of_cells() -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	if _choices.is_empty():
		return widths
	if _segmented():
		for word in _choices:
			widths.append(_text_width(word) + 2.0 * CELL_PAD_X)
	else:
		var widest: float = 0.0
		for word in _choices:
			widest = maxf(widest, _text_width(word))
		widths.append(widest + 2.0 * CELL_PAD_X)
	return widths


## How wide value `shown` is drawn.
func _value_width_of(shown: String) -> float:
	if _track != null:
		return _text_width(shown) + TRACK_GAP + TRACK_WIDTH
	if _choices.is_empty():
		return _text_width(shown)
	var note: String = _note_of(shown)
	return _cells_width + (_text_width(note) + TRACK_GAP if note != "" else 0.0)


## The cells' height and top, and where the first starts.
func _cell_tall() -> float:
	return ceilf(_font().get_height(_font_size())) + 2.0 * CELL_PAD_Y


func _cells_left() -> float:
	return size.x - PAD_X - _cells_width


## Cell `at`'s rect, right-aligned in the row.
func _cell_rect(at: int) -> Rect2:
	var x: float = _cells_left()
	for before in at:
		x += _cell_widths[before]
	var tall: float = _cell_tall()
	return Rect2(x, floorf((size.y - tall) / 2.0), _cell_widths[at], tall)


## The chosen cell's rect for the value shown, or an empty one.
func _chosen_rect() -> Rect2:
	if _cell_widths.is_empty():
		return Rect2()
	if not _segmented():
		return _cell_rect(0)
	return _cell_rect(_chosen) if _chosen >= 0 else Rect2()


## The track's fill share for the slider now (0 to 1).
func _fill_share() -> float:
	if _track == null or _track.max_value <= _track.min_value:
		return 0.0
	return clampf((_track.value - _track.min_value) / (_track.max_value - _track.min_value), 0.0, 1.0)


## The slider moved: its fill eases there from where it is drawn (its words may not change).
func _on_track_moved(_moved: float) -> void:
	if is_visible_in_tree():
		var e: float = _eased(_move)
		_from_fill = lerpf(_from_fill, _last_fill, e)
		_from_cell = _lerp_rect(_from_cell, _chosen_rect(), e)
		_was_chosen = _chosen
		_move = 0.0
		_wake()
	else:
		_from_fill = _fill_share()
		_last_fill = _from_fill
	queue_redraw()


## Eased out: quick away, settling in.
static func _eased(t: float) -> float:
	var left: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - left * left * left


static func _lerp_rect(from: Rect2, to: Rect2, e: float) -> Rect2:
	if from.size == Vector2.ZERO:
		return to
	var left: float = lerpf(from.position.x, to.position.x, e)
	var right: float = lerpf(from.end.x, to.end.x, e)
	# Whole art pixels, so the cell's edges stay on the picture's pixels.
	left = roundf(left / HudArt.A) * HudArt.A
	right = roundf(right / HudArt.A) * HudArt.A
	return Rect2(left, to.position.y, right - left, to.size.y)


## A word's colour `dim` of the way to greyed.
func _greyed(color: Color) -> Color:
	return color.lerp(HudArt.TEXT_DIM, _dim)


func _draw() -> void:
	if _dim != (1.0 if disabled else 0.0) and not is_processing():
		# Greyed or back (the menu set `disabled`): it eases there.
		set_process(true)
	var whole := Rect2(Vector2.ZERO, size)
	var e: float = _eased(_move)
	var moving: bool = _move < 1.0
	var font: Font = _font()
	var font_size: int = _font_size()
	var baseline: float = roundf((size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(font_size))
	var track_x: float = size.x - PAD_X - TRACK_WIDTH
	var cell := Rect2()
	# Shapes: the focus's fill and ring, then the value's cells or track.
	if _focus > 0.0:
		draw_rect(whole.grow(-HudArt.A), Color(FOCUS_FILL, FOCUS_FILL.a * _focus))
		HudArt.focus_ring(self, whole.grow(-HudArt.A), _focus)
	if _track != null:
		var track_y: float = floorf(size.y / 2.0)
		_last_fill = _fill_share()
		var drawn_fill: float = lerpf(_from_fill, _last_fill, e) if moving else _last_fill
		HudArt.hairline(self, Vector2(track_x, track_y), TRACK_WIDTH, TRACK)
		var length: float = roundf(drawn_fill * TRACK_WIDTH / HudArt.A) * HudArt.A
		HudArt.accent_bar(self, Vector2(track_x, track_y - HudArt.A), length, _greyed(HudArt.GOLD if _focused else HudArt.TEXT_MUTED))
		draw_rect(Rect2(track_x + minf(length, TRACK_WIDTH - KNOB), track_y - 2.0, KNOB, 4.0 + HudArt.A), _greyed(HudArt.TEXT))
	elif not _cell_widths.is_empty():
		var to_cell: Rect2 = _chosen_rect()
		cell = _lerp_rect(_from_cell, to_cell, e) if moving else to_cell
		if _segmented():
			for at in _cell_widths.size():
				HudArt.segment(self, _cell_rect(at), false, false)
		if cell.size != Vector2.ZERO:
			HudArt.segment(self, cell, true, _focused and not disabled)
	# Then the words: the label, then the value's.
	draw_string(font, Vector2(PAD_X, baseline), _label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _greyed(HudArt.TEXT))
	if _track != null:
		draw_string(font, Vector2(track_x - TRACK_GAP - _value_width, baseline), _value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _greyed(HudArt.TEXT_MUTED))
	elif not _cell_widths.is_empty():
		var was: int = _was_chosen if moving else _chosen
		if _segmented():
			var x: float = _cells_left()
			for at in _choices.size():
				var bright: float = (e if at == _chosen else 0.0) + (1.0 - e if at == was else 0.0)
				var word_color: Color = _greyed(HudArt.TEXT_DIM.lerp(HudArt.TEXT, clampf(bright, 0.0, 1.0)))
				draw_string(font, Vector2(x + CELL_PAD_X, baseline), _choices[at], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, word_color)
				x += _cell_widths[at]
		else:
			# One cell: the old word fades out as the new one fades in.
			var color: Color = _greyed(HudArt.TEXT)
			var at_word := Vector2(cell.position.x + CELL_PAD_X, baseline)
			if moving and was >= 0 and was != _chosen:
				draw_string(font, at_word, _choices[was], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, 1.0 - e))
				color = Color(color, e)
			draw_string(font, at_word, _choices[_chosen] if _chosen >= 0 else _value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		if _note != "":
			draw_string(font, Vector2(_cells_left() - TRACK_GAP - _note_width, baseline), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _greyed(HudArt.TEXT_MUTED))
	elif _value != "":
		draw_string(font, Vector2(size.x - PAD_X - _value_width, baseline), _value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _greyed(HudArt.TEXT_MUTED))
