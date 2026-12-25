class_name WhipTrace
extends BodyPart
## The swish a staff that lies in wait leaves in the air as it whips up over its foot (`LyingPose`): a band where its
## head (`head`) went a moment ago, as wide as the head there and thin where it fades. It has no art.
##
## Drawn only, as every part.

@export var head: Node2D = null
## The band's inner and outer edge, in the head's own art pixels, and its colour.
@export var inner: Vector2 = Vector2(0.0, -20.0)
@export var outer: Vector2 = Vector2(0.0, -150.0)
@export var colour: Color = Color(0.93, 0.97, 0.84, 0.7)
## How long the light stays (s), and the speeds between which it comes (degrees a second).
@export var seconds: float = 0.2
@export var speeds: Vector2 = Vector2(220.0, 900.0)

const PLACES: int = 24
## The band between two places is drawn in so many pieces, along a curve.
const PIECES: int = 4

## Where its edges were (the world), when, and how bright.
var _in: PackedVector2Array = PackedVector2Array()
var _out: PackedVector2Array = PackedVector2Array()
var _when: PackedFloat32Array = PackedFloat32Array()
var _bright: PackedFloat32Array = PackedFloat32Array()
var _newest: int = -1
var _kept: int = 0
var _now: float = 0.0
var _drawn: bool = false
var _corners: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _colours: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _no_uvs: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	_in.resize(PLACES)
	_out.resize(PLACES)
	_when.resize(PLACES)
	_bright.resize(PLACES)


func show_pose(body: BodyPose) -> void:
	_now = body.time
	var laid: LyingPose = body.lying
	if laid == null or laid.is_still() or head == null:
		_kept = 0
		_newest = -1
	else:
		_newest = (_newest + 1) % PLACES
		_kept = mini(_kept + 1, PLACES)
		_in[_newest] = head.global_transform * inner
		_out[_newest] = head.global_transform * outer
		_when[_newest] = _now
		_bright[_newest] = smoothstep(speeds.x, speeds.y, laid.whips())
	var shows: bool = is_bright()
	if shows or _drawn:
		queue_redraw()
	_drawn = shows


## Whether any of its light is still in the air.
func is_bright() -> bool:
	for n in _kept:
		var at: int = posmod(_newest - n, PLACES)
		if _now - _when[at] > seconds:
			return false
		if _bright[at] > 0.0:
			return true
	return false


func _draw() -> void:
	if not _drawn:
		return
	draw_set_transform_matrix(global_transform.affine_inverse())
	for n in _kept - 1:
		var a: int = posmod(_newest - n, PLACES)
		var b: int = posmod(_newest - n - 1, PLACES)
		if _now - _when[b] >= seconds:
			return
		if _bright[a] <= 0.0 and _bright[b] <= 0.0:
			continue
		# (The places beside the two bend the band between them.)
		var before: int = a if n == 0 else posmod(_newest - n + 1, PLACES)
		var after: int = b if n >= _kept - 2 else posmod(_newest - n - 2, PLACES)
		for k in PIECES:
			_band(before, a, b, after, float(k) / PIECES, float(k + 1) / PIECES)


## The light between the shares `from` and `to` of the way from place `a` back to `b`.
func _band(before: int, a: int, b: int, after: int, from: float, to: float) -> void:
	for n in 2:
		var share: float = from if n == 0 else to
		var left: float = 1.0 - clampf((_now - lerpf(_when[a], _when[b], share)) / seconds, 0.0, 1.0)
		var tip: Vector2 = _out[a].cubic_interpolate(_out[b], _out[before], _out[after], share)
		var foot: Vector2 = _in[a].cubic_interpolate(_in[b], _in[before], _in[after], share)
		var tint := Color(colour, colour.a * lerpf(_bright[a], _bright[b], share) * left * left)
		_corners[n * 3] = tip
		_corners[1 + n] = tip.lerp(foot, left)
		_colours[n * 3] = tint
		_colours[1 + n] = Color(tint, tint.a * 0.15)
	draw_primitive(_corners, _colours, _no_uvs)
