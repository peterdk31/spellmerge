extends RefCounted
## Where a body is drawn, as a line from its foot to its head and how wide it is: what is drawn on
## its shaft follows it (`status_looks.gd`): a stray's leaning and hopping, a player's pointing where
## it aims, a boss's, one flying lying down. Worked out once a frame a body, from what its look drew.
##
## A body's own box is measured once, from its art as it is first asked for (`BodyPart.drawn_box`),
## and goes with its sprite after. View only; allocates only a body's first time.

const ActorsScript := preload("res://core/actors/actors.gd")

## The most bodies in a frame.
const MOST: int = ActorsScript.ACTORS
## A player's staff: how far behind its hand it ends, past its tip it goes, and half how wide it is (px).
const STAFF_BEHIND: float = 12.0
const STAFF_PAST: float = 3.0
const STAFF_WIDE: float = 5.0
## A body with no art to measure.
const PLAIN_TALL: float = 28.0
const PLAIN_WIDE: float = 7.0
## How much of its art's half width a body's line is wide: arms, horns and flames reach past its shaft.
const SHAFT: float = 0.62

## This frame's bodies, a row each: the feet, the line's ends, half the width, how much of the body
## shows (0 to 1) and how fast it goes (px/s).
var feet: PackedVector2Array = PackedVector2Array()
var tail: PackedVector2Array = PackedVector2Array()
var head: PackedVector2Array = PackedVector2Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var shown: PackedFloat32Array = PackedFloat32Array()
var speed: PackedVector2Array = PackedVector2Array()
## How far along its line its eyes are (0 its foot, 1 its head).
var face: PackedFloat32Array = PackedFloat32Array()
## The row of each body this frame, by its node's id; each body's box in its sprite's own frame.
var _row: Dictionary[int, int] = {}
var _box: Dictionary[int, Rect2] = {}
var _eyes: Dictionary[int, Face] = {}
var _count: int = 0


func _init() -> void:
	for each: PackedVector2Array in [feet, tail, head, speed]:
		each.resize(MOST)
	radius.resize(MOST)
	shown.resize(MOST)
	face.resize(MOST)


func begin_frame() -> void:
	if _count == 0 and not _box.is_empty():
		# Nobody has a status: what was measured is let go.
		_box.clear()
		_eyes.clear()
	_row.clear()
	_count = 0


## The row `node` is in this frame.
func line_of(node: Node2D) -> int:
	var id: int = node.get_instance_id()
	var at: int = _row.get(id, -1)
	if at >= 0:
		return at
	at = mini(_count, MOST - 1)
	_count += 1
	_row[id] = at
	_measure(at, id, node)
	_find_face(at, id, node)
	return at


func _find_face(at: int, id: int, node: Node2D) -> void:
	if not _eyes.has(id):
		_eyes[id] = null
		for child in node.get_children():
			if child is Face:
				_eyes[id] = child as Face
	var eyes: Face = _eyes[id]
	face[at] = 0.6
	if eyes != null:
		var way: Vector2 = head[at] - tail[at]
		var place: Vector2 = feet[at] + (eyes.position + eyes.anchor + eyes.middle_drawn() + eyes.body_offset) * node.scale.y
		face[at] = clampf((place - tail[at]).dot(way) / maxf(way.length_squared(), 1.0), 0.0, 1.0)


func _measure(at: int, id: int, node: Node2D) -> void:
	var body := node as Actor
	var stands: Vector2 = BodyView.drawn_of(node)
	var up: float = 0.0
	feet[at] = stands
	shown[at] = 1.0
	speed[at] = Vector2.ZERO
	if body != null:
		shown[at] = body.seen.fade_shown() * (1.0 - body.seen.fall_share())
		speed[at] = body.seen.velocity
		up = body.seen.air_height()
	var sprite := node.get_node_or_null(^"Sprite") as Sprite2D
	if not node.is_visible_in_tree() or (sprite != null and not sprite.visible):
		shown[at] = 0.0
	var from: Vector2 = stands - Vector2(0.0, up)
	var grown: float = node.scale.y
	if sprite == null:
		tail[at] = from
		head[at] = from - Vector2(0.0, PLAIN_TALL * grown)
		radius[at] = PLAIN_WIDE * grown
		return
	if sprite.hframes == StaffLook.DIRECTIONS and sprite.vframes == StaffLook.RAMPS:
		# A player's staff points where it aims: its sheet has a frame a direction.
		var way: Vector2 = Vector2.from_angle(float(sprite.frame_coords.x) * TAU / float(StaffLook.DIRECTIONS) + sprite.rotation)
		var hand: Vector2 = from + sprite.position * grown
		tail[at] = hand - way * STAFF_BEHIND * grown
		head[at] = hand + way * (body.seen.reach() + STAFF_PAST) * grown
		radius[at] = STAFF_WIDE * grown
		return
	if not _box.has(id):
		_box[id] = BodyPart.drawn_box(sprite, Transform2D.IDENTITY)
	var box: Rect2 = _box[id]
	var drawn: Transform2D = sprite.transform
	var middle: float = box.position.x + box.size.x * 0.5
	tail[at] = from + (drawn * Vector2(middle, box.end.y)) * grown
	head[at] = from + (drawn * Vector2(middle, box.position.y)) * grown
	radius[at] = maxf(box.size.x * 0.5 * drawn.x.length() * grown * SHAFT, 3.0)
