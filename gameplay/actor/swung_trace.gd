class_name SwungTrace
extends BodyPart
## The light a part leaves in the air as it is swung (a hook, a blade's point): an arc along where it was a moment
## ago, wide and bright at the part, thin where it fades. It shows only while its body does something
## (`BodyPose.acting`: a gesture taken up or followed through) and only as fast as it goes, so it draws nothing
## at rest. It has no art: put it where the light comes from.
##
## Drawn only, as every part.

@export var colour: Color = Color.WHITE
@export var wide: float = 7.0
## How long the light stays (s), and the speeds between which it comes (px/s).
@export var seconds: float = 0.18
@export var speeds: Vector2 = Vector2(160.0, 520.0)

## The most places it keeps.
const PLACES: int = 24
## How much lighter the middle of the light is than its edge.
const HEART: float = 0.2
## Farther than this in one step it was moved, not swung (px).
const MOVED: float = 90.0

var _at: PackedVector2Array = PackedVector2Array()
var _when: PackedFloat32Array = PackedFloat32Array()
var _bright: PackedFloat32Array = PackedFloat32Array()
var _corners: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colours: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _no_uvs: PackedVector2Array = PackedVector2Array()
var _newest: int = -1
var _kept: int = 0
var _now: float = 0.0
var _drawn: bool = false


func _init() -> void:
	_at.resize(PLACES)
	_when.resize(PLACES)
	_bright.resize(PLACES)


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = body.time - _now
	_now = body.time
	var place: Vector2 = global_position
	var bright: float = 0.0
	if not _is_worn():
		# Not there yet: it was nowhere before it came.
		_kept = 0
		_newest = -1
		return
	if _newest >= 0 and place.distance_to(_at[_newest]) > MOVED:
		# Moved there, not swung (a blink): no light across the room.
		_kept = 0
		_newest = -1
	if _newest >= 0 and delta > 0.0 and body.acting != null:
		bright = smoothstep(speeds.x, speeds.y, place.distance_to(_at[_newest]) / delta)
	_newest = (_newest + 1) % PLACES
	_kept = mini(_kept + 1, PLACES)
	_at[_newest] = place
	_when[_newest] = _now
	_bright[_newest] = bright
	var shows: bool = is_bright()
	if shows or _drawn:
		queue_redraw()
	_drawn = shows


## Whether what it is on is there: one a phase brings has no picture before it.
func _is_worn() -> bool:
	var on := get_parent() as BodyPart
	return on == null or on.has_picture()


## Whether any of its light is still in the air.
func is_bright() -> bool:
	for i in _kept:
		var at: int = posmod(_newest - i, PLACES)
		if _now - _when[at] > seconds:
			return false
		if _bright[at] > 0.0:
			return true
	return false


func _draw() -> void:
	if not _drawn:
		return
	draw_set_transform_matrix(global_transform.affine_inverse())
	var heart: Color = colour.lightened(HEART)
	for i in _kept - 1:
		var a: int = posmod(_newest - i, PLACES)
		var b: int = posmod(_newest - i - 1, PLACES)
		var old: float = (_now - _when[b]) / seconds
		if old >= 1.0:
			return
		if _bright[a] <= 0.0 or _at[a] == _at[b]:
			continue
		var left: float = 1.0 - old
		var before: float = 1.0 - maxf(_now - _when[a], 0.0) / seconds
		_band(a, b, Color(colour, colour.a * _bright[a] * before), Color(colour, colour.a * _bright[b] * left), wide * before, wide * left)
		_band(a, b, Color(heart, 0.4 * _bright[a] * before), Color(heart, 0.4 * _bright[b] * left), wide * before * 0.35, wide * left * 0.35)


## The light between the places `a` and `b`, so bright and so wide at each: its sides meet the next one's.
func _band(a: int, b: int, bright: Color, dim: Color, broad: float, thin: float) -> void:
	var over: Vector2 = _across(a) * broad * 0.5
	var under: Vector2 = _across(b) * thin * 0.5
	_corners[0] = _at[a] + over
	_corners[1] = _at[b] + under
	_corners[2] = _at[b] - under
	_corners[3] = _at[a] - over
	_colours[0] = bright
	_colours[1] = dim
	_colours[2] = dim
	_colours[3] = bright
	draw_primitive(_corners, _colours, _no_uvs)


## Square across the way it went at the place `at`, between the places beside it.
func _across(at: int) -> Vector2:
	var back: int = _newest - at if at <= _newest else _newest - at + PLACES
	var later: Vector2 = _at[at] if back == 0 else _at[(at + 1) % PLACES]
	var sooner: Vector2 = _at[at] if back >= _kept - 1 else _at[posmod(at - 1, PLACES)]
	return (later - sooner).normalized().orthogonal()
