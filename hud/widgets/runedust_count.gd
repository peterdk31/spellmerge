extends Control
## The hub's Runedust counter (meta progression MP5d; the owner, 2026-12-16: "In the hub, there should be
## a Runedust hud number (and icon)"): a small glass chip at the bottom middle of the view with the pile's
## icon (`art/meta/dust_icon@2x.svg`, `RunedustLook.ICON`, its heap's rows drawn whole at the HUD's 2x
## detail) and the save's balance beside it. `panels.gd` makes it, shows it only in the hub (never in a
## run) and tells it the balance from the save keeper (`save_keeper.gd`, `runedust_told`, `runedust()`),
## so it is right on landing, a quit run's Runedust too, and follows each change (`currency_changed`).
## It knows no save path and no area.
##
## Smooth (docs/STYLE.md): it fades in and out (`FADE_SECONDS`), never popping, and a changed balance
## rolls to its new number (`ROLL_SECONDS`, by whole numbers) while the icon eases up a pixel and back, never
## jumping. Told at once (`set_balance(n, true)`: on landing), it shows the number as it stands.
##
## Display only: no input, no simulation state. It processes only while it fades or rolls, draws in
## whole layout pixels and makes its text only as the number shown changes, never a frame.

const RunedustLook := preload("res://hud/widgets/runedust_look.gd")
const HudArtScript := preload("res://hud/widgets/hud_art.gd")

## The icon's heap, in its art's pixels (the rest of its square is empty), drawn one art pixel to
## `HudArt.A` layout pixels: 30 × 18.
const DUST_REGION: Rect2 = Rect2(0.0, 12.0, 60.0, 36.0)
## The chip's inner margins and the gap between the icon and the number (layout pixels).
const PAD: Vector2 = Vector2(4.0, 2.0)
const GAP: float = 2.0
## The widest balance it keeps room for, so the chip never reflows as the number grows.
const WIDEST: String = "88888"
## The number's role in the thin face (`UiText`), its colour (Spark: gold and pickups, docs/STYLE.md,
## "UI") and outline.
const ROLE: UiText.Role = UiText.Role.TITLE
const NUMBER: Color = Color("f2c230")
const OUTLINE: Color = Color("#14121f")
const OUTLINE_SIZE: int = 3
## How long it takes to fade in or out, and how long a change rolls, in seconds.
const FADE_SECONDS: float = 0.25
const ROLL_SECONDS: float = 0.5
## How far the icon nods up while a change rolls (layout pixels).
const NOD: float = 1.0

## The icon, the part of it drawn and the number's colour: another currency's counter sets its own
## (`heartwood_count.gd`).
var icon: Texture2D = RunedustLook.ICON
var icon_region: Rect2 = DUST_REGION
var number: Color = NUMBER

## The balance it was told, the one drawn (rolling toward it) and where the roll started.
var _target: int = 0
var _shown: int = 0
var _from: int = 0
## How far the roll has come (1: at rest) and how far it is faded in (0 to 1), toward `_wanted`.
var _roll: float = 1.0
var _alpha: float = 0.0
var _wanted: bool = false
## The text of `_shown` (made as it changes), the font and its size (laid out on a theme change).
var _text: String = "0"
var _font: Font = null
var _font_size: int = 14


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)


func _ready() -> void:
	_lay_out()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_lay_out()


## Show it (the party is in the hub with a save in play) or not; it fades either way.
func set_shown(on: bool) -> void:
	if on == _wanted:
		return
	_wanted = on
	if on:
		visible = true
	set_process(true)


## The save's balance is `balance`. `at_once`: drawn as it stands, no roll (on landing).
func set_balance(balance: int, at_once: bool = false) -> void:
	balance = maxi(balance, 0)
	if balance == _target and (not at_once or _shown == balance):
		return
	_target = balance
	if at_once or not _wanted:
		_roll = 1.0
		_show(balance)
		return
	_from = _shown
	_roll = 0.0
	set_process(true)


## The number drawn now, the balance told and how far it is faded in (for tests).
func shown_balance() -> int:
	return _shown


func balance() -> int:
	return _target


func alpha() -> float:
	return _alpha


## Whether it shows (or fades toward showing).
func is_wanted() -> bool:
	return _wanted


func _process(delta: float) -> void:
	step(delta)


## One frame: the fade and the roll move on; at rest it stops processing. Tests call it.
func step(delta: float) -> void:
	_alpha = move_toward(_alpha, 1.0 if _wanted else 0.0, delta / FADE_SECONDS)
	if _roll < 1.0:
		_roll = minf(_roll + delta / ROLL_SECONDS, 1.0)
		var eased: float = 1.0 - (1.0 - _roll) * (1.0 - _roll)
		_show(_from + roundi(float(_target - _from) * eased))
	if _alpha <= 0.0 and not _wanted:
		visible = false
	if _roll >= 1.0 and (_alpha == (1.0 if _wanted else 0.0)):
		set_process(false)
	queue_redraw()


func _show(balance: int) -> void:
	if balance == _shown and _text != "":
		return
	_shown = balance
	_text = str(balance)
	queue_redraw()


func _lay_out() -> void:
	_font = UiText.font()
	_font_size = UiText.size_of(ROLE)
	var drawn: Vector2 = icon_region.size * HudArtScript.A
	var wide: float = ceilf(_font.get_string_size(WIDEST, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x) if _font != null else 30.0
	var tall: float = ceilf(_font.get_height(_font_size)) if _font != null else 14.0
	custom_minimum_size = Vector2(PAD.x * 2.0 + drawn.x + GAP + wide, PAD.y * 2.0 + maxf(drawn.y, tall))
	size = custom_minimum_size
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.0:
		return
	var box := Rect2(Vector2.ZERO, size)
	HudArtScript.glass(self, box, HudArtScript.GLASS_CORNER, 0, Color(0.0, 0.0, 0.0, 0.0), 0.0, _alpha)
	var drawn: Vector2 = icon_region.size * HudArtScript.A
	# Eased up and back down over the roll (sub-pixel motion), never a jump.
	var nod: float = -NOD * sin(_roll * PI) if _roll < 1.0 else 0.0
	var icon_at := Vector2(PAD.x, roundf((size.y - drawn.y) * 0.5) + nod)
	draw_texture_rect_region(icon, Rect2(icon_at, drawn), icon_region, Color(1.0, 1.0, 1.0, _alpha))
	if _font == null:
		return
	var ascent: float = _font.get_ascent(_font_size)
	var text_at := Vector2(PAD.x + drawn.x + GAP, roundf((size.y - _font.get_height(_font_size)) * 0.5 + ascent))
	draw_string_outline(_font, text_at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, OUTLINE_SIZE, Color(OUTLINE, _alpha))
	draw_string(_font, text_at, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, Color(number, _alpha))
