class_name StaffMarks
extends Node2D
## The short marks round a player's staff that say what just happened to it
## (docs/milestones/player-looks.md): a bow on the side a blow came from (`blow`), the puffs of a cast it could
## not pay (`cough`), and the light that leaves its head as it is downed (`light_out`) and comes back as
## it gets up (`light_in`). All in its player's own light shade, or Stone for smoke: never an enemy's colour, never
## bigger than the staff, over within half a second. Drawn only while one plays; nothing allocates.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const OUTLINE_COLOR: Color = Color("14121f")
const SMOKE: Color = Color("a39fb8")
## The bow: its seconds, its radius from the body's middle and how far it is pushed on by its end
## (px), half its width (radians) and its line at the start (px).
const BLOW_TIME: float = 0.24
const BLOW_RADIUS: float = 18.0
const BLOW_ON: float = -3.0
const BLOW_HALF: float = 0.5
const BLOW_WIDTH: float = 2.0
const BLOW_POINTS: int = 10
## The puffs: how many, their seconds, how far they rise and drift (px) and how big they start (px).
const PUFFS: int = 3
const COUGH_TIME: float = 0.45
const PUFF_RISE: float = 13.0
const PUFF_DRIFT: float = 4.0
const PUFF_SIZE: float = 1.75
## The head's light: its seconds, how high it goes and how wide it is (px).
const LIGHT_TIME: float = 0.55
const LIGHT_RISE: float = 16.0
const LIGHT_SIZE: float = 3.5

var _colour: Color = Color.WHITE
var _middle: Vector2 = Vector2.ZERO
var _blow_left: float = 0.0
var _blow_angle: float = 0.0
var _cough_left: float = 0.0
var _cough_at: Vector2 = Vector2.ZERO
var _light_left: float = 0.0
var _light_at: Vector2 = Vector2.ZERO
var _light_leaves: bool = true


func _init() -> void:
	name = "Marks"


## Its player's light shade, and the middle of the body the marks are round (from its feet).
func dress(colour: Color, middle: Vector2) -> void:
	_colour = colour
	_middle = middle


## A blow from the side `from` (a unit vector out of the body).
func blow(from: Vector2) -> void:
	if from.is_zero_approx():
		return
	_blow_angle = from.angle()
	_blow_left = BLOW_TIME


## A cough at the tip `at` (from the feet).
func cough(at: Vector2) -> void:
	_cough_at = at
	_cough_left = COUGH_TIME


## The light leaves the head at `at` (from the feet), or comes back down into it.
func light_out(at: Vector2) -> void:
	_light(at, true)


func light_in(at: Vector2) -> void:
	_light(at, false)


func is_playing() -> bool:
	return _blow_left > 0.0 or _cough_left > 0.0 or _light_left > 0.0


func step(delta: float) -> void:
	if not is_playing():
		return
	_blow_left = maxf(_blow_left - delta, 0.0)
	_cough_left = maxf(_cough_left - delta, 0.0)
	_light_left = maxf(_light_left - delta, 0.0)
	# The last one clears what was drawn.
	queue_redraw()


func _light(at: Vector2, leaves: bool) -> void:
	_light_at = at
	_light_leaves = leaves
	_light_left = LIGHT_TIME


func _draw() -> void:
	if _blow_left > 0.0:
		_draw_blow(_blow_left / BLOW_TIME)
	if _cough_left > 0.0:
		_draw_cough(1.0 - _cough_left / COUGH_TIME)
	if _light_left > 0.0:
		_draw_light(1.0 - _light_left / LIGHT_TIME)


## The bow thins and is pushed into the body as it goes (`left`: 1 to 0).
func _draw_blow(left: float) -> void:
	var radius: float = BLOW_RADIUS + BLOW_ON * (1.0 - left)
	var half: float = BLOW_HALF * (0.55 + 0.45 * left)
	var width: float = BLOW_WIDTH * left
	draw_arc(_middle, radius, _blow_angle - half, _blow_angle + half, BLOW_POINTS, OUTLINE_COLOR, width + 1.0)
	draw_arc(_middle, radius, _blow_angle - half * 0.9, _blow_angle + half * 0.9, BLOW_POINTS, _colour.lerp(Color.WHITE, left), width)


func _draw_cough(gone: float) -> void:
	for i in PUFFS:
		# One after another, each to its own side.
		var age: float = clampf(gone * 1.5 - 0.25 * float(i), 0.0, 1.0)
		if age <= 0.0 or age >= 1.0:
			continue
		var at: Vector2 = _cough_at + Vector2((float(i) - 1.0) * PUFF_DRIFT * age, -PUFF_RISE * age)
		# A round of art pixels: two bars across each other.
		var half: float = PUFF_SIZE * (1.0 - age * age)
		draw_rect(Rect2(at - Vector2(half, half * 0.5), Vector2(half * 2.0, half)), SMOKE)
		draw_rect(Rect2(at - Vector2(half * 0.5, half), Vector2(half, half * 2.0)), SMOKE)


## A small star of light: up and gone, or down and in.
func _draw_light(gone: float) -> void:
	var up: float = gone if _light_leaves else 1.0 - gone
	var size: float = LIGHT_SIZE * (1.0 - gone * gone if _light_leaves else smoothstep(0.0, 0.35, gone) * (1.0 - smoothstep(0.8, 1.0, gone)))
	if size < 0.5:
		return
	var at: Vector2 = _light_at + Vector2(sin(up * 6.0) * 1.5, -LIGHT_RISE * up)
	draw_rect(Rect2(at - Vector2(size, 0.5), Vector2(size * 2.0, 1.0)), _colour)
	draw_rect(Rect2(at - Vector2(0.5, size), Vector2(1.0, size * 2.0)), _colour)
	_draw_grain(at, size * 0.5, Color.WHITE)


## A square of art pixels round `at`, `half` each way, on the art's own pixels.
func _draw_grain(at: Vector2, half: float, colour: Color) -> void:
	var pixel: float = 1.0 / ArtDetail.DETAIL
	var size: float = maxf(roundf(half * 2.0 / pixel) * pixel, pixel)
	draw_rect(Rect2(((at - Vector2(size, size) * 0.5) / pixel).round() * pixel, Vector2(size, size)), colour)
