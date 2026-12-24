class_name StaffTassel
extends Node2D
## The loose ends of a player's grip wrap (docs/milestones/player-looks.md): a short ribbon tied under
## the grip, forked at its end, that hangs, streams behind the way the staff goes and swings on as it
## stops: the follow-through a rigid staff has not. In the wrap's Spark with the Outline round it, so the
## player's colour stays the head's alone (docs/STYLE.md).
##
## Two links, each a node of rects drawn once: a frame only turns them (two springs), so it never
## draws anew, joins the batch of the reticle beside it (no draw call of its own) and at rest does nothing.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The links' lengths and half widths (px), and how far apart the forked ends hang (radians).
const UPPER: float = 2.5
const LOWER: float = 4.0
const HALF: float = 0.5
const FORK: float = 0.7
const OUTLINE: float = 0.5
## How hard a link hangs down against how hard its speed (px/s) draws it behind.
const HANGS: float = 60.0
## The springs of the two (the lower swings after the upper) and the longest step they take at once (s).
const UPPER_SPRING: Vector2 = Vector2(170.0, 11.0)
const LOWER_SPRING: Vector2 = Vector2(90.0, 6.5)
const LONGEST: float = 1.0 / 50.0
## Lying on the floor it lies along it (radians from hanging).
const LAID: float = 1.35
## Slower and nearer than this it is at rest.
const REST: float = 0.004
## docs/STYLE.md: Outline, Spark base and shadow.
const OUTLINE_COLOR: Color = Color("14121f")
const COLOURS: Array[Color] = [Color("f2c230"), Color("b8801f")]

var _lower: Node2D = null
var _upper_turn: float = 0.0
var _upper_speed: float = 0.0
var _lower_turn: float = 0.0
var _lower_speed: float = 0.0
var _asleep: bool = false


func _init() -> void:
	name = "Tassel"
	_lower = Node2D.new()
	_lower.name = "Ends"
	_lower.position = Vector2(0.0, UPPER)
	_lower.draw.connect(_draw_ends)
	add_child(_lower)


## `delta` seconds on, tied at `knot` (from the feet) of a staff that goes at `velocity`, lying by `fallen` (0 to 1); it
## shows by `share` (0 to 1: a staff in a form has none).
func step(delta: float, knot: Vector2, velocity: Vector2, fallen: float, share: float) -> void:
	if modulate.a != share:
		modulate.a = share
		visible = share > 0.0
	if position != knot:
		position = knot
	var target: float = 0.0
	if fallen > 0.5:
		target = LAID
	elif velocity != Vector2.ZERO:
		# Behind the way it goes, and down.
		target = atan2(velocity.x, maxf(HANGS - velocity.y, 1.0))
	elif _asleep:
		return
	_asleep = false
	var left: float = delta
	while left > 0.0:
		var dt: float = minf(left, LONGEST)
		left -= dt
		_upper_speed += ((target - _upper_turn) * UPPER_SPRING.x - _upper_speed * UPPER_SPRING.y) * dt
		_upper_turn += _upper_speed * dt
		_lower_speed += ((_upper_turn - _lower_turn) * LOWER_SPRING.x - _lower_speed * LOWER_SPRING.y) * dt
		_lower_turn += _lower_speed * dt
	if target == 0.0 and absf(_upper_turn) < REST and absf(_lower_turn) < REST and absf(_upper_speed) < 0.05 and absf(_lower_speed) < 0.05:
		_asleep = true
		_upper_turn = 0.0
		_lower_turn = 0.0
		_upper_speed = 0.0
		_lower_speed = 0.0
	rotation = _upper_turn
	_lower.rotation = _lower_turn - _upper_turn


func is_asleep() -> bool:
	return _asleep


## Its end from its knot (px), for tests.
func end_offset() -> Vector2:
	return Vector2(0.0, UPPER).rotated(_upper_turn) + Vector2(0.0, LOWER).rotated(_lower_turn)


func _draw() -> void:
	draw_rect(Rect2(-HALF - OUTLINE, -OUTLINE, (HALF + OUTLINE) * 2.0, UPPER + OUTLINE * 2.0), OUTLINE_COLOR)
	draw_rect(Rect2(-HALF, 0.0, HALF * 2.0, UPPER + OUTLINE), COLOURS[0])


## The two ends, the darker behind the other.
func _draw_ends() -> void:
	for end in 2:
		_lower.draw_set_transform(Vector2.ZERO, FORK * (0.5 if end == 0 else -0.5))
		var length: float = LOWER * (0.75 if end == 0 else 1.0)
		_lower.draw_rect(Rect2(-HALF - OUTLINE, -OUTLINE, (HALF + OUTLINE) * 2.0, length + OUTLINE * 2.0), OUTLINE_COLOR)
	for end in 2:
		_lower.draw_set_transform(Vector2.ZERO, FORK * (0.5 if end == 0 else -0.5))
		var length: float = LOWER * (0.75 if end == 0 else 1.0)
		_lower.draw_rect(Rect2(-HALF, -OUTLINE, HALF * 2.0, length + OUTLINE), COLOURS[1 - end])
