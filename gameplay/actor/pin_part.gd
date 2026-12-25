class_name PinPart
extends BodyPart
## What holds the two halves of a body together (the Shears's pin). As the body strains apart (`cue`, one of its
## gestures) it turns in its hole, faster and faster; it springs out (`springs_at`), flies off with a tail, bounces and
## lies on the floor for as long as they are two (`BodyPose.halved`). Once they are one it flies back into its hole.
##
## Drawn only, as every part: the one on the floor is a sprite of its own, which nothing can touch.

enum Is { HOME, FLYING, LYING, COMING_BACK }

## The gesture it springs out in, and how far through it (a share).
@export var cue: StringName = &""
@export_range(0.0, 1.0, 0.01) var springs_at: float = 0.4
## Degrees it has turned by then.
@export var turns: float = 540.0
## Where it comes down, from the body's feet (px), and the cue there.
@export var lands: Vector2 = Vector2(64.0, 26.0)
@export var lands_cue: StringName = &""
## Seconds after its halves are one until it comes back.
@export var comes_back: float = 1.5

const FLIES: float = 0.62
const BOUNCES: float = 0.26
const HIGH: float = 74.0
const BOUNCE_HIGH: float = 14.0
const TUMBLES: float = 4.0
const RETURNS: float = 0.42
const TAIL: int = 9
const TAIL_WIDE: float = 5.0
const TAIL_COLOR: Color = Color(0.949, 0.761, 0.188)

## Where it is, for how long, and the body's clock then.
var _is: Is = Is.HOME
var _for: float = 0.0
var _clock: float = -1.0
var _from: Vector2 = Vector2.ZERO
var _lies: Vector2 = Vector2.ZERO
var _landed: bool = false
var _at: Vector2 = Vector2.ZERO
## It off its body, and its tail (made as it first springs out).
var _loose: Sprite2D = null
var _tail: Line2D = null


func show_pose(body: BodyPose) -> void:
	super.show_pose(body)
	var delta: float = maxf(body.time - _clock, 0.0) if _clock >= 0.0 else 0.0
	_clock = body.time
	_for += delta
	match _is:
		Is.HOME:
			if body.halved:
				_leave(Is.LYING)
			elif _strain(body) >= springs_at:
				_leave(Is.FLYING)
		Is.FLYING:
			_fly()
		Is.LYING:
			if body.halved or _strain(body) > 0.0:
				_for = 0.0
			elif _for >= comes_back:
				_become(Is.COMING_BACK)
		Is.COMING_BACK:
			_return()


func turned_by(body: BodyPose) -> float:
	var share: float = clampf(_strain(body) / maxf(springs_at, 0.01), 0.0, 1.0)
	return super.turned_by(body) + turns * share * share


## Off its body it stays where it is.
func depart() -> PartLeaving:
	return PartLying.of(_loose) if is_elsewhere() else super.depart()


func is_elsewhere() -> bool:
	return _is != Is.HOME


## Its body was given another state (a snapshot): it is in its hole, or on the floor by the next pose.
func brought_already() -> void:
	super.brought_already()
	if is_elsewhere():
		_become(Is.HOME)


## It in its hole or off its body, for tests.
func is_home() -> bool:
	return _is == Is.HOME


func loose() -> Sprite2D:
	return _loose


## How far through the gesture it strains in its body is (0: it is in none).
func _strain(body: BodyPose) -> float:
	return body.acted if body.acting != null and body.acting.cue == cue else 0.0


func _become(now: Is) -> void:
	_is = now
	_for = 0.0
	_landed = false
	visible = now == Is.HOME
	if _loose != null:
		_loose.visible = not visible
		_loose.z_index = PartToppling.LIES_Z if now == Is.LYING else RoomBase.LIT_Z
		_tail.clear_points()


func _leave(now: Is) -> void:
	var stands: Node = get_parent()
	while stands is Sprite2D:
		stands = stands.get_parent()
	if not stands is Node2D:
		return
	if _loose == null:
		_make(stands)
	_from = global_position
	_lies = BodyView.drawn_of(stands as Node2D) + lands
	_become(now)
	_put(_from if now == Is.FLYING else _lies)


## On the body's own node, so it goes with it, but by the world's coordinates and in none of the body's flashes.
func _make(on: Node) -> void:
	_loose = Sprite2D.new()
	_loose.name = "Loose"
	_loose.texture = texture
	_loose.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_loose.scale = Vector2.ONE / ArtDetail.of(texture) if texture != null else Vector2.ONE
	_loose.top_level = true
	_tail = Line2D.new()
	_tail.top_level = true
	_tail.show_behind_parent = true
	_tail.width = TAIL_WIDE
	_tail.width_curve = Curve.new()
	_tail.width_curve.add_point(Vector2(0.0, 0.0))
	_tail.width_curve.add_point(Vector2(1.0, 1.0))
	_tail.gradient = Gradient.new()
	_tail.gradient.set_color(0, Color(TAIL_COLOR, 0.0))
	_tail.gradient.set_color(1, TAIL_COLOR)
	_loose.add_child(_tail)
	on.add_child(_loose)


func _fly() -> void:
	var share: float = _for / FLIES
	if share < 1.0:
		_put(_from.lerp(_lies, share) + Vector2.UP * HIGH * 4.0 * share * (1.0 - share))
	else:
		if not _landed:
			_landed = true
			LookCues.ask(lands_cue, -1, _lies, Vector2.UP, 0.0)
		share = minf((_for - FLIES) / BOUNCES, 1.0)
		_put(_lies + Vector2.UP * BOUNCE_HIGH * 4.0 * share * (1.0 - share))
	_loose.rotation = TAU * TUMBLES * minf(_for / (FLIES + BOUNCES), 1.0)
	_trail()
	if _for >= FLIES + BOUNCES:
		_become(Is.LYING)


func _return() -> void:
	var share: float = minf(_for / RETURNS, 1.0)
	share *= share
	_put(_lies.lerp(global_position, share) + Vector2.UP * HIGH * 2.0 * share * (1.0 - share))
	_loose.rotation = -TAU * 2.0 * share + global_rotation * share
	_trail()
	if share >= 1.0:
		_become(Is.HOME)


func _put(at: Vector2) -> void:
	_at = at
	_loose.global_position = at


func _trail() -> void:
	_tail.add_point(_at)
	if _tail.get_point_count() > TAIL:
		_tail.remove_point(0)
