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
## fades in and out (`HudArt.focus_ease`), the chosen cell slides to its new place and the words
## cross-fade, the track's fill eases to its new length, all over a few frames by the view's own
## time (drawing only: the menu works while the game is paused). It steps only while something
## moves. Draw order: shapes, then text. The words are the thin face's body role (`UiText`), so the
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
## The value last drawn, and the chosen cell's and the track's place as they move to it (from, to,
## how far: 0 to 1).
var _shown_value: String = ""
var _from_value: String = ""
var _move: float = 1.0
var _from_cell: Rect2 = Rect2()
var _from_fill: float = 0.0
## The track's fill share last drawn (a new value's fill eases from it).
var _last_fill: float = 0.0


func _init() -> void:
	theme_type_variation = &"RailRow"
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_text = true
	set_process(false)


func _ready() -> void:
	measure()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_inside_tree():
		measure()


## The words a choice offers, in the order its cells show them ("Off", "On").
func set_choices(words: Array[String]) -> void:
	_choices = words.duplicate()
	queue_redraw()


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
	bar.value_changed.connect(_on_track_moved)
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


## Whether the ring, the chosen cell or the track is still moving.
func is_moving() -> bool:
	return _move < 1.0 or _focus != (1.0 if _focused else 0.0)


## The row's height set from its words' line at the text size now.
func measure() -> void:
	custom_minimum_size.y = row_height()
	queue_redraw()


## The row's height: its words' line and PAD_Y over and under them, whole layout pixels.
func row_height() -> float:
	return ceilf(_font().get_height(_font_size())) + 2.0 * (PAD_Y + CELL_PAD_Y)


## How wide the row must be for the longest of `texts` (its words with each value it may show).
func width_for(texts: Array[String]) -> float:
	var widest: float = 0.0
	for each in texts:
		var parts: PackedStringArray = _split(each)
		var value_width: float = _value_width(parts[1]) if parts[1] != "" else 0.0
		widest = maxf(widest, _text_width(parts[0]) + (GAP + value_width if value_width > 0.0 else 0.0))
	return ceilf(widest + 2.0 * PAD_X)


## The row's words before its value ("Fog"), and its value ("On"; empty for a plain row).
func label() -> String:
	return _split(text)[0]


func value() -> String:
	return _split(text)[1]


## Move the ring and the value on by `delta` seconds (`_process` calls it; tests call it directly).
func step(delta: float) -> void:
	_focus = HudArt.focus_ease(_focus, _focused, delta)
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
func _cell_widths() -> PackedFloat32Array:
	var widths := PackedFloat32Array()
	if _segmented():
		for word in _choices:
			widths.append(_text_width(word) + 2.0 * CELL_PAD_X)
	else:
		var widest: float = 0.0
		for word in _choices:
			widest = maxf(widest, _text_width(word))
		widths.append(widest + 2.0 * CELL_PAD_X)
	return widths


func _cells_width() -> float:
	var total: float = 0.0
	for width in _cell_widths():
		total += width
	return total


## How wide value `shown` is drawn.
func _value_width(shown: String) -> float:
	if _track != null:
		return _text_width(shown) + TRACK_GAP + TRACK_WIDTH
	if _choices.is_empty():
		return _text_width(shown)
	var note: String = _note_of(shown)
	return _cells_width() + (_text_width(note) + TRACK_GAP if note != "" else 0.0)


## The cells' rects, right-aligned in the row.
func _cell_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var widths: PackedFloat32Array = _cell_widths()
	var tall: float = ceilf(_font().get_height(_font_size())) + 2.0 * CELL_PAD_Y
	var top: float = floorf((size.y - tall) / 2.0)
	var x: float = size.x - PAD_X - _cells_width()
	for width in widths:
		rects.append(Rect2(x, top, width, tall))
		x += width
	return rects


## The chosen cell's rect for `shown`, or an empty one.
func _chosen_rect(shown: String) -> Rect2:
	var rects: Array[Rect2] = _cell_rects()
	if not _segmented():
		return rects[0] if not rects.is_empty() else Rect2()
	var at: int = _chosen_of(shown)
	return rects[at] if at >= 0 else Rect2()


## The track's fill share for the slider now (0 to 1).
func _fill_share() -> float:
	if _track == null or _track.max_value <= _track.min_value:
		return 0.0
	return clampf((_track.value - _track.min_value) / (_track.max_value - _track.min_value), 0.0, 1.0)


func _on_track_moved(_moved: float) -> void:
	queue_redraw()


## Eased out: quick away, settling in.
static func _eased(t: float) -> float:
	var left: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - left * left * left


## Show `words` ("Label: value"): a new value's cell, words and fill move to it from where they are
## drawn now (at once while the row is hidden).
func show_words(words: String) -> void:
	if words == text:
		return
	text = words
	var shown: String = value()
	if shown == _shown_value:
		return
	if _shown_value != "" and is_visible_in_tree():
		var e: float = _eased(_move)
		_from_cell = _lerp_rect(_from_cell, _chosen_rect(_shown_value), e)
		_from_fill = lerpf(_from_fill, _last_fill, e)
		_from_value = _shown_value
		_move = 0.0
		_wake()
	else:
		_move = 1.0
	_shown_value = shown


