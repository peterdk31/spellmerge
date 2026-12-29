extends Node2D
## The words that rise over a fight: the reactions' names and the notes over a downed wizard (`rise`), SLOTS at
## most, a new one taking the oldest's place. A child of Feel, top level (world space), on Feel's real clock
## (`step`). It is the view's only: nothing in the game reads it.
##
## All are drawn in one `_draw`: every outline first, then every word's letters. The font keeps its outlines on
## one texture and its letters on another, so that is two draw calls however many words show; a Label a word made
## two each, eight at most in every view (2026-12-29). Each stands on whole pixels, as the project snaps every
## canvas item. Where two words cross, the one's outline no longer covers the other's letters.

const VIEW_ONLY: bool = true

## Words rising at once.
const SLOTS: int = 4
## Over the shots and every flash, beside the damage numbers.
const Z: int = 22
const FONT_SIZE: int = 8
const OUTLINE: int = 3
const OUTLINE_COLOR: Color = Color.BLACK
## How far a word rises while it shows, in pixels, and for how much of its time it fades (its last half).
const RISE: float = 10.0
const FADE: float = 0.5
## How near one that still rises keeps another of the same id away (`is_near`), in pixels.
const NEAR: float = 40.0

var _text: PackedStringArray = PackedStringArray()
var _id: Array[StringName] = []
var _tint: PackedColorArray = PackedColorArray()
## Where each began (its top left), its seconds left and those it was given.
var _start: PackedVector2Array = PackedVector2Array()
var _left: PackedFloat32Array = PackedFloat32Array()
var _total: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _font: Font = null
var _ink: Color = Color.WHITE
var _ascent: float = 0.0


func _init() -> void:
	_text.resize(SLOTS)
	_id.resize(SLOTS)
	_tint.resize(SLOTS)
	_start.resize(SLOTS)
	_left.resize(SLOTS)
	_total.resize(SLOTS)


func _ready() -> void:
	top_level = true
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The game's plain text, in its font and its colour (each word's tint is over that).
	_font = ThemeDB.fallback_font
	var theme: Theme = ThemeDB.get_project_theme()
	if theme != null and theme.has_color(&"font_color", &"Label"):
		_ink = theme.get_color(&"font_color", &"Label")
	_ascent = _font.get_ascent(FONT_SIZE)


## `text` rises for `seconds` in `tint` from `up` pixels over `place` (its top, its middle there). `id` tells it
## from the others (`is_near`).
func rise(text: String, id: StringName, place: Vector2, up: float, tint: Color, seconds: float) -> void:
	var slot: int = _next
	_next = (_next + 1) % SLOTS
	_text[slot] = text
	_id[slot] = id
	_tint[slot] = tint
	_start[slot] = place - Vector2(_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x * 0.5, up)
	_left[slot] = seconds
	_total[slot] = seconds
	queue_redraw()


## Whether a word of `id` still rises that began within NEAR of `place`.
func is_near(id: StringName, place: Vector2) -> bool:
	for slot in SLOTS:
		if _left[slot] > 0.0 and _id[slot] == id and _start[slot].distance_to(place) < NEAR:
			return true
	return false


func step(real_delta: float) -> void:
	for slot in SLOTS:
		if _left[slot] > 0.0:
			_left[slot] -= real_delta
			queue_redraw()


## How many show now.
func live() -> int:
	var count: int = 0
	for slot in SLOTS:
		if _left[slot] > 0.0:
			count += 1
	return count


## Each word that shows, by slot, as it is drawn: its slot, its text, where, its colour and its seconds left (for tests).
func shown() -> Array[Array]:
	var out: Array[Array] = []
	for slot in SLOTS:
		if _left[slot] > 0.0:
			out.append([slot, _text[slot], _place_of(slot), Color(_tint[slot], _alpha_of(slot)), _left[slot]])
	return out


func _draw() -> void:
	for slot in SLOTS:
		if _left[slot] > 0.0:
			draw_string_outline(_font, _baseline_of(slot), _text[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, OUTLINE, Color(OUTLINE_COLOR, _alpha_of(slot)))
	for slot in SLOTS:
		if _left[slot] > 0.0:
			draw_string(_font, _baseline_of(slot), _text[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(_ink * _tint[slot], _alpha_of(slot)))


func _baseline_of(slot: int) -> Vector2:
	return (_place_of(slot) + Vector2(0.5, 0.5)).floor() + Vector2(0.0, _ascent)


func _place_of(slot: int) -> Vector2:
	return _start[slot] - Vector2(0.0, RISE * (1.0 - _left[slot] / _total[slot]))


func _alpha_of(slot: int) -> float:
	return minf(_left[slot] / _total[slot] / FADE, 1.0)
