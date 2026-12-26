class_name CapPart
extends BowedPart
## The cap of a body that puts lights out with it (`Snuffing`, `LightSnuff`; the Snuffer's hood): it comes off its head,
## goes through the air to over the flame and down on it, upright; it trembles there as the flame fights, and goes back
## in an arc, landing on the head it came from. As it comes down the light under it draws in from its edge
## (`LightSpot.cover`).
##
## A blow that lands with it (`BodyGesture.lands`) rings it: pressed flat it springs back, trembling, its edge (`edge`)
## bright for a moment.
##
## Its pivot is the middle of its rim. Drawn only.

## How far its art leans as it is drawn on its head (degrees), which it is rid of over a flame.
@export var tilt: float = 0.0
## How far under the flame its rim comes to rest (px), and how high over it it stops first.
@export var sits: float = 9.0
@export var hovers: float = 34.0
## The cue as it is back on its head (`LookCues`).
@export var home_cue: StringName = &""
## Its outline alone, drawn over it as it strikes the floor.
@export var edge: Texture2D = null
## As its body goes out (`GoingOut`): how far it sinks over its own head (art pixels), and its art once it has fallen.
@export var sinks: Vector2 = Vector2.ZERO
@export var dented: Texture2D = null

## The share of its lowering in which it is over the flame, and from which it comes down.
const OVER: float = 0.45
const DOWN: float = 0.52
## The share of its raising in which it is back on its head.
const HOME: float = 0.86
## How high its way there and back goes over the straight one (px).
const ARC: float = 20.0
const ARC_BACK: float = 34.0
## How far it turns with the flame's fight under it (degrees), how fast, and over which share of its stay.
const FIGHTS: float = 5.0
const FIGHT_RATE: float = 34.0
const FIGHTS_FOR: float = 0.45
## How flat it is pressed as it claps down (a share), and for how long a share of its stay.
const PRESSED: float = 0.13
const PRESSED_FOR: float = 0.16
## How much of the light is gone as it is down; how near the flame's own light is to the flame (px).
const COVERED: float = 0.92
const NEAR: float = 24.0
## Rung by a blow: how flat it is pressed, how fast that springs, how soon it is still (a second), how far it trembles
## (degrees); and the seconds its edge is bright, and fades.
const RUNG_FLAT: float = 0.4
const RUNG_RATE: float = 34.0
const RUNG_DIES: float = 6.0
const RUNG_TURN: float = 5.0
const RUNG_FOR: float = 0.8
const BRIGHT: Vector2 = Vector2(0.05, 0.05)

var _stage: int = Snuffing.Stage.NONE
## Where it was, and which way up (radians), as it set off home.
var _from: Vector2 = Vector2.ZERO
var _from_turn: float = 0.0
## Where and which way up it was last drawn off its head.
var _last_at: Vector2 = Vector2.ZERO
var _last_turn: float = 0.0
## Where it sits on its head, in that, whether it is there or not.
var _seat: Transform2D = Transform2D.IDENTITY
var _light: Node2D = null
var _covered: float = 0.0
## Seconds since it was rung (below 0: it is still).
var _rung: float = -1.0
var _edge: Sprite2D = null


func show_pose(body: BodyPose) -> void:
	skew = 0.0
	super.show_pose(body)
	var stage: int = body.snuff_stage
	if stage != _stage:
		_enter(stage, body)
	_seat = transform
	if stage != Snuffing.Stage.NONE:
		_fly(body)
	_ring(body)
	_cover(body)


func art_leans() -> float:
	return tilt


## Where it sits on its head as that is now, in it.
func seat() -> Transform2D:
	return _seat if is_off() else transform


## Whether it is off its head.
func is_off() -> bool:
	return _stage != Snuffing.Stage.NONE


func _enter(stage: int, body: BodyPose) -> void:
	var home: bool = _stage == Snuffing.Stage.RAISES and stage == Snuffing.Stage.NONE
	if stage == Snuffing.Stage.RAISES:
		# (It is still where the last step drew it.)
		_from = _last_at if _stage != Snuffing.Stage.NONE else global_position
		_from_turn = _last_turn
	elif stage == Snuffing.Stage.LOWERS:
		_uncover()
		_light = _light_at(body.snuff_at)
	_stage = stage
	if home:
		LookCues.ask(home_cue, body.actor_id, global_position, Vector2.UP)


