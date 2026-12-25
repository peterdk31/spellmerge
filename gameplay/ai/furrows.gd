class_name Furrows
extends Node2D
## Straight furrows scratched into the floor, drawn (`FurrowLook` tells it): each grows from where it was begun to where
## its tine is now, lies a while and fades. They lie on the floor, under the bodies, in shades of whatever floor it is.
##
## The list is of a fixed size: the oldest goes first, and nothing is drawn anew while they only lie there.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const MOST: int = 48
## How long each lies and how long it fades (s), and half its width (px).
const LIES: float = 2.6
const FADES: float = 0.8
const WIDE: float = 3.0
## It is drawn in lengths of so many px, no two as wide.
const APART: float = 14.0
const GROOVE := Color(0.09, 0.06, 0.05, 0.42)
const DEEP := Color(0.05, 0.03, 0.03, 0.5)
## The lip its earth is thrown up into, on the side the light falls on and on the other.
const LIPS: Array[Color] = [Color(1.0, 0.93, 0.76, 0.42), Color(0.86, 0.72, 0.52, 0.26)]

var _from: PackedVector2Array = PackedVector2Array()
var _to: PackedVector2Array = PackedVector2Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _drawn: bool = false


func _init() -> void:
	top_level = true
	z_as_relative = false
	z_index = RoomBase.FLOOR_Z + 1
	_from.resize(MOST)
	_to.resize(MOST)
	_age.resize(MOST)
	_age.fill(INF)


## A tine goes in at `at`: its furrow, for `grow`.
func begin(at: Vector2) -> int:
	var row: int = _next
	_next = (_next + 1) % MOST
	_from[row] = at
	_to[row] = at
	_age[row] = 0.0
	return row


## The tine of furrow `row` is at `at` now.
func grow(row: int, at: Vector2) -> void:
	if _to[row] != at:
		_to[row] = at
		_age[row] = 0.0
		queue_redraw()


## Whether furrow `row`, grown to `at`, would be more than `most` px off the line it began on, or longer than `length`.
func is_bent(row: int, at: Vector2, most: float, length: float) -> bool:
	var so_far: Vector2 = _to[row] - _from[row]
	if so_far.length_squared() >= length * length:
		return true
	return so_far.length_squared() > 16.0 and absf(so_far.normalized().cross(at - _to[row])) > most


func step(delta: float) -> void:
	var live: bool = false
	var fading: bool = false
	for row in MOST:
		if _age[row] < LIES + FADES:
			_age[row] += delta
			live = true
			fading = fading or _age[row] > LIES
	if fading or (_drawn and not live):
		queue_redraw()
	_drawn = live


## How many lie there, and how long they are together (px).
func lying() -> int:
	var found: int = 0
	for row in MOST:
		found += 1 if _age[row] < LIES + FADES else 0
	return found


func length_of(row: int) -> float:
	return _from[row].distance_to(_to[row])


func start_of(row: int) -> Vector2:
	return _from[row]


func _draw() -> void:
	for row in MOST:
		var there: float = 1.0 - smoothstep(LIES, LIES + FADES, _age[row])
		var length: float = length_of(row)
		if there <= 0.0 or length < 1.0:
			continue
		draw_set_transform(_from[row], (_to[row] - _from[row]).angle())
		var lit: int = 0 if _to[row].x >= _from[row].x else 1
		var pieces: int = ceili(length / APART)
		for n in pieces:
			var at: float = n * APART
			var long: float = minf(APART, length - at)
			var rough: float = _rough(row, n)
			# (It goes in and comes out narrow.)
			var wide: float = WIDE * lerpf(0.75, 1.15, rough) * minf(1.0, 0.4 + 0.3 * float(mini(n, pieces - 1 - n)))
			draw_rect(Rect2(at, -wide, long, wide * 2.0), _faded(GROOVE, there))
			draw_rect(Rect2(at, -wide * 0.4, long, wide), _faded(DEEP, there))
			# (Its earth lies in lumps along it, on both sides.)
			for side in 2:
				var up: float = -1.0 if side == lit else 1.0
				var along: float = at + long * _rough(row + 7, n * 2 + side)
				var lump := Vector2(3.0 + 5.0 * rough, 1.5 + 1.0 * _rough(row, n + 31))
				draw_rect(Rect2(Vector2(minf(along, maxf(length - lump.x, 0.0)), up * (wide + 1.0) - lump.y * 0.5), lump), _faded(LIPS[side if lit == 0 else 1 - side], there))
	draw_set_transform(Vector2.ZERO)


static func _faded(color: Color, there: float) -> Color:
	return Color(color, color.a * there)


## A roll of its own for piece `n` of furrow `row`: drawn only.
static func _rough(row: int, n: int) -> float:
	return fposmod(sin(float(row * 41 + n) * 12.9898) * 43758.5453, 1.0)
