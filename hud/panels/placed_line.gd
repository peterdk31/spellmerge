extends Control
## Words said at a place in the world, in a glass plate: a lead in gold and what follows it, a line a row. The circle's
## line (`pact_line.gd`) and the one at the door to the run's last boss (`last_door_line.gd`) are each one: a child says
## what it says (`_lines_now`), whether it is wanted (`wants`) and where (`_at`).
## Smooth (docs/STYLE.md): it fades in and out over FADE_SECONDS, never pops, on real time, and keeps its last words while
## fading out; new words while it shows cross over through a fade out and in. Display only.
##
##     line.step(delta, to_screen, views, layer)    # every frame

const HudArt := preload("res://hud/widgets/hud_art.gd")

## How long it takes to fade fully in or out, in seconds.
const FADE_SECONDS: float = 0.25
## Its padding around the words, and how far under the stone's top middle its top stands (layout px).
const PAD := Vector2(5.0, 3.0)
const DROP: float = 6.0
## The gap between the lead and the names.
const GAP: float = 4.0
const ROLE: UiText.Role = UiText.Role.BODY

## The lines drawn (kept while it fades out: `_lines_now`'s).
var _drawn: String = ""
## How far it is faded in (0 hidden, 1 full).
var _shown: float = 0.0
## The place it stands under (world pixels).
var _at: Vector2 = Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


## True while it is to be seen (a child's to say).
func wants() -> bool:
	return false


## The lines now: each a lead and what follows it joined by a tab, a line a row; "" for none (a child's to say).
func _lines_now() -> String:
	return ""


## The words it says now ("" with no pact on and no perk set; for tests): each line's lead and names,
## a line a row ("Pacts: Thin Veil\nPerks: Dowsing Rod").
func words() -> String:
	return _lines_now().replace("\t", " ")


## How far it is faded in, 0 to 1 (for tests).
func shown() -> float:
	return _shown


## A frame: `to_screen` turns room pixels into this layer's (the camera now). While the screen is
## split (`views`) it stands where the first view showing the stone shows it (`layer`: the screen's
## pixels into this layer's), hidden while none does. Real time for the fade.
func step(delta: float, to_screen: Transform2D, views: ScreenViews = null, layer: Transform2D = Transform2D.IDENTITY) -> void:
	var fade: float = delta / FADE_SECONDS if FADE_SECONDS > 0.0 else 1.0
	# New words while old ones show: the old fade out first, then the new fade in (never a jump).
	var now: String = _lines_now()
	var swapping: bool = wants() and _drawn != now and _drawn != ""
	if wants() and _drawn != now and (_drawn == "" or _shown <= 0.0):
		_drawn = now
		_fit()
		swapping = false
	_shown = clampf(_shown + (fade if wants() and not swapping else -fade), 0.0, 1.0)
	modulate.a = _shown
	visible = _shown > 0.0 and _drawn != ""
	if not visible:
		return
	var place: Vector2 = to_screen * _at
	if views != null and views.is_split():
		var view: int = views.view_showing(_at)
		if view < 0:
			visible = false
			return
		place = layer * (views.to_screen[view] * _at)
	position = Vector2(roundf(place.x - size.x * 0.5), roundf(place.y + DROP))


## Its size for the lines drawn: the widest line, a font's height a line.
func _fit() -> void:
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(ROLE)
	var lines: PackedStringArray = _drawn.split("\n", false)
	var widest: float = 0.0
	for line: String in lines:
		var parts: PackedStringArray = line.split("\t")
		var lead: float = font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		var names: float = font.get_string_size(parts[1] if parts.size() > 1 else "", HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		widest = maxf(widest, lead + GAP + names)
	size = Vector2(ceilf(widest + PAD.x * 2.0), ceilf(font.get_height(text_size) * maxi(lines.size(), 1) + PAD.y * 2.0))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _drawn != "":
		_fit()


func _draw() -> void:
	if _drawn == "":
		return
	HudArt.glass(self, Rect2(Vector2.ZERO, size), HudArt.GLASS_MENU, 0, HudArt.GOLD, size.x)
	var font: Font = UiText.font()
	var text_size: int = UiText.size_of(ROLE)
	var base := Vector2(PAD.x, PAD.y + font.get_ascent(text_size)).round()
	var height: float = roundf(font.get_height(text_size))
	for line: String in _drawn.split("\n", false):
		var parts: PackedStringArray = line.split("\t")
		draw_string(font, base, parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, HudArt.GOLD)
		var lead: float = font.get_string_size(parts[0], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
		if parts.size() > 1:
			draw_string(font, base + Vector2(roundf(lead + GAP), 0.0), parts[1], HORIZONTAL_ALIGNMENT_LEFT, -1, text_size, HudArt.TEXT)
		base.y += height