func _fly(body: BodyPose) -> void:
	var over := get_parent() as Node2D
	var stands: Transform2D = over.global_transform * transform
	var hand: float = signf(stands.determinant())
	var head_turn: float = stands.y.angle()
	var upright: float = PI * 0.5 - deg_to_rad(tilt) * hand
	var above: Vector2 = body.snuff_at + Vector2(0.0, -hovers)
	var down: Vector2 = body.snuff_at + Vector2(0.0, sits)
	var share: float = body.snuff_share
	var at: Vector2 = down
	var turn: float = upright
	var flat: float = 0.0
	match _stage:
		Snuffing.Stage.LOWERS:
			var way: float = smoothstep(0.0, OVER, share)
			at = stands.origin.lerp(above, way) + Vector2.UP * ARC * sin(way * PI)
			turn = lerp_angle(head_turn, upright, way)
			at = at.lerp(down, pow(clampf((share - DOWN) / (1.0 - DOWN), 0.0, 1.0), 2.2))
		Snuffing.Stage.COVERS:
			var left: float = 1.0 - clampf(share / FIGHTS_FOR, 0.0, 1.0)
			turn += deg_to_rad(FIGHTS) * left * sin(body.time * FIGHT_RATE)
			flat = PRESSED * sin(clampf(share / PRESSED_FOR, 0.0, 1.0) * PI)
		Snuffing.Stage.RAISES:
			var way: float = smoothstep(0.12, HOME, share)
			at = _from.lerp(stands.origin, way) + Vector2.UP * ARC_BACK * sin(smoothstep(0.0, HOME, share) * PI)
			turn = lerp_angle(_from_turn, head_turn, way)
	_last_at = at
	_last_turn = turn
	var long: Vector2 = Vector2(stands.x.length() * (1.0 + flat), stands.y.length() * (1.0 - flat))
	var down_way: Vector2 = Vector2.from_angle(turn)
	transform = over.global_transform.affine_inverse() * Transform2D(Vector2(down_way.y, -down_way.x) * long.x * hand, down_way * long.y, at)


func _ring(body: BodyPose) -> void:
	if body.strikes and body.acting != null and body.acting.lands > 0.0:
		_rung = 0.0
	elif _rung >= 0.0:
		_rung += _body.since() if _body != null else 0.0
	if _rung > RUNG_FOR:
		_rung = -1.0
	if _rung >= 0.0 and _stage == Snuffing.Stage.NONE:
		var left: float = exp(-_rung * RUNG_DIES) * (1.0 - smoothstep(RUNG_FOR * 0.6, RUNG_FOR, _rung))
		var flat: float = RUNG_FLAT * left * cos(_rung * RUNG_RATE)
		scale *= Vector2(1.0 + flat * 0.55, 1.0 - flat)
		rotation += deg_to_rad(RUNG_TURN) * left * sin(_rung * RUNG_RATE * 1.7)
	_brighten(1.0 - smoothstep(BRIGHT.x, BRIGHT.x + BRIGHT.y, _rung) if _rung >= 0.0 else 0.0)


func _brighten(share: float) -> void:
	if edge == null or (_edge == null and share <= 0.0):
		return
	if _edge == null:
		_edge = Sprite2D.new()
		_edge.texture = edge
		_edge.offset = offset
		_edge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_edge)
	_edge.visible = share > 0.0
	_edge.modulate.a = share


## The light under it, from its edge inwards as it comes down; one it was called off from burns up again.
func _cover(body: BodyPose) -> void:
	# (One freed since is null to `==`, so that is asked first.)
	if not is_instance_valid(_light) or not _light.is_inside_tree():
		_light = null
		_covered = 0.0
		return
	var to: float = COVERED * smoothstep(DOWN, 1.0, body.snuff_share) if _stage == Snuffing.Stage.LOWERS else (COVERED if _stage == Snuffing.Stage.COVERS else 0.0)
	_covered = to if to >= _covered else move_toward(_covered, to, _body.since() * 3.0 if _body != null else 1.0)
	LightSpot.cover(_light, _covered)
	if _covered <= 0.0 and _stage != Snuffing.Stage.LOWERS:
		_light = null


## The light it covers is another's to uncover from now (`GoingOut`, as its body goes; null: it covers none).
func hand_over_light() -> Node2D:
	var light: Node2D = _light if is_instance_valid(_light) and _covered > 0.0 else null
	_light = null
	return light


## Its light burns whole again at once: the cap is gone, with its body, or over another.
func _uncover() -> void:
	if is_instance_valid(_light):
		LightSpot.cover(_light, 0.0)
	_light = null
	_covered = 0.0


func _exit_tree() -> void:
	_uncover()


## The light that shines at `at` (null: none near).
func _light_at(at: Vector2) -> Node2D:
	var found: Node2D = null
	var best: float = NEAR * NEAR
	for node: Node in get_tree().get_nodes_in_group(LightSpot.GROUP):
		var spot := node as Node2D
		var off: float = spot.global_position.distance_squared_to(at) if spot != null else INF
		if off < best:
			best = off
			found = spot
	return found
