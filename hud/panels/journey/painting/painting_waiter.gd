extends Node2D
## Who waits on the painting's road: one of the bosses, or the stray that stands for a mini boss. Not yet met it is dark,
## only its eyes alight, watching and blinking; beaten it lies where it fell, a plaster on, and heaves a sigh now and then.

const PaintingScript := preload("res://hud/panels/journey/painting/painting_style.gd")

const BLINK: float = 0.13
const SIGH: float = 0.05
## How dark one still asleep is, and what of the light it has when its place is awake.
const DIM: Color = Color(0.72, 0.74, 0.95)

## The stretch of the road it waits in (`JourneyRoad.places`).
var place: int = 0

var _sheet: Texture2D = null
var _dark: Rect2 = Rect2()
var _shut: Rect2 = Rect2()
var _beaten: Rect2 = Rect2()
## Its own beat, so that no two blink together.
var _beat: float = 0.0
var _now: Rect2 = Rect2()


func stand(sheet: Texture2D, figure: StringName, at: Vector2, of_place: int, index: int) -> void:
	_sheet = sheet
	_dark = PaintingScript.part(StringName(String(figure) + "_dark"))
	_shut = PaintingScript.part(StringName(String(figure) + "_shut"))
	_beaten = PaintingScript.part(StringName(String(figure) + "_beaten"))
	place = of_place
	_beat = float(index) * 1.31
	position = (at + Vector2(0.0, 2.0)).round()


func show_at(time: float, beaten: bool, awake: float) -> void:
	var beat: float = fposmod(time + _beat, 3.7 + fposmod(_beat, 1.3))
	var now: Rect2 = _beaten if beaten else _shut if beat < BLINK else _dark
	if now != _now:
		_now = now
		queue_redraw()
	modulate = Color.WHITE if beaten else DIM.lerp(Color.WHITE, awake)
	var breath: float = sin(time * 1.6 + _beat)
	scale = Vector2(1.0, 1.0 + SIGH * maxf(breath, 0.0) * (0.8 if beaten else 0.5))


func _draw() -> void:
	draw_set_transform(Vector2(0.0, -1.0), 0.0, Vector2(1.0, 0.2))
	draw_circle(Vector2.ZERO, _now.size.x * 0.42, Color(0.05, 0.035, 0.10, 0.5))
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect_region(_sheet, Rect2(Vector2(-roundf(_now.size.x * 0.5), -_now.size.y), _now.size), _now)