static func _lerp_rect(from: Rect2, to: Rect2, e: float) -> Rect2:
	if from.size == Vector2.ZERO:
		return to
	var left: float = lerpf(from.position.x, to.position.x, e)
	var right: float = lerpf(from.end.x, to.end.x, e)
	# Whole art pixels, so the cell's edges stay on the picture's pixels.
	left = roundf(left / HudArt.A) * HudArt.A
	right = roundf(right / HudArt.A) * HudArt.A
	return Rect2(left, to.position.y, right - left, to.size.y)


func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	var e: float = _eased(_move)
	var font: Font = _font()
	var font_size: int = _font_size()
	var dim: bool = disabled
	var baseline: float = roundf((size.y - font.get_height(font_size)) / 2.0 + font.get_ascent(font_size))
	# Shapes: the focus's fill and ring, then the value's cells or track.
	if _focus > 0.0:
		draw_rect(whole.grow(-HudArt.A), Color(FOCUS_FILL, FOCUS_FILL.a * _focus))
		HudArt.focus_ring(self, whole.grow(-HudArt.A), _focus)
	var shown: String = value()
	var texts: Array = []
	if _track != null:
		var track_x: float = size.x - PAD_X - TRACK_WIDTH
		var track_y: float = floorf(size.y / 2.0)
		var fill: float = _fill_share()
		_last_fill = fill
		var drawn_fill: float = lerpf(_from_fill, fill, e) if _move < 1.0 else fill
		HudArt.hairline(self, Vector2(track_x, track_y), TRACK_WIDTH, TRACK)
		var length: float = roundf(drawn_fill * TRACK_WIDTH / HudArt.A) * HudArt.A
		var lit: Color = HudArt.TEXT_DIM if dim else (HudArt.GOLD if _focused else HudArt.TEXT_MUTED)
		HudArt.accent_bar(self, Vector2(track_x, track_y - HudArt.A), length, lit)
		draw_rect(Rect2(track_x + minf(length, TRACK_WIDTH - KNOB), track_y - 2.0, KNOB, 4.0 + HudArt.A), HudArt.TEXT_DIM if dim else HudArt.TEXT)
		texts.append([shown, Vector2(track_x - TRACK_GAP - _text_width(shown), baseline), HudArt.TEXT_DIM if dim else HudArt.TEXT_MUTED])
	elif not _choices.is_empty():
		var rects: Array[Rect2] = _cell_rects()
		var to_cell: Rect2 = _chosen_rect(shown)
		var cell: Rect2 = _lerp_rect(_from_cell, to_cell, e) if _move < 1.0 else to_cell
		if _segmented():
			for rect in rects:
				HudArt.segment(self, rect, false, false)
		if cell.size != Vector2.ZERO:
			HudArt.segment(self, cell, true, _focused and not dim)
		var chosen: int = _chosen_of(shown)
		var was: int = _chosen_of(_from_value) if _move < 1.0 else chosen
		if _segmented():
			for at in _choices.size():
				var bright: float = (e if at == chosen else 0.0) + (1.0 - e if at == was else 0.0)
				var word_color: Color = HudArt.TEXT_DIM.lerp(HudArt.TEXT, clampf(bright, 0.0, 1.0))
				if dim:
					word_color = HudArt.TEXT_DIM
				texts.append([_choices[at], Vector2(rects[at].position.x + CELL_PAD_X, baseline), word_color])
		else:
			# One cell: the old word fades out as the new one fades in.
			var word: String = _choices[chosen] if chosen >= 0 else shown
			var color: Color = HudArt.TEXT_DIM if dim else HudArt.TEXT
			if _move < 1.0 and was >= 0 and was != chosen:
				texts.append([_choices[was], Vector2(cell.position.x + CELL_PAD_X, baseline), Color(color, 1.0 - e)])
				color = Color(color, e)
			texts.append([word, Vector2(cell.position.x + CELL_PAD_X, baseline), color])
		var note: String = _note_of(shown)
		if note != "":
			var cells_left: float = size.x - PAD_X - _cells_width()
			texts.append([note, Vector2(cells_left - TRACK_GAP - _text_width(note), baseline), HudArt.TEXT_DIM if dim else HudArt.TEXT_MUTED])
	elif shown != "":
		texts.append([shown, Vector2(size.x - PAD_X - _text_width(shown), baseline), HudArt.TEXT_DIM if dim else HudArt.TEXT_MUTED])
	# Then the words.
	draw_string(font, Vector2(PAD_X, baseline), label(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HudArt.TEXT_DIM if dim else HudArt.TEXT)
	for each: Array in texts:
		draw_string(font, each[1], each[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, each[2])
